extends Placeable
## Collects rainwater over time (faster in rain, once there's weather). LMB on
## it with the watering can to fill the can.

const CAPACITY := 20.0
const PER_HOUR := 2.0  # outdoors, units per game hour

var water := 6.0
var _surface: MeshInstance3D


func build_look() -> void:
	var wood := Materials.surface("fence_wood", Color(0.55, 0.75, 0.55))
	add_child(Build.cylinder_mesh(0.32, 0.9, wood, Vector3(0, 0.45, 0)))
	var band := Materials.surface("metal", Color(0.3, 0.3, 0.33))
	for y in [0.2, 0.7]:
		add_child(Build.cylinder_mesh(0.335, 0.05, band, Vector3(0, y, 0)))
	_surface = Build.cylinder_mesh(0.29, 0.02, Build.material(Color(0.25, 0.5, 0.75), 0.05, 0.2), Vector3(0, 0.5, 0))
	add_child(_surface)
	add_child(Build.box_mesh(Vector3(0.12, 0.05, 0.05), band, Vector3(0, 0.12, 0.34)))
	add_child(Build.cylinder_shape(0.34, 0.92, Vector3(0, 0.46, 0)))
	_show_level()


func footprint() -> Vector3:
	return Vector3(0.7, 0.92, 0.7)


func info() -> String:
	return "Rain barrel: %d%% full" % roundi(water / CAPACITY * 100.0)


func add_water(amount: float) -> void:
	water = clampf(water + amount, 0.0, CAPACITY)
	_show_level()


func _show_level() -> void:
	if _surface:
		_surface.position.y = 0.08 + 0.8 * water / CAPACITY
		_surface.visible = water > 0.2


func accepts_tool(tool_id: String) -> bool:
	return tool_id == "watering_can"


func use_tool(tool_id: String, player: Node) -> bool:
	if tool_id != "watering_can":
		return false
	var data: Dictionary = player.selected_data()
	var room := WateringCan.CAPACITY - float(data.get("water", 0.0))
	var poured := minf(room, water)
	if poured <= 0.0:
		player.toast("The barrel is empty." if water <= 0.0 else "The watering can is already full.")
		return true
	data["water"] = float(data.get("water", 0.0)) + poured
	add_water(-poured)
	Sfx.play_at(self, "drawer", -6.0, 0.6)
	player.toast("Filled the watering can.")
	return true


func get_state() -> Dictionary:
	return {"water": water}


func set_state(state: Dictionary) -> void:
	water = clampf(float(state.get("water", 0.0)), 0.0, CAPACITY)
	_show_level()
