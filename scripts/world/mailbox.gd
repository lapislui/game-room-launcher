extends StaticBody3D
## The mailbox at the front gate. New games will arrive here as parcels in a
## later phase; for now it just says it's empty.

var flag: MeshInstance3D


func _init() -> void:
	name = "Mailbox"
	var wood := Materials.surface("fence_wood")
	var metal := Build.material(Color(0.12, 0.2, 0.45), 0.4, 0.6)
	add_child(Build.box_mesh(Vector3(0.1, 1.05, 0.1), wood, Vector3(0, 0.52, 0)))
	add_child(Build.box_mesh(Vector3(0.28, 0.26, 0.5), metal, Vector3(0, 1.17, 0)))
	add_child(Build.box_shape(Vector3(0.3, 1.3, 0.5), Vector3(0, 0.65, 0)))
	flag = Build.box_mesh(Vector3(0.02, 0.22, 0.08), Build.material(Color(0.85, 0.1, 0.1), 0.5), Vector3(0.16, 1.2, 0.1))
	add_child(flag)


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	return "Mailbox: nothing today"
