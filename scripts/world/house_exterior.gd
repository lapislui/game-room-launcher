class_name HouseExterior
extends RefCounted
## The outside of the house and the yard around it: white plank cladding over
## the room walls, flat roofs, the front porch and canopy, glowing windows,
## the bedroom window's frame, a path, the fence, the mailbox, the garage with
## its roller door, a fire pit with benches, two garden benches by the path, and Synvy's bench by the front door.
##
## The rooms' own walls stay as they are (the interior faces). Everything here
## sits just outside them, on the outdoor render layer.

const GarageDoorScript := preload("res://scripts/world/garage_door.gd")
const JerrycanScript := preload("res://scripts/vehicles/jerrycan.gd")

const CLAD := 0.05  # cladding thickness
const ROOF_Y := 3.3
const PLINTH_TOP := 0.15

## Outer faces of the house walls.
const GAME_X0 := -5.3
const GAME_X1 := 5.3
const GAME_Z0 := -4.8
const GAME_Z1 := 4.8
const BED_X1 := 10.6
const BED_Z0 := -0.8

## Front door in the game room's south wall.
const FRONT_DOOR_X := -3.85
const FRONT_DOOR_WIDTH := 1.0
const FRONT_DOOR_HEIGHT := 2.2

const GARAGE := Rect2(12.2, -3.8, 6.0, 7.8)  # x, z, width, depth
const GARAGE_DOOR_WIDTH := 3.0
const GARAGE_DOOR_HEIGHT := 2.5
const FENCE := Rect2(-17.0, -14.0, 42.0, 33.0)
const GATE_X := FRONT_DOOR_X
const MAILBOX_POS := Vector3(-2.3, 0.0, 19.4)

var world: Node3D
var bedroom_window: Rect2  # x0, y0 (bottom), width, height of the opening
var garage_door: Node3D
var car: Car
var night_lights: Array[Node3D] = []


func _init(window_x0: float, window_x1: float) -> void:
	bedroom_window = Rect2(window_x0, 1.0, window_x1 - window_x0, 1.2)


func build(target: Node3D) -> void:
	world = target
	var root := Node3D.new()
	root.name = "HouseExterior"
	world.add_child(root)
	_build_cladding(root)
	_build_roofs(root)
	_build_porch(root)
	_build_windows(root)
	_build_garage(root)
	_build_yard(root)
	world.night_lights.append_array(night_lights)


# ---------------------------------------------------------------- walls

func _build_cladding(root: Node3D) -> void:
	var siding := Materials.surface("siding")
	var plinth := Materials.surface("concrete", Color(0.45, 0.45, 0.47))
	var door := [FRONT_DOOR_X - FRONT_DOOR_WIDTH / 2.0, 0.0, FRONT_DOOR_X + FRONT_DOOR_WIDTH / 2.0, FRONT_DOOR_HEIGHT]
	var window := [bedroom_window.position.x, bedroom_window.position.y, bedroom_window.end.x, bedroom_window.end.y]
	# [axis ("x" = wall runs along x), fixed coordinate, from, to, outward sign, holes]
	var walls := [
		["x", GAME_Z1, GAME_X0, GAME_X1, 1.0, [door]],  # game room south (front)
		["x", GAME_Z0, GAME_X0, GAME_X1, -1.0, []],  # game room north
		["z", GAME_X0, GAME_Z0, GAME_Z1, -1.0, []],  # game room west
		["z", GAME_X1, GAME_Z0, BED_Z0, 1.0, []],  # game room east, north of the bedroom
		["x", GAME_Z1, GAME_X1, BED_X1, 1.0, [window]],  # bedroom south
		["x", BED_Z0, GAME_X1, BED_X1, -1.0, []],  # bedroom north
		["z", BED_X1, BED_Z0, GAME_Z1, 1.0, []],  # bedroom east
	]
	for wall in walls:
		_clad(root, wall[0], wall[1], wall[2], wall[3], wall[4], wall[5], siding, PLINTH_TOP, ROOF_Y)
		_clad(root, wall[0], wall[1], wall[2], wall[3], wall[4], [], plinth, -0.45, PLINTH_TOP, 0.08)
	# Dark corner boards.
	var trim := Materials.surface("siding_dark")
	for corner in [Vector2(GAME_X0, GAME_Z0), Vector2(GAME_X0, GAME_Z1), Vector2(GAME_X1, GAME_Z0), Vector2(BED_X1, BED_Z0), Vector2(BED_X1, GAME_Z1)]:
		root.add_child(Build.box_mesh(Vector3(0.16, ROOF_Y - PLINTH_TOP, 0.16), trim, Vector3(corner.x, (ROOF_Y + PLINTH_TOP) / 2.0, corner.y)))


## Cladding boards on one wall face, leaving the holes (doors, windows) open.
func _clad(root: Node3D, axis: String, fixed: float, from: float, to: float, outward: float,
		holes: Array, mat: Material, y0: float, y1: float, thickness := CLAD) -> void:
	var cuts := [from]
	for hole in holes:
		cuts.append(hole[0])
		cuts.append(hole[2])
	cuts.append(to)
	var offset := fixed + outward * thickness / 2.0
	# Full-height pieces between the holes.
	for k in range(0, cuts.size(), 2):
		var a: float = cuts[k]
		var b: float = cuts[k + 1]
		if b - a > 0.001:
			_clad_piece(root, axis, offset, a, b, y0, y1, thickness, mat)
	# Above and below each hole.
	for hole in holes:
		if hole[1] > y0:
			_clad_piece(root, axis, offset, hole[0], hole[2], y0, hole[1], thickness, mat)
		if hole[3] < y1:
			_clad_piece(root, axis, offset, hole[0], hole[2], hole[3], y1, thickness, mat)


func _clad_piece(root: Node3D, axis: String, offset: float, a: float, b: float, y0: float, y1: float, thickness: float, mat: Material) -> void:
	var size := Vector3(b - a, y1 - y0, thickness) if axis == "x" else Vector3(thickness, y1 - y0, b - a)
	var pos := Vector3((a + b) / 2.0, (y0 + y1) / 2.0, offset) if axis == "x" else Vector3(offset, (y0 + y1) / 2.0, (a + b) / 2.0)
	root.add_child(Build.box_mesh(size, mat, pos))


# ---------------------------------------------------------------- roofs

func _build_roofs(root: Node3D) -> void:
	var top := Materials.surface("roof")
	var fascia := Materials.surface("siding_dark")
	var over := 0.45
	for r in [Rect2(GAME_X0, GAME_Z0, GAME_X1 - GAME_X0, GAME_Z1 - GAME_Z0), Rect2(GAME_X1, BED_Z0, BED_X1 - GAME_X1, GAME_Z1 - BED_Z0)]:
		var rect: Rect2 = r.grow(over)
		var center := Vector3(rect.get_center().x, ROOF_Y + 0.15, rect.get_center().y)
		root.add_child(Build.box_mesh(Vector3(rect.size.x, 0.3, rect.size.y), fascia, center))
		# Solid, so you can walk about up there (glide off it!).
		var roof_body := StaticBody3D.new()
		roof_body.name = "HouseRoof"
		roof_body.add_child(Build.box_shape(Vector3(rect.size.x, 0.32, rect.size.y), center + Vector3(0, 0.01, 0)))
		root.add_child(roof_body)
		root.add_child(Build.box_mesh(Vector3(rect.size.x - 0.1, 0.02, rect.size.y - 0.1), top, center + Vector3(0, 0.16, 0)))


# ---------------------------------------------------------------- front door

func _build_porch(root: Node3D) -> void:
	var concrete := Materials.surface("concrete")
	var x := FRONT_DOOR_X
	var porch := Build.static_box_mat("Porch", Vector3(2.6, 0.2, 2.0), Vector3(x, -0.1, GAME_Z1 + 1.0), concrete)
	root.add_child(porch)
	var canopy := Materials.surface("siding_dark")
	root.add_child(Build.box_mesh(Vector3(2.4, 0.12, 1.4), canopy, Vector3(x, FRONT_DOOR_HEIGHT + 0.45, GAME_Z1 + 0.7)))
	# Door frame trim.
	for side in [-1.0, 1.0]:
		root.add_child(Build.box_mesh(Vector3(0.1, FRONT_DOOR_HEIGHT + 0.05, 0.1), canopy, Vector3(x + side * (FRONT_DOOR_WIDTH / 2.0 + 0.05), FRONT_DOOR_HEIGHT / 2.0, GAME_Z1 + 0.05)))
	root.add_child(Build.box_mesh(Vector3(FRONT_DOOR_WIDTH + 0.3, 0.1, 0.1), canopy, Vector3(x, FRONT_DOOR_HEIGHT + 0.05, GAME_Z1 + 0.05)))
	# Porch light, on at night.
	var lamp_pos := Vector3(x + 0.9, 2.0, GAME_Z1 + 0.12)
	root.add_child(Build.box_mesh(Vector3(0.14, 0.24, 0.12), Build.glow_material(Color(1.0, 0.8, 0.5), 2.0), lamp_pos))
	var porch_light := OmniLight3D.new()
	porch_light.name = "PorchLight"
	porch_light.position = lamp_pos + Vector3(0, -0.1, 0.4)
	porch_light.light_color = Color(1.0, 0.78, 0.5)
	porch_light.light_energy = 1.4
	porch_light.omni_range = 7.0
	porch_light.light_cull_mask = DayNight.OUTSIDE
	porch_light.visible = false
	root.add_child(porch_light)
	night_lights.append(porch_light)
	# House number.
	var number := Label3D.new()
	number.text = "7"
	number.font_size = 96
	number.pixel_size = 0.004
	number.modulate = Color(0.95, 0.95, 0.95)
	number.position = Vector3(x - 0.9, 2.0, GAME_Z1 + 0.06)
	root.add_child(number)


# ---------------------------------------------------------------- windows

## The game room has no real windows (it's a neon cave inside), so from
## outside it gets dark glass panes with a purple glow, as if the LEDs were on.
func _build_windows(root: Node3D) -> void:
	var glass := Build.material(Color(0.03, 0.03, 0.05), 0.05, 0.0)
	glass.emission_enabled = true
	glass.emission = Color(0.45, 0.15, 0.7)
	glass.emission_energy_multiplier = 0.35
	var frame := Materials.surface("siding_dark")
	var panes := [
		[Vector3(0.6, 1.6, GAME_Z1 + CLAD + 0.01), 0.0],
		[Vector3(3.0, 1.6, GAME_Z1 + CLAD + 0.01), 0.0],
		[Vector3(GAME_X0 - CLAD - 0.01, 1.6, -1.2), PI / 2.0],
		[Vector3(GAME_X0 - CLAD - 0.01, 1.6, 2.6), PI / 2.0],
		[Vector3(-2.0, 1.6, GAME_Z0 - CLAD - 0.01), 0.0],
		[Vector3(2.0, 1.6, GAME_Z0 - CLAD - 0.01), 0.0],
	]
	for spec in panes:
		var node := Node3D.new()
		node.position = spec[0]
		node.rotation.y = spec[1]
		node.add_child(Build.box_mesh(Vector3(1.3, 1.1, 0.02), glass))
		node.add_child(Build.box_mesh(Vector3(1.42, 0.08, 0.08), frame, Vector3(0, 0.59, 0)))
		node.add_child(Build.box_mesh(Vector3(1.42, 0.08, 0.14), frame, Vector3(0, -0.59, 0)))
		for side in [-1.0, 1.0]:
			node.add_child(Build.box_mesh(Vector3(0.08, 1.2, 0.08), frame, Vector3(side * 0.67, 0, 0)))
		node.add_child(Build.box_mesh(Vector3(0.05, 1.1, 0.05), frame))
		root.add_child(node)
	# The bedroom's real window: a dark frame on the outside.
	var w := bedroom_window
	var z := GAME_Z1 + CLAD
	root.add_child(Build.box_mesh(Vector3(w.size.x + 0.2, 0.1, 0.12), frame, Vector3(w.get_center().x, w.end.y + 0.05, z)))
	root.add_child(Build.box_mesh(Vector3(w.size.x + 0.3, 0.08, 0.25), frame, Vector3(w.get_center().x, w.position.y - 0.04, z + 0.06)))
	for side in [w.position.x - 0.05, w.end.x + 0.05]:
		root.add_child(Build.box_mesh(Vector3(0.1, w.size.y + 0.1, 0.12), frame, Vector3(side, w.get_center().y, z)))


# ---------------------------------------------------------------- garage

func _build_garage(root: Node3D) -> void:
	var g := GARAGE
	var h := 2.9
	var t := 0.2
	var siding := Materials.surface("siding")
	var garage := Node3D.new()
	garage.name = "Garage"
	root.add_child(garage)
	garage.add_child(Build.static_box_mat("GarageFloor", Vector3(g.size.x, 0.2, g.size.y), Vector3(g.get_center().x, -0.1, g.get_center().y), Materials.surface("concrete", Color(0.6, 0.6, 0.62))))
	# Walls: back, sides, and the front either side of / above the door.
	var x0 := g.position.x
	var x1 := g.end.x
	var z0 := g.position.y
	var z1 := g.end.y
	garage.add_child(Build.static_box_mat("GarageBack", Vector3(g.size.x, h, t), Vector3(g.get_center().x, h / 2.0, z0 + t / 2.0), siding))
	garage.add_child(Build.static_box_mat("GarageWest", Vector3(t, h, g.size.y), Vector3(x0 + t / 2.0, h / 2.0, g.get_center().y), siding))
	garage.add_child(Build.static_box_mat("GarageEast", Vector3(t, h, g.size.y), Vector3(x1 - t / 2.0, h / 2.0, g.get_center().y), siding))
	var door_x0 := g.get_center().x - GARAGE_DOOR_WIDTH / 2.0
	var door_x1 := g.get_center().x + GARAGE_DOOR_WIDTH / 2.0
	garage.add_child(Build.static_box_mat("GarageFrontWest", Vector3(door_x0 - x0, h, t), Vector3((x0 + door_x0) / 2.0, h / 2.0, z1 - t / 2.0), siding))
	garage.add_child(Build.static_box_mat("GarageFrontEast", Vector3(x1 - door_x1, h, t), Vector3((door_x1 + x1) / 2.0, h / 2.0, z1 - t / 2.0), siding))
	garage.add_child(Build.static_box_mat("GarageLintel", Vector3(GARAGE_DOOR_WIDTH, h - GARAGE_DOOR_HEIGHT, t), Vector3(g.get_center().x, (h + GARAGE_DOOR_HEIGHT) / 2.0, z1 - t / 2.0), siding))
	var roof := Build.box_mesh(Vector3(g.size.x + 0.6, 0.25, g.size.y + 0.6), Materials.surface("siding_dark"), Vector3(g.get_center().x, h + 0.12, g.get_center().y))
	garage.add_child(roof)
	garage.add_child(Build.box_mesh(Vector3(g.size.x + 0.5, 0.02, g.size.y + 0.5), Materials.surface("roof"), Vector3(g.get_center().x, h + 0.255, g.get_center().y)))
	var roof_body := StaticBody3D.new()
	roof_body.name = "GarageRoof"
	roof_body.add_child(Build.box_shape(Vector3(g.size.x + 0.6, 0.27, g.size.y + 0.6), Vector3(g.get_center().x, h + 0.13, g.get_center().y)))
	garage.add_child(roof_body)
	# A ladder up the east wall, onto the roof.
	var ladder := Ladder.new()
	var roof_top := h + 0.265
	ladder.setup(roof_top + 0.5, roof_top - 0.75, Vector3(0, roof_top + 0.02, -0.95))
	ladder.rotation.y = PI / 2.0  # wall behind it to the west
	ladder.position = Vector3(x1 + 0.1, 0.0, g.get_center().y - 1.6)
	garage.add_child(ladder)
	# Inside: a light, a work bench, some crates. Room for the car.
	var bench := Build.static_box_mat("Workbench", Vector3(2.0, 0.9, 0.6), Vector3(g.get_center().x, 0.45, z0 + 0.5), Materials.surface("fence_wood"))
	garage.add_child(bench)
	var crate := Materials.model("wooden_crate_02")
	crate.position = Vector3(x1 - 0.6, 0.03, z0 + 1.2)
	garage.add_child(crate)
	var inside_light := OmniLight3D.new()
	inside_light.name = "GarageLight"
	inside_light.position = Vector3(g.get_center().x, h - 0.3, g.get_center().y)
	inside_light.light_color = Color(0.95, 0.95, 1.0)
	inside_light.light_energy = 0.9
	inside_light.omni_range = 6.0
	garage.add_child(inside_light)
	garage.add_child(Build.box_mesh(Vector3(1.2, 0.04, 0.12), Build.glow_material(Color(0.95, 0.97, 1.0), 2.0), Vector3(g.get_center().x, h - 0.03, g.get_center().y)))

	# The car, nose to the door; a jerrycan by the bench; old tyres in the corner.
	car = Car.new()
	car.position = Vector3(g.get_center().x, 0.5, g.get_center().y + 0.2)
	garage.add_child(car)
	var can: Pickable = JerrycanScript.new()
	can.position = Vector3(g.get_center().x + 1.4, 0.05, z0 + 0.55)
	garage.add_child(can)
	for k in 3:
		var tyre := Materials.model("old_tyre")
		tyre.rotation.x = PI / 2.0
		tyre.position = Vector3(x0 + 0.6, 0.09 + k * 0.17, z0 + 0.7)
		garage.add_child(tyre)

	garage_door = GarageDoorScript.new()
	garage_door.setup(GARAGE_DOOR_WIDTH, GARAGE_DOOR_HEIGHT)
	garage_door.position = Vector3(g.get_center().x, GARAGE_DOOR_HEIGHT, z1 - t / 2.0)
	garage.add_child(garage_door)


# ---------------------------------------------------------------- yard

func _build_yard(root: Node3D) -> void:
	var yard := Node3D.new()
	yard.name = "Yard"
	root.add_child(yard)
	var concrete := Materials.surface("concrete")
	# Stepping-stone path from the porch to the gate.
	var z := GAME_Z1 + 2.4
	while z < FENCE.end.y - 0.6:
		yard.add_child(Build.box_mesh(Vector3(1.1, 0.06, 0.7), concrete, Vector3(GATE_X, -0.03, z)))
		z += 1.0
	# The gate path carries on to the road; the driveway runs from the garage to it.
	z = FENCE.end.y + 0.4
	while z < 20.4:
		yard.add_child(Build.box_mesh(Vector3(1.1, 0.06, 0.7), concrete, Vector3(GATE_X, -0.03, z)))
		z += 1.0
	var drive_z0 := GARAGE.end.y
	var drive_z1 := 21.0
	var drive := Build.box_mesh(Vector3(4.2, 0.05, drive_z1 - drive_z0), concrete, Vector3(GARAGE.get_center().x, -0.03, (drive_z0 + drive_z1) / 2.0))
	drive.name = "Driveway"
	yard.add_child(drive)
	_build_fence(yard)
	_build_log(yard)
	_build_mailbox(yard)
	# Fire pit with two benches, off to the side of the lawn.
	var pit := Materials.model("stone_fire_pit")
	pit.position = Vector3(-10.0, 0.13, 8.0)
	yard.add_child(pit)
	var pit_body := StaticBody3D.new()
	pit_body.position = pit.position
	pit_body.add_child(Build.cylinder_shape(0.72, 0.4, Vector3(0, 0.0, 0)))
	yard.add_child(pit_body)
	for spec in [[Vector3(-10.0, 0.0, 6.2), 0.0], [Vector3(-11.8, 0.0, 8.3), PI / 2.0]]:
		var bench := Materials.model("painted_wooden_bench")
		var body := Build.model_body("Bench", bench, Vector3(1.16, 0.45, 0.5))
		body.position = spec[0]
		body.rotation.y = spec[1]
		yard.add_child(body)
	# Two garden benches either side of the path, a few steps from the front
	# door: somewhere to sit, and where townspeople wait with your reminders.
	for spec in [[Vector3(GATE_X - 1.75, 0.0, GAME_Z1 + 4.8), PI / 2.0], [Vector3(GATE_X + 1.75, 0.0, GAME_Z1 + 4.8), -PI / 2.0]]:
		var garden_bench := GardenBench.new()
		garden_bench.position = spec[0]
		garden_bench.rotation.y = spec[1]
		yard.add_child(garden_bench)
	# Synvy's bench, against the house to the right of the front door. Not in
	# the "bench" group: she's always on it, so messengers use the others.
	var synvy_bench := GardenBench.new()
	synvy_bench.name = "SynvyBench"
	synvy_bench.remove_from_group("bench")
	synvy_bench.position = Vector3(GATE_X + 2.7, 0.0, GAME_Z1 + 0.45)
	yard.add_child(synvy_bench)
	var bin := Materials.model("metal_trash_can")
	var bin_body := Build.model_body("Bin", bin, Vector3(0.6, 0.98, 0.55))
	bin_body.position = Vector3(GARAGE.position.x - 0.6, 0.07, GARAGE.end.y + 0.4)
	yard.add_child(bin_body)


## A big hollow log lying in the yard: crawl through it (C twice).
func _build_log(yard: Node3D) -> void:
	var hollow := StaticBody3D.new()
	hollow.name = "HollowLog"
	hollow.position = Vector3(-12.5, 0.0, 2.0)
	yard.add_child(hollow)
	var bark := Materials.surface("bark")
	var inner := 0.47  # inner radius: too low to crouch through, fine for crawling
	var wall := 0.14
	var length := 3.2
	var sides := 12
	var centre_y := inner - 0.02  # the bottom face sits just under the ground
	for k in sides:
		var angle := k * TAU / sides
		var mid := inner + wall / 2.0
		var width := 2.0 * (inner + wall) * tan(PI / sides) + 0.02
		var spot := Vector3(sin(angle) * mid, centre_y - cos(angle) * mid, 0)
		var piece := Build.box_mesh(Vector3(width, wall, length), bark, spot, Vector3(0, 0, angle))
		hollow.add_child(piece)
		var shape := Build.box_shape(Vector3(width, wall, length), spot)
		shape.rotation.z = angle
		hollow.add_child(shape)
	# Pale cut ends.
	var end_wood := Build.material(Color(0.78, 0.62, 0.42), 0.9)
	for z in [-length / 2.0, length / 2.0]:
		for k in sides:
			var angle := k * TAU / sides
			var mid := inner + wall / 2.0
			var width := 2.0 * (inner + wall) * tan(PI / sides) + 0.02
			hollow.add_child(Build.box_mesh(Vector3(width, wall, 0.02), end_wood,
				Vector3(sin(angle) * mid, centre_y - cos(angle) * mid, z), Vector3(0, 0, angle)))
	hollow.rotation.y = PI / 2.0  # lying east-west


func _build_fence(yard: Node3D) -> void:
	var wood := Materials.surface("fence_wood")
	var f := FENCE
	# Gaps: the front gate (path) and the driveway, both on the south side.
	var drive_x := GARAGE.get_center().x
	var south_runs := [[f.position.x, GATE_X - 0.8], [GATE_X + 0.8, drive_x - 4.0], [drive_x + 4.0, f.end.x]]
	var runs := []  # [start Vector3, end Vector3]
	for run in south_runs:
		runs.append([Vector3(run[0], 0, f.end.y), Vector3(run[1], 0, f.end.y)])
	runs.append([Vector3(f.position.x, 0, f.position.y), Vector3(f.end.x, 0, f.position.y)])
	runs.append([Vector3(f.position.x, 0, f.position.y), Vector3(f.position.x, 0, f.end.y)])
	runs.append([Vector3(f.end.x, 0, f.position.y), Vector3(f.end.x, 0, f.end.y)])

	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.12, 1.15, 0.12)
	post_mesh.material = wood
	var posts := MultiMesh.new()
	posts.transform_format = MultiMesh.TRANSFORM_3D
	posts.mesh = post_mesh
	var post_spots: Array[Vector3] = []
	var body := StaticBody3D.new()
	body.name = "Fence"
	yard.add_child(body)
	for run in runs:
		var a: Vector3 = run[0]
		var b: Vector3 = run[1]
		var length := a.distance_to(b)
		var mid := (a + b) / 2.0
		var along_x := absf(b.x - a.x) > absf(b.z - a.z)
		var rail_size := Vector3(length, 0.1, 0.05) if along_x else Vector3(0.05, 0.1, length)
		for y in [0.45, 0.9]:
			body.add_child(Build.box_mesh(rail_size, wood, mid + Vector3(0, y, 0)))
		body.add_child(Build.box_shape(Vector3(rail_size.x, 1.1, rail_size.z).max(Vector3(0.12, 1.1, 0.12)), mid + Vector3(0, 0.55, 0)))
		var count := maxi(1, int(length / 2.2))
		for k in count + 1:
			post_spots.append(a.lerp(b, float(k) / count))
	posts.instance_count = post_spots.size()
	for k in post_spots.size():
		posts.set_instance_transform(k, Transform3D(Basis(), post_spots[k] + Vector3(0, 0.55, 0)))
	var post_node := MultiMeshInstance3D.new()
	post_node.name = "FencePosts"
	post_node.multimesh = posts
	body.add_child(post_node)


func _build_mailbox(yard: Node3D) -> void:
	var mailbox := preload("res://scripts/world/mailbox.gd").new()
	mailbox.position = MAILBOX_POS
	yard.add_child(mailbox)
