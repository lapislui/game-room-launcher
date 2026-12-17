class_name TownPeople
extends Node3D
## Six people who live in town, each with their own look and things to say.
## At night most of them go home (only the night owls stay out).

const PEOPLE := [
	["Asha", 1, [Color(0.62, 0.42, 0.3), Color(0.95, 0.5, 0.25), Color(0.25, 0.25, 0.35), Color(0.08, 0.06, 0.05)], true,
		["Morning! Or is it afternoon? I lose track out here.", "The market stalls give everything away. Take a paraglider, the hills are lovely.", "I saw something glowing on the beach last night.", "Rain's good for gardens and for fishing, my gran always said."]],
	["Ravi", 2, [Color(0.55, 0.38, 0.26), Color(0.3, 0.7, 0.55), Color(0.3, 0.27, 0.22), Color(0.85, 0.2, 0.2)], false,
		["Fuel's free at the station. Just pull up next to a pump.", "If your car's dented, a repair kit from ROAD READY sorts it.", "Ever tried driving to the end of the road? Quiet out there.", "I do deliveries. Your mailbox gets a package every morning."]],
	["Meera", 1, [Color(0.78, 0.58, 0.45), Color(0.75, 0.45, 0.95), Color(0.2, 0.2, 0.3), Color(0.2, 0.12, 0.08)], true,
		["Hello! Have you planned your day? Press N, I'll remind you.", "Solar panels need the sun. Turbines don't care, they just need wind.", "There's a hollow log in your yard. I used to crawl through it as a kid.", "Night fishing is magic. Some fish glow!"]],
	["Tom", 0, [Color(0.93, 0.76, 0.62), Color(0.35, 0.45, 0.6), Color(0.45, 0.35, 0.25), Color(0.6, 0.42, 0.2)], false,
		["Nice day for it, whatever it is.", "Your garage roof has a cracking view. There's a ladder round the side.", "Some say gems glow on the sea floor. You'd have to dive for them.", "Sprint and crouch to slide. Don't tell my mum I taught you."]],
	["Lina", 1, [Color(0.98, 0.84, 0.72), Color(0.95, 0.75, 0.3), Color(0.25, 0.4, 0.55), Color(0.92, 0.78, 0.45)], false,
		["I'm saving up for nothing, everything's free here.", "Tomatoes take about eight hours to grow. Keep them watered!", "You can see the whole island from the highest hill.", "When you've made a mess, just close your eyes and imagine it tidy. Works for me. (Press H.)"]],
	["Old Joe", 2, [Color(0.85, 0.68, 0.55), Color(0.45, 0.35, 0.3), Color(0.25, 0.25, 0.25), Color(0.8, 0.8, 0.8)], true,
		["Been on this island sixty years. Never seen it this busy.", "There's a shell under one of these benches, I'd bet my hat on it.", "Fog rolls in some days. Thick as soup.", "Get some sleep, young one. The bed does wonders."]],
]

var main: Node
var people: Array[Townsperson] = []


func _init(owner_main: Node) -> void:
	name = "TownPeople"
	main = owner_main


func build() -> void:
	var spots: Array[Vector2] = []
	var south := Town.ROAD_Z + Island.ROAD_HALF_WIDTH + 1.2
	var north := Town.ROAD_Z - Island.ROAD_HALF_WIDTH - 0.6  # just road-side of the stalls
	for x in range(96, 146, 6):
		spots.append(Vector2(x, south))
	for stall: Array in SupplyStall.STALLS:
		spots.append(Vector2(float(stall[1]), north))
		spots.append(Vector2(float(stall[1]) + 3.0, north - 1.0))
	for k in PEOPLE.size():
		var spec: Array = PEOPLE[k]
		var person := Townsperson.new()
		person.setup(spec[0], spec[4], spec[2], spec[1], spots, main)
		person.set_meta("night_owl", spec[3])
		add_child(person)
		var start := spots[(k * 3) % spots.size()]
		person.global_position = Vector3(start.x, main.world.island.height_at(start.x, start.y) + 0.13, start.y)
		people.append(person)


func _process(_delta: float) -> void:
	if main.day_night == null:
		return
	var night: bool = main.day_night.hour >= 21.5 or main.day_night.hour < 6.5
	for person in people:
		var out := not night or bool(person.get_meta("night_owl"))
		if person.visible != out:
			person.visible = out
			person.process_mode = Node.PROCESS_MODE_INHERIT if out else Node.PROCESS_MODE_DISABLED
			person.get_child(1).set_deferred("disabled", not out)


## The person nearest the player (within `reach` m), or null.
func nearest(reach: float) -> Townsperson:
	var best: Townsperson = null
	var best_d := reach
	for person in people:
		if not person.visible:
			continue
		var d := person.global_position.distance_to(main.player.global_position)
		if d < best_d:
			best_d = d
			best = person
	return best
