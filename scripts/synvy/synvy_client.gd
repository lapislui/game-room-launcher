class_name SynvyClient
extends Node
## Talks to the Synvy backend (your task app): sign in or register, your
## tasks, giving tasks to friends, friends, and alerts when someone gives you
## a task. Synvy (the person on the bench by the front door) is its face.
##
## The address is in Settings (default https://synvy.vercel.app). Signing in
## saves only the session token, in user://synvy_session.cfg on this PC: the
## password is never stored, and nothing about it goes in the project.
##
## Every request asks for JSON (Accept header and ?format=json) because the
## server answers some clients in plain text. Each request gets its own
## HTTPRequest, so polling and changes can overlap. While signed in it checks
## for alerts every POLL_SECONDS, also with the game hidden in the tray.

signal signed_in_changed(signed_in: bool)
signal tasks_changed
signal friends_changed
## New "task_assigned" alerts (already marked read on the server).
signal new_assignments(alerts: Array)
## Any call finishing: what it was, whether it worked, and a message to show.
signal finished(action: String, ok: bool, message: String)

const DEFAULT_URL := "https://synvy.vercel.app"
const POLL_SECONDS := 20.0
const TIMEOUT := 15.0
const FILTERS := ["open", "today", "to_me", "by_me", "done"]

var base_url := DEFAULT_URL
var session_path := "user://synvy_session.cfg"
var token := ""
var user: Dictionary = {}
## Every task you made or were given, newest data from the server.
var tasks: Array = []
var friends: Array = []
var alerts: Array = []  # recent notifications
var last_error := ""
var auto_poll := true
## Minutes ahead of UTC (tests set this; normally the PC's time zone).
var tz_bias_minutes := 0
## Swappable clock (unix seconds, UTC) for tests.
var clock: Callable = func() -> float: return Time.get_unix_time_from_system()
var _poll := 0.0
var _seen_alerts: Dictionary = {}
var _pending := 0


func _init() -> void:
	name = "SynvyClient"
	process_mode = Node.PROCESS_MODE_ALWAYS  # alerts keep coming in the tray
	tz_bias_minutes = int(Time.get_time_zone_from_system().get("bias", 0))


func _ready() -> void:
	load_session()


func _process(delta: float) -> void:
	if not auto_poll or not signed_in():
		return
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL_SECONDS
		poll()


func signed_in() -> bool:
	return not token.is_empty()


func username() -> String:
	return str(user.get("username", ""))


func is_busy() -> bool:
	return _pending > 0


# ---------------------------------------------------------------- session

func load_session() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(session_path) == OK:
		token = str(cfg.get_value("auth", "token", ""))
		var saved: Variant = cfg.get_value("auth", "user", {})
		user = saved if saved is Dictionary else {}
		if cfg.get_value("auth", "url", base_url) != base_url:
			token = ""  # signed in to another server
	if signed_in():
		_poll = 1.0


func save_session() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("auth", "token", token)
	cfg.set_value("auth", "user", user)
	cfg.set_value("auth", "url", base_url)
	cfg.save(session_path)


func set_url(url: String) -> void:
	var clean := url.strip_edges().trim_suffix("/")
	if clean.is_empty():
		clean = DEFAULT_URL
	if clean != base_url and signed_in():
		sign_out()
	base_url = clean


func sign_out() -> void:
	token = ""
	user = {}
	tasks = []
	friends = []
	alerts = []
	_seen_alerts.clear()
	save_session()
	signed_in_changed.emit(false)
	tasks_changed.emit()
	friends_changed.emit()


# ---------------------------------------------------------------- HTTP

## One request. done: Callable(ok: bool, code: int, json: Dictionary).
func request(method: HTTPClient.Method, path: String, body: Variant, done: Callable) -> void:
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	if signed_in():
		headers.append("Authorization: Bearer " + token)
	var url := base_url + path
	if path.begins_with("/api/") and not path.contains("format=json"):
		url += ("&" if path.contains("?") else "?") + "format=json"
	_pending += 1
	http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, raw: PackedByteArray) -> void:
		_pending -= 1
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS:
			last_error = "Can't reach Synvy at %s. Check the address in Settings and your internet." % base_url
			done.call(false, 0, {})
			return
		var json: Variant = JSON.parse_string(raw.get_string_from_utf8())
		var data: Dictionary = json if json is Dictionary else {}
		var ok := code < 400 and (bool(data.get("success", false)) or data.has("status"))
		if not ok:
			last_error = str(data.get("error", data.get("message", "Synvy said no (HTTP %d)" % code)))
			if code == 401 and signed_in() and not path.begins_with("/api/auth/"):
				last_error = "Your Synvy sign-in ran out. Sign in again."
				sign_out()
		done.call(ok, code, data)
	)
	var payload := "" if body == null else JSON.stringify(body)
	var err := http.request(url, headers, method, payload)
	if err != OK:
		_pending -= 1
		http.queue_free()
		last_error = "Couldn't start the request to Synvy (%s)." % error_string(err)
		done.call(false, 0, {})


func _finish(action: String, ok: bool, message: String, done: Callable) -> void:
	if done.is_valid():
		done.call(ok, message)
	finished.emit(action, ok, message)


# ---------------------------------------------------------------- account

func register(full_name: String, handle: String, email: String, password: String, done := Callable()) -> void:
	var body := {"name": full_name.strip_edges(), "email": email.strip_edges(), "password": password, "timezone": _tz_name()}
	if not handle.strip_edges().is_empty():
		body["username"] = handle.strip_edges().trim_prefix("@")
	request(HTTPClient.METHOD_POST, "/api/auth/register", body, func(ok: bool, _code: int, json: Dictionary) -> void:
		_signed_in(ok, json, "register", done))


## identifier: your email or @username.
func login(identifier: String, password: String, done := Callable()) -> void:
	request(HTTPClient.METHOD_POST, "/api/auth/login", {"email": identifier.strip_edges(), "password": password},
		func(ok: bool, _code: int, json: Dictionary) -> void: _signed_in(ok, json, "login", done))


func _signed_in(ok: bool, json: Dictionary, action: String, done: Callable) -> void:
	var data: Dictionary = json.get("data", {}) if json.get("data", {}) is Dictionary else {}
	if not ok or str(data.get("token", "")).is_empty():
		_finish(action, false, last_error if not ok else "Synvy didn't send a sign-in token.", done)
		return
	token = str(data["token"])
	user = data.get("user", {})
	save_session()
	signed_in_changed.emit(true)
	_finish(action, true, "Signed in as @%s." % username(), done)
	refresh()


## Tasks, friends and alerts, all at once.
func refresh() -> void:
	refresh_tasks()
	refresh_friends()
	poll()


# ---------------------------------------------------------------- tasks

func refresh_tasks(done := Callable()) -> void:
	request(HTTPClient.METHOD_GET, "/api/tasks?filter=all", null, func(ok: bool, _code: int, json: Dictionary) -> void:
		if ok:
			tasks = json.get("data", []) if json.get("data", []) is Array else []
			tasks_changed.emit()
		_finish("tasks", ok, "" if ok else last_error, done))


## due_local_unix: when it's due, in local time (0 for no time). assign_to:
## a friend's username, or "" for yourself.
func create_task(title: String, due_local_unix: int, priority: String, category: String, assign_to: String, done := Callable()) -> void:
	var body := {"title": title.strip_edges(), "priority": priority, "category": category, "is_completed": false}
	if due_local_unix > 0:
		body["due_at"] = utc_iso(due_local_unix)
	if not assign_to.is_empty():
		body["assigned_to_username"] = assign_to.trim_prefix("@")
	request(HTTPClient.METHOD_POST, "/api/tasks", body, func(ok: bool, _code: int, _json: Dictionary) -> void:
		var message := last_error
		if ok:
			message = "Added \"%s\"%s." % [title.strip_edges(), (" for @" + assign_to.trim_prefix("@")) if not assign_to.is_empty() else ""]
			refresh_tasks()
		_finish("create", ok, message, done))


## Give a task to someone (their username).
func assign(task_id: String, to: String, done := Callable()) -> void:
	request(HTTPClient.METHOD_POST, "/api/tasks/assign", {"task": task_id, "to": to.trim_prefix("@")},
		func(ok: bool, _code: int, json: Dictionary) -> void:
			if ok:
				refresh_tasks()
			_finish("assign", ok, str(json.get("message", "Given to @" + to.trim_prefix("@"))) if ok else last_error, done))


func set_done(task_id: String, is_done: bool, done := Callable()) -> void:
	var task := find_task(task_id)
	if not task.is_empty():
		task["is_completed"] = is_done  # show it straight away
		tasks_changed.emit()
	request(HTTPClient.METHOD_PATCH, "/api/tasks/" + task_id.uri_encode(), {"is_completed": is_done},
		func(ok: bool, _code: int, _json: Dictionary) -> void:
			refresh_tasks()
			_finish("done", ok, "" if ok else last_error, done))


func delete_task(task_id: String, done := Callable()) -> void:
	request(HTTPClient.METHOD_DELETE, "/api/tasks/" + task_id.uri_encode(), null,
		func(ok: bool, _code: int, _json: Dictionary) -> void:
			if ok:
				refresh_tasks()
			_finish("delete", ok, "" if ok else last_error, done))


func find_task(task_id: String) -> Dictionary:
	for task: Dictionary in tasks:
		if str(task.get("id", "")) == task_id:
			return task
	return {}


static func is_completed(task: Dictionary) -> bool:
	var value: Variant = task.get("is_completed", false)
	return bool(value) if value is bool else int(value) != 0


## The tasks for one list: "open" (everything not done), "today" (yours to
## do, due today or with no time), "to_me" (given to you), "by_me" (you gave
## away) or "done". Soonest first, no due time last.
func filtered(which: String) -> Array:
	var me := str(user.get("id", ""))
	var end_of_today := _end_of_today_local()
	var out: Array = []
	for task: Dictionary in tasks:
		var finished_task := is_completed(task)
		var to := str(task.get("assigned_to_user_id", "")) if task.get("assigned_to_user_id") != null else ""
		var creator := str(task.get("user_id", ""))
		var keep := false
		match which:
			"done":
				keep = finished_task
			"today":
				keep = not finished_task and is_mine_to_do(task) and (due_local(task) == 0 or due_local(task) <= end_of_today)
			"to_me":
				keep = not finished_task and to == me and creator != me
			"by_me":
				keep = not finished_task and creator == me and not to.is_empty() and to != me
			_:
				keep = not finished_task
		if keep:
			out.append(task)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da := due_local(a)
		var db := due_local(b)
		if (da == 0) != (db == 0):
			return db == 0
		return da < db)
	return out


## Is this task yours to do (not one you gave to someone else)?
func is_mine_to_do(task: Dictionary) -> bool:
	var me := str(user.get("id", ""))
	var to := str(task.get("assigned_to_user_id", "")) if task.get("assigned_to_user_id") != null else ""
	return to == me or (to.is_empty() and str(task.get("user_id", "")) == me)


## "From @alex" / "To @sarah" / "".
func badge(task: Dictionary) -> String:
	var me := str(user.get("id", ""))
	var to := str(task.get("assigned_to_user_id", "")) if task.get("assigned_to_user_id") != null else ""
	if to.is_empty():
		return ""
	if to == me and str(task.get("user_id", "")) != me:
		return "From @%s" % str(task.get("assigner_username", "someone"))
	if to != me:
		return "To @%s" % str(task.get("assignee_username", "someone"))
	return ""


# ---------------------------------------------------------------- time

## A task's due time as local unix seconds (0 if it has none).
func due_local(task: Dictionary) -> int:
	var due: Variant = task.get("due_at")
	if due == null or str(due).length() < 19:
		return 0
	return int(Time.get_unix_time_from_datetime_string(str(due).substr(0, 19))) + tz_bias_minutes * 60


## Local unix seconds -> "2026-12-19T12:30:00.000Z".
func utc_iso(local_unix: int) -> String:
	return Time.get_datetime_string_from_unix_time(local_unix - tz_bias_minutes * 60) + ".000Z"


func now_local() -> int:
	return int(clock.call()) + tz_bias_minutes * 60


func _end_of_today_local() -> int:
	var today := Time.get_datetime_dict_from_unix_time(now_local())
	today["hour"] = 23
	today["minute"] = 59
	today["second"] = 59
	return int(Time.get_unix_time_from_datetime_dict(today))


func _tz_name() -> String:
	var zone := Time.get_time_zone_from_system()
	return str(zone.get("name", "UTC")) if not str(zone.get("name", "")).is_empty() else "UTC"


# ---------------------------------------------------------------- friends

func refresh_friends(done := Callable()) -> void:
	request(HTTPClient.METHOD_GET, "/api/friends", null, func(ok: bool, _code: int, json: Dictionary) -> void:
		if ok:
			friends = json.get("data", []) if json.get("data", []) is Array else []
			friends_changed.emit()
		_finish("friends", ok, "" if ok else last_error, done))


## done: Callable(ok: bool, users: Array)
func search_users(text: String, done: Callable) -> void:
	request(HTTPClient.METHOD_GET, "/api/friends/search?q=" + text.strip_edges().uri_encode(), null,
		func(ok: bool, _code: int, json: Dictionary) -> void:
			var found: Variant = json.get("users", json.get("data", []))
			done.call(ok, found if found is Array else [])
			finished.emit("search", ok, "" if ok else last_error))


func add_friend(handle: String, done := Callable()) -> void:
	request(HTTPClient.METHOD_POST, "/api/friends/add", {"username": handle.strip_edges().trim_prefix("@")},
		func(ok: bool, _code: int, json: Dictionary) -> void:
			var added: Dictionary = json.get("data", {}) if json.get("data", {}) is Dictionary else {}
			if ok:
				refresh_friends()
			_finish("add_friend", ok, ("@%s is now a friend." % added.get("username", handle)) if ok else last_error, done))


func remove_friend(friend_id: String, done := Callable()) -> void:
	request(HTTPClient.METHOD_DELETE, "/api/friends/" + friend_id.uri_encode(), null,
		func(ok: bool, _code: int, _json: Dictionary) -> void:
			if ok:
				refresh_friends()
			_finish("remove_friend", ok, "" if ok else last_error, done))


# ---------------------------------------------------------------- alerts

## Check for new alerts. Tasks given to you come out as new_assignments,
## get marked read, and the task list refreshes.
func poll(done := Callable()) -> void:
	if not signed_in():
		return
	request(HTTPClient.METHOD_GET, "/api/notifications?limit=20", null, func(ok: bool, _code: int, json: Dictionary) -> void:
		if not ok:
			_finish("poll", false, last_error, done)
			return
		alerts = json.get("data", []) if json.get("data", []) is Array else []
		var fresh: Array = []
		var read_ids: Array = []
		for alert: Variant in alerts:
			if not alert is Dictionary:
				continue
			var note: Dictionary = alert
			var unread := not (bool(note.get("is_read")) if note.get("is_read") is bool else int(note.get("is_read", 0)) != 0)
			var id := str(note.get("id", ""))
			if unread and not _seen_alerts.has(id):
				_seen_alerts[id] = true
				read_ids.append(id)
				if str(note.get("type", "")) == "task_assigned":
					fresh.append(note)
		if not read_ids.is_empty():
			request(HTTPClient.METHOD_POST, "/api/notifications/mark-read", {"ids": read_ids}, func(_ok: bool, _c: int, _j: Dictionary) -> void: pass)
		if not fresh.is_empty():
			refresh_tasks()
			new_assignments.emit(fresh)
		_finish("poll", true, "", done))


## A notification's task id (its data may come as a JSON string).
static func alert_task_id(alert: Dictionary) -> String:
	var data: Variant = alert.get("data", {})
	if data is String:
		data = JSON.parse_string(data)
	return str(data.get("taskId", "")) if data is Dictionary else ""
