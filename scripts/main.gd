extends Node3D
## Builds the launcher room, places a game case on a pedestal for every game
## in the library, and handles launching, adding, removing and scanning for games.
## The room is generated in code so it stays easy to resize and restyle.

const ROOM_SIZE := Vector3(12.0, 4.0, 12.0)  # width (x), height (y), depth (z)
const WALL_THICKNESS := 0.3
const PLAYER_SPAWN := Vector3(0.0, 0.05, 4.0)

const STAND_SPACING := 1.8
const WALL_GAP := 1.0  # distance from a wall to the pedestals along it
const PEDESTAL_HEIGHT := 0.9
const PEDESTAL_RADIUS := 0.38
const ADD_STATION_POS := Vector3(-2.2, 0.0, 1.6)  # front-left of the spawn, visible on first launch
const SCAN_STATION_POS := Vector3(2.2, 0.0, 1.6)  # front-right of the spawn
const DESK_POS := Vector3(0.0, 0.0, 1.5)  # console + TV, straight ahead of the spawn

const DOOR_Z := 3.6  # doorway in the east wall runs from here...
const DOOR_WIDTH := 1.2  # ...this far along z
const DOOR_HEIGHT := 2.2
const LOUNGE_SIZE := Vector3(5.0, 4.0, 6.0)
const LOUNGE_CENTER := Vector3(6.0 + 0.3 + 2.5, 0.0, 3.0)  # just east of the main room

const MAIN_LIGHTS := "main_lights"
const LOUNGE_LIGHTS := "lounge_lights"

const PlayerScript := preload("res://scripts/player.gd")
const GameCaseScript := preload("res://scripts/game_case.gd")
const PedestalScript := preload("res://scripts/props/pedestal.gd")
const DoorScript := preload("res://scripts/props/door.gd")
const DrawerScript := preload("res://scripts/props/drawer.gd")
const LightSwitchScript := preload("res://scripts/props/light_switch.gd")
const TVScript := preload("res://scripts/props/tv.gd")
const RadioScript := preload("res://scripts/props/radio.gd")
const ChairScript := preload("res://scripts/props/chair.gd")
const ConsoleScript := preload("res://scripts/props/console.gd")
const TVRemoteScript := preload("res://scripts/props/tv_remote.gd")
const ShelfScript := preload("res://scripts/props/shelf.gd")

const FLOOR_COLOR := Color(0.32, 0.24, 0.18)
const WALL_COLOR := Color(0.78, 0.74, 0.68)
const CEILING_COLOR := Color(0.9, 0.9, 0.9)
const PEDESTAL_COLOR := Color(0.16, 0.16, 0.18)
const ADD_STATION_COLOR := Color(0.2, 0.75, 0.45)
const SCAN_STATION_COLOR := Color(0.25, 0.5, 0.9)
const LOUNGE_FLOOR_COLOR := Color(0.28, 0.3, 0.34)
const LOUNGE_WALL_COLOR := Color(0.62, 0.7, 0.66)

## Overridable before the node enters the tree (the smoke test uses its own files).
var library_path := GameLibrary.DEFAULT_PATH
var settings_path := LauncherSettings.DEFAULT_PATH
var scan_on_startup := true
var cover_cache_dir := CoverArt.CACHE_DIR
var cover_api_url := CoverArt.BASE_URL

var library: GameLibrary
var settings: LauncherSettings
var cover_art: CoverArt
var player: CharacterBody3D
var tv: StaticBody3D
var console: StaticBody3D

var _env: Environment
var _lights_on := {MAIN_LIGHTS: true, LOUNGE_LIGHTS: true}

var _games_root: Node3D
var _prompt_label: Label
var _toast_label: Label
var _toast_tween: Tween
var _hint_label: Label
var _menu: PanelContainer
var _menu_controls := {}
var _file_dialog: FileDialog
var _name_dialog: ConfirmationDialog
var _name_edit: LineEdit
var _remove_dialog: ConfirmationDialog
var _pending_exe := ""

var _scan_dialog: AcceptDialog
var _scan_folder_list: ItemList
var _forget_button: Button
var _key_edit: LineEdit
var _art_status: Label
var _folder_dialog: FileDialog
var _results_dialog: ConfirmationDialog
var _results_rows: VBoxContainer
var _result_checks: Array[CheckBox] = []
var _result_entries: Array[Dictionary] = []
var _scan_thread: Thread
var _scan_interactive := false


func _ready() -> void:
	_setup_input_map()
	_build_environment()
	_build_room()
	_build_lounge()
	_spawn_player()
	_build_hud()
	_build_dialogs()

	library = GameLibrary.new(library_path)
	if not library.load_games():
		show_toast(library.last_error, true)
	settings = LauncherSettings.new(settings_path)
	if not settings.load_settings():
		show_toast(settings.last_error, true)
	_build_menu()
	_apply_settings()

	cover_art = CoverArt.new()
	cover_art.name = "CoverArt"
	cover_art.cache_dir = cover_cache_dir
	cover_art.base_url = cover_api_url
	cover_art.api_key = settings.get_api_key()
	cover_art.art_ready.connect(_on_art_ready)
	cover_art.progress.connect(_on_art_progress)
	cover_art.batch_finished.connect(_on_art_finished)
	add_child(cover_art)

	_games_root = Node3D.new()
	_games_root.name = "Games"
	add_child(_games_root)
	_build_station("AddStation", ADD_STATION_POS, GameCaseScript.KIND_ADD, "+ ADD GAME", ADD_STATION_COLOR)
	_build_station("ScanStation", SCAN_STATION_POS, GameCaseScript.KIND_SCAN, "SCAN GAMES", SCAN_STATION_COLOR)
	rebuild_games()
	cover_art.fetch_missing(library.games)

	if scan_on_startup:
		_start_scan(false)


func _exit_tree() -> void:
	if _scan_thread != null:
		_scan_thread.wait_to_finish()
		_scan_thread = null


# ---------------------------------------------------------------- controls

# Controls live here (not in project.godot) so the bindings are readable in one place.
func _setup_input_map() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE],
		"sprint": [KEY_SHIFT],
		"menu": [KEY_ESCAPE],
		"interact": [KEY_E],
		"remove_game": [KEY_X],
		"flashlight": [KEY_F],
	}
	for action: String in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for keycode: Key in keys[action]:
			var event := InputEventKey.new()
			event.physical_keycode = keycode
			InputMap.action_add_event(action, event)

	var mouse := {"throw": MOUSE_BUTTON_LEFT, "use_held": MOUSE_BUTTON_RIGHT}
	for action: String in mouse:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var event := InputEventMouseButton.new()
		event.button_index = mouse[action]
		InputMap.action_add_event(action, event)


# ---------------------------------------------------------------- main room

func _build_environment() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.05, 0.05, 0.07)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.6, 0.55, 0.65)
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.glow_enabled = true

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = _env
	add_child(world_env)

	var light_positions: Array[Vector3] = [
		Vector3(-3.0, ROOM_SIZE.y - 0.5, -3.0),
		Vector3(3.0, ROOM_SIZE.y - 0.5, 3.0),
	]
	for pos in light_positions:
		var light := OmniLight3D.new()
		light.position = pos
		light.omni_range = 10.0
		light.light_energy = 1.6
		light.light_color = Color(1.0, 0.9, 0.78)
		light.shadow_enabled = true
		light.add_to_group(MAIN_LIGHTS)
		add_child(light)
	_apply_ambient()


func _build_room() -> void:
	var w := ROOM_SIZE.x
	var h := ROOM_SIZE.y
	var d := ROOM_SIZE.z
	var t := WALL_THICKNESS

	add_child(Build.static_box("Floor", Vector3(w, t, d), Vector3(0, -t / 2.0, 0), FLOOR_COLOR))
	add_child(Build.static_box("Ceiling", Vector3(w, t, d), Vector3(0, h + t / 2.0, 0), CEILING_COLOR))
	add_child(Build.static_box("WallNorth", Vector3(w + 2.0 * t, h, t), Vector3(0, h / 2.0, -d / 2.0 - t / 2.0), WALL_COLOR))
	add_child(Build.static_box("WallSouth", Vector3(w + 2.0 * t, h, t), Vector3(0, h / 2.0, d / 2.0 + t / 2.0), WALL_COLOR))
	add_child(Build.static_box("WallWest", Vector3(t, h, d), Vector3(-w / 2.0 - t / 2.0, h / 2.0, 0), WALL_COLOR))

	# East wall, with a doorway into the lounge.
	var east_x := w / 2.0 + t / 2.0
	var door_end := DOOR_Z + DOOR_WIDTH
	var north_len := DOOR_Z + d / 2.0
	var south_len := d / 2.0 - door_end
	add_child(Build.static_box("WallEast", Vector3(t, h, north_len), Vector3(east_x, h / 2.0, -d / 2.0 + north_len / 2.0), WALL_COLOR))
	add_child(Build.static_box("WallEastSouth", Vector3(t, h, south_len), Vector3(east_x, h / 2.0, door_end + south_len / 2.0), WALL_COLOR))
	add_child(Build.static_box("DoorLintel", Vector3(t, h - DOOR_HEIGHT, DOOR_WIDTH), Vector3(east_x, (h + DOOR_HEIGHT) / 2.0, DOOR_Z + DOOR_WIDTH / 2.0), WALL_COLOR))

	var hinge := Node3D.new()
	hinge.name = "DoorHinge"
	hinge.position = Vector3(east_x, 0.0, DOOR_Z + 0.01)
	var door: AnimatableBody3D = DoorScript.new()
	door.setup()
	hinge.add_child(door)
	add_child(hinge)

	# Light switches either side of the doorway.
	_add_switch("MainSwitch", MAIN_LIGHTS, Vector3(east_x - t / 2.0 - 0.011, 1.3, DOOR_Z - 0.7), -PI / 2.0)
	_add_switch("LoungeSwitch", LOUNGE_LIGHTS, Vector3(east_x + t / 2.0 + 0.011, 1.3, DOOR_Z - 0.7), PI / 2.0)

	_build_desk()


func _add_switch(node_name: String, group_name: String, pos: Vector3, yaw: float) -> void:
	var light_switch: StaticBody3D = LightSwitchScript.new()
	light_switch.name = node_name
	light_switch.setup(group_name)
	light_switch.position = pos
	light_switch.rotation.y = yaw
	light_switch.toggled.connect(_on_switch_toggled)
	add_child(light_switch)


## Desk in front of the spawn with the console (insert cases to play) and the TV.
func _build_desk() -> void:
	var desk := StaticBody3D.new()
	desk.name = "Desk"
	desk.position = DESK_POS
	var wood := Build.material(Color(0.3, 0.22, 0.16), 0.6)
	Build.add_box(desk, Vector3(1.8, 0.05, 0.7), Vector3(0, 0.75, 0), wood)
	for x in [-0.85, 0.85]:
		for z in [-0.3, 0.3]:
			Build.add_box(desk, Vector3(0.05, 0.73, 0.05), Vector3(x, 0.365, z), wood)
	add_child(desk)

	console = ConsoleScript.new()
	console.setup()
	console.position = DESK_POS + Vector3(-0.45, 0.775, 0.05)
	console.game_inserted.connect(_launch_case)
	add_child(console)

	tv = TVScript.new()
	tv.setup()
	tv.position = DESK_POS + Vector3(0.4, 0.775, -0.12)
	add_child(tv)


# ---------------------------------------------------------------- lounge

## Second room behind the door: cabinet with drawers, radio, chair, side table,
## crates and a few things to pick up.
func _build_lounge() -> void:
	var c := LOUNGE_CENTER
	var s := LOUNGE_SIZE
	var t := WALL_THICKNESS
	var lounge := Node3D.new()
	lounge.name = "Lounge"
	add_child(lounge)

	lounge.add_child(Build.static_box("LoungeFloor", Vector3(s.x, t, s.z), Vector3(c.x, -t / 2.0, c.z), LOUNGE_FLOOR_COLOR))
	lounge.add_child(Build.static_box("LoungeCeiling", Vector3(s.x, t, s.z), Vector3(c.x, s.y + t / 2.0, c.z), CEILING_COLOR))
	lounge.add_child(Build.static_box("LoungeWallNorth", Vector3(s.x + t, s.y, t), Vector3(c.x + t / 2.0, s.y / 2.0, c.z - s.z / 2.0 - t / 2.0), LOUNGE_WALL_COLOR))
	lounge.add_child(Build.static_box("LoungeWallSouth", Vector3(s.x + t, s.y, t), Vector3(c.x + t / 2.0, s.y / 2.0, c.z + s.z / 2.0 + t / 2.0), LOUNGE_WALL_COLOR))
	lounge.add_child(Build.static_box("LoungeWallEast", Vector3(t, s.y, s.z + 2.0 * t), Vector3(c.x + s.x / 2.0 + t / 2.0, s.y / 2.0, c.z), LOUNGE_WALL_COLOR))

	var lamp := OmniLight3D.new()
	lamp.name = "LoungeLamp"
	lamp.position = Vector3(c.x, s.y - 0.5, c.z)
	lamp.omni_range = 8.0
	lamp.light_energy = 1.3
	lamp.light_color = Color(1.0, 0.85, 0.65)
	lamp.shadow_enabled = true
	lamp.add_to_group(LOUNGE_LIGHTS)
	lounge.add_child(lamp)

	var east_inner := c.x + s.x / 2.0
	_build_cabinet(lounge, Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(east_inner - 0.26, 0.0, c.z)))

	var chair: StaticBody3D = ChairScript.new()
	chair.setup()
	chair.position = Vector3(east_inner - 1.6, 0.0, c.z)
	chair.rotation.y = PI / 2.0  # faces the cabinet and radio
	lounge.add_child(chair)

	var table := StaticBody3D.new()
	table.name = "SideTable"
	table.position = Vector3(east_inner - 1.6, 0.0, c.z - 1.1)
	var wood := Build.material(Color(0.5, 0.35, 0.22), 0.7)
	Build.add_box(table, Vector3(0.6, 0.04, 0.6), Vector3(0, 0.53, 0), wood)
	Build.add_box(table, Vector3(0.08, 0.51, 0.08), Vector3(0, 0.255, 0), wood)
	Build.add_box(table, Vector3(0.4, 0.03, 0.4), Vector3(0, 0.015, 0), wood)
	lounge.add_child(table)
	var table_top := table.position.y + 0.55
	_add_small_item(lounge, "Mug", "mug", true, Vector3(0.09, 0.11, 0.09), Color(0.9, 0.9, 0.85),
			Transform3D(Basis(), table.position + Vector3(0.12, table_top + 0.06, 0.08)))
	_add_small_item(lounge, "Book", "book", false, Vector3(0.17, 0.04, 0.24), Color(0.6, 0.15, 0.2),
			Transform3D(Basis(Vector3.UP, 0.3), table.position + Vector3(-0.1, table_top + 0.025, -0.05)))

	var crates := [
		{"pos": Vector3(east_inner - 0.5, 0.35, c.z + s.z / 2.0 - 0.5), "size": 0.6, "color": Color(0.8, 0.45, 0.2)},
		{"pos": Vector3(east_inner - 1.2, 0.3, c.z + s.z / 2.0 - 0.45), "size": 0.5, "color": Color(0.25, 0.55, 0.8)},
		{"pos": Vector3(east_inner - 0.5, 0.4, c.z + s.z / 2.0 - 1.25), "size": 0.7, "color": Color(0.35, 0.7, 0.4)},
		{"pos": Vector3(east_inner - 0.5, 0.95, c.z + s.z / 2.0 - 0.5), "size": 0.45, "color": Color(0.75, 0.3, 0.45)},
	]
	for i in crates.size():
		var crate_data: Dictionary = crates[i]
		var size := Vector3.ONE * float(crate_data["size"])
		var crate := Pickable.new()
		crate.name = "Crate%d" % i
		crate.display_name = "crate"
		crate.mass = 2.0
		crate.position = crate_data["pos"]
		Build.add_box(crate, size, Vector3.ZERO, Build.material(crate_data["color"], 0.6))
		lounge.add_child(crate)


## Cabinet with three working drawers and the radio on top. The TV remote is
## in the top drawer, a notebook in the middle one.
func _build_cabinet(parent: Node3D, xform: Transform3D) -> void:
	var cabinet := Node3D.new()
	cabinet.name = "Cabinet"
	cabinet.transform = xform
	parent.add_child(cabinet)

	var frame := StaticBody3D.new()
	frame.name = "Frame"
	var wood := Build.material(Color(0.4, 0.28, 0.18), 0.75)
	Build.add_box(frame, Vector3(0.03, 0.8, 0.5), Vector3(-0.365, 0.4, 0), wood)
	Build.add_box(frame, Vector3(0.03, 0.8, 0.5), Vector3(0.365, 0.4, 0), wood)
	Build.add_box(frame, Vector3(0.76, 0.03, 0.5), Vector3(0, 0.815, 0), wood)
	Build.add_box(frame, Vector3(0.76, 0.04, 0.5), Vector3(0, 0.02, 0), wood)
	Build.add_box(frame, Vector3(0.76, 0.8, 0.02), Vector3(0, 0.4, -0.24), wood)
	cabinet.add_child(frame)

	var drawers: Array[AnimatableBody3D] = []
	var rows: Array[float] = [0.67, 0.42, 0.17]
	for i in rows.size():
		var drawer: AnimatableBody3D = DrawerScript.new()
		drawer.name = "Drawer%d" % i
		drawer.setup(Color(0.5, 0.36, 0.24))
		drawer.position = Vector3(0, rows[i], 0.02)
		cabinet.add_child(drawer)
		drawers.append(drawer)

	var drawer_floor := -DrawerScript.SIZE.y / 2.0 + 0.01
	var remote: Pickable = TVRemoteScript.new()
	remote.setup()
	remote.transform = xform * Transform3D(Basis(Vector3.UP, 0.2), Vector3(0.12, rows[0] + drawer_floor + 0.02, 0.02))
	parent.add_child(remote)
	drawers[0].contents.append(remote)

	var notebook := _add_small_item(parent, "Notebook", "notebook", false, Vector3(0.15, 0.03, 0.21), Color(0.2, 0.4, 0.3),
			xform * Transform3D(Basis(Vector3.UP, -0.15), Vector3(-0.1, rows[1] + drawer_floor + 0.025, 0.02)))
	notebook.can_sleep = false
	drawers[1].contents.append(notebook)

	var radio: StaticBody3D = RadioScript.new()
	radio.setup()
	radio.position = Vector3(0.05, 0.83, 0.02)
	cabinet.add_child(radio)


func _add_small_item(parent: Node3D, node_name: String, label: String, is_round: bool, size: Vector3, color: Color, xform: Transform3D) -> Pickable:
	var item := Pickable.new()
	item.name = node_name
	item.display_name = label
	item.mass = 0.3
	item.continuous_cd = true
	item.transform = xform
	var mat := Build.material(color, 0.5)
	if is_round:
		item.add_child(Build.cylinder_mesh(size.x / 2.0, size.y, mat))
		item.add_child(Build.cylinder_shape(size.x / 2.0, size.y))
	else:
		Build.add_box(item, size, Vector3.ZERO, mat)
	parent.add_child(item)
	return item


# ---------------------------------------------------------------- lights

func _on_switch_toggled(group_name: String, is_on: bool) -> void:
	_lights_on[group_name] = is_on
	for light in get_tree().get_nodes_in_group(group_name):
		light.visible = is_on
	_apply_ambient()


func _apply_ambient() -> void:
	var on_count := 0
	for group_name: String in _lights_on:
		if _lights_on[group_name]:
			on_count += 1
	_env.ambient_light_energy = 0.05 + 0.12 * on_count


func _spawn_player() -> void:
	player = PlayerScript.new()
	player.name = "Player"
	player.position = PLAYER_SPAWN
	add_child(player)
	player.focus_changed.connect(_on_player_focus_changed)
	player.prompt_changed.connect(func(text: String) -> void: _prompt_label.text = text)
	player.interacted.connect(_on_player_interacted)
	player.remove_requested.connect(_on_player_remove_requested)
	player.menu_requested.connect(_open_menu)


# ---------------------------------------------------------------- game stands

func rebuild_games() -> void:
	if player.held and player.held.get("kind") != null:
		player.release_held()
	player.clear_focus()
	for child in _games_root.get_children():
		_games_root.remove_child(child)
		child.queue_free()

	# The first games get a pedestal each, the rest go on shelves.
	var slots := _stand_slots()
	var on_pedestals := mini(library.games.size(), slots.size())
	for i in on_pedestals:
		var game: Dictionary = library.games[i]
		var color := _color_for(game["name"])
		var stand := _make_stand("Stand%d" % i, slots[i], GameCaseScript.KIND_GAME, game["name"], game["exe"], color)
		_apply_cached_cover(stand.get_node("Case"))
		_games_root.add_child(stand)

	var shelf: StaticBody3D = null
	for j in library.games.size() - on_pedestals:
		var slot := j % ShelfScript.capacity()
		if slot == 0:
			shelf = ShelfScript.new()
			var shelf_index := floori(float(j) / ShelfScript.capacity())
			shelf.name = "Shelf%d" % shelf_index
			shelf.setup()
			shelf.transform = _shelf_transform(shelf_index)
			_games_root.add_child(shelf)
		var game: Dictionary = library.games[on_pedestals + j]
		var case_body: Pickable = GameCaseScript.new()
		case_body.setup(GameCaseScript.KIND_GAME, game["name"], game["exe"], _color_for(game["name"]), ShelfScript.CASE_SCALE)
		case_body.name = "Case%d" % slot
		case_body.transform = shelf.slot_transform(slot, case_body.case_size.y)
		_apply_cached_cover(case_body)
		shelf.add_child(case_body)
		shelf.cases.append(case_body)
	_refresh_tv_channels()


func _apply_cached_cover(case_body: Node) -> void:
	var cover := cover_art.cached_texture(case_body.exe_path)
	if cover:
		case_body.set_cover(cover)


## Shelf units: along the south wall behind the spawn first, then free-standing
## rows across the middle of the room facing the spawn, then the lounge.
func _shelf_transform(index: int) -> Transform3D:
	var wall_z := ROOM_SIZE.z / 2.0 - ShelfScript.DEPTH / 2.0 - 0.02
	var spots: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, PI), Vector3(-3.6, 0.0, wall_z)),
		Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, wall_z)),
		Transform3D(Basis(Vector3.UP, PI), Vector3(3.6, 0.0, wall_z)),
		Transform3D(Basis(), Vector3(-1.7, 0.0, -1.2)),
		Transform3D(Basis(), Vector3(1.7, 0.0, -1.2)),
		Transform3D(Basis(), Vector3(-1.7, 0.0, -2.8)),
		Transform3D(Basis(), Vector3(1.7, 0.0, -2.8)),
		Transform3D(Basis(), Vector3(LOUNGE_CENTER.x - 1.25, 0.0, LOUNGE_CENTER.z - LOUNGE_SIZE.z / 2.0 + ShelfScript.DEPTH / 2.0 + 0.02)),
		Transform3D(Basis(), Vector3(LOUNGE_CENTER.x + 1.25, 0.0, LOUNGE_CENTER.z - LOUNGE_SIZE.z / 2.0 + ShelfScript.DEPTH / 2.0 + 0.02)),
	]
	if index < spots.size():
		return spots[index]
	# Very big libraries: keep adding rows in the middle of the room.
	var extra := index - spots.size()
	return Transform3D(Basis(), Vector3(-1.7 + 3.4 * (extra % 2), 0.0, -4.0 - 1.4 * floori(extra / 2.0)))


## Every game case in the room, on pedestals and shelves.
func _all_cases() -> Array[Node]:
	var found: Array[Node] = []
	for case_body in get_tree().get_nodes_in_group("game_case"):
		if _games_root.is_ancestor_of(case_body):
			found.append(case_body)
	return found


func _refresh_tv_channels() -> void:
	var channels: Array[Dictionary] = []
	for case_body in _all_cases():
		channels.append({"name": case_body.game_name, "color": case_body.case_color, "cover": case_body.cover_texture})
	tv.set_channels(channels)


func _case_for_exe(exe_path: String) -> Node:
	var key := GameLibrary.normalize_path(exe_path)
	for case_body in _all_cases():
		if GameLibrary.normalize_path(case_body.exe_path) == key:
			return case_body
	return null


## A utility stand (Add, Scan) turned to face the spawn point.
func _build_station(node_name: String, pos: Vector3, kind: String, title: String, color: Color) -> void:
	var t := Transform3D(Basis(Vector3.UP, Build.yaw_towards(pos, PLAYER_SPAWN)), pos)
	add_child(_make_stand(node_name, t, kind, title, "", color))


## Pedestal spots along the north, west and east walls. Each stand's front (+Z)
## faces into the room. Games beyond these go on shelves.
func _stand_slots() -> Array[Transform3D]:
	var slots: Array[Transform3D] = []
	var half_w := ROOM_SIZE.x / 2.0 - WALL_GAP
	var half_d := ROOM_SIZE.z / 2.0 - WALL_GAP

	var x := -half_w + 0.5
	while x <= half_w - 0.5 + 0.001:  # north wall, facing south
		slots.append(Transform3D(Basis(), Vector3(x, 0.0, -half_d)))
		x += STAND_SPACING

	var z := -half_d + STAND_SPACING
	while z <= half_d - 3.0:  # west wall faces east, east wall faces west (stops short of the door)
		slots.append(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-half_w, 0.0, z)))
		slots.append(Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(half_w, 0.0, z)))
		z += STAND_SPACING

	return slots


func _make_stand(node_name: String, t: Transform3D, kind: String, title: String, exe: String, color: Color) -> Node3D:
	var stand := Node3D.new()
	stand.name = node_name
	stand.transform = t

	var pedestal: StaticBody3D = PedestalScript.new()
	pedestal.name = "Pedestal"
	pedestal.position.y = PEDESTAL_HEIGHT / 2.0
	pedestal.add_child(Build.cylinder_shape(PEDESTAL_RADIUS, PEDESTAL_HEIGHT))
	var pedestal_mesh := CylinderMesh.new()
	pedestal_mesh.height = PEDESTAL_HEIGHT
	pedestal_mesh.top_radius = PEDESTAL_RADIUS
	pedestal_mesh.bottom_radius = PEDESTAL_RADIUS * 1.1
	pedestal_mesh.material = Build.material(PEDESTAL_COLOR, 0.4)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = pedestal_mesh
	pedestal.add_child(mesh_instance)
	stand.add_child(pedestal)

	var case_body: Pickable = GameCaseScript.new()
	case_body.setup(kind, title, exe, color)
	case_body.position.y = PEDESTAL_HEIGHT + GameCaseScript.SIZE.y / 2.0 + 0.01
	stand.add_child(case_body)
	pedestal.case_body = case_body

	var spot := SpotLight3D.new()
	spot.position = Vector3(0.0, 2.6, 0.9)
	spot.rotation.x = deg_to_rad(-62.0)
	spot.spot_range = 3.5
	spot.spot_angle = 22.0
	spot.light_energy = 1.6
	spot.visible = _lights_on[MAIN_LIGHTS]
	spot.add_to_group(MAIN_LIGHTS)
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
	_hint_label = hint
	hint.text = (
		"WASD move   Shift sprint   Space jump   E use / hold E pick up   LMB throw   "
		+ "RMB use held item   F flashlight   X remove   Esc menu"
	)
	hint.position = Vector2(16, 12)
	hint.modulate = Color(1, 1, 1, 0.85)
	hint.add_theme_constant_override("outline_size", 5)
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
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


# ---------------------------------------------------------------- Esc menu

func _build_menu() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Menu"
	layer.layer = 5
	add_child(layer)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu = PanelContainer.new()
	_menu.custom_minimum_size = Vector2(440, 0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.09, 0.09, 0.12, 1.0)
	panel_style.border_color = Color(1, 1, 1, 0.12)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(10)
	_menu.add_theme_stylebox_override("panel", panel_style)
	center.add_child(_menu)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	root.add_child(center)
	layer.add_child(root)
	root.visible = false
	_menu.set_meta("root", root)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	_menu.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)

	var title := Label.new()
	title.text = "Paused"
	title.add_theme_font_size_override("font_size", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_menu_controls["sensitivity"] = _menu_slider(box, "Mouse sensitivity", 0.2, 4.0, 0.05, "%.2fx")
	_menu_controls["fov"] = _menu_slider(box, "Field of view", 50.0, 110.0, 1.0, "%d°")
	_menu_controls["volume"] = _menu_slider(box, "Volume", 0.0, 1.0, 0.01, "%.0f%%", 100.0)
	_menu_controls["invert_y"] = _menu_check(box, "Invert mouse Y")
	_menu_controls["show_hints"] = _menu_check(box, "Show controls at the top")

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	box.add_child(buttons)
	var resume := Button.new()
	resume.text = "Resume"
	resume.custom_minimum_size = Vector2(140, 40)
	resume.pressed.connect(_close_menu)
	buttons.add_child(resume)
	var quit_button := Button.new()
	quit_button.text = "Quit launcher"
	quit_button.custom_minimum_size = Vector2(140, 40)
	quit_button.pressed.connect(func() -> void: get_tree().quit())
	buttons.add_child(quit_button)


func _menu_slider(box: VBoxContainer, text: String, min_value: float, max_value: float, step: float, fmt: String, display_scale := 1.0) -> HSlider:
	var row := HBoxContainer.new()
	box.add_child(row)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(170, 0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var value_label := Label.new()
	value_label.custom_minimum_size = Vector2(60, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	slider.value_changed.connect(func(value: float) -> void:
		value_label.text = fmt % (value * display_scale)
		_read_menu()
	)
	return slider


func _menu_check(box: VBoxContainer, text: String) -> CheckButton:
	var check := CheckButton.new()
	check.text = text
	check.toggled.connect(func(_on: bool) -> void: _read_menu())
	box.add_child(check)
	return check


func is_menu_open() -> bool:
	return _menu.get_meta("root").visible


func _open_menu() -> void:
	_menu_controls["sensitivity"].set_value_no_signal(settings.mouse_sensitivity)
	_menu_controls["fov"].set_value_no_signal(settings.fov)
	_menu_controls["volume"].set_value_no_signal(settings.volume)
	for key in ["sensitivity", "fov", "volume"]:
		_menu_controls[key].value_changed.emit(_menu_controls[key].value)  # refresh the number labels
	_menu_controls["invert_y"].set_pressed_no_signal(settings.invert_y)
	_menu_controls["show_hints"].set_pressed_no_signal(settings.show_hints)
	_menu.get_meta("root").visible = true
	_lock_input()


func _close_menu() -> void:
	_menu.get_meta("root").visible = false
	if not settings.save_settings():
		show_toast(settings.last_error, true)
	_unlock_input()


# Live preview: every change applies immediately, saved when the menu closes.
func _read_menu() -> void:
	if not is_menu_open():
		return
	settings.mouse_sensitivity = _menu_controls["sensitivity"].value
	settings.fov = _menu_controls["fov"].value
	settings.volume = _menu_controls["volume"].value
	settings.invert_y = _menu_controls["invert_y"].button_pressed
	settings.show_hints = _menu_controls["show_hints"].button_pressed
	_apply_settings()


func _apply_settings() -> void:
	player.sensitivity_scale = settings.mouse_sensitivity
	player.invert_y = settings.invert_y
	player.camera.fov = settings.fov
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(settings.volume, 0.0001)))
	_hint_label.visible = settings.show_hints


func _unhandled_input(event: InputEvent) -> void:
	if is_menu_open() and event.is_action_pressed("menu"):
		_close_menu()
		get_viewport().set_input_as_handled()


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

	_build_scan_dialog()
	_build_results_dialog()


func _build_scan_dialog() -> void:
	_scan_dialog = AcceptDialog.new()
	_scan_dialog.title = "Scan for games"
	_scan_dialog.ok_button_text = "Scan now"
	_scan_dialog.add_cancel_button("Close")
	_scan_dialog.confirmed.connect(_on_scan_now)
	_scan_dialog.canceled.connect(_unlock_input)
	add_child(_scan_dialog)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560, 0)
	_scan_dialog.add_child(box)

	var info := Label.new()
	info.text = "Each subfolder of these folders counts as one game.\nWindows' installed-programs list is always checked too."
	box.add_child(info)

	_scan_folder_list = ItemList.new()
	_scan_folder_list.custom_minimum_size = Vector2(0, 160)
	box.add_child(_scan_folder_list)

	var buttons := HBoxContainer.new()
	box.add_child(buttons)
	var add_button := Button.new()
	add_button.text = "Add folder..."
	add_button.pressed.connect(func() -> void: _folder_dialog.popup_centered_ratio(0.6))
	buttons.add_child(add_button)
	var remove_button := Button.new()
	remove_button.text = "Remove selected"
	remove_button.pressed.connect(_on_remove_scan_folder)
	buttons.add_child(remove_button)
	_forget_button = Button.new()
	_forget_button.pressed.connect(_on_forget_ignored)
	buttons.add_child(_forget_button)

	box.add_child(HSeparator.new())
	var art_title := Label.new()
	art_title.text = "Cover art from SteamGridDB (free key: steamgriddb.com > Preferences > API)"
	box.add_child(art_title)
	var key_row := HBoxContainer.new()
	box.add_child(key_row)
	_key_edit = LineEdit.new()
	_key_edit.secret = true
	_key_edit.placeholder_text = "Paste your SteamGridDB API key"
	_key_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_row.add_child(_key_edit)
	var save_key := Button.new()
	save_key.text = "Save key"
	save_key.pressed.connect(_on_save_key)
	key_row.add_child(save_key)
	var refresh_art := Button.new()
	refresh_art.text = "Re-download all art"
	refresh_art.pressed.connect(_on_refresh_art)
	key_row.add_child(refresh_art)
	_art_status = Label.new()
	_art_status.modulate = Color(1, 1, 1, 0.75)
	box.add_child(_art_status)

	_folder_dialog = FileDialog.new()
	_folder_dialog.title = "Pick a folder that holds your games"
	_folder_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_folder_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_folder_dialog.use_native_dialog = true
	_folder_dialog.dir_selected.connect(_on_scan_folder_selected)
	_scan_dialog.add_child(_folder_dialog)


func _build_results_dialog() -> void:
	_results_dialog = ConfirmationDialog.new()
	_results_dialog.ok_button_text = "Add selected"
	_results_dialog.confirmed.connect(_on_results_confirmed)
	_results_dialog.canceled.connect(_unlock_input)
	add_child(_results_dialog)

	var box := VBoxContainer.new()
	_results_dialog.add_child(box)

	var info := Label.new()
	info.text = "Tick the games to put in the room. Unticked ones won't be suggested again."
	box.add_child(info)

	var buttons := HBoxContainer.new()
	box.add_child(buttons)
	var all_button := Button.new()
	all_button.text = "Select all"
	all_button.pressed.connect(func() -> void: _set_all_results(true))
	buttons.add_child(all_button)
	var none_button := Button.new()
	none_button.text = "Select none"
	none_button.pressed.connect(func() -> void: _set_all_results(false))
	buttons.add_child(none_button)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(720, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_results_rows = VBoxContainer.new()
	_results_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_results_rows)


func _lock_input() -> void:
	player.input_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unlock_input() -> void:
	player.input_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- player events

func _on_player_focus_changed(target: Node) -> void:
	if target and target.get("kind") == GameCaseScript.KIND_GAME:
		tv.preview(target.game_name, target.case_color, target.cover_texture)


func _on_player_interacted(target: Node) -> void:
	if target.kind == GameCaseScript.KIND_ADD:
		_lock_input()
		_file_dialog.popup_centered_ratio(0.6)
		return
	if target.kind == GameCaseScript.KIND_SCAN:
		_open_scan_dialog()
		return

	_launch_case(target)


## Tap E on a case, or a case dropped into the console.
func _launch_case(case_body: Node) -> void:
	var error := GameLauncher.launch(case_body.exe_path)
	if error.is_empty():
		show_toast("Launching %s..." % case_body.game_name)
		tv.now_playing(case_body.game_name, case_body.case_color, case_body.cover_texture)
	else:
		show_toast(error, true)


func _on_player_remove_requested(target: Node) -> void:
	if target.get("kind") != GameCaseScript.KIND_GAME:
		return
	_pending_exe = target.exe_path
	_remove_dialog.dialog_text = (
		"Remove %s from the room?\nThe game itself stays installed, and scans won't suggest it again."
		% target.game_name
	)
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
		cover_art.fetch_missing(library.games)
	else:
		show_toast(library.last_error, true)
	_pending_exe = ""
	_unlock_input()


func _on_remove_confirmed() -> void:
	if library.remove_game(_pending_exe):
		settings.ignore([_pending_exe])
		show_toast("Removed from the room")
		rebuild_games()
	else:
		show_toast(library.last_error, true)
	_pending_exe = ""
	_unlock_input()


# ---------------------------------------------------------------- cover art

func _on_art_ready(exe_path: String, texture: Texture2D) -> void:
	var case_body := _case_for_exe(exe_path)
	if case_body == null:
		return
	case_body.set_cover(texture)
	if player.focused == case_body:
		tv.preview(case_body.game_name, case_body.case_color, texture)
	_refresh_tv_channels()


func _on_art_progress(done: int, total: int) -> void:
	if total > 1:
		show_toast("Cover art %d/%d..." % [done, total])


func _on_art_finished(found: int, missing: int, failed: int) -> void:
	if failed > 0 and not cover_art.last_error.is_empty():
		show_toast("Cover art: %s" % cover_art.last_error, true)
	elif found + missing > 0:
		var text := "Cover art: %d found" % found
		if missing > 0:
			text += ", %d not on SteamGridDB" % missing
		show_toast(text)
	if _scan_dialog.visible:
		_update_art_status()


# ---------------------------------------------------------------- scanning

func _open_scan_dialog() -> void:
	_refresh_scan_dialog()
	_lock_input()
	_scan_dialog.popup_centered()


func _refresh_scan_dialog() -> void:
	_scan_folder_list.clear()
	for folder in settings.scan_folders:
		_scan_folder_list.add_item(folder)
	if settings.scan_folders.is_empty():
		_scan_folder_list.add_item("(no folders yet, add D:/Games or wherever your games live)")
		_scan_folder_list.set_item_disabled(0, true)
	_forget_button.text = "Forget ignored (%d)" % settings.ignored_exes.size()
	_forget_button.disabled = settings.ignored_exes.is_empty()
	_key_edit.text = settings.steamgriddb_api_key
	_update_art_status()


func _update_art_status() -> void:
	if not cover_art.has_key():
		_art_status.text = "No key yet: cases show their titles instead of art."
	elif cover_art.is_busy():
		_art_status.text = "Downloading cover art..."
	else:
		var with_art := 0
		for game in library.games:
			if cover_art.cached_texture(game["exe"]) != null:
				with_art += 1
		_art_status.text = "%d of %d games have cover art." % [with_art, library.games.size()]


func _on_save_key() -> void:
	settings.set_api_key(_key_edit.text)
	cover_art.api_key = settings.get_api_key()
	var queued := cover_art.fetch_missing(library.games)
	show_toast("Key saved, fetching art for %d game(s)..." % queued if queued > 0 else "Key saved")
	_update_art_status()


func _on_refresh_art() -> void:
	if not cover_art.has_key():
		show_toast("Paste your SteamGridDB API key first", true)
		return
	cover_art.refetch(library.games)
	_update_art_status()


func _on_scan_folder_selected(folder: String) -> void:
	if not settings.add_folder(folder):
		show_toast(settings.last_error, true)
	_refresh_scan_dialog()


func _on_remove_scan_folder() -> void:
	for index in _scan_folder_list.get_selected_items():
		if not _scan_folder_list.is_item_disabled(index):
			settings.remove_folder(_scan_folder_list.get_item_text(index))
	_refresh_scan_dialog()


func _on_forget_ignored() -> void:
	settings.clear_ignored()
	_refresh_scan_dialog()


func _on_scan_now() -> void:
	_unlock_input()
	_start_scan(true)


## Runs the scan on a background thread so the room never freezes.
## interactive: show progress and the checklist. Otherwise (startup check)
## only mention it when something new turns up.
func _start_scan(interactive: bool) -> void:
	if _scan_thread != null:
		if interactive:
			show_toast("Already scanning, hang on...")
		return
	_scan_interactive = interactive
	if interactive:
		show_toast("Scanning for games...")
	var folders: Array[String] = settings.scan_folders.duplicate()
	_scan_thread = Thread.new()
	_scan_thread.start(_scan_worker.bind(folders, OS.get_name() == "Windows"))


func _scan_worker(folders: Array[String], include_registry: bool) -> void:
	var results := GameScanner.scan(folders, include_registry)
	_on_scan_finished.call_deferred(results)


func _on_scan_finished(results: Array[Dictionary]) -> void:
	if _scan_thread != null:
		_scan_thread.wait_to_finish()
		_scan_thread = null

	var fresh: Array[Dictionary] = []
	for entry in results:
		if not library.has_exe(entry["exe"]) and not settings.is_ignored(entry["exe"]):
			fresh.append(entry)

	if not _scan_interactive:
		if not fresh.is_empty():
			show_toast("Found %d new game(s). Press E on the blue SCAN stand to add them." % fresh.size())
		return
	if fresh.is_empty():
		show_toast("No new games found")
		return
	_show_results(fresh)


func _show_results(entries: Array[Dictionary]) -> void:
	for child in _results_rows.get_children():
		_results_rows.remove_child(child)
		child.queue_free()
	_result_checks.clear()
	_result_entries = entries

	for entry in entries:
		var check := CheckBox.new()
		var origin := "folder" if entry["source"] == "folder" else "installed programs"
		check.text = "%s   (%s, %s)" % [entry["name"], entry["exe"], origin]
		check.button_pressed = entry["suggested"]
		check.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		check.tooltip_text = entry["exe"]
		check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_results_rows.add_child(check)
		_result_checks.append(check)

	_results_dialog.title = "Found %d game(s)" % entries.size()
	_lock_input()
	_results_dialog.popup_centered()


func _set_all_results(ticked: bool) -> void:
	for check in _result_checks:
		check.button_pressed = ticked


func _on_results_confirmed() -> void:
	var added := 0
	var skipped: Array[String] = []
	for i in _result_checks.size():
		var entry := _result_entries[i]
		if _result_checks[i].button_pressed:
			if library.add_game(entry["name"], entry["exe"]):
				added += 1
		else:
			skipped.append(entry["exe"])
	if not skipped.is_empty():
		settings.ignore(skipped)
	if added > 0:
		rebuild_games()
		cover_art.fetch_missing(library.games)
	show_toast("Added %d game(s) to the room" % added)
	_unlock_input()
