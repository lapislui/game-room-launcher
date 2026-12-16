class_name Build
extends RefCounted
## Small helpers for building geometry in code: materials, box meshes and
## collision shapes. Used by the room and by every prop.


static func material(color: Color, roughness := 0.8, metallic := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


static func glow_material(color: Color, energy := 1.5) -> StandardMaterial3D:
	var mat := material(color, 0.4)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat


static func box_mesh(size: Vector3, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.rotation = rot
	return instance


static func box_shape(size: Vector3, pos := Vector3.ZERO) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = pos
	return collision


## Adds a solid box (mesh + collision) to a body, positioned in the body's space.
static func add_box(body: Node3D, size: Vector3, pos: Vector3, mat: Material, solid := true) -> MeshInstance3D:
	var mesh := box_mesh(size, mat, pos)
	body.add_child(mesh)
	if solid:
		body.add_child(box_shape(size, pos))
	return mesh


static func static_box(node_name: String, size: Vector3, pos: Vector3, color: Color, roughness := 0.85) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	add_box(body, size, Vector3.ZERO, material(color, roughness))
	return body


## Like static_box, with a ready-made material (a textured surface from Materials).
static func static_box_mat(node_name: String, size: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	add_box(body, size, Vector3.ZERO, mat)
	return body


## A static body around a model: the model for looks, a box for collision.
## The box is size, standing on the origin (bottom at y = 0).
static func model_body(node_name: String, model: Node3D, size: Vector3, box_offset := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.add_child(model)
	body.add_child(box_shape(size, Vector3(0, size.y / 2.0, 0) + box_offset))
	return body


static func cylinder_mesh(radius: float, height: float, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.material = mat
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	return instance


static func cylinder_shape(radius: float, height: float, pos := Vector3.ZERO) -> CollisionShape3D:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = pos
	return collision


## Turns a node so its +Z side faces `target` (flat, around the Y axis only).
static func yaw_towards(from: Vector3, target: Vector3) -> float:
	var dir := target - from
	return atan2(dir.x, dir.z)


static func sphere_mesh(radius: float, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	mesh.material = mat
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	return instance
