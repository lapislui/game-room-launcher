extends StaticBody3D
## A game case standing on a pedestal. The player looks at it and presses E.
## kind "game" launches exe_path, "add" opens the Add Game file picker,
## "scan" opens the Scan for games window.
## Its front (the +Z face) carries the title until cover art arrives in Phase 4.

const KIND_GAME := "game"
const KIND_ADD := "add"
const KIND_SCAN := "scan"

const SIZE := Vector3(0.62, 0.85, 0.1)
const LABEL_PIXEL_SIZE := 0.0025
const LABEL_WIDTH_PX := (0.62 - 0.08) / 0.0025  # case width minus a margin, in label pixels
const MAX_FONT_SIZE := 48
const MIN_FONT_SIZE := 20
const AVG_GLYPH_WIDTH := 0.6  # average glyph width as a fraction of font size

var kind := KIND_GAME
var game_name := ""
var exe_path := ""

var _material: StandardMaterial3D


## Call before adding to the tree.
func setup(case_kind: String, title: String, path: String, color: Color) -> void:
	kind = case_kind
	game_name = title
	exe_path = path
	name = "Case"
	add_to_group("interactable")

	var shape := BoxShape3D.new()
	shape.size = SIZE
	var collision := CollisionShape3D.new()
	collision.shape = shape
	add_child(collision)

	_material = StandardMaterial3D.new()
	_material.albedo_color = color
	_material.roughness = 0.35
	_material.emission = color
	_material.emission_energy_multiplier = 0.7
	var mesh := BoxMesh.new()
	mesh.size = SIZE
	mesh.material = _material
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	add_child(mesh_instance)

	var label := Label3D.new()
	label.name = "Title"
	label.text = title
	label.font_size = _font_size_for(title)
	label.outline_size = 10
	label.pixel_size = LABEL_PIXEL_SIZE
	label.width = LABEL_WIDTH_PX
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.double_sided = false
	label.position = Vector3(0.0, 0.0, SIZE.z / 2.0 + 0.003)
	add_child(label)


# Shrink the font until the longest word fits on one line, so titles wrap
# between words ("Subnautica: Below Zero") instead of inside them.
static func _font_size_for(title: String) -> int:
	var longest := 1
	for word in title.split(" ", false):
		longest = maxi(longest, word.length())
	var fit := int(LABEL_WIDTH_PX / (longest * AVG_GLYPH_WIDTH))
	return clampi(fit, MIN_FONT_SIZE, MAX_FONT_SIZE)


func set_focused(focused: bool) -> void:
	if _material:
		_material.emission_enabled = focused


func get_prompt() -> String:
	if kind == KIND_ADD:
		return "[E]  Add a game"
	if kind == KIND_SCAN:
		return "[E]  Scan for installed games"
	return "[E]  Play %s        [X]  Remove from room" % game_name
