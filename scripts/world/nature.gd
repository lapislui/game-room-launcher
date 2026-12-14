class_name Nature
extends Node3D
## Trees, rocks, bushes and ferns scattered over the island. Low-poly trees
## are built here (bark and leaf textures from Poly Haven); rocks, shrubs and
## ferns are Poly Haven models. Everything is drawn with MultiMeshes in 60 m
## chunks, so the island costs a few draw calls per chunk, and far chunks are
## skipped entirely. Graphics modes thin the instances out and pull the draw
## distance in (set_quality).

const CHUNK := 60.0
const TREE_SPACING := 5.5  # candidate grid for trees; noise decides which grow

var _chunks := {}  # Vector2i -> Node3D
var _multimeshes: Array[MultiMeshInstance3D] = []
var _instance_totals := {}  # MultiMeshInstance3D -> full instance count
var _island: Island


func build(island: Island) -> void:
	name = "Nature"
	_island = island
	var kinds := {
		"broadleaf": _broadleaf_mesh(),
		"pine": _pine_mesh(),
		"rock": _model_mesh("rock_07"),
		"shrub": _model_mesh("shrub_03"),
		"fern": _model_mesh("fern_02"),
	}
	var spots := {}  # kind -> {chunk: [Transform3D]}
	for kind in kinds:
		spots[kind] = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var forest := FastNoiseLite.new()
	forest.seed = 11
	forest.frequency = 0.02
	var x := Island.ORIGIN.x
	while x < Island.ORIGIN.x + Island.SIZE:
		var z := Island.ORIGIN.y
		while z < Island.ORIGIN.y + Island.SIZE:
			var px := x + rng.randf_range(-2.5, 2.5)
			var pz := z + rng.randf_range(-2.5, 2.5)
			z += TREE_SPACING
			if island.is_built_or_beach(px, pz) or _slope(px, pz) > 0.55:
				continue
			var y := island.height_at(px, pz)
			var density := forest.get_noise_2d(px, pz)  # -1..1: woods where high
			var roll := rng.randf()
			var yaw := rng.randf_range(0.0, TAU)
			var kind := ""
			var size := 1.0
			if density > -0.15 and roll < 0.8:
				kind = "pine" if (y > 6.0 or roll < 0.35) else "broadleaf"
				size = rng.randf_range(0.8, 1.35)
			elif roll < 0.12:
				kind = "broadleaf"
				size = rng.randf_range(0.8, 1.2)
			elif roll < 0.2:
				kind = "rock"
				size = rng.randf_range(5.0, 11.0)
			elif roll < 0.42:
				kind = "shrub"
				size = rng.randf_range(2.6, 4.0)
			elif roll < 0.55 and density > -0.2:
				kind = "fern"
				size = rng.randf_range(0.9, 1.4)
			if kind.is_empty():
				continue
			var sink := 0.25 * size if kind == "rock" else 0.05
			var xform := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), Vector3(px, y - sink, pz))
			var key := Vector2i(floori(px / CHUNK), floori(pz / CHUNK))
			if not spots[kind].has(key):
				spots[kind][key] = []
			spots[kind][key].append(xform)
		x += TREE_SPACING

	var collision := StaticBody3D.new()
	collision.name = "TreeTrunks"
	add_child(collision)
	for kind in kinds:
		for key in spots[kind]:
			var list: Array = spots[kind][key]
			list.shuffle()  # so "show the first N" thins evenly
			var multimesh := MultiMesh.new()
			multimesh.transform_format = MultiMesh.TRANSFORM_3D
			multimesh.mesh = kinds[kind]
			multimesh.instance_count = list.size()
			for k in list.size():
				multimesh.set_instance_transform(k, list[k])
				if kind in ["broadleaf", "pine"]:
					var t: Transform3D = list[k]
					collision.add_child(Build.cylinder_shape(0.25 * t.basis.get_scale().x, 3.0, t.origin + Vector3(0, 1.5, 0)))
				elif kind == "rock":
					var t: Transform3D = list[k]
					collision.add_child(Build.box_shape(Vector3(1.2, 1.0, 2.2) * t.basis.get_scale().x / 8.0, t.origin + Vector3(0, 0.5 * t.basis.get_scale().x / 8.0, 0)))
			var node := MultiMeshInstance3D.new()
			node.name = "%s_%d_%d" % [kind, key.x, key.y]
			node.multimesh = multimesh
			node.set_meta("kind", kind)
			_chunk(key).add_child(node)
			_multimeshes.append(node)
			_instance_totals[node] = list.size()
	set_quality("battery")


## density: share of instances drawn; distance: how far chunks are drawn.
func set_quality(mode: String) -> void:
	var density: float = {"battery": 0.55, "balanced": 0.85, "high": 1.0}.get(mode, 0.55)
	var distance: float = {"battery": 110.0, "balanced": 200.0, "high": 320.0}.get(mode, 110.0)
	var small_distance: float = {"battery": 35.0, "balanced": 60.0, "high": 90.0}.get(mode, 35.0)
	for node in _multimeshes:
		var kind: String = node.get_meta("kind")
		var small := kind in ["shrub", "fern"]
		node.multimesh.visible_instance_count = int(ceil(_instance_totals[node] * density))
		node.visibility_range_end = small_distance if small else distance
		node.visibility_range_end_margin = 10.0
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		var shadows := mode != "battery" and not small
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func instance_count(kind: String) -> int:
	var total := 0
	for node in _multimeshes:
		if node.get_meta("kind") == kind:
			total += node.multimesh.instance_count
	return total


func _chunk(key: Vector2i) -> Node3D:
	if not _chunks.has(key):
		var node := Node3D.new()
		node.name = "Chunk_%d_%d" % [key.x, key.y]
		add_child(node)
		_chunks[key] = node
	return _chunks[key]


func _slope(x: float, z: float) -> float:
	var dx := _island.height_at(x + 1.0, z) - _island.height_at(x - 1.0, z)
	var dz := _island.height_at(x, z + 1.0) - _island.height_at(x, z - 1.0)
	return Vector2(dx, dz).length() / 2.0


# ---------------------------------------------------------------- meshes

## A rounded deciduous tree: trunk and three leafy blobs.
func _broadleaf_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12
	trunk.bottom_radius = 0.22
	trunk.height = 3.0
	trunk.radial_segments = 7
	trunk.rings = 1
	_append(mesh, [[trunk, Transform3D(Basis(), Vector3(0, 1.5, 0))]], Materials.surface("bark"))
	var blobs := []
	for spec in [[Vector3(0, 3.6, 0), 1.7], [Vector3(0.8, 3.1, 0.3), 1.2], [Vector3(-0.6, 3.2, -0.5), 1.25], [Vector3(0.1, 4.5, -0.1), 1.1]]:
		var blob := SphereMesh.new()
		blob.radius = spec[1]
		blob.height = spec[1] * 1.7
		blob.radial_segments = 9
		blob.rings = 5
		blobs.append([blob, Transform3D(Basis(), spec[0])])
	_append(mesh, blobs, Materials.surface("leaves"))
	return mesh


## A fir: trunk and three stacked cones.
func _pine_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.08
	trunk.bottom_radius = 0.2
	trunk.height = 2.2
	trunk.radial_segments = 6
	trunk.rings = 1
	_append(mesh, [[trunk, Transform3D(Basis(), Vector3(0, 1.1, 0))]], Materials.surface("bark"))
	var cones := []
	for spec in [[1.7, 2.6, 2.4], [1.3, 2.3, 3.8], [0.9, 2.0, 5.1]]:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = spec[0]
		cone.height = spec[1]
		cone.radial_segments = 8
		cone.rings = 1
		cones.append([cone, Transform3D(Basis(), Vector3(0, spec[2], 0))])
	_append(mesh, cones, Materials.surface("pine_needles"))
	return mesh


## Adds the primitives, moved into place, as one surface with one material.
static func _append(mesh: ArrayMesh, parts: Array, mat: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in parts:
		var primitive: PrimitiveMesh = part[0]
		var arrays := primitive.get_mesh_arrays()
		var piece := ArrayMesh.new()
		piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		tool.append_from(piece, 0, part[1])
	tool.set_material(mat)
	tool.commit(mesh)


## The first mesh inside a Poly Haven model (its materials come with it).
static func _model_mesh(model_name: String) -> Mesh:
	var node := Materials.model(model_name)
	var found := node.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else BoxMesh.new()
	node.free()
	return mesh
