class_name MainMenu
extends CanvasLayer
## The title screen: Continue (or Start), New game, Settings, Controls,
## Credits, Quit. Simple and quick to show: a gradient, the title and a
## column of buttons. The world waits, paused, behind it.

## A "New game" reloads the scene; this stops the menu showing again then.
static var skip_once := false

const CREDITS := "GAME ROOM LAUNCHER\n\nMade with Godot Engine.\n\nTextures and models: Poly Haven (CC0).\nItem icons, music and ambient sound: made for this game, CC0.\nCover art: SteamGridDB (your own key).\n\nAll items, places and people on the island are original."

var main: Node
var _panel: Control
var _buttons: VBoxContainer
var _continue: Button
var _new: Button
var _info: PanelContainer
var _info_label: Label
var _new_armed_until := 0.0


func _init(owner_main: Node) -> void:
	name = "MainMenu"
	main = owner_main
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)
	var bg := TextureRect.new()
	var gradient := GradientTexture2D.new()
	gradient.fill_from = Vector2(0, 0)
	gradient.fill_to = Vector2(1, 1)
	var colours := Gradient.new()
	colours.set_color(0, Color(0.09, 0.05, 0.2))
	colours.set_color(1, Color(0.02, 0.12, 0.2))
	colours.add_point(0.55, Color(0.22, 0.06, 0.3))
	gradient.gradient = colours
	bg.texture = gradient
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	_panel.add_child(bg)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	column.offset_left = 120
	column.offset_right = 620
	column.offset_top = -260
	column.offset_bottom = 260
	column.add_theme_constant_override("separation", 14)
	_panel.add_child(column)
	var title := Label.new()
	title.text = "GAME ROOM"
	title.add_theme_font_size_override("font_size", 78)
	title.add_theme_color_override("font_color", Color(1.0, 0.45, 0.85))
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_outline_color", Color(0.3, 0.05, 0.4))
	column.add_child(title)
	var tagline := Label.new()
	tagline.text = "your games, your island"
	tagline.add_theme_font_size_override("font_size", 22)
	tagline.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
	column.add_child(tagline)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 24)
	column.add_child(gap)
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 10)
	column.add_child(_buttons)
	_continue = _button("Continue", start)
	_new = _button("New game", new_game)
	_button("Settings", func() -> void: main.open_settings_from_main_menu())
	_button("Controls", func() -> void: show_info(main.controls_text()))
	_button("Credits", func() -> void: show_info(CREDITS))
	_button("Quit", func() -> void:
		main.save_now()
		get_tree().quit())
	_info = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.04, 0.1, 0.92)
	style.border_color = Color(0.55, 0.35, 0.95, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(20)
	_info.add_theme_stylebox_override("panel", style)
	_info.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_info.offset_left = -720
	_info.offset_right = -90
	_info.offset_top = -300
	_info.offset_bottom = 300
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_info.add_child(scroll)
	_info_label = Label.new()
	_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_label.custom_minimum_size = Vector2(580, 0)
	_info_label.add_theme_font_size_override("font_size", 16)
	scroll.add_child(_info_label)
	_info.visible = false
	_panel.add_child(_info)
	var version := Label.new()
	version.text = "Esc / B: back"
	version.modulate = Color(1, 1, 1, 0.4)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	version.offset_left = 20
	version.offset_top = -36
	_panel.add_child(version)
	visible = false


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(320, 48)
	button.add_theme_font_size_override("font_size", 22)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(action)
	_buttons.add_child(button)
	return button


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	_info.visible = false
	var has_save: bool = FileAccess.file_exists(main.save_path)
	_continue.text = "Continue" if has_save else "Start"
	_new.visible = has_save
	_new.text = "New game"
	get_tree().paused = true
	main.hud.visible = false
	main.player.input_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_continue.grab_focus()


## Into the game (the save, if any, was loaded at start).
func start() -> void:
	visible = false
	get_tree().paused = false
	main.hud.visible = true
	main.player.input_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Starts over: asks once ("click again"), then wipes the save and reloads.
func new_game() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _new_armed_until:
		skip_once = true
		get_tree().paused = false
		main.reset_world()
		return
	_new_armed_until = now + 4.0
	_new.text = "Click again: this wipes your saved island"


func show_info(text: String) -> void:
	_info_label.text = text
	_info.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _info.visible:
			_info.visible = false
			_continue.grab_focus()
