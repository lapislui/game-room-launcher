class_name Goals
extends Node
## The journal (J): a light list of goals to try, each one an achievement
## when done ("Grow your first tomato", "Drive to town"...). Things around the
## game report what you did (`note("harvest:tomato")`), and a few are
## checked by looking (being in town, out in the rain, on the garage roof).
## Finishing one shows a toast with a chime.

signal completed(id: String, title: String)

## id, title, what counts, how many
const LIST := [
	["pocket", "Pocket something", "pocket", 1],
	["crate", "Open the starter crate", "open_starter", 1],
	["sow", "Plant a seed", "tool:seeds", 1],
	["tomato", "Grow your first tomato", "harvest:tomato", 1],
	["sunflower", "Grow a sunflower", "harvest:sunflower", 1],
	["lamp", "Light up the garden at night", "lamp_lit", 1],
	["charged", "Fill a battery bank", "battery_full", 1],
	["town", "Drive to town", "drive_town", 1],
	["fuel", "Fill up at the fuel station", "refuel", 1],
	["repair", "Fix up the car", "tool:repair_kit", 1],
	["roof", "Climb onto the garage roof", "on_garage_roof", 1],
	["log", "Crawl through the hollow log", "crawled_log", 1],
	["swim", "Go for a swim in the sea", "swim", 1],
	["glide", "Fly 100 m with the paraglider", "glide_100", 1],
	["fish", "Catch a fish", "fish", 1],
	["fish10", "Catch 10 fish", "fish", 10],
	["glowfin", "Catch a glowfin", "fish:glowfin", 1],
	["shell", "Find a glowing shell or gem", "collectible", 1],
	["shell10", "Find 10 shells and gems", "collectible", 10],
	["shell30", "Find all 30 shells and gems", "collectible", 30],
	["mail", "Check the mailbox", "open_mailbox", 1],
	["letter", "Read a letter", "read_letter", 1],
	["delivery", "Collect a game from the mailbox", "collect_game", 1],
	["sleep", "Sleep till morning", "sleep", 1],
	["play", "Play one of your games", "launch", 1],
	["photo", "Take a photo (P)", "photo", 1],
	["talk", "Talk to someone in town", "talk", 1],
	["tidy", "Tidy up the house with a dream (H)", "tidy", 1],
	["rain", "Get caught in the rain", "in_rain", 1],
	["planner", "Plan something in your planner (N)", "plan", 1],
]

var counts := {}  # what -> how many times
var done := {}  # id -> true


func note(what: String, amount := 1) -> void:
	_add(what, amount)
	# "harvest:tomato" also counts as "harvest"; "fish:glowfin" as "fish"; "tool:seeds_tomato" as "tool:seeds".
	if what.begins_with("fish:"):
		_add("fish", amount)
	if what.begins_with("tool:seeds_"):
		_add("tool:seeds", amount)
	_check()


func _add(what: String, amount: int) -> void:
	counts[what] = int(counts.get(what, 0)) + amount


## Sets a count outright (collectibles found so far, say).
func set_count(what: String, value: int) -> void:
	counts[what] = maxi(int(counts.get(what, 0)), value)
	_check()


func progress(goal: Array) -> int:
	return mini(int(counts.get(goal[2], 0)), int(goal[3]))


func is_done(id: String) -> bool:
	return done.has(id)


func _check() -> void:
	for goal: Array in LIST:
		if not done.has(goal[0]) and progress(goal) >= int(goal[3]):
			done[goal[0]] = true
			completed.emit(goal[0], goal[1])


## The next few goals not done yet, in list order.
func suggestions(how_many := 3) -> Array:
	var out := []
	for goal: Array in LIST:
		if not done.has(goal[0]):
			out.append(goal)
			if out.size() >= how_many:
				break
	return out


func get_state() -> Dictionary:
	return {"counts": counts, "done": done.keys()}


func set_state(state: Dictionary) -> void:
	counts = {}
	var saved: Variant = state.get("counts", {})
	if saved is Dictionary:
		for key: Variant in saved:
			counts[str(key)] = int(saved[key])
	done = {}
	for id: Variant in state.get("done", []):
		done[str(id)] = true
