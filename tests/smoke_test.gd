extends SceneTree
## Headless smoke test. Run from the project folder:
##   godot --headless --script res://tests/smoke_test.gd
## Loads the main scene, lets physics settle, then checks the room is sane.

const FRAMES_TO_RUN := 180

var _frames := 0
var _main: Node


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < FRAMES_TO_RUN:
		return false
	quit(_run_checks())
	return true


func _run_checks() -> int:
	var failures: Array[String] = []

	var player := _main.get_node_or_null("Player") as CharacterBody3D
	if player == null:
		failures.append("Player node missing")
	else:
		if not player.is_on_floor():
			failures.append("Player is not standing on the floor (y=%.3f)" % player.position.y)
		if player.position.y < -0.1:
			failures.append("Player fell through the floor (y=%.3f)" % player.position.y)
		if player.get_node_or_null("Head/Camera") == null:
			failures.append("Player camera missing")

	for node_name in ["Floor", "Ceiling", "WallNorth", "WallSouth", "WallWest", "WallEast"]:
		if _main.get_node_or_null(node_name) == null:
			failures.append("%s missing" % node_name)

	for i in 4:
		var crate := _main.get_node_or_null("Crate%d" % i) as RigidBody3D
		if crate == null:
			failures.append("Crate%d missing" % i)
		elif crate.position.y < 0.0:
			failures.append("Crate%d fell through the floor" % i)

	for action in ["move_forward", "move_back", "move_left", "move_right", "jump", "sprint", "toggle_mouse"]:
		if not InputMap.has_action(action):
			failures.append("Input action '%s' missing" % action)

	if failures.is_empty():
		print("SMOKE TEST PASSED")
		return 0
	for f in failures:
		printerr("FAIL: ", f)
	return 1
