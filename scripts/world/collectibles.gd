class_name Collectibles
extends Node3D
## Thirty glowing seashells and gems hidden round the island: on the roofs,
## inside the hollow log, along the beaches, under the sea in the shallows,
## on hilltops, in the woods, in town. Walk into one to pick it up. Each one
## you find appears on the display shelf in the bedroom.
## Spots are worked out from the island itself (same island, same spots).

signal found(index: int, total_found: int)

const TOTAL := 30
const SHELL_COLOURS := [Color(1.0, 0.72, 0.78), Color(1.0, 0.9, 0.72), Color(0.85, 0.8, 1.0)]
const GEM_COLOURS := [Color(0.35, 0.95, 0.85), Color(0.6, 0.5, 1.0), Color(1.0, 0.45, 0.7), Color(0.5, 0.85, 1.0)]
const PICK_UP_DISTANCE := 1.2

var main: Node
var spots: Array[Vector3] = []
var taken := {}  # index -> true
var _pieces: Array[Node3D] = []
var _display: Array[Node3D] = []
var _clock := 0.0
var _check := 0.0
var ready_to_play := false


func _init(owner_main: Node) -> void:
	name = "Collectibles"
	main = owner_main


## Spots need the physics world (to find roofs), so they're placed a couple
## of physics frames after the island is built.
func place() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	spots = find_spots()
	for k in spots.size():
		var piece := make_piece(k, 1.0)
		piece.position = spots[k]
		add_child(piece)
		_pieces.append(piece)
		piece.visible = not taken.has(k)
	_build_display()
	ready_to_play = true


func is_gem(k: int) -> bool:
	return k % 3 == 1


func count() -> int:
	return taken.size()


func find_spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var island: Island = main.world.island
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var top_of := func(x: float, z: float, from_y := 30.0) -> float:
		var query := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, z), Vector3(x, -20, z))
		var hit := space.intersect_ray(query)
		return hit["position"].y if not hit.is_empty() else island.height_at(x, z)
	var g := HouseExterior.GARAGE
	var bed: Vector3 = main.bedroom.center
	var hollow: Node3D = main.find_child("HollowLog", true, false)
	# Hand-picked places.
	out.append(Vector3(g.get_center().x + 1.2, top_of.call(g.get_center().x + 1.2, g.get_center().y) + 0.45, g.get_center().y))  # garage roof
	out.append(Vector3(0.0, top_of.call(0.0, 0.0) + 0.45, 0.0))  # house roof, over the game room
	out.append(Vector3(bed.x, top_of.call(bed.x, bed.z) + 0.45, bed.z))  # house roof, over the bedroom
	if hollow:
		out.append(hollow.global_position + Vector3(0, 0.3, 0))  # inside the log
	out.append(Vector3(-10.0, 0.7, 9.2))  # by the fire pit
	out.append(Vector3(g.get_center().x, 1.25, g.position.y + 0.5))  # on the workbench
	out.append(Vector3(4.0, island.height_at(4.0, -9.0) + 0.5, -9.0))  # behind the house
	out.append(Vector3(101.0, island.height_at(101.0, 21.3) + 0.35, Town.ROAD_Z - 5.0))  # under a town bench
	out.append(Vector3(Town.STATION.end.x + 1.0, island.height_at(Town.STATION.end.x + 1.0, Town.STATION.get_center().y) + 0.5, Town.STATION.get_center().y))  # behind the fuel station
	out.append(Vector3(146.0, island.height_at(146.0, 26.0) + 0.5, 26.0))  # the end of the road
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261217
	# Along the beaches, all the way round.
	for k in 8:
		var angle := k * TAU / 8.0 + rng.randf_range(-0.2, 0.2)
		var dir := Vector2.from_angle(angle)
		for step in 400:
			var p := Island.CENTER + dir * step * 0.5
			var h := island.height_at(p.x, p.y)
			if h < Island.SEA_LEVEL + 0.6:
				out.append(Vector3(p.x, h + 0.5, p.y))
				break
	# In the shallows: swim down for these.
	for k in 3:
		var angle := k * TAU / 3.0 + 0.5
		var dir := Vector2.from_angle(angle)
		for step in 500:
			var p := Island.CENTER + dir * step * 0.5
			var h := island.height_at(p.x, p.y)
			if h < Island.SEA_LEVEL - 2.0:
				out.append(Vector3(p.x, h + 0.45, p.y))
				break
	# Hilltops: the highest points, well apart.
	var hills: Array[Vector3] = []
	for j in range(0, 200, 4):
		for i in range(0, 200, 4):
			var x := Island.ORIGIN.x + i * Island.STEP
			var z := Island.ORIGIN.y + j * Island.STEP
			var h := island.height_at(x, z)
			if h > 5.0 and not island.is_built_or_beach(x, z):
				hills.append(Vector3(x, h, z))
	hills.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y > b.y)
	var hill_count := 0
	for hill in hills:
		if hill_count >= 5:
			break
		var clear := true
		for other in out:
			if Vector2(other.x, other.z).distance_to(Vector2(hill.x, hill.z)) < 40.0:
				clear = false
		if clear:
			out.append(Vector3(hill.x, hill.y + 0.5, hill.z))
			hill_count += 1
	# The woods and meadows: anywhere on land, away from the rest.
	var tries := 0
	while out.size() < TOTAL and tries < 2000:
		tries += 1
		var p := Island.CENTER + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, Island.RADIUS - 20.0)
		var h := island.height_at(p.x, p.y)
		if h < 1.0 or island.is_built_or_beach(p.x, p.y):
			continue
		var clear := true
		for other in out:
			if Vector2(other.x, other.z).distance_to(p) < 25.0:
				clear = false
		if clear:
			out.append(Vector3(p.x, h + 0.5, p.y))
	return out


## A shell (pastel, ribbed) or a gem (faceted, brighter), glowing softly.
func make_piece(k: int, size: float) -> Node3D:
	var piece := Node3D.new()
	piece.name = "Gem%d" % k if is_gem(k) else "Shell%d" % k
	if is_gem(k):
		var colour: Color = GEM_COLOURS[k % GEM_COLOURS.size()]
		var gem := SphereMesh.new()
		gem.radius = 0.13 * size
		gem.height = 0.3 * size
		gem.radial_segments = 6
		gem.rings = 2
		gem.material = Build.glow_material(colour, 1.6)
		var mesh := MeshInstance3D.new()
		mesh.mesh = gem
		piece.add_child(mesh)
	else:
		var colour: Color = SHELL_COLOURS[k % SHELL_COLOURS.size()]
		var mat := Build.glow_material(colour, 0.9)
		var shell := Build.sphere_mesh(0.13 * size, mat)
		shell.scale = Vector3(1.0, 0.45, 0.9)
		piece.add_child(shell)
		for r in 5:
			var rib := Build.box_mesh(Vector3(0.015, 0.03, 0.12) * size, Build.glow_material(colour.darkened(0.25), 0.6),
				Vector3(0, 0.04 * size, -0.02 * size), Vector3(0, (r - 2) * 0.35, 0))
			piece.add_child(rib)
	for mesh: VisualInstance3D in piece.find_children("*", "VisualInstance3D", true, false):
		mesh.layers = 1 | 2 | DayNight.OUTSIDE
	return piece


func _process(delta: float) -> void:
	if not ready_to_play:
		return
	_clock += delta
	for k in _pieces.size():
		var piece := _pieces[k]
		if piece.visible:
			piece.rotation.y = _clock * 1.2 + k
			piece.position.y = spots[k].y + sin(_clock * 2.0 + k) * 0.06
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.1
	var player: Node3D = main.player
	var reach := player.global_position + Vector3(0, 0.5, 0)
	for k in spots.size():
		if not taken.has(k) and reach.distance_to(spots[k]) < PICK_UP_DISTANCE + 0.6:
			collect(k)


func collect(k: int) -> void:
	if taken.has(k):
		return
	taken[k] = true
	_pieces[k].visible = false
	_refresh_display()
	Sfx.play_at(main.player, "chime", -3.0, 1.5)
	var what := "a glowing gem" if is_gem(k) else "a glowing seashell"
	main.show_toast("Found %s!  (%d / %d)" % [what, count(), TOTAL])
	found.emit(k, count())


## A wall shelf in the bedroom (south wall, east of the window) with a cubby
## for each piece: empty until you find it.
func _build_display() -> void:
	var bed: Vector3 = main.bedroom.center
	var shelf := Node3D.new()
	shelf.name = "CollectionShelf"
	var right_of_window := bed.x + Bedroom.WINDOW_RIGHT + 0.15
	var wall_end := bed.x + Bedroom.SIZE.x / 2.0 - 0.15
	shelf.position = Vector3((right_of_window + wall_end) / 2.0, 1.1, bed.z + Bedroom.SIZE.z / 2.0 - 0.1)
	shelf.rotation.y = PI  # facing into the room
	main.bedroom.add_child(shelf)
	var width := wall_end - right_of_window
	var wood := Materials.surface("fence_wood", Color(0.9, 0.75, 0.6))
	for row in 4:
		shelf.add_child(Build.box_mesh(Vector3(width, 0.025, 0.16), wood, Vector3(0, row * 0.27, 0)))
	for side: float in [-width / 2.0, width / 2.0]:
		shelf.add_child(Build.box_mesh(Vector3(0.025, 0.83, 0.16), wood, Vector3(side, 0.4, 0)))
	var label := Label3D.new()
	label.name = "Count"
	label.font_size = 40
	label.pixel_size = 0.003
	label.outline_size = 8
	label.position = Vector3(0, 0.93, 0.02)
	shelf.add_child(label)
	for k in TOTAL:
		var row := floori(k / 10.0)
		var col := k % 10
		var piece := make_piece(k, 0.55)
		piece.position = Vector3(-width / 2.0 + (col + 0.5) * width / 10.0, row * 0.27 + 0.07, 0)
		shelf.add_child(piece)
		_display.append(piece)
	for mesh: VisualInstance3D in shelf.find_children("*", "VisualInstance3D", true, false):
		mesh.layers = 2
	_refresh_display()


func _refresh_display() -> void:
	for k in _display.size():
		_display[k].visible = taken.has(k)
	var shelf: Node = main.bedroom.get_node_or_null("CollectionShelf")
	if shelf:
		(shelf.get_node("Count") as Label3D).text = "%d / %d found" % [count(), TOTAL]


func get_state() -> Array:
	return taken.keys()


func set_state(list: Array) -> void:
	taken.clear()
	for k: Variant in list:
		if int(k) >= 0 and int(k) < TOTAL:
			taken[int(k)] = true
	for k in _pieces.size():
		_pieces[k].visible = not taken.has(k)
	_refresh_display()
