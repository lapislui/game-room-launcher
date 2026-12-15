class_name Town
extends RefCounted
## The road from the house to town, and the town: a square of shops round the
## road with lit windows and neon signs, pavements, street lamps, benches and
## bins. Lamps and windows light up at night.

const BUILDINGS := [
	# name, centre (x, z), size (w, h, d), surface, sign colour, faces road (+1 = south side faces north)
	["ARCADE", Vector2(100.0, 12.0), Vector3(12.0, 7.0, 10.0), "town_concrete", Color(0.8, 0.25, 1.0), 1.0],
	["GAME SHOP", Vector2(115.0, 13.0), Vector3(10.0, 6.0, 8.0), "town_brick", Color(0.2, 0.85, 1.0), 1.0],
	["CAFE", Vector2(129.0, 13.5), Vector3(10.0, 5.0, 7.0), "town_plaster", Color(1.0, 0.65, 0.25), 1.0],
	["PIXEL MART", Vector2(143.0, 12.0), Vector3(10.0, 6.0, 10.0), "town_brick", Color(0.3, 1.0, 0.45), 1.0],
	["APARTMENTS", Vector2(104.0, 41.0), Vector3(14.0, 12.0, 10.0), "town_concrete", Color(0.95, 0.95, 1.0), -1.0],
	["WORKSHOP", Vector2(122.0, 40.0), Vector3(12.0, 6.0, 10.0), "town_plaster", Color(1.0, 0.35, 0.3), -1.0],
	["DINER", Vector2(139.0, 40.0), Vector3(10.0, 5.0, 9.0), "town_brick", Color(1.0, 0.3, 0.55), -1.0],
]
const ROAD_Z := 26.0  # the road through town runs along here
const LAMP_SPACING := 22.0
## The fuel station's forecourt, south of the road at the west end of town.
const STATION := Rect2(78.0, 30.0, 14.0, 10.0)

var root: Node3D
var night_lights: Array[Node3D] = []
var _island: Island


func build(world: World) -> void:
	_island = world.island
	root = Node3D.new()
	root.name = "Town"
	world.add_child(root)
	_build_road()
	for spec in BUILDINGS:
		_build_building(spec)
	_build_pavements()
	_build_fuel_station()
	_build_lamps()
	world.night_lights.append_array(night_lights)


# ---------------------------------------------------------------- road

## The road is a ribbon of asphalt following Island.ROAD, laid on the ground.
func _build_road() -> void:
	var points: Array[Vector2] = []
	for k in Island.ROAD.size() - 1:
		var a: Vector2 = Island.ROAD[k]
		var b: Vector2 = Island.ROAD[k + 1]
		var steps := maxi(1, int(a.distance_to(b) / 2.0))
		for s in steps:
			points.append(a.lerp(b, float(s) / steps))
	points.append(Island.ROAD[Island.ROAD.size() - 1])
	var half := Island.ROAD_HALF_WIDTH
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for k in points.size():
		var prev: Vector2 = points[maxi(k - 1, 0)]
		var next: Vector2 = points[mini(k + 1, points.size() - 1)]
		var dir := (next - prev).normalized()
		var side := Vector2(-dir.y, dir.x) * half
		for p in [points[k] + side, points[k] - side]:
			verts.append(Vector3(p.x, _island.height_at(p.x, p.y) + 0.035, p.y))
			normals.append(Vector3.UP)
		if k > 0:
			var a := (k - 1) * 2
			indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Materials.surface("asphalt"))
	var road := MeshInstance3D.new()
	road.name = "Road"
	road.mesh = mesh
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(road)
	# Dashed centre line (skipping the driveway stretch by the garage).
	var paint := Build.material(Color(0.92, 0.9, 0.8), 0.6)
	var dash := BoxMesh.new()
	dash.size = Vector3(0.14, 0.01, 1.6)
	dash.material = paint
	var dashes := MultiMesh.new()
	dashes.transform_format = MultiMesh.TRANSFORM_3D
	dashes.mesh = dash
	var spots: Array[Transform3D] = []
	for k in range(0, points.size() - 2, 2):
		var p: Vector2 = points[k]
		var dir: Vector2 = (points[k + 1] - p).normalized()
		var basis := Basis(Vector3.UP, atan2(dir.x, dir.y))
		spots.append(Transform3D(basis, Vector3(p.x, _island.height_at(p.x, p.y) + 0.045, p.y)))
	dashes.instance_count = spots.size()
	for k in spots.size():
		dashes.set_instance_transform(k, spots[k])
	var dash_node := MultiMeshInstance3D.new()
	dash_node.name = "RoadLines"
	dash_node.multimesh = dashes
	dash_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(dash_node)


# ---------------------------------------------------------------- town

func _build_building(spec: Array) -> void:
	var title: String = spec[0]
	var c: Vector2 = spec[1]
	var size: Vector3 = spec[2]
	var facing: float = spec[5]
	var building := StaticBody3D.new()
	building.name = title.to_pascal_case().replace(" ", "")
	building.position = Vector3(c.x, Island.FLAT, c.y)
	building.rotation.y = 0.0 if facing > 0 else PI  # front (+z) faces the road
	root.add_child(building)
	var walls := Materials.surface(spec[3])
	building.add_child(Build.box_mesh(size, walls, Vector3(0, size.y / 2.0, 0)))
	building.add_child(Build.box_shape(size, Vector3(0, size.y / 2.0, 0)))
	var trim := Materials.surface("siding_dark")
	building.add_child(Build.box_mesh(Vector3(size.x + 0.3, 0.4, size.z + 0.3), trim, Vector3(0, size.y + 0.2, 0)))
	building.add_child(Build.box_mesh(Vector3(size.x - 0.2, 0.02, size.z - 0.2), Materials.surface("roof"), Vector3(0, size.y + 0.41, 0)))

	# Shop front: a door and a big window on the ground floor, rows of windows above.
	var front := size.z / 2.0 + 0.03
	var glass := Build.material(Color(0.04, 0.05, 0.07), 0.08)
	var lit := Build.glow_material(Color(1.0, 0.72, 0.42), 0.45)
	building.add_child(Build.box_mesh(Vector3(1.3, 2.3, 0.06), Materials.surface("black_wood"), Vector3(-size.x / 2.0 + 1.6, 1.15, front)))
	var shop_window := Vector3(size.x - 4.2, 1.8, 0.04)
	building.add_child(Build.box_mesh(shop_window, glass, Vector3(1.0, 1.4, front)))
	_night_glow(building, Build.box_mesh(shop_window, lit, Vector3(1.0, 1.4, front + 0.005)))
	var floors := int((size.y - 3.2) / 2.6)
	for f in floors:
		var y := 4.2 + f * 2.6
		var count := int(size.x / 2.6)
		for w in count:
			var x := -size.x / 2.0 + (w + 0.5) * size.x / count
			var pane := Vector3(1.2, 1.3, 0.04)
			building.add_child(Build.box_mesh(pane, glass, Vector3(x, y, front)))
			if (w + f) % 3 != 1:  # not every flat has the lights on
				_night_glow(building, Build.box_mesh(pane, lit, Vector3(x, y, front + 0.005)))
	# Neon sign over the door.
	var shop_sign := Label3D.new()
	shop_sign.text = title
	shop_sign.font_size = 160
	shop_sign.pixel_size = 0.006
	shop_sign.outline_size = 18
	var color: Color = spec[4]
	shop_sign.modulate = Color(color.r * 1.3, color.g * 1.3, color.b * 1.3)
	shop_sign.outline_modulate = Color(color.r, color.g, color.b, 0.45)
	shop_sign.shaded = false
	shop_sign.position = Vector3(0, minf(3.4, size.y - 0.8), front + 0.08)
	building.add_child(shop_sign)
	# Awning.
	building.add_child(Build.box_mesh(Vector3(size.x - 1.0, 0.08, 1.2), Build.material(color.darkened(0.4), 0.7), Vector3(0, 2.75, front + 0.6)))


func _night_glow(building: Node3D, mesh: MeshInstance3D) -> void:
	mesh.visible = false
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	building.add_child(mesh)
	night_lights.append(mesh)


func _build_pavements() -> void:
	var concrete := Materials.surface("concrete")
	var x0: float = STATION.end.x + 1.0  # the station's forecourt meets the road west of here
	var x1: float = Island.TOWN.end.x - 2.0
	for z in [ROAD_Z - Island.ROAD_HALF_WIDTH - 1.2, ROAD_Z + Island.ROAD_HALF_WIDTH + 1.2]:
		var curb := Build.static_box_mat("Pavement", Vector3(x1 - x0, 0.16, 2.4), Vector3((x0 + x1) / 2.0, Island.FLAT + 0.08 - 0.03, z), concrete)
		root.add_child(curb)
	# Benches and bins along the pavement.
	for k in 4:
		var x := x0 + 8.0 + k * 13.0
		for side in [-1.0, 1.0]:
			var z: float = ROAD_Z + side * (Island.ROAD_HALF_WIDTH + 1.9)
			var bench := Build.model_body("TownBench", Materials.model("painted_wooden_bench"), Vector3(1.16, 0.45, 0.5))
			bench.position = Vector3(x, Island.FLAT + 0.13, z)
			bench.rotation.y = 0.0 if side < 0 else PI
			root.add_child(bench)
		var bin := Build.model_body("TownBin", Materials.model("metal_trash_can"), Vector3(0.6, 0.98, 0.55))
		bin.position = Vector3(x + 2.0, Island.FLAT + 0.2, ROAD_Z - Island.ROAD_HALF_WIDTH - 1.8)
		root.add_child(bin)


# ---------------------------------------------------------------- fuel

func _build_fuel_station() -> void:
	var station := Node3D.new()
	station.name = "FuelStation"
	root.add_child(station)
	var r := STATION
	var y := Island.FLAT
	var pad := Build.box_mesh(Vector3(r.size.x, 0.04, r.size.y + 3.5), Materials.surface("concrete", Color(0.7, 0.7, 0.72)), Vector3(r.get_center().x, y + 0.02, r.get_center().y - 1.75))
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	station.add_child(pad)
	# Canopy on four posts, with a neon sign along the road side.
	var metal := Materials.surface("metal", Color(0.8, 0.8, 0.84))
	var canopy_y := y + 4.6
	var canopy := Build.box_mesh(Vector3(r.size.x - 1.0, 0.4, 7.0), Build.material(Color(0.92, 0.92, 0.94), 0.4), Vector3(r.get_center().x, canopy_y, r.get_center().y))
	station.add_child(canopy)
	# A red stripe round the canopy's edge.
	var stripe := Build.glow_material(Color(0.85, 0.15, 0.2), 0.8)
	var cw := r.size.x - 0.9
	for dz in [-3.55, 3.55]:
		station.add_child(Build.box_mesh(Vector3(cw, 0.14, 0.04), stripe, Vector3(r.get_center().x, canopy_y - 0.05, r.get_center().y + dz)))
	for dx in [-cw / 2.0, cw / 2.0]:
		station.add_child(Build.box_mesh(Vector3(0.04, 0.14, 7.1), stripe, Vector3(r.get_center().x + dx, canopy_y - 0.05, r.get_center().y)))
	var lights := Build.glow_material(Color(1.0, 0.98, 0.92), 0.7)
	for x in [-4.0, 0.0, 4.0]:
		var panel := Build.box_mesh(Vector3(1.6, 0.03, 0.8), lights, Vector3(r.get_center().x + x, canopy_y - 0.22, r.get_center().y))
		_night_glow(station, panel)
	var posts := StaticBody3D.new()
	posts.name = "CanopyPosts"
	station.add_child(posts)
	for dx in [-1.0, 1.0]:
		for dz in [-1.0, 1.0]:
			var p := Vector3(r.get_center().x + dx * (r.size.x / 2.0 - 1.4), y, r.get_center().y + dz * 2.8)
			posts.add_child(Build.box_mesh(Vector3(0.3, 4.6, 0.3), metal, p + Vector3(0, 2.3, 0)))
			posts.add_child(Build.box_shape(Vector3(0.3, 4.6, 0.3), p + Vector3(0, 2.3, 0)))
	var station_sign := Label3D.new()
	station_sign.text = "FUEL"
	station_sign.font_size = 160
	station_sign.pixel_size = 0.007
	station_sign.outline_size = 18
	station_sign.modulate = Color(1.4, 0.3, 0.35)
	station_sign.outline_modulate = Color(1.0, 0.1, 0.15, 0.45)
	station_sign.shaded = false
	station_sign.position = Vector3(r.get_center().x, canopy_y + 0.05, r.get_center().y - 3.56)
	station_sign.rotation.y = PI  # faces the road (north)
	station.add_child(station_sign)
	# Two pumps on an island between the lanes.
	station.add_child(Build.box_mesh(Vector3(8.0, 0.15, 1.0), Materials.surface("concrete"), Vector3(r.get_center().x, y + 0.075, r.get_center().y)))
	for x in [-2.2, 2.2]:
		var pump: Node3D = preload("res://scripts/vehicles/fuel_pump.gd").new()
		pump.position = Vector3(r.get_center().x + x, y + 0.15, r.get_center().y)
		pump.rotation.y = PI / 2.0  # screens face the lanes either side
		station.add_child(pump)
	var light := OmniLight3D.new()
	light.position = Vector3(r.get_center().x, canopy_y - 1.4, r.get_center().y)
	light.light_color = Color(1.0, 0.98, 0.92)
	light.light_energy = 1.3
	light.omni_range = 12.0
	light.light_cull_mask = DayNight.OUTSIDE
	light.visible = false
	station.add_child(light)
	night_lights.append(light)
	# The kiosk behind.
	var kiosk := StaticBody3D.new()
	kiosk.name = "Kiosk"
	kiosk.position = Vector3(r.get_center().x, y, r.end.y + 1.5)
	station.add_child(kiosk)
	kiosk.add_child(Build.box_mesh(Vector3(6.0, 3.0, 3.0), Materials.surface("town_plaster"), Vector3(0, 1.5, 0)))
	kiosk.add_child(Build.box_shape(Vector3(6.0, 3.0, 3.0), Vector3(0, 1.5, 0)))
	kiosk.add_child(Build.box_mesh(Vector3(3.6, 1.5, 0.04), Build.material(Color(0.04, 0.05, 0.07), 0.08), Vector3(0.6, 1.4, -1.52)))
	_night_glow(kiosk, Build.box_mesh(Vector3(3.6, 1.5, 0.04), Build.glow_material(Color(1.0, 0.85, 0.6), 0.45), Vector3(0.6, 1.4, -1.525)))


# ---------------------------------------------------------------- lamps

func _build_lamps() -> void:
	# Along the road from the gate to town, then both sides through town.
	var spots: Array[Vector3] = []
	var travelled := 0.0
	for k in Island.ROAD.size() - 1:
		var a: Vector2 = Island.ROAD[k]
		var b: Vector2 = Island.ROAD[k + 1]
		var length := a.distance_to(b)
		var dir := (b - a) / length
		var side := Vector2(-dir.y, dir.x) * (Island.ROAD_HALF_WIDTH + 1.0)
		var t := 0.0
		while t < length:
			var p := a + dir * t + side
			# Not in the way of the driveway, where the car pulls out onto the road.
			var by_driveway := p.distance_to(Vector2(HouseExterior.GARAGE.get_center().x, 27.0)) < 7.0
			if travelled + t > 14.0 and not by_driveway:
				spots.append(Vector3(p.x, 0, p.y))
			t += LAMP_SPACING
		travelled += length
	for spot in spots:
		_street_lamp(Vector3(spot.x, _island.height_at(spot.x, spot.z), spot.z))


func _street_lamp(pos: Vector3) -> void:
	var lamp := StaticBody3D.new()
	lamp.name = "StreetLamp"
	lamp.position = pos
	root.add_child(lamp)
	var metal := Materials.surface("metal", Color(0.2, 0.2, 0.22))
	lamp.add_child(Build.cylinder_mesh(0.07, 4.6, metal, Vector3(0, 2.3, 0)))
	lamp.add_child(Build.cylinder_shape(0.1, 4.6, Vector3(0, 2.3, 0)))
	lamp.add_child(Build.box_mesh(Vector3(0.5, 0.12, 0.28), metal, Vector3(0, 4.62, 0)))
	var bulb_off := Build.material(Color(0.6, 0.6, 0.55), 0.3)
	var bulb_on := Build.glow_material(Color(1.0, 0.85, 0.6), 3.0)
	lamp.add_child(Build.box_mesh(Vector3(0.4, 0.03, 0.22), bulb_off, Vector3(0, 4.55, 0)))
	var glow := Build.box_mesh(Vector3(0.4, 0.03, 0.22), bulb_on, Vector3(0, 4.548, 0))
	_night_glow(lamp, glow)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 4.3, 0)
	light.light_color = Color(1.0, 0.8, 0.55)
	light.light_energy = 1.6
	light.omni_range = 11.0
	light.omni_attenuation = 1.2
	light.light_cull_mask = DayNight.OUTSIDE
	light.distance_fade_enabled = true
	light.distance_fade_begin = 55.0
	light.distance_fade_length = 15.0
	light.visible = false
	lamp.add_child(light)
	night_lights.append(light)
