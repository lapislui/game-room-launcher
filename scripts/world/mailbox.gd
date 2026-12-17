extends StaticBody3D
## The mailbox at the front gate. Things arrive in it: a case for each new
## game the launcher finds on your PC, a care package every morning, and
## now and then a letter or a postcard. The red flag is up while there's
## something inside. E (or Tab) opens it like a crate.

const SLOTS := 9

var flag: MeshInstance3D
var contents := Inventory.new(SLOTS)
var title := "Mailbox"


func _init() -> void:
	name = "Mailbox"
	var wood := Materials.surface("fence_wood")
	var metal := Build.material(Color(0.12, 0.2, 0.45), 0.4, 0.6)
	add_child(Build.box_mesh(Vector3(0.1, 1.05, 0.1), wood, Vector3(0, 0.52, 0)))
	add_child(Build.box_mesh(Vector3(0.28, 0.26, 0.5), metal, Vector3(0, 1.17, 0)))
	add_child(Build.box_shape(Vector3(0.3, 1.3, 0.5), Vector3(0, 0.65, 0)))
	flag = Build.box_mesh(Vector3(0.02, 0.22, 0.08), Build.material(Color(0.85, 0.1, 0.1), 0.5), Vector3(0.16, 1.2, 0.1))
	add_child(flag)
	contents.changed.connect(_show_flag)
	_show_flag()


func _ready() -> void:
	add_to_group("interactable")


func is_empty() -> bool:
	for i in contents.size():
		if not contents.is_empty_slot(i):
			return false
	return true


func get_prompt() -> String:
	if is_empty():
		return "Mailbox: nothing today"
	return "Mailbox: you've got post!      [E]  Open"


func use(player: Node) -> void:
	player.open_container(contents, title)
	player.did("open_mailbox")


## Flag up while there's post; down (lying flat) when it's empty.
func _show_flag() -> void:
	if flag == null:
		return
	var up := not is_empty()
	flag.position = Vector3(0.16, 1.2 if up else 1.12, 0.1 if up else 0.18)
	flag.rotation.x = 0.0 if up else PI / 2.0
