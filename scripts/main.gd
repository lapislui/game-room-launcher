extends Node3D
## Builds the launcher room, places a game case on a pedestal for every game
## in the library, and handles launching, adding and removing games.
## The room is generated in code so it stays easy to resize and restyle.

const ROOM_SIZE := Vector3(12.0, 4.0, 12.0)  # width (x), height (y), depth (z)
const WALL_THICKNESS := 0.3
const PLAYER_SPAWN := Vector3(0.0, 0.05, 4.0)

const STAND_SPACING := 1.8
const WALL_GAP := 1.0  # distance from a wall to the pedestals along it
const PEDESTAL_HEIGHT := 0.9
const PEDESTAL_RADIUS := 0.38
const ADD_STATION_POS := Vector3(-2.2, 0.0, 1.6)  # front-left of the spawn, visible on first launch

const PlayerScript := preload("res://scripts/player.gd")
const GameCaseScript := preload("res://scripts/game_case.gd")

const FLOOR_COLOR := Color(0.32, 0.24, 0.18)
const WALL_COLOR := Color(0.78, 0.74, 0.68)
const CEILING_COLOR := Color(0.9, 0.9, 0.9)
const PEDESTAL_COLOR := Color(0.16, 0.16, 0.18)
const ADD_STATION_COLOR := Color(0.2, 0.75, 0.45)

## Overridable before the node enters the tree (the smoke test uses its own file).
var library_path := GameLibrary.DEFAULT_PATH

var library: GameLibrary
var player: CharacterBody3D

var _games_root: Node3D
var _prompt_label: Label
var _toast_label: Label
var _toast_tween: Tween
var _file_dialog: FileDialog
var _name_dialog: ConfirmationDialog
var _name_edit: LineEdit
var _remove_dialog: ConfirmationDialog
var _pending_exe := ""


func _ready() -> void:
	_setup_input_map()
	_build_environment()
	_build_room()
	_spawn_props()
	_spawn_player()
	_build_hud()
	_build_dialogs()

	library = GameLibrary.new(library_path)
	if not library.load_games():
		show_toast(library.last_error, true)
	_games_root = Node3D.new()
	_games_root.name = "Games"
	add_child(_games_root)
	_build_add_station()
	rebuild_games()


# ---------------------------------------------------------------- controls

# Controls live here (not in project.godot) so the bindings are readable in one place.
func _setup_input_map() -> void:
	var bindings := {
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE],
		"sprint": [KEY_SHIFT],
		"toggle_mouse": [KEY_ESCAPE],
		"interact": [KEY_E],
		"remove_game": [KEY_X],
	}
	for action: String in bindings:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for keycode: Key in bindings[action]:
			var event := InputEventKey.new()
			event.physical_keycode = keycode
			InputMap.action_add_event(action, event)


# ---------------------------------------------------------------- room

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.05, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.55, 0.65)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var light_positions: Array[Vector3] = [
		Vector3(-3.0, ROOM_SIZE.y - 0.5, -3.0),
		Vector3(3.0, ROOM_SIZE.y - 0.5, 3.0),
	]
	for pos in light_positions:
		var light := OmniLight3D.new()
		light.position = pos
		light.omni_range = 10.0
		light.light_energy = 1.4
		light.light_color = Color(1.0, 0.9, 0.78)
		light.shadow_enabled = true
		add_child(light)


func _build_room() -> void:
	var w := ROOM_SIZE.x
	var h := ROOM_SIZE.y
	var d := ROOM_SIZE.z
	var t := WALL_THICKNESS

	_add_static_box("Floor", Vector3(w, t, d), Vector3(0, -t / 2.0, 0), FLOOR_COLOR)
	_add_static_box("Ceiling", Vector3(w, t, d), Vector3(0, h + t / 2.0, 0), CEILING_COLOR)
	_add_static_box("WallNorth", Vector3(w + 2.0 * t, h, t), Vector3(0, h / 2.0, -d / 2.0 - t / 2.0), WALL_COLOR)
	_add_static_box("WallSouth", Vector3(w + 2.0 * t, h, t), Vector3(0, h / 2.0, d / 2.0 + t / 2.0), WALL_COLOR)
	_add_static_box("WallWest", Vector3(t, h, d), Vector3(-w / 2.0 - t / 2.0, h / 2.0, 0), WALL_COLOR)
	_add_static_box("WallEast", Vector3(t, h, d), Vector3(w / 2.0 + t / 2.0, h / 2.0, 0), WALL_COLOR)


func _add_static_box(node_name: String, size: Vector3, pos: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.add_child(_make_box_collision(size))
	body.add_child(_make_mesh(_box_mesh(size), color, 0.85))
	add_child(body)
	return body


# Loose crates in the corner by the spawn point, for the physics fun.
func _spawn_props() -> void:
	var crates := [
		{"pos": Vector3(4.6, 0.6, 4.6), "size": 0.6, "color": Color(0.8, 0.45, 0.2)},
		{"pos": Vector3(3.8, 0.6, 4.8), "size": 0.5, "color": Color(0.25, 0.55, 0.8)},
		{"pos": Vector3(4.7, 0.6, 3.7), "size": 0.7, "color": Color(0.35, 0.7, 0.4)},
		{"pos": Vector3(4.6, 1.4, 4.6), "size": 0.45, "color": Color(0.75, 0.3, 0.45)},
	]
	for i in crates.size():
		var c: Dictionary = crates[i]
		var size := Vector3.ONE * float(c["size"])
		var body := RigidBody3D.new()
		body.name = "Crate%d" % i
		body.mass = 2.0
		body.position = c["pos"]
		body.add_child(_make_box_collision(size))
		body.add_child(_make_mesh(_box_mesh(size), c["color"], 0.6))
		add_child(body)


func _spawn_player() -> void:
	player = PlayerScript.new()
	player.name = "Player"
	player.position = PLAYER_SPAWN
	add_child(player)
	player.focus_changed.connect(_on_player_focus_changed)
	player.interacted.connect(_on_player_interacted)
	player.remove_requested.connect(_on_player_remove_requested)


# ---------------------------------------------------------------- game stands

func rebuild_games() -> void:
	player.clear_focus()
	for child in _games_root.get_children():
		_games_root.remove_child(child)
		child.queue_free()

	var slots := _stand_slots(library.games.size())
	for i in library.games.size():
		var game: Dictionary = library.games[i]
		var stand := _make_stand(
			"Stand%d" % i, slots[i],
			GameCaseScript.KIND_GAME, game["name"], game["exe"], _color_for(game["name"])
		)
		_games_root.add_child(stand)


func _build_add_station() -> void:
	var to_spawn := PLAYER_SPAWN - ADD_STATION_POS
	var yaw := atan2(to_spawn.x, to_spawn.z)
	var t := Transform3D(Basis(Vector3.UP, yaw), ADD_STATION_POS)
	var stand := _make_stand("AddStation", t, GameCaseScript.KIND_ADD, "+ ADD GAME", "", ADD_STATION_COLOR)
	add_child(stand)


## One transform per game: along the north, west and east walls first, then
## rows across the middle. Each stand's front (+Z) faces into the room.
func _stand_slots(count: int) -> Array[Transform3D]:
	var slots: Array[Transform3D] = []
	var half_w := ROOM_SIZE.x / 2.0 - WALL_GAP
	var half_d := ROOM_SIZE.z / 2.0 - WALL_GAP

	var x := -half_w + 0.5
	while x <= half_w - 0.5 + 0.001:  # north wall, facing south
		slots.append(Transform3D(Basis(), Vector3(x, 0.0, -half_d)))
		x += STAND_SPACING

	var z := -half_d + STAND_SPACING
	while z <= half_d - 2.0:  # west wall faces east, east wall faces west
		slots.append(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-half_w, 0.0, z)))
		slots.append(Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(half_w, 0.0, z)))
		z += STAND_SPACING

	var row_z := -half_d + STAND_SPACING * 1.5
	while slots.size() < count:  # overflow rows in the middle, facing the spawn
		x = -STAND_SPACING * 1.5
		while x <= STAND_SPACING * 1.5 + 0.001 and slots.size() < count:
			slots.append(Transform3D(Basis(), Vector3(x, 0.0, row_z)))
			x += STAND_SPACING
		row_z += STAND_SPACING
	return slots


func _make_stand(node_name: String, t: Transform3D, kind: String, title: String, exe: String, color: Color) -> Node3D:
	var stand := Node3D.new()
	stand.name = node_name
	stand.transform = t

	var pedestal := StaticBody3D.new()
	pedestal.name = "Pedestal"
	pedestal.position.y = PEDESTAL_HEIGHT / 2.0
	var cylinder_shape := CylinderShape3D.new()
	cylinder_shape.height = PEDESTAL_HEIGHT
	cylinder_shape.radius = PEDESTAL_RADIUS
	var cylinder_collision := CollisionShape3D.new()
	cylinder_collision.shape = cylinder_shape
	pedestal.add_child(cylinder_collision)
	var cylinder_mesh := CylinderMesh.new()
	cylinder_mesh.height = PEDESTAL_HEIGHT
	cylinder_mesh.top_radius = PEDESTAL_RADIUS
	cylinder_mesh.bottom_radius = PEDESTAL_RADIUS * 1.1
	pedestal.add_child(_make_mesh(cylinder_mesh, PEDESTAL_COLOR, 0.4))
	stand.add_child(pedestal)

	var case_body: StaticBody3D = GameCaseScript.new()
	case_body.setup(kind, title, exe, color)
	case_body.position.y = PEDESTAL_HEIGHT + GameCaseScript.SIZE.y / 2.0 + 0.01
	stand.add_child(case_body)

	var spot := SpotLight3D.new()
	spot.position = Vector3(0.0, 2.6, 0.9)
	spot.rotation.x = deg_to_rad(-62.0)
	spot.spot_range = 3.5
	spot.spot_angle = 22.0
	spot.light_energy = 1.6
	stand.add_child(spot)
	return stand


func _color_for(title: String) -> Color:
	var hue := float(absi(title.hash()) % 360) / 360.0
	return Color.from_hsv(hue, 0.55, 0.7)


# ---------------------------------------------------------------- HUD

func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	add_child(hud)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(center)

	var crosshair := ColorRect.new()
	crosshair.custom_minimum_size = Vector2(6, 6)
	crosshair.color = Color(1, 1, 1, 0.85)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(crosshair)

	var hint := Label.new()
	hint.text = "WASD move   Shift sprint   Space jump   E use   X remove   Esc free mouse"
	hint.position = Vector2(16, 12)
	hint.modulate = Color(1, 1, 1, 0.7)
	hud.add_child(hint)

	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -130.0
	bottom.offset_bottom = -40.0
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bottom)

	_toast_label = _make_hud_label(20)
	_toast_label.modulate.a = 0.0
	bottom.add_child(_toast_label)

	_prompt_label = _make_hud_label(24)
	bottom.add_child(_prompt_label)


func _make_hud_label(font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func show_toast(text: String, is_error := false) -> void:
	if text.is_empty():
		return
	if is_error:
		push_warning(text)
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4) if is_error else Color.WHITE)
	_toast_label.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(3.0)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.6)


# ---------------------------------------------------------------- dialogs

func _build_dialogs() -> void:
	_file_dialog = FileDialog.new()
	_file_dialog.title = "Pick the game's .exe"
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.filters = PackedStringArray(["*.exe ; Programs", "*.lnk ; Shortcuts"])
	_file_dialog.use_native_dialog = true
	_file_dialog.file_selected.connect(_on_exe_selected)
	_file_dialog.canceled.connect(_unlock_input)
	add_child(_file_dialog)

	_name_dialog = ConfirmationDialog.new()
	_name_dialog.title = "Name this game"
	_name_dialog.ok_button_text = "Add to room"
	_name_edit = LineEdit.new()
	_name_edit.custom_minimum_size = Vector2(420, 0)
	_name_dialog.add_child(_name_edit)
	_name_dialog.register_text_enter(_name_edit)
	_name_dialog.confirmed.connect(_on_name_confirmed)
	_name_dialog.canceled.connect(_unlock_input)
	add_child(_name_dialog)

	_remove_dialog = ConfirmationDialog.new()
	_remove_dialog.title = "Remove game"
	_remove_dialog.ok_button_text = "Remove"
	_remove_dialog.confirmed.connect(_on_remove_confirmed)
	_remove_dialog.canceled.connect(_unlock_input)
	add_child(_remove_dialog)


func _lock_input() -> void:
	player.input_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unlock_input() -> void:
	player.input_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- player events

func _on_player_focus_changed(target: Node) -> void:
	_prompt_label.text = target.get_prompt() if target and target.has_method("get_prompt") else ""


func _on_player_interacted(target: Node) -> void:
	if target.kind == GameCaseScript.KIND_ADD:
		_lock_input()
		_file_dialog.popup_centered_ratio(0.6)
		return

	var error := GameLauncher.launch(target.exe_path)
	if error.is_empty():
		show_toast("Launching %s..." % target.game_name)
	else:
		show_toast(error, true)


func _on_player_remove_requested(target: Node) -> void:
	if target.kind != GameCaseScript.KIND_GAME:
		return
	_pending_exe = target.exe_path
	_remove_dialog.dialog_text = "Remove %s from the room?\nThe game itself stays installed." % target.game_name
	_lock_input()
	_remove_dialog.popup_centered()


func _on_exe_selected(path: String) -> void:
	if library.has_exe(path):
		show_toast("That game is already in the room", true)
		_unlock_input()
		return
	_pending_exe = path
	_name_edit.text = GameLibrary.suggest_name(path)
	_name_dialog.popup_centered()
	_name_edit.grab_focus()
	_name_edit.select_all()


func _on_name_confirmed() -> void:
	if library.add_game(_name_edit.text, _pending_exe):
		show_toast("Added %s" % _name_edit.text.strip_edges())
		rebuild_games()
	else:
		show_toast(library.last_error, true)
	_pending_exe = ""
	_unlock_input()


func _on_remove_confirmed() -> void:
	if library.remove_game(_pending_exe):
		show_toast("Removed from the room")
		rebuild_games()
	else:
		show_toast(library.last_error, true)
	_pending_exe = ""
	_unlock_input()


# ---------------------------------------------------------------- mesh helpers

func _make_box_collision(size: Vector3) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	return collision


func _box_mesh(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _make_mesh(mesh: PrimitiveMesh, color: Color, roughness: float) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	mesh.material = material
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	return mesh_instance
