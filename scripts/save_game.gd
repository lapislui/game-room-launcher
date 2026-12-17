class_name SaveGame
extends RefCounted
## Remembers the house and the island between runs: where you are (or that
## you're in the car), the time of day, which doors, drawers and lights are
## open or on, the TV and radio, where every loose object is, and the car:
## where it's parked, its fuel, lights, radio and what's on its seat. Also
## your backpack, everything you've put down (panels, planters, crates and
## what's in them), goods lying around, and the car's boot and condition.
## Game cases aren't saved: they live on their shelves, built from the library.
##
## Saved as JSON at user://save.json, written to a temporary file first and
## then moved over the old one, so a crash mid-write can't leave a half file.

const DEFAULT_PATH := "user://save.json"
const VERSION := 1

var path := DEFAULT_PATH
var last_error := ""


func _init(save_path := DEFAULT_PATH) -> void:
	path = save_path


## Gives every loose object a stable name to be saved under (its path when the
## world was built). Call once after building, before anything moves.
static func tag_objects(main: Node) -> void:
	for item in _loose_objects(main):
		if not item.has_meta("save_id"):
			item.set_meta("save_id", str(main.get_path_to(item)))


func save(main: Node) -> bool:
	var data := collect(main)
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		last_error = "Couldn't save the game (%s)." % error_string(FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	var err := DirAccess.rename_absolute(temp, path)
	if err != OK:
		last_error = "Couldn't save the game (%s)." % error_string(err)
		return false
	return true


## Loads the save if there is one. Returns true if a save was applied.
func load_into(main: Node) -> bool:
	last_error = ""
	if not FileAccess.file_exists(path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary or int(parsed.get("version", 0)) != VERSION:
		last_error = "The saved game couldn't be read, so the house starts fresh."
		return false
	apply(main, parsed)
	return true


func delete() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


# ---------------------------------------------------------------- collect

func collect(main: Node) -> Dictionary:
	var player: Node3D = main.player
	var car: Car = main.car
	var data := {
		"version": VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"hour": main.day_night.hour if main.day_night else 17.0,
		"player": {
			"position": _vec(player.global_position),
			"yaw": player.rotation.y,
			"pitch": player.head.rotation.x,
			"driving": player.driving != null,
			"flashlight": player.flashlight_on,
		},
		"doors": {},
		"drawers": {},
		"switches": {},
		"objects": {},
	}
	for door in main.find_children("*", "AnimatableBody3D", true, false):
		var key := str(main.get_path_to(door))
		if door.has_method("_set_swing"):
			data["doors"][key] = door.is_open
		elif door.get("contents") != null:
			data["drawers"][key] = door.is_open
	data["doors"]["garage"] = main.world.find_child("GarageDoor", true, false).is_open
	data["switches"] = {
		"game_room_lights": main.game_room.light_switch.is_on,
		"bedroom_lights": main.bedroom.light_switch.is_on,
		"tv": main.tv.is_on,
		"radio": main.bedroom.radio.is_on,
	}
	for item in _loose_objects(main):
		if not item.has_meta("save_id") or item.held:
			continue
		var entry := {"transform": _xform(item.global_transform)}
		if item.get("litres") != null:
			entry["litres"] = item.litres
		data["objects"][item.get_meta("save_id")] = entry
	if car:
		var cargo := []
		for item in car.cargo:
			if is_instance_valid(item) and item.has_meta("save_id"):
				cargo.append(item.get_meta("save_id"))
		data["car"] = {
			"transform": _xform(car.global_transform),
			"fuel": car.fuel,
			"headlights": car.headlights_on,
			"radio": car.radio_on,
			"chase_camera": car.chase_camera,
			"cargo": cargo,
			"condition": car.condition,
			"boot": car.boot.to_data(),
		}
	if main.get("weather"):
		data["weather"] = main.weather.get_state()
		data["goals"] = main.goals.get_state()
		data["collectibles"] = main.collectibles.get_state()
		data["post"] = main.post.get_state()
	data["inventory"] = player.inventory.to_data()
	data["selected"] = player.selected
	var placed := []
	if main.placed_root:
		for node in main.placed_root.get_children():
			if node is Placeable and not node.is_queued_for_deletion():
				placed.append({"id": node.item_id, "transform": _xform(node.global_transform), "state": node.get_state()})
	if car:  # up on the roof rack: kept relative to the car
		for node in car.get_children():
			if node is Placeable and not node.is_queued_for_deletion():
				placed.append({"id": node.item_id, "transform": _xform(node.transform), "state": node.get_state(), "on_car": true})
	data["placed"] = placed
	var drops := []
	if main.drops_root:
		for node in main.drops_root.get_children():
			if node is ItemPickup and not node.is_queued_for_deletion() and not node.held:
				drops.append({"id": node.item_id, "count": node.count, "data": node.data, "transform": _xform(node.global_transform)})
	data["drops"] = drops
	return data


# ---------------------------------------------------------------- apply

func apply(main: Node, data: Dictionary) -> void:
	Sfx.muted = true  # no door slams and clicks while the house is put back
	if main.day_night and data.has("hour"):
		main.day_night.set_hour(float(data["hour"]))
	var doors: Dictionary = data.get("doors", {})
	for key in doors:
		if key == "garage":
			var garage: Node = main.world.find_child("GarageDoor", true, false)
			if garage and bool(doors[key]) != garage.is_open:
				garage.is_open = bool(doors[key])
				garage._set_closed_amount(0.0 if garage.is_open else 1.0)
			continue
		var door: Node = main.get_node_or_null(NodePath(key))
		if door and door.has_method("_set_swing"):
			door.is_open = bool(doors[key])
			door._set_swing(door.OPEN_ANGLE if door.is_open else 0.0)
	var drawers: Dictionary = data.get("drawers", {})
	for key in drawers:
		var drawer: Node = main.get_node_or_null(NodePath(key))
		if drawer and drawer.get("contents") != null:
			drawer.is_open = bool(drawers[key])
			drawer.position.z = drawer._closed_z + (drawer.SLIDE if drawer.is_open else 0.0)
	var switches: Dictionary = data.get("switches", {})
	_set_toggle(main.game_room.light_switch, switches.get("game_room_lights"))
	_set_toggle(main.bedroom.light_switch, switches.get("bedroom_lights"))
	_set_toggle(main.tv, switches.get("tv"))
	_set_toggle(main.bedroom.radio, switches.get("radio"))

	var by_id := {}
	for item in _loose_objects(main):
		if item.has_meta("save_id"):
			by_id[item.get_meta("save_id")] = item
	var objects: Dictionary = data.get("objects", {})
	for id in objects:
		var item: Pickable = by_id.get(id)
		if item == null:
			continue
		var entry: Dictionary = objects[id]
		item.global_transform = _to_xform(entry.get("transform", []), item.global_transform)
		item.linear_velocity = Vector3.ZERO
		item.angular_velocity = Vector3.ZERO
		item.sleeping = true
		if entry.has("litres") and item.get("litres") != null:
			item.litres = float(entry["litres"])

	var car: Car = main.car
	var car_data: Dictionary = data.get("car", {})
	if car and not car_data.is_empty():
		car.global_transform = _to_xform(car_data.get("transform", []), car.global_transform)
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		car.fuel = clampf(float(car_data.get("fuel", car.fuel)), 0.0, Car.FUEL_CAPACITY)
		if bool(car_data.get("headlights", false)) != car.headlights_on:
			car.toggle_headlights()
		if bool(car_data.get("radio", false)) != car.radio_on:
			car.toggle_radio()
		car.chase_camera = bool(car_data.get("chase_camera", false))
		for id in car_data.get("cargo", []):
			if by_id.has(id):
				car.store(by_id[id])
		car.condition = clampf(float(car_data.get("condition", 1.0)), 0.0, 1.0)

	# Pocketed things are found by their save id; game cases by their exe.
	var find_object := func(ref: String) -> Pickable:
		if ref.begins_with("case:"):
			return main._case_for_exe(ref.substr(5)) as Pickable
		return by_id.get(ref)
	Placeable.object_finder = find_object
	if car and car_data.has("boot"):
		car.boot.from_data(car_data["boot"], find_object)
	if data.has("placed") and main.placed_root:
		main.player.clear_focus()
		for node in main.placed_root.get_children():
			node.free()
		if car:
			for node in car.get_children():
				if node is Placeable:
					node.free()
		for entry: Variant in data["placed"]:
			if not entry is Dictionary:
				continue
			var placed := Placeable.create(str(entry.get("id", "")))
			if placed == null:
				continue
			var state: Variant = entry.get("state", {})
			if entry.get("on_car", false) and car:
				car.add_child(placed)
				placed.transform = _to_xform(entry.get("transform", []), Transform3D.IDENTITY)
				car.add_collision_exception_with(placed)
				placed.set_state(state if state is Dictionary else {})
				Placeable.apply_layer(placed, 1 | 2 | DayNight.OUTSIDE)
				continue
			main.placed_root.add_child(placed)
			placed.global_transform = _to_xform(entry.get("transform", []), Transform3D.IDENTITY)
			placed.set_state(state if state is Dictionary else {})
			Placeable.apply_layer(placed, main.layer_for(placed.global_position))
	if data.has("drops") and main.drops_root:
		for node in main.drops_root.get_children():
			node.free()
		for entry: Variant in data["drops"]:
			if not entry is Dictionary or not ItemDB.has(str(entry.get("id", ""))):
				continue
			var extra: Variant = entry.get("data", {})
			var pickup := ItemPickup.make(str(entry["id"]), maxi(1, int(entry.get("count", 1))), extra if extra is Dictionary else {})
			main.drops_root.add_child(pickup)
			pickup.global_transform = _to_xform(entry.get("transform", []), Transform3D.IDENTITY)
			Placeable.apply_layer(pickup, main.layer_for(pickup.global_position))
	if data.has("inventory"):
		var inv: Variant = data["inventory"]
		main.player.inventory.from_data(inv if inv is Array else [], find_object)
		main.player.select(clampi(int(data.get("selected", 0)), 0, 8))
	Placeable.object_finder = Callable()
	if main.get("weather"):
		if data.get("weather") is Dictionary:
			main.weather.set_state(data["weather"])
		if data.get("goals") is Dictionary:
			main.goals.set_state(data["goals"])
		if data.get("collectibles") is Array:
			main.collectibles.set_state(data["collectibles"])
		if data.get("post") is Dictionary:
			main.post.set_state(data["post"])

	var p: Dictionary = data.get("player", {})
	var player: Node3D = main.player
	if not p.is_empty():
		player.global_position = _to_vec(p.get("position", []), player.global_position)
		player.velocity = Vector3.ZERO
		player.rotation.y = float(p.get("yaw", player.rotation.y))
		player.head.rotation.x = float(p.get("pitch", 0.0))
		if bool(p.get("flashlight", false)) != player.flashlight_on:
			player.toggle_flashlight()
		if bool(p.get("driving", false)) and car:
			car.enter(player)
	Sfx.muted = false


static func _set_toggle(node: Node, wanted: Variant) -> void:
	if node != null and wanted != null and bool(wanted) != node.is_on:
		node.use(null)


static func _loose_objects(main: Node) -> Array[Pickable]:
	var found: Array[Pickable] = []
	for node in main.find_children("*", "RigidBody3D", true, false):
		if node is Pickable and node.get("kind") != "game":
			found.append(node)
	return found


static func _vec(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func _to_vec(a: Variant, fallback: Vector3) -> Vector3:
	if a is Array and a.size() == 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback


static func _xform(t: Transform3D) -> Array:
	var q := t.basis.get_rotation_quaternion()
	return [t.origin.x, t.origin.y, t.origin.z, q.x, q.y, q.z, q.w]


static func _to_xform(a: Variant, fallback: Transform3D) -> Transform3D:
	if not a is Array or a.size() != 7:
		return fallback
	var q := Quaternion(float(a[3]), float(a[4]), float(a[5]), float(a[6])).normalized()
	return Transform3D(Basis(q), Vector3(float(a[0]), float(a[1]), float(a[2])))
