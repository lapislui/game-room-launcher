class_name Wildlife
extends Node3D
## Life on the island: flocks of birds wheeling over the hills by day,
## seagulls circling the shore, rabbits in the meadows (they bolt if you get
## close), butterflies round the garden by day and fireflies at night.
## All cheap: simple shapes moved in code, a few dozen at most.

var main: Node
var island: Island
var birds: Array = []  # [node, flock centre (Vector3), radius, speed, phase, wings]
var gulls: Array = []
var rabbits: Array = []  # [node, target (Vector2), hop_t, from (Vector3), wait]
var butterflies: Array = []  # [node, home (Vector3), phase]
var fireflies: CPUParticles3D
var _clock := 0.0
var detail := 1.0  # 0.5 on battery saver


func _init(owner_main: Node) -> void:
	name = "Wildlife"
	main = owner_main


func build() -> void:
	island = main.world.island
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	# Three flocks over the hills.
	for f in 3:
		var centre := Vector3(Island.CENTER.x + rng.randf_range(-70, 70), rng.randf_range(28, 40), Island.CENTER.y + rng.randf_range(-70, 70))
		var radius := rng.randf_range(25, 45)
		for b in 6:
			birds.append(_flyer(Color(0.15, 0.13, 0.12), 0.18, centre, radius + rng.randf_range(-4, 4), rng.randf_range(0.18, 0.26), rng.randf() * TAU + b * 0.12))
	# Gulls along the south and east shores.
	for g in 5:
		var angle := rng.randf_range(0.0, PI)
		var at := Island.CENTER + Vector2.from_angle(angle) * (Island.RADIUS + 5.0)
		gulls.append(_flyer(Color(0.95, 0.95, 0.95), 0.28, Vector3(at.x, 14.0 + g * 2.0, at.y), rng.randf_range(12, 25), rng.randf_range(0.25, 0.4), rng.randf() * TAU))
	# Rabbits in the meadows round the house and the hills.
	for r in 6:
		var spot := _meadow_spot(rng)
		var rabbit := _rabbit()
		rabbit.position = Vector3(spot.x, island.height_at(spot.x, spot.y), spot.y)
		add_child(rabbit)
		rabbits.append([rabbit, spot, 1.0, rabbit.position, rng.randf_range(0, 4)])
	# Butterflies by the garden and the yard.
	for k in 8:
		var home := Vector3(rng.randf_range(-15, 22), 0.0, rng.randf_range(6, 18))
		home.y = island.height_at(home.x, home.z) + 0.8
		var colour: Color = [Color(1.0, 0.85, 0.2), Color(0.95, 0.5, 0.9), Color(0.5, 0.8, 1.0), Color(1.0, 1.0, 1.0)][k % 4]
		var fly := Node3D.new()
		for side: float in [-1.0, 1.0]:
			var wing := Build.box_mesh(Vector3(0.06, 0.005, 0.05), Build.material(colour, 0.6), Vector3(0.03 * side, 0, 0))
			var hinge := Node3D.new()
			hinge.add_child(wing)
			fly.add_child(hinge)
		add_child(fly)
		butterflies.append([fly, home, rng.randf() * TAU])
	# Fireflies drift round the yard and the edge of the woods at night.
	fireflies = CPUParticles3D.new()
	fireflies.name = "Fireflies"
	fireflies.amount = 60
	fireflies.lifetime = 6.0
	fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fireflies.emission_box_extents = Vector3(22, 1.2, 14)
	fireflies.position = Vector3(2, 1.4, 10)
	fireflies.gravity = Vector3.ZERO
	fireflies.direction = Vector3(0, 1, 0)
	fireflies.spread = 180.0
	fireflies.initial_velocity_min = 0.05
	fireflies.initial_velocity_max = 0.25
	var dot := SphereMesh.new()
	dot.radius = 0.025
	dot.height = 0.05
	dot.radial_segments = 4
	dot.rings = 2
	dot.material = Build.glow_material(Color(0.8, 1.0, 0.4), 3.0)
	fireflies.mesh = dot
	var blink := Curve.new()
	blink.add_point(Vector2(0, 0))
	blink.add_point(Vector2(0.2, 1))
	blink.add_point(Vector2(0.5, 0.2))
	blink.add_point(Vector2(0.8, 1))
	blink.add_point(Vector2(1, 0))
	fireflies.scale_amount_curve = blink
	fireflies.emitting = false
	add_child(fireflies)
	for mesh: VisualInstance3D in find_children("*", "VisualInstance3D", true, false):
		mesh.layers = DayNight.OUTSIDE


func _meadow_spot(rng: RandomNumberGenerator) -> Vector2:
	for attempt in 50:
		var p := Vector2(rng.randf_range(-60, 100), rng.randf_range(-60, 70))
		var h := island.height_at(p.x, p.y)
		if h > 0.5 and h < 8.0 and not HouseExterior.FENCE.has_point(p) and p.x < 70.0:
			return p
	return Vector2(-30, 30)


func _flyer(colour: Color, size: float, centre: Vector3, radius: float, speed: float, phase: float) -> Array:
	var bird := Node3D.new()
	var mat := Build.material(colour, 0.7)
	bird.add_child(Build.box_mesh(Vector3(size * 0.3, size * 0.25, size), mat))
	var wings: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(size * 0.12 * side, 0.02, 0)
		hinge.add_child(Build.box_mesh(Vector3(size * 1.3, 0.01, size * 0.45), mat, Vector3(size * 0.65 * side, 0, 0)))
		bird.add_child(hinge)
		wings.append(hinge)
	add_child(bird)
	return [bird, centre, radius, speed, phase, wings]


func _rabbit() -> Node3D:
	var rabbit := Node3D.new()
	var fur := Build.material(Color(0.55, 0.42, 0.3), 0.9)
	var body := Build.sphere_mesh(0.13, fur, Vector3(0, 0.13, 0))
	body.scale = Vector3(0.9, 0.85, 1.3)
	rabbit.add_child(body)
	rabbit.add_child(Build.sphere_mesh(0.08, fur, Vector3(0, 0.25, -0.15)))
	for side: float in [-0.03, 0.03]:
		rabbit.add_child(Build.box_mesh(Vector3(0.025, 0.12, 0.04), fur, Vector3(side, 0.36, -0.14)))
	rabbit.add_child(Build.sphere_mesh(0.04, Build.material(Color(0.95, 0.95, 0.95), 0.8), Vector3(0, 0.16, 0.16)))
	return rabbit


func set_detail(mode: String) -> void:
	detail = 0.5 if mode == "battery" else 1.0
	for k in birds.size():
		birds[k][0].visible = k % 2 == 0 or detail >= 1.0


func _process(delta: float) -> void:
	_clock += delta
	var day: float = main.day_night.daylight if main.day_night else 1.0
	var night := day < 0.25
	var player_pos: Vector3 = main.player.global_position
	for b: Array in birds + gulls:
		var node: Node3D = b[0]
		node.visible = not night and (detail >= 1.0 or b in gulls or birds.find(b) % 2 == 0)
		if not node.visible:
			continue
		var t: float = _clock * b[3] + b[4]
		var centre: Vector3 = b[1]
		var pos := centre + Vector3(cos(t) * b[2], sin(t * 2.3) * 2.0, sin(t) * b[2])
		var ahead := centre + Vector3(cos(t + 0.05) * b[2], 0, sin(t + 0.05) * b[2])
		node.position = pos
		node.look_at(Vector3(ahead.x, pos.y, ahead.z), Vector3.UP)
		var flap := sin(_clock * 9.0 + b[4] * 5.0) * 0.6 if fmod(_clock + b[4], 4.0) < 2.5 else 0.15  # flap, then glide
		var wings: Array = b[5]
		wings[0].rotation.z = flap
		wings[1].rotation.z = -flap
	for r: Array in rabbits:
		_rabbit_step(r, delta, player_pos)
	for f: Array in butterflies:
		var node: Node3D = f[0]
		node.visible = not night
		if not node.visible:
			continue
		var t: float = _clock * 0.6 + f[2]
		var home: Vector3 = f[1]
		node.position = home + Vector3(sin(t * 1.3) * 1.5, sin(t * 3.1) * 0.35, cos(t * 0.9) * 1.5)
		node.rotation.y = t
		var beat := sin(_clock * 22.0 + f[2]) * 0.9
		node.get_child(0).rotation.z = beat
		node.get_child(1).rotation.z = -beat
	fireflies.emitting = night and detail >= 0.5


func _rabbit_step(r: Array, delta: float, player_pos: Vector3) -> void:
	var node: Node3D = r[0]
	var here := Vector2(node.position.x, node.position.z)
	var you := Vector2(player_pos.x, player_pos.z)
	var scared := here.distance_to(you) < 6.0
	if r[2] >= 1.0:  # sitting
		r[4] -= delta
		if r[4] > 0.0 and not scared:
			return
		var away := (here - you).normalized() if scared else Vector2.from_angle(randf() * TAU)
		var target := here + away * randf_range(1.0, 2.2)
		if island.height_at(target.x, target.y) < 0.3:
			target = here - away  # not into the sea
		r[1] = target
		r[3] = node.position
		r[2] = 0.0
		r[4] = 0.1 if scared else randf_range(1.0, 5.0)
	r[2] = minf(1.0, r[2] + delta * (3.5 if scared else 2.2))
	var from: Vector3 = r[3]
	var to2: Vector2 = r[1]
	var to := Vector3(to2.x, island.height_at(to2.x, to2.y), to2.y)
	var pos := from.lerp(to, r[2])
	pos.y += sin(r[2] * PI) * 0.35
	node.position = pos
	var dir := to - from
	if Vector2(dir.x, dir.z).length() > 0.01:
		node.rotation.y = atan2(-dir.x, -dir.z)
