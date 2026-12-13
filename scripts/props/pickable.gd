class_name Pickable
extends RigidBody3D
## Anything the player can pick up, carry, drop and throw.
## Subclasses can override get_held_prompt() and use_held() to do something
## while carried (right mouse button), like the TV remote.

var display_name := "object"
var held := false
## Where return_home() puts it back. Captured when it first enters the tree.
var home_transform: Transform3D
var _home_set := false
var _saved_gravity := 1.0
var _saved_angular_damp := 0.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("pickable")
	if not _home_set:
		home_transform = global_transform
		_home_set = true


func can_pick_up() -> bool:
	return true


func get_prompt() -> String:
	return "[E]  Pick up %s" % display_name


## Extra hint shown while carried, e.g. "[RMB]  Change channel". Empty = none.
func get_held_prompt() -> String:
	return ""


func on_picked_up(player: PhysicsBody3D) -> void:
	held = true
	freeze = false
	sleeping = false
	_saved_gravity = gravity_scale
	_saved_angular_damp = angular_damp
	gravity_scale = 0.0
	angular_damp = 6.0
	add_collision_exception_with(player)


func on_released(player: PhysicsBody3D) -> void:
	held = false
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


func _physics_process(_delta: float) -> void:
	if global_position.y < -10.0:  # fell out of the world somehow
		return_home(0.0)
