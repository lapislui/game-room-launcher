extends Placeable
## A tilted solar panel on a stand. Puts out up to PEAK units a second in full
## sun, into battery banks within reach (ItemSystems does the sums).

const PEAK := 1.0

var output := 0.0  # set by ItemSystems


func build_look() -> void:
	var frame := Materials.surface("metal", Color(0.75, 0.75, 0.8))
	var cells := StandardMaterial3D.new()
	cells.albedo_color = Color(0.08, 0.16, 0.42)
	cells.metallic = 0.6
	cells.roughness = 0.12
	add_child(Build.box_mesh(Vector3(0.08, 0.6, 0.08), frame, Vector3(0, 0.3, -0.15)))
	add_child(Build.box_mesh(Vector3(0.08, 0.35, 0.08), frame, Vector3(0, 0.175, 0.3)))
	var panel := Node3D.new()
	panel.position = Vector3(0, 0.55, 0.05)
	panel.rotation.x = -0.6  # tilted to the sky
	panel.add_child(Build.box_mesh(Vector3(1.2, 0.04, 0.8), frame))
	panel.add_child(Build.box_mesh(Vector3(1.14, 0.045, 0.74), cells))
	var lines := Build.material(Color(0.55, 0.65, 0.85), 0.4, 0.6)
	for k in range(1, 4):
		panel.add_child(Build.box_mesh(Vector3(0.01, 0.05, 0.74), lines, Vector3(-0.57 + 1.14 * k / 4.0, 0, 0)))
	panel.add_child(Build.box_mesh(Vector3(1.14, 0.05, 0.01), lines))
	add_child(panel)
	add_child(Build.box_shape(Vector3(1.2, 0.9, 0.8), Vector3(0, 0.45, 0)))


func footprint() -> Vector3:
	return Vector3(1.2, 0.9, 0.8)


func info() -> String:
	return "Solar panel: %s" % ("%d%% sun" % roundi(output / PEAK * 100.0) if output > 0.01 else "no sun")
