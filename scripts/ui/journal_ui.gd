class_name JournalUI
extends PanelUI
## J: the journal. Goals to try next at the top, then every goal with a
## tick or its progress (achievements), and how many shells and gems you've
## found.

var goals: Goals
var _list: VBoxContainer
var _summary: Label


func setup(owner_player: Node, goal_tracker: Goals) -> void:
	name = "Journal"
	player = owner_player
	goals = goal_tracker
	close_actions = ["menu", "journal"]
	box.add_child(heading("Journal"))
	_summary = Label.new()
	box.add_child(_summary)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560, 460)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	var hint := Label.new()
	hint.text = Glyphs.translate("[J]  Close")
	hint.modulate = Color(1, 1, 1, 0.6)
	box.add_child(hint)


func open() -> void:
	refresh()
	open_window()


func refresh() -> void:
	for child in _list.get_children():
		child.queue_free()
	_summary.text = "%d of %d done" % [goals.done.size(), Goals.LIST.size()]
	_list.add_child(heading("Try next", 18))
	for goal: Array in goals.suggestions(3):
		_list.add_child(_row(goal, true))
	_list.add_child(heading("Achievements", 18))
	for goal: Array in Goals.LIST:
		_list.add_child(_row(goal, false))


func _row(goal: Array, highlight: bool) -> Label:
	var row := Label.new()
	var finished := goals.is_done(goal[0])
	var amount := ""
	if int(goal[3]) > 1 and not finished:
		amount = "   (%d / %d)" % [goals.progress(goal), int(goal[3])]
	row.text = ("[x]  " if finished else "[  ]  ") + str(goal[1]) + amount
	if finished:
		row.modulate = Color(0.6, 1.0, 0.65)
	elif highlight:
		row.modulate = Color(1.0, 0.9, 0.5)
	else:
		row.modulate = Color(1, 1, 1, 0.75)
	return row
