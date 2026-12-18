class_name GardenBench
extends StaticBody3D
## A painted wooden bench in the garden, by the path to the front door. Sit
## on it with E. Townspeople bringing you a reminder wait on one from the
## heads-up, so they're a few steps from your door when it's time (any bench
## you place in the yard works for that too: both are in the "bench" group).
## The seat faces the bench's +Z.


func _init() -> void:
	name = "GardenBench"
	add_to_group("bench")
	add_child(Materials.model("painted_wooden_bench"))
	add_child(Build.box_shape(Vector3(1.16, 0.45, 0.5), Vector3(0, 0.225, 0)))


func get_prompt() -> String:
	return "Garden bench      [E]  Sit"


func use(player: Node) -> void:
	player.sit(self)


func get_seat_feet() -> Vector3:
	var p := global_transform * Vector3(0, 0, 0.02)
	p.y += 1.15 - 1.6  # eyes about 1.15 m up when sat
	return p


func get_seat_yaw() -> float:
	return global_rotation.y + PI


func get_stand_point() -> Vector3:
	var p := global_transform * Vector3(0, 0, 0.75)
	p.y = global_position.y + 0.05
	return p
