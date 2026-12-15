extends CharacterBody3D
## First-person controller and everything the player does with their hands.
##   Tap E        use what you're looking at (launch, open, switch, sit...)
##   Hold E       pick up a game case
##   E (carrying) drop it, or insert a game case when looking at the console
##   LMB          throw what you carry
##   RMB          use what you carry (e.g. the TV remote)
##   F            flashlight
##   Esc          settings menu
## The node's origin sits at the player's feet.

signal focus_changed(target: Node)
signal prompt_changed(text: String)
## Tap E on a game case or an Add/Scan stand: main.gd handles those.
signal interacted(target: Node)
signal remove_requested(target: Node)
signal menu_requested

const WALK_SPEED := 4.0
const SPRINT_SPEED := 7.0
const JUMP_VELOCITY := 4.5
const ACCELERATION := 12.0
const MOUSE_SENSITIVITY := 0.0025
const PUSH_STRENGTH := 0.15
const EYE_HEIGHT := 1.6
const BODY_HEIGHT := 1.8
const BODY_RADIUS := 0.35
const MAX_PITCH_DEG := 85.0
const INTERACT_DISTANCE := 3.0

const HOLD_TO_PICK_UP := 0.35  # seconds E must be held to pick up a game case
const CARRY_STIFFNESS := 14.0
const CARRY_MAX_SPEED := 12.0
const CARRY_BREAK_DISTANCE := 2.5  # snagged on something this far away: let go
const THROW_SPEED := 9.0
const STEP_DISTANCE := 0.6  # metres walked per footstep sound

## Set by main.gd while a dialog is open: no looking, moving or interacting.
var input_locked := false
var focused: Node = null
var held: Pickable = null
var seated_on: Node = null
## The car you're driving, if any: you ride along at its seat, it takes the controls.
var driving: Node = null
var _saved_layer := 1
var _saved_mask := 1
var _solid_again_in := 0
var flashlight_on := false
var sensitivity_scale := 1.0  # from the settings menu
var invert_y := false

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var head: Node3D
var camera: Camera3D
var flashlight: SpotLight3D
var _ray: RayCast3D
var _body_shape: CollisionShape3D

var _e_down := false
var _e_down_time := 0.0
var _e_consumed := false
var _e_target: Node = null
var _last_prompt := ""
var _step_travel := 0.0


func _ready() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = BODY_RADIUS
	capsule.height = BODY_HEIGHT
	_body_shape = CollisionShape3D.new()
	_body_shape.shape = capsule
	_body_shape.position.y = BODY_HEIGHT / 2.0
	add_child(_body_shape)

	head = Node3D.new()
	head.name = "Head"
	head.position.y = EYE_HEIGHT
	add_child(head)

	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 75.0
	camera.current = true
	head.add_child(camera)

	# Walls and crates block the ray, so you can't use things through a wall.
	_ray = RayCast3D.new()
	_ray.name = "InteractRay"
	_ray.target_position = Vector3(0.0, 0.0, -INTERACT_DISTANCE)
	_ray.add_exception(self)
	camera.add_child(_ray)

	flashlight = SpotLight3D.new()
	flashlight.name = "Flashlight"
	flashlight.position = Vector3(0.2, -0.15, 0.0)
	flashlight.spot_range = 16.0
	flashlight.spot_angle = 24.0
	flashlight.spot_attenuation = 0.8
	flashlight.light_energy = 3.0
	flashlight.light_color = Color(1.0, 0.95, 0.85)
	flashlight.shadow_enabled = true
	flashlight.visible = false
	camera.add_child(flashlight)

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if input_locked:
		return
	if driving:  # the car reads the driving keys and the mouse; E gets out, Esc opens the menu
		if event.is_action_pressed("menu"):
			get_viewport().set_input_as_handled()
			menu_requested.emit()
		elif event.is_action_pressed("interact"):
			driving.try_exit()
		elif event.is_action_pressed("flashlight"):
			toggle_flashlight()
		return

	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

	var motion := event as InputEventMouseMotion
	if motion and captured:
		var sensitivity := MOUSE_SENSITIVITY * sensitivity_scale
		rotate_y(-motion.relative.x * sensitivity)
		head.rotate_x(motion.relative.y * sensitivity * (1.0 if invert_y else -1.0))
		var limit := deg_to_rad(MAX_PITCH_DEG)
		head.rotation.x = clampf(head.rotation.x, -limit, limit)
		return

	if event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()  # or main.gd would see this Esc and close the menu again
		menu_requested.emit()
		return

	var click := event as InputEventMouseButton
	if click and click.pressed and not captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if not captured:
		return

	if event.is_action_pressed("flashlight"):
		toggle_flashlight()
	elif event.is_action_pressed("throw") and held:
		throw_held()
	elif event.is_action_pressed("use_held") and held and held.has_method("use_held"):
		held.use_held(self)
	elif event.is_action_pressed("interact"):
		_on_interact_pressed()
	elif event.is_action_released("interact"):
		_on_interact_released()
	elif event.is_action_pressed("remove_game") and focused and held == null:
		remove_requested.emit(focused)


func _on_interact_pressed() -> void:
	_e_down = true
	_e_down_time = 0.0
	_e_consumed = false
	_e_target = focused

	if seated_on:
		stand_up()
		_e_consumed = true
	elif held:
		if focused and focused.is_in_group("car") and focused.can_store():
			var item := held
			_release_held()
			focused.store(item)
		elif focused and focused.is_in_group("console") and held.get("kind") == "game" and not focused.is_busy():
			var case_body := held
			_release_held()
			focused.insert(case_body)
		else:
			drop_held()
		_e_consumed = true
	elif _e_target is Pickable and _e_target.can_pick_up() and not _has_tap_action(_e_target):
		pick_up(_e_target)  # crates, mugs...: a tap is enough
		_e_consumed = true


func _on_interact_released() -> void:
	if _e_down and not _e_consumed and is_instance_valid(_e_target) and _e_target == focused:
		_tap(_e_target)
	_e_down = false
	_e_consumed = true


func _tap(target: Node) -> void:
	if target.has_method("use"):
		target.use(self)
	elif "kind" in target and target.get("kind") != "game":
		interacted.emit(target)
	# Game cases: a tap does nothing. Hold E to carry one to the console.


# Things a tap doesn't pick up: things with a use, and game cases (hold E for those).
func _has_tap_action(target: Node) -> bool:
	return target.has_method("use") or "kind" in target


# ---------------------------------------------------------------- carrying

func pick_up(body: Pickable) -> void:
	if held or body == null or not body.can_pick_up():
		return
	held = body
	body.on_picked_up(self)
	Sfx.play_at(body, "pickup", -6.0)
	_ray.add_exception(body)
	if body.has_method("set_focused"):
		body.set_focused(false)


func drop_held() -> void:
	var body := held
	_release_held()
	if body:
		body.linear_velocity = body.linear_velocity.limit_length(3.0)


func throw_held() -> void:
	var body := held
	_release_held()
	if body:
		body.linear_velocity = -camera.global_basis.z * THROW_SPEED + velocity * 0.5
		Sfx.play_at(self, "throw", -8.0)


## Let go without any push. main.gd calls this before rebuilding the room.
func release_held() -> void:
	_release_held()


func _release_held() -> void:
	if held == null:
		return
	var body := held
	held = null
	if is_instance_valid(body):
		body.on_released(self)
		_ray.remove_exception(body)


func _carry(_delta: float) -> void:
	if held == null:
		return
	if not is_instance_valid(held) or held.is_queued_for_deletion():
		held = null
		return
	var to_target := hold_point() - held.global_position
	if to_target.length() > CARRY_BREAK_DISTANCE:
		drop_held()
		return
	held.linear_velocity = (to_target * CARRY_STIFFNESS).limit_length(CARRY_MAX_SPEED)
	if held.face_camera:
		# Turn the front towards the eyes: rotate along the shortest arc.
		var current := held.global_basis.get_rotation_quaternion()
		var wanted := camera.global_basis.get_rotation_quaternion()
		var delta_rotation := (wanted * current.inverse()).normalized()
		if delta_rotation.w < 0.0:
			delta_rotation = -delta_rotation
		var angle := delta_rotation.get_angle()
		held.angular_velocity = delta_rotation.get_axis() * angle * 12.0 if angle > 0.001 else Vector3.ZERO
	else:
		held.angular_velocity *= 0.85


## World position carried things are pulled towards.
func hold_point() -> Vector3:
	var offset := held.hold_offset if held else Vector3(0.0, -0.32, -1.15)
	return camera.global_transform * offset


# ---------------------------------------------------------------- sitting, flashlight

func sit(chair: Node) -> void:
	if held:
		drop_held()
	seated_on = chair
	_body_shape.disabled = true
	velocity = Vector3.ZERO
	global_position = chair.get_seat_feet()
	rotation.y = chair.get_seat_yaw()
	head.rotation.x = 0.0


func stand_up() -> void:
	if seated_on == null:
		return
	global_position = seated_on.get_stand_point()
	seated_on = null
	_body_shape.disabled = false



## Called by the car: ride along in its driver's seat.
func enter_car(car: Node) -> void:
	clear_focus()
	driving = car
	_saved_layer = collision_layer
	_saved_mask = collision_mask
	collision_layer = 0
	collision_mask = 0
	camera.current = false
	_update_prompt()


func leave_car(car: Node, exit_at: Vector3) -> void:
	driving = null
	# Move out first, and only become solid again a couple of physics steps
	# later, once the move has reached the physics engine: solid inside the car
	# for even one step and the solver flings the car into the air.
	global_position = exit_at
	velocity = Vector3.ZERO
	_solid_again_in = 3
	var yaw := atan2(-car.global_basis.z.x, -car.global_basis.z.z)
	rotation.y = yaw  # facing the way the car faces
	head.rotation.x = 0.0
	camera.current = true
	_update_prompt()

func toggle_flashlight() -> void:
	flashlight_on = not flashlight_on
	flashlight.visible = flashlight_on


# ---------------------------------------------------------------- per frame

func _physics_process(delta: float) -> void:
	if _solid_again_in > 0:
		_solid_again_in -= 1
		if _solid_again_in == 0:
			collision_layer = _saved_layer
			collision_mask = _saved_mask
	if driving:
		global_position = driving.seat_position() - Vector3(0, EYE_HEIGHT, 0)
		velocity = Vector3.ZERO
		_update_prompt()
		return
	if seated_on == null:
		_move(delta)
	_carry(delta)

	if _e_down and not _e_consumed:
		_e_down_time += delta
		if _e_down_time >= HOLD_TO_PICK_UP and _e_target is Pickable and is_instance_valid(_e_target) \
				and _e_target.can_pick_up() and _e_target == focused:
			pick_up(_e_target)
			_e_consumed = true

	_update_focus()
	_update_prompt()


func _move(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif not input_locked and Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY

	var input_dir := Vector2.ZERO
	if not input_locked:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	var weight := clampf(ACCELERATION * delta, 0.0, 1.0)
	velocity.x = lerpf(velocity.x, direction.x * speed, weight)
	velocity.z = lerpf(velocity.z, direction.z * speed, weight)

	move_and_slide()
	_push_rigid_bodies()
	_footsteps()


## Drop the current focus, e.g. before main.gd rebuilds the game cases.
func clear_focus() -> void:
	if is_instance_valid(focused) and focused.has_method("set_focused"):
		focused.set_focused(false)
	focused = null
	focus_changed.emit(null)


func _update_focus() -> void:
	if focused != null and not is_instance_valid(focused):
		focused = null
		focus_changed.emit(null)

	var hit: Node = null
	if _ray.is_colliding():
		var collider := _ray.get_collider() as Node
		if collider and collider.is_in_group("interactable") and not collider.is_queued_for_deletion() \
				and collider != held and _has_prompt(collider):
			hit = collider

	if hit == focused:
		return
	if focused != null and focused.has_method("set_focused"):
		focused.set_focused(false)
	focused = hit
	if focused != null and focused.has_method("set_focused"):
		focused.set_focused(true)
	focus_changed.emit(focused)


func _has_prompt(target: Node) -> bool:
	return target.is_in_group("console") or not String(target.get_prompt()).is_empty()


func current_prompt() -> String:
	if driving:
		return driving.get_driving_hint()
	if seated_on:
		return "[E]  Stand up"
	if held:
		if focused and focused.is_in_group("car") and focused.can_store():
			var hint := held.get_held_prompt()
			return (hint + "      " if not hint.is_empty() else "") + "[E]  Put %s in the car" % held.display_name
		if focused and focused.is_in_group("console") and held.get("kind") == "game":
			if focused.is_busy():
				return "Close %s first      [E]  Drop" % focused.loaded_case.display_name
			return "[E]  Insert %s" % held.display_name
		var extra := held.get_held_prompt()
		return (extra + "      " if not extra.is_empty() else "") + "[E]  Drop      [LMB]  Throw"
	if focused:
		return focused.get_prompt()
	return ""


func _update_prompt() -> void:
	var text := current_prompt()
	if text != _last_prompt:
		_last_prompt = text
		prompt_changed.emit(text)


func _footsteps() -> void:
	if not is_on_floor():
		return
	_step_travel += Vector2(velocity.x, velocity.z).length() * get_physics_process_delta_time()
	if _step_travel >= STEP_DISTANCE:
		_step_travel = 0.0
		Sfx.play_at(self, "step", -14.0)


func _push_rigid_bodies() -> void:
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var body := collision.get_collider() as RigidBody3D
		if body == null or body == held:
			continue
		var push := -collision.get_normal()
		push.y = 0.0  # never launch a crate upward by standing on it
		if push.length_squared() > 0.0:
			body.apply_central_impulse(push.normalized() * PUSH_STRENGTH)
