class_name PlannerUI
extends PanelUI
## N: the planner window. Your list (tick to mark done, x to delete), and a
## row to add a new item: what, an optional time, repeat, whether it should
## ring like an alarm, and who from town comes to tell you.

var planner: Planner
var _list: VBoxContainer
var _text: LineEdit
var _has_time: CheckBox
var _hour: SpinBox
var _minute: SpinBox
var _repeat: OptionButton
var _alarm: CheckBox
var _who: OptionButton
var _next: Label


func setup(owner_player: Node, plans: Planner) -> void:
	name = "PlannerWindow"
	player = owner_player
	planner = plans
	close_actions = ["menu", "planner"]
	box.add_child(heading("Planner"))
	_next = Label.new()
	_next.modulate = Color(1.0, 0.9, 0.5)
	box.add_child(_next)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	box.add_child(heading("Add", 18))
	_text = LineEdit.new()
	_text.placeholder_text = "What? (e.g. Call mum, Study for the test, Water the real plants)"
	_text.text_submitted.connect(func(_t: String) -> void: _add())
	box.add_child(_text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	_has_time = CheckBox.new()
	_has_time.text = "At"
	_has_time.button_pressed = true
	row.add_child(_has_time)
	_hour = SpinBox.new()
	_hour.max_value = 23
	_hour.prefix = ""
	row.add_child(_hour)
	var colon := Label.new()
	colon.text = ":"
	row.add_child(colon)
	_minute = SpinBox.new()
	_minute.max_value = 55
	_minute.step = 5
	row.add_child(_minute)
	_repeat = OptionButton.new()
	for option in ["Once", "Every day", "Weekdays"]:
		_repeat.add_item(option)
	row.add_child(_repeat)
	_alarm = CheckBox.new()
	_alarm.text = "Ring like an alarm"
	row.add_child(_alarm)
	var add_button := Button.new()
	add_button.text = "Add"
	add_button.pressed.connect(_add)
	row.add_child(add_button)
	var who_row := HBoxContainer.new()
	who_row.add_theme_constant_override("separation", 10)
	box.add_child(who_row)
	var who_label := Label.new()
	who_label.text = "Who comes to tell you:"
	who_row.add_child(who_label)
	_who = OptionButton.new()
	_who.add_item("Whoever is nearest")
	for person: Array in TownPeople.PEOPLE:
		_who.add_item(str(person[0]))
	who_row.add_child(_who)
	var hint := Label.new()
	hint.text = "Reminders use your computer's clock. [N] or [Esc] closes."
	hint.modulate = Color(1, 1, 1, 0.6)
	box.add_child(hint)
	planner.changed.connect(refresh)


func open() -> void:
	var now: Dictionary = planner.clock.call()
	var soon: int = now["hour"] * 60 + now["minute"] + 60
	_hour.value = floori(soon / 60.0) % 24
	_minute.value = 0
	refresh()
	open_window()
	_text.grab_focus()


## Typing in the text box mustn't close the window when you type an N.
func _input(event: InputEvent) -> void:
	if visible and get_viewport().gui_get_focus_owner() is LineEdit and event is InputEventKey \
			and not event.is_action_pressed("menu"):
		return
	super._input(event)


func _add() -> void:
	if _text.text.strip_edges().is_empty():
		_text.grab_focus()
		return
	var time_text := "%02d:%02d" % [int(_hour.value), int(_minute.value)] if _has_time.button_pressed else ""
	var repeat: String = ["once", "daily", "weekdays"][maxi(0, _repeat.selected)]
	var who := "" if _who.selected <= 0 else _who.get_item_text(_who.selected)
	planner.add(_text.text, time_text, repeat, _alarm.button_pressed and _has_time.button_pressed, who)
	_text.text = ""
	player.did("plan")


func refresh() -> void:
	for child in _list.get_children():
		child.queue_free()
	var next := planner.next_up()
	_next.text = "Next: " + Planner.describe(next) if not next.is_empty() else "Nothing else timed today."
	if planner.items.is_empty():
		var empty := Label.new()
		empty.text = "Nothing planned yet."
		empty.modulate = Color(1, 1, 1, 0.6)
		_list.add_child(empty)
	var sorted := planner.items.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var am := Planner.minutes_of(str(a["time"]))
		var bm := Planner.minutes_of(str(b["time"]))
		return (am if am >= 0 else 9999) < (bm if bm >= 0 else 9999))
	for item: Dictionary in sorted:
		var row := HBoxContainer.new()
		var tick := CheckBox.new()
		tick.button_pressed = planner.is_done(item)
		var id := int(item["id"])
		tick.toggled.connect(func(on: bool) -> void: planner.set_done(id, on))
		row.add_child(tick)
		var label := Label.new()
		var when := str(item["time"]) if not str(item["time"]).is_empty() else "--:--"
		var repeat: String = {"daily": "  (every day)", "weekdays": "  (weekdays)"}.get(str(item["repeat"]), "")
		var who := "   - %s" % item["who"] if not str(item.get("who", "")).is_empty() and not str(item["time"]).is_empty() else ""
		label.text = "%s   %s%s%s%s" % [when, item["text"], repeat, "   [alarm]" if item["alarm"] else "", who]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if planner.is_done(item):
			label.modulate = Color(1, 1, 1, 0.45)
		row.add_child(label)
		var delete := Button.new()
		delete.text = "x"
		delete.pressed.connect(func() -> void: planner.remove(id))
		row.add_child(delete)
		_list.add_child(row)
