class_name TownPeople
extends Node3D
## Six people who live in town, each with their own look and things to say.
## At night most of them go home (only the night owls stay out), unless
## they're out bringing you a reminder.
##
## Also plans their walks across the island: along the road, through the
## yard gate, and round the house rather than through it.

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

## Where a messenger stands to knock: on the porch, outside the front door.
const DOOR_POINT := Vector2(HouseExterior.FRONT_DOOR_X, HouseExterior.GAME_Z1 + 1.4)
## The house and garage, with a margin: routes go round this.
const HOUSE_BLOCK := Rect2(-5.9, -5.4, 24.7, 11.0)
const WEST_SIDE := -7.5
const EAST_SIDE := 20.6

var main: Node
var people: Array[Townsperson] = []
var gate_out := Vector2(HouseExterior.GATE_X, HouseExterior.FENCE.position.y + HouseExterior.FENCE.size.y + 1.5)
var gate_in := Vector2(HouseExterior.GATE_X, HouseExterior.FENCE.position.y + HouseExterior.FENCE.size.y - 1.5)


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
		var out := not night or bool(person.get_meta("night_owl")) or person.on_duty()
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


## Who brings this planner item: the person picked for it, or (if none was
## picked, or they're already busy) whoever can get to you quickest, out and
## about first. Null if everyone's busy.
func pick(item: Dictionary) -> Townsperson:
	for person in people:  # already waiting for it on a bench
		if person.state in ["to_bench", "bench"] and int(person.job.get("id", -1)) == int(item.get("id", -2)):
			return person
	var who := str(item.get("who", ""))
	for person in people:
		if person.person_name == who and not person.busy():
			return person
	var goal := player_goal()
	var best: Townsperson = null
	var best_score := INF
	for person in people:
		if person.busy():
			continue
		var score := route_length(_flat(person.global_position), goal) + (0.0 if person.visible else 1000.0)
		if score < best_score:
			best_score = score
			best = person
	return best


## Seconds the messenger for this item needs to reach you, or -1.
func travel_seconds(item: Dictionary) -> float:
	var person := pick(item)
	if person == null:
		return -1.0
	return route_length(_flat(person.global_position), player_goal()) / Townsperson.HURRY_SPEED


## The 10-minute heads-up: whoever will bring this goes to wait on a bench in
## your garden. Nothing happens if every bench is taken (they come from town
## as usual).
func wait_for(item: Dictionary) -> void:
	if people.any(func(p: Townsperson) -> bool: return int(p.job.get("id", -1)) == int(item.get("id", -2))):
		return  # someone's already on it (sent off the same second, say)
	var person := pick(item)
	if person == null or person.busy():
		return
	var seat := free_bench()
	if seat:
		person.wait_on(item, seat)


## A bench in your garden nobody's on (nearest the front door first).
func free_bench() -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("bench"):
		var seat := node as Node3D
		if seat == null or not seat.is_inside_tree() or not HouseExterior.FENCE.has_point(_flat(seat.global_position)):
			continue
		if main.player.seated_on == seat or people.any(func(p: Townsperson) -> bool: return p.bench == seat):
			continue
		var d := _flat(seat.global_position).distance_to(DOOR_POINT)
		if d < best_d:
			best_d = d
			best = seat
	return best


## The planner says it's time to set off.
func send(item: Dictionary) -> void:
	var person := pick(item)
	if person:
		person.send(item)


## Where a messenger heads for: you, or the front door if you're indoors.
func player_goal() -> Vector2:
	if main.is_indoors(main.player.global_position):
		return DOOR_POINT
	return _flat(main.player.global_position)


## A walk from `from` to `to` (the points after `from`, ending at `to`).
func route(from: Vector2, to: Vector2) -> Array[Vector2]:
	var plot: Rect2 = HouseExterior.FENCE
	var from_in := plot.has_point(from)
	var to_in := plot.has_point(to)
	var points: Array[Vector2] = []
	if from_in and to_in:
		points = _yard_path(from, to)
	elif from_in:
		points = _yard_path(from, gate_in)
		points.append(gate_out)
		points.append_array(_outside_path(gate_out, to))
	elif to_in:
		points = _outside_path(from, gate_out)
		points.append(gate_in)
		points.append_array(_yard_path(gate_in, to))
	else:
		points = _outside_path(from, to)
	return points


func route_length(from: Vector2, to: Vector2) -> float:
	var total := 0.0
	var at := from
	for point in route(from, to):
		total += at.distance_to(point)
		at = point
	return total


## Inside the fence: straight, or round the west or east end of the house.
func _yard_path(from: Vector2, to: Vector2) -> Array[Vector2]:
	if not _crosses(from, to, HOUSE_BLOCK):
		return [to]
	var best: Array[Vector2] = []
	var best_length := INF
	for side_x in [WEST_SIDE, EAST_SIDE]:
		var a := Vector2(side_x, _side_z(from))
		var b := Vector2(side_x, _side_z(to))
		var length := from.distance_to(a) + a.distance_to(b) + b.distance_to(to)
		if length < best_length:
			best_length = length
			best = [a, b, to]
	return best


func _side_z(point: Vector2) -> float:
	if point.y >= HOUSE_BLOCK.get_center().y:
		return HOUSE_BLOCK.end.y + 0.8
	return HOUSE_BLOCK.position.y - 0.8


func _crosses(from: Vector2, to: Vector2, box: Rect2) -> bool:
	for k in range(1, 40):
		if box.has_point(from.lerp(to, k / 40.0)):
			return true
	return false


## Outside the fence: along the road when that isn't a big detour.
func _outside_path(from: Vector2, to: Vector2) -> Array[Vector2]:
	var straight := from.distance_to(to)
	if straight < 30.0:
		return [to]
	var a := _on_road(from)
	var b := _on_road(to)
	var points: Array[Vector2] = [a[1]]
	var ia: int = a[0]
	var ib: int = b[0]
	if ia < ib:
		for k in range(ia + 1, ib + 1):
			points.append(Island.ROAD[k])
	elif ia > ib:
		for k in range(ia, ib, -1):
			points.append(Island.ROAD[k])
	points.append(b[1])
	points.append(to)
	var length := from.distance_to(points[0])
	for k in range(1, points.size()):
		length += points[k - 1].distance_to(points[k])
	if length > straight * 1.6:
		return [to]
	return points


## [segment index, nearest point] on the road.
func _on_road(point: Vector2) -> Array:
	var best := [0, Island.ROAD[0]]
	var best_d := INF
	for k in Island.ROAD.size() - 1:
		var p := Geometry2D.get_closest_point_to_segment(point, Island.ROAD[k], Island.ROAD[k + 1])
		if p.distance_to(point) < best_d:
			best_d = p.distance_to(point)
			best = [k, p]
	return best


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
