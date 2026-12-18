extends SceneTree
## Headless smoke test. Run from the project folder:
##   godot --headless --path . --script res://tests/smoke_test.gd
## Uses its own library, settings and cover cache, never your real ones.
## Builds both rooms, then plays them like a person would: looks at games on
## the ledges, picks them up, inserts one into the console, throws things,
## opens doors and drawers, flips switches, sits in every seat, uses the PC
## and the arcade, and fills the bookcases with a big library.

const TEST_LIBRARY := "user://test_games.json"
const TEST_LIBRARY_2 := "user://test_games_roundtrip.json"
const TEST_SETTINGS := "user://test_settings.json"
const TEST_SAVE := "user://test_save.json"
const TEST_PLANNER := "user://test_planner.json"
const TEST_DESKTOP := "user://test_desktop/"
const TEST_SETTINGS_2 := "user://test_settings_roundtrip.json"
const SCAN_ROOT := "user://scan_test"
const TEST_COVERS := "user://test_covers"

var _main: Node3D
var _player: CharacterBody3D
var _failures: Array[String] = []
## What the fake process list returns (the test plays the part of Windows).
var _fake_processes: Array = []
## Windows notifications and scripts the launcher would have run.
var _toasts: Array = []
var _windows_scripts: Array = []
var _closed_pids: Array = []
var _close_result := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_write_test_library()
	_write_test_cover_cache()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.library_path = TEST_LIBRARY
	_main.settings_path = TEST_SETTINGS
	_main.save_path = TEST_SAVE
	_main.planner_path = TEST_PLANNER
	_main.show_main_menu = false
	if FileAccess.file_exists(TEST_PLANNER):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PLANNER))
	_main.load_save_on_start = false
	_main.cover_cache_dir = TEST_COVERS
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"  # never touch the real API from tests
	_main.desktop_folder = TEST_DESKTOP
	_main.synvy_session_path = "user://test_synvy_session.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_synvy_session.cfg"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEST_DESKTOP))
	for leftover in DirAccess.get_files_at(TEST_DESKTOP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_DESKTOP.path_join(leftover)))
	root.add_child(_main)
	_main.notifier.sender = func(script: String, xml: String) -> void: _toasts.append([script, xml])
	_main.desktop.run_script = func(script: String) -> void: _windows_scripts.append(script)
	_main.desktop.run_script_wait = func(script: String) -> void: _windows_scripts.append(script)
	_main.synvy.base_url = "http://127.0.0.1:1"  # never the real server from tests
	_main.weather.set_kind("clear", 100000.0, true)  # no surprise rain in the tests
	_main.game_monitor.auto_poll = false
	_main.game_monitor.lister = func() -> Array: return _fake_processes
	_main.game_monitor.closer = func(pids: Array) -> String:
		_closed_pids = pids.duplicate()
		return _close_result
	_player = _main.get_node("Player")
	await _frames(90)

	_check_room()
	_check_covers()
	await _check_focus_and_tap()
	await _check_carry_and_console()
	await _check_shelf_return()
	await _check_throw()
	await _check_door()
	await _check_drawer()
	_check_lights_and_flashlight()
	_check_seats()
	_check_radio_and_remote()
	await _check_menu()
	await _check_pc_and_arcade()
	await _check_running_game()
	_check_process_matching()
	_check_graphics_and_power()
	await _check_world()
	await _check_car()
	await _check_inventory()
	await _check_moves_sleep_and_map()
	await _check_dream_tidy()
	await _check_more_moves()
	await _check_life()
	await _check_building()
	await _check_desktop()
	await _check_synvy()
	await _check_save_load()

	_check_library_roundtrip()
	_check_recent_order()
	_check_launcher()
	_check_launch_script()
	_check_settings_roundtrip()
	_check_folder_scan()
	_check_registry_parse()
	_check_scan_results_flow()
	await _check_api_key_ui()
	await _check_big_library()
	await _finish()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _seconds(duration: float) -> void:
	await create_timer(duration).timeout


func _write_test_library() -> void:
	var games := [
		{"name": "Test Game One", "exe": "C:/Games/Test Game One/game.exe"},
		{"name": "Test Game Two", "exe": "C:/Games/[Repack] Two/bin/two.exe"},
	]
	var file := FileAccess.open(TEST_LIBRARY, FileAccess.WRITE)
	file.store_string(JSON.stringify(games))
	file.close()


func _write_test_cover_cache() -> void:
	_remove_dir(ProjectSettings.globalize_path(TEST_COVERS))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEST_COVERS))
	var image := Image.create(60, 90, false, Image.FORMAT_RGB8)
	image.fill(Color(0.8, 0.2, 0.2))
	image.save_png(ProjectSettings.globalize_path(TEST_COVERS.path_join("one.png")))
	var index := {
		GameLibrary.normalize_path("C:/Games/Test Game One/game.exe"): {"file": "one.png", "game_id": 1},
		GameLibrary.normalize_path("C:/Games/[Repack] Two/bin/two.exe"): {"missing": true},
	}
	var file := FileAccess.open(TEST_COVERS.path_join("index.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(index))
	file.close()


func _check_api_key_ui() -> void:
	_main._refresh_scan_dialog()
	if not String(_main._art_status.text).begins_with("No key yet"):
		_fail("Art status without a key says '%s'" % _main._art_status.text)
	_main._key_edit.text = "  my-test-key  "
	_main._on_save_key()
	var reloaded := LauncherSettings.new(TEST_SETTINGS)
	reloaded.load_settings()
	if reloaded.get_api_key() != "my-test-key":
		_fail("API key was not saved to settings.json (got '%s')" % reloaded.get_api_key())
	if _main.cover_art.api_key != "my-test-key":
		_fail("Saving the key did not hand it to the cover art service")
	var result: Array = await _main.cover_art.batch_finished  # unreachable test URL: should fail, not crash
	if result[2] == 0:
		_fail("Unreachable API should be reported as failed")
	if not String(_main._toast_label.text).begins_with("Cover art:"):
		_fail("Failed art fetch should tell the player, toast says '%s'" % _main._toast_label.text)


func _check_menu() -> void:
	_player.input_locked = false
	await _press_escape()
	if not _main.is_menu_open():
		_fail("Esc did not open the menu (or it closed again on the same press)")
		return
	if not _player.input_locked:
		_fail("Menu open but the player can still move")
	_main._menu_controls["fov"].value = 95.0
	_main._menu_controls["sensitivity"].value = 2.0
	_main._menu_controls["invert_y"].button_pressed = true
	_main._menu_controls["show_hints"].button_pressed = false
	if _main._menu_controls["graphics"].selected != 0:
		_fail("Graphics should start on Battery saver")
	_main._menu_controls["graphics"].select(2)
	_main._menu_controls["graphics"].item_selected.emit(2)
	if absf(_player.camera.fov - 95.0) > 0.01:
		_fail("FOV slider did not apply live (camera fov %.1f)" % _player.camera.fov)
	if not _player.invert_y or absf(_player.sensitivity_scale - 2.0) > 0.01 or _main._hint_label.visible:
		_fail("Menu options did not reach the player/HUD")
	await _press_escape()
	if _main.is_menu_open() or _player.input_locked:
		_fail("Esc did not close the menu")
	var saved := LauncherSettings.new(TEST_SETTINGS)
	saved.load_settings()
	if absf(saved.fov - 95.0) > 0.01 or not saved.invert_y or saved.show_hints or saved.graphics != "high":
		_fail("Menu settings were not saved (fov %.1f, invert %s, hints %s, graphics %s)" % [saved.fov, saved.invert_y, saved.show_hints, saved.graphics])
	_player.invert_y = false
	_player.sensitivity_scale = 1.0


func _press_escape() -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_ESCAPE
		key.keycode = KEY_ESCAPE
		key.pressed = pressed
		Input.parse_input_event(key)
		await process_frame
	await process_frame


func _first_case() -> RigidBody3D:
	return _main.get_node_or_null("Games/Ledge0/Case0") as RigidBody3D


## Stands the player `distance` m away from `target` along the flat direction
## `from_dir`, looking straight at it.
func _aim_at(target: Vector3, from_dir: Vector3, distance: float) -> void:
	_player.stand_up()
	var flat := Vector3(from_dir.x, 0.0, from_dir.z).normalized()
	var feet := target + flat * distance
	feet.y = 0.05
	_player.global_position = feet
	_player.velocity = Vector3.ZERO
	var to_target := target - feet
	_player.rotation.y = atan2(-to_target.x, -to_target.z)
	var eye := feet + Vector3.UP * 1.6
	var horizontal := Vector2(target.x - eye.x, target.z - eye.z).length()
	_player.get_node("Head").rotation.x = atan2(target.y - eye.y, horizontal)
	if _player.held:  # teleporting: bring what we carry along, or it counts as snagged
		_player.held.global_position = _player.hold_point()


func _check_room() -> void:
	if not _player.is_on_floor():
		_fail("Player is not standing on the floor (y=%.3f)" % _player.position.y)
	for node_name in ["GameRoom/Floor", "GameRoom/Ceiling", "GameRoom/WallNorth", "GameRoom/WallEast",
			"GameRoom/WallEastSouth", "GameRoom/DoorLintel", "GameRoom/DoorHinge/DoorPanel", "GameRoom/TV",
			"GameRoom/Console", "GameRoom/MediaStand", "GameRoom/NeonSign", "GameRoom/PCMonitor", "GameRoom/PCDesk",
			"GameRoom/Arcade", "GameRoom/Sofa", "GameRoom/CoffeeTable", "GameRoom/RubberDuck", "GameRoom/DeskChair", "GameRoom/BeanBag", "Bedroom/CeilingFan", "GameRoom/MainSwitch", "GameRoom/Gamepad",
			"GameRoom/LedStrip0", "Bedroom/Bed", "Bedroom/Radio", "Bedroom/TVRemote", "Bedroom/Dresser/Drawer2",
			"Bedroom/Nightstand/Drawer0", "Bedroom/BedroomSwitch", "Bedroom/Window", "Bedroom/Mug"]:
		if _main.get_node_or_null(node_name) == null:
			_fail("%s missing" % node_name)

	var ledges := 0
	var bookcases := 0
	for child in _main.get_node("Games").get_children():
		if child.name.begins_with("Ledge"):
			ledges += 1
		elif child.name.begins_with("Bookcase"):
			bookcases += 1
	if ledges != 4 or bookcases != 0:
		_fail("2 games should give 4 wall ledges and no bookcase, got %d and %d" % [ledges, bookcases])
	if _main._all_cases().size() != 2:
		_fail("Expected 2 game cases, found %d" % _main._all_cases().size())
	var case_body := _first_case()
	if case_body == null:
		_fail("Ledge0/Case0 missing")
		return
	if case_body.game_name != "Test Game One":
		_fail("First ledge slot shows '%s', expected 'Test Game One'" % case_body.game_name)
	if not case_body.freeze:
		_fail("Game cases should sit still (frozen) on their shelf")
	if case_body.case_size.y > 0.3 or case_body.case_size.x > 0.2:
		_fail("Game cases should be real-size, this one is %s" % str(case_body.case_size))
	# Standing on the ledge, leaning back, inside the ledge's width.
	var ledge: Node3D = case_body.get_parent()
	var local := ledge.to_local(case_body.global_position)
	if local.y < 0.1 or local.y > 0.16 or absf(local.x) > ledge.width / 2.0:
		_fail("Case sits wrong on its ledge (local %s)" % str(local))
	if case_body.global_basis.y.z >= 0.0:
		_fail("Face-out cases should lean back against the wall")

	for i in 4:
		var strip: MeshInstance3D = _main.get_node("GameRoom/LedStrip%d" % i)
		if strip.current_color().v < 0.9:
			_fail("LED strip %d is not lit" % i)

	for action in ["move_forward", "move_back", "move_left", "move_right", "jump", "sprint", "menu",
			"interact", "remove_game", "flashlight", "throw", "use_held"]:
		if not InputMap.has_action(action):
			_fail("Input action '%s' missing" % action)


func _check_covers() -> void:
	var one := _first_case()
	var two := _main.get_node_or_null("Games/Ledge0/Case1")
	if one == null or two == null:
		_fail("Both test games should be on the first ledge")
		return
	if one.cover_texture == null:
		_fail("Cached cover was not put on Test Game One's case")
	elif one.get_node("Title").visible or not one.get_node("Cover").visible:
		_fail("A case with art should show the art, not the title text")
	if two.cover_texture != null or not two.get_node("Title").visible:
		_fail("A case without art should show its title")
	if one.get_node("Spine").text != "Test Game One":
		_fail("Spine should carry the title, has '%s'" % one.get_node("Spine").text)
	var poster_texture: Texture2D = _main.game_room.poster_materials[0].albedo_texture
	if poster_texture != one.cover_texture and poster_texture.get_size() != one.cover_texture.get_size():
		_fail("The first poster should show the most recent game's cover")


func _check_focus_and_tap() -> void:
	var case_body := _first_case()
	_aim_at(case_body.global_position, case_body.global_basis.z, 1.4)
	await _frames(10)
	if _player.focused != case_body:
		_fail("Looking at the first case did not focus it (focused=%s)" % str(_player.focused))
		return
	var prompt: String = _main._prompt_label.text
	if not prompt.contains("Test Game One") or not prompt.contains("Hold E") or prompt.contains("[E]  Play"):
		_fail("HUD prompt is '%s', expected the title and the hold hint, no tap-to-play" % prompt)
	if _main.tv.current_title != "Test Game One":
		_fail("TV should preview the focused game, shows '%s'" % _main.tv.current_title)
	if _main.tv._cover_rect.texture == null:
		_fail("TV should show the focused game's cover art")

	_main._toast_label.text = ""
	_player._on_interact_pressed()  # tap E
	_player._on_interact_released()
	if not String(_main._toast_label.text).is_empty() or _player.held != null:
		_fail("Tapping E on a case should do nothing (toast '%s', held %s)" % [_main._toast_label.text, str(_player.held)])


func _check_carry_and_console() -> void:
	var case_body := _first_case()
	_player.pick_up(case_body)
	await _frames(40)
	if _player.held != case_body or case_body.freeze:
		_fail("Hold E did not pick up the case")
		return
	var hold_point: Vector3 = _player.hold_point()
	if case_body.global_position.distance_to(hold_point) > 0.2:
		_fail("Carried case is %.2f m from the hold point" % case_body.global_position.distance_to(hold_point))
	# It turns its cover to you: its front points back at the camera.
	var facing := case_body.global_basis.z.dot(_player.camera.global_basis.z)
	if facing < 0.95:
		_fail("Carried case should face the camera (alignment %.2f)" % facing)

	var console: Node3D = _main.console
	_aim_at(console.global_position + Vector3(0, 0.06, 0), console.global_basis.z, 1.1)
	await _frames(30)
	if _player.focused != console:
		_fail("Looking at the console while carrying did not focus it (focused=%s)" % str(_player.focused))
		return
	if not _player.current_prompt().contains("Insert Test Game One"):
		_fail("Prompt at the console is '%s'" % _player.current_prompt())
	_main._toast_label.text = ""
	_player._on_interact_pressed()  # E
	_player._on_interact_released()
	if _player.held != null:
		_fail("Inserting should take the case out of the player's hands")
	await _seconds(0.9)
	if not String(_main._toast_label.text).begins_with("File not found"):
		_fail("Inserting a case should launch it, toast says '%s'" % _main._toast_label.text)
	await _seconds(2.4)
	if not case_body.is_home() or not case_body.freeze:
		_fail("Case did not float back to its shelf after launching")


func _check_shelf_return() -> void:
	var case_body := _first_case()
	var shelf: Node = case_body.get_parent()
	_aim_at(case_body.global_position, case_body.global_basis.z, 1.2)
	await _frames(5)
	_player.pick_up(case_body)
	await _frames(20)
	_player.drop_held()
	_player.global_position = Vector3(0, 0.05, 3.0)
	await _frames(60)
	if case_body.is_home():
		_fail("Dropped case should not be on its shelf")
	if not String(shelf.get_prompt()).contains("Test Game One"):
		_fail("Shelf should offer to put the case back, says '%s'" % shelf.get_prompt())
	shelf.use(_player)
	await _seconds(0.9)
	if not case_body.is_home():
		_fail("Shelf E did not bring the case back")
	if not String(shelf.get_prompt()).is_empty():
		_fail("Shelf with all its cases home should have no prompt")


func _check_throw() -> void:
	var mug: RigidBody3D = _main.get_node("Bedroom/Mug")
	_aim_at(mug.global_position, Vector3(0, 0, 1), 1.0)
	await _frames(10)
	if _player.focused != mug:
		_fail("Looking at the mug did not focus it (focused=%s)" % str(_player.focused))
	_player.pick_up(mug)  # hold E carries it (a tap pockets it: see _check_inventory)
	await _frames(30)
	if _player.held != mug:
		_fail("Hold E did not pick up the mug")
		return
	_player.rotation.y += PI  # turn away from the dresser and the wall behind it
	_player.get_node("Head").rotation.x = 0.15  # look up a little, like you would to throw
	await _frames(20)
	_player.throw_held()
	await _frames(2)
	if mug.linear_velocity.length() < 5.0:
		_fail("Thrown mug is only moving at %.1f m/s" % mug.linear_velocity.length())
	await _frames(120)
	if mug.global_position.y < -1.0:
		_fail("Thrown mug fell out of the world")


func _check_door() -> void:
	var door := _main.get_node("GameRoom/DoorHinge/DoorPanel")
	var hinge: Node3D = door.get_parent()
	if door.is_open:  # the throw test may have left it open; start shut
		door.use(_player)
		await _seconds(0.8)
	door.use(_player)
	await _seconds(0.8)
	if absf(door.swing - door.OPEN_ANGLE) > 0.05:
		_fail("Door did not swing open (at %.2f rad)" % door.swing)
	if door.get_prompt() != "[E]  Close door":
		_fail("Open door prompt is '%s'" % door.get_prompt())
	# The open doorway is really clear (the panel's collision swung with it).
	var mid := hinge.global_position + Vector3(0, 1.2, GameRoom.DOOR_WIDTH / 2.0)
	var ray := PhysicsRayQueryParameters3D.create(mid - Vector3(0.6, 0, 0), mid + Vector3(0.6, 0, 0))
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		_fail("The open doorway is still blocked by %s" % hit.collider.name)
	door.use(_player)
	await _seconds(0.8)
	if absf(door.swing) > 0.05:
		_fail("Door did not swing shut")
	hit = _player.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.collider != door:
		_fail("The shut door should block the doorway")


func _check_drawer() -> void:
	var drawer: AnimatableBody3D = _main.get_node("Bedroom/Nightstand/Drawer0")
	var remote: RigidBody3D = _main.get_node("Bedroom/TVRemote")
	var remote_before := remote.global_position
	var closed_z := drawer.position.z
	drawer.use(_player)
	await _seconds(0.7)
	if absf(drawer.position.z - closed_z - drawer.SLIDE) > 0.01:
		_fail("Drawer did not slide open")
	var moved := remote.global_position - remote_before
	var drawer_dir: Vector3 = drawer.global_basis.z.normalized()
	if moved.dot(drawer_dir) < 0.15:
		_fail("Remote did not ride out with the drawer (moved %.2f m along it)" % moved.dot(drawer_dir))
	if remote.global_position.y < 0.15:
		_fail("Remote fell out of the drawer")


func _check_lights_and_flashlight() -> void:
	var light_switch := _main.get_node("GameRoom/MainSwitch")
	var energy_before: float = _main._env.ambient_light_energy
	light_switch.use(_player)
	for light in _main.get_tree().get_nodes_in_group("main_lights"):
		if light.visible:
			_fail("Game room light still on after flipping the switch")
			break
	if _main._env.ambient_light_energy >= energy_before:
		_fail("Room should get darker with the lights off")
	for light in _main.get_tree().get_nodes_in_group("bedroom_lights"):
		if not light.visible:
			_fail("Game room switch turned off a bedroom light")
	light_switch.use(_player)

	_player.toggle_flashlight()
	if not _player.flashlight.visible:
		_fail("F did not turn the flashlight on")
	_player.toggle_flashlight()


## Every seat puts your eyes at its own height, and E stands you up again.
func _check_seats() -> void:
	var seats := {"GameRoom/Sofa": 1.02, "GameRoom/DeskChair": 1.15, "GameRoom/BeanBag": 0.78, "Bedroom/Bed": 1.05}
	for path: String in seats:
		var seat := _main.get_node(path)
		seat.use(_player)
		if _player.seated_on != seat:
			_fail("E on %s did not sit down" % path)
			continue
		var eye_y: float = _player.camera.global_position.y
		if absf(eye_y - float(seats[path])) > 0.05:
			_fail("%s: seated eye height is %.2f, expected %.2f" % [path, eye_y, seats[path]])
		var wanted_prompt := "[E]  Stand up      [Z]  Sleep till morning" if seat.get("style") == "bed" else "[E]  Stand up"
		if _player.current_prompt() != wanted_prompt:
			_fail("Seated prompt is '%s'" % _player.current_prompt())
		_player._on_interact_pressed()
		if _player.seated_on != null or _player._body_shape.disabled:
			_fail("E did not stand back up from %s" % path)


func _check_radio_and_remote() -> void:
	var radio := _main.get_node("Bedroom/Radio")
	var started := Time.get_ticks_msec()
	radio.use(_player)
	var took := Time.get_ticks_msec() - started
	if radio.player.stream == null or not radio.player.playing:
		_fail("Radio did not start playing")
	if took > 1500:
		_fail("Generating the radio music took %d ms" % took)
	radio.use(_player)
	if radio.player.playing:
		_fail("Radio did not stop")

	var remote := _main.get_node("Bedroom/TVRemote")
	remote.use_held(_player)
	var first: String = _main.tv.current_title
	remote.use_held(_player)
	var second: String = _main.tv.current_title
	if first == second or not [first, second].has("Test Game One") or not [first, second].has("Test Game Two"):
		_fail("Remote should flip between both games, showed '%s' then '%s'" % [first, second])


## E on the PC opens the library window; E on the arcade launches some game.
func _check_pc_and_arcade() -> void:
	_main.game_room.pc_monitor.use(_player)
	if not _main._scan_dialog.visible or not _player.input_locked:
		_fail("E on the PC should open the library window and lock movement")
	if not String(_main.game_room.pc_monitor._count_label.text).begins_with("2 games"):
		_fail("PC screen should count the games, says '%s'" % _main.game_room.pc_monitor._count_label.text)
	_main._scan_dialog.hide()
	_main._unlock_input()

	_main._toast_label.text = ""
	_main.game_room.arcade.use(_player)
	if not _main.console.is_busy():
		_fail("The arcade should put a random game in the console")
	await _seconds(1.0)
	if not String(_main._toast_label.text).begins_with("File not found"):
		_fail("The arcade's game should launch from the console, toast says '%s'" % _main._toast_label.text)
	if _main.console.is_busy():
		_fail("A game that fails to start should come back out of the console")
	await _seconds(0.8)


## A game running (however it was started) sits in the console and on the TV;
## E closes it the normal way, and its case goes home once it has exited.
func _check_running_game() -> void:
	var case_body := _first_case()
	var console: Node = _main.console
	var exe: String = case_body.exe_path
	_fake_processes = [{"pid": 4242, "name": "game", "path": "C:\\Games\\Test Game One\\game.exe"}]
	_toasts.clear()
	_main.game_monitor.poll_now()
	if not _main.game_monitor.is_running(exe):
		_fail("Monitor should see Test Game One running")
		return
	if not _toasts.any(func(t: Array) -> bool: return str(t[1]).contains("Now playing") and str(t[1]).contains("Test Game One")):
		_fail("A game starting should send a 'Now playing' notification (%s)" % str(_toasts))
	await _seconds(0.9)
	if console.loaded_case != case_body or not console.holds_running_game():
		_fail("A running game's case should sit in the console")
	if case_body.can_pick_up():
		_fail("The case in the console should be locked while the game runs")
	if not String(console.get_prompt()).contains("Close Test Game One"):
		_fail("Console prompt while running is '%s'" % console.get_prompt())
	if _main.tv.current_title != "Test Game One" or not String(_main.tv._top_label.text).begins_with("RUNNING"):
		_fail("TV should show RUNNING Test Game One, shows '%s' / '%s'" % [_main.tv._top_label.text, _main.tv.current_title])
	if not String(_main.tv.get_prompt()).contains("Close Test Game One"):
		_fail("TV prompt while running is '%s'" % _main.tv.get_prompt())

	# Looking at the slot focuses the console, not the locked case.
	_aim_at(console.global_position + Vector3(0, 0.12, 0), console.global_basis.z, 1.0)
	await _frames(15)
	if _player.focused != console:
		_fail("Looking at the console with a game in it should focus the console (focused=%s)" % str(_player.focused))

	_close_result = "Windows won't let the launcher close it."
	console.use(_player)
	if not String(_main._toast_label.text).contains("won't let"):
		_fail("A refused close should say why, toast says '%s'" % _main._toast_label.text)
	_close_result = ""
	_main.tv.use(_player)  # E on the TV
	if _closed_pids != [4242]:
		_fail("Closing should ask the game's process to close, asked %s" % str(_closed_pids))
	if not String(console.get_prompt()).contains("Waiting for Test Game One"):
		_fail("Console should say it's waiting for the game to close, says '%s'" % console.get_prompt())
	if not String(_main.tv._top_label.text).begins_with("CLOSING"):
		_fail("TV should say CLOSING, says '%s'" % _main.tv._top_label.text)

	_fake_processes = []
	_main.game_monitor.poll_now()
	if not _toasts.any(func(t: Array) -> bool: return str(t[1]).contains("Test Game One closed") and str(t[1]).contains("You played")):
		_fail("A game closing should send a notification with the time played (%s)" % str(_toasts))
	if console.is_busy() or case_body.locked:
		_fail("Console should let go of the case once the game has exited")
	if not String(_main._toast_label.text).contains("Test Game One closed"):
		_fail("Toast after exit says '%s'" % _main._toast_label.text)
	if not _main.tv.running_game.is_empty():
		_fail("TV should stop showing the game once it has exited")
	await _seconds(0.9)
	if not case_body.is_home():
		_fail("Case should float back to its shelf after the game exits")
	if _main.tv.clock_text(65) != "1:05" or _main.tv.clock_text(3725) != "1:02:05":
		_fail("TV clock text is wrong: %s / %s" % [_main.tv.clock_text(65), _main.tv.clock_text(3725)])


func _check_process_matching() -> void:
	var exe := "C:/Games/Test Game One/game.exe"
	var stub := [{"pid": 7, "name": "Game-Win64-Shipping", "path": "C:\\Games\\Test Game One\\Binaries\\Win64\\Game-Win64-Shipping.exe"}]
	if GameMonitor.matching_pids(exe, stub) != [7]:
		_fail("A process inside the game's folder should count as the game")
	if GameMonitor.matching_pids(exe, [{"pid": 8, "name": "GAME", "path": ""}]) != [8]:
		_fail("Matching by exe name should ignore case and work without a path")
	var loose := [{"pid": 9, "name": "other", "path": "C:\\Games\\Other\\other.exe"}]
	if not GameMonitor.matching_pids("C:/Games/loose.exe", loose).is_empty():
		_fail("A game sitting directly in C:/Games must not claim every game under it")
	if GameMonitor.matching_pids(exe, [{"pid": 10, "name": "game", "path": ""}], 10) != []:
		_fail("The launcher's own process should never count")
	var parsed := GameMonitor.parse_process_list("123|game|C:\\x\\game.exe\r\n456|System|\r\nnot a line\r\n")
	if parsed.size() != 2 or parsed[0]["pid"] != 123 or parsed[1]["path"] != "":
		_fail("Process list parsing is wrong: %s" % str(parsed))


func _check_recent_order() -> void:
	var lib := GameLibrary.new("user://unused_recent.json")
	lib.games = [
		{"name": "A", "exe": "C:/a.exe"},
		{"name": "B", "exe": "C:/b.exe", "last_played": 100.0},
		{"name": "C", "exe": "C:/c.exe"},
		{"name": "D", "exe": "C:/d.exe", "last_played": 300.0},
	]
	if lib.recent_order() != [3, 1, 0, 2]:
		_fail("Recent order should be D, B, then A, C as added; got %s" % str(lib.recent_order()))
	lib.mark_played("c:\\A.EXE", 500.0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://unused_recent.json"))
	if lib.recent_order()[0] != 0:
		_fail("Just-played game should come first")


## The PowerShell that starts games: direct start for .exe (no "Open File -
## Security Warning" for files from downloaded zips), shell only for .lnk, and
## a UAC fallback for games that need admin.
func _check_launch_script() -> void:
	var exe_script := GameLauncher.windows_script("D:/Games/Zips/It's [Repack]/Game Dir/game.exe")
	if not exe_script.contains("UseShellExecute = $false"):
		_fail("An .exe should start directly, not through the shell")
	if not exe_script.contains("'D:/Games/Zips/It''s [Repack]/Game Dir/game.exe'"):
		_fail("Apostrophes in paths must be doubled for PowerShell: %s" % exe_script)
	if not exe_script.contains("WorkingDirectory = 'D:/Games/Zips/It''s [Repack]/Game Dir'"):
		_fail("Working directory should be the game's own folder")
	if exe_script.contains("\""):
		_fail("The script must not contain double quotes (it's passed as one argument)")
	if exe_script.contains("}; catch") or exe_script.contains("} ; catch") or not exe_script.contains("} catch {"):
		_fail("try and catch must not be separated by ';' in PowerShell")
	if not exe_script.contains("-ne 740") or not exe_script.contains("Verb = 'runas'"):
		_fail("Games needing admin should fall back to an elevated start")
	if exe_script.count("{") != exe_script.count("}"):
		_fail("Unbalanced braces in the launch script")
	var lnk_script := GameLauncher.windows_script("C:/Users/k/Desktop/Game.lnk")
	if not lnk_script.contains("UseShellExecute = $true"):
		_fail("Shortcuts (.lnk) need the shell to start")


func _check_scan_results_flow() -> void:
	var cases_before: int = _main._all_cases().size()
	var fake: Array[Dictionary] = [
		{"name": "Scanned Game A", "exe": "C:/Games/A/a.exe", "source": "folder", "suggested": true},
		{"name": "Scanned Game B", "exe": "C:/Games/B/b.exe", "source": "registry", "suggested": false},
		{"name": "Test Game One", "exe": "C:/Games/Test Game One/game.exe", "source": "folder", "suggested": true},
	]
	_main._scan_interactive = true
	_main._on_scan_finished(fake)
	var checks: Array[CheckBox] = _main._result_checks
	if checks.size() != 2:
		_fail("Checklist should hide games already in the room (got %d rows)" % checks.size())
		return
	if not checks[0].button_pressed or checks[1].button_pressed:
		_fail("Checklist pre-ticks should follow 'suggested'")
	_main._on_results_confirmed()

	if not _main.library.has_exe("C:/Games/A/a.exe"):
		_fail("Ticked game was not added to the library")
	if _main.library.has_exe("C:/Games/B/b.exe"):
		_fail("Unticked game was added to the library")
	if not _main.settings.is_ignored("C:/Games/B/b.exe"):
		_fail("Unticked game was not remembered as ignored")

	# Same scan again: A is in the room, B is ignored, so nothing is new.
	_main._on_scan_finished(fake)
	if _main._toast_label.text != "No new games found":
		_fail("Rescan should find nothing new, toast says '%s'" % _main._toast_label.text)
	if _main._all_cases().size() != cases_before + 1:
		_fail("Room should have exactly one more game case after adding one game")


# 60 games: 20 face-out on the ledges (most recently played first), the rest
# spine-out in bookcases; a bookcase calls a stray case home.
func _check_big_library() -> void:
	var big: Array[Dictionary] = []
	for i in 60:
		big.append({"name": "Big Library Game %02d" % i, "exe": "C:/Games/B%02d/b.exe" % i})
	big[45]["last_played"] = 2000.0
	_main.library.games = big
	_main.rebuild_games()
	await _frames(10)

	var bookcases: Array[Node] = []
	for child in _main.get_node("Games").get_children():
		if child.name.begins_with("Bookcase"):
			bookcases.append(child)
	if _main._all_cases().size() != 60:
		_fail("Expected 60 game cases in the room, found %d" % _main._all_cases().size())
	if bookcases.size() != 1:
		_fail("40 spine-out games should fit one bookcase, got %d bookcases" % bookcases.size())
		return
	if _first_case().game_name != "Big Library Game 45":
		_fail("Most recently played game should be first on the ledges, found '%s'" % _first_case().game_name)
	if _main.tv._channels.size() != 60:
		_fail("TV remote should flip through all 60 games, has %d channels" % _main.tv._channels.size())

	var bookcase: Node3D = bookcases[0]
	var top_level := 1.22  # bookcases fill from eye level
	var first_spine: RigidBody3D = bookcase.cases[0]
	var local := bookcase.to_local(first_spine.global_position)
	if absf(local.y - (top_level + first_spine.case_size.y / 2.0 + 0.002)) > 0.01:
		_fail("Bookcase should start filling at eye level, first case at y=%.2f" % local.y)
	for c: RigidBody3D in bookcase.cases:
		var p := bookcase.to_local(c.global_position)
		if absf(p.x) > bookcase.width / 2.0 or p.y < 0.0 or p.y > 1.95:
			_fail("%s sits outside its bookcase (%s)" % [c.game_name, str(p)])
			break
	# Spine-out: the case's left side (-X, the spine) faces into the room.
	var spine_dir := -first_spine.global_basis.x.normalized()
	if spine_dir.dot(bookcase.global_basis.z.normalized()) < 0.95:
		_fail("Bookcase cases should stand spine-out")

	_aim_at(first_spine.global_position, bookcase.global_basis.z, 1.1)
	await _frames(8)
	if _player.focused != first_spine:
		_fail("Looking at a spine did not focus that game (focused=%s)" % str(_player.focused))
	_player.pick_up(first_spine)
	await _frames(15)
	_player.drop_held()
	await _frames(60)
	if String(bookcase.get_prompt()).is_empty():
		_fail("Bookcase should offer to put the dropped case back")
	bookcase.use(_player)
	await _seconds(0.9)
	if not first_spine.is_home():
		_fail("Bookcase E did not bring the case back")


func _check_library_roundtrip() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_LIBRARY_2))
	var lib := GameLibrary.new(TEST_LIBRARY_2)
	if not lib.load_games() or lib.games.size() != 0:
		_fail("Fresh library should load empty")
	if not lib.add_game("  Hollow Knight ", "C:/Games/Hollow Knight/hollow_knight.exe"):
		_fail("add_game failed: %s" % lib.last_error)
	if lib.add_game("Duplicate", "c:\\games\\hollow knight\\HOLLOW_KNIGHT.exe"):
		_fail("Duplicate exe (different case and slashes) was accepted")

	var reloaded := GameLibrary.new(TEST_LIBRARY_2)
	reloaded.load_games()
	if reloaded.games.size() != 1 or reloaded.games[0]["name"] != "Hollow Knight":
		_fail("Saved library did not reload correctly: %s" % str(reloaded.games))

	reloaded.remove_game("C:/Games/Hollow Knight/hollow_knight.exe")
	var after := GameLibrary.new(TEST_LIBRARY_2)
	after.load_games()
	if after.games.size() != 0:
		_fail("remove_game did not persist")

	var cases := {
		"C:/Games/Hollow Knight/x64/hollow_knight.exe": "Hollow Knight",
		"D:/Games/Satisfactory/Engine/Binaries/Win64/FactoryGame.exe": "Satisfactory",
		"C:\\Games\\Celeste\\Celeste.exe": "Celeste",
		"/game.exe": "game",
	}
	for path: String in cases:
		var got := GameLibrary.suggest_name(path)
		if got != cases[path]:
			_fail("suggest_name(%s) = '%s', expected '%s'" % [path, got, cases[path]])


func _check_launcher() -> void:
	var error := GameLauncher.launch("C:/definitely/not/here.exe")
	if not error.begins_with("File not found"):
		_fail("Launching a missing exe should report 'File not found', got '%s'" % error)


func _check_settings_roundtrip() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS_2))
	var s := LauncherSettings.new(TEST_SETTINGS_2)
	s.load_settings()
	s.add_folder("D:/Games")
	if s.add_folder("d:\\games"):
		_fail("Same scan folder with different case/slashes was accepted twice")
	var to_ignore: Array[String] = ["D:/Games/Junk/junk.exe"]
	s.ignore(to_ignore)
	var again := LauncherSettings.new(TEST_SETTINGS_2)
	again.load_settings()
	if again.scan_folders != ["D:/Games"]:
		_fail("Scan folders did not persist: %s" % str(again.scan_folders))
	if not again.is_ignored("d:/games/junk/JUNK.exe"):
		_fail("Ignored exe did not persist")
	again.clear_ignored()
	again.remove_folder("D:/Games")
	var cleared := LauncherSettings.new(TEST_SETTINGS_2)
	cleared.load_settings()
	if not cleared.scan_folders.is_empty() or not cleared.ignored_exes.is_empty():
		_fail("remove_folder / clear_ignored did not persist")


func _make_fake_games() -> String:
	var scan_dir := ProjectSettings.globalize_path(SCAN_ROOT)
	_fake_file(scan_dir, "Hollow Knight/hollow_knight.exe", 4000)
	_fake_file(scan_dir, "Hollow Knight/unins000.exe", 9000)
	_fake_file(scan_dir, "Hollow Knight/UnityCrashHandler64.exe", 9000)
	_fake_file(scan_dir, "Satisfactory/FactoryGame.exe", 300)
	_fake_file(scan_dir, "Satisfactory/FactoryGame/Binaries/Win64/FactoryGame-Win64-Shipping.exe", 90000)
	_fake_file(scan_dir, "Satisfactory/Engine/Binaries/Win64/CrashReportClient.exe", 90000)
	_fake_file(scan_dir, "Tool [FitGirl Repack]/bin/x64/tool.exe", 500)
	_fake_file(scan_dir, "Tool [FitGirl Repack]/_CommonRedist/vcredist_x64.exe", 900)
	_fake_file(scan_dir, "Empty Folder/readme.txt", 10)
	return scan_dir


func _fake_file(scan_dir: String, relative: String, size: int) -> void:
	var full := scan_dir.path_join(relative)
	DirAccess.make_dir_recursive_absolute(full.get_base_dir())
	var file := FileAccess.open(full, FileAccess.WRITE)
	var bytes := PackedByteArray()
	bytes.resize(size)
	file.store_buffer(bytes)
	file.close()


func _check_folder_scan() -> void:
	var scan_dir := _make_fake_games()
	var folders: Array[String] = [scan_dir]
	var results := GameScanner.scan(folders, false)
	var by_name := {}
	for r in results:
		by_name[r["name"]] = r["exe"]

	var expected := {
		"Hollow Knight": "Hollow Knight/hollow_knight.exe",
		"Satisfactory": "Satisfactory/FactoryGame.exe",
		"Tool": "Tool [FitGirl Repack]/bin/x64/tool.exe",
	}
	for game_name: String in expected:
		var want := scan_dir.path_join(expected[game_name])
		if not by_name.has(game_name):
			_fail("Folder scan missed %s (found %s)" % [game_name, str(by_name.keys())])
		elif by_name[game_name] != want:
			_fail("Folder scan picked %s for %s, expected %s" % [by_name[game_name], game_name, want])
	if by_name.has("Empty Folder"):
		_fail("Folder scan listed a folder with no exe")
	if results.size() != 3:
		_fail("Folder scan found %d games, expected 3" % results.size())


func _check_registry_parse() -> void:
	var scan_dir := ProjectSettings.globalize_path(SCAN_ROOT)
	var hk_exe := scan_dir.path_join("Hollow Knight/hollow_knight.exe").replace("/", "\\")
	var satisfactory_dir := scan_dir.path_join("Satisfactory").replace("/", "\\")
	var items := [
		{"DisplayName": "Hollow Knight™", "DisplayIcon": "\"%s\",0" % hk_exe, "InstallLocation": ""},
		{"DisplayName": "Satisfactory", "DisplayIcon": "", "InstallLocation": satisfactory_dir},
		{"DisplayName": "Microsoft Visual C++ 2015-2022 Redistributable (x64)", "DisplayIcon": "", "InstallLocation": scan_dir},
		{"DisplayName": "Gone Game", "DisplayIcon": "C:\\nope\\gone.exe,0", "InstallLocation": ""},
	]
	var parsed := GameScanner.parse_registry_json(JSON.stringify(items))
	var names := parsed.map(func(e: Dictionary) -> String: return e["name"])
	if names != ["Hollow Knight", "Satisfactory"]:
		_fail("Registry parse returned %s, expected Hollow Knight + Satisfactory" % str(names))

	var single := GameScanner.parse_registry_json(JSON.stringify(items[0]))
	if single.size() != 1:
		_fail("Registry parse should accept a single object (one installed program)")
	if not GameScanner.parse_registry_json("").is_empty() or not GameScanner.parse_registry_json("junk").is_empty():
		_fail("Registry parse should return nothing for empty or broken output")


func _remove_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_dir(path.path_join(sub))
	for file in dir.get_files():
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)


func _fail(message: String) -> void:
	_failures.append(message)


func _finish() -> void:
	if is_instance_valid(_main):
		_main.queue_free()  # let the house go before quitting, so nothing's left playing
		await _frames(10)
	for path in [TEST_LIBRARY, TEST_LIBRARY_2, TEST_SETTINGS, TEST_SETTINGS_2, TEST_PLANNER]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_remove_dir(ProjectSettings.globalize_path(SCAN_ROOT))
	_remove_dir(ProjectSettings.globalize_path(TEST_COVERS))
	if _failures.is_empty():
		print("SMOKE TEST PASSED")
		quit(0)
		return
	for f in _failures:
		printerr("FAIL: ", f)
	quit(1)

## Battery saver strips the expensive effects; the window draws nothing while
## a game runs in front of it.
func _check_graphics_and_power() -> void:
	var env: Environment = _main._env
	var viewport := _main.get_viewport()
	_main.settings.graphics = "high"
	_main.apply_graphics()
	var strip_light: Light3D = _main.get_tree().get_nodes_in_group("fx_lights")[0]
	var ceiling: Light3D = _main.get_node("GameRoom/CeilingLight")
	if not (env.ssr_enabled and env.ssil_enabled and env.ssao_enabled) or not strip_light.visible or not ceiling.shadow_enabled:
		_fail("High graphics should have reflections, bounce light, AO, wall-wash lights and shadows")
	if Engine.max_fps != 0:
		_fail("High graphics should run at the monitor's refresh rate, max_fps=%d" % Engine.max_fps)

	_main.settings.graphics = "balanced"
	_main.apply_graphics()
	if env.ssr_enabled or env.ssil_enabled or not env.ssao_enabled or Engine.max_fps != 60:
		_fail("Balanced should keep only AO, at 60 fps")

	_main.settings.graphics = "battery"
	_main.apply_graphics()
	if env.ssr_enabled or env.ssil_enabled or env.ssao_enabled:
		_fail("Battery saver should switch every screen-space effect off")
	if strip_light.visible or ceiling.shadow_enabled:
		_fail("Battery saver should switch off decorative lights and shadows")
	if viewport.scaling_3d_scale > 0.8 or viewport.msaa_3d != Viewport.MSAA_DISABLED or Engine.max_fps != 30:
		_fail("Battery saver should draw at 75%% without MSAA, capped at 30 fps (fps %d)" % Engine.max_fps)
	_main.rebuild_games()  # new shelves come with new lights: they must follow the mode too
	for light in _main.get_tree().get_nodes_in_group("fx_lights"):
		if light.visible and not light.is_queued_for_deletion():
			_fail("A rebuilt shelf light ignored Battery saver: %s" % light.get_path())
			break

	# Tabbed out while a game runs: nothing is drawn.
	_fake_processes = [{"pid": 4242, "name": "game", "path": ""}]
	_main.game_monitor.poll_now()
	_main._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	if RenderingServer.render_loop_enabled or Engine.max_fps != _main.HIDDEN_FPS:
		_fail("With a game running in front, the room should stop drawing")
	_fake_processes = []
	_main.game_monitor.poll_now()
	if not RenderingServer.render_loop_enabled or Engine.max_fps != _main.BACKGROUND_FPS:
		_fail("Tabbed out with no game running, the room should draw slowly (fps %d)" % Engine.max_fps)
	_main._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	if Engine.max_fps != 30:
		_fail("Back in the room it should run at the mode's rate again (fps %d)" % Engine.max_fps)

## The island outside: terrain under the plot, walking out of the front door,
## day and night, the garage door, and the world following the graphics mode.
func _check_world() -> void:
	var world: World = _main.world
	for path in ["World/Terrain", "World/Sea", "World/Boundary", "World/HouseExterior/Garage/GarageDoor",
			"World/HouseExterior/Yard/Mailbox", "World/Town/Road", "World/Nature", "DayNight/Sun", "DayNight/Moon"]:
		if not _main.has_node(path):
			_fail("World is missing %s" % path)
	var island := world.island
	if absf(island.height_at(0.0, 12.0) - Island.FLAT) > 0.01 or absf(island.height_at(120.0, 26.0) - Island.FLAT) > 0.01:
		_fail("The plot and the town should be flat")
	if island.height_at(Island.CENTER.x + Island.RADIUS + 30.0, Island.CENTER.y) > Island.SEA_LEVEL - 2.0:
		_fail("Past the shore the ground should be under the sea")
	if _main.nature.instance_count("pine") + _main.nature.instance_count("broadleaf") < 200:
		_fail("The island should have woods, found %d trees" % (_main.nature.instance_count("pine") + _main.nature.instance_count("broadleaf")))

	# The terrain is solid where the height map says it is, hills included.
	var space := _player.get_world_3d().direct_space_state
	for spot in [Vector2(0.0, 12.0), Vector2(-60.0, 80.0), Vector2(60.0, -60.0)]:
		var expected := island.height_at(spot.x, spot.y)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(spot.x, expected + 40.0, spot.y), Vector3(spot.x, expected - 40.0, spot.y))
		ray.exclude = [_player.get_rid()]
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or absf(float(hit.position.y) - expected) > 1.6:  # a tree or rock may stand there
			_fail("No ground at %s (expected y %.2f, hit %s)" % [spot, expected, str(hit.get("position"))])

	# Lights: only the outside is lit by the sun; the rooms' lamps stay in.
	if _main.day_night.sun.light_cull_mask != DayNight.OUTSIDE:
		_fail("The sun should only light the outside layer")
	for light: Light3D in _main.game_room.find_children("*", "Light3D", true, false):
		if light.light_cull_mask & DayNight.OUTSIDE:
			_fail("Room light %s shines outside" % light.name)
			break

	# Walk out of the front door.
	_main.day_night.paused = true
	_main.day_night.set_hour(13.0)
	var door: Node = _main.game_room.front_door
	if not door.is_open:
		door.use(_player)
	await _seconds(0.8)
	_player.input_locked = false
	_player.global_position = Vector3(GameRoom.FRONT_DOOR_X, 0.05, 3.6)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = PI  # facing south, out of the door
	Input.action_press("move_forward")
	await _seconds(1.6)
	Input.action_release("move_forward")
	await _seconds(0.3)
	var pos := _player.global_position
	if pos.z < 5.5 or _main.is_indoors(pos):
		_fail("Couldn't walk out of the front door (ended at %s)" % pos)
	if absf(pos.y) > 0.3:
		_fail("Outside, the player should stand on the porch or lawn (y %.2f)" % pos.y)
	await _seconds(1.0)
	var outdoor: Array = _main.day_night.outdoor_ambient()
	if absf(_main._env.ambient_light_energy - float(outdoor[1])) > 0.05:
		_fail("Outside, the ambient light should be the sky's (%.2f vs %.2f)" % [_main._env.ambient_light_energy, outdoor[1]])
	if _main.get_viewport().get_camera_3d().far < 150.0:
		_fail("The camera should see across the island")

	# Day and night.
	var lamp: Node3D = world.night_lights[0]
	if lamp.visible or _main.day_night.is_night or not _main.day_night.sun.visible:
		_fail("At 13:00 it should be day: sun up, street lamps off")
	_main.day_night.set_hour(23.0)
	if not lamp.visible or not _main.day_night.is_night or _main.day_night.daylight > 0.05:
		_fail("At 23:00 it should be night with the lamps on")
	_main.day_night.set_hour(13.0)

	# The garage door rolls up and lets you in.
	var garage_door: Node = _main.find_child("GarageDoor", true, false)
	garage_door.use(_player)
	await _seconds(2.0)
	if not garage_door.is_open or garage_door._shape.size.y > 0.3:
		_fail("The garage door should roll up")
	garage_door.use(_player)
	if not String(_main.find_child("Mailbox", true, false).get_prompt()).contains("Mailbox"):
		_fail("The mailbox should say what it is")

	# Graphics: battery draws fewer trees, less far, than high.
	_main.settings.graphics = "high"
	_main.apply_graphics()
	var high_far: float = _player.camera.far
	var tree_node: MultiMeshInstance3D = _main.nature.find_children("pine_*", "MultiMeshInstance3D", true, false)[0]
	var high_count: int = tree_node.multimesh.visible_instance_count
	_main.settings.graphics = "battery"
	_main.apply_graphics()
	if _player.camera.far >= high_far or tree_node.multimesh.visible_instance_count > high_count:
		_fail("Battery saver should draw less of the island than High")
	if not _main.day_night.sun.shadow_enabled:
		_fail("The sun keeps (cheap) shadows on battery")

	# Back inside for anything after this.
	_player.global_position = GameRoom.SPAWN
	_player.velocity = Vector3.ZERO
	door.use(_player)
	_main.day_night.paused = false

## The car: parked in the garage on its wheels; cargo; getting in; driving
## out; cameras, lights, radio; no getting out at speed; fuel running out;
## the jerrycan and the pump; righting itself.
func _check_car() -> void:
	var car: Car = _main.car
	var garage_door: Node = _main.find_child("GarageDoor", true, false)
	if car == null or not car.get_parent().name == "Garage":
		_fail("The car should be in the garage")
		return
	if car._wheels_on_ground() < 4 or absf(car.global_position.y - 0.44) > 0.1:
		_fail("The parked car should stand on its four wheels (y %.2f, %d wheels down)" % [car.global_position.y, car._wheels_on_ground()])
	if not car.get_prompt().contains("Get in"):
		_fail("Car prompt is '%s'" % car.get_prompt())

	# Put something in it.
	var pad: Pickable = _main.get_node("GameRoom/Gamepad")
	_player.pick_up(pad)
	_player.focused = car
	if not _player.current_prompt().contains("Put"):
		_fail("Holding something at the car should offer to put it in (prompt '%s')" % _player.current_prompt())
	_player._on_interact_pressed()
	_player._on_interact_released()
	if car.cargo.size() != 1 or pad.get_parent() != car:
		_fail("The gamepad should ride on the passenger seat")
	var pad_offset := car.to_local(pad.global_position)

	# Drive out of the garage.
	if not garage_door.is_open:
		garage_door.use(_player)
	await _seconds(1.8)
	_player.focused = car
	car.use(_player)
	if _player.driving != car or _player.get_viewport().get_camera_3d() != car.cockpit_camera:
		_fail("Getting in should put you in the driver's seat, looking out of the windscreen")
	if _main._hint_label.text != _main.DRIVE_HINT:
		_fail("In the car, the controls hint should show the driving keys")
	var start := car.global_position
	var fuel_before := car.fuel
	Input.action_press("move_forward")
	await _seconds(1.2)
	Input.action_release("move_forward")
	var moved := car.global_position - start
	if moved.z < 4.0 or car.speed_kmh() < 15.0:
		_fail("W should drive the car out of the garage (moved %s, %d km/h)" % [moved, car.speed_kmh()])
	if car.fuel >= fuel_before:
		_fail("Driving should burn fuel")
	if car.to_local(pad.global_position).distance_to(pad_offset) > 0.05:
		_fail("The gamepad should ride along in the car")
	if car.try_exit() or _player.driving != car:
		_fail("You shouldn't be able to get out at speed")
	if not _player.current_prompt().contains("Stop to get out"):
		_fail("While moving the hint should say to stop first (prompt '%s')" % _player.current_prompt())

	# Cameras, lights, radio.
	car.toggle_camera()
	if _player.get_viewport().get_camera_3d() != car.follow_camera:
		_fail("C should switch to the chase camera")
	car.toggle_camera()
	car.toggle_headlights()
	if not car._headlights[0].visible:
		_fail("L should switch the headlights on")
	car.toggle_headlights()
	car.toggle_radio()
	if not car._radio.playing:
		_fail("R should play the radio")
	car.toggle_radio()

	# Brake to a stop and get out.
	Input.action_press("move_back")
	await _seconds(1.5)
	Input.action_release("move_back")
	Input.action_press("jump")  # handbrake
	await _seconds(1.5)
	Input.action_release("jump")
	if not car.try_exit():
		_fail("Stopped, you should be able to get out (%.1f km/h)" % car.speed_kmh())
		return
	await _frames(4)
	if _player.driving != null or _player.collision_layer == 0 or _player.get_viewport().get_camera_3d() != _player.camera:
		_fail("Getting out should give you your legs and eyes back")
	if _main._hint_label.text != _main.WALK_HINT:
		_fail("Out of the car, the controls hint should be the walking keys again")
	if _player.global_position.distance_to(car.global_position) > 3.5:
		_fail("You should get out right beside the car")

	# Take the gamepad back out.
	_player.pick_up(pad)
	await _frames(3)
	if pad.get_parent() == car or car.cargo.has(pad):
		_fail("Picking the gamepad up should take it out of the car")
	_player.drop_held()

	# Out of fuel: the engine does nothing.
	await _seconds(1.5)  # let it settle on the handbrake
	car.fuel = 0.0
	car.use(_player)
	var parked_at := car.global_position
	Input.action_press("move_forward")
	await _seconds(1.0)
	Input.action_release("move_forward")
	if car.global_position.distance_to(parked_at) > 0.5:
		_fail("With an empty tank the car shouldn't drive (moved %.2f m)" % car.global_position.distance_to(parked_at))
	if not car.dashboard_text().contains("OUT OF FUEL"):
		_fail("The dashboard should say it's out of fuel")
	car.try_exit()

	# The jerrycan.
	var can: Pickable = _main.find_child("Jerrycan", true, false)
	_player.pick_up(can)
	_player.focused = car
	if not _player.current_prompt().contains("Pour"):
		_fail("Holding the jerrycan at the car should offer to pour (prompt '%s')" % _player.current_prompt())
	can.use_held(_player)
	if absf(car.fuel - 10.0) > 0.01 or can.litres > 0.0:
		_fail("Pouring the jerrycan should put its 10 litres in (fuel %.1f)" % car.fuel)

	# The pump: refills the can, fills the car.
	var pump: Node3D = _main.get_tree().get_nodes_in_group("fuel_pump")[0]
	_player.focused = pump
	can.use_held(_player)
	if can.litres < 10.0:
		_fail("RMB at the pump should fill the jerrycan")
	_player.drop_held()
	car.global_transform = Transform3D(Basis(), pump.global_position + Vector3(3.0, 0.6, 0))
	car.linear_velocity = Vector3.ZERO
	await _seconds(0.5)
	if not pump.get_prompt().contains("Fill up"):
		_fail("Parked at the pump, it should offer to fill up (prompt '%s')" % pump.get_prompt())
	pump.use(_player)
	await _seconds(5.0)
	if car.fuel < Car.FUEL_CAPACITY - 0.5:
		_fail("The pump should fill the tank (%.1f litres)" % car.fuel)

	# Rolled onto its roof: it rights itself.
	car.global_transform = Transform3D(Basis(Vector3.FORWARD, PI), car.global_position + Vector3(0, 1.0, 0))
	await _seconds(3.5)
	if car.global_basis.y.dot(Vector3.UP) < 0.8:
		_fail("The car should get back on its wheels after being flipped")

## Inventory: the starter crate, stacking and moving, pocketing a real object,
## placing a planter and growing tomatoes, solar power, filling the watering
## can, dropping and picking up goods, a full backpack, the free stalls, the
## car's boot and repair kit, the lantern, and the hotbar.
func _check_inventory() -> void:
	var main: Node = _main
	var inv: Inventory = _player.inventory
	inv.clear()
	_player.select(0)
	var crate: Node = null
	for node in main.placed_root.get_children():
		if node.get("title") == "Starter crate":
			crate = node
	if crate == null or crate.contents.count_of("planter") != 2 or crate.contents.count_of("watering_can") != 1:
		_fail("There should be a starter crate in the garage with planters and a watering can")
		return
	if not String(crate.info()).contains("Open"):
		_fail("The crate's prompt should offer to open it, says '%s'" % crate.info())
	_player.open_container(crate.contents, crate.title)
	var ui: InventoryUI = main.inventory_ui
	if not ui.is_open() or not _player.input_locked:
		_fail("Opening the crate should show the backpack window and lock the controls")
	for i in crate.contents.size():
		InventoryUI.quick_move(crate.contents, i, inv)
	ui.close()
	if ui.is_open() or _player.input_locked:
		_fail("Closing the window should give the controls back")
	if inv.count_of("planter") != 2 or inv.count_of("seeds_tomato") != 6 or inv.count_of("lantern") != 1:
		_fail("Shift+click should move everything from the crate into the backpack")
	if crate.pick_up_blocker() != "":
		_fail("An empty crate can be picked up")

	var slot := _slot_of(inv, "seeds_tomato")
	var before: int = inv.count_of("seeds_tomato")
	if inv.add("seeds_tomato", 30) != 0 or inv.count_of("seeds_tomato") != before + 30:
		_fail("Seeds should stack (up to 32) and spill into another slot")
	Inventory.move(inv, slot, inv, 26)
	if inv.get_slot(26) == null or inv.get_slot(26)["id"] != "seeds_tomato":
		_fail("Dragging a slot onto an empty one should move it")

	var mug: Pickable = main.get_node("Bedroom/Mug")
	_player.pocket(mug)
	var mug_slot := _object_slot(inv, mug)
	if mug_slot < 0 or mug.visible or mug.collision_layer != 0:
		_fail("Tap E should put the mug in the backpack (hidden, out of physics)")
		return
	Inventory.move(inv, mug_slot, inv, 8)
	_player.select(8)
	await _frames(10)
	if _player.held != mug or not mug.visible:
		_fail("Selecting the mug's slot should bring it out into your hands")
	_player.select(0)
	if _player.held != null or mug.visible or _object_slot(inv, mug) != 8:
		_fail("Switching away should put the mug back in its slot")
	_player.select(8)
	await _frames(5)
	_player.drop_held()
	if inv.get_slot(8) != null or not mug.visible:
		_fail("Dropping the mug should take it out of the backpack")
	_player.select(0)

	main.day_night.paused = true
	main.day_night.set_hour(12.0)
	var spot := Vector3(-6.0, 0.0, 12.0)
	_player.global_position = spot + Vector3(0, 0.05, 0)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	_player.head.rotation.x = -0.9
	Inventory.move(inv, _slot_of(inv, "planter"), inv, 0)
	_player.select(0)
	await _frames(20)
	if main.build_mode.ghost == null or not main.build_mode.valid:
		_fail("Holding a planter and looking at the lawn should show a green placing ghost")
		return
	if not _player.current_prompt().contains("Place planter box"):
		_fail("The prompt while placing says '%s'" % _player.current_prompt())
	var count_before: int = main.placed_root.get_child_count()
	_player.use_equipped()
	await _frames(2)
	var planter: Node = main.placed_root.get_child(main.placed_root.get_child_count() - 1)
	if main.placed_root.get_child_count() != count_before + 1 or planter.get("item_id") != "planter" or inv.count_of("planter") != 1:
		_fail("LMB should put the planter down and take one from the stack")
		return
	if planter.global_position.distance_to(spot) > 3.0 or absf(planter.global_position.y - main.world.island.height_at(planter.global_position.x, planter.global_position.z)) > 0.15:
		_fail("The planter should sit on the ground in front of you (at %s)" % planter.global_position)
	if (planter.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).layers != DayNight.OUTSIDE:
		_fail("Things put down outside should be on the outside render layer")

	Inventory.move(inv, _slot_of(inv, "seeds_tomato"), inv, 1)
	_player.select(1)
	_player.global_position = planter.global_position + Vector3(0, 0.05, 1.3)
	_player.head.rotation.x = -0.85
	await _frames(10)
	if _player.focused != planter:
		_fail("Looking at the planter should focus it (focused=%s)" % str(_player.focused))
		return
	if not _player.current_prompt().contains("LMB]  Use tomato seeds"):
		_fail("The prompt with seeds at an empty planter says '%s'" % _player.current_prompt())
	var seeds_before: int = inv.count_of("seeds_tomato")
	_player.use_equipped()
	if planter.crop != "tomato" or inv.count_of("seeds_tomato") != seeds_before - 1:
		_fail("LMB with seeds should sow the planter and use a seed")
	planter.grow(4.0)
	if planter.growth > 0.0:
		_fail("A dry planter shouldn't grow")
	Inventory.move(inv, _slot_of(inv, "watering_can"), inv, 2)
	_player.select(2)
	var water_before := float(_player.selected_data().get("water", 0.0))
	_player.use_equipped()
	if planter.water_hours <= 0.0 or float(_player.selected_data().get("water", 0.0)) >= water_before:
		_fail("Watering should wet the planter and use the can's water")
	planter.grow(4.0)
	if planter.growth <= 0.0 or planter.is_ripe():
		_fail("A watered planter should grow, but not ripen in 4 hours (%.2f)" % planter.growth)
	planter.water_hours = planter.WATER_HOURS
	planter.grow(planter.GROW_HOURS)
	if not planter.is_ripe() or not String(planter.info()).contains("Harvest"):
		_fail("Kept watered, the tomatoes should ripen (%.2f)" % planter.growth)
	if planter.pick_up_blocker().is_empty():
		_fail("A planter with a crop shouldn't be picked up")
	planter.use(_player)
	if inv.count_of("tomato") != 3 or planter.crop != "":
		_fail("Harvesting should give 3 tomatoes and empty the planter")
	Inventory.move(inv, _slot_of(inv, "tomato"), inv, 3)
	_player.select(3)
	_player.use_equipped()
	if inv.count_of("tomato") != 2:
		_fail("LMB with a tomato should eat one")
	_player.pick_up_placed(planter)
	await _frames(2)
	if is_instance_valid(planter) or inv.count_of("planter") != 2:
		_fail("Hold E on a planter should put it back in the backpack")

	var battery := Placeable.create("battery")
	var panel := Placeable.create("solar_panel")
	var lamp := Placeable.create("solar_lamp")
	var power: Array[Node3D] = [battery, panel, lamp]
	for k in 3:
		main.placed_root.add_child(power[k])
		power[k].global_position = Vector3(-14.0 + k * 2.0, main.world.island.height_at(-14.0 + k * 2.0, 4.0), 4.0)
	main.item_systems.tick(10.0)
	if battery.charge < 5.0 or panel.output <= 0.5:
		_fail("A solar panel in the midday sun should charge the battery bank (%.1f)" % battery.charge)
	if lamp.lit:
		_fail("The garden lamp should be off by day")
	main.day_night.set_hour(23.0)
	var charge_before: float = battery.charge
	main.item_systems.tick(5.0)
	if not lamp.lit or battery.charge >= charge_before:
		_fail("At night the lamp should light from the battery bank")
	if panel.output > 0.01:
		_fail("No sun at night: the panel should give nothing")
	battery.charge = 0.0
	main.item_systems.tick(1.0)
	if lamp.lit:
		_fail("A flat battery bank can't keep the lamp lit")
	for p in power:
		p.free()

	_player.select(2)
	_player.selected_data()["water"] = 0.0
	var barrel := Placeable.create("rain_barrel")
	main.placed_root.add_child(barrel)
	barrel.use_tool("watering_can", _player)
	if float(_player.selected_data()["water"]) <= 0.0:
		_fail("The rain barrel should fill the watering can")
	barrel.free()
	_player.selected_data()["water"] = 0.0
	var tap: Node = main.world.find_child("GardenTap", true, false)
	if tap == null or not tap.use_tool("watering_can", _player) or float(_player.selected_data()["water"]) < WateringCan.CAPACITY:
		_fail("The garden tap should fill the watering can")

	_player.select(3)
	_player.drop_selected()
	await _frames(5)
	var pickup: ItemPickup = null
	for node in main.drops_root.get_children():
		if node is ItemPickup and node.item_id == "tomato":
			pickup = node
	if pickup == null or inv.count_of("tomato") != 1:
		_fail("Q should drop a tomato on the ground")
	else:
		_player.pocket(pickup)
		await _frames(2)
		if inv.count_of("tomato") != 2 or is_instance_valid(pickup):
			_fail("Tap E on a dropped tomato should pocket it")

	var spare := Inventory.new(inv.size())
	for i in inv.size():
		Inventory.move(inv, i, spare, i)
	for i in inv.size():
		inv.set_slot(i, {"id": "lettuce", "count": 64, "data": {}})
	var drops_before: int = main.drops_root.get_child_count()
	var left: int = _player.give("tomato", 2)
	if left != 2 or main.drops_root.get_child_count() != drops_before + 1:
		_fail("Goods that don't fit should drop at your feet")
	var duck: Pickable = main.find_child("RubberDuck", true, false)
	if duck:
		_player.pocket(duck)
		if _player.held != duck:
			_fail("With a full backpack, tap E should carry the thing instead")
		_player.drop_held()
	for i in inv.size():
		inv.set_slot(i, spare.get_slot(i))

	var samples: Array[Node] = main.world.find_children("*", "SupplySample", true, false)
	if samples.size() < 10:
		_fail("The town should have supply stalls with free things (found %d)" % samples.size())
	for sample: Node in samples:
		if sample.item_id == "solar_panel":
			sample.use(_player)
	if inv.count_of("solar_panel") != 3:
		_fail("Taking a solar panel from the stall should add one (have %d)" % inv.count_of("solar_panel"))

	var car: Car = main.car
	InventoryUI.quick_move(inv, _slot_of(inv, "lantern"), car.boot)
	if car.boot.count_of("lantern") != 1 or inv.count_of("lantern") != 0:
		_fail("Shift+click should move the lantern into the car boot")
	car.damage(0.7)
	if car.condition > 0.31:
		_fail("Damage should lower the car's condition")
	Inventory.move(inv, _slot_of(inv, "repair_kit"), inv, 4)
	_player.select(4)
	if not car.accepts_tool("repair_kit") or not car.use_tool("repair_kit", _player) or car.condition < 0.79 or inv.count_of("repair_kit") != 1:
		_fail("The repair kit should fix half the car's damage and get used up (%.2f)" % car.condition)

	InventoryUI.quick_move(car.boot, _slot_of(car.boot, "lantern"), inv)
	Inventory.move(inv, _slot_of(inv, "lantern"), inv, 5)
	_player.select(5)
	await _frames(2)
	if not _player.is_lantern_lit():
		_fail("Holding the lantern should light it")
	_player.select(6)
	await _frames(2)
	if _player.is_lantern_lit():
		_fail("Putting the lantern away should put it out")

	var view: Panel = ui._hotbar[5]
	if (view.get_node("Icon") as TextureRect).texture == null:
		_fail("The hotbar slot with the lantern should show its icon")
	main.day_night.set_hour(17.0)


func _slot_of(inv: Inventory, id: String) -> int:
	for i in inv.size():
		var s: Variant = inv.get_slot(i)
		if s != null and s["id"] == id:
			return i
	return -1


func _object_slot(inv: Inventory, node: Node) -> int:
	for i in inv.size():
		var s: Variant = inv.get_slot(i)
		if s != null and s.get("node") == node:
			return i
	return -1


## Crouching (and staying down under something low), swimming in the sea and
## diving under it, the paraglider, sleeping till morning, controller button
## names and bindings, the backpack window with a controller, and the map.
func _check_moves_sleep_and_map() -> void:
	var main: Node = _main
	_player.stand_up()
	_player.input_locked = false
	main.day_night.paused = true

	# Crouch on the game room floor, then under a low shelf you can't stand up under.
	_player.global_position = Vector3(0, 0.05, 2.5)
	_player.velocity = Vector3.ZERO
	_player._crouch_toggled = true
	await _frames(40)
	var capsule := _player._body_shape.shape as CapsuleShape3D
	if not _player.crouching or absf(capsule.height - _player.CROUCH_HEIGHT) > 0.01:
		_fail("C should crouch (body %.2f m)" % capsule.height)
	if absf(_player.camera.global_position.y - _player.global_position.y - _player.CROUCH_EYE) > 0.05:
		_fail("Crouching should lower your eyes to %.2f m" % _player.CROUCH_EYE)
	var low := StaticBody3D.new()
	low.add_child(Build.box_shape(Vector3(2, 0.2, 2)))
	main.add_child(low)
	low.global_position = _player.global_position + Vector3(0, 1.45, 0)
	await _frames(3)
	_player._crouch_toggled = false
	await _frames(5)
	if not _player.crouching:
		_fail("You shouldn't stand up into something low over your head")
	low.free()
	_player._crouch_toggled = false
	await _frames(40)
	if _player.crouching or absf(capsule.height - _player.BODY_HEIGHT) > 0.01:
		_fail("With headroom again you should stand back up")

	# Swimming: deep water off the south coast.
	var isl: Island = main.world.island
	var sea := Vector3(40.0, 0.0, 10.0 + Island.RADIUS + 30.0)
	if isl.height_at(sea.x, sea.z) > Island.SEA_LEVEL - 4.0:
		_fail("Test spot should be deep sea (%.1f)" % isl.height_at(sea.x, sea.z))
	_player.global_position = Vector3(sea.x, Island.SEA_LEVEL - 1.4, sea.z)
	_player.velocity = Vector3.ZERO
	await _seconds(2.5)
	var feet: float = _player.global_position.y
	if not _player.swimming or absf(feet - (Island.SEA_LEVEL - _player.SWIM_FLOAT)) > 0.35:
		_fail("In deep water you should float at the surface (feet %.2f, swimming %s)" % [feet, _player.swimming])
	if _player.is_underwater():
		_fail("Floating, your eyes should be above the water")
	_player._crouch_toggled = true  # crouch dives
	await _seconds(1.2)
	if not _player.is_underwater() or _player.global_position.y > feet - 1.0:
		_fail("Crouch should dive under the water")
	await _frames(2)
	if not main._underwater.visible:
		_fail("Under the water the screen should turn blue-green")
	_player._crouch_toggled = false
	await _seconds(3.0)
	if _player.is_underwater() or main._underwater.visible:
		_fail("Let go and you should float back up")

	# The paraglider: jump in mid-air with it in the backpack.
	var inv: Inventory = _player.inventory
	if inv.count_of("paraglider") == 0:
		inv.add("paraglider", 1)
	var hill := Vector2(-6.0, 12.0)
	var ground := isl.height_at(hill.x, hill.y)
	_player.global_position = Vector3(hill.x, ground + 14.0, hill.y)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	await _frames(20)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(2)
	if not _player.gliding or not _player._glider.visible:
		_fail("Jumping in mid-air with a paraglider should open it")
	else:
		await _seconds(1.5)
		var flat := Vector2(_player.velocity.x, _player.velocity.z).length()
		if _player.velocity.y < -2.4 or flat < _player.GLIDE_SPEED - 1.5:
			_fail("Gliding should sink slowly and fly forward (down %.1f, forward %.1f m/s)" % [-_player.velocity.y, flat])
		var waited := 0.0
		while _player.gliding and waited < 12.0:
			await _seconds(0.5)
			waited += 0.5
		if _player.gliding or _player._glider.visible:
			_fail("Landing should fold the paraglider away")
	var spare_glider := inv.count_of("paraglider")
	for i in inv.size():
		var s: Variant = inv.get_slot(i)
		if s != null and s["id"] == "paraglider":
			inv.set_slot(i, null)
	if _player.can_glide():
		_fail("Without a paraglider you can't glide")
	inv.add("paraglider", maxi(1, spare_glider))

	# Sleep: refused by day, otherwise the night passes, the garden grows, the game saves.
	main.day_night.set_hour(12.0)
	main._toast_label.text = ""
	await main.sleep_till_morning()
	if absf(main.day_night.hour - 12.0) > 0.01 or not String(main._toast_label.text).contains("not tired"):
		_fail("Sleeping at noon should be refused")
	var bed: Node = main.bedroom.bed
	bed.use(_player)
	if not _player.is_on_bed() or not _player.current_prompt().contains("Sleep till morning"):
		_fail("On the bed the prompt should offer to sleep")
	var planter := Placeable.create("planter")
	main.placed_root.add_child(planter)
	planter.global_position = Vector3(-12.0, isl.height_at(-12.0, 10.0), 10.0)
	planter.set_state({"crop": "lettuce", "growth": 0.0, "water_hours": 6.0})
	var turbine := Placeable.create("wind_turbine")
	var battery := Placeable.create("battery")
	for p: Node3D in [turbine, battery]:
		main.placed_root.add_child(p)
	turbine.global_position = Vector3(-16.0, isl.height_at(-16.0, 6.0), 6.0)
	battery.global_position = Vector3(-14.0, isl.height_at(-14.0, 6.0), 6.0)
	main.day_night.set_hour(22.0)
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	await main.sleep_till_morning()
	if absf(main.day_night.hour - main.WAKE_HOUR) > 0.01:
		_fail("You should wake at 7:00 (it's %.2f)" % main.day_night.hour)
	if absf(planter.growth - 6.0 / planter.GROW_HOURS) > 0.02:
		_fail("Watered lettuce should grow for the 6 hours of water overnight (%.2f)" % planter.growth)
	if battery.charge < 5.0:
		_fail("The wind turbine should charge the battery bank overnight (%.1f)" % battery.charge)
	if not FileAccess.file_exists(TEST_SAVE) or not String(main._toast_label.text).contains("Good morning"):
		_fail("Waking up should save and say good morning")
	if _player.input_locked or main._fade.color.a > 0.01:
		_fail("After waking the screen should be clear and the controls back")
	_player.stand_up()
	for p: Node in [planter, turbine, battery]:
		p.free()

	# Controller button names and bindings.
	if Glyphs.style_for("PS5 Controller") != Glyphs.PLAYSTATION or Glyphs.style_for("DualSense Wireless Controller") != Glyphs.PLAYSTATION \
			or Glyphs.style_for("Xbox Series X Controller") != Glyphs.XBOX or Glyphs.style_for("USB Gamepad") != Glyphs.GENERIC:
		_fail("Controllers should be told apart by name")
	main.set_input_style(Glyphs.XBOX)
	if Glyphs.translate("[E]  Open      [Hold E]  Pick up") != "[X]  Open      [Hold X]  Pick up" or not main._hint_label.text.contains("RT use"):
		_fail("With an Xbox pad prompts should show its buttons (%s)" % Glyphs.translate("[E]  Open      [Hold E]  Pick up"))
	main.set_input_style(Glyphs.PLAYSTATION)
	if Glyphs.translate("[LMB]  Place      [Tab]  Boot") != "[R2]  Place      [Triangle]  Boot":
		_fail("With a PlayStation pad prompts should show its buttons")
	main.set_input_style(Glyphs.GENERIC)
	if Glyphs.translate("[E]  Use") != "[X]  Use":
		_fail("A generic pad should use the standard layout's names")
	main.set_input_style(Glyphs.KEYBOARD)
	for action in ["jump", "interact", "inventory", "throw", "move_forward", "look_left", "hotbar_next", "menu", "map", "car_throttle"]:
		if not main._has_pad_event(action):
			_fail("'%s' should have a controller binding" % action)
	_player.input_locked = true
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_LEFT_SHOULDER
	press.pressed = true
	Input.parse_input_event(press)
	await process_frame
	await process_frame
	if not Glyphs.is_pad():
		_fail("Pressing a controller button should switch prompts to the controller")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SHIFT
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	await process_frame
	if Glyphs.is_pad():
		_fail("Touching the keyboard should switch prompts back")
	_player.input_locked = false
	var yaw_before: float = _player.rotation.y
	Input.action_press("look_right", 1.0)
	await _frames(15)
	Input.action_release("look_right")
	if _player.rotation.y >= yaw_before - 0.2:
		_fail("The right stick should turn you (%.2f -> %.2f)" % [yaw_before, _player.rotation.y])

	# The backpack window with a controller: highlight, pick up, put down.
	var ui: InventoryUI = main.inventory_ui
	inv.set_slot(9, {"id": "tomato", "count": 1, "data": {}})
	inv.set_slot(10, null)
	ui.open(null, "")
	await process_frame
	ui.pad_accept()
	ui.move_cursor(Vector2.RIGHT)
	ui.pad_accept()
	var moved: Variant = inv.get_slot(10)
	if moved == null or moved["id"] != "tomato" or inv.get_slot(9) != null:
		_fail("A then right then A should move the tomato one slot along")
	ui.close()

	# The map: drawn from the island, a compass heading, the full map on M.
	var hud: MapHUD = main.map_hud
	var image := hud.map_texture.get_image()
	var deep := MapHUD.world_to_pixel(Vector2(sea.x, sea.z), image.get_width() - 1)
	var sea_pixel := image.get_pixelv(deep)
	if sea_pixel.b < sea_pixel.r + 0.1:
		_fail("Deep sea should be blue on the map (%s)" % sea_pixel)
	var home_pixel := image.get_pixelv(MapHUD.world_to_pixel(Vector2(0.0, 0.0), image.get_width() - 1))
	if absf(home_pixel.r - 0.42) > 0.02 or absf(home_pixel.g - 0.36) > 0.02:
		_fail("The house should be marked on the map")
	_player.rotation.y = 0.0
	if absf(hud.heading()) > 0.01:
		_fail("Facing -Z should read north on the compass (%.2f)" % hud.heading())
	_player.rotation.y = -PI / 2.0
	if absf(hud.heading() - PI / 2.0) > 0.01:
		_fail("Facing +X should read east (%.2f)" % hud.heading())
	var names := []
	for m: Array in main.map_markers():
		names.append(m[0])
	for wanted in ["Home", "Town", "Fuel", "Market", "Car"]:
		if not names.has(wanted):
			_fail("The map should mark %s" % wanted)
	main.toggle_map()
	if not hud.is_full_map_open() or not _player.input_locked:
		_fail("M should open the full map")
	main.toggle_map()
	if hud.is_full_map_open() or _player.input_locked:
		_fail("M again should close it")
	main.day_night.set_hour(17.0)


## H: everything out of place floats home (the book off the car seat and the
## duck in your hands too); pocketed things stay in the pocket.
func _check_dream_tidy() -> void:
	var main: Node = _main
	_player.stand_up()
	_player.input_locked = false
	var mug: Pickable = main.get_node("Bedroom/Mug")
	var pad: Pickable = main.find_child("Gamepad", true, false)
	var duck: Pickable = main.find_child("RubberDuck", true, false)
	var book: Pickable = main.get_node("Bedroom/Book")
	var can: Pickable = main.find_child("Jerrycan", true, false)
	var remote: Pickable = main.find_child("TVRemote", true, false)
	for item: Pickable in [mug, pad, can]:
		item.freeze = false
		item.global_position = Vector3(randf_range(-3.0, 3.0), 0.4, randf_range(-3.0, 3.0))
	main.car.store(book)
	_player.global_position = Vector3(0, 0.05, 3.0)
	if remote:
		_player.inventory.clear()
		_player.pocket(remote)
	_player.pick_up(duck)
	await _frames(20)
	var count: int = await main.dream_tidy.run()
	for item: Pickable in [mug, pad, duck, book, can]:
		if not item.is_home():
			_fail("%s should have floated home (%.2f m away)" % [item.name, item.global_position.distance_to(item.home_transform.origin)])
		if item.collision_layer == 0:
			_fail("%s should be solid again once it's home" % item.name)
	if count < 5:
		_fail("At least 5 things should have flown home (%d)" % count)
	if main.car.cargo.has(book) or book.get_parent() == main.car:
		_fail("The book should be off the car seat")
	if _player.held != null:
		_fail("You should let go of the duck so it can fly home")
	if remote and not Inventory.is_stashed(remote):
		_fail("The pocketed remote should stay in your pocket")
	if not String(main._toast_label.text).contains("dream") or main.find_child("DreamHaze", true, false).visible:
		_fail("Afterwards the haze should lift with a 'like a dream' message")
	await main.dream_tidy.run()
	if not String(main._toast_label.text).contains("already"):
		_fail("With nothing out of place it should say so")
	if remote:
		_player.inventory.clear()
		Inventory.unstash(remote, remote.home_transform.origin)
		remote.return_home(0.0)


## Crawling (through the hollow log), sprint-sliding, vaulting the fence,
## climbing onto a ledge, the garage ladder up and down, leaning, head bob and
## the landing dip, and which surface each footstep lands on.
func _check_more_moves() -> void:
	var main: Node = _main
	_player.stand_up()
	_player.input_locked = false
	_player._crouch_toggled = false
	_player._crawl_toggled = false
	var isl: Island = main.world.island

	# Stand -> crouch -> crawl -> stand.
	_player.global_position = Vector3(0, 0.05, 2.5)
	_player.velocity = Vector3.ZERO
	await _frames(10)
	var capsule := _player._body_shape.shape as CapsuleShape3D
	_player.cycle_stance()
	await _frames(30)
	if not _player.crouching or _player.crawling:
		_fail("C once should crouch")
	_player.cycle_stance()
	await _frames(40)
	if not _player.crawling or absf(capsule.height - _player.CRAWL_HEIGHT) > 0.01 or absf(_player.head.position.y - _player.CRAWL_EYE) > 0.05:
		_fail("C twice should crawl (body %.2f, eyes %.2f)" % [capsule.height, _player.head.position.y])
	_player.cycle_stance()
	await _frames(40)
	if _player.crouching or _player.crawling or absf(capsule.height - _player.BODY_HEIGHT) > 0.01:
		_fail("C a third time should stand you up")

	# The hollow log: too low to crouch through, fine crawling.
	var log_body: Node3D = main.find_child("HollowLog", true, false)
	if log_body == null:
		_fail("There should be a hollow log in the yard")
		return
	var entry := log_body.global_position + Vector3(2.7, 0, 0)
	_player.global_position = Vector3(entry.x, isl.height_at(entry.x, entry.z) + 0.05, entry.z)
	_player.rotation.y = PI / 2.0  # facing -X, into the log
	_player.head.rotation.x = 0.0
	_player.cycle_stance()
	await _frames(20)
	Input.action_press("move_forward")
	await _seconds(2.0)
	Input.action_release("move_forward")
	if _player.global_position.x < log_body.global_position.x + 1.2:
		_fail("Crouching shouldn't fit through the log (got to x %.2f)" % _player.global_position.x)
	_player.cycle_stance()
	await _frames(30)
	Input.action_press("move_forward")
	await _seconds(5.5)
	Input.action_release("move_forward")
	if _player.global_position.x > log_body.global_position.x - 1.7:
		_fail("Crawling should get you through the log (x %.2f, log ends at %.2f)" % [_player.global_position.x, log_body.global_position.x - 1.6])
	_player.cycle_stance()
	await _frames(40)
	if _player.crawling or _player.crouching:
		_fail("Out of the log you should be able to stand")

	# Sprint, then crouch: a slide.
	_player.global_position = Vector3(0.0, isl.height_at(0.0, 12.0) + 0.05, 12.0)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = -PI / 2.0  # facing +X, along the front yard
	await _frames(5)
	Input.action_press("sprint")
	Input.action_press("move_forward")
	await _seconds(1.0)
	if not _player.can_slide():
		_fail("Sprinting should let you slide (speed %.1f)" % Vector2(_player.velocity.x, _player.velocity.z).length())
	_player.cycle_stance()
	await _frames(3)
	var slide_speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	if not _player.sliding or slide_speed < _player.SPRINT_SPEED or not _player.crouching:
		_fail("Crouching mid-sprint should slide, fast and low (%.1f m/s)" % slide_speed)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _seconds(_player.SLIDE_TIME + 0.4)
	if _player.sliding or _player.crouching:
		_fail("The slide should end, and you stand back up")

	# Vault the west fence.
	var fence_x: float = HouseExterior.FENCE.position.x
	_player.global_position = Vector3(fence_x + 1.0, isl.height_at(fence_x + 1.0, 10.0) + 0.05, 10.0)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = PI / 2.0  # facing -X, the fence
	await _frames(20)
	var ledge: Dictionary = _player.find_ledge()
	if ledge.get("kind", "") != "vault":
		_fail("The fence should be vaultable (%s)" % str(ledge))
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _seconds(1.0)
	if _player.global_position.x > fence_x - 0.3 or _player.traversing:
		_fail("Space at the fence should vault over it (x %.2f)" % _player.global_position.x)

	# Climb onto a chest-high block.
	var block := StaticBody3D.new()
	block.add_child(Build.box_shape(Vector3(2.0, 1.4, 2.0)))
	main.add_child(block)
	var ground := isl.height_at(4.0, 12.0)
	block.global_position = Vector3(4.0, ground + 0.7, 12.0)
	_player.global_position = Vector3(4.0, ground + 0.05, 13.5)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0  # facing -Z, the block
	await _frames(20)
	if _player.find_ledge().get("kind", "") != "mantle":
		_fail("A 1.4 m block should be climbable (%s)" % str(_player.find_ledge()))
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _seconds(1.2)
	if absf(_player.global_position.y - (ground + 1.4)) > 0.15:
		_fail("Space at the block should climb up onto it (feet %.2f, top %.2f)" % [_player.global_position.y, ground + 1.4])
	block.free()
	await _seconds(0.8)

	# The ladder up the garage: on, up, off onto the roof; then back down.
	var ladder: Ladder = main.find_child("Ladder", true, false)
	if ladder == null:
		_fail("The garage should have a ladder")
		return
	_player.global_position = ladder.climb_point(0.05)
	await _frames(10)
	ladder.use(_player)
	if _player.climbing != ladder:
		_fail("E on the ladder should start climbing")
	Input.action_press("move_forward")
	await _seconds(2.5)
	Input.action_release("move_forward")
	await _seconds(0.8)
	var roof_y: float = ladder.top_exit().y
	if _player.climbing or absf(_player.global_position.y - roof_y) > 0.2:
		_fail("Climbing to the top should put you on the garage roof (feet %.2f, roof %.2f)" % [_player.global_position.y, roof_y])
	if _player.surface_under() != "stone":
		_fail("The garage roof should sound like stone, not '%s'" % _player.surface_under())
	ladder.use(_player)
	if _player.climbing != ladder or absf(_player.global_position.y - ladder.top_y()) > 0.05:
		_fail("Getting on the ladder from the roof should start at the top")
	Input.action_press("move_back")
	await _seconds(2.5)
	Input.action_release("move_back")
	await _seconds(0.5)
	if _player.climbing or _player.global_position.y > 0.3:
		_fail("Climbing all the way down should step you off at the bottom (feet %.2f)" % _player.global_position.y)

	# Lean: Alt + D peeks right without stepping.
	_player.global_position = Vector3(0, 0.05, 1.5)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	await _frames(20)
	var x_before: float = _player.global_position.x
	Input.action_press("lean")
	Input.action_press("move_right")
	await _seconds(0.6)
	if _player.head.position.x < 0.25 or _player.head.rotation.z > -0.08 or absf(_player.global_position.x - x_before) > 0.1:
		_fail("Alt+D should lean right (head %.2f, tilt %.2f, moved %.2f)" % [_player.head.position.x, _player.head.rotation.z, _player.global_position.x - x_before])
	Input.action_release("move_right")
	Input.action_release("lean")
	await _seconds(0.6)
	if absf(_player.head.position.x) > 0.02:
		_fail("Letting go of Alt should straighten up")

	# Head bob while walking, none with it turned off; the dip on landing.
	_player.head_bob = true
	var low := 1.0
	var high := -1.0
	Input.action_press("move_back")
	for i in 60:
		await physics_frame
		low = minf(low, _player.camera.position.y)
		high = maxf(high, _player.camera.position.y)
	if high - low < 0.02:
		_fail("Walking should bob your head (%.3f)" % (high - low))
	_player.head_bob = false
	await _seconds(0.8)
	Input.action_release("move_back")
	if _player.camera.position.length() > 0.005:
		_fail("With head bob off the view should stay steady (%.3f)" % _player.camera.position.length())
	_player.head_bob = true
	var drop := Vector3(-6.0, 0.0, 12.0)
	_player.global_position = Vector3(drop.x, isl.height_at(drop.x, drop.z) + 4.0, drop.z)
	_player.velocity = Vector3.ZERO
	var dip := 0.0
	for i in 90:
		await physics_frame
		dip = maxf(dip, _player._dip)
	if dip < 0.05:
		_fail("Landing from a height should dip your view (%.3f)" % dip)

	# What footsteps sound like where.
	var beach := Vector3.ZERO
	var shallows := Vector3.ZERO
	for k in 200:
		var z := 10.0 + Island.RADIUS - 40.0 + k * 0.5
		var h := isl.height_at(40.0, z)
		if beach == Vector3.ZERO and h > Island.SEA_LEVEL + 0.2 and h < Island.SEA_LEVEL + 1.0:
			beach = Vector3(40.0, h, z)
		if shallows == Vector3.ZERO and h < Island.SEA_LEVEL - 0.15 and h > Island.SEA_LEVEL - 0.7:
			shallows = Vector3(40.0, h, z)
	var spots := {
		"grass": Vector3(-6.0, isl.height_at(-6.0, 12.0), 12.0),
		"road": Vector3(45.0, isl.height_at(45.0, 27.5), 27.5),
		"wood": Vector3(0.0, 0.0, 0.5),
		"stone": Vector3(HouseExterior.GARAGE.position.x + 0.8, 0.0, HouseExterior.GARAGE.position.y + 1.5),
		"sand": beach,
		"water": shallows,
	}
	for surface: String in spots:
		var at: Vector3 = spots[surface]
		if at == Vector3.ZERO:
			_fail("Couldn't find a %s spot to test" % surface)
			continue
		_player.global_position = at + Vector3(0, 0.03, 0)
		_player.velocity = Vector3.ZERO
		await physics_frame
		var heard: String = _player.surface_under()
		if heard != surface:
			_fail("Footsteps at %s should sound like %s, not '%s'" % [at, surface, heard])
	for sound in ["step_grass", "step_sand", "step_road", "step_stone", "step_wood", "step_water", "step_metal"]:
		if Sfx.stream(sound) == null or Sfx.stream(sound).data.size() < 100:
			_fail("Missing footstep sound %s" % sound)
	_player.global_position = Vector3(0, 0.05, 2.0)
	_player.velocity = Vector3.ZERO
	await _frames(10)


## Your body and third person, zoom and binoculars, photo mode, fishing, goals
## and the journal, shells and gems, the post (packages, letters, new games),
## weather, sound, wildlife, townspeople and the planner with its reminders.
func _check_life() -> void:
	var main: Node = _main
	_player.stand_up()
	_player.input_locked = false
	var isl: Island = main.world.island
	var inv: Inventory = _player.inventory
	main.day_night.paused = true
	main.day_night.set_hour(12.0)
	_player.global_position = Vector3(-6.0, isl.height_at(-6.0, 12.0) + 0.05, 12.0)
	_player.velocity = Vector3.ZERO
	await _frames(10)

	# Body: a shadow in first person, seen in third.
	var look: CharacterLook = _player.body_look
	var mesh := look.find_children("*", "GeometryInstance3D", true, false)[0] as GeometryInstance3D
	if mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		_fail("In first person your body should only cast a shadow")
	_player.set_third_person(true)
	await _frames(5)
	if _player.camera.position.z < 1.5 or mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		_fail("V should put the camera behind you with your body showing (camera z %.2f)" % _player.camera.position.z)
	_player.cycle_stance()
	await _frames(40)
	if look.hips.position.y > 0.7:
		_fail("Crouching should crouch the body too (hips %.2f)" % look.hips.position.y)
	_player.cycle_stance()
	_player.cycle_stance()
	await _frames(40)
	_player.set_third_person(false)
	await _frames(3)
	if _player.camera.position.length() > 0.05:
		_fail("Back in first person the camera should be at your eyes")

	# Zoom: middle mouse 2x, binoculars 5x with their mask.
	inv.add("binoculars", 1)
	Inventory.move(inv, _slot_of(inv, "binoculars"), inv, 7)
	_player.select(7)
	Input.action_press("throw")
	await _frames(30)
	if absf(_player.camera.fov - _player.base_fov / 5.0) > 0.5 or not _player.binocular_view or not main._binocular_overlay.visible:
		_fail("Holding LMB with binoculars should zoom 5x behind the mask (fov %.1f)" % _player.camera.fov)
	Input.action_release("throw")
	_player.select(0)
	Input.action_press("zoom")
	await _frames(30)
	if absf(_player.camera.fov - _player.base_fov / 2.0) > 0.5:
		_fail("Middle mouse should zoom 2x (fov %.1f)" % _player.camera.fov)
	Input.action_release("zoom")
	await _frames(30)
	if absf(_player.camera.fov - _player.base_fov) > 0.5 or main._binocular_overlay.visible:
		_fail("Letting go should zoom back out")

	# Photo mode: pause, free camera, no HUD, take a picture.
	main.open_photo_mode()
	var photo: PhotoMode = main.photo_mode
	if not photo.active or not paused or main.hud.visible or not photo.camera.current:
		_fail("P should pause, hide the HUD and switch to the photo camera")
	var cam_before := photo.camera.global_position
	Input.action_press("move_forward")
	await _seconds(0.4)
	Input.action_release("move_forward")
	if photo.camera.global_position.distance_to(cam_before) < 0.5:
		_fail("The photo camera should fly about while the world is paused")
	var shot: String = await photo.take_photo()
	if not FileAccess.file_exists(shot) or not main.goals.is_done("photo"):
		_fail("Taking a photo should save a PNG (%s)" % shot)
	photo.close()
	if photo.active or paused or not main.hud.visible or not _player.camera.current:
		_fail("Leaving photo mode should unpause and bring the HUD back")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(shot))

	# Fishing off the south beach.
	var beach := Vector3.ZERO
	for k in 400:
		var z := 10.0 + Island.RADIUS - 40.0 + k * 0.5
		if isl.height_at(40.0, z) < Island.SEA_LEVEL + 0.4:
			beach = Vector3(40.0, isl.height_at(40.0, z - 2.0), z - 2.0)
			break
	inv.add("fishing_rod", 1)
	Inventory.move(inv, _slot_of(inv, "fishing_rod"), inv, 6)
	_player.select(6)
	_player.global_position = beach + Vector3(0, 0.05, 0)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = PI  # facing +Z, out to sea
	_player.head.rotation.x = -0.22
	await _frames(10)
	var fishing: Fishing = main.fishing
	if fishing.water_target() == null:
		_fail("From the beach, looking out to sea, there should be water to cast into")
	_player.use_equipped()
	if fishing.state != "waiting" or not fishing.bobber.visible:
		_fail("LMB with the rod at the sea should cast")
	fishing.bite()
	var fish_before := 0
	for f: String in ItemDB.FISH + ["old_boot"]:
		fish_before += inv.count_of(f)
	_player.use_equipped()
	var fish_after := 0
	for f: String in ItemDB.FISH + ["old_boot"]:
		fish_after += inv.count_of(f)
	if fish_after != fish_before + 1 or fishing.state != "idle":
		_fail("LMB when it bites should land a catch")
	_player.use_equipped()
	fishing.bite()
	fishing._timer = 0.0
	await _frames(3)
	if fishing.state != "waiting" or not String(main._toast_label.text).contains("got away"):
		_fail("Too slow and it should get away")
	fishing.stop("")
	var night_glow := false
	for k in 100:
		if Fishing.pick(false, k / 100.0) == "glowfin":
			_fail("Glowfin shouldn't bite by day")
			break
		night_glow = night_glow or Fishing.pick(true, k / 100.0) == "glowfin"
	if not night_glow:
		_fail("Glowfin should bite at night")
	_player.head.rotation.x = 0.3
	_player.use_equipped()
	if fishing.state != "idle":
		_fail("Casting at the sky shouldn't work")

	# Goals and the journal.
	var goals: Goals = main.goals
	for id in ["pocket", "sow", "tomato", "photo"]:
		if not goals.is_done(id):
			_fail("The '%s' goal should be done by now" % id)
	if not goals.is_done("fish") and fish_after > fish_before and inv.count_of("old_boot") == 0:
		_fail("Catching a fish should count")
	main.open_journal()
	if not main.journal_ui.visible or not _player.input_locked:
		_fail("J should open the journal")
	main.journal_ui.close()

	# Shells and gems.
	var shells: Collectibles = main.collectibles
	if not shells.ready_to_play or shells.spots.size() != Collectibles.TOTAL:
		_fail("There should be %d shells and gems (%d)" % [Collectibles.TOTAL, shells.spots.size()])
	else:
		for k in shells.spots.size():
			var spot: Vector3 = shells.spots[k]
			if spot.y < isl.height_at(spot.x, spot.z) - 0.05:
				_fail("Shell %d is under the ground at %s" % [k, spot])
		var first: Vector3 = shells.spots[0]
		_player.global_position = first + Vector3(0, -0.4, 0)
		_player.velocity = Vector3.ZERO
		await _frames(15)
		if not shells.taken.has(0) or shells.count() < 1 or not goals.is_done("shell"):
			_fail("Walking into a shell should pick it up")
		var shelf: Node = main.bedroom.get_node_or_null("CollectionShelf")
		if shelf == null or not String((shelf.get_node("Count") as Label3D).text).begins_with("%d / 30" % shells.count()):
			_fail("The bedroom shelf should show what you've found")
	_player.global_position = Vector3(-6.0, isl.height_at(-6.0, 12.0) + 0.05, 12.0)
	_player.velocity = Vector3.ZERO

	# The post: a morning package and a letter, read in your hand.
	var post: Post = main.post
	var box: Node = main.mailbox
	box.contents.clear()
	post.letters_sent = 0
	post.day = 0
	post.morning()
	if box.is_empty() or not String(box.get_prompt()).contains("post") or box.flag.rotation.x > 0.1:
		_fail("The morning post should leave something in the mailbox with the flag up")
	var letter_slot := _slot_of(box.contents, "letter")
	if letter_slot < 0:
		_fail("Day one's post should have a letter")
	else:
		InventoryUI.quick_move(box.contents, letter_slot, inv)
		Inventory.move(inv, _slot_of(inv, "letter"), inv, 5)
		_player.select(5)
		_player.use_equipped()
		if not main.letter_ui.visible or not main.letter_ui._title.text.contains("Welcome"):
			_fail("LMB with a letter should open it")
		main.letter_ui.close()
		if not goals.is_done("letter"):
			_fail("Reading a letter is a goal")
	# A game installed since last time arrives by post.
	var cases := get_root().get_tree().get_nodes_in_group("game_case")
	var case_node: Pickable = cases[0]
	var exe: String = case_node.exe_path
	post.known_games.erase(exe)
	post.check_games(false)
	if not post.pending.has(exe) or not Inventory.is_stashed(case_node):
		_fail("A newly found game's case should wait in the mailbox")
	var case_slot := -1
	for i in box.contents.size():
		var s: Variant = box.contents.get_slot(i)
		if s != null and s.get("node") == case_node:
			case_slot = i
	if case_slot < 0:
		_fail("The case should be in the mailbox's slots")
	else:
		InventoryUI.quick_move(box.contents, case_slot, inv)
		if post.pending.has(exe) or not goals.is_done("delivery"):
			_fail("Taking the case out should deliver it")
		for i in inv.size():
			var s: Variant = inv.get_slot(i)
			if s != null and s.get("node") == case_node:
				inv.set_slot(i, null)
		Inventory.unstash(case_node, case_node.home_transform.origin)
		case_node.global_transform = case_node.home_transform
		case_node.freeze = true

	# Weather: rain waters the garden and fills barrels; fog closes in; panels dim.
	var weather: Weather = main.weather
	var planter := Placeable.create("planter")
	var barrel := Placeable.create("rain_barrel")
	var panel := Placeable.create("solar_panel")
	for k in 3:
		var p: Node3D = [planter, barrel, panel][k]
		main.placed_root.add_child(p)
		p.global_position = Vector3(-14.0 + k * 2.0, isl.height_at(-14.0 + k * 2.0, 14.0), 14.0)
	planter.set_state({"crop": "tomato", "growth": 0.0, "water_hours": 0.0})
	barrel.set_state({"water": 0.0})
	weather.set_kind("clear", 6.0, true)
	main.item_systems.tick(1.0, 1.0)
	var clear_output: float = panel.output
	var dry_water: float = barrel.water
	weather.set_kind("rain", 3.0, true)
	if weather.rain < 0.99 or main.day_night.overcast < 0.8:
		_fail("Rain should set in")
	barrel.set_state({"water": 0.0})
	main.item_systems.tick(1.0, 1.0)
	if planter.water_hours <= 0.0 or barrel.water < dry_water * 4.0 or panel.output > clear_output * 0.75:
		_fail("Rain should water the planter (%.1f), fill the barrel faster (%.2f vs %.2f) and dim the panel (%.2f vs %.2f)" % [planter.water_hours, barrel.water, dry_water, panel.output, clear_output])
	var sounds: Dictionary = main.soundscape.targets()
	if sounds["rain"] < 0.5:
		_fail("You should hear the rain outside")
	await _frames(2)
	if not weather._rain_fx.emitting:
		_fail("Rain should fall round you outside")
	weather.set_kind("fog", 3.0, true)
	await _frames(2)
	if main._env.fog_depth_end > 100.0:
		_fail("Fog should close the view in (%.0f m)" % main._env.fog_depth_end)
	for k in 20:
		if weather.pick_next(k / 20.0) == weather.kind:
			_fail("The weather shouldn't 'change' to what it already is")
			break
	weather.set_kind("clear", 6.0, true)
	for p: Node in [planter, barrel, panel]:
		p.free()

	# Sound: birds by day, crickets at night, waves at the beach, music for the time of day.
	var scape: Soundscape = main.soundscape
	main.day_night.set_hour(12.0)
	sounds = scape.targets()
	if sounds["birds_day"] < 0.3 or sounds["crickets_night"] > 0.01:
		_fail("By day you should hear birds, not crickets (%s)" % str(sounds))
	main.day_night.set_hour(23.0)
	sounds = scape.targets()
	if sounds["birds_day"] > 0.01 or sounds["crickets_night"] < 0.2:
		_fail("At night: crickets, no birds (%s)" % str(sounds))
	_player.global_position = beach + Vector3(0, 0.05, 0)
	sounds = scape.targets()
	if sounds["waves"] < 0.5:
		_fail("Waves should be loud on the beach (%.2f)" % sounds["waves"])
	_player.global_position = Vector3(0, 0.05, 1.0)
	main.day_night.set_hour(12.0)
	sounds = scape.targets()
	if sounds["birds_day"] > 0.2:
		_fail("Indoors the birds should be muffled (%.2f)" % sounds["birds_day"])
	scape.play_next()
	if not Soundscape.TRACKS["day"].has(scape.current_track()):
		_fail("At noon the music should be a day track ('%s')" % scape.current_track())
	scape.set_music_volume(0.0)
	if not AudioServer.is_bus_mute(AudioServer.get_bus_index(Soundscape.MUSIC_BUS)):
		_fail("Music at 0 should mute the music")
	scape.set_music_volume(0.5)
	scape.stop_all()

	# Wildlife.
	var life: Wildlife = main.wildlife
	if life.birds.size() < 12 or life.gulls.size() < 3 or life.rabbits.size() < 4 or life.butterflies.size() < 4:
		_fail("There should be birds, gulls, rabbits and butterflies")
	var rabbit: Array = life.rabbits[0]
	var bunny: Node3D = rabbit[0]
	_player.global_position = bunny.global_position + Vector3(1.5, 0.3, 0)
	_player.velocity = Vector3.ZERO
	var gap_before := Vector2(bunny.global_position.x - _player.global_position.x, bunny.global_position.z - _player.global_position.z).length()
	await _seconds(1.5)
	var gap_after := Vector2(bunny.global_position.x - _player.global_position.x, bunny.global_position.z - _player.global_position.z).length()
	if gap_after < gap_before + 0.8:
		_fail("A rabbit should bolt when you get close (%.1f -> %.1f m)" % [gap_before, gap_after])
	main.day_night.set_hour(23.0)
	await _frames(3)
	if not life.fireflies.emitting or life.birds[0][0].visible:
		_fail("At night: fireflies out, birds roosting")
	main.day_night.set_hour(12.0)

	# Townspeople and the planner.
	var people: TownPeople = main.town_people
	if people.people.size() != 6:
		_fail("Six people should live in town")
	var asha: Townsperson = people.people[0]
	_player.global_position = asha.global_position + Vector3(2.0, 0.1, 0)
	_player.velocity = Vector3.ZERO
	await _frames(5)
	asha.use(_player)
	if not asha._bubble.visible or asha._bubble.text.is_empty() or not goals.is_done("talk"):
		_fail("E on a townsperson should get a line")
	var plans: Planner = main.planner
	var fake_now := {"year": 2026, "month": 12, "day": 17, "hour": 15, "minute": 0, "second": 0, "weekday": 4}
	plans.clock = func() -> Dictionary: return fake_now.duplicate()
	plans.items.clear()
	main.planner_ui.open()
	main.planner_ui._text.text = "Call mum"
	main.planner_ui._has_time.button_pressed = true
	main.planner_ui._hour.value = 15
	main.planner_ui._minute.value = 5
	main.planner_ui._alarm.button_pressed = true
	main.planner_ui._who.selected = 3  # Meera
	main.planner_ui._add()
	main.planner_ui.close()
	if plans.items.size() != 1 or plans.items[0]["time"] != "15:05" or plans.items[0]["who"] != "Meera" or not goals.is_done("planner"):
		_fail("The planner should add 'Call mum' at 15:05, brought by Meera (%s)" % str(plans.items))
	if not asha.next_line().contains("Call mum"):
		_fail("Townspeople should mention what's next in your planner ('%s')" % asha.next_line())
	var meera: Townsperson = people.people[2]
	meera.global_position = Vector3(110.0, main.world.island.height_at(110.0, Town.ROAD_Z), Town.ROAD_Z)  # open road
	_player.global_position = Vector3(126.0, main.world.island.height_at(126.0, Town.ROAD_Z) + 0.1, Town.ROAD_Z)
	_player.velocity = Vector3.ZERO
	plans.check()
	if not main._reminder_panel.visible or not main._reminder_label.text.contains("Coming up"):
		_fail("Ten minutes before, a heads-up should appear")
	if meera.state != "to_bench" or not meera.bench is GardenBench:
		_fail("At the heads-up Meera should head for a garden bench to wait (%s)" % meera.state)
	# Routes: along the road, in through the gate, round the house.
	var to_door := people.route(Vector2(130, 26), TownPeople.DOOR_POINT)
	if not to_door.has(people.gate_out) or not to_door.has(people.gate_in) or people.route_length(Vector2(130, 26), TownPeople.DOOR_POINT) < 130.0:
		_fail("From town to the front door should go along the road and through the gate (%s)" % str(to_door))
	var round_back := people.route(TownPeople.DOOR_POINT, Vector2(0, -9))
	var at := TownPeople.DOOR_POINT
	for point in round_back:
		if people._crosses(at, point, TownPeople.HOUSE_BLOCK):
			_fail("Routes in the yard should go round the house, not through it (%s)" % str(round_back))
		at = point
	fake_now["minute"] = 4
	fake_now["second"] = 40
	plans.check()
	if meera.state != "fetch":
		_fail("Twenty seconds before, Meera should set off (state %s)" % meera.state)
	var shouted := false
	for k in 40:
		await _seconds(0.25)
		shouted = shouted or meera._bubble.text.begins_with("Hey")
		if meera.state == "stay":
			break
	var told_gap := Vector2(meera.global_position.x - _player.global_position.x, meera.global_position.z - _player.global_position.z).length()
	if not shouted or meera.state != "stay" or not meera._bubble.text.contains("Call mum") or told_gap > Townsperson.TALK_RANGE + 0.5:
		_fail("Meera should call out, then come up and tell you (shouted %s, %s, %.1f m, '%s')" % [shouted, meera.state, told_gap, meera._bubble.text])
	_player.global_position += Vector3(10.0, 0, 0)  # walk off
	for k in 40:
		await _seconds(0.25)
		if meera._bubble.text.begins_with("Don't forget"):
			break
	var gap := Vector2(meera.global_position.x - _player.global_position.x, meera.global_position.z - _player.global_position.z).length()
	if not meera._bubble.text.begins_with("Don't forget") or gap > Townsperson.TALK_RANGE + 0.5:
		_fail("Walk off and Meera should follow and say it again (%.1f m, you at %s, '%s')" % [gap, str(_player.global_position), meera._bubble.text])
	meera.use(_player)
	if meera.state != "return":
		_fail("Saying thanks should send Meera back to town")
	fake_now["minute"] = 5
	plans.check()
	if not main.is_alarm_ringing() or not main._reminder_label.text.contains("ALARM"):
		_fail("At 15:05 the alarm should ring")
	main.dismiss_alarm(5)
	if main.is_alarm_ringing() or plans.items[0]["snooze"] != "15:10":
		_fail("Snoozing should stop it and ring again at 15:10 (%s)" % plans.items[0]["snooze"])
	fake_now["minute"] = 10
	plans.check()
	if not main.is_alarm_ringing():
		_fail("The snoozed alarm should ring again")
	main.dismiss_alarm()
	plans.set_done(int(plans.items[0]["id"]), true)
	fake_now["minute"] = 11
	plans.check()
	if main.is_alarm_ringing() or not plans.next_up().is_empty():
		_fail("Done items shouldn't ring or be next")
	var reread := Planner.new()
	reread.path = TEST_PLANNER
	reread.load_file()
	if reread.items.size() != 1 or reread.items[0]["text"] != "Call mum":
		_fail("The planner should be saved to its own file")
	reread.free()
	# At night, indoors: Ravi (who'd be home by now) comes and knocks.
	main.day_night.set_hour(23.0)
	await _frames(3)
	var ravi: Townsperson = people.people[1]
	if ravi.visible:
		_fail("Ravi goes home at night")
	ravi.global_position = Vector3(HouseExterior.GATE_X - 4.0, 0.0, 24.0)
	plans.items.clear()
	plans.add("Feed the cat", "15:30", "once", false, "Ravi")
	_player.global_position = Vector3(0, 0.05, 2.0)
	_player.velocity = Vector3.ZERO
	await _frames(3)
	fake_now["minute"] = 29
	fake_now["second"] = 50
	plans.check()
	await _frames(3)
	if ravi.state != "fetch" or not ravi.visible:
		_fail("Ravi should come out at night to bring a reminder (%s, visible %s)" % [ravi.state, ravi.visible])
	for k in 60:
		await _seconds(0.25)
		if ravi.state == "knock":
			break
	if ravi.state != "knock" or not ravi._bubble.text.begins_with("Knock knock") \
			or Vector2(ravi.global_position.x, ravi.global_position.z).distance_to(TownPeople.DOOR_POINT) > 0.8:
		_fail("You're indoors: Ravi should knock at the front door (%s, '%s')" % [ravi.state, ravi._bubble.text])
	_player.global_position = Vector3(HouseExterior.FRONT_DOOR_X + 2.5, 0.05, HouseExterior.GAME_Z1 + 3.5)  # step out
	for k in 30:
		await _seconds(0.25)
		if ravi.state == "stay":
			break
	if ravi.state != "stay" or not ravi._bubble.text.contains("Feed the cat"):
		_fail("Step outside and Ravi should come over and tell you (%s, '%s')" % [ravi.state, ravi._bubble.text])
	ravi.use(_player)
	main.day_night.set_hour(12.0)

	# Waiting in the garden: at the heads-up Tom sits on a bench by the path
	# with a book or tea, waves when you come out, then gets up when it's time.
	var benches := get_nodes_in_group("bench").filter(func(b: Node) -> bool: return b is GardenBench)
	if benches.size() != 2:
		_fail("There should be two garden benches by the path (%d)" % benches.size())
	for b: Node3D in benches:
		if not HouseExterior.FENCE.has_point(Vector2(b.global_position.x, b.global_position.z)) \
				or Vector2(b.global_position.x, b.global_position.z).distance_to(TownPeople.DOOR_POINT) > 6.0:
			_fail("Garden benches should be in the yard, near the front door")
	var tom: Townsperson = people.people[3]
	tom.global_position = Vector3(HouseExterior.GATE_X + 1.0, 0.0, 16.0)
	plans.items.clear()
	var water := plans.add("Water the plants", "16:10", "once", false, "Tom")
	_player.global_position = Vector3(0, 0.05, 2.0)  # indoors
	_player.velocity = Vector3.ZERO
	fake_now["hour"] = 16
	fake_now["minute"] = 0
	fake_now["second"] = 30
	plans.check()
	if tom.state != "to_bench":
		_fail("At the heads-up Tom should go and wait in the garden (%s)" % tom.state)
	for k in 48:
		await _seconds(0.25)
		if tom.state == "bench":
			break
	var seat: Vector2 = tom.seat_point() if tom.bench else Vector2.INF
	if tom.state != "bench" or not tom.bench is GardenBench or Vector2(tom.global_position.x, tom.global_position.z).distance_to(seat) > 0.2 \
			or not tom.look.held in ["book", "cup"]:
		_fail("Tom should be sitting on a garden bench with a book or tea (%s, %s)" % [tom.state, tom.look.held])
	if people.free_bench() == tom.bench or people.free_bench() == null:
		_fail("The other bench is still free, Tom's isn't")
	_player.global_position = Vector3(HouseExterior.FRONT_DOOR_X + 1.0, 0.05, HouseExterior.GAME_Z1 + 1.6)  # step outside
	await _frames(4)
	if not tom._bubble.text.contains("here for your 16:10"):
		_fail("Tom should wave and say hi when you come outside ('%s')" % tom._bubble.text)
	tom.use(_player)
	if not tom._bubble.text.contains("come and get you") or tom.state != "bench":
		_fail("Chatting to Tom on the bench: he's waiting for your 16:10 ('%s')" % tom._bubble.text)
	_player.global_position = Vector3(0, 0.05, 2.0)  # back indoors
	fake_now["minute"] = 9
	fake_now["second"] = 45
	plans.check()
	if tom.state != "fetch" or tom.look.held != "" or water["sent_on"].is_empty():
		_fail("When it's nearly time Tom should get up and come (%s, holding '%s')" % [tom.state, tom.look.held])
	for k in 32:
		await _seconds(0.25)
		if tom.state == "knock":
			break
	if tom.state != "knock":
		_fail("From the bench Tom should reach the front door in seconds (%s)" % tom.state)
	tom.use(_player)
	plans.clock = func() -> Dictionary: return Time.get_datetime_dict_from_system()
	plans.items.clear()
	plans.save()
	_player.global_position = Vector3(0, 0.05, 2.0)
	_player.velocity = Vector3.ZERO
	main.day_night.set_hour(17.0)
	await _frames(5)


## Windows: the tray menu, notifications for reminders and alarms (with
## Snooze/Dismiss links that come back through the commands file), closing
## the window (ask, hide to the tray, keep reminding), one copy at a time,
## and the registry scripts for links, the app identity and start-up.
func _check_desktop() -> void:
	var main: Node = _main
	var plans: Planner = main.planner
	var tray: Tray = main.tray
	if tray.menu == null or tray.menu.get_item_index(Tray.QUIT) < 0 or tray.menu.get_item_index(Tray.SNOOZE) < 0:
		_fail("The tray menu should have Open, Snooze, Dismiss, Quit...")
	if main.settings.close_action != "ask" or not main.settings.notifications or not main.settings.start_with_windows:
		_fail("By default: ask on close, notifications on, start with Windows")
	if not main._menu_controls.has("close_action") or not main._menu_controls.has("start_with_windows"):
		_fail("Settings should have the closing and start-with-Windows options")
	var decoded := Marshalls.base64_to_raw(Notifier.encode("héllo 'x'")).get_string_from_utf16()
	if decoded != "héllo 'x'":
		_fail("PowerShell -EncodedCommand text should round-trip (%s)" % decoded)

	# Reminders and alarms as Windows notifications.
	var fake_now := {"year": 2026, "month": 12, "day": 18, "hour": 9, "minute": 20, "second": 30, "weekday": 5}
	plans.clock = func() -> Dictionary: return fake_now.duplicate()
	plans.items.clear()
	var item := plans.add("Stretch <now> & \"drink\" water", "09:30", "once", true)
	var id := int(item["id"])
	_toasts.clear()
	plans.check()
	var heads_up: Array = _toasts.back() if not _toasts.is_empty() else ["", ""]
	if not str(heads_up[1]).contains("Coming up") or not str(heads_up[1]).contains("Stretch &lt;now&gt; &amp; &quot;drink&quot;") \
			or not str(heads_up[0]).contains("CreateToastNotifier") or not str(heads_up[0]).contains("$t.Tag = 'plan%d'" % id):
		_fail("The heads-up should be a Windows notification, text escaped (%s)" % str(heads_up))
	fake_now["minute"] = 30
	fake_now["second"] = 0
	plans.check()
	var alarm_xml := str(_toasts.back()[1])
	if not main.is_alarm_ringing() or not alarm_xml.contains('scenario="reminder"') or not alarm_xml.contains("gameroom:snooze?id=%d" % id) \
			or not alarm_xml.contains("gameroom:dismiss?id=%d" % id):
		_fail("An alarm should be a notification that stays, with Snooze and Dismiss (%s)" % alarm_xml)
	tray.refresh()
	if tray.menu.is_item_disabled(tray.menu.get_item_index(Tray.SNOOZE)):
		_fail("Snooze should be on in the tray menu while the alarm rings")
	# Snooze pressed on the notification: Windows opens the link, the handler leaves it in commands.txt.
	_toasts.clear()
	main.desktop.send("gameroom:snooze?id=%d/" % id)
	main.desktop.read_commands()
	if main.is_alarm_ringing() or plans.items[0]["snooze"] != "09:35" \
			or not _toasts.any(func(t: Array) -> bool: return str(t[0]).contains("History.Remove('plan%d'" % id)):
		_fail("Snooze on the notification should snooze the alarm and take the notification down")
	fake_now["minute"] = 35
	plans.check()
	main.desktop.send("gameroom:dismiss?id=999")
	main.desktop.read_commands()
	if not main.is_alarm_ringing():
		_fail("Dismiss for another item shouldn't stop this alarm")
	main.desktop.send("gameroom:dismiss?id=%d" % id)
	main.desktop.read_commands()
	if main.is_alarm_ringing() or FileAccess.file_exists(main.desktop.commands_path()):
		_fail("Dismiss on the notification should stop the alarm (and the commands file is used up)")
	main.tray.handle(Tray.NOTIFICATIONS)
	var before := _toasts.size()
	main.notifier.notify("x", "y")
	if main.settings.notifications or main.notifier.enabled or _toasts.size() != before:
		_fail("Turning notifications off in the tray should stop them")
	main.tray.handle(Tray.NOTIFICATIONS)

	# Closing the window: asked, hide to the tray (remembered), reminders keep coming.
	main.request_close()
	if not main.close_dialog.visible or main.in_tray:
		_fail("Closing the window should ask first")
	main.close_dialog.remember.button_pressed = true
	main.close_dialog.pick("tray")
	if not main.in_tray or not paused or main.settings.close_action != "tray" or RenderingServer.render_loop_enabled:
		_fail("Hide to tray: paused, nothing drawn, choice remembered (%s, %s)" % [main.in_tray, main.settings.close_action])
	if not _toasts.any(func(t: Array) -> bool: return str(t[1]).contains("in the tray")):
		_fail("The first time it goes to the tray it should say reminders keep coming")
	plans.items.clear()
	plans.add("Call Dad", "09:45", "once", false)
	_toasts.clear()
	await _seconds(1.3)  # the planner ticks once a second, even paused in the tray
	if not _toasts.any(func(t: Array) -> bool: return str(t[1]).contains("Call Dad")):
		_fail("Reminders should still come while the game is in the tray")
	main.request_close()  # remembered: straight to the tray, no question
	if main.close_dialog.visible:
		_fail("With 'hide to tray' remembered it shouldn't ask again")
	main.desktop.send("gameroom:open")  # clicking a notification, or opening the game again
	await _seconds(1.2)
	if main.in_tray or paused:
		_fail("Opening from a notification should bring the game back, unpaused")

	# One copy at a time: a fresh heartbeat from another copy means hand over.
	var other := DesktopLink.new(TEST_DESKTOP)
	if other.other_copy_running():
		_fail("Our own heartbeat isn't another copy")
	var beat := FileAccess.open(other.heartbeat_path(), FileAccess.WRITE)
	beat.store_string(JSON.stringify({"pid": OS.get_process_id() + 1, "beat": Time.get_unix_time_from_system()}))
	beat.close()
	if not other.other_copy_running():
		_fail("A fresh heartbeat from another process means a copy is running")
	beat = FileAccess.open(other.heartbeat_path(), FileAccess.WRITE)
	beat.store_string(JSON.stringify({"pid": OS.get_process_id() + 1, "beat": Time.get_unix_time_from_system() - 30.0}))
	beat.close()
	if other.other_copy_running():
		_fail("A stale heartbeat (crashed copy) shouldn't block starting")
	other.free()
	main.desktop.write_heartbeat()

	# The Windows side, as scripts.
	if DesktopLink.parse("gameroom:snooze?id=12") != ["snooze", 12] or DesktopLink.parse("gameroom:open/".trim_suffix("/")) != ["open", -1]:
		_fail("gameroom: links should parse")
	var on := DesktopLink.autostart_script(true, "C:/Games/Bob's Room/GameRoomLauncher.exe")
	if not on.contains("CurrentVersion\\Run") or not on.contains("'\"C:\\Games\\Bob''s Room\\GameRoomLauncher.exe\" -- --tray'"):
		_fail("Start with Windows should add a Run entry that opens it in the tray (%s)" % on)
	if not DesktopLink.autostart_script(false, "x").contains("Remove-ItemProperty"):
		_fail("Turning start with Windows off should remove the Run entry")
	var links := DesktopLink.register_script("C:/Users/k/AppData/gameroom_link.vbs", "C:/Users/k/AppData/tray_icon.png")
	if not links.contains("URL Protocol") or not links.contains('wscript.exe "C:\\Users\\k\\AppData\\gameroom_link.vbs" "%1"') \
			or not links.contains("AppUserModelId\\" + Notifier.APP_ID) or not links.contains("DisplayName' -Value 'Game Room'"):
		_fail("The registry script should set up gameroom: links and the Game Room identity (%s)" % links)
	if not DesktopLink.link_handler_vbs().contains("commands.txt") or not DesktopLink.show_window_script(1234, 0).contains("ShowWindow([System.IntPtr]1234, 0)"):
		_fail("The link handler and the window-hiding script should be right")
	var reread := LauncherSettings.new(main.settings.path)
	reread.load_settings()
	if reread.close_action != "tray" or not reread.notifications or not reread.start_with_windows:
		_fail("The closing choice and switches should be saved")
	main.settings.close_action = "ask"
	main.settings.save_settings()
	plans.clock = func() -> Dictionary: return Time.get_datetime_dict_from_system()
	plans.items.clear()
	plans.save()


## Synvy sits on her own bench by the front door (not one messengers use),
## with her tablet; E on her opens the Synvy window on the sign-in page, and
## the planner's Synvy items are hers to manage.
func _check_synvy() -> void:
	var main: Node = _main
	var synvy: SynvyHelper = main.synvy_helper
	var bench: Node3D = synvy.bench
	if bench == null or bench.name != "SynvyBench" or bench.is_in_group("bench"):
		_fail("Synvy should have her own bench, kept out of the messengers' benches")
	var seat := bench.global_transform * Vector3(0, 0, -0.04)
	if Vector2(synvy.global_position.x, synvy.global_position.z).distance_to(Vector2(seat.x, seat.z)) > 0.05 \
			or synvy.look.held != "tablet" or Vector2(bench.global_position.x, bench.global_position.z).distance_to(TownPeople.DOOR_POINT) > 4.0:
		_fail("Synvy should sit on her bench by the front door with her tablet")
	if main.town_people.free_bench() == bench:
		_fail("Messengers must never pick Synvy's bench")
	if not String(synvy.get_prompt()).contains("sign in") or main.synvy.signed_in():
		_fail("Signed out, Synvy offers to sign you in ('%s')" % synvy.get_prompt())
	synvy._greet_cool = 0.0  # she may have said hello already, earlier in the run
	_player.global_position = Vector3(bench.global_position.x, 0.05, bench.global_position.z + 2.5)
	await _frames(3)
	if not synvy._bubble.visible or not synvy._bubble.text.contains("I'm Synvy"):
		_fail("Synvy should say hello when you come past ('%s')" % synvy._bubble.text)
	synvy.use(_player)
	var window: SynvyUI = main.synvy_ui
	if not window.visible or not window.login_page.visible or window.main_page.visible or not _player.input_locked:
		_fail("E on Synvy should open her window on the sign-in page")
	window._set_mode(true)
	if not window.name_row.visible or window.go_button.text != "Create account":
		_fail("Create an account should ask for your name too")
	window.id_field.text = ""
	window.submit()
	if not window.status.text.contains("Fill in"):
		_fail("Signing in with nothing filled in should say what's missing")
	window.close()
	if window.visible or _player.input_locked:
		_fail("The Synvy window should close")
	synvy.announce("New task! @alex assigned you: \"Fix the bike\"")
	if not synvy._bubble.text.contains("Fix the bike"):
		_fail("Synvy should call out a task someone gave you")


## Build mode: things snap to the grid on the ground, onto walls and onto the
## car's roof rack (riding along); building pieces snap to the 2 m grid, cost
## materials and give them back; then the title screen and the pause screen.
func _check_building() -> void:
	var main: Node = _main
	_player.stand_up()
	_player.input_locked = false
	var isl: Island = main.world.island
	var inv: Inventory = _player.inventory
	var bm: BuildMode = main.build_mode
	inv.clear()
	inv.add("potted_plant", 2)
	inv.add("wall_lamp", 1)
	inv.add("poster", 1)
	inv.add("planks", 30)
	inv.add("glass", 6)
	_player.select(0)

	# Place tab: a potted plant on the lawn, on the 0.25 m grid.
	var spot := Vector3(-8.3, 0.0, 12.1)
	_player.global_position = Vector3(spot.x, isl.height_at(spot.x, spot.z) + 0.05, spot.z)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	_player.head.rotation.x = -0.9
	bm.set_active(true)
	bm.tab = "place"
	bm.index = bm.entries().find("potted_plant")
	await _frames(10)
	if not bm.active or not main.build_bar.visible or main.inventory_ui.get_node("Hotbar").visible:
		_fail("B should open build mode, its bar in place of the hotbar")
	if bm.current_id() != "potted_plant" or bm.ghost == null or not bm.valid or not bm.grid.visible:
		_fail("Build mode should preview the plant with a grid (%s, valid %s: %s)" % [bm.current_id(), bm.valid, bm.reason])
	var t := bm.target.origin
	if absf(fmod(absf(t.x), 0.25)) > 0.001 and absf(fmod(absf(t.x), 0.25) - 0.25) > 0.001:
		_fail("Things should snap to the 0.25 m grid (x %.3f)" % t.x)
	var plant: Node = bm.place()
	if plant == null or inv.count_of("potted_plant") != 1:
		_fail("LMB should place the plant from your backpack")
	await _frames(3)
	bm.turn()
	await _frames(3)
	var turned := bm.target.basis.get_euler().y
	if absf(angle_difference(turned, plant.global_rotation.y)) < 0.5:
		_fail("R should turn the next one a quarter turn")

	# A lamp on the garage's outside wall.
	var g := HouseExterior.GARAGE
	var wall_x := g.end.x
	_player.global_position = Vector3(wall_x + 2.0, 0.05, g.get_center().y - 0.3)
	_player.rotation.y = -PI / 2.0 + PI  # facing -X, the wall
	_player.rotation.y = PI / 2.0
	_player.head.rotation.x = 0.0
	bm.index = bm.entries().find("wall_lamp")
	await _frames(10)
	if bm.current_id() != "wall_lamp" or not bm.valid:
		_fail("A wall lamp should go on the garage wall (%s)" % bm.reason)
	var lamp: Node = bm.place()
	if lamp == null or absf(lamp.global_position.x - wall_x) > 0.05 or absf(angle_difference(lamp.global_rotation.y, PI / 2.0)) > 0.05:
		_fail("The lamp should sit flat on the wall, facing out (%s)" % (lamp.global_transform if lamp else "none"))
	# Posters don't go on the floor.
	bm.index = bm.entries().find("poster")
	_player.head.rotation.x = -1.0
	await _frames(10)
	if bm.valid or not bm.reason.contains("wall"):
		_fail("A poster on the ground should be refused ('%s')" % bm.reason)

	# The car's roof rack: things ride along.
	var car: Car = main.car
	car.global_position = Vector3(5.0, isl.height_at(5.0, 14.0) + 0.6, 14.0)
	car.rotation = Vector3.ZERO
	car.linear_velocity = Vector3.ZERO
	await _seconds(1.0)
	inv.add("potted_plant", 1)
	bm.index = bm.entries().find("potted_plant")
	var roof := car.global_transform * Vector3(0, 0.77, -0.45)
	_player.global_position = Vector3(roof.x + 2.6, isl.height_at(roof.x + 2.6, roof.z) + 0.05, roof.z)
	_player.rotation.y = PI / 2.0  # facing -X, the car
	await _frames(3)
	var drop: float = _player.head.global_position.y - roof.y
	_player.head.rotation.x = -atan2(drop, 2.6)
	await _frames(10)
	var rack_ok := bm.valid and bm.target_parent == car
	var on_car: Node = bm.place() if rack_ok else null
	if on_car == null or on_car.get_parent() != car:
		_fail("Things put on the car's roof should go on its rack (%s, parent %s)" % [bm.reason, bm.target_parent])
	else:
		var offset: Vector3 = car.to_local(on_car.global_position)
		car.global_position += Vector3(6.0, 0.5, 0)
		await _seconds(1.0)
		if car.to_local(on_car.global_position).distance_to(offset) > 0.01:
			_fail("A plant on the rack should ride along with the car")

	# Build tab: a floor, a wall on its edge, a duplicate refused, take-down refunds.
	bm.tab = "build"
	bm.material_kind = "wood"
	var site := Vector2(-11.0, 15.0)
	_player.global_position = Vector3(site.x, isl.height_at(site.x, site.y) + 0.05, site.y + 2.5)
	_player.rotation.y = 0.0
	_player.head.rotation.x = -0.75
	bm.index = Structure.SHAPES.find("floor")
	await _frames(10)
	if bm.current_id() != "s_floor_wood" or not bm.valid:
		_fail("Should be able to build a wooden floor (%s)" % bm.reason)
	var floor_spot := bm.target.origin
	if absf(fposmod(floor_spot.x, 2.0) - 1.0) > 0.001 or absf(fposmod(floor_spot.z, 2.0) - 1.0) > 0.001:
		_fail("Floors should sit in 2 m cells (%s)" % floor_spot)
	var planks_before := inv.count_of("planks")
	var floor_piece: Node = bm.place()
	if floor_piece == null or inv.count_of("planks") != planks_before - 4:
		_fail("A floor should cost 4 planks")
	await _frames(5)
	if bm.valid or not bm.reason.contains("already"):
		_fail("Building the same floor twice should be refused ('%s')" % bm.reason)
	bm.index = Structure.SHAPES.find("wall")
	await _frames(10)
	if not bm.valid:
		_fail("A wall should fit on the floor's edge (%s)" % bm.reason)
	else:
		var wall_spot := bm.target.origin
		var on_edge := absf(fposmod(wall_spot.x, 2.0)) < 0.001 or absf(fposmod(wall_spot.z, 2.0)) < 0.001
		if not on_edge or wall_spot.y < floor_spot.y + Structure.FLOOR_THICK - 0.06:
			_fail("Walls should stand on cell edges, on top of the floor (%s vs floor %s)" % [wall_spot, floor_spot])
		bm.place()
	bm.index = Structure.SHAPES.find("window")
	await _frames(5)
	var glass_before := inv.count_of("glass")
	if bm.valid and bm.place() and inv.count_of("glass") != glass_before - 2:
		_fail("A window should use 2 glass")
	inv.clear()
	await _frames(5)
	bm.index = Structure.SHAPES.find("floor")
	await _frames(5)
	if bm.valid or not bm.reason.contains("materials"):
		_fail("Without planks you shouldn't be able to build ('%s')" % bm.reason)
	_player.pick_up_placed(floor_piece)
	await _frames(2)
	if inv.count_of("planks") != 4 or is_instance_valid(floor_piece):
		_fail("Taking a floor down should give its 4 planks back")
	bm.set_active(false)
	await _frames(3)
	if bm.active or main.build_bar.visible or not main.inventory_ui.get_node("Hotbar").visible:
		_fail("Leaving build mode should bring the hotbar back")
	if main.build_bar == null or Structure.cost_of("s_stairs_stone")[0] != ["stone", 6]:
		_fail("Stone stairs should cost 6 stone blocks")
	var stairs := Placeable.create("s_stairs_wood")
	main.placed_root.add_child(stairs)
	stairs.global_position = Vector3(8.0, isl.height_at(8.0, 9.0), 9.0)
	await _frames(3)
	_player.global_position = stairs.global_position + Vector3(0, 0.1, 2.6)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	Input.action_press("move_forward")
	var highest := -99.0
	for i in 150:
		await physics_frame
		highest = maxf(highest, _player.global_position.y)
	Input.action_release("move_forward")
	if highest < stairs.global_position.y + 2.2:
		_fail("You should be able to walk up the stairs (%.2f m up)" % (highest - stairs.global_position.y))
	stairs.free()

	# The pause screen and its pages; the world stops while it's up.
	_player.global_position = Vector3(0, 0.05, 2.0)
	_player.velocity = Vector3.ZERO
	await _frames(5)
	main._open_menu()
	if not paused or not main._pause_page.visible or main._menu.visible:
		_fail("Esc should show the pause screen with the world paused")
	main.open_settings()
	if main._pause_page.visible or not main._menu.visible:
		_fail("Settings should open from the pause screen")
	await _press_escape()
	if not main._pause_page.visible or not main.is_menu_open():
		_fail("Esc in settings should go back to the pause screen")
	main._show_controls_page()
	if not main._controls_label.text.contains("BUILDING"):
		_fail("The controls page should list the controls")
	await _press_escape()
	await _press_escape()
	if main.is_menu_open() or paused:
		_fail("Esc on the pause screen should resume")

	# The title screen.
	var title: MainMenu = main.main_menu
	title.open()
	if not title.is_open() or not paused or main.hud.visible:
		_fail("The main menu should cover the paused game")
	title.start()
	if title.is_open() or paused or not main.hud.visible or _player.input_locked:
		_fail("Continue should go into the game")
	title.open()
	main.open_settings_from_main_menu()
	if title.visible or not main._menu.visible:
		_fail("Settings from the title screen should open settings")
	main._settings_back()
	if not title.visible or main.is_menu_open():
		_fail("Back from settings should return to the title screen")
	title.start()
	if is_instance_valid(plant):
		plant.queue_free()
	if is_instance_valid(lamp):
		lamp.queue_free()
	if on_car and is_instance_valid(on_car):
		on_car.queue_free()
	for node in main.placed_root.get_children():
		if str(node.get("item_id")).begins_with("s_"):
			node.queue_free()
	await _frames(3)


## Save and load: change the house, save, build a fresh launcher from the save
## and check it all came back; a broken save is ignored; Start over deletes it.
func _check_save_load() -> void:
	var main: Node = _main
	var car: Car = main.car
	main.day_night.paused = true
	main.day_night.set_hour(21.25)
	main.game_room.door.use(_player)
	main.game_room.front_door.use(_player)
	var drawer: Node = main.get_node("Bedroom/Dresser/Drawer1")
	if not drawer.is_open:
		drawer.use(_player)
	if main.game_room.light_switch.is_on:
		main.game_room.light_switch.use(_player)
	if main.tv.is_on:
		main.tv.use(_player)
	if not main.bedroom.radio.is_on:
		main.bedroom.radio.use(_player)
	var mug: Pickable = main.get_node("Bedroom/Mug")
	mug.global_position = Vector3(1.0, 0.6, 1.5)
	var can: Pickable = main.find_child("Jerrycan", true, false)
	can.litres = 4.0
	await _seconds(1.2)
	car.global_transform = Transform3D(Basis(Vector3.UP, 0.7), Vector3(30.0, main.world.island.height_at(30.0, 26.0) + 0.5, 26.0))
	car.linear_velocity = Vector3.ZERO
	car.fuel = 12.5
	if not car.headlights_on:
		car.toggle_headlights()
	var book: Pickable = main.get_node("Bedroom/Book")
	car.store(book)
	await _seconds(1.0)
	# The backpack, something put down, the boot and a dent.
	_player.inventory.clear()
	_player.inventory.set_slot(2, {"id": "tomato", "count": 5, "data": {}})
	var pad: Pickable = main.find_child("Gamepad", true, false)
	_player.inventory.add_object(pad, 4)
	var saved_planter := Placeable.create("planter")
	main.placed_root.add_child(saved_planter)
	saved_planter.global_position = Vector3(-8.0, main.world.island.height_at(-8.0, 13.0), 13.0)
	saved_planter.set_state({"crop": "lettuce", "growth": 0.5, "water_hours": 2.0})
	car.condition = 0.4
	car.boot.clear()
	car.boot.add("repair_kit", 2)
	_player.select(2)
	main.weather.set_kind("windy", 5.0, true)
	main.collectibles.collect(5)
	main.post.day = 4
	var saved_wall := Placeable.create("s_wall_stone")
	main.placed_root.add_child(saved_wall)
	saved_wall.global_position = Vector3(-14.0, main.world.island.height_at(-14.0, 18.0), 18.0)
	var rack_plant := Placeable.create("potted_plant")
	car.add_child(rack_plant)
	rack_plant.position = Vector3(0.25, 0.77, -0.5)
	car.add_collision_exception_with(rack_plant)
	car.enter(_player)
	var car_at := car.global_position
	var mug_at := mug.global_position
	if not main.save_now() or not FileAccess.file_exists(TEST_SAVE):
		_fail("Saving should write the save file")
		return

	# A brand new launcher, loading that save.
	car.try_exit()
	main.queue_free()
	await _frames(3)
	_main = load("res://scenes/main.tscn").instantiate()
	_main.library_path = TEST_LIBRARY
	_main.settings_path = TEST_SETTINGS
	_main.save_path = TEST_SAVE
	_main.planner_path = TEST_PLANNER
	_main.show_main_menu = false
	_main.cover_cache_dir = TEST_COVERS
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"
	_main.scan_on_startup = false
	root.add_child(_main)
	_main.game_monitor.auto_poll = false
	_player = _main.get_node("Player")
	await _frames(5)
	var loaded: Node = _main
	if absf(loaded.day_night.hour - 21.25) > 0.05:
		_fail("The time of day should come back (%.2f)" % loaded.day_night.hour)
	if not loaded.game_room.door.is_open or not loaded.game_room.front_door.is_open:
		_fail("Open doors should still be open")
	if not loaded.get_node("Bedroom/Dresser/Drawer1").is_open:
		_fail("The open drawer should still be open")
	if loaded.game_room.light_switch.is_on or loaded.tv.is_on or not loaded.bedroom.radio.is_on:
		_fail("Lights, TV and radio should be as they were left")
	if loaded.get_node("Bedroom/Mug").global_position.distance_to(mug_at) > 0.3:
		_fail("The mug should be where it was left (%s vs %s)" % [loaded.get_node("Bedroom/Mug").global_position, mug_at])
	if absf(loaded.find_child("Jerrycan", true, false).litres - 4.0) > 0.01:
		_fail("The jerrycan should hold what it held")
	var loaded_car: Car = loaded.car
	if loaded_car.global_position.distance_to(car_at) > 1.0 or absf(loaded_car.fuel - 12.5) > 0.5 or not loaded_car.headlights_on:
		_fail("The car should be where it was parked, with its fuel and lights (at %s, %.1f l)" % [loaded_car.global_position, loaded_car.fuel])
	if loaded_car.cargo.size() != 1 or loaded_car.cargo[0].name != "Book":
		_fail("The book should still be on the car's seat")
	if _player.driving != loaded_car:
		_fail("You saved in the car, so you should be back in the driver's seat")
	var loaded_inv: Inventory = _player.inventory
	var tomatoes: Variant = loaded_inv.get_slot(2)
	if tomatoes == null or tomatoes["id"] != "tomato" or tomatoes["count"] != 5 or _player.selected != 2:
		_fail("The backpack should come back as it was (slot 3: %s)" % str(tomatoes))
	var pad_slot: Variant = loaded_inv.get_slot(4)
	if pad_slot == null or pad_slot.get("node") != loaded.find_child("Gamepad", true, false) or pad_slot["node"].visible:
		_fail("The pocketed gamepad should still be in the backpack, out of sight")
	var found_planter: Node = null
	for node in loaded.placed_root.get_children():
		if node.get("item_id") == "planter":
			found_planter = node
	if found_planter == null or found_planter.crop != "lettuce" or absf(found_planter.growth - 0.5) > 0.01 \
			or found_planter.global_position.distance_to(Vector3(-8.0, 0.0, 13.0)) > 1.0:
		_fail("The planter should still be on the lawn with its lettuce half grown")
	var crate_still := false
	for node in loaded.placed_root.get_children():
		crate_still = crate_still or node.get("title") == "Starter crate"
	if not crate_still:
		_fail("The (emptied) starter crate should still be in the garage")
	if absf(loaded_car.condition - 0.4) > 0.01 or loaded_car.boot.count_of("repair_kit") != 2:
		_fail("The car's condition and boot should come back")
	await _frames(5)  # shells and gems are placed a couple of physics frames in
	if loaded.weather.kind != "windy" or not loaded.collectibles.taken.has(5) or loaded.post.day != 4 or not loaded.goals.is_done("photo"):
		_fail("Weather, found shells, the post and goals should come back (%s, %s, %d, %s)" % [loaded.weather.kind, loaded.collectibles.taken.has(5), loaded.post.day, loaded.goals.is_done("photo")])
	var wall_back := false
	for node in loaded.placed_root.get_children():
		wall_back = wall_back or node.get("item_id") == "s_wall_stone"
	var plant_back: Node = null
	for node in loaded_car.get_children():
		if node is Placeable:
			plant_back = node
	if not wall_back or plant_back == null or plant_back.position.distance_to(Vector3(0.25, 0.77, -0.5)) > 0.01:
		_fail("A stone wall and the plant on the car's rack should come back (wall %s, plant %s)" % [wall_back, plant_back])
	if loaded.collectibles.ready_to_play and loaded.collectibles._pieces[5].visible:
		_fail("A shell you found shouldn't be back in the world")
	loaded_car.try_exit()

	# A broken save is ignored, with a message.
	var file := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	file.store_string("{ not json")
	file.close()
	var broken := SaveGame.new(TEST_SAVE)
	if broken.load_into(loaded) or broken.last_error.is_empty():
		_fail("A broken save should be refused with a message")

	# Start over forgets the save.
	loaded.save_now()
	loaded.reset_world(false)
	if FileAccess.file_exists(TEST_SAVE):
		_fail("Start over should delete the save")
	if loaded.bedroom.radio.is_on:
		loaded.bedroom.radio.use(_player)  # stop the music before the test quits
