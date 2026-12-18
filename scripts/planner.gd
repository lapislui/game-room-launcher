class_name Planner
extends Node
## Your planner (N): to-dos and alarms on your real clock. Give an item a
## time and it reminds you: a heads-up 10 minutes before, then again when it's
## due (an alarm rings until you dismiss or snooze it). Items can repeat daily
## or on weekdays. The townspeople know your plans too: the person you picked
## (or whoever is nearest) sets off early enough to reach you on time and tells
## you in person, and they mention what's next when you chat.
## Kept in its own file (planner.json), so "Start over" doesn't wipe it.

signal reminder(item: Dictionary, soon: bool)  # soon: the 10-minute heads-up
signal changed
## Time for a townsperson to set off so they reach you when it's due.
signal send_messenger(item: Dictionary)

const HEADS_UP := 10  # minutes
const LATE_LIMIT := 30  # an item more than this late (the game was closed) doesn't ring
const ARRIVE_EARLY := 25.0  # seconds: messengers aim to be with you a little before

var path := "user://planner.json"
var items: Array = []
## Returns the time now as Time.get_datetime_dict_from_system() does (tests swap it).
var clock: Callable = func() -> Dictionary: return Time.get_datetime_dict_from_system()
## How many seconds a messenger needs to reach you for this item, or -1 if
## nobody can come (set by main from the townspeople).
var travel_seconds: Callable = func(_item: Dictionary) -> float: return -1.0
var _next_id := 1
var _tick := 0.0


func _init() -> void:
	name = "Planner"


func _process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0:
		_tick = 1.0
		check()


static func minutes_of(time_text: String) -> int:
	var parts := time_text.split(":")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return -1
	return clampi(int(parts[0]), 0, 23) * 60 + clampi(int(parts[1]), 0, 59)


static func date_of(now: Dictionary) -> String:
	return "%04d-%02d-%02d" % [now["year"], now["month"], now["day"]]


## who: the townsperson to bring the reminder, or "" for whoever is nearest.
func add(text: String, time_text := "", repeat := "once", alarm := false, who := "") -> Dictionary:
	var now: Dictionary = clock.call()
	var item := {"id": _next_id, "text": text.strip_edges(), "time": time_text, "repeat": repeat, "alarm": alarm,
		"date": date_of(now), "done_on": "", "warned_on": "", "fired_on": "", "snooze": "", "who": who, "sent_on": ""}
	# A one-off whose time has already gone today is for tomorrow.
	if repeat == "once" and minutes_of(time_text) >= 0 and minutes_of(time_text) <= now["hour"] * 60 + now["minute"]:
		var tomorrow := Time.get_unix_time_from_datetime_dict(now) + 86400
		item["date"] = date_of(Time.get_datetime_dict_from_unix_time(int(tomorrow)))
	_next_id += 1
	items.append(item)
	save()
	changed.emit()
	return item


func remove(id: int) -> void:
	for item: Dictionary in items:
		if int(item["id"]) == id:
			items.erase(item)
			break
	save()
	changed.emit()


func set_done(id: int, on: bool) -> void:
	var today := date_of(clock.call())
	for item: Dictionary in items:
		if int(item["id"]) == id:
			item["done_on"] = today if on else ""
	save()
	changed.emit()


func is_done(item: Dictionary) -> bool:
	if item["repeat"] == "once":
		return not str(item["done_on"]).is_empty()
	return item["done_on"] == date_of(clock.call())  # repeating: done for today


## Does this item happen today?
func is_today(item: Dictionary, now: Dictionary) -> bool:
	match str(item["repeat"]):
		"daily":
			return true
		"weekdays":
			return int(now["weekday"]) >= 1 and int(now["weekday"]) <= 5
	return item["date"] == date_of(now)


func snooze(id: int, minutes := 5) -> void:
	var now: Dictionary = clock.call()
	var at: int = now["hour"] * 60 + now["minute"] + minutes
	for item: Dictionary in items:
		if int(item["id"]) == id:
			item["snooze"] = "%02d:%02d" % [floori(at / 60.0) % 24, at % 60]
			item["fired_on"] = ""
	save()


func check() -> void:
	var now: Dictionary = clock.call()
	var today := date_of(now)
	var now_minutes: int = now["hour"] * 60 + now["minute"]
	for item: Dictionary in items:
		if is_done(item) or not is_today(item, now):
			continue
		var at := minutes_of(str(item["snooze"])) if not str(item["snooze"]).is_empty() else minutes_of(str(item["time"]))
		if at < 0:
			continue
		var until := at - now_minutes
		_maybe_send(item, at * 60 - (now_minutes * 60 + int(now.get("second", 0))), today)
		if until > 0 and until <= HEADS_UP and item["warned_on"] != today and str(item["snooze"]).is_empty():
			item["warned_on"] = today
			reminder.emit(item, true)
		elif until <= 0 and -until <= LATE_LIMIT and item["fired_on"] != today:
			item["fired_on"] = today
			item["snooze"] = ""
			if item["repeat"] == "once" and not item["alarm"]:
				pass  # a to-do stays on the list until you tick it
			save()
			reminder.emit(item, false)


## Send someone off when the walk to you takes about as long as there is left
## (opened the game late? they still come, a bit late, within LATE_LIMIT).
func _maybe_send(item: Dictionary, seconds_left: int, today: String) -> void:
	if item["sent_on"] == today or not str(item["snooze"]).is_empty() or seconds_left > 30 * 60 or seconds_left < -LATE_LIMIT * 60:
		return
	var walk: float = travel_seconds.call(item)
	if walk < 0.0 or seconds_left > walk + ARRIVE_EARLY:
		return
	item["sent_on"] = today
	save()
	send_messenger.emit(item)


## Seconds from now until the item is due (negative once it's past).
func seconds_until(item: Dictionary) -> int:
	var now: Dictionary = clock.call()
	var at := minutes_of(str(item["time"]))
	return at * 60 - (int(now["hour"]) * 3600 + int(now["minute"]) * 60 + int(now.get("second", 0)))


## The next timed item still to come today, or {}.
func next_up() -> Dictionary:
	var now: Dictionary = clock.call()
	var now_minutes: int = now["hour"] * 60 + now["minute"]
	var best := {}
	var best_at := 99999
	for item: Dictionary in items:
		if is_done(item) or not is_today(item, now):
			continue
		var at := minutes_of(str(item["time"]))
		if at >= now_minutes and at < best_at:
			best_at = at
			best = item
	return best


static func describe(item: Dictionary) -> String:
	var when := str(item["time"])
	var text := str(item["text"])
	return text if when.is_empty() else "%s at %s" % [text, when]


func save() -> void:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({"next_id": _next_id, "items": items}, "  "))
	file.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path))


func load_file() -> void:
	items = []
	if not FileAccess.file_exists(path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return
	_next_id = int(data.get("next_id", 1))
	for entry: Variant in data.get("items", []):
		if entry is Dictionary and entry.has("text"):
			var item: Dictionary = entry
			for key: String in ["time", "repeat", "date", "done_on", "warned_on", "fired_on", "snooze", "who", "sent_on"]:
				item[key] = str(item.get(key, "once" if key == "repeat" else ""))
			item["id"] = int(item.get("id", _next_id))
			item["alarm"] = bool(item.get("alarm", false))
			items.append(item)
			_next_id = maxi(_next_id, int(item["id"]) + 1)
