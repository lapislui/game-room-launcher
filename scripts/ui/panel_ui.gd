class_name PanelUI
extends Control
## Shared look for the full-screen windows (journal, planner, letters):
## a dim backdrop and a rounded panel in the middle. Closes on Esc, the
## window's own key, or B on a controller; locks the player's controls while
## it's open.

signal closed

var player: Node
var panel: PanelContainer
var box: VBoxContainer
var close_actions: Array[String] = ["menu"]


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.12, 0.96)
	style.border_color = Color(0.55, 0.35, 0.95, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", style)
	centre.add_child(panel)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)


func heading(text: String, font_size := 24) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.85, 0.75, 1.0))
	return label


func open_window() -> void:
	visible = true
	player.input_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	if not visible:
		return
	visible = false
	player.input_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	for action in close_actions:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			close()
			return
	if event is InputEventJoypadButton and event.is_action_pressed("crouch_toggle"):
		get_viewport().set_input_as_handled()
		close()
