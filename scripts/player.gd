extends CharacterBody3D
## First-person controller: mouse look, WASD, sprint, jump, pushes loose
## physics objects, and tells main.gd which interactable it is looking at.
## The node's origin sits at the player's feet.

signal focus_changed(target: Node)
signal interacted(target: Node)
signal remove_requested(target: Node)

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

## Set by main.gd while a dialog is open: no looking, moving or interacting.
var input_locked := false
var focused: Node = null

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var head: Node3D
var camera: Camera3D
var _ray: RayCast3D


func _ready() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = BODY_RADIUS
	capsule.height = BODY_HEIGHT
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = BODY_HEIGHT / 2.0
	add_child(collision)

	head = Node3D.new()
	head.name = "Head"
	head.position.y = EYE_HEIGHT
	add_child(head)

	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 75.0
	camera.current = true
	head.add_child(camera)

	# Walls and crates block the ray, so you can't use a game through a wall.
	_ray = RayCast3D.new()
	_ray.name = "InteractRay"
	_ray.target_position = Vector3(0.0, 0.0, -INTERACT_DISTANCE)
	_ray.add_exception(self)
	camera.add_child(_ray)

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if input_locked:
		return

	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

	var motion := event as InputEventMouseMotion
	if motion and captured:
		rotate_y(-motion.relative.x * MOUSE_SENSITIVITY)
		head.rotate_x(-motion.relative.y * MOUSE_SENSITIVITY)
		var limit := deg_to_rad(MAX_PITCH_DEG)
		head.rotation.x = clampf(head.rotation.x, -limit, limit)
		return

	if event.is_action_pressed("toggle_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if captured else Input.MOUSE_MODE_CAPTURED
		return

	var click := event as InputEventMouseButton
	if click and click.pressed and not captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return

	if focused == null or not captured:
		return
	if event.is_action_pressed("interact"):
		interacted.emit(focused)
	elif event.is_action_pressed("remove_game"):
		remove_requested.emit(focused)


func _physics_process(delta: float) -> void:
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
	_update_focus()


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
		if collider and collider.is_in_group("interactable") and not collider.is_queued_for_deletion():
			hit = collider

	if hit == focused:
		return
	if focused != null and focused.has_method("set_focused"):
		focused.set_focused(false)
	focused = hit
	if focused != null and focused.has_method("set_focused"):
		focused.set_focused(true)
	focus_changed.emit(focused)


func _push_rigid_bodies() -> void:
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var body := collision.get_collider() as RigidBody3D
		if body == null:
			continue
		var push := -collision.get_normal()
		push.y = 0.0  # never launch a crate upward by standing on it
		if push.length_squared() > 0.0:
			body.apply_central_impulse(push.normalized() * PUSH_STRENGTH)
