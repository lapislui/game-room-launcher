extends Node3D
## Builds the launcher room, sets up controls and spawns the player.
## The room is generated in code so it stays easy to resize and restyle.

const ROOM_SIZE := Vector3(12.0, 4.0, 12.0)  # width (x), height (y), depth (z)
const WALL_THICKNESS := 0.3
const PLAYER_SPAWN := Vector3(0.0, 0.05, 4.0)

const PlayerScript := preload("res://scripts/player.gd")

const FLOOR_COLOR := Color(0.32, 0.24, 0.18)
const WALL_COLOR := Color(0.78, 0.74, 0.68)
const CEILING_COLOR := Color(0.9, 0.9, 0.9)


func _ready() -> void:
	_setup_input_map()
	_build_environment()
	_build_room()
	_spawn_props()
	_spawn_player()
	_build_hud()


# Controls live here (not in project.godot) so the bindings are readable in one place.
func _setup_input_map() -> void:
	var bindings := {
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE],
		"sprint": [KEY_SHIFT],
		"toggle_mouse": [KEY_ESCAPE],
	}
	for action: String in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for keycode: Key in bindings[action]:
			var event := InputEventKey.new()
			event.physical_keycode = keycode
			InputMap.action_add_event(action, event)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.05, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.55, 0.65)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var light_positions: Array[Vector3] = [
		Vector3(-3.0, ROOM_SIZE.y - 0.5, -3.0),
		Vector3(3.0, ROOM_SIZE.y - 0.5, 3.0),
	]
	for pos in light_positions:
		var light := OmniLight3D.new()
		light.position = pos
		light.omni_range = 10.0
		light.light_energy = 1.4
		light.light_color = Color(1.0, 0.9, 0.78)
		light.shadow_enabled = true
		add_child(light)


func _build_room() -> void:
	var w := ROOM_SIZE.x
	var h := ROOM_SIZE.y
	var d := ROOM_SIZE.z
	var t := WALL_THICKNESS

	_add_static_box("Floor", Vector3(w, t, d), Vector3(0, -t / 2.0, 0), FLOOR_COLOR)
	_add_static_box("Ceiling", Vector3(w, t, d), Vector3(0, h + t / 2.0, 0), CEILING_COLOR)
	_add_static_box("WallNorth", Vector3(w + 2.0 * t, h, t), Vector3(0, h / 2.0, -d / 2.0 - t / 2.0), WALL_COLOR)
	_add_static_box("WallSouth", Vector3(w + 2.0 * t, h, t), Vector3(0, h / 2.0, d / 2.0 + t / 2.0), WALL_COLOR)
	_add_static_box("WallWest", Vector3(t, h, d), Vector3(-w / 2.0 - t / 2.0, h / 2.0, 0), WALL_COLOR)
	_add_static_box("WallEast", Vector3(t, h, d), Vector3(w / 2.0 + t / 2.0, h / 2.0, 0), WALL_COLOR)


func _add_static_box(node_name: String, size: Vector3, pos: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.add_child(_make_collision(size))
	body.add_child(_make_mesh(size, color, 0.85))
	add_child(body)
	return body


# Loose crates you can bump into. They prove the physics works and will be
# replaced by game objects in the next phase.
func _spawn_props() -> void:
	var crates := [
		{"pos": Vector3(2.0, 0.6, -2.0), "size": 0.6, "color": Color(0.8, 0.45, 0.2)},
		{"pos": Vector3(-2.5, 0.6, -1.0), "size": 0.5, "color": Color(0.25, 0.55, 0.8)},
		{"pos": Vector3(0.5, 0.6, -3.5), "size": 0.7, "color": Color(0.35, 0.7, 0.4)},
		{"pos": Vector3(2.2, 1.4, -2.0), "size": 0.45, "color": Color(0.75, 0.3, 0.45)},
	]
	for i in crates.size():
		var c: Dictionary = crates[i]
		var size := Vector3.ONE * float(c["size"])
		var body := RigidBody3D.new()
		body.name = "Crate%d" % i
		body.mass = 2.0
		body.position = c["pos"]
		body.add_child(_make_collision(size))
		body.add_child(_make_mesh(size, c["color"], 0.6))
		add_child(body)


func _spawn_player() -> void:
	var player: CharacterBody3D = PlayerScript.new()
	player.name = "Player"
	player.position = PLAYER_SPAWN
	add_child(player)


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	add_child(hud)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(center)

	var crosshair := ColorRect.new()
	crosshair.custom_minimum_size = Vector2(6, 6)
	crosshair.color = Color(1, 1, 1, 0.85)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(crosshair)

	var hint := Label.new()
	hint.text = "WASD move   Shift sprint   Space jump   Esc free mouse   Click to look again"
	hint.position = Vector2(16, 12)
	hint.modulate = Color(1, 1, 1, 0.7)
	hud.add_child(hint)


func _make_collision(size: Vector3) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	return collision


func _make_mesh(size: Vector3, color: Color, roughness: float) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	return mesh_instance
