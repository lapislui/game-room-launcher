extends StaticBody3D
## A TV whose screen is a live 2D scene rendered through a SubViewport.
## Shows whichever game you look at, "Now playing" when one launches, and the
## TV remote flips through every game in the room. E turns it on and off.
## Wall-mounted, its glow lights the room in the colour of what's on screen.

const SCREEN_PIXELS := Vector2i(960, 540)
const IDLE_COLOR := Color(0.12, 0.14, 0.22)

var is_on := true
var current_title := ""
var _channels: Array[Dictionary] = []  # {"name", "color"}
var _channel := -1

var _viewport: SubViewport
var _background: ColorRect
var _cover_rect: TextureRect
var _text_box: VBoxContainer
var _top_label: Label
var _title_label: Label
var _screen_material: StandardMaterial3D
var _glow: OmniLight3D
var screen_size := Vector2(0.9, 0.52)


## Front (+Z) is the screen. Wall-mounted: the origin is the screen's centre.
## On a foot: the origin is the bottom of the foot. Call before adding to the tree.
func setup(size := Vector2(0.9, 0.52), wall_mounted := false) -> void:
	name = "TV"
	screen_size = size
	var centre_y := 0.0 if wall_mounted else size.y / 2.0 + 0.16
	var plastic := Build.material(Color(0.05, 0.05, 0.06), 0.35)
	Build.add_box(self, Vector3(size.x + 0.05, size.y + 0.05, 0.05), Vector3(0, centre_y, 0), plastic)
	if not wall_mounted:
		Build.add_box(self, Vector3(0.06, 0.12, 0.05), Vector3(0, 0.08, -0.01), plastic)  # neck
		Build.add_box(self, Vector3(0.36, 0.02, 0.2), Vector3(0, 0.01, 0), plastic)  # foot

	_glow = OmniLight3D.new()
	_glow.name = "ScreenGlow"
	_glow.position = Vector3(0, centre_y, 0.7)
	_glow.omni_range = maxf(3.0, size.x * 2.5)
	_glow.light_energy = 0.7
	add_child(_glow)

	_viewport = SubViewport.new()
	_viewport.size = SCREEN_PIXELS
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)

	_background = ColorRect.new()
	_background.size = Vector2(SCREEN_PIXELS)
	_viewport.add_child(_background)

	_cover_rect = TextureRect.new()
	_cover_rect.size = Vector2(SCREEN_PIXELS)
	_cover_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cover_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_viewport.add_child(_cover_rect)

	var box := VBoxContainer.new()
	_text_box = box
	box.size = Vector2(SCREEN_PIXELS)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_viewport.add_child(box)
	_top_label = _make_label(44)
	box.add_child(_top_label)
	_title_label = _make_label(88)
	box.add_child(_title_label)

	var quad := QuadMesh.new()
	quad.size = size
	_screen_material = StandardMaterial3D.new()
	_screen_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad.material = _screen_material
	var screen := MeshInstance3D.new()
	screen.name = "Screen"
	screen.mesh = quad
	screen.position = Vector3(0, centre_y, 0.026)
	add_child(screen)

	show_idle()


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("tv")
	_screen_material.albedo_texture = _viewport.get_texture()


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.custom_minimum_size = Vector2(SCREEN_PIXELS.x - 60, 0)
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	return label


func get_prompt() -> String:
	return "[E]  Turn TV off" if is_on else "[E]  Turn TV on"


func use(_player: Node) -> void:
	is_on = not is_on
	Sfx.play_at(self, "click")
	_glow.visible = is_on
	if is_on:
		_screen_material.albedo_color = Color.WHITE
		_screen_material.albedo_texture = _viewport.get_texture()
	else:
		_screen_material.albedo_texture = null
		_screen_material.albedo_color = Color.BLACK


func set_channels(games: Array[Dictionary]) -> void:
	_channels = games
	_channel = -1


func show_idle() -> void:
	_show("GAME ROOM", "Look at a game", IDLE_COLOR)


func preview(title: String, color: Color, cover: Texture2D = null) -> void:
	_show("", title, color.darkened(0.35), cover)


func now_playing(title: String, color: Color, cover: Texture2D = null) -> void:
	_show("NOW PLAYING", title, color.darkened(0.2), cover)


func next_channel() -> void:
	if _channels.is_empty():
		_show("NO SIGNAL", "Add some games first", IDLE_COLOR)
		return
	_channel = (_channel + 1) % _channels.size()
	var game: Dictionary = _channels[_channel]
	_show("CH %d" % (_channel + 1), game["name"], Color(game["color"]).darkened(0.35), game.get("cover"))


## With cover art, the art carries the title, so the big title text is hidden.
func _show(top: String, title: String, color: Color, cover: Texture2D = null) -> void:
	current_title = title
	_background.color = color
	_glow.light_color = color.lightened(0.35)
	_cover_rect.texture = cover
	_cover_rect.visible = cover != null
	_top_label.text = top
	_top_label.visible = not top.is_empty()
	_title_label.text = title
	_title_label.visible = cover == null
	# Over cover art, "NOW PLAYING" / "CH 2" sits at the top instead of across the art.
	_text_box.alignment = BoxContainer.ALIGNMENT_BEGIN if cover else BoxContainer.ALIGNMENT_CENTER
