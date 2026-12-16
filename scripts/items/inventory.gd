class_name Inventory
extends RefCounted
## A set of slots. A slot is empty (null) or a Dictionary:
##   {"id": item id, "count": n, "data": {...}}            goods, tools, placeables
##   {"id": "object", "count": 1, "node": Pickable}        a real object, pocketed
## Pocketed objects stay in the scene, hidden and switched off (stash), so
## anything that points at them keeps working.

signal changed

var slots: Array = []


func _init(slot_count: int) -> void:
	slots.resize(slot_count)


func size() -> int:
	return slots.size()


func get_slot(index: int) -> Variant:
	_drop_freed(index)
	return slots[index]


func is_empty_slot(index: int) -> bool:
	return get_slot(index) == null


## Adds goods; returns how many didn't fit. Stacks first, then empty slots
## (starting at `prefer` if it's empty).
func add(id: String, count := 1, data := {}, prefer := -1) -> int:
	var left := count
	var limit := ItemDB.max_stack(id)
	if limit > 1:
		for i in slots.size():
			var s: Variant = get_slot(i)
			if s != null and s["id"] == id and s["count"] < limit:
				var put := mini(limit - int(s["count"]), left)
				s["count"] += put
				left -= put
				if left == 0:
					break
	while left > 0:
		var i := _free_slot(prefer)
		if i < 0:
			break
		var put := mini(limit, left)
		slots[i] = {"id": id, "count": put, "data": data.duplicate(true)}
		left -= put
		prefer = -1
	changed.emit()
	return left


## Pockets a real object (hides it). Returns false if there's no room.
func add_object(node: Pickable, prefer := -1) -> bool:
	var i := _free_slot(prefer)
	if i < 0 or node == null:
		return false
	stash(node)
	slots[i] = {"id": "object", "count": 1, "node": node}
	changed.emit()
	return true


func has_room_for(id: String) -> bool:
	if _free_slot(-1) >= 0:
		return true
	for i in slots.size():
		var s: Variant = get_slot(i)
		if s != null and s["id"] == id and s["count"] < ItemDB.max_stack(id):
			return true
	return false


func count_of(id: String) -> int:
	var total := 0
	for i in slots.size():
		var s: Variant = get_slot(i)
		if s != null and s["id"] == id:
			total += int(s["count"])
	return total


## Takes n from one slot; returns how many were taken.
func take(index: int, n := 1) -> int:
	var s: Variant = get_slot(index)
	if s == null:
		return 0
	var taken := mini(n, int(s["count"]))
	s["count"] -= taken
	if s["count"] <= 0:
		slots[index] = null
	changed.emit()
	return taken


## Empties a slot and returns what was in it.
func pop(index: int) -> Variant:
	var s: Variant = get_slot(index)
	slots[index] = null
	changed.emit()
	return s


func set_slot(index: int, value: Variant) -> void:
	slots[index] = value
	changed.emit()


## Moves (or merges, or swaps) one slot onto another, possibly in another inventory.
static func move(from: Inventory, from_index: int, to: Inventory, to_index: int) -> void:
	if from == to and from_index == to_index:
		return
	var a: Variant = from.get_slot(from_index)
	var b: Variant = to.get_slot(to_index)
	if a == null:
		return
	if b != null and a["id"] == b["id"] and a["id"] != "object" and ItemDB.max_stack(a["id"]) > 1:
		var room := ItemDB.max_stack(a["id"]) - int(b["count"])
		var put := mini(room, int(a["count"]))
		b["count"] += put
		a["count"] -= put
		if a["count"] <= 0:
			from.slots[from_index] = null
	else:
		from.slots[from_index] = b
		to.slots[to_index] = a
	from.changed.emit()
	if to != from:
		to.changed.emit()


func clear() -> void:
	for i in slots.size():
		slots[i] = null
	changed.emit()


func _free_slot(prefer: int) -> int:
	if prefer >= 0 and prefer < slots.size() and get_slot(prefer) == null:
		return prefer
	for i in slots.size():
		if get_slot(i) == null:
			return i
	return -1


## A pocketed object that was freed (a game case rebuilt from the library) is
## swapped for its replacement if there is one, or the slot empties.
func _drop_freed(index: int) -> void:
	var s: Variant = slots[index]
	if s != null and s["id"] == "object" and not is_instance_valid(s.get("node")):
		slots[index] = null


# ---------------------------------------------------------------- stashing

## Hides a real object and takes it out of physics while it's in a pocket.
static func stash(node: Pickable) -> void:
	if node.has_meta("stashed"):
		return
	node.set_meta("stashed", true)
	node.set_meta("stash_layer", node.collision_layer)
	node.set_meta("stash_mask", node.collision_mask)
	node.freeze = true
	node.collision_layer = 0
	node.collision_mask = 0
	node.visible = false
	node.process_mode = Node.PROCESS_MODE_DISABLED


## Brings a pocketed object back, at a spot.
static func unstash(node: Pickable, at: Vector3) -> void:
	if not node.has_meta("stashed"):
		return
	node.remove_meta("stashed")
	node.process_mode = Node.PROCESS_MODE_INHERIT
	node.visible = true
	node.collision_layer = int(node.get_meta("stash_layer", 1))
	node.collision_mask = int(node.get_meta("stash_mask", 1))
	node.global_position = at
	node.freeze = false
	node.linear_velocity = Vector3.ZERO
	node.angular_velocity = Vector3.ZERO


static func is_stashed(node: Node) -> bool:
	return node.has_meta("stashed")


# ---------------------------------------------------------------- saving

## Goods are saved as they are; objects by their save id.
func to_data() -> Array:
	var out := []
	for i in slots.size():
		var s: Variant = get_slot(i)
		if s == null:
			out.append(null)
		elif s["id"] == "object":
			var node: Node = s["node"]
			var ref := ""
			if node.get("kind") == "game":
				ref = "case:" + str(node.exe_path)
			elif node.has_meta("save_id"):
				ref = node.get_meta("save_id")
			if ref.is_empty():
				out.append(null)
			else:
				out.append({"object": ref})
		else:
			out.append({"id": s["id"], "count": s["count"], "data": s.get("data", {})})
	return out


func from_data(data: Array, find_object: Callable) -> void:
	for i in slots.size():
		slots[i] = null
	for i in mini(data.size(), slots.size()):
		var entry: Variant = data[i]
		if entry is Dictionary:
			if entry.has("object"):
				var node: Pickable = find_object.call(str(entry["object"]))
				if node:
					stash(node)
					slots[i] = {"id": "object", "count": 1, "node": node}
			elif ItemDB.has(str(entry.get("id", ""))):
				slots[i] = {"id": str(entry["id"]), "count": int(entry.get("count", 1)), "data": entry.get("data", {})}
	changed.emit()
