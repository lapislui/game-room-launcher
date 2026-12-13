extends StaticBody3D
## A chair. E sits you down facing its front (+Z); E again stands you up.

const SEAT_HEIGHT := 0.47
const SEATED_EYE_HEIGHT := 1.15


## Call before adding to the tree.
func setup() -> void:
	name = "Chair"
	var wood := Build.material(Color(0.42, 0.28, 0.18), 0.7)
	var cushion := Build.material(Color(0.2, 0.35, 0.55), 0.9)
	Build.add_box(self, Vector3(0.5, 0.06, 0.5), Vector3(0, SEAT_HEIGHT - 0.03, 0), wood)
	Build.add_box(self, Vector3(0.46, 0.04, 0.46), Vector3(0, SEAT_HEIGHT + 0.02, 0), cushion, false)
	Build.add_box(self, Vector3(0.5, 0.5, 0.05), Vector3(0, SEAT_HEIGHT + 0.25, -0.23), wood)
	for x in [-0.22, 0.22]:
		for z in [-0.22, 0.22]:
			Build.add_box(self, Vector3(0.04, SEAT_HEIGHT - 0.06, 0.04), Vector3(x, (SEAT_HEIGHT - 0.06) / 2.0, z), wood)


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	return "[E]  Sit down"


func use(player: Node) -> void:
	Sfx.play_at(self, "sit")
	player.sit(self)


## Where the player's feet go so their eyes end up at seated height.
func get_seat_feet() -> Vector3:
	var p := global_position
	p.y += SEATED_EYE_HEIGHT - 1.6
	return p


func get_seat_yaw() -> float:
	# The player looks down its own -Z; the chair faces +Z, so turn around.
	return global_rotation.y + PI


func get_stand_point() -> Vector3:
	var front := global_transform.basis.z.normalized()
	var p := global_position + front * 0.75
	p.y = global_position.y + 0.05
	return p
