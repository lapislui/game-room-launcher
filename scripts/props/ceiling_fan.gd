extends Node3D
## Poly Haven's ceiling fan (CC0), turning slowly. Hangs from its origin.

const TURN_SPEED := 2.4  # radians per second

var _fan: Node3D


func _ready() -> void:
	_fan = Materials.model("ceiling_fan")
	add_child(_fan)
	Materials.no_shadows(_fan)  # the room light sits right under the blades


func _process(delta: float) -> void:
	_fan.rotate_y(TURN_SPEED * delta)
