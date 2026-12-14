class_name Bedroom
extends Node3D
## The bedroom behind the door: a bed to sit on, a dresser with working
## drawers, a nightstand with the boombox, a lamp and an alarm clock (the TV
## remote is in its drawer), a ceiling fan, a rug, a poster, a wall clock, and
## a window onto a night sky. Textures and models are CC0 (see CREDITS.md).
## Built next to the game room's east wall; the doorway is in its west wall.

const SIZE := Vector3(5.0, 3.0, 5.0)
const WALL := 0.3
const LIGHTS := "bedroom_lights"

const ChairScript := preload("res://scripts/props/chair.gd")
const CeilingFanScript := preload("res://scripts/props/ceiling_fan.gd")
const LedStripScript := preload("res://scripts/props/led_strip.gd")
const RadioScript := preload("res://scripts/props/radio.gd")
const TVRemoteScript := preload("res://scripts/props/tv_remote.gd")
const LightSwitchScript := preload("res://scripts/props/light_switch.gd")

const WINDOW_LEFT := -0.8  # window opening, relative to the room centre
const WINDOW_RIGHT := 0.7

var center := Vector3.ZERO
var bed: StaticBody3D
var radio: StaticBody3D
var remote: Pickable
var light_switch: StaticBody3D
var dresser_drawers: Array[AnimatableBody3D] = []
var nightstand_drawers: Array[AnimatableBody3D] = []


## room_center: middle of the bedroom floor. The doorway in its west wall
## starts at door_z and is door_width wide, door_height tall.
func build(room_center: Vector3, door_z: float, door_width: float, door_height: float) -> void:
	name = "Bedroom"
	center = room_center
	_build_shell(door_z, door_width, door_height)
	_build_furniture()
	_build_window()
	# Bedroom surfaces on render layer 2, which the game room's wall-wash
	# lights skip (no light bleeding through the shared wall).
	_to_layer_2(self)


func _build_shell(door_z: float, door_width: float, door_height: float) -> void:
	var c := center
	var s := SIZE
	var t := WALL
	var wall := Materials.surface("bedroom_wall")
	add_child(Build.static_box_mat("BedroomFloor", Vector3(s.x, t, s.z), Vector3(c.x, -t / 2.0, c.z), Materials.surface("bedroom_floor")))
	add_child(Build.static_box_mat("BedroomCeiling", Vector3(s.x, t, s.z), Vector3(c.x, s.y + t / 2.0, c.z), Materials.surface("bedroom_ceiling")))
	add_child(Build.static_box_mat("BedroomWallNorth", Vector3(s.x + t, s.y, t), Vector3(c.x + t / 2.0, s.y / 2.0, c.z - s.z / 2.0 - t / 2.0), wall))
	add_child(Build.static_box_mat("BedroomWallEast", Vector3(t, s.y, s.z + 2.0 * t), Vector3(c.x + s.x / 2.0 + t / 2.0, s.y / 2.0, c.z), wall))
	# The south wall has a window in it (x from WINDOW_LEFT to WINDOW_RIGHT,
	# 1.0 m to 2.2 m up): built as four pieces around the opening.
	var south_z := c.z + s.z / 2.0 + t / 2.0
	var west := c.x - s.x / 2.0
	var east := c.x + s.x / 2.0
	var left := c.x + WINDOW_LEFT
	var right := c.x + WINDOW_RIGHT
	add_child(Build.static_box_mat("BedroomWallSouthLeft", Vector3(left - west, s.y, t), Vector3((west + left) / 2.0, s.y / 2.0, south_z), wall))
	add_child(Build.static_box_mat("BedroomWallSouthRight", Vector3(east - right, s.y, t), Vector3((right + east) / 2.0, s.y / 2.0, south_z), wall))
	add_child(Build.static_box_mat("BedroomWallSouthBelow", Vector3(right - left, 1.0, t), Vector3((left + right) / 2.0, 0.5, south_z), wall))
	add_child(Build.static_box_mat("BedroomWallSouthAbove", Vector3(right - left, s.y - 2.2, t), Vector3((left + right) / 2.0, (s.y + 2.2) / 2.0, south_z), wall))

	var ceiling_lamp := OmniLight3D.new()
	ceiling_lamp.name = "BedroomLight"
	ceiling_lamp.position = Vector3(c.x, s.y - 0.35, c.z)
	ceiling_lamp.omni_range = 7.0
	ceiling_lamp.light_energy = 0.7  # evening: the LED strip and bedside lamp set the mood
	ceiling_lamp.light_color = Color(1.0, 0.86, 0.7)
	ceiling_lamp.shadow_enabled = true
	ceiling_lamp.add_to_group(LIGHTS)
	add_child(ceiling_lamp)
	# Soft violet LED strip round the ceiling, same style as the game room.
	var strip_y := s.y - 0.06
	var strips := [
		[Vector3(c.x, strip_y, c.z - s.z / 2.0 + 0.03), 0.0, s.x, Color(0.7, 0.25, 1.0)],
		[Vector3(c.x + s.x / 2.0 - 0.03, strip_y, c.z), -PI / 2.0, s.z, Color(1.0, 0.3, 0.75)],
		[Vector3(c.x, strip_y, c.z + s.z / 2.0 - 0.03), PI, s.x, Color(0.7, 0.25, 1.0)],
	]
	for i in strips.size():
		var spec: Array = strips[i]
		var strip: MeshInstance3D = LedStripScript.new()
		strip.name = "BedroomStrip%d" % i
		strip.setup(spec[2], 0.3 * i, true, spec[3], 1.1, 0xFFFFF, 2.3)  # stops short of the glossy floor
		strip.brightness = 3.5
		strip.position = spec[0]
		strip.rotation.y = spec[1]
		add_child(strip)

	var fan: Node3D = CeilingFanScript.new()
	fan.name = "CeilingFan"
	fan.position = Vector3(c.x, s.y, c.z)
	add_child(fan)

	# Bedroom-coloured facing on the shared wall, around the doorway.
	var west_face := c.x - s.x / 2.0 + 0.005
	var lining := wall
	var north_edge := c.z - s.z / 2.0
	var south_edge := c.z + s.z / 2.0
	var door_end := door_z + door_width
	add_child(Build.box_mesh(Vector3(0.01, s.y, door_z - north_edge), lining, Vector3(west_face, s.y / 2.0, (north_edge + door_z) / 2.0)))
	add_child(Build.box_mesh(Vector3(0.01, s.y, south_edge - door_end), lining, Vector3(west_face, s.y / 2.0, (door_end + south_edge) / 2.0)))
	add_child(Build.box_mesh(Vector3(0.01, s.y - door_height, door_width), lining, Vector3(west_face, (s.y + door_height) / 2.0, door_z + door_width / 2.0)))

	light_switch = LightSwitchScript.new()
	light_switch.name = "BedroomSwitch"
	light_switch.setup(LIGHTS)
	light_switch.position = Vector3(c.x - s.x / 2.0 + 0.011, 1.3, door_z - 0.35)
	light_switch.rotation.y = PI / 2.0
	add_child(light_switch)


func _build_furniture() -> void:
	var c := center
	var east := c.x + SIZE.x / 2.0
	var north := c.z - SIZE.z / 2.0

	Furniture.rug(self, Vector3(c.x + 0.6, 0, c.z + 0.1), Vector2(2.4, 1.8), Materials.surface("bedroom_rug"), Color(0.4, 0.33, 0.26))

	# Bed against the east wall, headboard at the wall. You sit on its long
	# side, which faces north (-Z) toward the dresser.
	bed = ChairScript.new()
	bed.name = "Bed"
	bed.setup(ChairScript.BED, Color(0.55, 0.7, 1.0))  # tint over the knitted blanket
	bed.position = Vector3(east - 1.08, 0, c.z + 0.5)
	bed.rotation.y = PI  # headboard (-X) to the east wall, long side facing north
	add_child(bed)

	# Nightstand by the head of the bed, drawer facing west.
	var stand_xform := Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(east - 0.27, 0, c.z - 0.68))
	nightstand_drawers = Furniture.drawer_unit(self, "Nightstand", stand_xform, 1)
	var stand_top := Furniture.drawer_unit_top(1)
	remote = TVRemoteScript.new()
	remote.setup()
	remote.transform = stand_xform * Transform3D(Basis(Vector3.UP, 0.2), Furniture.in_drawer(nightstand_drawers, 0, Vector3(0.1, 0.02, 0.02)))
	add_child(remote)
	nightstand_drawers[0].contents.append(remote)
	radio = RadioScript.new()
	radio.setup()
	radio.transform = stand_xform * Transform3D(Basis(), Vector3(-0.1, stand_top, 0.05))
	add_child(radio)
	Furniture.lamp(self, (stand_xform * Transform3D(Basis(), Vector3(0.24, stand_top, -0.1))).origin, LIGHTS)
	Furniture.decor(self, "alarm_clock_01", stand_xform * Transform3D(Basis(Vector3.UP, -0.3), Vector3(0.27, stand_top + 0.07, 0.14)))

	# Dresser on the north wall with three drawers; a notebook in the middle one.
	var dresser_xform := Transform3D(Basis(), Vector3(c.x - 0.8, 0, north + 0.27))
	dresser_drawers = Furniture.drawer_unit(self, "Dresser", dresser_xform, 3)
	var notebook := Furniture.small_item(self, "Notebook", "notebook", false, Vector3(0.15, 0.03, 0.21), Color(0.2, 0.4, 0.3),
			dresser_xform * Transform3D(Basis(Vector3.UP, -0.15), Furniture.in_drawer(dresser_drawers, 1, Vector3(-0.1, 0.025, 0.02))))
	notebook.can_sleep = false
	dresser_drawers[1].contents.append(notebook)
	var dresser_top := Furniture.drawer_unit_top(3)
	Furniture.small_item(self, "Mug", "mug", true, Vector3(0.09, 0.11, 0.09), Color(0.9, 0.9, 0.85),
			dresser_xform * Transform3D(Basis(), Vector3(0.2, dresser_top + 0.06, 0.05)))
	Furniture.small_item(self, "Book", "book", false, Vector3(0.17, 0.04, 0.24), Color(0.6, 0.15, 0.2),
			dresser_xform * Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.15, dresser_top + 0.025, 0.0)))

	Furniture.decor(self, "standing_picture_frame_01",
			dresser_xform * Transform3D(Basis(Vector3.UP, PI / 2.0 - 0.25), Vector3(0.04, dresser_top, -0.1)))
	Furniture.poster(self, Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(east - 0.02, 1.65, c.z + 0.5)), Vector2(0.9, 0.55),
			Furniture.gradient_art(Color(0.2, 0.5, 1.0), Color(0.75, 0.2, 0.9)))
	Furniture.decor(self, "wicker_basket_01", Transform3D(Basis(Vector3.UP, 0.4), Vector3(c.x - 1.9, 0, c.z + 1.85)))
	Furniture.plant(self, Vector3(c.x - SIZE.x / 2.0 + 0.45, 0, north + 0.45), "potted_plant_02", 1.2)
	Furniture.decor(self, "wall_clock", Transform3D(Basis(), Vector3(c.x - 0.8, 2.15, north + 0.005)))
	Furniture.poster(self, Transform3D(Basis(), Vector3(c.x + 0.6, 1.7, north + 0.02)), Vector2(0.7, 0.5),
			Furniture.gradient_art(Color(0.95, 0.6, 0.3), Color(0.35, 0.2, 0.55)))


## A window in the south wall looking out on a night sky with a moon.
func _build_window() -> void:
	var c := center
	var z := c.z + SIZE.z / 2.0 + WALL / 2.0
	var frame := Build.material(Color(0.9, 0.9, 0.88), 0.5)
	var window := Node3D.new()
	window.name = "Window"
	window.position = Vector3(c.x + (WINDOW_LEFT + WINDOW_RIGHT) / 2.0, 1.6, z)
	window.add_child(Build.box_mesh(Vector3(1.5, 1.2, 0.02), Build.glow_material(Color(0.04, 0.06, 0.16), 1.0), Vector3(0, 0, 0.12)))  # sky
	var moon := Build.cylinder_mesh(0.1, 0.01, Build.glow_material(Color(1.0, 0.97, 0.85), 1.1), Vector3(0.35, 0.3, 0.1))
	moon.rotation.x = PI / 2.0
	window.add_child(moon)
	for x in [-0.75, 0.0, 0.75]:
		window.add_child(Build.box_mesh(Vector3(0.05, 1.25, 0.06), frame, Vector3(x, 0, -0.1)))
	for y in [-0.6, 0.6]:
		window.add_child(Build.box_mesh(Vector3(1.55, 0.05, 0.06), frame, Vector3(0, y, -0.1)))
	window.add_child(Build.box_mesh(Vector3(1.6, 0.04, 0.2), frame, Vector3(0, -0.62, -0.18)))  # sill
	add_child(window)
	var moonlight := SpotLight3D.new()
	moonlight.name = "Moonlight"
	moonlight.position = Vector3(c.x + (WINDOW_LEFT + WINDOW_RIGHT) / 2.0, 2.3, z - 0.5)
	moonlight.rotation.x = -0.5
	moonlight.rotation.y = PI
	moonlight.light_color = Color(0.55, 0.65, 1.0)
	moonlight.light_energy = 1.2
	moonlight.spot_range = 6.0
	moonlight.spot_angle = 40.0
	moonlight.shadow_enabled = false
	add_child(moonlight)


func _to_layer_2(node: Node) -> void:
	if node is VisualInstance3D and not node is Light3D:
		(node as VisualInstance3D).layers = 2
	for child in node.get_children():
		_to_layer_2(child)
