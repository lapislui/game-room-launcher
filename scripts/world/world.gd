class_name World
extends Node3D
## Everything outside the house: the island, the sea, the house's outside,
## the yard and garage, the road, the town, trees and rocks. All of it sits on
## render layer 3 (DayNight.OUTSIDE), the only layer the sun and moon light.

const TerrainShader := preload("res://shaders/terrain.gdshader")
const SeaShader := preload("res://shaders/sea.gdshader")

var island: Island
## Lamps that come on at night (street lamps, porch light, town windows).
var night_lights: Array[Node3D] = []


func build(house: HouseExterior) -> void:
	name = "World"
	island = Island.new()
	_build_terrain()
	_build_sea()
	_build_boundary()
	house.build(self)
	Town.new().build(self)
	_set_outside_layer(self)


func set_night(night: bool) -> void:
	for node in night_lights:
		if is_instance_valid(node):
			node.visible = night


# ---------------------------------------------------------------- terrain

func _build_terrain() -> void:
	var n := island.verts_per_side
	var step := Island.STEP
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	verts.resize(n * n)
	normals.resize(n * n)
	for j in n:
		for i in n:
			var x := Island.ORIGIN.x + i * step
			var z := Island.ORIGIN.y + j * step
			var k := j * n + i
			verts[k] = Vector3(x, island.heights[k], z)
			var hl := island.heights[j * n + maxi(i - 1, 0)]
			var hr := island.heights[j * n + mini(i + 1, n - 1)]
			var hd := island.heights[maxi(j - 1, 0) * n + i]
			var hu := island.heights[mini(j + 1, n - 1) * n + i]
			normals[k] = Vector3(hl - hr, 2.0 * step, hd - hu).normalized()
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			indices.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mat := ShaderMaterial.new()
	mat.shader = TerrainShader
	for layer in [["grass", "leafy_grass"], ["sand", "coast_sand_01"], ["rock", "aerial_rocks_02"]]:
		mat.set_shader_parameter(layer[0] + "_albedo", load(Materials.TEXTURE_DIR % [layer[1], "albedo"]))
		mat.set_shader_parameter(layer[0] + "_normal", load(Materials.TEXTURE_DIR % [layer[1], "normal"]))
	mat.set_shader_parameter("sea_level", Island.SEA_LEVEL)
	mesh.surface_set_material(0, mat)

	var body := StaticBody3D.new()
	body.name = "Terrain"
	var instance := MeshInstance3D.new()
	instance.name = "TerrainMesh"
	instance.mesh = mesh
	body.add_child(instance)
	# Collision: a height map shape, scaled up by the grid step (uniformly,
	# so heights are stored divided by it).
	var shape := HeightMapShape3D.new()
	shape.map_width = n
	shape.map_depth = n
	var scaled := PackedFloat32Array()
	scaled.resize(n * n)
	for k in n * n:
		scaled[k] = island.heights[k] / step
	shape.map_data = scaled
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.scale = Vector3.ONE * step
	collision.position = Vector3(Island.ORIGIN.x + Island.SIZE / 2.0, 0.0, Island.ORIGIN.y + Island.SIZE / 2.0)
	body.add_child(collision)
	add_child(body)


func _build_sea() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(3000, 3000)
	var mat := ShaderMaterial.new()
	mat.shader = SeaShader
	var ripples := NoiseTexture2D.new()
	ripples.width = 256
	ripples.height = 256
	ripples.seamless = true
	ripples.as_normal_map = true
	ripples.bump_strength = 6.0
	var noise := FastNoiseLite.new()
	noise.frequency = 0.04
	ripples.noise = noise
	mat.set_shader_parameter("ripples", ripples)
	plane.material = mat
	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	sea.mesh = plane
	sea.position = Vector3(Island.CENTER.x, Island.SEA_LEVEL, Island.CENTER.y)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)


## Invisible walls out in the water so nobody walks off the edge of the world.
func _build_boundary() -> void:
	var body := StaticBody3D.new()
	body.name = "Boundary"
	var radius := Island.RADIUS + 30.0
	var count := 64
	for k in count:
		var angle := TAU * k / count
		var shape := Build.box_shape(Vector3(2.0, 30.0, TAU * radius / count + 2.0))
		shape.position = Vector3(Island.CENTER.x + cos(angle) * radius, 5.0, Island.CENTER.y + sin(angle) * radius)
		shape.rotation.y = -angle
		body.add_child(shape)
	add_child(body)


static func _set_outside_layer(node: Node) -> void:
	if node is VisualInstance3D and not node is Light3D:
		(node as VisualInstance3D).layers = DayNight.OUTSIDE
	for child in node.get_children():
		_set_outside_layer(child)
