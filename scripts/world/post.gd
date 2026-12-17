class_name Post
extends Node
## What arrives in the mailbox:
## - every morning at 7:00, a care package (seeds, a solar part, sometimes a
##   repair kit or a fish), and on most days a letter or postcard;
## - a game case whenever a scan finds a game installed since last time.
##   The case waits in the mailbox; take it out and carry it to the shelves
##   (it knows its own spot: H sends it home too).

signal delivered(what: String)

const DELIVERY_HOUR := 7.0
const PACKAGES := [
	[["seeds_tomato", 4], ["seeds_lettuce", 4]],
	[["seeds_sunflower", 4], ["solar_lamp", 1]],
	[["solar_panel", 1], ["seeds_tomato", 2]],
	[["repair_kit", 1], ["seeds_lettuce", 3]],
	[["battery", 1], ["seeds_sunflower", 2]],
	[["planter", 1], ["seeds_tomato", 3]],
	[["mackerel", 2], ["seeds_lettuce", 2]],
	[["wind_turbine", 1]],
	[["planks", 12], ["glass", 4]],
	[["stone", 12], ["poster", 1]],
	[["planks", 8], ["wall_lamp", 1]],
]
## Letters and postcards: a little about the island, and hints for the
## shells and gems.
const LETTERS := [
	["letter", "Welcome to the island", "Hi neighbour!\n\nWelcome to number 7. The town's down the road to the east: follow it past the fuel station and you'll find the market stalls. Everything there is free, so take what you need.\n\nSee you around!\nThe town"],
	["postcard", "Greetings from the beach", "The sand's warm and the sea's calm. People say there are glowing shells all along the shore if you walk the whole way round. I found two before lunch!"],
	["letter", "A tip from the garden club", "Dear gardener,\n\nTomatoes love company. Keep a rain barrel near your planters and the garden tap on the garage wall for dry days. When it rains, your planters water themselves.\n\nHappy growing!"],
	["postcard", "From up on the hills", "You can see the whole island from up here. Something sparkled on top of the highest hill. A paraglider makes for a lovely ride back down."],
	["letter", "About the old log", "Hello!\n\nThat hollow log in your yard has been there longer than the house. Kids used to crawl right through it. I wonder if anything got left inside..."],
	["postcard", "Fishing report", "Sardines and bream all day off the south beach. The old fishermen swear something glows in the water after dark. Bring a rod at night."],
	["letter", "Roofs and ladders", "Hi,\n\nFriendly reminder: there's a ladder on the east side of your garage. Great view from up there, and they say something shiny landed on your roof in the last storm."],
	["postcard", "Under the waves", "Went swimming in the shallows today. Dived down and saw gems glowing on the sea floor! Hold crouch to dive."],
	["letter", "From the market", "Hello from the stalls!\n\nNew this week: paragliders at ROAD READY. And if you haven't been to the end of the road, past the last shop, have a look around there."],
	["postcard", "Weather watch", "Windy days are turbine days, sunny days are panel days, rainy days are fishing days. The fish bite sooner in the rain!"],
	["letter", "Your car", "Dear driver,\n\nA dented car is a slow car. Keep a repair kit in the boot. And please mind the trees on the hill road!"],
	["postcard", "Behind the house", "Took a walk round the back of number 7. Lovely quiet spot behind the house. Something was twinkling in the grass..."],
]

var main: Node
var mailbox: Node
var day := 0
var letters_sent := 0
var known_games := {}  # exe -> true: games that have already been delivered or were there from the start
var pending := []  # exes whose cases are waiting in the mailbox
var _last_hour := -1.0


func _init(owner_main: Node, box: Node) -> void:
	name = "Post"
	main = owner_main
	mailbox = box


func _process(_delta: float) -> void:
	if main.day_night == null:
		return
	var hour: float = main.day_night.hour
	if _last_hour >= 0.0 and _crossed(_last_hour, hour, DELIVERY_HOUR):
		morning()
	_last_hour = hour


static func _crossed(before: float, now: float, mark: float) -> bool:
	if now >= before:
		return before < mark and now >= mark
	return before < mark or now >= mark  # wrapped past midnight


## A new day's post.
func morning() -> void:
	day += 1
	var package: Array = PACKAGES[day % PACKAGES.size()]
	for item: Array in package:
		mailbox.contents.add(item[0], item[1])
	if day % 3 != 0 and letters_sent < LETTERS.size():
		send_letter()
	delivered.emit("package")


func send_letter() -> void:
	var entry: Array = LETTERS[letters_sent]
	mailbox.contents.add(entry[0], 1, {"title": entry[1], "text": entry[2]})
	letters_sent += 1
	delivered.emit("letter")


## After every scan: games that weren't there before arrive by post.
## (The first time, everything already installed counts as known.)
func check_games(first_time: bool) -> void:
	var cases := _cases()
	if first_time and known_games.is_empty():
		for exe: String in cases:
			known_games[exe] = true
		return
	for exe: String in cases:
		if not known_games.has(exe):
			known_games[exe] = true
			pending.append(exe)
			delivered.emit("game")
			main.show_toast("A new game arrived in the mailbox: %s" % str(cases[exe].get("game_name")))
	_stash_pending(cases)


## Puts the cases for games still waiting into the mailbox (cases are rebuilt
## after every scan, so this runs again each time).
func _stash_pending(cases: Dictionary) -> void:
	for i in mailbox.contents.size():
		var s: Variant = mailbox.contents.get_slot(i)
		if s != null and s["id"] == "object" and not is_instance_valid(s["node"]):
			mailbox.contents.set_slot(i, null)
	for exe: String in pending:
		if not cases.has(exe):
			continue
		var case_node: Pickable = cases[exe]
		if Inventory.is_stashed(case_node):
			continue
		mailbox.contents.add_object(case_node)


## Called when the mailbox's contents change: a case taken out is delivered.
func refresh_pending() -> void:
	var still := []
	for i in mailbox.contents.size():
		var s: Variant = mailbox.contents.get_slot(i)
		if s != null and s["id"] == "object" and is_instance_valid(s["node"]) and s["node"].get("kind") == "game":
			still.append(str(s["node"].get("exe_path")))
	for exe: String in pending:
		if not still.has(exe):
			main.player.did("collect_game")
	pending = still


func _cases() -> Dictionary:
	var out := {}
	for node in main.get_tree().get_nodes_in_group("game_case"):
		if node.get("exe_path") != null:
			out[str(node.exe_path)] = node
	return out


func get_state() -> Dictionary:
	var goods := []
	for i in mailbox.contents.size():
		var s: Variant = mailbox.contents.get_slot(i)
		if s != null and s["id"] != "object":
			goods.append([i, s["id"], s["count"], s.get("data", {})])
	return {"day": day, "letters_sent": letters_sent, "known_games": known_games.keys(), "pending": pending, "goods": goods}


func set_state(state: Dictionary) -> void:
	day = int(state.get("day", 0))
	letters_sent = int(state.get("letters_sent", 0))
	known_games.clear()
	for exe: Variant in state.get("known_games", []):
		known_games[str(exe)] = true
	pending = []
	for exe: Variant in state.get("pending", []):
		pending.append(str(exe))
	mailbox.contents.clear()
	for entry: Variant in state.get("goods", []):
		if entry is Array and entry.size() >= 3 and ItemDB.has(str(entry[1])):
			var extra: Variant = entry[3] if entry.size() > 3 else {}
			mailbox.contents.set_slot(int(entry[0]), {"id": str(entry[1]), "count": int(entry[2]), "data": extra if extra is Dictionary else {}})
	_stash_pending(_cases())
