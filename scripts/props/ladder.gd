class_name Ladder
extends StaticBody3D
## A ladder leaning on a wall. E to get on, W/S up and down, Space or E lets
## go; at the top you climb off onto whatever's up there (the garage roof).
## Built standing at its origin, rising along +Y, with the wall behind it
## (towards -Z); the climber stands on the +Z side.

const WIDTH := 0.5
const STAND_OFF := 0.42  # how far from the ladder the climber's feet are

var height := 3.4
## Where your feet are when you've climbed as high as you can (local Y).
var top_feet := 2.45
## Where you step off at the top (local), over the top of the wall.
var exit_point := Vector3(0, 3.17, -0.9)


func setup(ladder_height: float, feet_top: float, exit_local: Vector3) -> void:
	name = "Ladder"
	height = ladder_height
	top_feet = feet_top
	exit_point = exit_local
	var metal := Build.material(Color(0.72, 0.74, 0.78), 0.35, 0.8)
	for x in [-WIDTH / 2.0, WIDTH / 2.0]:
		add_child(Build.box_mesh(Vector3(0.05, height, 0.06), metal, Vector3(x, height / 2.0, 0)))
		add_child(Build.box_shape(Vector3(0.05, height, 0.06), Vector3(x, height / 2.0, 0)))
	var rungs := int(height / 0.3)
	for k in range(1, rungs + 1):
		add_child(Build.box_mesh(Vector3(WIDTH, 0.035, 0.035), metal, Vector3(0, k * 0.3, 0)))
	add_child(Build.box_mesh(Vector3(0.07, 0.05, 0.09), Build.material(Color(0.1, 0.1, 0.1), 0.9), Vector3(-WIDTH / 2.0, 0.025, 0)))
	add_child(Build.box_mesh(Vector3(0.07, 0.05, 0.09), Build.material(Color(0.1, 0.1, 0.1), 0.9), Vector3(WIDTH / 2.0, 0.025, 0)))


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("ladder")


func get_prompt() -> String:
	return "[E]  Climb the ladder"


func use(player: Node) -> void:
	player.start_climb(self)


func bottom_y() -> float:
	return global_position.y


func top_y() -> float:
	return global_position.y + top_feet


## Where the climber's feet go at height `y`.
func climb_point(y: float) -> Vector3:
	var p := global_transform * Vector3(0, 0, STAND_OFF)
	return Vector3(p.x, y, p.z)


func top_exit() -> Vector3:
	return global_transform * exit_point
