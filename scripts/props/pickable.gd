class_name Pickable
extends RigidBody3D
## Anything the player can pick up, carry, drop and throw.
## Subclasses can override get_held_prompt() and use_held() to do something
## while carried (right mouse button), like the TV remote.

var display_name := "object"
var held := false
## Where it floats while carried, in camera space (low and ahead by default).
var hold_offset := Vector3(0.0, -0.32, -1.15)
## Carried things that turn their front (+Z) towards you, like a game case.
var face_camera := false
## Where return_home() puts it back. Captured when it first enters the tree.
var home_transform: Transform3D
var _home_set := false
## Held in place by something (a game case in the console): can't be picked
## up, and doesn't block the view ray, so looking at it focuses what holds it.
## The player carrying this, while held.
var holder: Node = null
var locked := false:
	set(value):
		locked = value
		if value:
			if collision_layer != 0:
				_saved_layer = collision_layer
			collision_layer = 0
		elif collision_layer == 0:
			collision_layer = _saved_layer
var _saved_layer := 1
var _saved_gravity := 1.0
var _saved_angular_damp := 0.0


const IMPACT_SPEED := 1.5  # m/s; slower touches are silent

var _last_impact_ms := 0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("pickable")
	# Thud when it lands or hits a wall.
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_on_body_entered)
	if not _home_set:
		home_transform = global_transform
		_home_set = true


func can_pick_up() -> bool:
	return not locked


func get_prompt() -> String:
	return "[E]  Pick up %s" % display_name


## Extra hint shown while carried, e.g. "[RMB]  Change channel". Empty = none.
func get_held_prompt() -> String:
	return ""


func on_picked_up(player: PhysicsBody3D) -> void:
	held = true
	holder = player
	freeze = false
	sleeping = false
	_saved_gravity = gravity_scale
	_saved_angular_damp = angular_damp
	gravity_scale = 0.0
	angular_damp = 6.0
	add_collision_exception_with(player)


func on_released(player: PhysicsBody3D) -> void:
	held = false
	holder = null
	gravity_scale = _saved_gravity
	angular_damp = _saved_angular_damp
	remove_collision_exception_with(player)


func is_home() -> bool:
	return global_position.distance_to(home_transform.origin) < 0.05


## Glides back to where it started and stays put (frozen) there.
func return_home(duration := 0.6) -> void:
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	if duration <= 0.0:
		global_transform = home_transform
		return
	var tween := create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "global_transform", home_transform, duration)


func _on_body_entered(_other: Node) -> void:
	var speed := linear_velocity.length()
	var now := Time.get_ticks_msec()
	if speed < IMPACT_SPEED or held or freeze or now - _last_impact_ms < 120:
		return
	_last_impact_ms = now
	var loudness := clampf(remap(speed, IMPACT_SPEED, 8.0, -18.0, 0.0), -18.0, 0.0)
	Sfx.play_at(self, "thud", loudness, clampf(1.6 - mass * 0.25, 0.7, 1.5))


func _physics_process(_delta: float) -> void:
	if global_position.y < -10.0:  # fell out of the world somehow
		return_home(0.0)
