extends StaticBody3D
## The stand under a game case. When its case has been carried off, E calls it back.

var case_body: Pickable


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	if case_body == null or case_body.held or case_body.is_home():
		return ""  # nothing to do: no focus, no prompt
	return "[E]  Put %s back on its stand" % case_body.display_name


func use(_player: Node) -> void:
	if case_body and not case_body.held:
		case_body.return_home()
