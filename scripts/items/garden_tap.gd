extends StaticBody3D
## A garden tap on the house's west wall: LMB with the watering can fills it.

func _init() -> void:
	name = "GardenTap"
	var brass := Build.material(Color(0.75, 0.6, 0.3), 0.3, 0.8)
	add_child(Build.box_mesh(Vector3(0.12, 0.12, 0.08), brass))
	add_child(Build.box_mesh(Vector3(0.04, 0.04, 0.16), brass, Vector3(0, -0.04, 0.1)))
	add_child(Build.box_mesh(Vector3(0.12, 0.02, 0.02), Build.material(Color(0.8, 0.1, 0.1), 0.5), Vector3(0, 0.08, 0.03)))
	add_child(Build.box_shape(Vector3(0.2, 0.2, 0.25)))


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	return "Garden tap      [LMB]  Fill the watering can (hold it first)"


func accepts_tool(tool_id: String) -> bool:
	return tool_id == "watering_can"


func use_tool(tool_id: String, player: Node) -> bool:
	if tool_id != "watering_can":
		return false
	player.selected_data()["water"] = WateringCan.CAPACITY
	Sfx.play_at(self, "drawer", -6.0, 0.6)
	player.toast("Filled the watering can.")
	return true
