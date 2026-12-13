extends CharacterBody3D
## First-person controller: mouse look, WASD, sprint, jump,
## and it pushes loose physics objects it walks into.
## The node's origin sits at the player's feet.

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

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var head: Node3D
var camera: Camera3D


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

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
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


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	var weight := clampf(ACCELERATION * delta, 0.0, 1.0)
	velocity.x = lerpf(velocity.x, direction.x * speed, weight)
	velocity.z = lerpf(velocity.z, direction.z * speed, weight)

	move_and_slide()
	_push_rigid_bodies()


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
