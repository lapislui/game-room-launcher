extends StaticBody3D
## Something to sit on: a gaming chair, a bean bag, the sofa or the bed. E sits you down
## facing its front (+Z); E again stands you up. Each style has its own
## seated eye height (sinking into a bean bag puts you low).

const GAMING := "gaming"
const BEANBAG := "beanbag"
const BED := "bed"
const SOFA := "sofa"

const EYE_HEIGHTS := {GAMING: 1.15, BEANBAG: 0.78, BED: 1.05, SOFA: 1.02}

var style := GAMING


## Call before adding to the tree. accent tints the cushions / blanket.
func setup(seat_style: String, accent: Color) -> void:
	style = seat_style
	match style:
		GAMING:
			_build_gaming_chair(accent)
		BEANBAG:
			_build_beanbag(accent)
		BED:
			_build_bed(accent)
		SOFA:
			_build_sofa()


## Poly Haven's sofa_02 (CC0): the model for looks, boxes for the seat and back.
func _build_sofa() -> void:
	add_child(Materials.model("sofa_02"))
	add_child(Build.box_shape(Vector3(1.8, 0.45, 0.78), Vector3(0, 0.225, -0.1)))
	add_child(Build.box_shape(Vector3(1.8, 0.75, 0.2), Vector3(0, 0.375, -0.42)))


func _build_gaming_chair(accent: Color) -> void:
	var black := Materials.surface("leather")
	var trim := Materials.surface("leather", accent)
	var chrome := Materials.surface("metal", Color(0.75, 0.75, 0.8))
	Build.add_box(self, Vector3(0.52, 0.1, 0.5), Vector3(0, 0.5, 0), black, false)  # seat
	Build.add_box(self, Vector3(0.4, 0.02, 0.4), Vector3(0, 0.56, 0.02), trim, false)
	Build.add_box(self, Vector3(0.5, 0.8, 0.1), Vector3(0, 0.95, -0.24), black)  # backrest
	Build.add_box(self, Vector3(0.12, 0.7, 0.02), Vector3(-0.15, 0.95, -0.185), trim, false)
	Build.add_box(self, Vector3(0.12, 0.7, 0.02), Vector3(0.15, 0.95, -0.185), trim, false)
	Build.add_box(self, Vector3(0.36, 0.14, 0.12), Vector3(0, 1.42, -0.24), black, false)  # headrest
	for side in [-1.0, 1.0]:
		Build.add_box(self, Vector3(0.06, 0.04, 0.32), Vector3(side * 0.29, 0.72, 0.0), black, false)  # armrests
		Build.add_box(self, Vector3(0.04, 0.17, 0.04), Vector3(side * 0.29, 0.62, 0.0), black, false)
	add_child(Build.cylinder_mesh(0.03, 0.38, chrome, Vector3(0, 0.26, 0)))  # gas lift
	for i in 5:  # star base
		var angle := TAU * i / 5.0
		var leg := Build.box_mesh(Vector3(0.05, 0.04, 0.3), chrome, Vector3(sin(angle) * 0.15, 0.06, cos(angle) * 0.15))
		leg.rotation.y = angle
		add_child(leg)
	add_child(Build.box_shape(Vector3(0.6, 0.55, 0.6), Vector3(0, 0.275, 0)))


func _build_beanbag(accent: Color) -> void:
	var fabric := Materials.surface("velvet", accent)
	var bag := SphereMesh.new()
	bag.radius = 0.45
	bag.height = 0.6
	bag.material = fabric
	var body := MeshInstance3D.new()
	body.mesh = bag
	body.position = Vector3(0, 0.3, 0)
	body.scale = Vector3(1.15, 1.0, 1.15)
	add_child(body)
	var back := SphereMesh.new()
	back.radius = 0.3
	back.height = 0.6
	back.material = fabric
	var back_mesh := MeshInstance3D.new()
	back_mesh.mesh = back
	back_mesh.position = Vector3(0, 0.55, -0.28)
	back_mesh.scale = Vector3(1.4, 1.0, 0.7)
	add_child(back_mesh)
	add_child(Build.box_shape(Vector3(0.9, 0.5, 0.9), Vector3(0, 0.25, 0)))


func _build_bed(accent: Color) -> void:
	# Long side faces +Z, headboard at -X.
	var wood := Materials.surface("furniture_wood")
	var sheet := Materials.surface("linen")
	var blanket := Materials.surface("blanket", accent)
	Build.add_box(self, Vector3(2.05, 0.3, 1.45), Vector3(0, 0.15, 0), wood)  # frame
	Build.add_box(self, Vector3(2.0, 0.2, 1.4), Vector3(0, 0.4, 0), sheet)  # mattress
	Build.add_box(self, Vector3(1.35, 0.06, 1.44), Vector3(0.3, 0.52, 0), blanket, false)
	Build.add_box(self, Vector3(0.08, 1.0, 1.45), Vector3(-1.04, 0.5, 0), wood)  # headboard
	for z in [-0.33, 0.33]:
		Build.add_box(self, Vector3(0.35, 0.12, 0.55), Vector3(-0.78, 0.56, z), sheet, false)  # pillows
	var throw_pillows := Materials.model("throw_pillows_01", 0.8)  # Poly Haven, CC0
	throw_pillows.position = Vector3(-0.58, 0.62, 0.0)
	throw_pillows.rotation.y = PI / 2.0
	add_child(throw_pillows)


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	match style:
		BED:
			return "[E]  Sit on the bed (sleep from 6 pm)"
		BEANBAG:
			return "[E]  Flop into the bean bag"
		SOFA:
			return "[E]  Sit on the sofa"
	return "[E]  Sit down"


func use(player: Node) -> void:
	Sfx.play_at(self, "sit")
	player.sit(self)


## Where the player's feet go so their eyes end up at seated height.
func get_seat_feet() -> Vector3:
	var p := global_position
	if style == BED:
		p += global_basis.z.normalized() * 0.35  # on the edge, not the middle
	p.y += float(EYE_HEIGHTS[style]) - 1.6
	return p


func get_seat_yaw() -> float:
	# The player looks down its own -Z; the seat faces +Z, so turn around.
	return global_rotation.y + PI


func get_stand_point() -> Vector3:
	var front := global_basis.z.normalized()
	var reach := 1.15 if style == BED else 0.8
	var p := global_position + front * reach
	p.y = global_position.y + 0.05
	return p
