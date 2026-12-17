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
signal inventory_requested(container: Inventory, title: String)
signal toast_requested(text: String)
signal hotbar_changed
signal sleep_requested
signal map_requested
signal tidy_requested
signal view_changed(third_person: bool)
signal photo_requested
signal journal_requested
signal planner_requested
signal letter_requested(data: Dictionary)
signal fishing_requested
## Something worth noting for goals and achievements ("pocket", "sow", ...).
signal did_something(what: String)

const WALK_SPEED := 4.0
const SPRINT_SPEED := 7.0
const JUMP_VELOCITY := 4.5
const ACCELERATION := 12.0
const MOUSE_SENSITIVITY := 0.0025
const STICK_LOOK_SPEED := 2.6  # radians a second at full stick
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
const HOTBAR := 9
const BACKPACK := 18
const PLACE_REACH := 5.5
const HAND_POSITION := Vector3(0.3, -0.28, -0.62)
const CROUCH_SPEED := 2.0
const CROUCH_HEIGHT := 1.1  # body height while crouched (fits under 1.2 m)
const CROUCH_EYE := 0.95
const SWIM_SPEED := 2.4
const SWIM_SPRINT := 3.6
const SWIM_DEPTH := 1.0  # feet this far under the surface: swimming
const SWIM_FLOAT := 1.35  # feet this far under while floating (eyes just above the water)
const GLIDE_SPEED := 8.0
const GLIDE_SINK := 1.8
const GLIDE_FAST := 12.0
const GLIDE_FAST_SINK := 3.6
const GLIDE_SLOW := 5.0
const GLIDE_SLOW_SINK := 1.1
const CRAWL_SPEED := 1.1
const CRAWL_HEIGHT := 0.7  # the smallest a capsule this wide can be: fits under 0.8 m
const CRAWL_EYE := 0.45
const SLIDE_TIME := 0.8
const SLIDE_BOOST := 8.0  # m/s at the start of a slide
const SLIDE_FROM_SPEED := 5.0  # sprinting at least this fast to slide
const CLIMB_SPEED := 2.2  # ladders
const LEAN_DISTANCE := 0.38
const LEAN_ROLL := 0.14
const BOB_AMOUNT := 0.032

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
var crouching := false
var _crouch_toggled := false
var _crawl_toggled := false
var crawling := false
var sliding := false
var _slide_left := 0.0
var _slide_dir := Vector3.ZERO
## The ladder you're on, if any.
var climbing: Node3D = null
var _climb_rung := 0.0
## Mid-vault or climbing onto a ledge: the move plays out by itself.
var traversing := false
var lean := 0.0  # -1 left .. 1 right
var head_bob := true  # head bob and the dip on landing (a setting)
var _bob_phase := 0.0
var _bob_amount := 0.0
var _dip := 0.0
var _was_on_floor := true
var _fall_speed := 0.0
## Where footsteps land on the island's own ground (set by main).
var island: Island
## Your own body: seen in third person, only its shadow in first person.
var body_look: CharacterLook
var third_person := false
var base_fov := 75.0
var zoom := 1.0  # 1 normal; 2 holding the middle mouse button; 5 through binoculars
var binocular_view := false
var swimming := false
var gliding := false
var _glider: Node3D
## The sea's surface; the player swims below it (set from Island.SEA_LEVEL).
var water_level := Island.SEA_LEVEL
## Slots 0-8 are the hotbar, 9-26 the backpack.
var inventory := Inventory.new(HOTBAR + BACKPACK)
var selected := 0
## Where placed things and dropped goods go (set by main).
var placed_root: Node3D
var drops_root: Node3D
## Render layer for a point (indoors or out), so placed things are lit right.
var layer_for: Callable
var _held_slot := -1  # the hotbar slot the object in your hands came out of
var _hand_model: Node3D
var _hand_id := ""
var _lantern: OmniLight3D
var _ghost: Node3D
var _ghost_id := ""
var _ghost_ok := false
var _ghost_at := Vector3.ZERO
var _ghost_yaw := 0.0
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
	head.add_child(_ray)  # from the eyes, so it works the same in third person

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
	head.add_child(flashlight)

	_build_glider()
	body_look = CharacterLook.new().build(Color(0.86, 0.66, 0.5), Color(0.33, 0.42, 0.92), Color(0.2, 0.22, 0.3), Color(0.12, 0.08, 0.06))
	body_look.name = "Body"
	add_child(body_look)
	body_look.set_layers(1 | 2 | DayNight.OUTSIDE)
	body_look.set_shadow_only(true)
	inventory.changed.connect(_on_inventory_changed)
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
		elif event.is_action_pressed("map"):
			map_requested.emit()
		return

	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

	var motion := event as InputEventMouseMotion
	if motion and captured:
		var sensitivity := MOUSE_SENSITIVITY * sensitivity_scale / zoom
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

	var wheel := event as InputEventMouseButton
	if wheel and wheel.pressed and (wheel.button_index == MOUSE_BUTTON_WHEEL_UP or wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		select(posmod(selected + (-1 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else 1), HOTBAR))
		return
	for i in HOTBAR:
		if event.is_action_pressed("hotbar_%d" % (i + 1)):
			select(i)
			return
	if climbing and event.is_action_pressed("interact"):
		stop_climb()
		return
	if event.is_action_pressed("sleep") and is_on_bed():
		sleep_requested.emit()
	elif event.is_action_pressed("map"):
		map_requested.emit()
	elif event.is_action_pressed("tidy_up"):
		tidy_requested.emit()
	elif event.is_action_pressed("view_toggle"):
		set_third_person(not third_person)
	elif event.is_action_pressed("photo_mode"):
		photo_requested.emit()
	elif event.is_action_pressed("journal"):
		journal_requested.emit()
	elif event.is_action_pressed("planner"):
		planner_requested.emit()
	elif event.is_action_pressed("inventory"):
		_open_inventory()
	elif event.is_action_pressed("drop_item"):
		drop_selected()
	elif event.is_action_pressed("pocket"):
		pocket_held()
	elif event.is_action_pressed("rotate_item") and _ghost:
		_ghost_yaw += PI / 4.0
	elif event.is_action_pressed("hotbar_prev"):
		select(posmod(selected - 1, HOTBAR))
	elif event.is_action_pressed("hotbar_next"):
		select(posmod(selected + 1, HOTBAR))
	elif event.is_action_pressed("flashlight"):
		toggle_flashlight()
	elif event.is_action_pressed("crouch_toggle"):
		cycle_stance()
	elif event.is_action_pressed("throw") and held:
		throw_held()
	elif event.is_action_pressed("throw"):
		use_equipped()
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
		pocket(_e_target)  # mugs, books, dropped goods...: a tap pockets them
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
	# Game cases: a tap does nothing. Hold E to carry one (G pockets it then).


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


## repocket: it's going back into its slot (switching slots), not leaving it.
func _release_held(repocket := false) -> void:
	if held == null:
		return
	var body := held
	held = null
	if is_instance_valid(body):
		body.on_released(self)
		_ray.remove_exception(body)
	if _held_slot >= 0 and not repocket:
		var s: Variant = inventory.get_slot(_held_slot)
		if s != null and s.get("node") == body:
			inventory.set_slot(_held_slot, null)  # dropped, thrown, put somewhere: no longer in the pocket
	_held_slot = -1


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
	return head.global_transform * offset


# ---------------------------------------------------------------- sitting, flashlight

func sit(chair: Node) -> void:
	if held:
		drop_held()
	_crouch_toggled = false
	_crawl_toggled = false
	if crouching:
		_set_body_height(BODY_HEIGHT)
		crouching = false
		crawling = false
	head.position.y = EYE_HEIGHT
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
	set_gliding(false)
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

func did(what: String) -> void:
	did_something.emit(what)


func is_on_bed() -> bool:
	return seated_on != null and seated_on.get("style") == "bed"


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
	if not driving and not input_locked:
		_stick_look(delta)
	if driving:
		global_position = driving.seat_position() - Vector3(0, EYE_HEIGHT, 0)
		velocity = Vector3.ZERO
		_update_prompt()
		return
	if seated_on == null:
		_move(delta)
	else:
		_update_view(delta)
	_carry(delta)

	if _e_down and not _e_consumed:
		_e_down_time += delta
		if _e_down_time >= HOLD_TO_PICK_UP and _e_target is Pickable and is_instance_valid(_e_target) \
				and _e_target.can_pick_up() and _e_target == focused:
			pick_up(_e_target)
			_e_consumed = true
		elif _e_down_time >= HOLD_TO_PICK_UP and _e_target is Placeable and is_instance_valid(_e_target) \
				and _e_target == focused:
			pick_up_placed(_e_target)
			_e_consumed = true

	_update_focus()
	_update_ghost()
	_update_prompt()


func _move(delta: float) -> void:
	if traversing:
		_update_view(delta)
		return
	if climbing:
		_climb(delta)
		_update_view(delta)
		return
	_update_crouch(delta)
	var feet := global_position.y
	# In the sea: swim once the water's past your waist; wade out on the beach.
	if swimming:
		swimming = feet < water_level - SWIM_DEPTH + 0.25
	else:
		swimming = feet < water_level - SWIM_DEPTH
	if swimming:
		set_gliding(false)
		_end_slide()
		_swim(delta)
		_update_view(delta)
		return
	if gliding:
		_glide(delta)
		_update_view(delta)
		return

	var jump := not input_locked and Input.is_action_just_pressed("jump")
	if not is_on_floor():
		velocity.y -= gravity * delta
		_fall_speed = maxf(_fall_speed, -velocity.y)
		if jump:
			if not try_ledge():
				if velocity.y < 1.0 and can_glide():
					set_gliding(true)
	elif jump:
		if crouching:
			_crouch_toggled = false  # jump stands you up
			_crawl_toggled = false
		elif not try_ledge():
			velocity.y = JUMP_VELOCITY
	if traversing:
		return
	if not input_locked and Input.is_action_just_pressed("crouch") and can_slide():
		start_slide()

	var input_dir := Vector2.ZERO
	if not input_locked:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# Lean: hold Alt and press A or D to peek round a corner without stepping out.
	var lean_to := 0.0
	if not input_locked and Input.is_action_pressed("lean") and is_on_floor() and not sliding:
		lean_to = signf(input_dir.x)
		input_dir.x = 0.0
	lean = move_toward(lean, lean_to, delta * 5.0)

	var weight := clampf(ACCELERATION * delta, 0.0, 1.0)
	if sliding:
		_slide_left -= delta
		var t := clampf(_slide_left / SLIDE_TIME, 0.0, 1.0)
		var slide_speed := lerpf(CROUCH_SPEED, SLIDE_BOOST, t * t)
		velocity.x = _slide_dir.x * slide_speed
		velocity.z = _slide_dir.z * slide_speed
		if _slide_left <= 0.0 or not is_on_floor():
			_end_slide()
	else:
		var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
		var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
		if crawling:
			speed = CRAWL_SPEED
		elif crouching:
			speed = CROUCH_SPEED
		velocity.x = lerpf(velocity.x, direction.x * speed, weight)
		velocity.z = lerpf(velocity.z, direction.z * speed, weight)

	_was_on_floor = is_on_floor()
	move_and_slide()
	_push_rigid_bodies()
	if not _was_on_floor and is_on_floor():
		_landed(_fall_speed)
	if is_on_floor():
		_fall_speed = 0.0
	_footsteps()
	_update_view(delta)


## The right stick turns your head like the mouse does.
func _stick_look(delta: float) -> void:
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look == Vector2.ZERO:
		return
	look = look * look.length()  # gentle near the middle, fast at the edge
	var speed := STICK_LOOK_SPEED * sensitivity_scale * delta / zoom
	rotate_y(-look.x * speed)
	head.rotate_x(look.y * speed * (1.0 if invert_y else -1.0))
	var limit := deg_to_rad(MAX_PITCH_DEG)
	head.rotation.x = clampf(head.rotation.x, -limit, limit)


# ---------------------------------------------------------------- crouch, crawl, slide

## C (B on a pad): stand -> crouch -> crawl -> stand. Sprinting, it slides.
func cycle_stance() -> void:
	if can_slide():
		start_slide()
	elif _crawl_toggled:
		_crawl_toggled = false
		_crouch_toggled = false
	elif _crouch_toggled or crouching:
		_crawl_toggled = true
		_crouch_toggled = true
	else:
		_crouch_toggled = true


## 0 standing, 1 crouching, 2 crawling.
func _wanted_stance() -> int:
	if input_locked or seated_on or swimming or gliding or climbing:
		return 0
	if _crawl_toggled:
		return 2
	if _crouch_toggled or sliding or Input.is_action_pressed("crouch"):
		return 1
	return 0


func stance() -> int:
	return 2 if crawling else (1 if crouching else 0)


func _update_crouch(delta: float) -> void:
	var want := _wanted_stance()
	var now := stance()
	if want != now:
		var height: float = [BODY_HEIGHT, CROUCH_HEIGHT, CRAWL_HEIGHT][want]
		if want > now or _room_for_body(height):
			_set_body_height(height)
			crouching = want >= 1
			crawling = want == 2
		elif now == 2 and want == 0 and _room_for_body(CROUCH_HEIGHT):
			_set_body_height(CROUCH_HEIGHT)  # no room to stand: up to a crouch at least
			crouching = true
			crawling = false
	if seated_on == null:
		var eye: float = [EYE_HEIGHT, CROUCH_EYE, CRAWL_EYE][stance()]
		if sliding:
			eye -= 0.15
		head.position.y = move_toward(head.position.y, eye, delta * 4.0)


func _set_body_height(height: float) -> void:
	var capsule := _body_shape.shape as CapsuleShape3D
	capsule.height = height
	_body_shape.position.y = height / 2.0


## Nothing above you where your head would be if you stood up.
func _room_to_stand() -> bool:
	return _room_for_body(BODY_HEIGHT)


## Room for your body at `height` where you are now (or at `at`).
func _room_for_body(height: float, at: Variant = null) -> bool:
	var capsule := CapsuleShape3D.new()
	capsule.radius = BODY_RADIUS - 0.05
	capsule.height = maxf(height - 0.1, capsule.radius * 2.0)
	var base: Vector3 = global_position if at == null else at
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, base + Vector3(0, height / 2.0 + 0.05, 0))
	query.exclude = [get_rid()]
	if held:
		query.exclude.append(held.get_rid())
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func can_slide() -> bool:
	return is_on_floor() and not sliding and not crouching and not input_locked and seated_on == null \
		and Input.is_action_pressed("sprint") and Vector2(velocity.x, velocity.z).length() >= SLIDE_FROM_SPEED


## Sprint, then crouch: a slide that carries you on, slowing to a crouch.
func start_slide() -> void:
	sliding = true
	_slide_left = SLIDE_TIME
	_slide_dir = Vector3(velocity.x, 0, velocity.z).normalized()
	Sfx.play_at(self, "step_sand", -4.0, 0.7)


func _end_slide() -> void:
	sliding = false
	_slide_left = 0.0


# ---------------------------------------------------------------- vaulting and climbing ledges

## Jump in front of something waist- to head-high: climb up onto it, or vault
## over it if it's low and thin (a fence). Returns true if it did either.
func try_ledge() -> bool:
	if held or input_locked or seated_on or crawling:
		return false
	var ledge := find_ledge()
	if ledge.is_empty():
		return false
	_end_slide()
	var feet := global_position
	var path: Array[Vector3] = []
	var time := 0.0
	if ledge["kind"] == "vault":
		var top: Vector3 = ledge["top"]
		path = [feet, Vector3(top.x, top.y + 0.5, top.z), ledge["to"]]
		time = 0.55
	else:
		var to: Vector3 = ledge["to"]
		path = [feet, Vector3(feet.x, to.y + 0.25, feet.z), to]
		time = 0.3 + (to.y - feet.y) * 0.2
	_traverse(path, time, ledge["kind"] == "vault")
	return true


func find_ledge() -> Dictionary:
	var space := get_world_3d().direct_space_state
	var forward := -global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var feet := global_position
	var wall_at := -1.0
	for h: float in [0.35, 0.8, 1.3]:
		var hit := _cast(space, feet + Vector3(0, h, 0), feet + Vector3(0, h, 0) + forward * (BODY_RADIUS + 0.65))
		if not hit.is_empty():
			wall_at = Vector2(hit["position"].x - feet.x, hit["position"].z - feet.z).length()
			break
	if wall_at < 0.0:
		return {}
	# The top: look down just past the front face (thin things like fence rails too).
	var top := Vector3.ZERO
	var found := false
	for extra: float in [0.04, 0.15, 0.3]:
		var probe: Vector3 = feet + forward * (wall_at + extra) + Vector3(0, 2.3, 0)
		var down := _cast(space, probe, probe + Vector3(0, -2.3 + 0.3, 0))
		if down.is_empty() or (down["normal"] as Vector3).y < 0.7:
			continue
		var h: float = down["position"].y - feet.y
		if h >= 0.45 and h <= 2.0:
			top = down["position"]
			found = true
			break
	if not found:
		return {}
	var height := top.y - feet.y
	# Low and thin, with ground further down on the far side: vault over.
	if height <= 1.3:
		var far := feet + forward * (wall_at + 0.95) + Vector3(0, height + 0.3, 0)
		var land := _cast(space, far, far + Vector3(0, -(height + 3.0), 0))
		if not land.is_empty() and land["position"].y < top.y - 0.35 and _room_for_body(BODY_HEIGHT, land["position"]):
			return {"kind": "vault", "top": top, "to": land["position"]}
	# Otherwise up onto it, if there's room to stand (or crouch) on top.
	var onto := top + forward * 0.35 + Vector3(0, 0.03, 0)
	if _room_for_body(BODY_HEIGHT, onto) or _room_for_body(CROUCH_HEIGHT, onto):
		return {"kind": "mantle", "top": top, "to": onto}
	return {}


func _cast(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]
	if held:
		query.exclude.append(held.get_rid())
	return space.intersect_ray(query)


## Plays a climb or vault along a curve through `path`, ghosting through the
## obstacle on the way. Momentum carries on after a vault.
func _traverse(path: Array[Vector3], time: float, keep_going: bool) -> void:
	traversing = true
	_body_shape.disabled = true
	var forward := Vector3(velocity.x, 0, velocity.z)
	velocity = Vector3.ZERO
	Sfx.play_at(self, "throw", -8.0, 0.8 if keep_going else 0.6)
	var tween := create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(func(t: float) -> void:
		var eased := ease(t, -1.6)
		var a := path[0].lerp(path[1], eased)
		var b := path[1].lerp(path[2], eased)
		global_position = a.lerp(b, eased),
		0.0, 1.0, time)
	tween.tween_callback(func() -> void:
		global_position = path[2]
		_body_shape.disabled = false
		traversing = false
		_fall_speed = 0.0
		if keep_going:
			velocity = forward.normalized() * maxf(forward.length(), WALK_SPEED) if forward.length() > 0.1 else Vector3.ZERO
		_footstep_sound(-6.0))


# ---------------------------------------------------------------- ladders

func start_climb(ladder: Node3D) -> void:
	if held or climbing:
		return
	set_gliding(false)
	_end_slide()
	_crouch_toggled = false
	_crawl_toggled = false
	_set_body_height(BODY_HEIGHT)
	crouching = false
	crawling = false
	climbing = ladder
	velocity = Vector3.ZERO
	add_collision_exception_with(ladder)
	rotation.y = ladder.global_rotation.y  # face the ladder
	var start_y := clampf(global_position.y, ladder.bottom_y(), ladder.top_y())
	if global_position.y > ladder.top_y() - 0.2:
		start_y = ladder.top_y()  # getting on from the top
	global_position = ladder.climb_point(start_y)


func stop_climb(push_off := true) -> void:
	if climbing == null:
		return
	var ladder := climbing
	climbing = null
	if push_off:
		velocity = ladder.global_basis.z * 1.5
	remove_collision_exception_with.call_deferred(ladder)


func _climb(delta: float) -> void:
	var ladder := climbing
	if not is_instance_valid(ladder):
		climbing = null
		return
	if not input_locked and Input.is_action_just_pressed("jump"):
		stop_climb()
		return
	var up := 0.0
	if not input_locked:
		up = -Input.get_axis("move_forward", "move_back")
	var y := global_position.y + up * CLIMB_SPEED * delta
	_climb_rung += absf(up) * CLIMB_SPEED * delta
	if _climb_rung >= 0.32:
		_climb_rung = 0.0
		Sfx.play_at(self, "step_metal", -10.0, randf_range(0.9, 1.1))
	if up > 0.0 and y >= ladder.top_y():
		climbing = null
		remove_collision_exception_with.call_deferred(ladder)
		var top_point: Vector3 = ladder.top_exit()
		_traverse([global_position, Vector3(global_position.x, top_point.y + 0.3, global_position.z), top_point], 0.5, false)
		return
	if up < 0.0 and y <= ladder.bottom_y():
		global_position = ladder.climb_point(ladder.bottom_y())
		stop_climb(false)
		return
	velocity = Vector3.ZERO
	global_position = ladder.climb_point(clampf(y, ladder.bottom_y(), ladder.top_y()))


# ---------------------------------------------------------------- the view: bob, landing dip, lean

func _landed(fall_speed: float) -> void:
	if fall_speed < 2.5:
		return
	if head_bob:
		_dip = clampf((fall_speed - 2.0) * 0.035, 0.02, 0.28)
	_footstep_sound(clampf(-12.0 + fall_speed, -12.0, -2.0))
	if fall_speed > 7.0:
		Sfx.play_at(self, "thud", -6.0, 0.7)


func _update_view(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	var walking := is_on_floor() and not sliding and not traversing and not climbing and speed > 0.5
	var target := 0.0
	if head_bob and walking:
		target = BOB_AMOUNT * clampf(speed / WALK_SPEED, 0.5, 1.5) * (0.5 if crouching else 1.0)
		_bob_phase += delta * speed * 2.6
	_bob_amount = move_toward(_bob_amount, target, delta * 0.15)
	_dip = move_toward(_dip, 0.0, delta * (0.9 if _dip > 0.06 else 0.4))
	camera.position = Vector3(sin(_bob_phase) * _bob_amount * 0.6, sin(_bob_phase * 2.0) * _bob_amount - _dip, 0)
	# Lean: slide the head sideways (stopping short of walls) and tilt it.
	if not gliding:
		var side := 0.0
		if absf(lean) > 0.01:
			var dir := global_basis.x * signf(lean)
			var from := global_position + Vector3(0, head.position.y, 0)
			var hit := _cast(get_world_3d().direct_space_state, from, from + dir * (LEAN_DISTANCE + 0.2))
			var room := LEAN_DISTANCE
			if not hit.is_empty():
				room = maxf(0.0, from.distance_to(hit["position"]) - 0.2)
			side = clampf(lean * LEAN_DISTANCE, -room, room)
		head.position.x = side
		head.rotation.z = -lean * LEAN_ROLL
	_update_zoom(delta)
	if third_person:
		_place_chase_camera()
	_animate_body(delta)


func set_third_person(on: bool) -> void:
	third_person = on
	body_look.set_shadow_only(not on)
	if not on:
		camera.position = Vector3.ZERO
	_hand_id = "-"  # rebuild (or hide) the item in your hand
	_refresh_hand()
	view_changed.emit(on)


## Behind and a little over the shoulder; pulled in so walls don't get between.
func _place_chase_camera() -> void:
	var want := Vector3(0.45, 0.35, 3.2)
	var from := head.global_position
	var to := head.global_transform * want
	var hit := _cast(get_world_3d().direct_space_state, from, to)
	var dist := want.length()
	if not hit.is_empty():
		dist = maxf(0.3, from.distance_to(hit["position"]) - 0.25)
	camera.position = want.normalized() * dist


func _update_zoom(delta: float) -> void:
	var target := 1.0
	binocular_view = false
	if not input_locked and held == null and selected_id() == "binoculars" and Input.is_action_pressed("throw"):
		target = 5.0
		binocular_view = true
	elif not input_locked and Input.is_action_pressed("zoom"):
		target = 2.0
	zoom = move_toward(zoom, target, delta * 14.0)
	camera.fov = base_fov / zoom


func _animate_body(delta: float) -> void:
	body_look.visible = driving == null
	if not body_look.visible:
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	var pose := "stand"
	if swimming:
		pose = "swim"
	elif gliding:
		pose = "glide"
	elif climbing:
		pose = "climb"
	elif seated_on:
		pose = "sit"
	elif sliding:
		pose = "slide"
	elif crawling:
		pose = "crawl"
	elif crouching:
		pose = "crouch"
	elif not is_on_floor() and not traversing:
		pose = "fall"
	elif speed > 0.3:
		pose = "walk"
	body_look.animate(delta, pose, maxf(speed, 1.5 if pose == "climb" and absf(velocity.y) > 0.0 else speed), head.rotation.x, lean)


# ---------------------------------------------------------------- swimming

func _swim(delta: float) -> void:
	var input_dir := Vector2.ZERO
	var rise := 0.0
	if not input_locked:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if Input.is_action_pressed("jump"):
			rise = 1.0
		elif Input.is_action_pressed("crouch") or _crouch_toggled:
			rise = -1.0
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var speed := SWIM_SPRINT if Input.is_action_pressed("sprint") else SWIM_SPEED
	var weight := clampf(4.0 * delta, 0.0, 1.0)
	velocity.x = lerpf(velocity.x, direction.x * speed, weight)
	velocity.z = lerpf(velocity.z, direction.z * speed, weight)
	var float_feet := water_level - SWIM_FLOAT
	var feet := global_position.y
	var target_y := 0.0
	if rise > 0.0:
		target_y = 2.2 if feet < float_feet - 0.1 else clampf((float_feet - feet) * 3.0, -1.0, 1.0)
	elif rise < 0.0:
		target_y = -2.2
	else:
		target_y = clampf((float_feet - feet) * 2.0, -1.5, 1.5)  # bob back up to the surface
	velocity.y = lerpf(velocity.y, target_y, weight)
	move_and_slide()
	_step_travel += Vector2(velocity.x, velocity.z).length() * delta
	if _step_travel >= 1.6:
		_step_travel = 0.0
		Sfx.play_at(self, "drawer", -16.0, 0.45)  # a soft stroke through the water


func is_underwater() -> bool:
	return camera.global_position.y < water_level


# ---------------------------------------------------------------- gliding

func can_glide() -> bool:
	return inventory.count_of("paraglider") > 0 and not swimming and driving == null and seated_on == null


func set_gliding(on: bool) -> void:
	if on == gliding:
		return
	gliding = on
	_glider.visible = on
	if on:
		velocity.y = maxf(velocity.y, -2.0)
		Sfx.play_at(self, "throw", -6.0, 0.6)
	else:
		head.rotation.z = 0.0


func _glide(delta: float) -> void:
	if not input_locked and Input.is_action_just_pressed("jump"):
		set_gliding(false)
		return
	var push := 0.0
	var side := 0.0
	if not input_locked:
		push = -Input.get_axis("move_back", "move_forward")  # -1 forward, +1 back
		side = Input.get_axis("move_left", "move_right")
	var speed := GLIDE_SPEED
	var sink := GLIDE_SINK
	if push < -0.3:
		speed = GLIDE_FAST
		sink = GLIDE_FAST_SINK
	elif push > 0.3:
		speed = GLIDE_SLOW
		sink = GLIDE_SLOW_SINK
	var forward := -global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var wanted := forward * speed + global_basis.x * side * 2.5
	var weight := clampf(1.5 * delta, 0.0, 1.0)
	velocity.x = lerpf(velocity.x, wanted.x, weight)
	velocity.z = lerpf(velocity.z, wanted.z, weight)
	velocity.y = move_toward(velocity.y, -sink, gravity * delta)
	head.rotation.z = lerpf(head.rotation.z, -side * 0.12, weight * 2.0)
	move_and_slide()
	if is_on_floor() or global_position.y < water_level - SWIM_DEPTH:
		set_gliding(false)


## The canopy over your head: you see it when you look up.
func _build_glider() -> void:
	_glider = Node3D.new()
	_glider.name = "Glider"
	_glider.position = Vector3(0, BODY_HEIGHT + 2.6, -1.4)  # up and ahead: look up to see it
	_glider.visible = false
	var orange := Build.material(Color(1.0, 0.48, 0.24), 0.7)
	var yellow := Build.material(Color(1.0, 0.83, 0.3), 0.7)
	var cells := 9
	for k in cells:
		var t := (k - (cells - 1) / 2.0) / ((cells - 1) / 2.0)  # -1..1 across the wing
		var cell := Build.box_mesh(Vector3(0.95, 0.08, 1.3), orange if k % 2 == 0 else yellow,
			Vector3(t * 3.6, -absf(t) * absf(t) * 1.1, 0), Vector3(0, 0, -t * 0.55))
		cell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_glider.add_child(cell)
	var line_mat := Build.material(Color(0.12, 0.12, 0.14), 0.6)
	for t in [-1.0, -0.5, 0.5, 1.0]:
		var top := Vector3(t * 3.4, -absf(t) * absf(t) * 1.1, 0)
		var bottom := Vector3(t * 0.25, -(BODY_HEIGHT + 2.6) + 1.15, 1.4)
		var line := Build.box_mesh(Vector3(0.008, 0.008, top.distance_to(bottom)), line_mat, (top + bottom) / 2.0)
		line.basis = Basis.looking_at(top - bottom, Vector3.FORWARD)
		_glider.add_child(line)
	add_child(_glider)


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
		return "[E]  Stand up      [Z]  Sleep till morning" if is_on_bed() else "[E]  Stand up"
	if held == null and not _hand_id.is_empty():
		var tool_name := ItemDB.display_name(_hand_id).to_lower()
		if _ghost:
			return ("[LMB]  Place %s      [R]  Rotate" % tool_name) if _ghost_ok else "No room to put the %s here" % tool_name
		if focused and focused.has_method("accepts_tool") and focused.accepts_tool(_hand_id):
			return "%s      [LMB]  Use %s" % [focused.get_prompt(), tool_name]
		if focused:
			return focused.get_prompt()
		return ""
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
	if not is_on_floor() or sliding:
		return
	_step_travel += Vector2(velocity.x, velocity.z).length() * get_physics_process_delta_time()
	var stride := STEP_DISTANCE * (0.75 if crouching else 1.0) * (1.3 if Input.is_action_pressed("sprint") else 1.0)
	if _step_travel >= stride:
		_step_travel = 0.0
		_footstep_sound(-14.0 - (6.0 if crouching else 0.0))


func _footstep_sound(volume_db: float) -> void:
	var surface := surface_under()
	if surface.is_empty():
		return
	Sfx.play_at(self, "step_" + surface, volume_db, randf_range(0.9, 1.1))


## What you're standing on, for the footstep sound: grass, sand, road,
## stone (concrete, pavements, roofs), wood (floors, decks, fences) or
## water (wading in the shallows).
func surface_under() -> String:
	var hit := _cast(get_world_3d().direct_space_state, global_position + Vector3(0, 0.3, 0), global_position + Vector3(0, -0.6, 0))
	if hit.is_empty():
		return ""
	var spot: Vector3 = hit["position"]
	if spot.y < water_level + 0.05:
		return "water"
	var thing: Object = hit["collider"]
	var thing_name := str((thing as Node).name) if thing is Node else ""
	if thing_name == "Terrain":
		if Island.road_distance(Vector2(spot.x, spot.z)) < Island.ROAD_HALF_WIDTH:
			return "road"
		return "sand" if spot.y < water_level + 1.3 else "grass"
	if thing is Placeable or thing is Ladder:
		return "wood"
	for word in ["Garage", "Porch", "Pavement", "Station", "Roof", "Kiosk", "Concrete", "Car"]:
		if thing_name.contains(word):
			return "stone"
	if thing is VehicleBody3D:
		return "stone"
	return "wood"  # floors, decks, benches, fences, furniture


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


# ---------------------------------------------------------------- inventory

func selected_slot() -> Variant:
	return inventory.get_slot(selected)


## The selected slot's item id ("" if empty, "object" for a pocketed object).
func selected_id() -> String:
	var s: Variant = selected_slot()
	return "" if s == null else str(s["id"])


## The selected slot's data (the watering can's water...). Changes stick.
func selected_data() -> Dictionary:
	var s: Variant = selected_slot()
	if s == null:
		return {}
	if not s.has("data"):
		s["data"] = {}
	return s["data"]


func consume_selected(n := 1) -> void:
	inventory.take(selected, n)


## Goods into the backpack; whatever doesn't fit lands at your feet.
## Returns how many didn't fit.
func give(id: String, n := 1, data := {}) -> int:
	var left := inventory.add(id, n, data, selected)
	if left > 0:
		_drop_goods(id, left, data)
		toast("Backpack full: dropped %d %s." % [left, ItemDB.display_name(id).to_lower()])
	return left


func toast(text: String) -> void:
	toast_requested.emit(text)


func open_container(container: Inventory, title: String) -> void:
	inventory_requested.emit(container, title)


## Tap E on a small thing: into the backpack. Full: carried in your hands.
func pocket(body: Pickable) -> void:
	if body == null or not body.can_pick_up():
		return
	if body is ItemPickup:
		var pickup := body as ItemPickup
		var left := inventory.add(pickup.item_id, pickup.count, pickup.data, selected)
		if left == pickup.count:
			toast("Backpack full.")
			return
		Sfx.play_at(body, "pickup", -6.0)
		if left == 0:
			pickup.queue_free()
		else:
			pickup.count = left
		return
	if held:
		return
	if inventory.add_object(body, selected):
		Sfx.play_at(self, "pickup", -6.0)
		did("pocket")
		if body.has_method("set_focused"):
			body.set_focused(false)
		_refresh_hand()
	else:
		toast("Backpack full: carrying it instead.")
		pick_up(body)


## G: what you're carrying goes into the backpack.
func pocket_held() -> void:
	if held == null:
		return
	var body := held
	if _held_slot >= 0:
		_release_held(true)
		Inventory.stash(body)
		hotbar_changed.emit()
		return
	if body is ItemPickup:
		_release_held()
		pocket(body)
		return
	_release_held()
	if not inventory.add_object(body, selected):
		toast("Backpack full.")
		pick_up(body)


func select(index: int) -> void:
	index = clampi(index, 0, HOTBAR - 1)
	var same := index == selected
	# Whatever came out of the old slot goes back in.
	if held and _held_slot >= 0:
		var body := held
		_release_held(true)
		Inventory.stash(body)
		if same:  # pressing the slot's key again puts the object away
			hotbar_changed.emit()
			return
	selected = index
	_take_out_object()
	_refresh_hand()
	hotbar_changed.emit()


## Selecting a slot with a real object in it brings it out into your hands.
func _take_out_object() -> void:
	var s: Variant = selected_slot()
	if held or s == null or s["id"] != "object":
		return
	var body: Pickable = s["node"]
	Inventory.unstash(body, hold_point())
	if layer_for.is_valid():
		Placeable.apply_layer(body, layer_for.call(global_position))
	pick_up(body)
	_held_slot = selected


## LMB with nothing carried: use the selected item.
func use_equipped() -> void:
	var id := selected_id()
	if id.is_empty() or id == "object":
		return
	match ItemDB.kind(id):
		"place":
			if _ghost and _ghost_ok:
				_place_selected()
		"tool":
			if id == "fishing_rod":
				fishing_requested.emit()
			elif id == "letter" or id == "postcard":
				letter_requested.emit(selected_data())
				did("read_letter")
			elif focused and focused.has_method("use_tool") and focused.use_tool(id, self):
				hotbar_changed.emit()
				did("tool:" + id)
		"stack":
			if ItemDB.INEDIBLE.has(id):
				toast("You can't eat that.")
				return
			consume_selected(1)
			Sfx.play_at(self, "pickup", -10.0, 0.7)
			toast("Tasty.")


## Q drops one of the selected goods (Shift+Q the whole stack), or what you carry.
func drop_selected() -> void:
	if held:
		drop_held()
		return
	var s: Variant = selected_slot()
	if s == null:
		return
	var n := int(s["count"]) if Input.is_action_pressed("sprint") else 1
	var data: Dictionary = s.get("data", {})
	var id := str(s["id"])
	inventory.take(selected, n)
	_drop_goods(id, n, data)


func _drop_goods(id: String, n: int, data: Dictionary) -> void:
	var root: Node = drops_root if drops_root else get_parent()
	var pickup := ItemPickup.make(id, n, data)
	root.add_child(pickup)
	pickup.global_position = camera.global_transform * Vector3(0, -0.3, -0.8)
	pickup.linear_velocity = -camera.global_basis.z * 2.0 + velocity * 0.5
	if layer_for.is_valid():
		Placeable.apply_layer(pickup, layer_for.call(global_position))


## Hold E on something you put down: back into the backpack.
func pick_up_placed(placed: Placeable) -> void:
	var blocker := placed.pick_up_blocker()
	if not blocker.is_empty():
		toast(blocker)
		return
	if not inventory.has_room_for(placed.item_id):
		toast("Backpack full.")
		return
	inventory.add(placed.item_id, 1, {}, selected)
	Sfx.play_at(placed, "pickup", -4.0)
	placed.queue_free()
	clear_focus()


func _open_inventory() -> void:
	if focused and focused.get("contents") is Inventory:
		open_container(focused.contents, focused.get("title"))
		if focused.get("title") == "Starter crate":
			did("open_starter")
		elif focused.name == "Mailbox":
			did("open_mailbox")
	elif focused and focused.is_in_group("car"):
		open_container(focused.boot, "Car boot")
	else:
		open_container(null, "")


func _on_inventory_changed() -> void:
	# A slot's object left it some other way (put in the console...).
	if _held_slot >= 0:
		var s: Variant = inventory.get_slot(_held_slot)
		if s == null or s.get("node") != held:
			_held_slot = -1
	_refresh_hand()
	hotbar_changed.emit()


# ---------------------------------------------------------------- in your hand

## The selected tool or goods, shown low on the right. Objects come out for real.
func _refresh_hand() -> void:
	var id := selected_id()
	if held or seated_on or driving or gliding or swimming or third_person or id == "object":
		id = ""
	if id == _hand_id:
		return
	_hand_id = id
	if _hand_model:
		_hand_model.queue_free()
		_hand_model = null
	if _lantern:
		_lantern.queue_free()
		_lantern = null
	if id.is_empty():
		return
	_hand_model = ItemDB.model(id)
	_hand_model.position = HAND_POSITION
	_hand_model.rotation = Vector3(0.15, -0.5, 0)
	_hand_model.scale = Vector3.ONE * (0.9 if ItemDB.kind(id) == "place" else 0.5)
	Placeable.apply_layer(_hand_model, 1 | 2 | DayNight.OUTSIDE)
	for mesh: GeometryInstance3D in _hand_model.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(_hand_model)
	if id == "lantern":
		_lantern = OmniLight3D.new()
		_lantern.name = "Lantern"
		_lantern.position = HAND_POSITION + Vector3(0, 0.12, 0.1)
		_lantern.light_color = Color(1.0, 0.82, 0.5)
		_lantern.light_energy = 1.6
		_lantern.omni_range = 9.0
		camera.add_child(_lantern)


func is_lantern_lit() -> bool:
	return _lantern != null


# ---------------------------------------------------------------- placing

func _update_ghost() -> void:
	_refresh_hand()
	var id := selected_id()
	var placing := held == null and seated_on == null and driving == null and ItemDB.kind(id) == "place" and id != "object"
	if not placing:
		if _ghost:
			_ghost.queue_free()
			_ghost = null
			_ghost_id = ""
		return
	if id != _ghost_id:
		if _ghost:
			_ghost.queue_free()
		_ghost = _make_ghost(id)
		_ghost_id = id
		get_parent().add_child(_ghost)
	var space := get_world_3d().direct_space_state
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * PLACE_REACH)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7:
		_ghost.visible = false
		_ghost_ok = false
		return
	_ghost.visible = true
	_ghost_at = hit["position"]
	var yaw := rotation.y + PI + _ghost_yaw
	_ghost.global_position = _ghost_at
	_ghost.rotation = Vector3(0, yaw, 0)
	_ghost_ok = _room_for(id, _ghost_at, yaw)
	var mat: StandardMaterial3D = _ghost.get_meta("material")
	mat.albedo_color = Color(0.4, 1.0, 0.55, 0.4) if _ghost_ok else Color(1.0, 0.35, 0.3, 0.4)


func _make_ghost(id: String) -> Node3D:
	var ghost := Node3D.new()
	ghost.name = "PlacementGhost"
	var look := Placeable.create(id)
	for child in look.get_children():
		look.remove_child(child)
		if child is CollisionShape3D:
			child.free()
		else:
			ghost.add_child(child)
	look.free()
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.4, 1.0, 0.55, 0.4)
	ghost.set_meta("material", mat)
	for mesh: GeometryInstance3D in ghost.find_children("*", "GeometryInstance3D", true, false):
		mesh.material_override = mat
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for light: Light3D in ghost.find_children("*", "Light3D", true, false):
		light.visible = false
	Placeable.apply_layer(ghost, 1 | 2 | DayNight.OUTSIDE)
	return ghost


## Nothing solid where the thing would stand (the floor it stands on aside).
func _room_for(id: String, at: Vector3, yaw: float) -> bool:
	var size: Vector3 = Placeable.footprint_of(id)
	var box := BoxShape3D.new()
	box.size = size - Vector3(0.04, 0.04, 0.04)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, size.y / 2.0 + 0.05, 0))
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _place_selected() -> void:
	var id := selected_id()
	var placed := Placeable.create(id)
	if placed == null:
		return
	var root: Node = placed_root if placed_root else get_parent()
	root.add_child(placed)
	placed.global_position = _ghost_at
	placed.rotation.y = _ghost.rotation.y
	if layer_for.is_valid():
		Placeable.apply_layer(placed, layer_for.call(_ghost_at))
	consume_selected(1)
	Sfx.play_at(placed, "thud", -6.0, 0.9)


## Before the backpack window opens: an object out of a slot goes back in.
func release_held_into_pocket() -> void:
	if held and _held_slot >= 0:
		var body := held
		_release_held(true)
		Inventory.stash(body)


## Drops a whole slot (from the backpack window) in front of you.
func drop_from(inv: Inventory, index: int) -> void:
	var s: Variant = inv.pop(index)
	if s == null:
		return
	if s["id"] == "object":
		var body: Pickable = s["node"]
		Inventory.unstash(body, camera.global_transform * Vector3(0, -0.3, -0.9))
		if layer_for.is_valid():
			Placeable.apply_layer(body, layer_for.call(global_position))
	else:
		_drop_goods(s["id"], int(s["count"]), s.get("data", {}))
