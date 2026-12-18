class_name Sfx
extends RefCounted
## Sound effects synthesized in code the first time each one is played,
## so the project still ships without a single audio file.
##   Sfx.play_at(node, "click")  plays a 3D sound at the node's position.

const RATE := 22050

static var _cache := {}


## Set while a saved game is being put back, so nothing clicks or slams.
static var muted := false


static func play_at(node: Node3D, sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	if muted or node == null or not node.is_inside_tree():
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream(sound)
	player.volume_db = volume_db
	player.pitch_scale = pitch * randf_range(0.94, 1.06)  # never quite the same twice
	player.unit_size = 3.0
	player.max_distance = 25.0
	node.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


static func stream(sound: String) -> AudioStreamWAV:
	if not _cache.has(sound):
		_cache[sound] = _make(sound)
	return _cache[sound]


static func names() -> Array[String]:
	return ["click", "door_open", "door_close", "drawer", "pickup", "throw", "thud", "chime", "step", "sit", "engine",
		"step_wood", "step_grass", "step_sand", "step_road", "step_stone", "step_water", "step_metal", "knock", "hey"]


static func _make(sound: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sound)
	var samples := PackedFloat32Array()
	match sound:
		"click":  # light switch, TV and radio buttons
			samples = _render(0.05, func(t: float) -> float:
				return (sin(TAU * 2200.0 * t) * 0.6 + rng.randf_range(-1, 1) * 0.4) * exp(-t * 120.0))
		"door_open":  # slow wooden creak
			samples = _render(0.6, func(t: float) -> float:
				var f := 140.0 + 60.0 * sin(TAU * 3.0 * t)
				var saw := fmod(t * f, 1.0) * 2.0 - 1.0
				return saw * 0.25 * sin(PI * t / 0.6) + rng.randf_range(-1, 1) * 0.05)
		"door_close":  # short creak, then the latch thud
			samples = _render(0.65, func(t: float) -> float:
				var creak := (fmod(t * 170.0, 1.0) * 2.0 - 1.0) * 0.18 * exp(-t * 4.0)
				var hit := 0.0
				if t > 0.5:
					var h := t - 0.5
					hit = (sin(TAU * 70.0 * h) * 0.6 + rng.randf_range(-1, 1) * 0.25) * exp(-h * 30.0)
				return creak + hit)
		"drawer":  # wood sliding on wood
			samples = _lowpass(_render(0.35, func(t: float) -> float:
				return rng.randf_range(-1, 1) * sin(PI * t / 0.35) * 0.9), 0.08)
		"engine":  # a growly loop; the car bends its pitch with speed
			samples = _lowpass(_render(1.0, func(t: float) -> float:
				var base := fmod(t * 48.0, 1.0) * 2.0 - 1.0
				var second := fmod(t * 96.0 + 0.3, 1.0) * 2.0 - 1.0
				var thump := sin(TAU * 24.0 * t)
				return base * 0.45 + second * 0.25 + thump * 0.3 + rng.randf_range(-1, 1) * 0.12), 0.25)
			var looped := _to_wav(samples)
			looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
			looped.loop_end = samples.size()
			return looped
		"pickup":  # soft rising blip
			samples = _render(0.08, func(t: float) -> float:
				return sin(TAU * (320.0 + 2500.0 * t) * t) * 0.35 * exp(-t * 30.0))
		"throw":  # whoosh
			samples = _lowpass(_render(0.3, func(t: float) -> float:
				return rng.randf_range(-1, 1) * sin(PI * t / 0.3)), 0.25)
		"thud":  # something landing
			samples = _render(0.18, func(t: float) -> float:
				return (sin(TAU * 95.0 * t) * 0.6 + rng.randf_range(-1, 1) * 0.25) * exp(-t * 28.0))
		"chime":  # console accepting a game: two rising notes
			samples = _render(0.7, func(t: float) -> float:
				var a := sin(TAU * 660.0 * t) * exp(-t * 6.0)
				var b := 0.0
				if t > 0.12:
					b = sin(TAU * 990.0 * (t - 0.12)) * exp(-(t - 0.12) * 5.0)
				return (a + b) * 0.3)
		"step":  # footstep on a wooden floor
			samples = _lowpass(_render(0.09, func(t: float) -> float:
				return (rng.randf_range(-1, 1) * 0.7 + sin(TAU * 110.0 * t) * 0.5) * exp(-t * 45.0)), 0.3)
		"step_wood":  # a hollow knock on boards
			samples = _lowpass(_render(0.11, func(t: float) -> float:
				return (rng.randf_range(-1, 1) * 0.55 + sin(TAU * 105.0 * t) * 0.6 + sin(TAU * 230.0 * t) * 0.2) * exp(-t * 40.0)), 0.3)
		"step_grass":  # a soft swish and rustle
			samples = _lowpass(_render(0.16, func(t: float) -> float:
				var swell := sin(PI * minf(t / 0.16, 1.0))
				return rng.randf_range(-1, 1) * swell * (0.55 + 0.45 * absf(sin(TAU * 60.0 * t)))), 0.22)
		"step_sand":  # a dull, gritty crunch
			samples = _lowpass(_render(0.18, func(t: float) -> float:
				var grain := 1.0 if rng.randf() < 0.35 else 0.4
				return rng.randf_range(-1, 1) * grain * exp(-t * 14.0) * minf(t * 60.0, 1.0)), 0.12)
		"step_road":  # a sharp scuff on tarmac
			samples = _lowpass(_render(0.09, func(t: float) -> float:
				return (rng.randf_range(-1, 1) * 0.8 + sin(TAU * 170.0 * t) * 0.25) * exp(-t * 55.0)), 0.55)
		"step_stone":  # a clean tap on concrete
			samples = _render(0.08, func(t: float) -> float:
				return (rng.randf_range(-1, 1) * 0.5 + sin(TAU * 240.0 * t) * 0.4) * exp(-t * 70.0))
		"step_water":  # wading: a splash with a bubble
			samples = _lowpass(_render(0.3, func(t: float) -> float:
				var splash := rng.randf_range(-1, 1) * minf(t * 40.0, 1.0) * exp(-t * 11.0)
				var bubble := sin(TAU * (380.0 + 900.0 * t) * t) * 0.25 * exp(-t * 18.0)
				return splash * 0.8 + bubble), 0.28)
		"step_metal":  # a ladder rung
			samples = _render(0.22, func(t: float) -> float:
				var ring := sin(TAU * 520.0 * t) * 0.3 + sin(TAU * 1340.0 * t) * 0.15
				return (ring + rng.randf_range(-1, 1) * 0.3 * exp(-t * 80.0)) * exp(-t * 16.0))
		"sit":  # chair creak
			samples = _render(0.25, func(t: float) -> float:
				return (fmod(t * 120.0, 1.0) * 2.0 - 1.0) * 0.2 * exp(-t * 9.0))
		"knock":  # three knuckle raps on a wooden door
			samples = _lowpass(_render(0.75, func(t: float) -> float:
				var out := 0.0
				for start: float in [0.0, 0.22, 0.42]:
					var h := t - start
					if h >= 0.0:
						out += (sin(TAU * 150.0 * h) * 0.7 + sin(TAU * 310.0 * h) * 0.25 + rng.randf_range(-1, 1) * 0.35) * exp(-h * 45.0)
				return out * 0.8), 0.35)
		"hey":  # someone whistling to get your attention: up, then down
			samples = _render(0.9, func(t: float) -> float:
				var f := 1500.0 + 700.0 * sin(PI * minf(t / 0.35, 1.0)) if t < 0.4 else 1900.0 - 600.0 * (t - 0.5) / 0.4
				var on := 1.0 if t < 0.38 or t > 0.5 else 0.0
				var fade := minf(t * 30.0, 1.0) * minf((0.9 - t) * 20.0, 1.0)
				return sin(TAU * f * t) * 0.22 * on * fade)
		_:
			push_warning("Unknown sound '%s'" % sound)
			samples = _render(0.01, func(_t: float) -> float: return 0.0)
	return _to_wav(samples)


static func _render(seconds: float, wave: Callable) -> PackedFloat32Array:
	var count := int(seconds * RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		out[i] = wave.call(float(i) / RATE)
	return out


## One-pole low-pass filter: smaller amount = duller sound.
static func _lowpass(samples: PackedFloat32Array, amount: float) -> PackedFloat32Array:
	var previous := 0.0
	for i in samples.size():
		previous += amount * (samples[i] - previous)
		samples[i] = previous
	var peak := 0.0001
	for value in samples:
		peak = maxf(peak, absf(value))
	for i in samples.size():
		samples[i] = samples[i] / peak * 0.8  # filtering loses volume: bring it back up
	return samples


static func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
