class_name MapHUD
extends Control
## The compass bar along the top (N/E/S/W and markers for home, the car, town...),
## a minimap in the top-right corner that turns with you, and the full island
## map (M, or View/Share on a controller).
## The map is drawn once from the island's height grid: one pixel per 2 m.

const COMPASS_WIDTH := 560.0
const COMPASS_HEIGHT := 42.0
const COMPASS_SPAN := PI * 0.75  # how much of the horizon the bar shows
const MINI_SIZE := 190.0
const MINI_RANGE := 70.0  # metres from the centre to the edge of the minimap

var player: Node3D
var island: Island
## Returns [[label, Vector3 position, Color], ...]; read every frame.
var markers_source: Callable
var map_texture: ImageTexture
var _compass: Control
var _mini_clip: Control
var _mini: Control
var _full: Control
var _redraw := 0.0


func _init() -> void:
	name = "MapHUD"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## structures: rects (x, z, w, d) of buildings to draw darker on the map.
func setup(owner_player: Node3D, world_island: Island, structures: Array[Rect2], markers: Callable) -> void:
	player = owner_player
	island = world_island
	markers_source = markers
	map_texture = ImageTexture.create_from_image(build_image(island, structures))

	_compass = Control.new()
	_compass.name = "Compass"
	_compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compass.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_compass.offset_left = -COMPASS_WIDTH / 2.0
	_compass.offset_right = COMPASS_WIDTH / 2.0
	_compass.offset_top = 8
	_compass.offset_bottom = 8 + COMPASS_HEIGHT
	_compass.draw.connect(_draw_compass)
	add_child(_compass)

	_mini_clip = Control.new()
	_mini_clip.name = "Minimap"
	_mini_clip.clip_contents = true
	_mini_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_clip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_mini_clip.offset_left = -MINI_SIZE - 14
	_mini_clip.offset_right = -14
	_mini_clip.offset_top = 14
	_mini_clip.offset_bottom = 14 + MINI_SIZE
	add_child(_mini_clip)
	_mini = Control.new()
	_mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mini.draw.connect(_draw_minimap)
	_mini_clip.add_child(_mini)

	_full = Control.new()
	_full.name = "FullMap"
	_full.visible = false
	_full.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full.set_anchors_preset(Control.PRESET_FULL_RECT)
	_full.draw.connect(_draw_full_map)
	add_child(_full)


func _process(delta: float) -> void:
	_redraw -= delta
	if _redraw > 0.0:
		return
	_redraw = 1.0 / 30.0  # 30 updates a second is plenty for a compass
	_compass.queue_redraw()
	_mini.queue_redraw()
	if _full.visible:
		_full.queue_redraw()


func is_full_map_open() -> bool:
	return _full.visible


func set_full_map(open: bool) -> void:
	_full.visible = open
	_compass.visible = not open
	_mini_clip.visible = not open
	_full.queue_redraw()


# ---------------------------------------------------------------- the map image

static func build_image(isl: Island, structures: Array[Rect2]) -> Image:
	var n := isl.verts_per_side
	var image := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var light := Vector2(-0.6, -0.8).normalized()  # light from the north-west
	for j in n:
		for i in n:
			var h: float = isl.heights[j * n + i]
			var colour: Color
			if h < Island.SEA_LEVEL:
				var depth := clampf((Island.SEA_LEVEL - h) / 7.0, 0.0, 1.0)
				colour = Color(0.36, 0.7, 0.85).lerp(Color(0.1, 0.27, 0.5), depth)
			elif h < Island.SEA_LEVEL + 1.0:
				colour = Color(0.88, 0.81, 0.6)
			else:
				var up := clampf(h / 16.0, 0.0, 1.0)
				colour = Color(0.45, 0.68, 0.33).lerp(Color(0.3, 0.46, 0.25), up)
				if h > 13.0:
					colour = colour.lerp(Color(0.55, 0.53, 0.5), clampf((h - 13.0) / 5.0, 0.0, 0.8))
				# Hill shading from the slope.
				var hx: float = isl.heights[j * n + mini(i + 1, n - 1)] - isl.heights[j * n + maxi(i - 1, 0)]
				var hz: float = isl.heights[mini(j + 1, n - 1) * n + i] - isl.heights[maxi(j - 1, 0) * n + i]
				var shade := clampf(-(hx * light.x + hz * light.y) * 0.12, -0.25, 0.25)
				colour = colour.lightened(shade) if shade > 0.0 else colour.darkened(-shade)
			image.set_pixel(i, j, colour)
	# The road, painted along its line.
	var road := Color(0.33, 0.33, 0.36)
	for k in Island.ROAD.size() - 1:
		var a: Vector2 = Island.ROAD[k]
		var b: Vector2 = Island.ROAD[k + 1]
		var steps := int(a.distance_to(b) / 1.0)
		for s in steps + 1:
			_paint_disc(image, a.lerp(b, float(s) / steps), Island.ROAD_HALF_WIDTH, road)
	for rect in structures:
		_paint_rect(image, rect, Color(0.42, 0.36, 0.4))
	return image


static func world_to_pixel(pos: Vector2, scale_to: float) -> Vector2:
	return (pos - Island.ORIGIN) / Island.SIZE * scale_to


static func _paint_disc(image: Image, centre: Vector2, radius: float, colour: Color) -> void:
	var n := image.get_width()
	var c := world_to_pixel(centre, n - 1)
	var r := radius / Island.STEP
	for y in range(int(c.y - r), int(c.y + r) + 2):
		for x in range(int(c.x - r), int(c.x + r) + 2):
			if x >= 0 and y >= 0 and x < n and y < n and Vector2(x, y).distance_to(c) <= r:
				image.set_pixel(x, y, colour)


static func _paint_rect(image: Image, rect: Rect2, colour: Color) -> void:
	var n := image.get_width()
	var a := world_to_pixel(rect.position, n - 1)
	var b := world_to_pixel(rect.end, n - 1)
	for y in range(maxi(0, floori(a.y)), mini(n, ceili(b.y) + 1)):
		for x in range(maxi(0, floori(a.x)), mini(n, ceili(b.x) + 1)):
			image.set_pixel(x, y, colour)


# ---------------------------------------------------------------- headings

## Which way the player faces, clockwise from north (-Z): 0 north, PI/2 east.
func heading() -> float:
	var forward := -player.global_basis.z
	return atan2(forward.x, -forward.z)


static func bearing(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, -(to.z - from.z))


func _markers() -> Array:
	return markers_source.call() if markers_source.is_valid() else []


# ---------------------------------------------------------------- drawing

func _draw_compass() -> void:
	var c := _compass
	var w := COMPASS_WIDTH
	var font := get_theme_default_font()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.05, 0.1, 0.55)
	style.set_corner_radius_all(8)
	c.draw_style_box(style, Rect2(Vector2.ZERO, Vector2(w, COMPASS_HEIGHT)))
	var facing := heading()
	var names := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
	for deg in range(0, 360, 15):
		var rel := wrapf(deg_to_rad(deg) - facing, -PI, PI)
		if absf(rel) > COMPASS_SPAN / 2.0:
			continue
		var x := w / 2.0 + rel / (COMPASS_SPAN / 2.0) * (w / 2.0 - 14.0)
		var alpha := 1.0 - absf(rel) / (COMPASS_SPAN / 2.0) * 0.7
		if names.has(deg):
			var label: String = names[deg]
			var font_size := 18 if label.length() == 1 else 13
			var text_w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var col := Color(1.0, 0.45, 0.4, alpha) if deg == 0 else Color(1, 1, 1, alpha)
			c.draw_string(font, Vector2(x - text_w / 2.0, 22), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
		else:
			c.draw_line(Vector2(x, 9), Vector2(x, 17), Color(1, 1, 1, alpha * 0.6), 2.0)
	var me := player.global_position
	for m: Array in _markers():
		var pos: Vector3 = m[1]
		var flat := Vector2(pos.x - me.x, pos.z - me.z).length()
		if flat < 3.0:
			continue
		var rel := wrapf(bearing(me, pos) - facing, -PI, PI)
		if absf(rel) > COMPASS_SPAN / 2.0:
			continue
		var x := w / 2.0 + rel / (COMPASS_SPAN / 2.0) * (w / 2.0 - 14.0)
		var col: Color = m[2]
		c.draw_circle(Vector2(x, 33), 4.5, col)
		var tag := "%s %dm" % [m[0], roundi(flat)] if absf(rel) < 0.12 else str(m[0])
		var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		c.draw_string(font, Vector2(x - tw / 2.0, COMPASS_HEIGHT + 12), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(col, 0.95))
	c.draw_line(Vector2(w / 2.0, 0), Vector2(w / 2.0, 6), Color(1.0, 0.85, 0.35), 3.0)


func _draw_minimap() -> void:
	var c := _mini
	var side := MINI_SIZE
	var centre := Vector2(side, side) / 2.0
	c.draw_rect(Rect2(Vector2.ZERO, Vector2(side, side)), Color(0.1, 0.27, 0.5))
	var tex_side := float(map_texture.get_width() - 1)
	var px_per_m := (side / 2.0) / MINI_RANGE
	var texel_m := Island.SIZE / tex_side
	var me := player.global_position
	var at := world_to_pixel(Vector2(me.x, me.z), tex_side)
	var facing := heading()
	c.draw_set_transform(centre, -facing, Vector2.ONE * px_per_m * texel_m)
	c.draw_texture(map_texture, -at)
	c.draw_set_transform(centre, -facing, Vector2.ONE)
	for m: Array in _markers():
		var pos: Vector3 = m[1]
		var offset := Vector2(pos.x - me.x, pos.z - me.z) * px_per_m
		var r := 5.0
		if offset.length() > side / 2.0 - 8.0:
			offset = offset.normalized() * (side / 2.0 - 8.0)  # off the edge: pinned to the rim
			r = 3.5
		c.draw_circle(offset, r + 1.5, Color(0, 0, 0, 0.6))
		c.draw_circle(offset, r, m[2])
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_arrow(c, centre, 0.0, 9.0)
	c.draw_rect(Rect2(Vector2.ZERO, Vector2(side, side)), Color(0.55, 0.35, 0.95, 0.9), false, 2.0)
	var font := get_theme_default_font()
	var north := Vector2(0, -(side / 2.0 - 12.0)).rotated(-facing) + centre
	c.draw_circle(north, 9, Color(0.06, 0.05, 0.1, 0.75))
	c.draw_string(font, north + Vector2(-5, 5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.45, 0.4))


func _draw_full_map() -> void:
	var c := _full
	var view := c.size
	c.draw_rect(Rect2(Vector2.ZERO, view), Color(0.02, 0.02, 0.05, 0.82))
	var side := minf(view.x, view.y) * 0.84
	var origin := (view - Vector2(side, side)) / 2.0 + Vector2(0, 10)
	c.draw_texture_rect(map_texture, Rect2(origin, Vector2(side, side)), false)
	c.draw_rect(Rect2(origin, Vector2(side, side)), Color(0.55, 0.35, 0.95, 0.9), false, 2.0)
	var font := get_theme_default_font()
	for m: Array in _markers():
		var pos: Vector3 = m[1]
		var p := origin + world_to_pixel(Vector2(pos.x, pos.z), 1.0) * side
		c.draw_circle(p, 7.5, Color(0, 0, 0, 0.6))
		c.draw_circle(p, 6.0, m[2])
		c.draw_string(font, p + Vector2(10, 5), str(m[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	var me := player.global_position
	_draw_arrow(c, origin + world_to_pixel(Vector2(me.x, me.z), 1.0) * side, heading(), 11.0)
	var title: String = Glyphs.translate("ISLAND MAP      [M]  Close")
	c.draw_string(font, Vector2(origin.x, origin.y - 12), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.85, 0.75, 1.0))
	c.draw_string(font, Vector2(origin.x + side - 30, origin.y + 28), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1.0, 0.45, 0.4))


## A "you are here" arrow pointing along `angle` (0 = up the screen).
static func _draw_arrow(c: Control, at: Vector2, angle: float, length: float) -> void:
	var pts := PackedVector2Array([Vector2(0, -length), Vector2(length * 0.7, length * 0.75), Vector2(0, length * 0.35), Vector2(-length * 0.7, length * 0.75)])
	for i in pts.size():
		pts[i] = pts[i].rotated(angle) + at
	c.draw_colored_polygon(pts, Color(1.0, 0.85, 0.35))
	var outline := pts.duplicate()
	outline.append(pts[0])
	c.draw_polyline(outline, Color(0, 0, 0, 0.8), 2.0)
