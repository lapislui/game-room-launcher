class_name Soundscape
extends Node
## Background music and the sounds of the island, mixed by time of day, where
## you are and the weather: birds by day and crickets at night (quieter
## indoors), waves near the shore, wind when it's windy or you're up high or
## gliding, and rain. The music is original and generated (assets/music): a
## track plays, a quiet gap follows, then another, picked for the time of day.

const MUSIC_BUS := "Music"
const AMBIENT := ["birds_day", "crickets_night", "waves", "wind", "rain"]
const TRACKS := {
	"day": ["day_1", "day_2"],
	"evening": ["evening"],
	"night": ["night"],
}
const GAP_MIN := 20.0  # seconds of quiet between tracks
const GAP_MAX := 50.0

var main: Node
var _music: AudioStreamPlayer
var _ambient := {}  # name -> AudioStreamPlayer
var _levels := {}  # name -> current linear volume
var _wait := 4.0  # until the next track starts
var _last_track := ""
var _tick := 0.0


func _init(owner_main: Node) -> void:
	name = "Soundscape"
	main = owner_main


func _ready() -> void:
	if AudioServer.get_bus_index(MUSIC_BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, MUSIC_BUS)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	_music = AudioStreamPlayer.new()
	_music.name = "Music"
	_music.bus = MUSIC_BUS
	_music.finished.connect(func() -> void: _wait = randf_range(GAP_MIN, GAP_MAX))
	add_child(_music)
	for sound: String in AMBIENT:
		var player := AudioStreamPlayer.new()
		player.name = sound.to_pascal_case()
		var stream: AudioStreamOggVorbis = load("res://assets/ambient/%s.ogg" % sound)
		stream = stream.duplicate()
		stream.loop = true
		player.stream = stream
		player.volume_db = -80.0
		add_child(player)
		_ambient[sound] = player
		_levels[sound] = 0.0


func set_music_volume(linear: float) -> void:
	var bus := AudioServer.get_bus_index(MUSIC_BUS)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(bus, linear <= 0.001)


func music_part_of_day(hour: float) -> String:
	if hour >= 7.0 and hour < 17.0:
		return "day"
	if hour >= 17.0 and hour < 21.0:
		return "evening"
	return "night"


func current_track() -> String:
	return _last_track if _music.playing else ""


func _process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.2
		_mix(0.2)
	if not _music.playing:
		_wait -= delta
		if _wait <= 0.0:
			play_next()


func play_next() -> void:
	var options: Array = TRACKS[music_part_of_day(main.day_night.hour if main.day_night else 12.0)]
	var pick: String = options[randi() % options.size()]
	if options.size() > 1 and pick == _last_track:
		pick = options[(options.find(pick) + 1) % options.size()]
	_last_track = pick
	_music.stream = load("res://assets/music/%s.ogg" % pick)
	_music.play()


## How loud each ambient bed should be right now (0..1).
func targets() -> Dictionary:
	var out := {}
	for sound: String in AMBIENT:
		out[sound] = 0.0
	var player: Node3D = main.player
	if player == null or main.day_night == null:
		return out
	var pos := player.global_position
	var inside: bool = main.is_indoors(pos)
	var muffle := 0.25 if inside else 1.0
	var daylight: float = main.day_night.daylight
	var weather: Weather = main.weather
	var raining := weather.rain if weather else 0.0
	var windy := weather.wind if weather else 0.0
	out["birds_day"] = smoothstep(0.3, 0.8, daylight) * (1.0 - raining * 0.8) * 0.55 * muffle
	out["crickets_night"] = (1.0 - smoothstep(0.05, 0.4, daylight)) * (1.0 - raining * 0.7) * 0.45 * muffle
	out["waves"] = _shore_closeness(pos) * 0.8 * muffle
	var height_above: float = pos.y - (main.world.island.height_at(pos.x, pos.z) if main.world else 0.0)
	var up_high := clampf((height_above - 3.0) / 12.0, 0.0, 1.0)
	var gliding := 1.0 if player.get("gliding") else 0.0
	out["wind"] = clampf(windy * 0.6 + up_high * 0.4 + gliding * 0.6, 0.0, 1.0) * (0.35 if inside else 1.0)
	out["rain"] = raining * (0.4 if inside else 1.0)
	return out


## 1 on the beach, fading to 0 about 60 m inland.
func _shore_closeness(pos: Vector3) -> float:
	if main.world == null:
		return 0.0
	var island: Island = main.world.island
	var nearest := 999.0
	for k in 12:
		var dir := Vector2.from_angle(k * TAU / 12.0)
		for dist: float in [8.0, 20.0, 40.0, 60.0]:
			var p := Vector2(pos.x, pos.z) + dir * dist
			if island.height_at(p.x, p.y) < Island.SEA_LEVEL:
				nearest = minf(nearest, dist)
				break
	if island.height_at(pos.x, pos.z) < Island.SEA_LEVEL + 0.5:
		nearest = 0.0
	return clampf(1.0 - (nearest - 8.0) / 52.0, 0.0, 1.0)


func _mix(step: float) -> void:
	var wanted := targets()
	for sound: String in AMBIENT:
		var amount: float = move_toward(_levels[sound], wanted[sound], step * 0.5)
		_levels[sound] = amount
		var player: AudioStreamPlayer = _ambient[sound]
		if amount > 0.005:
			player.volume_db = linear_to_db(amount)
			if not player.playing:
				player.play(randf() * 20.0)
		elif player.playing:
			player.stop()


func level(sound: String) -> float:
	return _levels.get(sound, 0.0)


func stop_all() -> void:
	_music.stop()
	for sound: String in AMBIENT:
		_ambient[sound].stop()
