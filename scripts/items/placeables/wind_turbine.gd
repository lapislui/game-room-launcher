extends Placeable
## A small wind turbine on a pole: a little power, all the time.

const OUTPUT := 0.35

var _rotor: Node3D


func build_look() -> void:
	var white := Build.material(Color(0.92, 0.93, 0.95), 0.4)
	add_child(Build.cylinder_mesh(0.05, 2.4, white, Vector3(0, 1.2, 0)))
	add_child(Build.box_mesh(Vector3(0.14, 0.14, 0.36), white, Vector3(0, 2.45, 0)))
	_rotor = Node3D.new()
	_rotor.position = Vector3(0, 2.45, 0.2)
	for k in 3:
		var blade := Build.box_mesh(Vector3(0.07, 0.75, 0.02), white, Vector3(0, 0.4, 0))
		var arm := Node3D.new()
		arm.rotation.z = k * TAU / 3.0
		arm.add_child(blade)
		_rotor.add_child(arm)
	add_child(_rotor)
	add_child(Build.cylinder_shape(0.12, 2.5, Vector3(0, 1.25, 0)))


func footprint() -> Vector3:
	return Vector3(0.3, 2.5, 0.3)


func _process(delta: float) -> void:
	_rotor.rotate_z(delta * 3.0)


func info() -> String:
	return "Wind turbine: always turning"
