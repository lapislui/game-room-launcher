extends StaticBody3D
## Holds game cases, in one of two layouts:
##   LEDGE     a wall-mounted picture ledge: cases stand face-out, leaning back a
##             little, covers showing. Used for your most recently played games.
##   BOOKCASE  a tall bookcase: cases stand spine-out side by side, ~30 per shelf.
## E on it puts back any of its cases that were carried off.

const LEDGE := "ledge"
const BOOKCASE := "bookcase"

const CaseSize := Vector3(0.17, 0.255, 0.024)  # game_case.gd SIZE

const LEDGE_DEPTH := 0.1
const LEDGE_SPACING := 0.24  # centre to centre, face-out
const LEDGE_TILT := -0.14  # radians, tops lean back against the wall

const BOOKCASE_HEIGHT := 1.95
const BOOKCASE_DEPTH := 0.3
const BOOKCASE_BOARD_TOPS: Array[float] = [0.08, 0.46, 0.84, 1.22, 1.6]
const BOOKCASE_FILL_ORDER: Array[int] = [3, 2, 4, 1, 0]  # eye level first, the floor shelf last
const SPINE_SPACING := 0.03  # case thickness plus a small gap

var layout := LEDGE
var width := 1.2
var cases: Array[Pickable] = []


## Front (+Z) faces into the room. For a ledge the origin is the top of the
## board; for a bookcase it's the floor. Call before adding to the tree.
func setup(shelf_layout: String, shelf_width: float, color: Color) -> void:
	layout = shelf_layout
	width = shelf_width
	var wood := Materials.surface("shelf_wood", color)
	if layout == LEDGE:
		Build.add_box(self, Vector3(width, 0.025, LEDGE_DEPTH), Vector3(0, -0.0125, 0), wood)
		Build.add_box(self, Vector3(width, 0.035, 0.012), Vector3(0, 0.005, LEDGE_DEPTH / 2.0 - 0.006), wood)  # front lip
		# Warm LED tape under the ledge, glowing down the wall.
		var warm := Color(1.0, 0.55, 0.22)
		Build.add_box(self, Vector3(width - 0.06, 0.006, 0.012), Vector3(0, -0.028, 0.0), Build.glow_material(warm, 3.0), false)
		var under := OmniLight3D.new()
		under.name = "UnderLight"
		under.add_to_group("fx_lights")
		under.light_color = warm
		under.light_energy = 0.9
		under.omni_range = 1.1
		under.position = Vector3(0, -0.08, 0.02)
		add_child(under)
		return
	var side_x := width / 2.0 - 0.015
	Build.add_box(self, Vector3(0.03, BOOKCASE_HEIGHT, BOOKCASE_DEPTH), Vector3(-side_x, BOOKCASE_HEIGHT / 2.0, 0), wood)
	Build.add_box(self, Vector3(0.03, BOOKCASE_HEIGHT, BOOKCASE_DEPTH), Vector3(side_x, BOOKCASE_HEIGHT / 2.0, 0), wood)
	Build.add_box(self, Vector3(width, 0.03, BOOKCASE_DEPTH), Vector3(0, BOOKCASE_HEIGHT - 0.015, 0), wood)
	Build.add_box(self, Vector3(width, BOOKCASE_HEIGHT, 0.015), Vector3(0, BOOKCASE_HEIGHT / 2.0, -BOOKCASE_DEPTH / 2.0 + 0.0075), wood)
	for top in BOOKCASE_BOARD_TOPS:
		Build.add_box(self, Vector3(width - 0.06, 0.025, BOOKCASE_DEPTH - 0.015), Vector3(0, top - 0.0125, 0.0075), wood)


func per_row() -> int:
	if layout == LEDGE:
		return floori((width - 0.04) / LEDGE_SPACING)
	return floori((width - 0.08) / SPINE_SPACING)


func capacity() -> int:
	return per_row() if layout == LEDGE else per_row() * BOOKCASE_BOARD_TOPS.size()


## Where case number `index` stands, in the shelf's own space.
func slot_transform(index: int) -> Transform3D:
	var row := per_row()
	if layout == LEDGE:
		var x := -LEDGE_SPACING * (row - 1) / 2.0 + LEDGE_SPACING * index
		var tilt := Basis(Vector3.RIGHT, LEDGE_TILT)
		# Stand on the board, bottom edge against the lip, top leaning back.
		var centre := Vector3(x, 0.0, LEDGE_DEPTH / 2.0 - 0.025) + tilt * Vector3(0, CaseSize.y / 2.0 + 0.002, -CaseSize.z / 2.0)
		return Transform3D(tilt, centre)
	var level := BOOKCASE_FILL_ORDER[floori(float(index) / row)]
	var column := index % row
	var x0 := -SPINE_SPACING * (row - 1) / 2.0
	# Turned a quarter so the spine (the case's -X side) faces the room.
	return Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(x0 + SPINE_SPACING * column, BOOKCASE_BOARD_TOPS[level] + CaseSize.y / 2.0 + 0.002, 0.01))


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
		return "[E]  Put %s back" % away[0].display_name
	return "[E]  Put %d games back" % away.size()


func use(_player: Node) -> void:
	for case_body in _away():
		case_body.return_home()
