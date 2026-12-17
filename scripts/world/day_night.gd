class_name DayNight
extends Node3D
## The sun and moon going round, and the sky, outdoor light and fog following
## them. One in-game day lasts DAY_MINUTES real minutes. Only the outside world
## is lit by the sun and moon (render layer 3, OUTSIDE): the rooms keep their
## own lamps and neon, and the house walls would let sunlight leak in otherwise.

signal night_changed(is_night: bool)

const OUTSIDE := 4  # render layer 3: terrain, house exterior, town, trees
const DAY_MINUTES := 24.0  # one game hour per real minute

## 0..24
var hour := 17.0
var paused := false
var is_night := false
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var sky_material := ProceduralSkyMaterial.new()
var env: Environment
## Daylight 0 (night) .. 1 (midday), for the outdoor ambient light.
var daylight := 1.0
## From the weather (0..1): grey skies and a weaker sun; fog pulls the view in.
var overcast := 0.0
var fog_amount := 0.0
## The view distance's fog, set by the graphics mode; fog shortens it.
var fog_begin := 100.0
var fog_end := 280.0
var _refresh := 0.0


func setup(environment: Environment) -> void:
	env = environment
	name = "DayNight"
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_cull_mask = OUTSIDE
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 60.0
	sun.shadow_blur = 1.5
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_cull_mask = OUTSIDE
	moon.light_color = Color(0.55, 0.65, 1.0)
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(moon)

	sky_material.sun_angle_max = 8.0
	sky_material.sun_curve = 0.08
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL  # cheap: the sky changes slowly
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_curve = 1.4
	env.fog_sky_affect = 0.0
	_update()


func _process(delta: float) -> void:
	if not paused:
		hour = fposmod(hour + delta * 24.0 / (DAY_MINUTES * 60.0), 24.0)
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 0.25
		_update()


func set_hour(value: float) -> void:
	hour = fposmod(value, 24.0)
	_update()


## Sun height: 1 at noon, 0 at 6:00 and 18:00, -1 at midnight.
func sun_height() -> float:
	return sin((hour - 6.0) / 24.0 * TAU)


func _update() -> void:
	var angle := (hour - 6.0) / 24.0 * TAU  # 0 at sunrise, PI at sunset
	# The sun rises in the east (+x), crosses the south sky, sets in the west.
	sun.rotation = Vector3(-angle, PI / 2.0 + 0.35, 0.0)
	moon.rotation = Vector3(-angle - PI, PI / 2.0 + 0.35, 0.0)
	var height := sun_height()
	daylight = smoothstep(-0.12, 0.35, height)
	var golden := 1.0 - smoothstep(0.0, 0.35, absf(height))  # near the horizon
	sun.light_energy = smoothstep(-0.05, 0.15, height) * 1.25 * (1.0 - overcast * 0.65)
	sun.light_color = Color(1.0, 0.96, 0.9).lerp(Color(1.0, 0.55, 0.28), golden)
	sun.visible = height > -0.08
	moon.light_energy = (1.0 - smoothstep(-0.2, 0.05, height)) * 0.32
	moon.visible = height < 0.08

	var day_top := Color(0.22, 0.42, 0.82)
	var day_horizon := Color(0.62, 0.74, 0.9)
	var dusk_top := Color(0.2, 0.2, 0.45)
	var dusk_horizon := Color(1.0, 0.5, 0.28)
	var night_top := Color(0.01, 0.015, 0.05)
	var night_horizon := Color(0.05, 0.07, 0.15)
	var top := night_top.lerp(day_top, daylight).lerp(dusk_top, golden * 0.6)
	var horizon := night_horizon.lerp(day_horizon, daylight).lerp(dusk_horizon, golden * 0.75)
	var grey := Color(0.5, 0.53, 0.58) * lerpf(0.12, 1.0, daylight)
	top = top.lerp(grey * 0.85, overcast * 0.8)
	horizon = horizon.lerp(grey, overcast * 0.7)
	sky_material.sky_top_color = top
	sky_material.sky_horizon_color = horizon
	# Below the horizon you're looking at far-off sea (high up on a hill or a
	# paraglider), so the sky's lower half is sea-coloured, not a grey band.
	var sea := Color(0.16, 0.36, 0.52).lerp(Color(0.03, 0.06, 0.12), 1.0 - daylight)
	sky_material.ground_horizon_color = horizon.lerp(sea, 0.5)
	sky_material.ground_bottom_color = sea
	sky_material.sky_energy_multiplier = lerpf(0.25, 1.0, daylight)
	env.fog_light_color = horizon
	env.fog_light_energy = lerpf(0.3, 1.0, daylight)
	env.fog_depth_begin = lerpf(fog_begin, 4.0, fog_amount)
	env.fog_depth_end = lerpf(fog_end, 70.0, fog_amount)

	var night := height < -0.05
	if night != is_night:
		is_night = night
		night_changed.emit(night)


## The light outside, for the outdoor half of the ambient blend.
func outdoor_ambient() -> Array:
	var color := Color(0.3, 0.36, 0.6).lerp(Color(0.62, 0.7, 0.85), daylight)
	return [color.lerp(Color(0.55, 0.58, 0.64), overcast * 0.5), lerpf(0.28, 0.6, daylight) * (1.0 - overcast * 0.2)]  # moonlit nights, not pitch black
