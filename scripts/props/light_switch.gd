extends StaticBody3D
## A wall light switch. E flips it; main.gd turns the lights in `light_group` on or off.

signal toggled(light_group: String, is_on: bool)

var light_group := ""
var is_on := true
var _lever: Node3D


## The switch's front (+Z) should face into the room. Call before adding to the tree.
func setup(group_name: String) -> void:
	light_group = group_name
	Build.add_box(self, Vector3(0.1, 0.16, 0.02), Vector3.ZERO, Build.material(Color(0.92, 0.9, 0.85), 0.5))
	_lever = Node3D.new()
	_lever.position = Vector3(0, 0, 0.012)
	_lever.add_child(Build.box_mesh(Vector3(0.025, 0.06, 0.02), Build.material(Color(0.95, 0.95, 0.95), 0.4), Vector3(0, 0, 0.01)))
	add_child(_lever)
	_update_lever()


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	return "[E]  Turn lights off" if is_on else "[E]  Turn lights on"


func use(_player: Node) -> void:
	is_on = not is_on
	_update_lever()
	Sfx.play_at(self, "click")
	toggled.emit(light_group, is_on)


func _update_lever() -> void:
	_lever.rotation.x = -0.4 if is_on else 0.4
