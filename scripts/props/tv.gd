extends StaticBody3D
## A TV whose screen is a live 2D scene rendered through a SubViewport.
## Shows whichever game you look at, "Now playing" when one launches, and the
## TV remote flips through every game in the room. While a game is running it
## shows "RUNNING" with how long it's been going, and E asks the game to
## close; otherwise E turns the TV on and off.
## Wall-mounted, its glow lights the room in the colour of what's on screen.

const SCREEN_PIXELS := Vector2i(960, 540)
const IDLE_COLOR := Color(0.12, 0.14, 0.22)

signal close_requested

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
## Set while a game runs: {"title", "color", "cover", "started"} (unix time).
var running_game := {}
var closing := false
var _showing_running := false
var _clock_timer := 0.0


## Front (+Z) is the screen. Wall-mounted: the origin is the screen's centre.
## On a foot: the origin is the bottom of the foot. Call before adding to the tree.
func setup(size := Vector2(0.9, 0.52), wall_mounted := false) -> void:
	name = "TV"
	screen_size = size
	var centre_y := 0.0 if wall_mounted else size.y / 2.0 + 0.16
	var plastic := Materials.surface("metal", Color(0.16, 0.16, 0.18))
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
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE  # redrawn only when the picture changes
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
	if not running_game.is_empty():
		if closing:
			return "Waiting for %s to close...      [E]  Ask again" % running_game["title"]
		return "[E]  Close %s" % running_game["title"]
	return "[E]  Turn TV off" if is_on else "[E]  Turn TV on"


func use(_player: Node) -> void:
	if not running_game.is_empty():
		close_requested.emit()
		return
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
	if not running_game.is_empty():
		show_running()
		return
	_show("GAME ROOM", "Look at a game", IDLE_COLOR)


func set_running(title: String, color: Color, cover: Texture2D, started_unix: float) -> void:
	running_game = {"title": title, "color": color, "cover": cover, "started": started_unix}
	closing = false
	show_running()


func clear_running() -> void:
	running_game = {}
	closing = false
	_showing_running = false
	show_idle()


func show_running() -> void:
	if running_game.is_empty():
		return
	_show(_running_top(), running_game["title"], Color(running_game["color"]).darkened(0.2), running_game["cover"])
	_showing_running = true


func _process(delta: float) -> void:
	_clock_timer -= delta
	if _showing_running and _clock_timer <= 0.0:
		_clock_timer = 1.0
		_top_label.text = _running_top()
		_redraw()


func _running_top() -> String:
	if closing:
		return "CLOSING..."
	var seconds := maxi(0, int(Time.get_unix_time_from_system() - float(running_game["started"])))
	return "RUNNING  " + clock_text(seconds)


static func clock_text(seconds: int) -> String:
	var hours := floori(seconds / 3600.0)
	var minutes := floori(seconds / 60.0) % 60
	if hours > 0:
		return "%d:%02d:%02d" % [hours, minutes, seconds % 60]
	return "%d:%02d" % [minutes, seconds % 60]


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
	_showing_running = false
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
	_redraw()


## The screen is a still picture: render it again only after a change.
func _redraw() -> void:
	if _viewport:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
