class_name BuildMode
extends Node3D
## Placing and building, from your inventory.
##
## Place (Nomad Drive style): things from your backpack (panels, planters,
## crates, decor...) snap to a visible 0.25 m grid on floors, roofs and the
## ground, onto walls (shelves, lamps, posters), and onto the car's roof rack,
## where they ride along. R turns them a quarter at a time.
##
## Build (Solarpunk style): floors, walls, windows, doorways, glass walls,
## pillars, railings, stairs and roofs in wood or stone, snapping to a 2 m
## grid, paid for with planks, stone blocks and glass. Hold E on a piece to
## take it down and get the materials back.
##
## B toggles build mode (Tab switches Place / Build, F changes the material,
## 1-9 or the wheel picks, LMB places, B or Esc leaves). Outside build mode,
## selecting a placeable in the hotbar shows the same grid and ghost.

signal changed

const REACH := 7.0
const ITEM_GRID := 0.25
const CAR_RACK_MIN_Y := 0.3  # car-local: only up on the car, not its sides

var main: Node
var player: Node
var active := false
var tab := "place"  # or "build"
var index := 0
var material_kind := "wood"
var turns := 0  # quarter turns
var ghost: Node3D
var ghost_id := ""
var valid := false
var reason := ""
var target := Transform3D.IDENTITY
var target_parent: Node = null  # where it'd go: placed things, or the car
var grid: MeshInstance3D
var _ghost_mat: StandardMaterial3D
var _grid_mat: ShaderMaterial


func _init(owner_main: Node) -> void:
	name = "BuildMode"
	main = owner_main


func _ready() -> void:
	player = main.player
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.albedo_color = Color(0.4, 1.0, 0.55, 0.4)
	grid = MeshInstance3D.new()
	grid.name = "PlacementGrid"
	var quad := QuadMesh.new()
	quad.size = Vector2(4.5, 4.5)
	grid.mesh = quad
	_grid_mat = ShaderMaterial.new()
	_grid_mat.shader = preload("res://shaders/build_grid.gdshader")
	grid.material_override = _grid_mat
	grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grid.layers = 1 | 2 | DayNight.OUTSIDE
	grid.visible = false
	add_child(grid)


# ---------------------------------------------------------------- the catalogue

func entries() -> Array[String]:
	var out: Array[String] = []
	if tab == "build":
		for shape: String in Structure.SHAPES:
			out.append(Structure.id_for(shape, "wood" if shape == "glasswall" else material_kind))
		return out
	var seen := {}
	for i in player.inventory.size():
		var s: Variant = player.inventory.get_slot(i)
		if s != null and ItemDB.kind(str(s["id"])) == "place" and not seen.has(s["id"]):
			seen[s["id"]] = true
			out.append(str(s["id"]))
	return out


## The piece or item being placed right now, or "".
func current_id() -> String:
	if active:
		var list := entries()
		if list.is_empty():
			return ""
		index = clampi(index, 0, list.size() - 1)
		return list[index]
	var id: String = player.selected_id()
	if ItemDB.kind(id) == "place" and player.held == null and player.seated_on == null and player.driving == null:
		return id
	return ""


static func is_structure(id: String) -> bool:
	return id.begins_with("s_")


## Do you have what it takes to place one?
func can_afford(id: String) -> bool:
	if is_structure(id):
		for need: Array in Structure.cost_of(id):
			if player.inventory.count_of(need[0]) < int(need[1]):
				return false
		return true
	return player.inventory.count_of(id) > 0


func cost_text(id: String) -> String:
	if not is_structure(id):
		return "x%d" % player.inventory.count_of(id)
	var parts := []
	for need: Array in Structure.cost_of(id):
		parts.append("%d %s" % [need[1], ItemDB.display_name(need[0]).to_lower()])
	return ", ".join(parts)


static func name_of(id: String) -> String:
	if is_structure(id):
		var p := Structure.parse(id)
		var shape: String = {"glasswall": "Glass wall", "door": "Doorway"}.get(p[0], str(p[0]).capitalize())
		return shape if p[0] == "glasswall" else "%s (%s)" % [shape, p[1]]
	return ItemDB.display_name(id)


static func icon_of(id: String) -> Texture2D:
	if is_structure(id):
		return ItemDB.icon("piece_" + str(Structure.parse(id)[0]))
	return ItemDB.icon(id)


# ---------------------------------------------------------------- controls

func toggle() -> void:
	set_active(not active)


func set_active(on: bool) -> void:
	if on and (player.driving or player.seated_on):
		return
	active = on
	if on:
		player.release_held_into_pocket()
		if entries().is_empty() and tab == "place":
			tab = "build"
	changed.emit()


func switch_tab() -> void:
	tab = "build" if tab == "place" else "place"
	index = 0
	changed.emit()


func cycle_material() -> void:
	material_kind = "stone" if material_kind == "wood" else "wood"
	changed.emit()


func pick(step: int) -> void:
	var count := entries().size()
	if count > 0:
		index = posmod(index + step, count)
	changed.emit()


func turn() -> void:
	turns = (turns + 1) % 4


func _unhandled_input(event: InputEvent) -> void:
	if not active or player.input_locked:
		return
	var handled := true
	var wheel := event as InputEventMouseButton
	if wheel and wheel.pressed and (wheel.button_index == MOUSE_BUTTON_WHEEL_UP or wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		pick(-1 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	elif event.is_action_pressed("build_mode") or event.is_action_pressed("menu") \
			or (event is InputEventJoypadButton and event.is_action_pressed("crouch_toggle")):
		set_active(false)
	elif event.is_action_pressed("inventory"):
		switch_tab()
	elif event.is_action_pressed("flashlight") or event.is_action_pressed("drop_item"):
		cycle_material()
	elif event.is_action_pressed("rotate_item"):
		turn()
	elif event.is_action_pressed("hotbar_prev"):
		pick(-1)
	elif event.is_action_pressed("hotbar_next"):
		pick(1)
	elif event.is_action_pressed("throw"):
		place()
	else:
		handled = false
		for i in 9:
			if event.is_action_pressed("hotbar_%d" % (i + 1)):
				index = i
				changed.emit()
				handled = true
	if handled:
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- previewing

func _physics_process(_delta: float) -> void:
	var id := current_id()
	if id.is_empty():
		_clear()
		return
	if id != ghost_id:
		_make_ghost(id)
	_aim(id)


func _clear() -> void:
	if ghost:
		ghost.queue_free()
		ghost = null
	ghost_id = ""
	valid = false
	grid.visible = false


func _make_ghost(id: String) -> void:
	if ghost:
		ghost.queue_free()
	ghost_id = id
	ghost = Node3D.new()
	ghost.name = "BuildGhost"
	var look := Placeable.create(id)
	for child in look.get_children():
		look.remove_child(child)
		if child is CollisionShape3D:
			child.free()
		else:
			ghost.add_child(child)
			for shape: CollisionShape3D in child.find_children("*", "CollisionShape3D", true, false):
				shape.free()
	look.free()
	for mesh: GeometryInstance3D in ghost.find_children("*", "GeometryInstance3D", true, false):
		mesh.material_override = _ghost_mat
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for light: Light3D in ghost.find_children("*", "Light3D", true, false):
		light.visible = false
	Placeable.apply_layer(ghost, 1 | 2 | DayNight.OUTSIDE)
	add_child(ghost)


func _cast(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [player.get_rid()]
	return main.get_world_3d().direct_space_state.intersect_ray(query)


## Works out where the thing would go, and whether it can.
func _aim(id: String) -> void:
	var cam: Camera3D = player.camera
	var from: Vector3 = player.head.global_position
	var hit := _cast(from, from - cam.global_basis.z * REACH)
	if hit.is_empty():
		ghost.visible = false
		grid.visible = false
		valid = false
		reason = "Look at the ground, a floor or a wall"
		return
	var point: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	var thing: Object = hit["collider"]
	target_parent = main.placed_root
	var ok := true
	reason = ""
	if is_structure(id):
		ok = _snap_structure(id, point, normal, thing)
	else:
		ok = _snap_item(id, point, normal, thing)
	if ok and not can_afford(id):
		ok = false
		reason = "Not enough materials (%s)" % cost_text(id) if is_structure(id) else "You haven't got one"
	if ok and not _room_for(id):
		ok = false
		reason = "Something's in the way"
	valid = ok
	ghost.visible = true
	ghost.global_transform = target
	_ghost_mat.albedo_color = Color(0.4, 1.0, 0.55, 0.4) if ok else Color(1.0, 0.35, 0.3, 0.4)
	_grid_mat.set_shader_parameter("colour", Color(0.55, 0.9, 1.0, 0.8) if ok else Color(1.0, 0.55, 0.5, 0.7))


func _show_grid(at: Vector3, normal: Vector3, axis_u: Vector3, axis_v: Vector3, cell: float) -> void:
	grid.visible = true
	var z := normal.normalized()
	var x := (axis_u - z * axis_u.dot(z)).normalized()
	grid.global_transform = Transform3D(Basis(x, z.cross(x), z), at + z * 0.02)  # the quad faces its +Z
	_grid_mat.set_shader_parameter("axis_u", axis_u)
	_grid_mat.set_shader_parameter("axis_v", axis_v)
	_grid_mat.set_shader_parameter("origin", at)
	_grid_mat.set_shader_parameter("cell", cell)
	_grid_mat.set_shader_parameter("radius", 2.2 if cell >= 1.0 else 1.4)


static func _snap(value: float, step: float) -> float:
	return roundf(value / step) * step


func _snap_item(id: String, point: Vector3, normal: Vector3, thing: Object) -> bool:
	var mount := Placeable.mount_of(id)
	if mount == "wall":
		if absf(normal.y) > 0.35:
			reason = "This goes on a wall"
			_wall_ghost(point, normal)
			return false
		_wall_ghost(point, normal)
		return true
	if normal.y < 0.7:
		reason = "Needs flat ground, a floor or a roof"
		target = Transform3D(Basis(Vector3.UP, player.rotation.y + PI + turns * PI / 2.0), point)
		grid.visible = false
		return false
	if thing is Car:
		var car: Car = thing
		var local := car.to_local(point)
		if local.y < CAR_RACK_MIN_Y:
			reason = "Put things on the car's roof rack"
			target = Transform3D(Basis.IDENTITY, point)
			return false
		local = Vector3(_snap(local.x, ITEM_GRID), local.y, _snap(local.z, ITEM_GRID))
		target = car.global_transform * Transform3D(Basis(Vector3.UP, turns * PI / 2.0), local)
		target_parent = car
		_show_grid(target.origin, car.global_basis.y, car.global_basis.x, car.global_basis.z, ITEM_GRID)
		return true
	var snap_at := Vector3(_snap(point.x, ITEM_GRID), point.y, _snap(point.z, ITEM_GRID))
	target = Transform3D(Basis(Vector3.UP, _facing_turns()), snap_at)
	_show_grid(snap_at, Vector3.UP, Vector3.RIGHT, Vector3.BACK, ITEM_GRID)
	return true


## Quarter turns, starting from the one that faces you.
func _facing_turns() -> float:
	var base := roundf((player.rotation.y + PI) / (PI / 2.0)) * (PI / 2.0)
	return base + turns * PI / 2.0


func _wall_ghost(point: Vector3, normal: Vector3) -> void:
	var out := Vector3(normal.x, 0, normal.z).normalized()
	if out.length() < 0.1:
		out = Vector3.BACK
	var along := Vector3.UP.cross(out).normalized()
	var snap_at := point
	var a := _snap(point.dot(along), ITEM_GRID) - point.dot(along)
	snap_at += along * a
	snap_at.y = _snap(point.y, ITEM_GRID)
	target = Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), snap_at + out * 0.005)
	_show_grid(snap_at, out, along, Vector3.UP, ITEM_GRID)


func _snap_structure(id: String, point: Vector3, normal: Vector3, thing: Object) -> bool:
	var shape: String = Structure.parse(id)[0]
	var cell := Structure.CELL
	var p := point
	if absf(normal.y) < 0.5:
		p += normal * 0.3  # aiming at a wall's face: build in the cell in front of it
	var base_y := p.y
	if thing is Placeable and str(thing.get("item_id")).begins_with("s_"):
		base_y = _snap(point.y, 0.05)
	var ix := floorf(p.x / cell)
	var iz := floorf(p.z / cell)
	var kind := Structure.snap_kind(shape)
	var spot := Vector3.ZERO
	var yaw := 0.0
	match kind:
		"cell":
			spot = Vector3((ix + 0.5) * cell, base_y, (iz + 0.5) * cell)
			yaw = turns * PI / 2.0
			if shape == "stairs":
				spot += Basis(Vector3.UP, yaw) * Vector3(0, 0, -cell / 2.0)  # two cells long
		"corner":
			spot = Vector3(_snap(p.x, cell), base_y, _snap(p.z, cell))
		"edge":
			var fx := p.x / cell - ix
			var fz := p.z / cell - iz
			var best := minf(minf(fx, 1.0 - fx), minf(fz, 1.0 - fz))
			if best == fx or best == 1.0 - fx:
				spot = Vector3((ix + (0.0 if best == fx else 1.0)) * cell, base_y, (iz + 0.5) * cell)
				yaw = PI / 2.0
			else:
				spot = Vector3((ix + 0.5) * cell, base_y, (iz + (0.0 if best == fz else 1.0)) * cell)
				yaw = 0.0
	target = Transform3D(Basis(Vector3.UP, yaw), spot)
	_show_grid(Vector3(spot.x, base_y, spot.z), Vector3.UP, Vector3.RIGHT, Vector3.BACK, cell)
	for node in get_tree().get_nodes_in_group("placeable"):
		var gap: Vector3 = node.global_position - spot if node is Node3D else Vector3.ONE * 9.0
		if node is Placeable and node.item_id == id and Vector2(gap.x, gap.z).length() < 0.05 and absf(gap.y) < 0.3 \
				and absf(angle_difference(node.global_rotation.y, yaw)) < 0.05:
			reason = "There's one there already"
			return false
	return true


## Nothing solid in the way. Building pieces may run into the ground and each
## other (foundations into a hillside, walls meeting at corners).
func _room_for(id: String) -> bool:
	var size: Vector3 = Placeable.footprint_of(id)
	var box := BoxShape3D.new()
	box.size = (size - Vector3(0.08, 0.08, 0.08)).max(Vector3(0.02, 0.02, 0.02))
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	var centre := Vector3(0, size.y / 2.0 + 0.05, 0)
	if Placeable.mount_of(id) == "wall":
		centre = Vector3(0, 0, size.z / 2.0 + 0.03)
	query.transform = target * Transform3D(Basis.IDENTITY, centre)
	query.exclude = [player.get_rid()]
	if target_parent is Car:
		query.exclude.append((target_parent as Car).get_rid())
	for hit in main.get_world_3d().direct_space_state.intersect_shape(query, 8):
		var other: Object = hit["collider"]
		if is_structure(id) and other is Node and (str((other as Node).name) == "Terrain" \
				or (other is Placeable and str(other.get("item_id")).begins_with("s_"))):
			continue
		return false
	return true


# ---------------------------------------------------------------- placing

## Puts the current thing down where the ghost is. Returns it, or null.
func place() -> Node:
	var id := current_id()
	if id.is_empty() or not valid:
		if not reason.is_empty():
			player.toast(reason)
		return null
	var piece := Placeable.create(id)
	if piece == null:
		return null
	var parent: Node = target_parent if is_instance_valid(target_parent) else main.placed_root
	parent.add_child(piece)
	piece.global_transform = target
	if parent is Car:
		(parent as Car).add_collision_exception_with(piece)
		Placeable.apply_layer(piece, 1 | 2 | DayNight.OUTSIDE)
	else:
		Placeable.apply_layer(piece, main.layer_for(target.origin))
	_pay(id)
	Sfx.play_at(piece, "thud", -6.0, 0.9 if is_structure(id) else 1.1)
	player.did("build" if is_structure(id) else "place")
	if parent is Car:
		player.did("place_on_car")
	changed.emit()
	return piece


func _pay(id: String) -> void:
	if is_structure(id):
		for need: Array in Structure.cost_of(id):
			_take(need[0], int(need[1]))
	elif not active and player.selected_id() == id:
		player.consume_selected(1)
	else:
		_take(id, 1)


func _take(id: String, n: int) -> void:
	var left := n
	for i in player.inventory.size():
		if left <= 0:
			break
		var s: Variant = player.inventory.get_slot(i)
		if s != null and s["id"] == id:
			var here := mini(left, int(s["count"]))
			player.inventory.take(i, here)
			left -= here


## Taking a building piece down gives its materials back.
static func refund(player_node: Node, id: String) -> void:
	for need: Array in Structure.cost_of(id):
		player_node.give(need[0], int(need[1]))


func prompt() -> String:
	var id := current_id()
	if id.is_empty():
		return "Nothing to place: get things from the stalls, or Tab for the Build tab" if active else ""
	if valid:
		return "[LMB]  Place %s      [R]  Rotate" % name_of(id).to_lower() if not is_structure(id) else "[LMB]  Build %s (%s)      [R]  Rotate" % [name_of(id).to_lower(), cost_text(id)]
	return reason
