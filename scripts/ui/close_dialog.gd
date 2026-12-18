class_name CloseDialog
extends CanvasLayer
## Asked when you close the window (if Settings says "Ask me"): hide to the
## tray and keep getting reminders, or quit. "Don't ask again" remembers it.

signal chosen(choice: String, remember: bool)  # "tray", "quit" or "cancel"

var remember: CheckButton
var tray_button: Button
var quit_button: Button
var cancel_button: Button
var _mouse_before := Input.MOUSE_MODE_VISIBLE


func _init() -> void:
	name = "CloseDialog"
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.08, 0.14)
	style.border_color = Color(1.0, 0.45, 0.9, 0.7)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Close Game Room?"
	title.add_theme_font_size_override("font_size", 26)
	box.add_child(title)
	var text := Label.new()
	text.text = "Hide it in the tray and your reminders and alarms keep coming\n(as Windows notifications too). Quit and they stop until you open it again."
	text.modulate = Color(1, 1, 1, 0.8)
	box.add_child(text)
	remember = CheckButton.new()
	remember.text = "Don't ask again (change it in Settings)"
	box.add_child(remember)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	tray_button = _button(row, "Hide to tray", "tray")
	quit_button = _button(row, "Quit", "quit")
	cancel_button = _button(row, "Cancel", "cancel")


func _button(row: HBoxContainer, label: String, choice: String) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(130, 40)
	button.pressed.connect(func() -> void: pick(choice))
	row.add_child(button)
	return button


func open() -> void:
	remember.button_pressed = false
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true
	tray_button.grab_focus.call_deferred()


func pick(choice: String) -> void:
	visible = false
	if choice == "cancel":
		Input.mouse_mode = _mouse_before
	chosen.emit(choice, remember.button_pressed and choice != "cancel")


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu")):
		get_viewport().set_input_as_handled()
		pick("cancel")
