extends AnimatableBody3D
## The garage's roller door (Poly Haven's rollershutter_door, CC0). E rolls it
## up into the lintel or back down. The node sits at the top of the opening and
## the door hangs below it, so rolling up is shrinking its height.

const ROLL_TIME := 1.6

var is_open := false
var _tween: Tween
var _door_height := 2.5
var _width := 3.0
var _shutter: Node3D
var _shape := BoxShape3D.new()
var _collision := CollisionShape3D.new()


func setup(width: float, height: float) -> void:
	name = "GarageDoor"
	_door_height = height
	_width = width
	sync_to_physics = true
	_shutter = Materials.model("rollershutter_door")
	add_child(_shutter)
	_collision.shape = _shape
	add_child(_collision)
	_set_closed_amount(1.0)


## 1 = fully down, 0 = rolled up.
func _set_closed_amount(amount: float) -> void:
	var height := maxf(0.06, _door_height * amount)
	_shutter.scale = Vector3(_width / 1.08, height / 2.4, 1.0)
	_shutter.position = Vector3(0, -height, 0.0)
	_shape.size = Vector3(_width, height, 0.12)
	_collision.position = Vector3(0, -height / 2.0, 0)


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	return "[E]  Close the garage" if is_open else "[E]  Open the garage"


func use(_player: Node) -> void:
	is_open = not is_open
	Sfx.play_at(self, "door_open" if is_open else "door_close")
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var from := _shutter.scale.y * 2.4 / _door_height
	_tween.tween_method(_set_closed_amount, from, 0.0 if is_open else 1.0, ROLL_TIME)
