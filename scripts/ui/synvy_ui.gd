class_name SynvyUI
extends PanelUI
## The Synvy window (E on Synvy by the front door).
##
## Signed out: the server address, then sign in (email or @username and
## password) or create an account (name, username, email, password).
## Signed in: Tasks (open, today, given to me, I gave away, done; mark one done,
## give it to a friend, delete it; add one with an optional due time and pick
## who it's for), Friends (your list, find people and add them, remove) and
## Alerts (tasks people gave you).

const DAY_CHOICES := ["No due time", "Today", "Tomorrow"]
const PRIORITIES := ["low", "medium", "high"]
const CATEGORIES := ["personal", "work", "study", "health", "other"]
const FILTER_NAMES := ["Open", "Today", "Given to me", "I gave away", "Done"]

var main: Node
var client: SynvyClient
var status: Label
# signed out
var login_page: VBoxContainer
var url_field: LineEdit
var register_mode := false
var mode_sign_in: Button
var mode_register: Button
var name_row: HBoxContainer
var handle_row: HBoxContainer
var name_field: LineEdit
var handle_field: LineEdit
var id_label: Label
var id_field: LineEdit
var password_field: LineEdit
var go_button: Button
# signed in
var main_page: VBoxContainer
var who_label: Label
var tabs: TabContainer
var filter: OptionButton
var task_list: VBoxContainer
var new_title: LineEdit
var new_day: OptionButton
var new_time: LineEdit
var new_priority: OptionButton
var new_category: OptionButton
var new_for: OptionButton
var friend_list: VBoxContainer
var find_field: LineEdit
var found_list: VBoxContainer
var alert_list: VBoxContainer


func _init(owner_main: Node, synvy_client: SynvyClient) -> void:
	super()
	name = "SynvyUI"
	main = owner_main
	client = synvy_client
	panel.custom_minimum_size = Vector2(960, 640)
	box.add_child(heading("Synvy"))
	_build_login_page()
	_build_main_page()
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.modulate = Color(1, 1, 1, 0.8)
	box.add_child(status)
	var hint := Label.new()
	hint.text = "[Esc] closes."
	hint.modulate = Color(1, 1, 1, 0.5)
	box.add_child(hint)
	client.signed_in_changed.connect(func(_on: bool) -> void: _show_page())
	client.tasks_changed.connect(_fill_tasks)
	client.friends_changed.connect(_fill_friends)
	client.finished.connect(_on_finished)


func open() -> void:
	url_field.text = client.base_url
	_show_page()
	open_window()
	if client.signed_in():
		client.refresh()


func _show_page() -> void:
	login_page.visible = not client.signed_in()
	main_page.visible = client.signed_in()
	if client.signed_in():
		who_label.text = "Signed in as @%s (%s)" % [client.username(), client.base_url]
		_fill_tasks()
		_fill_friends()
	else:
		_set_mode(register_mode)


func _on_finished(action: String, ok: bool, message: String) -> void:
	if not visible:
		return
	if not message.is_empty() and action not in ["poll", "tasks", "friends"]:
		status.text = message
	elif not ok and not message.is_empty():
		status.text = message
	go_button.disabled = false
	if action == "poll":
		_fill_alerts()


# ---------------------------------------------------------------- signed out

func _build_login_page() -> void:
	login_page = VBoxContainer.new()
	login_page.add_theme_constant_override("separation", 10)
	box.add_child(login_page)
	var intro := Label.new()
	intro.text = "Sign in to your Synvy account to see your tasks here, give tasks to friends,\nand have reminders brought to you on the island."
	intro.modulate = Color(1, 1, 1, 0.8)
	login_page.add_child(intro)
	url_field = _field_row(login_page, "Server", "https://synvy.vercel.app")
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 8)
	login_page.add_child(modes)
	mode_sign_in = _button(modes, "Sign in", func() -> void: _set_mode(false))
	mode_register = _button(modes, "Create an account", func() -> void: _set_mode(true))
	name_field = _field_row(login_page, "Your name", "e.g. Keval")
	name_row = name_field.get_parent()
	handle_field = _field_row(login_page, "Username", "letters, numbers and _ (optional)")
	handle_row = handle_field.get_parent()
	id_field = _field_row(login_page, "Email or @username", "")
	id_label = id_field.get_parent().get_child(0)
	password_field = _field_row(login_page, "Password", "")
	password_field.secret = true
	password_field.text_submitted.connect(func(_t: String) -> void: submit())
	go_button = _button(login_page, "Sign in", submit)
	go_button.custom_minimum_size = Vector2(200, 40)


func _set_mode(register: bool) -> void:
	register_mode = register
	name_row.visible = register
	handle_row.visible = register
	id_label.text = "Email" if register else "Email or @username"
	go_button.text = "Create account" if register else "Sign in"
	mode_sign_in.disabled = not register
	mode_register.disabled = register


## Sign in or create the account.
func submit() -> void:
	_save_url()
	if id_field.text.strip_edges().is_empty() or password_field.text.is_empty():
		status.text = "Fill in your %s and password." % ("email" if register_mode else "email or username")
		return
	if register_mode and name_field.text.strip_edges().is_empty():
		status.text = "What's your name?"
		return
	status.text = "Talking to Synvy..."
	go_button.disabled = true
	var password := password_field.text
	password_field.text = ""  # never kept
	if register_mode:
		client.register(name_field.text, handle_field.text, id_field.text, password)
	else:
		client.login(id_field.text, password)


func _save_url() -> void:
	client.set_url(url_field.text)
	url_field.text = client.base_url
	if main.settings.synvy_url != client.base_url:
		main.settings.synvy_url = client.base_url
		main.settings.save_settings()


# ---------------------------------------------------------------- signed in

func _build_main_page() -> void:
	main_page = VBoxContainer.new()
	main_page.add_theme_constant_override("separation", 8)
	main_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(main_page)
	var top := HBoxContainer.new()
	main_page.add_child(top)
	who_label = Label.new()
	who_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(who_label)
	_button(top, "Refresh", func() -> void:
		status.text = "Refreshing..."
		client.refresh())
	_button(top, "Sign out", func() -> void:
		client.sign_out()
		status.text = "Signed out.")
	tabs = TabContainer.new()
	tabs.custom_minimum_size = Vector2(0, 470)
	main_page.add_child(tabs)
	_build_tasks_tab()
	_build_friends_tab()
	_build_alerts_tab()


func _build_tasks_tab() -> void:
	var page := VBoxContainer.new()
	page.name = "Tasks"
	page.add_theme_constant_override("separation", 8)
	tabs.add_child(page)
	var bar := HBoxContainer.new()
	page.add_child(bar)
	var show_label := Label.new()
	show_label.text = "Show"
	bar.add_child(show_label)
	filter = OptionButton.new()
	for item in FILTER_NAMES:
		filter.add_item(item)
	filter.item_selected.connect(func(_i: int) -> void: _fill_tasks())
	bar.add_child(filter)
	task_list = _scroll_list(page, 270)
	var add_label := Label.new()
	add_label.text = "New task"
	add_label.modulate = Color(0.85, 0.75, 1.0)
	page.add_child(add_label)
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	page.add_child(row1)
	new_title = LineEdit.new()
	new_title.placeholder_text = "What needs doing?"
	new_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_title.text_submitted.connect(func(_t: String) -> void: add_task())
	row1.add_child(new_title)
	new_day = _options(row1, DAY_CHOICES)
	new_time = LineEdit.new()
	new_time.placeholder_text = "HH:MM"
	new_time.custom_minimum_size = Vector2(80, 0)
	row1.add_child(new_time)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	page.add_child(row2)
	new_priority = _options(row2, PRIORITIES)
	new_priority.select(1)
	new_category = _options(row2, CATEGORIES)
	var for_label := Label.new()
	for_label.text = "For"
	row2.add_child(for_label)
	new_for = OptionButton.new()
	new_for.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(new_for)
	_button(row2, "Add task", add_task)


## Add the task from the form (with a due time if a day and time are set).
func add_task() -> void:
	var title := new_title.text.strip_edges()
	if title.is_empty():
		status.text = "Give the task a name."
		return
	var due := 0
	if new_day.selected > 0:
		var minutes := Planner.minutes_of(new_time.text.strip_edges())
		if minutes < 0:
			status.text = "Set the time as HH:MM (24-hour), e.g. 18:30."
			return
		var day := Time.get_datetime_dict_from_unix_time(client.now_local() + (86400 if new_day.selected == 2 else 0))
		day["hour"] = floori(minutes / 60.0)
		day["minute"] = minutes % 60
		day["second"] = 0
		due = int(Time.get_unix_time_from_datetime_dict(day))
	var assign_to := "" if new_for.selected <= 0 else str(new_for.get_item_metadata(new_for.selected))
	client.create_task(title, due, PRIORITIES[new_priority.selected], CATEGORIES[new_category.selected], assign_to)
	new_title.text = ""
	status.text = "Adding..."


func _fill_tasks() -> void:
	if task_list == null:
		return
	_clear(task_list)
	var shown := client.filtered(SynvyClient.FILTERS[maxi(0, filter.selected)])
	if shown.is_empty():
		task_list.add_child(_note("Nothing here." if client.signed_in() else ""))
	for task: Dictionary in shown:
		task_list.add_child(_task_row(task))


func _task_row(task: Dictionary) -> HBoxContainer:
	var id := str(task.get("id", ""))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var finished_task := SynvyClient.is_completed(task)
	var tick := _button(row, "Reopen" if finished_task else "Done", func() -> void: client.set_done(id, not finished_task))
	tick.custom_minimum_size = Vector2(80, 0)
	var label := Label.new()
	var due := client.due_local(task)
	var when := Time.get_datetime_string_from_unix_time(due, true).substr(5, 11) if due > 0 else "no time"
	var tag := client.badge(task)
	label.text = "%s   %s   [%s] %s%s" % [when, task.get("title", ""), task.get("priority", "medium"), task.get("category", ""), ("   " + tag) if not tag.is_empty() else ""]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	if tag.begins_with("From"):
		label.modulate = Color(0.6, 1.0, 1.0)
	row.add_child(label)
	var give := OptionButton.new()
	give.add_item("Give to...")
	for friend: Dictionary in client.friends:
		give.add_item("@" + str(friend.get("username", "")))
		give.set_item_metadata(give.item_count - 1, str(friend.get("username", "")))
	give.item_selected.connect(func(index: int) -> void:
		if index > 0:
			client.assign(id, str(give.get_item_metadata(index)))
			status.text = "Giving it to @%s..." % give.get_item_metadata(index))
	give.disabled = client.friends.is_empty()
	row.add_child(give)
	_button(row, "Delete", func() -> void: client.delete_task(id))
	return row


func _build_friends_tab() -> void:
	var page := VBoxContainer.new()
	page.name = "Friends"
	page.add_theme_constant_override("separation", 8)
	tabs.add_child(page)
	friend_list = _scroll_list(page, 200)
	var find_row := HBoxContainer.new()
	find_row.add_theme_constant_override("separation", 6)
	page.add_child(find_row)
	find_field = LineEdit.new()
	find_field.placeholder_text = "Find people by name or @username"
	find_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	find_field.text_submitted.connect(func(_t: String) -> void: find_people())
	find_row.add_child(find_field)
	_button(find_row, "Find", find_people)
	_button(find_row, "Add @username", func() -> void:
		if not find_field.text.strip_edges().is_empty():
			client.add_friend(find_field.text)
			status.text = "Adding...")
	found_list = _scroll_list(page, 140)


func find_people() -> void:
	if find_field.text.strip_edges().is_empty():
		return
	status.text = "Looking..."
	client.search_users(find_field.text, func(ok: bool, users: Array) -> void:
		_clear(found_list)
		if ok:
			status.text = "%d found." % users.size()
		for person: Variant in users:
			if person is Dictionary:
				var handle := str(person.get("username", ""))
				var row := HBoxContainer.new()
				var label := Label.new()
				label.text = "%s   @%s" % [person.get("name", ""), handle]
				label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(label)
				_button(row, "Add", func() -> void: client.add_friend(handle))
				found_list.add_child(row))


func _fill_friends() -> void:
	if friend_list == null:
		return
	_clear(friend_list)
	if client.friends.is_empty():
		friend_list.add_child(_note("No friends yet. Find people below and add them, then you can give them tasks."))
	for friend: Dictionary in client.friends:
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = "%s   @%s" % [friend.get("name", ""), friend.get("username", "")]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var friend_id := str(friend.get("id", ""))
		_button(row, "Remove", func() -> void: client.remove_friend(friend_id))
		friend_list.add_child(row)
	if new_for:
		new_for.clear()
		new_for.add_item("Me")
		for friend: Dictionary in client.friends:
			new_for.add_item("@" + str(friend.get("username", "")))
			new_for.set_item_metadata(new_for.item_count - 1, str(friend.get("username", "")))


func _build_alerts_tab() -> void:
	var page := VBoxContainer.new()
	page.name = "Alerts"
	tabs.add_child(page)
	alert_list = _scroll_list(page, 400)


func _fill_alerts() -> void:
	_clear(alert_list)
	if client.alerts.is_empty():
		alert_list.add_child(_note("No alerts. When someone gives you a task it shows up here (and Synvy tells you)."))
	for alert: Variant in client.alerts:
		if alert is Dictionary:
			var when := str(alert.get("created_at", "")).substr(0, 16).replace("T", " ")
			alert_list.add_child(_note("%s   %s" % [when, alert.get("body", alert.get("title", ""))]))


# ---------------------------------------------------------------- bits

func _field_row(parent: Control, label_text: String, placeholder: String) -> LineEdit:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(190, 0)
	row.add_child(label)
	var field := LineEdit.new()
	field.placeholder_text = placeholder
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(field)
	return field


func _button(parent: Control, label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _options(parent: Control, items: Array) -> OptionButton:
	var option := OptionButton.new()
	for item: String in items:
		option.add_item(item.capitalize())
	parent.add_child(option)
	return option


func _scroll_list(parent: Control, height: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, height)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list


func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate = Color(1, 1, 1, 0.7)
	return label


static func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
