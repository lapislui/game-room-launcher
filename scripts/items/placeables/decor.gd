extends Placeable
## Decor: a wall shelf and a poster (on walls), a potted plant, a rug, a
## bench (sit on it) and a table.

const POSTER_COLOURS := [
	[Color(0.17, 0.12, 0.36), Color(1.0, 0.6, 0.24), Color(1.0, 0.31, 0.85)],
	[Color(0.05, 0.25, 0.3), Color(0.3, 0.95, 0.8), Color(1.0, 0.85, 0.3)],
	[Color(0.35, 0.08, 0.15), Color(1.0, 0.8, 0.4), Color(0.5, 0.7, 1.0)],
	[Color(0.1, 0.1, 0.12), Color(0.95, 0.3, 0.3), Color(0.95, 0.95, 0.95)],
]

var variant := -1


func build_look() -> void:
	var wood := Materials.surface("fence_wood", Color(0.95, 0.8, 0.62))
	match item_id:
		"wall_shelf":
			add_child(Build.box_mesh(Vector3(0.9, 0.04, 0.22), wood, Vector3(0, 0, 0.11)))
			for x in [-0.36, 0.36]:
				add_child(Build.box_mesh(Vector3(0.03, 0.16, 0.18), wood, Vector3(x, -0.08, 0.09)))
			add_child(Build.box_shape(Vector3(0.9, 0.06, 0.22), Vector3(0, 0, 0.11)))
		"poster":
			if variant < 0:
				variant = randi() % POSTER_COLOURS.size()
			var c: Array = POSTER_COLOURS[variant]
			add_child(Build.box_mesh(Vector3(0.62, 0.86, 0.02), Build.material(Color(0.95, 0.95, 0.95), 0.8), Vector3(0, 0, 0.01)))
			add_child(Build.box_mesh(Vector3(0.56, 0.8, 0.01), Build.material(c[0], 0.9), Vector3(0, 0, 0.025)))
			var sun := Build.cylinder_mesh(0.13, 0.01, Build.glow_material(c[1], 0.4), Vector3(0, 0.12, 0.033))
			sun.rotation.x = PI / 2.0
			add_child(sun)
			add_child(Build.box_mesh(Vector3(0.56, 0.06, 0.012), Build.glow_material(c[2], 0.5), Vector3(0, -0.2, 0.033)))
			add_child(Build.box_mesh(Vector3(0.56, 0.035, 0.012), Build.glow_material(c[1].lerp(c[2], 0.5), 0.4), Vector3(0, -0.29, 0.033)))
			add_child(Build.box_shape(Vector3(0.62, 0.86, 0.04), Vector3(0, 0, 0.02)))
		"potted_plant":
			add_child(Build.cylinder_mesh(0.17, 0.32, Build.material(Color(0.79, 0.42, 0.24), 0.8), Vector3(0, 0.16, 0)))
			var leaf := Build.material(Color(0.31, 0.7, 0.29), 0.8)
			for k in 7:
				var a := k * TAU / 7.0
				var blade := Build.sphere_mesh(0.09, leaf, Vector3(cos(a) * 0.12, 0.5 + (k % 3) * 0.08, sin(a) * 0.12))
				blade.scale = Vector3(0.6, 1.8, 0.6)
				blade.rotation = Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5)
				add_child(blade)
			add_child(Build.cylinder_shape(0.18, 0.75, Vector3(0, 0.375, 0)))
		"rug":
			add_child(Build.box_mesh(Vector3(1.6, 0.012, 1.1), Build.material(Color(0.72, 0.29, 0.48), 1.0), Vector3(0, 0.006, 0)))
			add_child(Build.box_mesh(Vector3(1.2, 0.014, 0.75), Build.material(Color(1.0, 0.84, 0.42), 1.0), Vector3(0, 0.007, 0)))
			add_child(Build.box_shape(Vector3(1.6, 0.02, 1.1), Vector3(0, 0.01, 0)))
		"bench":
			add_to_group("bench")  # townspeople can wait on it with your reminders
			add_child(Build.box_mesh(Vector3(1.4, 0.06, 0.4), wood, Vector3(0, 0.45, 0)))
			add_child(Build.box_mesh(Vector3(1.4, 0.3, 0.05), wood, Vector3(0, 0.68, -0.18), Vector3(-0.15, 0, 0)))
			var metal := Build.material(Color(0.33, 0.36, 0.4), 0.4, 0.7)
			for x in [-0.6, 0.6]:
				add_child(Build.box_mesh(Vector3(0.05, 0.45, 0.38), metal, Vector3(x, 0.225, 0)))
			add_child(Build.box_shape(Vector3(1.4, 0.5, 0.42), Vector3(0, 0.25, 0)))
		"table":
			add_child(Build.box_mesh(Vector3(1.0, 0.05, 0.7), wood, Vector3(0, 0.74, 0)))
			for x in [-0.44, 0.44]:
				for z in [-0.29, 0.29]:
					add_child(Build.box_mesh(Vector3(0.05, 0.72, 0.05), wood, Vector3(x, 0.36, z)))
			add_child(Build.box_shape(Vector3(1.0, 0.77, 0.7), Vector3(0, 0.385, 0)))


func mount() -> String:
	return "wall" if item_id == "wall_shelf" or item_id == "poster" else "floor"


func footprint() -> Vector3:
	match item_id:
		"wall_shelf":
			return Vector3(0.9, 0.2, 0.22)
		"poster":
			return Vector3(0.62, 0.86, 0.04)
		"potted_plant":
			return Vector3(0.36, 0.75, 0.36)
		"rug":
			return Vector3(1.6, 0.02, 1.1)
		"bench":
			return Vector3(1.4, 0.8, 0.42)
		"table":
			return Vector3(1.0, 0.77, 0.7)
	return Vector3(0.5, 0.5, 0.5)


func info() -> String:
	return "%s      [E]  Sit" % ItemDB.display_name(item_id) if item_id == "bench" else ItemDB.display_name(item_id)


func get_prompt() -> String:
	if item_id == "bench":
		return "%s      [Hold E]  Pick up" % info()
	return super.get_prompt()


func use(player: Node) -> void:
	if item_id == "bench":
		player.sit(self)


## Sitting on the bench (the player's seat hooks, like a chair's). The bench
## faces +Z.
func get_seat_feet() -> Vector3:
	var p := global_transform * Vector3(0, 0, 0.02)
	p.y += 1.15 - 1.6  # eyes about 1.15 m up when sat
	return p


func get_seat_yaw() -> float:
	return global_rotation.y + PI


func get_stand_point() -> Vector3:
	var p := global_transform * Vector3(0, 0, 0.75)
	p.y = global_position.y + 0.05
	return p


func get_state() -> Dictionary:
	return {"variant": variant} if item_id == "poster" else {}


func set_state(state: Dictionary) -> void:
	if item_id == "poster" and int(state.get("variant", variant)) != variant:
		variant = int(state.get("variant", 0))
		for child in get_children():
			child.free()
		build_look()
