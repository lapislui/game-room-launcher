extends StaticBody3D
## The game console (Poly Haven's gaming_console model, CC0) on the media
## stand. Drop a game case into it (carry one here and press E, or throw it
## in): the case slides into the slot and the game starts. The case stays in
## the slot for as long as the game runs; E on the console asks the game to
## close, and the case floats back to its shelf once the game has exited.

signal game_inserted(case_body: Pickable)
signal close_requested(case_body: Pickable)

enum State { IDLE, STARTING, RUNNING, CLOSING }

const BODY_SIZE := Vector3(0.34, 0.13, 0.3)

var state := State.IDLE
var loaded_case: Pickable
var _slot_light: StandardMaterial3D


## Front (+Z) faces the player. Call before adding to the tree.
func setup() -> void:
	name = "Console"
	var body := Materials.model("gaming_console")
	body.position.y = 0.03  # the model's origin sits a little above its feet
	add_child(body)
	add_child(Build.box_shape(BODY_SIZE, Vector3(0, BODY_SIZE.y / 2.0, 0)))
	_slot_light = Build.glow_material(Color(0.3, 0.7, 1.0), 1.2)
	Build.add_box(self, Vector3(0.22, 0.006, 0.02), Vector3(0, BODY_SIZE.y + 0.003, 0.0), _slot_light, false)

	# Anything thrown into this zone above the slot gets inserted.
	var catch_zone := Area3D.new()
	catch_zone.name = "CatchZone"
	catch_zone.position = Vector3(0, BODY_SIZE.y + 0.3, 0)
	catch_zone.add_child(Build.box_shape(Vector3(0.7, 0.6, 0.6)))
	catch_zone.body_entered.connect(_on_body_entered)
	add_child(catch_zone)


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("console")


func get_prompt() -> String:
	match state:
		State.STARTING:
			return "Starting %s..." % _title()
		State.RUNNING:
			return "[E]  Close %s" % _title()
		State.CLOSING:
			return "Waiting for %s to close...      [E]  Ask again" % _title()
	return "Drop a game case in here to play it (hold E on a case to carry it)"


func use(_player: Node) -> void:
	if state == State.RUNNING or state == State.CLOSING:
		close_requested.emit(loaded_case)


func is_busy() -> bool:
	return state != State.IDLE


func is_starting() -> bool:
	return state == State.STARTING


func holds_running_game() -> bool:
	return state == State.RUNNING or state == State.CLOSING


## A case dropped or thrown in: slide it into the slot and start the game.
func insert(case_body: Pickable) -> void:
	if is_busy() or case_body == null or case_body.get("kind") != "game":
		return
	_load(case_body, State.STARTING, func() -> void:
		Sfx.play_at(self, "chime")
		game_inserted.emit(case_body)
	)


## The game is running (started here or anywhere else): its case sits in the slot.
func show_running(case_body: Pickable) -> void:
	if case_body == loaded_case:
		if state != State.CLOSING:
			state = State.RUNNING
		_set_light(true)
		return
	if loaded_case != null and is_instance_valid(loaded_case):
		loaded_case.locked = false
		loaded_case.return_home()
	_load(case_body, State.RUNNING, Callable())


func mark_closing() -> void:
	if state == State.RUNNING:
		state = State.CLOSING


## The game exited, didn't start, or is gone from the library: case goes home.
func eject() -> void:
	if loaded_case != null and is_instance_valid(loaded_case):
		loaded_case.locked = false
		loaded_case.return_home()
	loaded_case = null
	state = State.IDLE
	_set_light(false)


## The cases are being rebuilt: drop the reference without moving anything.
func forget() -> void:
	loaded_case = null
	state = State.IDLE
	_set_light(false)


func _load(case_body: Pickable, new_state: State, on_seated: Callable) -> void:
	if case_body.held:
		return
	loaded_case = case_body
	state = new_state
	case_body.locked = true
	case_body.freeze = true
	case_body.linear_velocity = Vector3.ZERO
	case_body.angular_velocity = Vector3.ZERO

	# Upright, title facing the player, then slide down into the slot.
	var above := Transform3D(global_basis.orthonormalized(), to_global(Vector3(0, BODY_SIZE.y + 0.5, 0)))
	var inside := Transform3D(global_basis.orthonormalized(), to_global(Vector3(0, BODY_SIZE.y + 0.06, 0)))  # half-sunk in the slot
	var tween := create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(case_body, "global_transform", above, 0.35)
	tween.tween_property(case_body, "global_transform", inside, 0.3)
	tween.tween_callback(func() -> void:
		_set_light(true)
		if on_seated.is_valid():
			on_seated.call()
	)


func _set_light(running: bool) -> void:
	_slot_light.emission = Color(0.2, 1.0, 0.45) if running else Color(0.3, 0.7, 1.0)


func _title() -> String:
	return loaded_case.display_name if loaded_case != null and is_instance_valid(loaded_case) else "the game"


func _on_body_entered(body: Node3D) -> void:
	if body is Pickable and body.get("kind") == "game" and not body.held and not body.freeze:
		insert(body)
