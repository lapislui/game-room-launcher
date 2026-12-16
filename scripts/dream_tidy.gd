class_name DreamTidy
extends Node
## "It was all a dream": one key (H) and the house tidies itself. The screen
## goes soft and dreamy, a chime plays, and every loose object (the mug, the
## books, the remote, the controller, the duck, the jerrycan, game cases left
## lying about, things on the car seat) lifts up, drifts back along a gentle
## arc trailing sparkles, and settles exactly where it started.
## Things in your backpack, things you've put down yourself (panels, planters)
## and the case in the console stay where they are.

signal finished(count: int)

const FLIGHT := 2.2  # seconds each object takes to fly home
const STAGGER := 0.07  # seconds between one object setting off and the next
const LIFT := 1.1  # how high the arc rises above the straight line

var main: Node
var running := false
var _overlay: ColorRect


func _init(owner_main: Node, overlay: ColorRect) -> void:
	name = "DreamTidy"
	main = owner_main
	_overlay = overlay


## Everything that's out of place and free to fly home.
func strays() -> Array[Pickable]:
	# Things riding in an open drawer are where they belong: in their drawer.
	var in_open_drawers := {}
	for node in main.find_children("*", "AnimatableBody3D", true, false):
		if node.get("contents") != null and node.get("is_open"):
			for item: Node in node.contents:
				in_open_drawers[item] = true
	var found: Array[Pickable] = []
	for node in main.find_children("*", "RigidBody3D", true, false):
		var item := node as Pickable
		if item == null or item is ItemPickup or Inventory.is_stashed(item) or item.locked:
			continue
		if item.held and item.holder != null:
			continue  # sorted out by run(): it's let go first
		if in_open_drawers.has(item) and item.global_position.distance_to(item.home_transform.origin) < 0.7:
			continue
		if not item.is_home():
			found.append(item)
	return found


func run() -> int:
	if running:
		return 0
	running = true
	var player: Node = main.player
	# Whatever you're carrying joins in (a pocketed thing goes back in the pocket).
	if player.held:
		if player._held_slot >= 0:
			player.release_held_into_pocket()
		else:
			player.release_held()
	var car: Node = main.car
	var items := strays()
	if items.is_empty():
		running = false
		main.show_toast("Everything's already where it belongs.")
		finished.emit(0)
		return 0
	Sfx.play_at(player, "chime", -2.0, 0.85)
	var dream := create_tween()
	dream.tween_method(_set_dream, 0.0, 1.0, 0.6)
	var flights := 0
	for k in items.size():
		var item := items[k]
		if car and car.cargo.has(item):
			car.unload(item, _home_parent(item))
		_fly_home(item, k * STAGGER)
		flights += 1
	await get_tree().create_timer(FLIGHT + items.size() * STAGGER + 0.15).timeout
	Sfx.play_at(player, "chime", -6.0, 1.25)
	var wake := create_tween()
	wake.tween_method(_set_dream, 1.0, 0.0, 0.9)
	await wake.finished
	running = false
	main.show_toast("Like a dream: everything floated back to its place. (%d things)" % flights)
	finished.emit(flights)
	return flights


## The node an object started under, from the path it was saved under.
func _home_parent(item: Pickable) -> Node:
	if item.has_meta("save_id"):
		var parent := main.get_node_or_null(NodePath(str(item.get_meta("save_id")).get_base_dir()))
		if parent:
			return parent
	return main


func _fly_home(item: Pickable, delay: float) -> void:
	var start := item.global_transform
	var end := item.home_transform
	item.freeze = true
	item.linear_velocity = Vector3.ZERO
	item.angular_velocity = Vector3.ZERO
	var layer := item.collision_layer
	var mask := item.collision_mask
	item.collision_layer = 0  # glides through furniture on the way
	item.collision_mask = 0
	var sparkles := _sparkles()
	item.add_child(sparkles)
	var spin := randf_range(-1.0, 1.0) * TAU
	var tween := item.create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func() -> void: sparkles.emitting = true)
	tween.tween_method(func(t: float) -> void:
		var eased := ease(t, -2.2)  # slow start, slow landing
		var mid := (start.origin + end.origin) / 2.0 + Vector3.UP * (LIFT + start.origin.distance_to(end.origin) * 0.15)
		var a := start.origin.lerp(mid, eased)
		var b := mid.lerp(end.origin, eased)
		var turn := Basis(Vector3.UP, spin * sin(eased * PI) * 0.5)
		var rot := start.basis.get_rotation_quaternion().slerp(end.basis.get_rotation_quaternion(), eased)
		item.global_transform = Transform3D(turn * Basis(rot), a.lerp(b, eased)),
		0.0, 1.0, FLIGHT)
	tween.tween_callback(func() -> void:
		item.global_transform = end
		item.collision_layer = layer
		item.collision_mask = mask
		item.freeze = item.get("kind") == "game"  # cases sit fixed on their shelves; the rest is loose again
		item.sleeping = true
		sparkles.emitting = false
		Sfx.play_at(item, "pickup", -12.0, 1.4))
	tween.tween_interval(1.0)
	tween.tween_callback(sparkles.queue_free)


## A trail of soft golden specks.
static func _sparkles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "DreamSparkles"
	p.emitting = false
	p.amount = 24
	p.lifetime = 0.9
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12
	p.gravity = Vector3(0, 0.25, 0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.25
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var quad := QuadMesh.new()
	quad.size = Vector2(0.035, 0.035)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.85, 0.55)
	mat.vertex_color_use_as_albedo = true
	var dot := GradientTexture2D.new()  # a soft round speck, not a square
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.width = 32
	dot.height = 32
	var fall := Gradient.new()
	fall.set_color(0, Color(1, 1, 1, 1))
	fall.set_color(1, Color(1, 1, 1, 0))
	dot.gradient = fall
	mat.albedo_texture = dot
	quad.material = mat
	p.mesh = quad
	var colours := Gradient.new()
	colours.set_color(0, Color(1.0, 0.95, 0.7, 1.0))
	colours.set_color(1, Color(0.8, 0.55, 1.0, 0.0))
	p.color_ramp = colours
	p.layers = 1 | 2 | DayNight.OUTSIDE
	return p


func _set_dream(amount: float) -> void:
	if _overlay:
		(_overlay.material as ShaderMaterial).set_shader_parameter("amount", amount)
		_overlay.visible = amount > 0.001
