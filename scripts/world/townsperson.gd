class_name Townsperson
extends AnimatableBody3D
## Someone who lives in town. They stroll between spots on the pavements and
## the market, stop for a bit, and turn to face you when you come close.
## E: they say something (a speech bubble over their head): a friendly line,
## a hint, or what's next in your planner.
##
## Waiting: at the 10-minute heads-up, whoever is bringing the reminder walks
## to a bench in your garden (a garden bench by the path, or one you placed)
## and sits with a book or a cup of tea. They wave when you come outside, and
## chat if you walk up. That way they're a few steps from your door when it's
## time.
##
## Reminders: when the planner sends them, they set off (along the road and
## through the yard gate, not through walls) to reach you on time. They call
## out and wave when they spot you, tell you when they get to you, and follow
## you if you walk off, repeating it, before heading back to town. If you're
## indoors they knock on the front door and call it through, then wait a
## little in case you come out.

const WALK_SPEED := 1.3
const HURRY_SPEED := 3.6  # a light jog
const TALK_RANGE := 3.0
const SHOUT_RANGE := 28.0  # close enough to call out to you
const STAY_TIME := 20.0  # how long they hang about after telling you
const DOOR_WAIT := 25.0  # how long they wait at the door
const GIVE_UP := 240.0  # seconds chasing you (say you drove off) before giving up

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
## The planner item they're bringing you, or {}.
var job: Dictionary = {}
## "wander", "fetch" (on the way to you), "knock" (at the front door),
## "stay" (with you, after telling you) or "return" (walking back to town).
var state := "wander"
var _route: Array[Vector2] = []
var _route_goal := Vector2(INF, INF)
var _repath := 0.0
var _shout_cool := 0.0
var _pose := ""
var _pose_time := 0.0
var _job_time := 0.0
var _stay := 0.0
var _repeats := 0
var _wandered_off := false
var _knocks := 0
var _at_shore := false
## The bench they're waiting on (state "to_bench" or "bench").
var bench: Node3D = null
var _reading := true
var _greet_cool := 0.0
var _you_were_indoors := true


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
	_bubble.position.y = 2.1
	_bubble.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM  # long lines grow upwards, clear of the name tag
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
	if state == "bench":
		return "[E]  Talk to %s (waiting for your %s)" % [person_name, job.get("time", "")]
	if state == "stay" or state == "knock":
		return "[E]  Got it, thanks %s" % person_name
	return "[E]  Talk to %s" % person_name


func use(player: Node) -> void:
	match state:
		"bench", "to_bench":
			say("I'm here for your %s: %s. I'll come and get you when it's time." % [job.get("time", ""), job.get("text", "")], 6.0)
		"fetch":
			_tell("")
		"stay", "knock":
			say("Right, I'll leave you to it. See you!", 4.0)
			_go_back()
		_:
			say(next_line())
	player.did("talk")


## Bringing a reminder right now (waiting for it on a bench, on the way, or
## with you after)?
func busy() -> bool:
	return state in ["to_bench", "bench", "fetch", "knock", "stay"]


## Go and wait on this bench in your garden until the planner sends them.
func wait_on(item: Dictionary, seat: Node3D) -> void:
	job = item
	bench = seat
	state = "to_bench"
	_route.clear()
	_route_goal = Vector2(INF, INF)
	_wait = 0.0


## Where they sit on the bench (its seat faces the bench's +Z).
func seat_point() -> Vector2:
	var p := bench.global_transform * Vector3(0, 0, -0.04)
	return Vector2(p.x, p.z)


## Out on an errand, including the walk back (stays out even at night).
func on_duty() -> bool:
	return state != "wander"


## Set off to bring you this planner item (getting up off the bench if
## they were waiting).
func send(item: Dictionary) -> void:
	look.hold("")
	bench = null
	job = item
	state = "fetch"
	_route.clear()
	_route_goal = Vector2(INF, INF)
	_job_time = 0.0
	_shout_cool = 0.0
	_pose_time = 0.0
	_wait = 0.0


## The reminder in words, worked out now (so it's right when they arrive).
func reminder_words() -> String:
	var what := str(job.get("text", ""))
	if job.is_empty() or main.planner == null:
		return what
	var left: int = main.planner.seconds_until(job)
	if left > 90:
		return "%s in %s, at %s." % [what, _in_words(ceili(left / 60.0)), job["time"]]
	if left > -60:
		return "It's time: %s!" % what
	return "%s was at %s. You're running late!" % [what, job["time"]]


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


func _physics_process(delta: float) -> void:
	var player: Node3D = main.player
	var me := Vector2(global_position.x, global_position.z)
	var you := Vector2(player.global_position.x, player.global_position.z)
	if _bubble_time > 0.0:
		_bubble_time -= delta
		if _bubble_time <= 0.0:
			_bubble.visible = false
	_shout_cool -= delta
	_pose_time -= delta
	_greet_cool -= delta
	var moving := false
	match state:
		"to_bench":
			moving = _to_bench(delta)
		"bench":
			_on_bench(you)
		"fetch":
			moving = _fetch(me, you, delta)
		"knock":
			_at_door(delta)
		"stay":
			moving = _stay_with(me, you, delta)
		"return":
			moving = _follow_route(_target, WALK_SPEED * 1.3, delta)
			if me.distance_to(_target) < 0.6:
				state = "wander"
				_wait = randf_range(2.0, 5.0)
		_:
			moving = _wander(me, you, delta)
	if state == "bench":
		global_position.y = bench.global_position.y
	else:
		var ground := island.height_at(global_position.x, global_position.z)
		if absf(global_position.z - Town.ROAD_Z) > Island.ROAD_HALF_WIDTH and global_position.x > 90.0:
			ground = maxf(ground, Island.FLAT + 0.13)  # up on the pavement
		global_position.y = lerpf(global_position.y, ground, minf(1.0, delta * 10.0))
	rotation.y = _heading
	var idle := "stand"
	if state == "bench":
		idle = "sit_read" if _reading else "sit_sip"
	var pose := _pose if _pose_time > 0.0 else ("walk" if moving else idle)
	look.animate(delta, pose, _speed if moving else 0.0)


func _wander(me: Vector2, you: Vector2, delta: float) -> bool:
	if me.distance_to(you) < TALK_RANGE:
		_face(you - me, delta)  # stop and look at you
	elif _wait > 0.0:
		_wait -= delta
	elif me.distance_to(_target) < 0.4:
		_wait = randf_range(2.0, 7.0)
		_target = spots[randi() % spots.size()]
	else:
		return _walk_towards(_target, WALK_SPEED, delta)
	return false


## On the way to you: call out when they spot you, tell you when they get
## there, knock if you're indoors.
func _fetch(me: Vector2, you: Vector2, delta: float) -> bool:
	_job_time += delta
	if _job_time > GIVE_UP:
		main.show_toast("%s couldn't catch up with you. Reminder: %s" % [person_name, Planner.describe(job)])
		_go_back()
		return false
	var indoors: bool = main.is_indoors(main.player.global_position)
	var distance := me.distance_to(you)
	if not indoors and distance <= TALK_RANGE - 0.6:
		_tell("There you are! ")
		return false
	if indoors and me.distance_to(TownPeople.DOOR_POINT) < 0.6:
		state = "knock"
		_stay = DOOR_WAIT
		_knocks = 0
		_knock()
		return false
	if not indoors and _at_shore and distance < SHOUT_RANGE * 1.6:
		_tell("Hey! Out there! ")  # you're swimming: they shout it from the beach
		return false
	if not indoors and distance < SHOUT_RANGE and distance > TALK_RANGE + 2.0 and _shout_cool <= 0.0:
		_shout()
	if _pose_time > 0.0:  # stop for a moment to wave
		_face(you - me, delta)
		return false
	return _follow_route(TownPeople.DOOR_POINT if indoors else you, HURRY_SPEED, delta)


func _shout() -> void:
	say(["Hey! Over here!", "Hey, wait up!", "Hey! Got a second?"][randi() % 3], 2.5)
	Sfx.play_at(self, "hey", 0.0)
	_pose = "wave"
	_pose_time = 1.6
	_shout_cool = 14.0
	main.show_toast("%s is calling you." % person_name)


func _tell(greeting: String) -> void:
	var words := reminder_words()
	say(greeting + words, 9.0)
	main.show_toast("%s: %s" % [person_name, words])
	state = "stay"
	_stay = STAY_TIME
	_repeats = 0
	_wandered_off = false


func _knock() -> void:
	_knocks += 1
	Sfx.play_at(self, "knock", 3.0)
	_pose = "knock"
	_pose_time = 1.0
	var words := reminder_words()
	say("Knock knock, it's %s! %s" % [person_name, words], 9.0)
	main.show_toast("Knock knock: %s is at the front door. \"%s\"" % [person_name, words])


## At the front door: knock again once, and come round if you step outside.
func _at_door(delta: float) -> void:
	_face(Vector2(0, -1), delta)  # the door is north of the porch
	if not main.is_indoors(main.player.global_position):
		state = "fetch"  # you came out: walk over and tell you
		_job_time = minf(_job_time, GIVE_UP - 60.0)
		return
	_stay -= delta
	if _knocks == 1 and _stay < DOOR_WAIT - 12.0:
		_knock()
	if _stay <= 0.0:
		_go_back()


## After telling you: hang about, follow you if you walk off and say it again.
func _stay_with(me: Vector2, you: Vector2, delta: float) -> bool:
	_stay -= delta
	var distance := me.distance_to(you)
	if main.is_indoors(main.player.global_position) or distance > 45.0:
		_go_back()
		return false
	if distance > 6.0:
		_wandered_off = true
	if _wandered_off:
		if distance > TALK_RANGE - 0.4:
			return _walk_towards(you, HURRY_SPEED, delta)
		_wandered_off = false
		_repeats += 1
		say("Don't forget: " + reminder_words(), 6.0)
		_stay = maxf(_stay, 8.0)
		return false
	if _stay <= 0.0 or (_repeats >= 2 and _bubble_time <= 0.0):
		say("Right, I'll be off. Bye!", 3.0)
		_go_back()
		return false
	_face(you - me, delta)
	return false


func _to_bench(delta: float) -> bool:
	if not is_instance_valid(bench) or not _job_still_on():
		_go_back()
		return false
	var seat := seat_point()
	var me := Vector2(global_position.x, global_position.z)
	if me.distance_to(seat) < 0.45:  # (routes finish within 0.4 m)
		state = "bench"
		global_position = Vector3(seat.x, bench.global_position.y, seat.y)
		_heading = bench.global_rotation.y + PI
		_reading = randf() < 0.5
		look.hold("book" if _reading else "cup")
		_you_were_indoors = main.is_indoors(main.player.global_position)
		return false
	return _follow_route(seat, WALK_SPEED * 1.6, delta)


## Sitting on the bench: wave when you come outside (or come close), and
## give up if the reminder goes away (ticked off, deleted, long past).
func _on_bench(you: Vector2) -> void:
	if not is_instance_valid(bench) or not _job_still_on():
		_go_back()
		return
	_heading = bench.global_rotation.y + PI
	var indoors: bool = main.is_indoors(main.player.global_position)
	var came_out := _you_were_indoors and not indoors
	_you_were_indoors = indoors
	var distance := Vector2(global_position.x, global_position.z).distance_to(you)
	if not indoors and _greet_cool <= 0.0 and distance < 25.0 and (came_out or distance < 8.0):
		_greet_cool = 60.0
		_pose = "sit_wave"
		_pose_time = 1.8
		say("Hi! I'm here for your %s." % job.get("time", ""), 4.0)


func _job_still_on() -> bool:
	var planner: Planner = main.planner
	if planner == null or not planner.items.has(job) or planner.is_done(job):
		return false
	return planner.seconds_until(job) > -Planner.LATE_LIMIT * 60


func _go_back() -> void:
	look.hold("")
	bench = null
	state = "return"
	job = {}
	_route.clear()
	_route_goal = Vector2(INF, INF)
	_target = spots[randi() % spots.size()]


## Walk the planned route to `goal` (re-planned every couple of seconds or
## when the goal moves, since you don't stand still).
func _follow_route(goal: Vector2, speed: float, delta: float) -> bool:
	var me := Vector2(global_position.x, global_position.z)
	_repath -= delta
	if _repath <= 0.0 or goal.distance_to(_route_goal) > 6.0:
		_route = main.town_people.route(me, goal)
		_route_goal = goal
		_repath = 2.0
	if not _route.is_empty():
		_route[_route.size() - 1] = goal
	while not _route.is_empty() and me.distance_to(_route[0]) < 0.4:
		_route.pop_front()
	if _route.is_empty():
		return false
	return _walk_towards(_route[0], speed, delta)


func _walk_towards(goal: Vector2, speed: float, delta: float) -> bool:
	var me := Vector2(global_position.x, global_position.z)
	var step := goal - me
	_at_shore = false
	if step.length() < 0.05:
		return false
	_speed = speed
	var move := step.normalized() * minf(step.length(), speed * delta)
	var ahead := me + step.normalized() * 0.6
	if island.height_at(ahead.x, ahead.y) < Island.SEA_LEVEL + 0.3:
		_at_shore = true  # they don't swim
		_face(step, delta)
		return false
	global_position += Vector3(move.x, 0, move.y)
	_face(step, delta)
	return true


func _face(direction: Vector2, delta: float) -> void:
	if direction.length() < 0.01:
		return
	var want := atan2(-direction.x, -direction.y)  # -Z is forward
	_heading = lerp_angle(_heading, want, minf(1.0, delta * 8.0))
