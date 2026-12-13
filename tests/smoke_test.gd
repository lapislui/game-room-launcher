extends SceneTree
## Headless smoke test. Run from the project folder:
##   godot --headless --path . --script res://tests/smoke_test.gd
## Uses its own library file, never your real games.json.

const TEST_LIBRARY := "user://test_games.json"
const TEST_LIBRARY_2 := "user://test_games_roundtrip.json"
const AIM_AT_FRAME := 120
const CHECK_AT_FRAME := 180

var _frames := 0
var _main: Node3D
var _failures: Array[String] = []


func _initialize() -> void:
	_write_test_library()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.library_path = TEST_LIBRARY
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

	for node_name in ["Floor", "Ceiling", "WallNorth", "WallSouth", "WallWest", "WallEast", "AddStation"]:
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


func _fail(message: String) -> void:
	_failures.append(message)


func _finish() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_LIBRARY))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_LIBRARY_2))
	if _failures.is_empty():
		print("SMOKE TEST PASSED")
		quit(0)
		return
	for f in _failures:
		printerr("FAIL: ", f)
	quit(1)
