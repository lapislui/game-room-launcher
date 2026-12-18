class_name CharacterLook
extends Node3D
## A simple, stylised low-poly person built from boxes and spheres, with
## code-driven poses: walking, running, crouching, crawling, swimming,
## gliding, climbing, sitting, leaning. Used for your own body (seen in
## third person, and as a shadow in first person) and for the townspeople.
## Origin at the feet, facing -Z.

var skin := Color(0.85, 0.66, 0.5)
var shirt := Color(0.35, 0.45, 0.95)
var trousers := Color(0.2, 0.22, 0.3)
var hair := Color(0.15, 0.1, 0.07)
var shoes := Color(0.12, 0.12, 0.14)

var hips: Node3D  # everything above the legs hangs off this
var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var fore_l: Node3D
var fore_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var shin_l: Node3D
var shin_r: Node3D
var _phase := 0.0


func build(skin_c: Color, shirt_c: Color, trousers_c: Color, hair_c: Color, hair_style := 0) -> CharacterLook:
	skin = skin_c
	shirt = shirt_c
	trousers = trousers_c
	hair = hair_c
	var m_skin := Build.material(skin, 0.75)
	var m_shirt := Build.material(shirt, 0.85)
	var m_trousers := Build.material(trousers, 0.85)
	var m_hair := Build.material(hair, 0.9)
	var m_shoes := Build.material(shoes, 0.6)
	hips = _joint(self, Vector3(0, 0.92, 0))
	hips.add_child(Build.box_mesh(Vector3(0.34, 0.16, 0.2), m_trousers, Vector3(0, 0.02, 0)))
	torso = _joint(hips, Vector3(0, 0.08, 0))
	torso.add_child(Build.box_mesh(Vector3(0.4, 0.5, 0.22), m_shirt, Vector3(0, 0.27, 0)))
	torso.add_child(Build.box_mesh(Vector3(0.12, 0.08, 0.12), m_skin, Vector3(0, 0.56, 0)))
	head = _joint(torso, Vector3(0, 0.6, 0))
	head.add_child(Build.sphere_mesh(0.14, m_skin, Vector3(0, 0.13, 0)))
	match hair_style:
		1:  # long
			head.add_child(Build.box_mesh(Vector3(0.3, 0.32, 0.12), m_hair, Vector3(0, 0.08, 0.09)))
			head.add_child(Build.sphere_mesh(0.15, m_hair, Vector3(0, 0.17, 0.02)))
		2:  # cap
			head.add_child(Build.sphere_mesh(0.148, m_hair, Vector3(0, 0.17, 0.01)))
			head.add_child(Build.box_mesh(Vector3(0.22, 0.02, 0.14), m_hair, Vector3(0, 0.2, -0.16)))
		_:
			head.add_child(Build.sphere_mesh(0.145, m_hair, Vector3(0, 0.18, 0.02)))
	for side in [-1.0, 1.0]:
		var arm := _joint(torso, Vector3(0.25 * side, 0.5, 0))
		arm.add_child(Build.box_mesh(Vector3(0.1, 0.3, 0.1), m_shirt, Vector3(0, -0.14, 0)))
		var fore := _joint(arm, Vector3(0, -0.3, 0))
		fore.add_child(Build.box_mesh(Vector3(0.085, 0.27, 0.085), m_skin, Vector3(0, -0.13, 0)))
		var leg := _joint(hips, Vector3(0.1 * side, -0.02, 0))
		leg.add_child(Build.box_mesh(Vector3(0.14, 0.44, 0.15), m_trousers, Vector3(0, -0.22, 0)))
		var shin := _joint(leg, Vector3(0, -0.44, 0))
		shin.add_child(Build.box_mesh(Vector3(0.12, 0.42, 0.13), m_trousers, Vector3(0, -0.21, 0)))
		shin.add_child(Build.box_mesh(Vector3(0.13, 0.07, 0.24), m_shoes, Vector3(0, -0.43, -0.04)))
		if side < 0.0:
			arm_l = arm
			fore_l = fore
			leg_l = leg
			shin_l = shin
		else:
			arm_r = arm
			fore_r = fore
			leg_r = leg
			shin_r = shin
	return self


static func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var j := Node3D.new()
	j.position = at
	parent.add_child(j)
	return j


## Shows the body, or only its shadow (first person: you don't see your own
## insides, but you do see your shadow on the ground).
func set_shadow_only(on: bool) -> void:
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func set_layers(layer: int) -> void:
	for mesh: VisualInstance3D in find_children("*", "VisualInstance3D", true, false):
		mesh.layers = layer


## pose: "stand", "walk", "crouch", "crawl", "swim", "glide", "climb", "sit",
## "slide", "fall", "wave" (right hand up, waving), "knock" (rapping on a
## door in front). speed in m/s drives the stride. look_pitch tilts the head.
## Angles below: leg and arm + means forward, knee and elbow + means bent.
func animate(delta: float, pose: String, speed: float, look_pitch := 0.0, lean := 0.0) -> void:
	_phase += delta * clampf(speed, 0.0, 9.0) * 2.4
	if pose == "swim" or pose == "climb":
		_phase += delta * 4.0
	var s := sin(_phase)
	var swing := clampf(speed / 6.0, 0.0, 1.0)
	var hip_y := 0.92
	var torso_x := 0.0  # - leans forward
	var hips_x := 0.0
	var leg := [0.0, 0.0]
	var knee := [0.05, 0.05]
	var arm := [0.0, 0.0]
	var arm_z := [-0.06, 0.06]
	var elbow := [0.15, 0.15]
	var free_arms := false
	match pose:
		"walk":
			leg = [s * 0.7 * swing, -s * 0.7 * swing]
			knee = [maxf(0.0, -s) * 0.9 * swing + 0.05, maxf(0.0, s) * 0.9 * swing + 0.05]
			arm = [-s * 0.6 * swing, s * 0.6 * swing]
			elbow = [0.3 + 0.4 * swing, 0.3 + 0.4 * swing]
			torso_x = -0.08 * swing
			hip_y += absf(cos(_phase)) * 0.04 * swing
		"crouch":
			hip_y = 0.55
			leg = [1.1 + s * 0.3 * swing, 1.1 - s * 0.3 * swing]
			knee = [1.9, 1.9]
			torso_x = -0.35
			arm = [0.4, 0.4]
			elbow = [0.8, 0.8]
		"slide":
			hip_y = 0.35
			leg = [1.4, 0.6]
			knee = [0.3, 1.4]
			torso_x = 0.5
			arm = [-0.6, 0.9]
			arm_z = [-0.5, 0.4]
		"crawl":
			hip_y = 0.42
			hips_x = -PI / 2.0 + 0.15
			leg = [s * 0.4, -s * 0.4]
			knee = [0.6 + maxf(0.0, s) * 0.4, 0.6 + maxf(0.0, -s) * 0.4]
			arm = [1.5 - s * 0.4, 1.5 + s * 0.4]
			elbow = [0.0, 0.0]
		"swim":
			hip_y = 0.3
			hips_x = -PI / 2.0 + 0.25
			leg = [s * 0.35, -s * 0.35]
			free_arms = true
			elbow = [0.2, 0.2]
		"glide":
			leg = [0.25, -0.1]
			knee = [0.4, 0.5]
			arm = [2.6, 2.6]
			arm_z = [-0.35, 0.35]
			elbow = [0.2, 0.2]
		"climb":
			leg = [0.6 + s * 0.4, 0.6 - s * 0.4]
			knee = [1.0 + s * 0.4, 1.0 - s * 0.4]
			arm = [2.4 - s * 0.4, 2.4 + s * 0.4]
			elbow = [0.5, 0.5]
		"sit":
			hip_y = 0.5
			leg = [PI / 2.0, PI / 2.0]
			knee = [PI / 2.0, PI / 2.0]
			arm = [0.5, 0.5]
			elbow = [0.9, 0.9]
		"fall":
			leg = [0.3, -0.2]
			knee = [0.5, 0.2]
			arm = [0.8, 1.2]
			arm_z = [-0.6, 0.6]
		"wave":  # right arm up, hand swinging side to side
			var wag := sin(Time.get_ticks_msec() * 0.012)
			arm = [0.2, 2.7]
			arm_z = [-0.08, 0.25 + wag * 0.3]
			elbow = [0.2, 0.35 + wag * 0.25]
		"knock":  # right forearm rapping forward
			var rap := absf(sin(Time.get_ticks_msec() * 0.014))
			arm = [0.1, 1.15]
			elbow = [0.2, 0.9 + rap * 0.7]
		_:  # standing, breathing
			arm_z = [-0.06 - sin(Time.get_ticks_msec() * 0.0015) * 0.02, 0.06 + sin(Time.get_ticks_msec() * 0.0015) * 0.02]
	var k := minf(1.0, delta * 12.0)
	hips.position.y = lerpf(hips.position.y, hip_y, k)
	hips.rotation.x = lerp_angle(hips.rotation.x, hips_x, minf(1.0, delta * 10.0))
	hips.rotation.z = lerpf(hips.rotation.z, -lean * 0.25, minf(1.0, delta * 10.0))
	torso.rotation.x = lerpf(torso.rotation.x, torso_x, k)
	head.rotation.x = clampf(look_pitch * 0.6 - torso_x - (hips_x * 0.8 if pose == "crawl" or pose == "swim" else 0.0), -1.3, 1.3)
	leg_l.rotation.x = lerpf(leg_l.rotation.x, leg[0], k)
	leg_r.rotation.x = lerpf(leg_r.rotation.x, leg[1], k)
	shin_l.rotation.x = lerpf(shin_l.rotation.x, -knee[0], k)
	shin_r.rotation.x = lerpf(shin_r.rotation.x, -knee[1], k)
	if free_arms:  # front crawl: arms windmill
		arm_l.rotation.x = fposmod(_phase, TAU)
		arm_r.rotation.x = fposmod(_phase + PI, TAU)
	else:
		arm_l.rotation.x = lerp_angle(arm_l.rotation.x, arm[0], k)
		arm_r.rotation.x = lerp_angle(arm_r.rotation.x, arm[1], k)
	arm_l.rotation.z = lerpf(arm_l.rotation.z, arm_z[0], k)
	arm_r.rotation.z = lerpf(arm_r.rotation.z, arm_z[1], k)
	fore_l.rotation.x = lerpf(fore_l.rotation.x, elbow[0], k)
	fore_r.rotation.x = lerpf(fore_r.rotation.x, elbow[1], k)
