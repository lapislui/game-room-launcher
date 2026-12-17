class_name Townsperson
extends AnimatableBody3D
## Someone who lives in town. They stroll between spots on the pavements and
## the market, stop for a bit, and turn to face you when you come close.
## E: they say something (a speech bubble over their head): a friendly line,
## a hint, or what's next in your planner. When a reminder is due and you're
## nearby, one of them comes over to tell you.

const WALK_SPEED := 1.3
const HURRY_SPEED := 3.2
const TALK_RANGE := 3.0

var person_name := ""
var lines: Array = []
var look: CharacterLook
var spots: Array[Vector2] = []
var island: Island
var main: Node
var _target := Vector2.ZERO
var _wait := 0.0
var _line_index := 0
var _bubble: Label3D
var _bubble_time := 0.0
var _heading := 0.0
var _speed := 0.0
## Hurrying over to you with a reminder.
var messenger_text := ""


func setup(who: String, said: Array, colours: Array, hair_style: int, walk_spots: Array[Vector2], owner_main: Node) -> void:
	sync_to_physics = false  # moved by hand each frame
	person_name = who
	name = who.replace(" ", "")
	lines = said
	spots = walk_spots
	main = owner_main
	island = main.world.island
	look = CharacterLook.new().build(colours[0], colours[1], colours[2], colours[3], hair_style)
	add_child(look)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.75
	shape.shape = capsule
	shape.position.y = 0.875
	add_child(shape)
	_bubble = Label3D.new()
	_bubble.position.y = 2.15
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.font_size = 34
	_bubble.pixel_size = 0.0045
	_bubble.outline_size = 10
	_bubble.width = 600
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.modulate = Color(1, 1, 0.92)
	_bubble.visible = false
	add_child(_bubble)
	var tag := Label3D.new()
	tag.text = who
	tag.position.y = 1.95
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 24
	tag.pixel_size = 0.004
	tag.outline_size = 6
	tag.modulate = Color(0.85, 0.8, 1.0, 0.85)
	add_child(tag)
	for mesh: VisualInstance3D in find_children("*", "VisualInstance3D", true, false):
		mesh.layers = DayNight.OUTSIDE
	_target = spots[randi() % spots.size()]


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("townsperson")


func get_prompt() -> String:
	return "[E]  Talk to %s" % person_name


func use(player: Node) -> void:
	say(next_line())
	player.did("talk")


## A line to say: your next plan if there is one soon, otherwise their own lines.
func next_line() -> String:
	if main.planner:
		var next: Dictionary = main.planner.next_up()
		if not next.is_empty():
			var now: Dictionary = main.planner.clock.call()
			var until: int = Planner.minutes_of(str(next["time"])) - (now["hour"] * 60 + now["minute"])
			if until >= 0 and until <= 180:
				return "Don't forget: %s. That's in %s." % [Planner.describe(next), _in_words(until)]
	var line: String = lines[_line_index % lines.size()]
	_line_index += 1
	return line


static func _in_words(minutes: int) -> String:
	if minutes < 1:
		return "no time at all"
	if minutes < 60:
		return "%d minute%s" % [minutes, "" if minutes == 1 else "s"]
	var hours := floori(minutes / 60.0)
	var rest := minutes % 60
	return "%d hour%s%s" % [hours, "" if hours == 1 else "s", (" %d min" % rest) if rest > 0 else ""]


func say(text: String, seconds := 6.0) -> void:
	_bubble.text = text
	_bubble.visible = true
	_bubble_time = seconds
	_wait = maxf(_wait, seconds)
	Sfx.play_at(self, "click", -10.0, 1.8)


## Come over to the player and tell them.
func deliver(text: String) -> void:
	messenger_text = text


func _physics_process(delta: float) -> void:
	var player: Node3D = main.player
	var me := Vector2(global_position.x, global_position.z)
	var you := Vector2(player.global_position.x, player.global_position.z)
	if _bubble_time > 0.0:
		_bubble_time -= delta
		if _bubble_time <= 0.0:
			_bubble.visible = false
	var moving := false
	if not messenger_text.is_empty():
		if me.distance_to(you) > TALK_RANGE - 0.6:
			moving = _walk_towards(you, HURRY_SPEED, delta)
		else:
			say(messenger_text, 9.0)
			messenger_text = ""
	elif me.distance_to(you) < TALK_RANGE:
		_face(you - me, delta)  # stop and look at you
	elif _wait > 0.0:
		_wait -= delta
	elif me.distance_to(_target) < 0.4:
		_wait = randf_range(2.0, 7.0)
		_target = spots[randi() % spots.size()]
	else:
		moving = _walk_towards(_target, WALK_SPEED, delta)
	var ground := island.height_at(global_position.x, global_position.z)
	if absf(global_position.z - Town.ROAD_Z) > Island.ROAD_HALF_WIDTH and global_position.x > 90.0:
		ground = maxf(ground, Island.FLAT + 0.13)  # up on the pavement
	global_position.y = lerpf(global_position.y, ground, minf(1.0, delta * 10.0))
	rotation.y = _heading
	look.animate(delta, "walk" if moving else "stand", _speed if moving else 0.0)


func _walk_towards(goal: Vector2, speed: float, delta: float) -> bool:
	var me := Vector2(global_position.x, global_position.z)
	var step := goal - me
	if step.length() < 0.05:
		return false
	_speed = speed
	var move := step.normalized() * minf(step.length(), speed * delta)
	global_position += Vector3(move.x, 0, move.y)
	_face(step, delta)
	return true


func _face(direction: Vector2, delta: float) -> void:
	if direction.length() < 0.01:
		return
	var want := atan2(-direction.x, -direction.y)  # -Z is forward
	_heading = lerp_angle(_heading, want, minf(1.0, delta * 8.0))
