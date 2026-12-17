class_name SupplyStall
extends RefCounted
## Market stalls on the town pavement, where everything is free: a garden
## stall, a solar stall and a road-trip stall. Look at an item, press E.

const STALLS := [
	# sign, x, awning colour, items [id, how many you take]
	["SEED & SOIL", 107.5, Color(0.35, 0.75, 0.35), [["seeds_tomato", 4], ["seeds_lettuce", 4], ["seeds_sunflower", 4], ["watering_can", 1], ["planter", 1]]],
	["SUNWORKS", 120.5, Color(1.0, 0.72, 0.2), [["solar_panel", 1], ["battery", 1], ["wind_turbine", 1], ["solar_lamp", 2], ["rain_barrel", 1]]],
	["BUILDERS' YARD", 94.5, Color(0.9, 0.45, 0.2), [["planks", 16], ["stone", 16], ["glass", 8], ["wall_shelf", 1], ["wall_lamp", 1], ["poster", 1]]],
	["HOME & GARDEN", 146.5, Color(0.55, 0.4, 0.85), [["potted_plant", 1], ["rug", 1], ["bench", 1], ["table", 1]]],
	["ROAD READY", 133.5, Color(0.25, 0.6, 1.0), [["repair_kit", 1], ["lantern", 1], ["paraglider", 1], ["fishing_rod", 1], ["binoculars", 1], ["storage_crate", 1]]],
]
const WIDTH := 2.8
const DEPTH := 0.7
const COUNTER_HEIGHT := 0.95


static func build_all() -> Node3D:
	var root := Node3D.new()
	root.name = "SupplyStalls"
	# On the pavement in front of the shops, facing the road.
	var z := Town.ROAD_Z - Island.ROAD_HALF_WIDTH - 1.6
	for spec: Array in STALLS:
		var stall := build(spec[0], spec[2], spec[3])
		stall.position = Vector3(spec[1], Island.FLAT + 0.13, z)
		root.add_child(stall)
	return root


## One stall, its front (+Z) towards the road.
static func build(title: String, colour: Color, items: Array) -> Node3D:
	var stall := StaticBody3D.new()
	stall.name = title.to_pascal_case().replace("&", "And") + "Stall"
	var wood := Materials.surface("fence_wood")
	stall.add_child(Build.box_mesh(Vector3(WIDTH, COUNTER_HEIGHT, DEPTH), wood, Vector3(0, COUNTER_HEIGHT / 2.0, 0)))
	stall.add_child(Build.box_mesh(Vector3(WIDTH + 0.1, 0.05, DEPTH + 0.1), Materials.surface("fence_wood", Color(0.75, 0.6, 0.45)), Vector3(0, COUNTER_HEIGHT + 0.025, 0)))
	stall.add_child(Build.box_shape(Vector3(WIDTH + 0.1, COUNTER_HEIGHT + 0.05, DEPTH + 0.1), Vector3(0, (COUNTER_HEIGHT + 0.05) / 2.0, 0)))
	var post := Build.material(Color(0.25, 0.22, 0.2), 0.7)
	for x in [-WIDTH / 2.0 + 0.05, WIDTH / 2.0 - 0.05]:
		stall.add_child(Build.box_mesh(Vector3(0.06, 2.3, 0.06), post, Vector3(x, 1.15, -DEPTH / 2.0 + 0.03)))
	# Striped awning, sloping down towards the road.
	var stripes := 7
	for k in stripes:
		var c := colour if k % 2 == 0 else Color(0.96, 0.94, 0.9)
		var piece := Build.box_mesh(Vector3(WIDTH / stripes + 0.002, 0.03, 1.2), Build.material(c, 0.9),
			Vector3(-WIDTH / 2.0 + (k + 0.5) * WIDTH / stripes, 2.15, 0.15), Vector3(0.25, 0, 0))
		stall.add_child(piece)
	var sign_label := Label3D.new()
	sign_label.text = title
	sign_label.font_size = 64
	sign_label.pixel_size = 0.004
	sign_label.outline_size = 10
	sign_label.modulate = Color(1, 1, 1)
	sign_label.outline_modulate = colour.darkened(0.5)
	sign_label.position = Vector3(0, 2.45, -DEPTH / 2.0 + 0.04)
	stall.add_child(sign_label)
	var free_label := Label3D.new()
	free_label.text = "EVERYTHING FREE - TAKE WHAT YOU NEED"
	free_label.font_size = 28
	free_label.pixel_size = 0.004
	free_label.outline_size = 6
	free_label.position = Vector3(0, COUNTER_HEIGHT * 0.55, DEPTH / 2.0 + 0.01)
	stall.add_child(free_label)
	var spacing := (WIDTH - 0.4) / maxi(1, items.size() - 1)
	for k in items.size():
		var sample := SupplySample.make(items[k][0], items[k][1])
		sample.position = Vector3(-WIDTH / 2.0 + 0.2 + k * spacing if items.size() > 1 else 0.0, COUNTER_HEIGHT + 0.05, 0.05)
		sample.rotation.y = 0.4
		stall.add_child(sample)
	return stall
