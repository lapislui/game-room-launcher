class_name Weather
extends Node3D
## The weather: clear, cloudy, windy, foggy or rainy, changing every few game
## hours. It changes how things look and sound, and it does things:
## - rain waters planters outside and fills rain barrels five times faster
## - clouds and rain dim the sun, so solar panels give less
## - wind doubles what wind turbines make
## - fog pulls the view in close
## Rain falls round the camera when you're outside.

signal changed(kind: String)

const KINDS := ["clear", "cloudy", "windy", "fog", "rain"]
const WEIGHTS := [5.0, 3.0, 2.0, 1.2, 2.2]
const SAY := {
	"clear": "The sky's clearing up.",
	"cloudy": "Clouds are rolling in.",
	"windy": "The wind's picking up.",
	"fog": "A fog is settling over the island.",
	"rain": "It's starting to rain.",
}

var kind := "clear"
var hours_left := 4.0  # game hours until it changes
## How much of each, eased towards the current kind (0..1).
var overcast := 0.0
var rain := 0.0
var wind := 0.0
var fog := 0.0
var day_night: DayNight
var camera_source: Callable  # -> Camera3D
var is_outdoors: Callable  # (Vector3) -> bool
var _rain_fx: CPUParticles3D
var _last_hour := -1.0


func setup(dn: DayNight) -> void:
	name = "Weather"
	day_night = dn
	_rain_fx = CPUParticles3D.new()
	_rain_fx.name = "Rain"
	_rain_fx.emitting = false
	_rain_fx.amount = 900
	_rain_fx.lifetime = 0.9
	_rain_fx.local_coords = false
	_rain_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain_fx.emission_box_extents = Vector3(14, 0.5, 14)
	_rain_fx.direction = Vector3(0.08, -1, 0.04)
	_rain_fx.spread = 2.0
	_rain_fx.gravity = Vector3(0, -12, 0)
	_rain_fx.initial_velocity_min = 11.0
	_rain_fx.initial_velocity_max = 14.0
	_rain_fx.particle_flag_align_y = true
	var streak := QuadMesh.new()
	streak.size = Vector2(0.012, 0.45)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.75, 0.82, 0.95, 0.35)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	streak.material = mat
	_rain_fx.mesh = streak
	_rain_fx.layers = DayNight.OUTSIDE | 1 | 2
	add_child(_rain_fx)


## The next weather, by weight, never the same twice running.
func pick_next(rng_value: float) -> String:
	var total := 0.0
	for k in KINDS.size():
		if KINDS[k] != kind:
			total += WEIGHTS[k]
	var roll := rng_value * total
	for k in KINDS.size():
		if KINDS[k] == kind:
			continue
		roll -= WEIGHTS[k]
		if roll <= 0.0:
			return KINDS[k]
	return "clear"


func set_kind(new_kind: String, hours := -1.0, instant := false) -> void:
	kind = new_kind if KINDS.has(new_kind) else "clear"
	hours_left = hours if hours > 0.0 else randf_range(2.0, 6.0)
	if instant:
		var aim := targets()
		overcast = aim["overcast"]
		rain = aim["rain"]
		wind = aim["wind"]
		fog = aim["fog"]
		_apply()
		day_night._update()
	changed.emit(kind)


func targets() -> Dictionary:
	match kind:
		"cloudy":
			return {"overcast": 0.65, "rain": 0.0, "wind": 0.25, "fog": 0.1}
		"windy":
			return {"overcast": 0.3, "rain": 0.0, "wind": 1.0, "fog": 0.0}
		"fog":
			return {"overcast": 0.5, "rain": 0.0, "wind": 0.0, "fog": 1.0}
		"rain":
			return {"overcast": 0.9, "rain": 1.0, "wind": 0.45, "fog": 0.35}
	return {"overcast": 0.0, "rain": 0.0, "wind": 0.1, "fog": 0.0}


func _process(delta: float) -> void:
	if day_night == null:
		return
	if _last_hour < 0.0:
		_last_hour = day_night.hour
	var passed := fposmod(day_night.hour - _last_hour, 24.0)
	_last_hour = day_night.hour
	if passed < 3.0:  # (a big jump is sleeping: handled by advance())
		advance(passed)
	var aim := targets()
	var rate := delta * 0.08  # about 12 seconds to turn
	overcast = move_toward(overcast, aim["overcast"], rate)
	rain = move_toward(rain, aim["rain"], rate)
	wind = move_toward(wind, aim["wind"], rate)
	fog = move_toward(fog, aim["fog"], rate)
	_apply()


## Game hours passing (also called while you sleep).
func advance(hours: float) -> void:
	hours_left -= hours
	if hours_left <= 0.0:
		set_kind(pick_next(randf()))
		_last_hour = day_night.hour


func _apply() -> void:
	day_night.overcast = overcast
	day_night.fog_amount = fog
	var camera: Camera3D = camera_source.call() if camera_source.is_valid() else null
	var outside: bool = camera != null and (not is_outdoors.is_valid() or is_outdoors.call(camera.global_position))
	_rain_fx.emitting = rain > 0.3 and outside
	if camera:
		_rain_fx.global_position = camera.global_position + Vector3(0, 8, 0) - camera.global_basis.z * 4.0


func get_state() -> Dictionary:
	return {"kind": kind, "hours_left": hours_left}


func set_state(state: Dictionary) -> void:
	set_kind(str(state.get("kind", "clear")), float(state.get("hours_left", 4.0)), true)
