extends MeshInstance3D
## A strip of RGB LEDs: a thin glowing bar whose colour cycles through the
## rainbow. Strips share one clock, and each starts at its own point on the
## colour wheel (phase), so the room flows around instead of blinking in sync.
## Optionally carries a coloured light so the glow really tints the walls.

const CYCLE_SECONDS := 12.0

var phase := 0.0
var brightness := 3.0
var _material: StandardMaterial3D
var _light: OmniLight3D


## length along local X. Call before adding to the tree.
func setup(length: float, strip_phase: float, with_light := false) -> void:
	phase = strip_phase
	var bar := BoxMesh.new()
	bar.size = Vector3(length, 0.02, 0.02)
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.emission_enabled = true
	bar.material = _material
	mesh = bar
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if with_light:
		_light = OmniLight3D.new()
		_light.omni_range = maxf(3.0, length * 0.9)
		_light.light_energy = 0.9
		_light.position = Vector3(0, -0.05, 0.1)
		add_child(_light)
	_apply(0.0)


func _ready() -> void:
	add_to_group("rgb")


func _process(_delta: float) -> void:
	_apply(Time.get_ticks_msec() / 1000.0)


func current_color() -> Color:
	return _material.albedo_color


func _apply(seconds: float) -> void:
	var color := Color.from_hsv(fposmod(seconds / CYCLE_SECONDS + phase, 1.0), 0.85, 1.0)
	_material.albedo_color = color
	_material.emission = color
	_material.emission_energy_multiplier = brightness
	if _light:
		_light.light_color = color
