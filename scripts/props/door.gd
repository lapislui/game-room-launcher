extends AnimatableBody3D
## A door panel hanging on a hinge. The hinge is this node's parent (a Node3D at
## the door's edge); E swings the hinge open or shut. Being an AnimatableBody3D,
## the swinging panel pushes crates and the player out of the way.

const OPEN_ANGLE := 1.75  # radians, about 100 degrees
const SWING_TIME := 0.6
var size := Vector3(0.06, 2.15, 1.18)

var is_open := false
var _tween: Tween


## Builds the panel and handles. Call before adding to the tree.
func setup(width := 1.18, height := 2.15) -> void:
	name = "DoorPanel"
	size = Vector3(0.06, height, width)
	sync_to_physics = true
	position = Vector3(0.0, size.y / 2.0, size.z / 2.0)
	var wood := Build.material(Color(0.2, 0.2, 0.24), 0.6)
	Build.add_box(self, size, Vector3.ZERO, wood)
	var metal := Build.material(Color(0.8, 0.8, 0.82), 0.3, 0.8)
	for side in [-1.0, 1.0]:
		Build.add_box(self, Vector3(0.05, 0.04, 0.14), Vector3(side * 0.06, 0.0, size.z / 2.0 - 0.15), metal, false)


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	return "[E]  Close door" if is_open else "[E]  Open door"


func use(_player: Node) -> void:
	is_open = not is_open
	Sfx.play_at(self, "door_open" if is_open else "door_close")
	var hinge := get_parent() as Node3D
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(hinge, "rotation:y", OPEN_ANGLE if is_open else 0.0, SWING_TIME)
