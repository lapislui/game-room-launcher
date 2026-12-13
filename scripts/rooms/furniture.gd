class_name Furniture
extends RefCounted
## Furniture shared by both rooms: built from boxes with photo textures, or
## CC0 models from Poly Haven (see CREDITS.md).

const DrawerScript := preload("res://scripts/props/drawer.gd")


## A cabinet with working drawers (a dresser, or a nightstand with one drawer).
## Front faces +Z of `xform`. Returns the drawers, top one first.
static func drawer_unit(parent: Node3D, node_name: String, xform: Transform3D, drawer_count: int) -> Array[AnimatableBody3D]:
	var unit := Node3D.new()
	unit.name = node_name
	unit.transform = xform
	parent.add_child(unit)

	var height := 0.17 + 0.25 * drawer_count
	var frame := StaticBody3D.new()
	frame.name = "Frame"
	var mat := Materials.surface("furniture_wood")
	Build.add_box(frame, Vector3(0.03, height, 0.5), Vector3(-0.365, height / 2.0, 0), mat)
	Build.add_box(frame, Vector3(0.03, height, 0.5), Vector3(0.365, height / 2.0, 0), mat)
	Build.add_box(frame, Vector3(0.76, 0.03, 0.5), Vector3(0, height + 0.015, 0), mat)
	Build.add_box(frame, Vector3(0.76, 0.04, 0.5), Vector3(0, 0.02, 0), mat)
	Build.add_box(frame, Vector3(0.76, height, 0.02), Vector3(0, height / 2.0, -0.24), mat)
	unit.add_child(frame)

	var drawers: Array[AnimatableBody3D] = []
	for i in drawer_count:
		var drawer: AnimatableBody3D = DrawerScript.new()
		drawer.name = "Drawer%d" % i
		drawer.setup(Color(1.15, 1.08, 1.0))
		drawer.position = Vector3(0, height - 0.15 - 0.25 * i, 0.02)
		unit.add_child(drawer)
		drawers.append(drawer)
	return drawers


## Top surface height of a drawer unit with this many drawers.
static func drawer_unit_top(drawer_count: int) -> float:
	return 0.17 + 0.25 * drawer_count + 0.03


## Where something resting on the floor of a drawer sits, in the unit's space.
static func in_drawer(drawers: Array[AnimatableBody3D], index: int, offset: Vector3) -> Vector3:
	return drawers[index].position + Vector3(0, -DrawerScript.SIZE.y / 2.0 + 0.01, 0) + offset


## A potted plant model (potted_plant_01: tall, _02: bushy, _04: small succulent).
static func plant(parent: Node3D, pos: Vector3, model_name := "potted_plant_01", yaw := 0.0, solid := true) -> void:
	var plant_root := StaticBody3D.new()
	plant_root.name = model_name.to_pascal_case()
	plant_root.position = pos
	plant_root.rotation.y = yaw
	plant_root.add_child(Materials.model(model_name))
	if solid:
		plant_root.add_child(Build.cylinder_shape(0.22, 0.6, Vector3(0, 0.3, 0)))
	parent.add_child(plant_root)


static func rug(parent: Node3D, center: Vector3, size: Vector2, mat: Material, border: Color) -> void:
	var rug_root := Node3D.new()
	rug_root.name = "Rug"
	rug_root.position = center
	rug_root.add_child(Build.box_mesh(Vector3(size.x, 0.012, size.y), Build.material(border, 1.0), Vector3(0, 0.006, 0)))
	rug_root.add_child(Build.box_mesh(Vector3(size.x - 0.2, 0.014, size.y - 0.2), mat, Vector3(0, 0.007, 0)))
	parent.add_child(rug_root)


## A decoration model with no collision (wall clocks, dartboards, desk clutter).
static func decor(parent: Node3D, model_name: String, xform: Transform3D, scale := 1.0) -> Node3D:
	var node := Materials.model(model_name, scale)
	node.transform = xform * Transform3D(Basis().scaled(Vector3.ONE * scale), Vector3.ZERO)
	parent.add_child(node)
	return node


## A framed picture on a wall, facing +Z of `xform`. Returns the picture's
## material so its texture can be swapped (the game room shows recent covers).
static func poster(parent: Node3D, xform: Transform3D, size: Vector2, art: Texture2D) -> StandardMaterial3D:
	var poster_root := Node3D.new()
	poster_root.name = "Poster"
	poster_root.transform = xform
	poster_root.add_child(Build.box_mesh(Vector3(size.x + 0.06, size.y + 0.06, 0.03), Build.material(Color(0.05, 0.05, 0.05), 0.5)))
	var quad := QuadMesh.new()
	quad.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = art
	mat.roughness = 0.6
	quad.material = mat
	var picture := MeshInstance3D.new()
	picture.mesh = quad
	picture.position = Vector3(0, 0, 0.016)
	poster_root.add_child(picture)
	parent.add_child(poster_root)
	return mat


## A two-colour diagonal gradient, used as placeholder poster art.
static func gradient_art(from: Color, to: Color) -> Texture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, from)
	gradient.set_color(1, to)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(1, 1)
	texture.width = 128
	texture.height = 192
	return texture


static func small_item(parent: Node3D, node_name: String, label: String, is_round: bool, size: Vector3, color: Color, xform: Transform3D) -> Pickable:
	var item := Pickable.new()
	item.name = node_name
	item.display_name = label
	item.mass = 0.3
	item.continuous_cd = true
	item.transform = xform
	var mat := Build.material(color, 0.5)
	if is_round:
		item.add_child(Build.cylinder_mesh(size.x / 2.0, size.y, mat))
		item.add_child(Build.cylinder_shape(size.x / 2.0, size.y))
	else:
		Build.add_box(item, size, Vector3.ZERO, mat)
	parent.add_child(item)
	return item


## A lamp: base, shade, and a warm light in the given group.
static func lamp(parent: Node3D, pos: Vector3, light_group: String, floor_lamp := false) -> void:
	var lamp_root := StaticBody3D.new()
	lamp_root.name = "Lamp"
	lamp_root.position = pos
	var metal := Build.material(Color(0.15, 0.15, 0.16), 0.4, 0.6)
	var height := 1.5 if floor_lamp else 0.32
	lamp_root.add_child(Build.cylinder_mesh(0.12 if floor_lamp else 0.07, 0.02, metal, Vector3(0, 0.01, 0)))
	lamp_root.add_child(Build.cylinder_mesh(0.012, height, metal, Vector3(0, height / 2.0, 0)))
	var shade := CylinderMesh.new()
	shade.top_radius = 0.1 if floor_lamp else 0.07
	shade.bottom_radius = 0.2 if floor_lamp else 0.12
	shade.height = 0.25 if floor_lamp else 0.16
	shade.material = Build.glow_material(Color(1.0, 0.85, 0.6), 0.6)
	var shade_mesh := MeshInstance3D.new()
	shade_mesh.mesh = shade
	shade_mesh.position = Vector3(0, height + 0.05, 0)
	lamp_root.add_child(shade_mesh)
	lamp_root.add_child(Build.cylinder_shape(0.12, height + 0.2, Vector3(0, (height + 0.2) / 2.0, 0)))
	var light := OmniLight3D.new()
	light.position = Vector3(0, height, 0)
	light.light_color = Color(1.0, 0.78, 0.5)
	light.light_energy = 1.1
	light.omni_range = 4.0
	light.shadow_enabled = true
	light.add_to_group(light_group)
	lamp_root.add_child(light)
	parent.add_child(lamp_root)
