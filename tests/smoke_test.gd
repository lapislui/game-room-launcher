extends SceneTree
## Headless smoke test. Run from the project folder:
##   godot --headless --path . --script res://tests/smoke_test.gd
## Uses its own library and settings files, never your real ones.
## Builds the room, then plays it like a person would: looks at things,
## picks them up, throws them, opens doors and drawers, flips switches,
## sits down, inserts a game into the console.

const TEST_LIBRARY := "user://test_games.json"
const TEST_LIBRARY_2 := "user://test_games_roundtrip.json"
const TEST_SETTINGS := "user://test_settings.json"
const TEST_SETTINGS_2 := "user://test_settings_roundtrip.json"
const SCAN_ROOT := "user://scan_test"
const TEST_COVERS := "user://test_covers"

var _main: Node3D
var _player: CharacterBody3D
var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_write_test_library()
	_write_test_cover_cache()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.library_path = TEST_LIBRARY
	_main.settings_path = TEST_SETTINGS
	_main.cover_cache_dir = TEST_COVERS
	_main.cover_api_url = "http://127.0.0.1:1/api/v2"  # never touch the real API from tests
	root.add_child(_main)
	_player = _main.get_node("Player")
	await _frames(90)

	_check_room()
	_check_covers()
	await _check_focus_and_tap()
	await _check_carry_and_console()
	await _check_pedestal_return()
	await _check_throw()
	await _check_door()
	await _check_drawer()
	_check_lights_and_flashlight()
	_check_chair()
	_check_radio_and_remote()
	await _check_menu()

	_check_library_roundtrip()
	_check_launcher()
	_check_settings_roundtrip()
	_check_folder_scan()
	_check_registry_parse()
	_check_scan_results_flow()
	await _check_api_key_ui()
	await _check_shelves()
	_finish()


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


# A cached cover for Test Game One only, as if SteamGridDB had been asked before.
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


func _check_covers() -> void:
	var one := _first_case()
	var two := _main.get_node_or_null("Games/Stand1/Case")
	if one == null or two == null:
		return
	if one.cover_texture == null:
		_fail("Cached cover was not put on Test Game One's case")
	elif one.get_node("Title").visible or not one.get_node("Cover").visible:
		_fail("A case with art should show the art, not the title text")
	if two.cover_texture != null or not two.get_node("Title").visible:
		_fail("A case without art should show its title")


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


# 30 games: 12 on pedestals, 18 on two shelves; a shelf calls a stray case home.
func _check_shelves() -> void:
	var big: Array[Dictionary] = []
	for i in 30:
		big.append({"name": "Shelf Game %02d" % i, "exe": "C:/Games/S%02d/s.exe" % i})
	_main.library.games = big
	_main.rebuild_games()
	await _frames(10)

	var games_root := _main.get_node("Games")
	var stands := 0
	var shelves: Array[Node] = []
	for child in games_root.get_children():
		if child.name.begins_with("Stand"):
			stands += 1
		elif child.name.begins_with("Shelf"):
			shelves.append(child)
	if stands != 12 or shelves.size() != 2:
		_fail("30 games should make 12 stands and 2 shelves, got %d and %d" % [stands, shelves.size()])
		return
	if _main._all_cases().size() != 30:
		_fail("Expected 30 game cases in the room, found %d" % _main._all_cases().size())
	if _main.tv._channels.size() != 30:
		_fail("TV remote should flip through all 30 games, has %d channels" % _main.tv._channels.size())

	var shelf: Node3D = shelves[0]
	var case_body: RigidBody3D = shelf.cases[5]
	if case_body.case_size.y > 0.6:
		_fail("Shelf cases should be smaller than pedestal cases")
	if case_body.game_name != "Shelf Game 17":
		_fail("Shelf slot 5 holds '%s', expected game 17" % case_body.game_name)
	for c: RigidBody3D in shelf.cases:  # nothing should poke out of the shelf
		var local := shelf.to_local(c.global_position)
		if absf(local.x) > 1.2 or local.y < 0.0 or local.y > 1.95:
			_fail("%s sits outside its shelf (%s)" % [c.game_name, str(local)])
			break

	_aim_at(case_body.global_position, shelf.global_basis.z, 1.3)
	await _frames(8)
	if _player.focused != case_body:
		_fail("Looking at a shelf case did not focus it (focused=%s)" % str(_player.focused))
	_player.pick_up(case_body)
	await _frames(15)
	_player.drop_held()
	await _frames(60)
	if String(shelf.get_prompt()).is_empty():
		_fail("Shelf should offer to put the dropped case back")
	shelf.use(_player)
	await _seconds(0.9)
	if not case_body.is_home():
		_fail("Shelf E did not bring the case back")


func _first_case() -> RigidBody3D:
	return _main.get_node_or_null("Games/Stand0/Case") as RigidBody3D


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
	for node_name in ["Floor", "Ceiling", "WallNorth", "WallSouth", "WallWest", "WallEast", "WallEastSouth",
			"DoorLintel", "DoorHinge/DoorPanel", "AddStation", "ScanStation", "Desk", "Console", "TV",
			"MainSwitch", "LoungeSwitch", "Lounge/Cabinet/Radio", "Lounge/Chair", "Lounge/TVRemote"]:
		if _main.get_node_or_null(node_name) == null:
			_fail("%s missing" % node_name)

	var stands := _main.get_node("Games").get_child_count()
	if stands != 2:
		_fail("Expected 2 game stands, found %d" % stands)
	var case_body := _first_case()
	if case_body == null:
		_fail("Stand0/Case missing")
	elif case_body.game_name != "Test Game One":
		_fail("Stand0 shows '%s', expected 'Test Game One'" % case_body.game_name)
	elif not case_body.freeze:
		_fail("Game cases should sit frozen on their pedestals")

	for i in 4:
		var crate := _main.get_node_or_null("Lounge/Crate%d" % i) as RigidBody3D
		if crate == null:
			_fail("Crate%d missing" % i)
		elif crate.global_position.y < 0.0:
			_fail("Crate%d fell through the floor" % i)

	for action in ["move_forward", "move_back", "move_left", "move_right", "jump", "sprint", "menu",
			"interact", "remove_game", "flashlight", "throw", "use_held"]:
		if not InputMap.has_action(action):
			_fail("Input action '%s' missing" % action)


func _check_focus_and_tap() -> void:
	var case_body := _first_case()
	_aim_at(case_body.global_position, case_body.global_basis.z, 1.8)
	await _frames(10)
	if _player.focused != case_body:
		_fail("Looking at the first case did not focus it (focused=%s)" % str(_player.focused))
		return
	var prompt: String = _main._prompt_label.text
	if not prompt.contains("Play Test Game One") or not prompt.contains("Hold E"):
		_fail("HUD prompt is '%s', expected play + hold hints" % prompt)
	if _main.tv.current_title != "Test Game One":
		_fail("TV should preview the focused game, shows '%s'" % _main.tv.current_title)
	if _main.tv._cover_rect.texture == null:
		_fail("TV should show the focused game's cover art")

	_player._tap(case_body)  # tap E
	if not String(_main._toast_label.text).begins_with("File not found"):
		_fail("Tapping E on a case should try to launch it, toast says '%s'" % _main._toast_label.text)


func _check_carry_and_console() -> void:
	var case_body := _first_case()
	_player.pick_up(case_body)
	await _frames(40)
	if _player.held != case_body or case_body.freeze:
		_fail("Hold E did not pick up the case")
		return
	var hold_point: Vector3 = _player.hold_point()
	if case_body.global_position.distance_to(hold_point) > 0.35:
		_fail("Carried case is %.2f m from the hold point" % case_body.global_position.distance_to(hold_point))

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
		_fail("Case did not float back to its pedestal after launching")


func _check_pedestal_return() -> void:
	var case_body := _first_case()
	var pedestal := case_body.get_parent().get_node("Pedestal")
	_aim_at(case_body.global_position, case_body.global_basis.z, 1.4)
	await _frames(5)
	_player.pick_up(case_body)
	await _frames(20)
	_player.drop_held()
	_player.global_position = Vector3(0, 0.05, 4.0)
	await _frames(60)
	if case_body.is_home():
		_fail("Dropped case should not be on its pedestal")
	if String(pedestal.get_prompt()).is_empty():
		_fail("Empty pedestal should offer to bring its case back")
	pedestal.use(_player)
	await _seconds(0.9)
	if not case_body.is_home():
		_fail("Pedestal E did not bring the case back")
	if not String(pedestal.get_prompt()).is_empty():
		_fail("Pedestal with its case home should have no prompt")


func _check_throw() -> void:
	var mug: RigidBody3D = _main.get_node("Lounge/Mug")
	_aim_at(mug.global_position, Vector3(-1, 0, 0), 1.3)
	await _frames(10)
	if _player.focused != mug:
		_fail("Looking at the mug did not focus it (focused=%s)" % str(_player.focused))
	_player._on_interact_pressed()  # a tap picks up small things
	_player._on_interact_released()
	await _frames(30)
	if _player.held != mug:
		_fail("Tap E did not pick up the mug")
		return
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
	var door := _main.get_node("DoorHinge/DoorPanel")
	var hinge: Node3D = door.get_parent()
	door.use(_player)
	await _seconds(0.8)
	if absf(hinge.rotation.y - door.OPEN_ANGLE) > 0.05:
		_fail("Door did not swing open (hinge at %.2f rad)" % hinge.rotation.y)
	if door.get_prompt() != "[E]  Close door":
		_fail("Open door prompt is '%s'" % door.get_prompt())
	door.use(_player)
	await _seconds(0.8)
	if absf(hinge.rotation.y) > 0.05:
		_fail("Door did not swing shut")


func _check_drawer() -> void:
	var drawer: AnimatableBody3D = _main.get_node("Lounge/Cabinet/Drawer0")
	var remote: RigidBody3D = _main.get_node("Lounge/TVRemote")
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
	if remote.global_position.y < 0.3:
		_fail("Remote fell out of the drawer")


func _check_lights_and_flashlight() -> void:
	var light_switch := _main.get_node("MainSwitch")
	var energy_before: float = _main._env.ambient_light_energy
	light_switch.use(_player)
	for light in _main.get_tree().get_nodes_in_group("main_lights"):
		if light.visible:
			_fail("Main room light still on after flipping the switch")
			break
	if _main._env.ambient_light_energy >= energy_before:
		_fail("Room should get darker with the lights off")
	for light in _main.get_tree().get_nodes_in_group("lounge_lights"):
		if not light.visible:
			_fail("Main switch turned off a lounge light")
	light_switch.use(_player)

	_player.toggle_flashlight()
	if not _player.flashlight.visible:
		_fail("F did not turn the flashlight on")
	_player.toggle_flashlight()


func _check_chair() -> void:
	var chair := _main.get_node("Lounge/Chair")
	chair.use(_player)
	if _player.seated_on != chair:
		_fail("E on the chair did not sit down")
		return
	var eye_y: float = _player.camera.global_position.y
	if absf(eye_y - 1.15) > 0.05:
		_fail("Seated eye height is %.2f, expected 1.15" % eye_y)
	if _player.current_prompt() != "[E]  Stand up":
		_fail("Seated prompt is '%s'" % _player.current_prompt())
	_player._on_interact_pressed()
	if _player.seated_on != null or _player._body_shape.disabled:
		_fail("E did not stand back up")


# Esc opens the menu, changes apply live, closing saves them. The key presses go
# through Godot's real input pipeline, so player and main.gd both see them in order.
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
	if absf(_player.camera.fov - 95.0) > 0.01:
		_fail("FOV slider did not apply live (camera fov %.1f)" % _player.camera.fov)
	if not _player.invert_y or absf(_player.sensitivity_scale - 2.0) > 0.01 or _main._hint_label.visible:
		_fail("Menu options did not reach the player/HUD")
	await _press_escape()
	if _main.is_menu_open() or _player.input_locked:
		_fail("Esc did not close the menu")
	var saved := LauncherSettings.new(TEST_SETTINGS)
	saved.load_settings()
	if absf(saved.fov - 95.0) > 0.01 or not saved.invert_y or saved.show_hints:
		_fail("Menu settings were not saved (fov %.1f, invert %s, hints %s)" % [saved.fov, saved.invert_y, saved.show_hints])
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


func _check_radio_and_remote() -> void:
	var radio := _main.get_node("Lounge/Cabinet/Radio")
	var started := Time.get_ticks_msec()
	radio.use(_player)
	var took := Time.get_ticks_msec() - started
	if radio.player.stream == null or not radio.player.playing:
		_fail("Radio did not start playing")
	if took > 1500:
		_fail("Generating the radio music took %d ms" % took)
	var wav: AudioStreamWAV = radio.player.stream
	if wav.data.size() < 22050 * 2 * 5:
		_fail("Radio loop is shorter than 5 seconds")
	radio.use(_player)
	if radio.player.playing:
		_fail("Radio did not stop")

	var remote := _main.get_node("Lounge/TVRemote")
	remote.use_held(_player)
	if _main.tv.current_title != "Test Game One":
		_fail("Remote channel 1 shows '%s', expected the first game" % _main.tv.current_title)
	remote.use_held(_player)
	if _main.tv.current_title != "Test Game Two":
		_fail("Remote channel 2 shows '%s', expected the second game" % _main.tv.current_title)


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


# Fake install folders, shaped like real games.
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


# Drives the checklist the way a player would: tick one, untick one, confirm.
func _check_scan_results_flow() -> void:
	var stands_before := _main.get_node("Games").get_child_count()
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
	if _main.get_node("Games").get_child_count() != stands_before + 1:
		_fail("Room should have exactly one new stand after adding one game")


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
	for path in [TEST_LIBRARY, TEST_LIBRARY_2, TEST_SETTINGS, TEST_SETTINGS_2]:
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
