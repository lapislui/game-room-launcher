class_name Fishing
extends Node3D
## Fishing off the beach (or anywhere with open water): with the rod in your
## hand, LMB at the sea within 25 m to cast. Wait for the float to dip (a
## splash and a "!"), then LMB within a second and a bit to reel it in.
## Too slow and it gets away (the float settles and you can wait again).
## Sardines and bream are common, mackerel less so, red snapper rare; the
## glowfin only bites at night. Sometimes an old boot. Rain makes them bite
## sooner.

signal caught(item_id: String)

const REACH := 25.0
const BITE_WINDOW := 1.3
const CATCH := {  # weight by day, weight by night
	"sardine": [40.0, 30.0], "bream": [25.0, 18.0], "mackerel": [22.0, 20.0],
	"snapper": [7.0, 9.0], "glowfin": [0.0, 12.0], "old_boot": [6.0, 6.0],
}

var main: Node
var player: Node
var state := "idle"  # idle, waiting, bite
var bobber: Node3D
var _line: MeshInstance3D
var _timer := 0.0
var _clock := 0.0


func _init(owner_main: Node) -> void:
	name = "Fishing"
	main = owner_main


func _ready() -> void:
	player = main.player
	bobber = Node3D.new()
	bobber.name = "Float"
	bobber.add_child(Build.sphere_mesh(0.07, Build.material(Color(0.95, 0.2, 0.15), 0.4), Vector3(0, 0.03, 0)))
	bobber.add_child(Build.sphere_mesh(0.072, Build.material(Color(0.97, 0.97, 0.97), 0.4), Vector3(0, -0.02, 0)))
	bobber.visible = false
	add_child(bobber)
	_line = MeshInstance3D.new()
	_line.name = "Line"
	var line_mesh := BoxMesh.new()
	line_mesh.size = Vector3(0.006, 0.006, 1.0)
	line_mesh.material = Build.material(Color(0.92, 0.95, 1.0), 0.3)
	_line.mesh = line_mesh
	_line.visible = false
	add_child(_line)
	for node: VisualInstance3D in find_children("*", "VisualInstance3D", true, false):
		node.layers = 1 | 2 | DayNight.OUTSIDE


## LMB with the rod: cast, reel in early, or strike when it bites.
func use() -> void:
	match state:
		"idle":
			cast()
		"waiting":
			stop("You reel in. Nothing on the hook.")
		"bite":
			land_fish()


## Where your gaze meets open water, or null.
func water_target() -> Variant:
	var cam: Camera3D = player.camera
	var from: Vector3 = player.head.global_position
	var dir := -cam.global_basis.z
	if dir.y > -0.01:
		return null
	var t: float = (Island.SEA_LEVEL - from.y) / dir.y
	if t < 1.5 or t > REACH:
		return null
	var spot: Vector3 = from + dir * t
	if main.world.island.height_at(spot.x, spot.z) > Island.SEA_LEVEL - 0.5:
		return null  # too shallow (or dry land)
	return spot


func cast() -> bool:
	var spot: Variant = water_target()
	if spot == null:
		player.toast("Cast into open water: look out to sea, within 25 m.")
		return false
	bobber.global_position = spot
	bobber.visible = true
	_line.visible = true
	state = "waiting"
	_timer = randf_range(3.0, 10.0) * (0.6 if main.weather and main.weather.rain > 0.5 else 1.0)
	Sfx.play_at(player, "throw", -4.0, 0.8)
	Sfx.play_at(bobber, "step_water", -8.0, 1.3)
	player.did("cast")
	return true


func _process(delta: float) -> void:
	if state == "idle":
		return
	if player.selected_id() != "fishing_rod" or player.global_position.distance_to(bobber.global_position) > REACH + 10.0 \
			or player.driving or player.swimming:
		stop("")
		return
	_clock += delta
	var dip := -0.12 if state == "bite" else 0.0
	bobber.position.y = Island.SEA_LEVEL + sin(_clock * 2.2) * 0.025 + dip
	var tip: Vector3 = player.head.global_transform * Vector3(0.32, -0.12, -0.9)
	var span := bobber.global_position - tip
	_line.global_position = tip + span / 2.0
	if span.length() > 0.01:
		_line.global_basis = Basis.looking_at(span, Vector3.UP).scaled(Vector3(1, 1, span.length()))
	_timer -= delta
	if _timer > 0.0:
		return
	if state == "waiting":
		bite()
	else:
		state = "waiting"
		_timer = randf_range(3.0, 8.0)
		player.toast("It got away...")


func bite() -> void:
	state = "bite"
	_timer = BITE_WINDOW
	Sfx.play_at(bobber, "step_water", 0.0, 0.8)
	player.toast("Something's biting! [LMB]")


func land_fish() -> String:
	var night: bool = main.day_night.is_night if main.day_night else false
	var fish := pick(night, randf())
	player.give(fish, 1)
	stop("You caught: %s!" % ItemDB.display_name(fish).to_lower())
	Sfx.play_at(player, "pickup", 0.0, 1.2)
	caught.emit(fish)
	player.did("junk" if ItemDB.INEDIBLE.has(fish) else "fish:" + fish)
	return fish


static func pick(night: bool, roll: float) -> String:
	var column := 1 if night else 0
	var total := 0.0
	for fish: String in CATCH:
		total += CATCH[fish][column]
	var left := roll * total
	for fish: String in CATCH:
		left -= CATCH[fish][column]
		if left <= 0.0:
			return fish
	return "sardine"


func stop(message: String) -> void:
	state = "idle"
	bobber.visible = false
	_line.visible = false
	if not message.is_empty():
		player.toast(message)
