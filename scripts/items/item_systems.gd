class_name ItemSystems
extends Node
## Runs the placed things once a second: solar panels and turbines charge
## battery banks within reach, garden lamps near a charged bank light at
## night, planters grow, rain barrels fill. Placed things live under `root`.

const TICK := 1.0

var root: Node3D
var day_night: DayNight
## Is a point inside the house? (no sun on panels indoors)
var is_indoors: Callable
var _timer := 0.0


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = TICK
	tick(TICK)


## One step of `seconds` real time (tests call this directly). game_hours
## overrides the hours that pass for crops and barrels (sleeping).
func tick(seconds: float, game_hours := -1.0) -> void:
	if root == null:
		return
	if game_hours < 0.0:
		game_hours = 0.0
		if day_night and not day_night.paused:
			game_hours = seconds * 24.0 / (DayNight.DAY_MINUTES * 60.0)
	var daylight := day_night.daylight if day_night else 1.0
	var night := day_night.is_night if day_night else false
	var batteries: Array[Node] = []
	var generators: Array = []  # [node, output]
	var lamps: Array[Node] = []
	for node in root.get_children():
		match node.get("item_id"):
			"battery":
				batteries.append(node)
			"solar_panel":
				var sunny: bool = not (is_indoors.is_valid() and is_indoors.call(node.global_position))
				node.output = node.PEAK * daylight if sunny else 0.0
				generators.append([node, node.output])
			"wind_turbine":
				generators.append([node, node.OUTPUT])
			"solar_lamp":
				lamps.append(node)
			"planter":
				node.grow(game_hours)
			"rain_barrel":
				if not (is_indoors.is_valid() and is_indoors.call(node.global_position)):
					node.add_water(node.PER_HOUR * game_hours)
	for gen in generators:
		var in_reach := _in_reach(batteries, gen[0].global_position)
		for battery in in_reach:
			battery.add_charge(float(gen[1]) * seconds / in_reach.size())
	for lamp in lamps:
		var lit := false
		if night:
			for battery in _in_reach(batteries, lamp.global_position):
				if battery.charge > 0.0:
					battery.add_charge(-lamp.DRAW * seconds)
					lit = true
					break
		if lit != lamp.lit:
			lamp.set_lit(lit)


static func _in_reach(batteries: Array[Node], pos: Vector3) -> Array[Node]:
	var found: Array[Node] = []
	for battery in batteries:
		if battery.global_position.distance_to(pos) <= battery.REACH:
			found.append(battery)
	return found
