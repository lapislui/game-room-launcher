extends MeshInstance3D
## A strip of RGB LEDs: a thin glowing bar. Either set to one colour (it
## breathes gently), or cycling through the rainbow: strips share one clock,
## and each starts at its own point on the colour wheel (phase), so the room
## flows around instead of blinking in sync. Optionally carries coloured
## lights spread along it that wash the wall below with its colour.

const CYCLE_SECONDS := 12.0

## Decorative lights that "battery" graphics switches off.
const FX_LIGHTS := "fx_lights"

var phase := 0.0
var brightness := 3.0
## Alpha 0 = cycle the rainbow.
var fixed_color := Color(0, 0, 0, 0)
var _material: StandardMaterial3D
var _lights: Array[SpotLight3D] = []


## length along local X. Call before adding to the tree.
## light_mask: which render layers its lights reach (the game room's lights
## skip the bedroom's layer, so they don't shine through the shared wall).
func setup(length: float, strip_phase: float, with_light := false, color := Color(0, 0, 0, 0), light_energy := 0.9, light_mask := 0xFFFFF, light_range := 3.6) -> void:
	phase = strip_phase
	fixed_color = color
	var bar := BoxMesh.new()
	bar.size = Vector3(length, 0.02, 0.02)
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.emission_enabled = true
	bar.material = _material
	mesh = bar
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if with_light:
		# One spot per ~2.5 m, aimed down the wall, so the colour fades from
		# the ceiling towards the floor without lighting up the ceiling.
		var count := maxi(1, roundi(length / 2.5))
		for i in count:
			var light := SpotLight3D.new()
			light.spot_range = light_range
			light.spot_angle = 62.0
			light.spot_attenuation = 1.2
			light.light_energy = light_energy * 2.2
			light.position = Vector3(-length / 2.0 + length * (i + 0.5) / count, -0.05, 0.16)
			light.rotation.x = -PI / 2.0 + 0.32  # down, grazing the wall
			light.light_cull_mask = light_mask
			light.add_to_group(FX_LIGHTS)
			add_child(light)
			_lights.append(light)
	_apply(0.0)


func _ready() -> void:
	add_to_group("rgb")


func _process(_delta: float) -> void:
	_apply(Time.get_ticks_msec() / 1000.0)


func current_color() -> Color:
	return _material.albedo_color


func _apply(seconds: float) -> void:
	var color := fixed_color
	var breathe := 1.0
	if color.a == 0.0:
		color = Color.from_hsv(fposmod(seconds / CYCLE_SECONDS + phase, 1.0), 0.85, 1.0)
	else:
		breathe = 0.9 + 0.1 * sin(seconds * 0.8 + phase * TAU)
	_material.albedo_color = color
	_material.emission = color
	_material.emission_energy_multiplier = brightness * breathe
	for light in _lights:
		light.light_color = color
