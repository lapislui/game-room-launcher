class_name SynvyHelper
extends StaticBody3D
## Synvy, your task app in person: she sits on her bench by the front door
## with a tablet, day and night. E on her opens Synvy (sign in or register,
## your tasks, giving tasks to friends, friends, alerts). When someone gives
## you a task she waves and calls it out, and she says hello when you come
## past.

const GREET_RANGE := 6.0

var main: Node
var look: CharacterLook
var bench: Node3D
var _bubble: Label3D
var _bubble_time := 0.0
var _wave_time := 0.0
var _greet_cool := 0.0


func _init(owner_main: Node, seat: Node3D) -> void:
	name = "Synvy"
	main = owner_main
	bench = seat
	look = CharacterLook.new().build(Color(0.78, 0.58, 0.45), Color(0.18, 0.72, 0.78), Color(0.16, 0.16, 0.24), Color(0.1, 0.07, 0.06), 1)
	add_child(look)
	look.hold("tablet")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 1.4, 0.7)
	shape.shape = box
	shape.position = Vector3(0, 0.7, -0.1)
	add_child(shape)
	_bubble = Label3D.new()
	_bubble.position.y = 1.65
	_bubble.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.font_size = 34
	_bubble.pixel_size = 0.0045
	_bubble.outline_size = 10
	_bubble.width = 620
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.modulate = Color(0.85, 1.0, 1.0)
	_bubble.visible = false
	add_child(_bubble)
	var tag := Label3D.new()
	tag.text = "Synvy"
	tag.position.y = 1.5
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 24
	tag.pixel_size = 0.004
	tag.outline_size = 6
	tag.modulate = Color(0.55, 0.95, 1.0, 0.9)
	add_child(tag)
	for mesh: VisualInstance3D in find_children("*", "VisualInstance3D", true, false):
		mesh.layers = DayNight.OUTSIDE


func _ready() -> void:
	add_to_group("interactable")
	var seat := bench.global_transform * Vector3(0, 0, -0.04)
	global_position = Vector3(seat.x, bench.global_position.y, seat.z)
	rotation.y = bench.global_rotation.y + PI  # facing out from the bench, like sitting on it


func get_prompt() -> String:
	var client: SynvyClient = main.synvy
	if not client.signed_in():
		return "[E]  Synvy: sign in to your tasks"
	var today := client.filtered("today").size()
	return "[E]  Synvy: your tasks (%d today)" % today


func use(player: Node) -> void:
	main.open_synvy()
	player.did("talk")


func say(text: String, seconds := 6.0) -> void:
	_bubble.text = text
	_bubble.visible = true
	_bubble_time = seconds


## Someone gave you a task: wave and call it out.
func announce(text: String) -> void:
	_wave_time = 2.5
	say(text, 9.0)


func _physics_process(delta: float) -> void:
	if _bubble_time > 0.0:
		_bubble_time -= delta
		if _bubble_time <= 0.0:
			_bubble.visible = false
	_wave_time -= delta
	_greet_cool -= delta
	var player: Node3D = main.player
	if _greet_cool <= 0.0 and player.global_position.distance_to(global_position) < GREET_RANGE and not main.is_indoors(player.global_position):
		_greet_cool = 120.0
		say(greeting(), 5.0)
	look.animate(delta, "sit_wave" if _wave_time > 0.0 else "sit_read", 0.0)


func greeting() -> String:
	var client: SynvyClient = main.synvy
	if not client.signed_in():
		return "Hi, I'm Synvy! Sign in with me and I'll keep your tasks."
	var today := client.filtered("today").size()
	var given := client.filtered("to_me").size()
	if today == 0:
		return "Hi @%s! Nothing due today." % client.username()
	return "Hi @%s! %d task%s today%s." % [client.username(), today, "" if today == 1 else "s", (", %d from friends" % given) if given > 0 else ""]
