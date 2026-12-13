extends StaticBody3D
## A little radio. E turns it on and off. The music is a chiptune loop
## generated in code the first time it's switched on, so the project needs no
## audio files.

const SAMPLE_RATE := 22050
const BPM := 100.0
# A minor, F, C, G: one bar each, as MIDI note numbers (root, third, fifth).
const CHORDS: Array[Array] = [[57, 60, 64], [53, 57, 60], [48, 52, 55], [55, 59, 62]]
const ARPEGGIO: Array[int] = [0, 1, 2, 1, 0, 2, 1, 2]  # chord tone per eighth note

var is_on := false
var player: AudioStreamPlayer3D
var _led_material: StandardMaterial3D


## Front (+Z) has the speaker. Call before adding to the tree.
func setup() -> void:
	name = "Radio"
	Build.add_box(self, Vector3(0.42, 0.22, 0.14), Vector3(0, 0.11, 0), Build.material(Color(0.55, 0.15, 0.12), 0.5))
	Build.add_box(self, Vector3(0.2, 0.15, 0.01), Vector3(-0.08, 0.11, 0.07), Build.material(Color(0.1, 0.1, 0.1), 0.9), false)
	Build.add_box(self, Vector3(0.012, 0.2, 0.012), Vector3(0.17, 0.32, -0.04), Build.material(Color(0.8, 0.8, 0.8), 0.3, 0.9), false)
	_led_material = Build.glow_material(Color(0.2, 1.0, 0.3), 0.0)
	Build.add_box(self, Vector3(0.025, 0.025, 0.01), Vector3(0.12, 0.15, 0.07), _led_material, false)

	player = AudioStreamPlayer3D.new()
	player.name = "Speaker"
	player.position = Vector3(0, 0.11, 0.08)
	player.unit_size = 4.0
	player.max_distance = 25.0
	add_child(player)


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	return "[E]  Turn radio off" if is_on else "[E]  Turn radio on"


func use(_player: Node) -> void:
	is_on = not is_on
	Sfx.play_at(self, "click")
	_led_material.emission_energy_multiplier = 2.5 if is_on else 0.0
	if is_on:
		if player.stream == null:
			player.stream = make_tune()
		player.play()
	else:
		player.stop()


## Four bars of arpeggios over a bass line, looping seamlessly.
static func make_tune() -> AudioStreamWAV:
	var step_seconds := 60.0 / BPM / 2.0  # eighth note
	var step_samples := int(step_seconds * SAMPLE_RATE)
	var steps_per_bar := ARPEGGIO.size()
	var total_steps := CHORDS.size() * steps_per_bar
	var samples := total_steps * step_samples
	var data := PackedByteArray()
	data.resize(samples * 2)

	var i := 0
	for step_index in total_steps:
		var chord: Array = CHORDS[floori(float(step_index) / steps_per_bar)]
		var lead_note: int = int(chord[ARPEGGIO[step_index % steps_per_bar]]) + 12
		var lead_freq := 440.0 * pow(2.0, (lead_note - 69) / 12.0)
		var bass_freq := 440.0 * pow(2.0, (int(chord[0]) - 12 - 69) / 12.0)
		var bass_offset := (step_index % 2) * step_seconds  # bass is struck every quarter note
		for j in step_samples:
			var in_step := float(j) / SAMPLE_RATE
			var t := float(i) / SAMPLE_RATE
			var lead_phase := fmod(t * lead_freq, 1.0)
			var lead := (4.0 * absf(lead_phase - 0.5) - 1.0) * exp(-in_step * 7.0)  # plucked triangle
			var bass := sin(TAU * bass_freq * t) * exp(-(in_step + bass_offset) * 2.5)
			var value := clampf(lead * 0.28 + bass * 0.3, -1.0, 1.0)
			data.encode_s16(i * 2, int(value * 32000.0))
			i += 1

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = samples
	return wav
