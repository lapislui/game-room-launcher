extends Placeable
## A garden lamp: comes on at night if a battery bank within reach has charge.

const DRAW := 0.12  # units a second while lit

var lit := false
var _bulb: StandardMaterial3D
var _light: OmniLight3D


func build_look() -> void:
	var post := Build.material(Color(0.15, 0.16, 0.18), 0.5)
	add_child(Build.cylinder_mesh(0.035, 0.75, post, Vector3(0, 0.375, 0)))
	_bulb = Build.glow_material(Color(1.0, 0.85, 0.55), 0.0)
	add_child(Build.sphere_mesh(0.09, _bulb, Vector3(0, 0.82, 0)))
	add_child(Build.box_mesh(Vector3(0.2, 0.03, 0.2), Build.material(Color(0.1, 0.2, 0.45), 0.2, 0.5), Vector3(0, 0.93, 0)))
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.85, 0)
	_light.light_color = Color(1.0, 0.82, 0.55)
	_light.light_energy = 1.2
	_light.omni_range = 5.0
	_light.visible = false
	add_child(_light)
	add_child(Build.cylinder_shape(0.12, 0.95, Vector3(0, 0.475, 0)))


func footprint() -> Vector3:
	return Vector3(0.25, 0.95, 0.25)


func set_lit(on: bool) -> void:
	lit = on
	_light.visible = on
	_bulb.emission_energy_multiplier = 1.6 if on else 0.0


func info() -> String:
	return "Garden lamp: %s" % ("on" if lit else "off (needs night and a charged battery bank nearby)")
