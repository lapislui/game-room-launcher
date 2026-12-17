extends Placeable
## A wooden storage crate: 12 slots. E or Tab while looking at it opens it.

const SLOTS := 12

var contents := Inventory.new(SLOTS)
var title := "Storage crate"


func build_look() -> void:
	var wood := Materials.surface("fence_wood", Color(0.95, 0.8, 0.6))
	add_child(Build.box_mesh(Vector3(0.8, 0.5, 0.55), wood, Vector3(0, 0.25, 0)))
	add_child(Build.box_mesh(Vector3(0.84, 0.06, 0.59), Materials.surface("fence_wood", Color(0.7, 0.55, 0.4)), Vector3(0, 0.52, 0)))
	var metal := Materials.surface("metal", Color(0.35, 0.35, 0.38))
	for x in [-0.36, 0.36]:
		add_child(Build.box_mesh(Vector3(0.05, 0.5, 0.57), metal, Vector3(x, 0.25, 0)))
	add_child(Build.box_shape(Vector3(0.84, 0.55, 0.59), Vector3(0, 0.275, 0)))


func footprint() -> Vector3:
	return Vector3(0.84, 0.55, 0.59)


func info() -> String:
	var used := 0
	for i in contents.size():
		if not contents.is_empty_slot(i):
			used += 1
	return "%s (%d/%d)      [E]  Open" % [title, used, contents.size()]


func use(player: Node) -> void:
	player.open_container(contents, title)
	if title == "Starter crate":
		player.did("open_starter")


func pick_up_blocker() -> String:
	for i in contents.size():
		if not contents.is_empty_slot(i):
			return "Empty the crate first."
	return ""


func get_state() -> Dictionary:
	return {"contents": contents.to_data(), "title": title, "slots": contents.size()}


func set_state(state: Dictionary) -> void:
	title = str(state.get("title", title))
	var slots := clampi(int(state.get("slots", SLOTS)), SLOTS, 27)
	if slots != contents.size():
		contents = Inventory.new(slots)
	var finder: Callable = Placeable.object_finder if Placeable.object_finder.is_valid() \
		else func(_ref: String) -> Pickable: return null
	contents.from_data(state.get("contents", []), finder)
