extends SceneTree
## Headless smoke test. Run from the project folder:
##   godot --headless --path . --script res://tests/smoke_test.gd
## Uses its own library file, never your real games.json.

const TEST_LIBRARY := "user://test_games.json"
const TEST_LIBRARY_2 := "user://test_games_roundtrip.json"
const TEST_SETTINGS := "user://test_settings.json"
const TEST_SETTINGS_2 := "user://test_settings_roundtrip.json"
const SCAN_ROOT := "user://scan_test"
const AIM_AT_FRAME := 120
const CHECK_AT_FRAME := 180

var _frames := 0
var _main: Node3D
var _failures: Array[String] = []


func _initialize() -> void:
	_write_test_library()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.library_path = TEST_LIBRARY
	_main.settings_path = TEST_SETTINGS
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == AIM_AT_FRAME:
		_aim_player_at_first_case()
	if _frames < CHECK_AT_FRAME:
		return false
	_check_room()
	_check_focus()
	_check_library_roundtrip()
	_check_launcher()
	_check_settings_roundtrip()
	_check_folder_scan()
	_check_registry_parse()
	_check_scan_results_flow()
	_finish()
	return true


func _write_test_library() -> void:
	var games := [
		{"name": "Test Game One", "exe": "C:/Games/Test Game One/game.exe"},
		{"name": "Test Game Two", "exe": "C:/Games/[Repack] Two/bin/two.exe"},
	]
	var file := FileAccess.open(TEST_LIBRARY, FileAccess.WRITE)
	file.store_string(JSON.stringify(games))
	file.close()


func _first_case() -> StaticBody3D:
	return _main.get_node_or_null("Games/Stand0/Case") as StaticBody3D


# Stand the player 1.8 m in front of the first case, looking straight at it.
func _aim_player_at_first_case() -> void:
	var case_body := _first_case()
	var player := _main.get_node("Player") as CharacterBody3D
	if case_body == null:
		return
	var front := case_body.global_transform.basis.z.normalized()
	var target := case_body.global_position
	var feet := target + front * 1.8
	feet.y = 0.05
	player.global_position = feet
	player.velocity = Vector3.ZERO
	var to_case := target - feet
	player.rotation.y = atan2(-to_case.x, -to_case.z)
	var eye := feet + Vector3.UP * 1.6
	var flat := Vector2(target.x - eye.x, target.z - eye.z).length()
	player.get_node("Head").rotation.x = atan2(target.y - eye.y, flat)


func _check_room() -> void:
	var player := _main.get_node_or_null("Player") as CharacterBody3D
	if player == null:
		_fail("Player node missing")
	elif not player.is_on_floor():
		_fail("Player is not standing on the floor (y=%.3f)" % player.position.y)

	for node_name in ["Floor", "Ceiling", "WallNorth", "WallSouth", "WallWest", "WallEast",
			"AddStation", "ScanStation"]:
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

	for i in 4:
		var crate := _main.get_node_or_null("Crate%d" % i) as RigidBody3D
		if crate == null:
			_fail("Crate%d missing" % i)
		elif crate.position.y < 0.0:
			_fail("Crate%d fell through the floor" % i)

	for action in ["move_forward", "move_back", "move_left", "move_right", "jump", "sprint",
			"toggle_mouse", "interact", "remove_game"]:
		if not InputMap.has_action(action):
			_fail("Input action '%s' missing" % action)


func _check_focus() -> void:
	var player := _main.get_node("Player")
	if player.focused != _first_case():
		_fail("Looking at the first case did not focus it (focused=%s)" % str(player.focused))
	var prompt: String = _main._prompt_label.text
	if not prompt.contains("Test Game One"):
		_fail("HUD prompt is '%s', expected it to name Test Game One" % prompt)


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
	var root := ProjectSettings.globalize_path(SCAN_ROOT)
	_fake_file(root, "Hollow Knight/hollow_knight.exe", 4000)
	_fake_file(root, "Hollow Knight/unins000.exe", 9000)
	_fake_file(root, "Hollow Knight/UnityCrashHandler64.exe", 9000)
	_fake_file(root, "Satisfactory/FactoryGame.exe", 300)
	_fake_file(root, "Satisfactory/FactoryGame/Binaries/Win64/FactoryGame-Win64-Shipping.exe", 90000)
	_fake_file(root, "Satisfactory/Engine/Binaries/Win64/CrashReportClient.exe", 90000)
	_fake_file(root, "Tool [FitGirl Repack]/bin/x64/tool.exe", 500)
	_fake_file(root, "Tool [FitGirl Repack]/_CommonRedist/vcredist_x64.exe", 900)
	_fake_file(root, "Empty Folder/readme.txt", 10)
	return root


func _fake_file(root: String, relative: String, size: int) -> void:
	var full := root.path_join(relative)
	DirAccess.make_dir_recursive_absolute(full.get_base_dir())
	var file := FileAccess.open(full, FileAccess.WRITE)
	var bytes := PackedByteArray()
	bytes.resize(size)
	file.store_buffer(bytes)
	file.close()


func _check_folder_scan() -> void:
	var root := _make_fake_games()
	var folders: Array[String] = [root]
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
		var want := root.path_join(expected[game_name])
		if not by_name.has(game_name):
			_fail("Folder scan missed %s (found %s)" % [game_name, str(by_name.keys())])
		elif by_name[game_name] != want:
			_fail("Folder scan picked %s for %s, expected %s" % [by_name[game_name], game_name, want])
	if by_name.has("Empty Folder"):
		_fail("Folder scan listed a folder with no exe")
	if results.size() != 3:
		_fail("Folder scan found %d games, expected 3" % results.size())


func _check_registry_parse() -> void:
	var root := ProjectSettings.globalize_path(SCAN_ROOT)
	var hk_exe := root.path_join("Hollow Knight/hollow_knight.exe").replace("/", "\\")
	var satisfactory_dir := root.path_join("Satisfactory").replace("/", "\\")
	var items := [
		{"DisplayName": "Hollow Knight™", "DisplayIcon": "\"%s\",0" % hk_exe, "InstallLocation": ""},
		{"DisplayName": "Satisfactory", "DisplayIcon": "", "InstallLocation": satisfactory_dir},
		{"DisplayName": "Microsoft Visual C++ 2015-2022 Redistributable (x64)", "DisplayIcon": "", "InstallLocation": root},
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


func _fail(message: String) -> void:
	_failures.append(message)


func _finish() -> void:
	for path in [TEST_LIBRARY, TEST_LIBRARY_2, TEST_SETTINGS, TEST_SETTINGS_2]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_remove_dir(ProjectSettings.globalize_path(SCAN_ROOT))
	if _failures.is_empty():
		print("SMOKE TEST PASSED")
		quit(0)
		return
	for f in _failures:
		printerr("FAIL: ", f)
	quit(1)


func _remove_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_dir(path.path_join(sub))
	for file in dir.get_files():
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
