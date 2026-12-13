extends Pickable
## The TV remote. Pick it up, point anywhere, right-click to change channel:
## the TV flips through every game in the room.


func setup() -> void:
	name = "TVRemote"
	display_name = "TV remote"
	mass = 0.15
	continuous_cd = true
	can_sleep = false  # lives in a drawer: must ride along when the drawer moves
	var size := Vector3(0.05, 0.025, 0.17)
	Build.add_box(self, size, Vector3.ZERO, Build.material(Color(0.12, 0.12, 0.14), 0.5))
	Build.add_box(self, Vector3(0.018, 0.006, 0.018), Vector3(0, 0.015, 0.05), Build.glow_material(Color(1.0, 0.25, 0.2), 0.8), false)


func get_held_prompt() -> String:
	return "[RMB]  Change channel"


func use_held(_player: Node) -> void:
	var tv := get_tree().get_first_node_in_group("tv")
	if tv:
		tv.next_channel()
