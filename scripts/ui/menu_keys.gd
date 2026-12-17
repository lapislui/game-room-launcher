class_name MenuKeys
extends Node
## Esc (or B / Start on a controller) for the pause screen. It runs while the
## world is paused, which the rest of the launcher doesn't.

var main: Node


func _init(owner_main: Node) -> void:
	name = "MenuKeys"
	main = owner_main
	process_mode = Node.PROCESS_MODE_ALWAYS


func _unhandled_input(event: InputEvent) -> void:
	if not main.is_menu_open():
		return
	if event.is_action_pressed("menu") or (event is InputEventJoypadButton and event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		main.menu_back()
