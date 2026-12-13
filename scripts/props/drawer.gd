extends AnimatableBody3D
## A cabinet drawer: an open-top box that slides out along its local +Z when you
## press E. Things inside ride along (they're kept awake so they don't float).

const SIZE := Vector3(0.66, 0.18, 0.42)  # inner box
const SLIDE := 0.32
const SLIDE_TIME := 0.35

var is_open := false
## Items resting inside; main.gd registers them.
var contents: Array[RigidBody3D] = []
var _closed_z := 0.0
var _tween: Tween


func setup(front_color: Color) -> void:
	sync_to_physics = true
	var wood := Materials.surface("drawer_wood")
	var w := SIZE.x
	var h := SIZE.y
	var d := SIZE.z
	var t := 0.02
	Build.add_box(self, Vector3(w, t, d), Vector3(0, -h / 2.0, 0), wood)  # bottom
	Build.add_box(self, Vector3(t, h, d), Vector3(-w / 2.0, 0, 0), wood)  # left
	Build.add_box(self, Vector3(t, h, d), Vector3(w / 2.0, 0, 0), wood)  # right
	Build.add_box(self, Vector3(w, h, t), Vector3(0, 0, -d / 2.0), wood)  # back
	Build.add_box(self, Vector3(w + 0.04, h + 0.04, 0.03), Vector3(0, 0, d / 2.0), Materials.surface("drawer_wood", front_color))
	var metal := Build.material(Color(0.85, 0.8, 0.65), 0.3, 0.8)
	Build.add_box(self, Vector3(0.2, 0.03, 0.03), Vector3(0, 0, d / 2.0 + 0.03), metal, false)


func _ready() -> void:
	add_to_group("interactable")
	_closed_z = position.z


func get_prompt() -> String:
	return "[E]  Close drawer" if is_open else "[E]  Open drawer"


func use(_player: Node) -> void:
	is_open = not is_open
	Sfx.play_at(self, "drawer", -4.0)
	for item in contents:
		if is_instance_valid(item):
			item.sleeping = false
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position:z", _closed_z + (SLIDE if is_open else 0.0), SLIDE_TIME)
