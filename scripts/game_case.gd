extends Pickable
## A game case, real size (about 17 x 25 cm). It stands face-out on a ledge
## or spine-out in a bookcase.
##   Tap E: launch the game.  Hold E: pick it up (it turns its cover to you,
##   carry it to the console or throw it in).  X: remove it from the room.
## The front (+Z) shows the SteamGridDB cover, or the title until art arrives.
## The spine (-X side) shows the title, for bookcases.

const KIND_GAME := "game"

const SIZE := Vector3(0.17, 0.255, 0.024)  # 2:3 front, the shape of SteamGridDB's 600x900 art
const LABEL_WIDTH_PX := 200.0  # text box width in label pixels; pixel size scales it to the case
const MAX_FONT_SIZE := 48
const MIN_FONT_SIZE := 20
const AVG_GLYPH_WIDTH := 0.6  # average glyph width as a fraction of font size

var kind := KIND_GAME
var game_name := ""
var exe_path := ""
var case_color := Color.WHITE
var cover_texture: Texture2D = null
var case_size := SIZE

var _material: StandardMaterial3D
var _title: Label3D
var _cover: MeshInstance3D


## Call before adding to the tree.
func setup(title: String, path: String, color: Color, size_scale := 1.0) -> void:
	game_name = title
	display_name = title
	exe_path = path
	case_color = color
	name = "Case"
	case_size = SIZE * size_scale
	add_to_group("game_case")
	freeze = true  # sits still on its shelf until picked up
	mass = 0.15
	continuous_cd = true
	hold_offset = Vector3(0.0, -0.12, -0.55)  # close and in view, so you can read the cover
	face_camera = true

	add_child(Build.box_shape(case_size))

	_material = Build.material(color.darkened(0.15), 0.35)
	_material.emission = color
	_material.emission_energy_multiplier = 0.6
	add_child(Build.box_mesh(case_size, _material))

	_title = _make_label(title, case_size.x - 0.02, 48)
	_title.name = "Title"
	_title.font_size = _font_size_for(title)
	_title.position = Vector3(0.0, 0.0, case_size.z / 2.0 + 0.001)
	add_child(_title)

	# Spine: the left side, title running bottom to top like a real case.
	var spine := _make_label(_spine_text(title), case_size.y - 0.02, 22)
	spine.name = "Spine"
	spine.autowrap_mode = TextServer.AUTOWRAP_OFF
	spine.position = Vector3(-case_size.x / 2.0 - 0.001, 0.0, 0.0)
	spine.rotation = Vector3(0.0, -PI / 2.0, PI / 2.0)
	add_child(spine)


func _make_label(text: String, width_m: float, font_size: int) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = font_size
	label.outline_size = 8
	label.pixel_size = width_m / LABEL_WIDTH_PX
	label.width = LABEL_WIDTH_PX
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.double_sided = false
	return label


## Spines are narrow: long titles are cut with an ellipsis (Label3D can't do it itself).
static func _spine_text(title: String) -> String:
	const MAX_CHARS := 16
	return title if title.length() <= MAX_CHARS else title.substr(0, MAX_CHARS - 1).strip_edges() + "…"


func can_pick_up() -> bool:
	return not locked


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
		quad.size = Vector2(case_size.x * 0.96, case_size.y * 0.97)
		var mat := StandardMaterial3D.new()
		mat.roughness = 0.4
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		quad.material = mat
		_cover = MeshInstance3D.new()
		_cover.name = "Cover"
		_cover.mesh = quad
		_cover.position = Vector3(0.0, 0.0, case_size.z / 2.0 + 0.0008)
		add_child(_cover)
	(_cover.mesh.material as StandardMaterial3D).albedo_texture = texture
	_cover.visible = true
	_title.visible = false


func set_focused(focused: bool) -> void:
	if _material:
		_material.emission_enabled = focused


func get_prompt() -> String:
	return "%s      [Hold E]  Pick up, then drop it in the console      [X]  Remove" % game_name
