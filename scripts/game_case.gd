extends Pickable
## A game case standing on a pedestal.
##   kind "game": tap E launches it, hold E picks it up (carry it to the console
##                or throw it in), X removes it from the room.
##   kind "add":  tap E opens the Add Game file picker.
##   kind "scan": tap E opens the Scan for games window.
## Its front (the +Z face) shows the game's cover art from SteamGridDB, or the
## title in big letters until art arrives (or if there is none).

const KIND_GAME := "game"
const KIND_ADD := "add"
const KIND_SCAN := "scan"

const SIZE := Vector3(0.58, 0.87, 0.1)  # 2:3 front, the shape of SteamGridDB's 600x900 art
const LABEL_PIXEL_SIZE := 0.0025
const LABEL_WIDTH_PX := (0.58 - 0.08) / 0.0025  # case width minus a margin, in label pixels
const MAX_FONT_SIZE := 48
const MIN_FONT_SIZE := 20
const AVG_GLYPH_WIDTH := 0.6  # average glyph width as a fraction of font size

var kind := KIND_GAME
var game_name := ""
var exe_path := ""
var case_color := Color.WHITE
var cover_texture: Texture2D = null
## SIZE times the scale passed to setup(): shelf cases are smaller.
var case_size := SIZE

var _material: StandardMaterial3D
var _title: Label3D
var _cover: MeshInstance3D


## Call before adding to the tree. size_scale < 1 makes the smaller shelf cases.
func setup(case_kind: String, title: String, path: String, color: Color, size_scale := 1.0) -> void:
	kind = case_kind
	game_name = title
	display_name = title
	exe_path = path
	case_color = color
	name = "Case"
	case_size = SIZE * size_scale
	if case_kind == KIND_GAME:
		add_to_group("game_case")
	freeze = true  # sits still on its pedestal until picked up
	mass = 0.6
	continuous_cd = true

	add_child(Build.box_shape(case_size))

	_material = Build.material(color, 0.35)
	_material.emission = color
	_material.emission_energy_multiplier = 0.7
	add_child(Build.box_mesh(case_size, _material))

	var label := Label3D.new()
	_title = label
	label.name = "Title"
	label.text = title
	label.font_size = _font_size_for(title)
	label.outline_size = 10
	label.pixel_size = LABEL_PIXEL_SIZE * size_scale
	label.width = LABEL_WIDTH_PX
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.double_sided = false
	label.position = Vector3(0.0, 0.0, case_size.z / 2.0 + 0.003)
	add_child(label)


func can_pick_up() -> bool:
	return kind == KIND_GAME


# Shrink the font until the longest word fits on one line, so titles wrap
# between words ("Subnautica: Below Zero") instead of inside them.
static func _font_size_for(title: String) -> int:
	var longest := 1
	for word in title.split(" ", false):
		longest = maxi(longest, word.length())
	var fit := int(LABEL_WIDTH_PX / (longest * AVG_GLYPH_WIDTH))
	return clampi(fit, MIN_FONT_SIZE, MAX_FONT_SIZE)


## Puts cover art on the front face (and hides the title text). null removes it.
func set_cover(texture: Texture2D) -> void:
	cover_texture = texture
	if texture == null:
		if _cover:
			_cover.visible = false
		_title.visible = true
		return
	if _cover == null:
		var quad := QuadMesh.new()
		quad.size = Vector2(case_size.x - 0.02 * case_size.x / SIZE.x, case_size.y - 0.02 * case_size.y / SIZE.y)
		var mat := StandardMaterial3D.new()
		mat.roughness = 0.45
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		quad.material = mat
		_cover = MeshInstance3D.new()
		_cover.name = "Cover"
		_cover.mesh = quad
		_cover.position = Vector3(0.0, 0.0, case_size.z / 2.0 + 0.002)
		add_child(_cover)
	(_cover.mesh.material as StandardMaterial3D).albedo_texture = texture
	_cover.visible = true
	_title.visible = false


func set_focused(focused: bool) -> void:
	if _material:
		_material.emission_enabled = focused


func get_prompt() -> String:
	if kind == KIND_ADD:
		return "[E]  Add a game"
	if kind == KIND_SCAN:
		return "[E]  Scan for installed games"
	return "[E]  Play %s      [Hold E]  Pick up      [X]  Remove" % game_name
