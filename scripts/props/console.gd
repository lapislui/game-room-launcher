extends StaticBody3D
## The game console on the desk. Carry a game case here and press E, or throw
## one at it: the case slides into the slot, the game launches, and the case
## floats back to its pedestal.

signal game_inserted(case_body: Pickable)

const BODY_SIZE := Vector3(0.5, 0.12, 0.36)
const RETURN_DELAY := 1.4

var _busy := false
var _slot_light: StandardMaterial3D


## Front (+Z) faces the player. Call before adding to the tree.
func setup() -> void:
	name = "Console"
	Build.add_box(self, BODY_SIZE, Vector3(0, BODY_SIZE.y / 2.0, 0), Build.material(Color(0.1, 0.1, 0.12), 0.35))
	_slot_light = Build.glow_material(Color(0.3, 0.7, 1.0), 1.2)
	Build.add_box(self, Vector3(0.36, 0.012, 0.03), Vector3(0, BODY_SIZE.y + 0.001, 0.0), _slot_light, false)
	Build.add_box(self, Vector3(0.03, 0.02, 0.01), Vector3(0.2, 0.06, BODY_SIZE.z / 2.0), Build.glow_material(Color(0.2, 1.0, 0.4)), false)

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
	return "Carry a game case here (hold E on one) and press E to play it"


func is_busy() -> bool:
	return _busy


func insert(case_body: Pickable) -> void:
	if _busy or case_body == null or case_body.get("kind") != "game":
		return
	_busy = true
	case_body.freeze = true
	case_body.linear_velocity = Vector3.ZERO
	case_body.angular_velocity = Vector3.ZERO

	# Upright, title facing the player, then slide down into the slot.
	var above := Transform3D(global_basis.orthonormalized(), to_global(Vector3(0, BODY_SIZE.y + 0.5, 0)))
	var inside := Transform3D(global_basis.orthonormalized(), to_global(Vector3(0, BODY_SIZE.y + 0.12, 0)))
	var tween := create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(case_body, "global_transform", above, 0.35)
	tween.tween_property(case_body, "global_transform", inside, 0.3)
	tween.tween_callback(func() -> void:
		Sfx.play_at(self, "chime")
		game_inserted.emit(case_body)
	)
	tween.tween_interval(RETURN_DELAY)
	tween.tween_callback(func() -> void:
		case_body.return_home()
		_busy = false
	)


func _on_body_entered(body: Node3D) -> void:
	if body is Pickable and body.get("kind") == "game" and not body.held and not body.freeze:
		insert(body)
