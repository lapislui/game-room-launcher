extends "res://scripts/items/placeables/solar_lamp.gd"
## A lamp on a wall: works like the garden lamp (lights at night from a
## charged battery bank within 12 m).


func build_look() -> void:
	add_child(Build.box_mesh(Vector3(0.14, 0.24, 0.05), Build.material(Color(0.2, 0.22, 0.27), 0.5), Vector3(0, 0, 0.025)))
	add_child(Build.box_mesh(Vector3(0.03, 0.03, 0.14), Build.material(Color(0.2, 0.22, 0.27), 0.5), Vector3(0, 0.02, 0.1)))
	_bulb = Build.glow_material(Color(1.0, 0.85, 0.55), 0.0)
	add_child(Build.sphere_mesh(0.07, _bulb, Vector3(0, -0.02, 0.19)))
	_light = OmniLight3D.new()
	_light.position = Vector3(0, -0.02, 0.3)
	_light.light_color = Color(1.0, 0.82, 0.55)
	_light.light_energy = 1.0
	_light.omni_range = 4.5
	_light.visible = false
	add_child(_light)
	add_child(Build.box_shape(Vector3(0.16, 0.26, 0.28), Vector3(0, 0, 0.13)))


func mount() -> String:
	return "wall"


func footprint() -> Vector3:
	return Vector3(0.16, 0.26, 0.28)


func info() -> String:
	return "Wall lamp: %s" % ("on" if lit else "off (needs night and a charged battery bank nearby)")
