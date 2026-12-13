extends StaticBody3D
## A bookcase for big libraries: 3 shelves of 4 smaller game cases each.
## The first 12 games get pedestals; everything after that goes on shelves.
## E on the shelf puts back any of its cases that were carried off.

const WIDTH := 2.4
const HEIGHT := 1.95
const DEPTH := 0.42
const PER_LEVEL := 4
const CASE_SCALE := 0.6
const BOARD_TOPS: Array[float] = [0.08, 0.72, 1.36]  # where cases stand, per level

var cases: Array[Pickable] = []


static func capacity() -> int:
	return BOARD_TOPS.size() * PER_LEVEL


## Front (+Z) faces into the room. Call before adding to the tree.
func setup() -> void:
	var wood := Build.material(Color(0.36, 0.25, 0.17), 0.7)
	var side_x := WIDTH / 2.0 - 0.02
	Build.add_box(self, Vector3(0.04, HEIGHT, DEPTH), Vector3(-side_x, HEIGHT / 2.0, 0), wood)
	Build.add_box(self, Vector3(0.04, HEIGHT, DEPTH), Vector3(side_x, HEIGHT / 2.0, 0), wood)
	Build.add_box(self, Vector3(WIDTH, 0.03, DEPTH), Vector3(0, HEIGHT - 0.015, 0), wood)
	Build.add_box(self, Vector3(WIDTH, HEIGHT, 0.02), Vector3(0, HEIGHT / 2.0, -DEPTH / 2.0 + 0.01), wood)
	for top in BOARD_TOPS:
		Build.add_box(self, Vector3(WIDTH - 0.08, 0.03, DEPTH - 0.02), Vector3(0, top - 0.015, 0.01), wood)


## Where case number `index` (0..capacity-1) stands, in the shelf's own space.
func slot_transform(index: int, case_height: float) -> Transform3D:
	var level := floori(float(index) / PER_LEVEL)
	var column := index % PER_LEVEL
	var spacing := (WIDTH - 0.2) / PER_LEVEL
	var x := -WIDTH / 2.0 + 0.1 + spacing * (column + 0.5)
	return Transform3D(Basis(), Vector3(x, BOARD_TOPS[level] + case_height / 2.0 + 0.005, 0.03))


func _ready() -> void:
	add_to_group("interactable")


func _away() -> Array[Pickable]:
	var away: Array[Pickable] = []
	for case_body in cases:
		if is_instance_valid(case_body) and not case_body.held and not case_body.is_home():
			away.append(case_body)
	return away


func get_prompt() -> String:
	var away := _away()
	if away.is_empty():
		return ""
	if away.size() == 1:
		return "[E]  Put %s back on the shelf" % away[0].display_name
	return "[E]  Put %d games back on the shelf" % away.size()


func use(_player: Node) -> void:
	for case_body in _away():
		case_body.return_home()
