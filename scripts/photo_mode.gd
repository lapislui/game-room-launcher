class_name PhotoMode
extends CanvasLayer
## P: the world pauses, the HUD hides and a free camera floats where you
## were standing. Fly about (WASD, Space/C up and down, Shift faster, mouse to
## look, wheel to zoom), then click (or Enter, or A on a pad) to take a photo.
## Photos are saved as PNGs in the game's photos folder, and copied into your
## Pictures folder under "Game Room Launcher" when there is one.
## P or Esc (B on a pad) goes back to the game. H hides these hints.

signal photo_taken(path: String)
signal closed

const SPEED := 4.0
const FAST := 12.0

var main: Node
var active := false
var camera: Camera3D
var last_photo := ""
var _yaw := 0.0
var _pitch := 0.0
var _hints: Label
var _flash: ColorRect
var _was_paused := false
var _hud_was_visible := true


func _init(owner_main: Node) -> void:
	name = "PhotoMode"
	main = owner_main
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "PhotoCamera"
	camera.process_mode = Node.PROCESS_MODE_ALWAYS
	main.add_child.call_deferred(camera)
	_hints = Label.new()
	_hints.add_theme_font_size_override("font_size", 15)
	_hints.add_theme_constant_override("outline_size", 6)
	_hints.add_theme_color_override("font_outline_color", Color.BLACK)
	_hints.position = Vector2(18, 14)
	_hints.visible = false
	add_child(_hints)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)


func open() -> void:
	if active:
		return
	active = true
	var eye: Camera3D = main.player.camera
	camera.global_transform = eye.global_transform
	camera.fov = eye.fov
	camera.far = eye.far
	var e := camera.global_basis.get_euler()
	_yaw = e.y
	_pitch = e.x
	camera.current = true
	_hud_was_visible = main.hud.visible
	main.hud.visible = false
	main.player.body_look.set_shadow_only(false)  # be in your own photos
	_was_paused = get_tree().paused
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_hints.text = _hint_text()
	_hints.visible = true


func close() -> void:
	if not active:
		return
	active = false
	get_tree().paused = _was_paused
	main.hud.visible = _hud_was_visible
	main.player.body_look.set_shadow_only(not main.player.third_person)
	main.player.camera.current = true
	_hints.visible = false
	closed.emit()


func _hint_text() -> String:
	if Glyphs.is_pad():
		return "PHOTO MODE    L stick fly   R stick look   LT/RT down/up   LB/RB zoom   A take photo   Y hide hints   B back"
	return "PHOTO MODE    WASD fly   Space / C up and down   Shift faster   Mouse look   Wheel zoom   Click or Enter take photo   H hide hints   P / Esc back"


func _input(event: InputEvent) -> void:
	if not active:
		return
	get_viewport().set_input_as_handled()
	var motion := event as InputEventMouseMotion
	if motion:
		_yaw -= motion.relative.x * 0.0025
		_pitch = clampf(_pitch - motion.relative.y * 0.0025, -1.5, 1.5)
		return
	var wheel := event as InputEventMouseButton
	if wheel and wheel.pressed:
		if wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.fov = clampf(camera.fov - 4.0, 12.0, 110.0)
			return
		if wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.fov = clampf(camera.fov + 4.0, 12.0, 110.0)
			return
	if event.is_action_pressed("photo_mode") or event.is_action_pressed("menu") \
			or (event is InputEventJoypadButton and event.is_action_pressed("crouch_toggle")):
		close()
	elif event.is_action_pressed("throw") or event.is_action_pressed("ui_accept") or event.is_action_pressed("jump") and event is InputEventJoypadButton:
		take_photo()
	elif event.is_action_pressed("tidy_up") or (event is InputEventJoypadButton and event.is_action_pressed("inventory")):
		_hints.visible = not _hints.visible
	elif event.is_action_pressed("hotbar_prev"):
		camera.fov = clampf(camera.fov + 6.0, 12.0, 110.0)
	elif event.is_action_pressed("hotbar_next"):
		camera.fov = clampf(camera.fov - 6.0, 12.0, 110.0)


func _process(delta: float) -> void:
	if not active:
		return
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	_yaw -= look.x * 2.0 * delta
	_pitch = clampf(_pitch - look.y * 2.0 * delta, -1.5, 1.5)
	camera.rotation = Vector3(_pitch, _yaw, 0)
	var move := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var rise := 0.0
	if Input.is_key_pressed(KEY_SPACE):
		rise += 1.0
	if Input.is_key_pressed(KEY_C) or Input.is_key_pressed(KEY_CTRL):
		rise -= 1.0
	rise += Input.get_action_strength("car_throttle") - Input.get_action_strength("car_brake")
	var speed := FAST if Input.is_action_pressed("sprint") else SPEED
	var dir := camera.global_basis * Vector3(move.x, 0, move.y) + Vector3.UP * rise
	camera.global_position += dir * speed * delta


## Saves what the camera sees (without the HUD) and flashes the screen.
func take_photo() -> String:
	var hints_were := _hints.visible
	_hints.visible = false
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame  # nothing is drawn headless (tests)
	else:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		image = Image.create(64, 36, false, Image.FORMAT_RGB8)
	_hints.visible = hints_were
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", " ")
	var file := "Game Room %s.png" % stamp
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://photos"))
	var path := "user://photos/" + file
	image.save_png(path)
	var pictures := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if not pictures.is_empty() and DirAccess.dir_exists_absolute(pictures) and not OS.has_feature("headless"):
		var folder := pictures.path_join("Game Room Launcher")
		if DirAccess.make_dir_recursive_absolute(folder) == OK:
			image.save_png(folder.path_join(file))
	last_photo = path
	_flash.color.a = 0.8
	var tween := create_tween()
	tween.tween_property(_flash, "color:a", 0.0, 0.35)
	Sfx.play_at(main.player, "click", 0.0, 1.6)
	photo_taken.emit(path)
	return path
