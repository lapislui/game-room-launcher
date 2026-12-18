extends SceneTree
## End-to-end Synvy test against the mock server:
##   python tests/mock_synvy.py 8766
##   MOCK_SYNVY=http://127.0.0.1:8766 godot --headless --path . --script res://tests/synvy_test.gd
## Real HTTP. Two players, Keval and Alex: accounts, friends, tasks given both
## ways, alerts, and Synvy tasks with a due time turning into planner items
## (and back: ticking one off in the planner finishes it in Synvy).

const IST := 330  # minutes ahead of UTC, so the time zone sums get tested
const PLANNER := "user://test_synvy_planner.json"

var _failures: Array[String] = []
var _base := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_base = OS.get_environment("MOCK_SYNVY")
	if _base.is_empty():
		printerr("Set MOCK_SYNVY to the mock server's URL")
		quit(2)
		return
	for path in ["user://test_synvy_keval.cfg", "user://test_synvy_alex.cfg", PLANNER]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	# A fixed "now": 2026-12-18 10:00 in India (04:30 UTC).
	var now_utc := float(Time.get_unix_time_from_datetime_string("2026-12-18T04:30:00"))
	var keval := _client("user://test_synvy_keval.cfg", now_utc)
	var alex := _client("user://test_synvy_alex.cfg", now_utc)

	# Accounts.
	var unreachable := _client("user://test_synvy_none.cfg", now_utc)
	unreachable.base_url = "http://127.0.0.1:1"
	unreachable.login("keval", "x")
	var down: Array = await _done(unreachable, "login")
	if down[0] or not str(down[1]).contains("Can't reach Synvy"):
		_fail("An unreachable server should say so (%s)" % str(down))
	keval.register("Keval", "keval", "keval@example.com", "pass1234")
	var made: Array = await _done(keval, "register")
	if not made[0] or not keval.signed_in() or keval.username() != "keval":
		_fail("Registering should sign Keval in (%s)" % str(made))
	await _settle(keval)
	alex.register("Alex", "", "alex@example.com", "secret99")
	await _done(alex, "register")
	if alex.username() != "alex":
		_fail("Without a username one comes from the email (got @%s)" % alex.username())
	keval.sign_out()
	if keval.signed_in() or _saved_token("user://test_synvy_keval.cfg") != "":
		_fail("Signing out should forget the token")
	keval.login("@keval", "wrong")
	var bad: Array = await _done(keval, "login")
	if bad[0] or keval.signed_in() or not str(bad[1]).contains("Invalid"):
		_fail("A wrong password should be refused with the server's reason (%s)" % str(bad))
	keval.login("keval", "pass1234")
	await _done(keval, "login")
	await _settle(keval)
	var token := _saved_token("user://test_synvy_keval.cfg")
	if token.is_empty() or FileAccess.get_file_as_string("user://test_synvy_keval.cfg").contains("pass1234"):
		_fail("The token is saved on this PC, the password never")
	var reopened := _client("user://test_synvy_keval.cfg", now_utc)
	if not reopened.signed_in() or reopened.username() != "keval":
		_fail("The next start should still be signed in")
	reopened.base_url = "https://elsewhere.example"
	reopened.load_session()
	if reopened.signed_in():
		_fail("A session for another server address shouldn't be used")

	# Friends.
	var found := []
	keval.search_users("al", func(_ok: bool, users: Array) -> void: found.append_array(users))
	await _done(keval, "search")
	if found.size() != 1 or found[0]["username"] != "alex":
		_fail("Searching 'al' should find Alex (%s)" % str(found))
	keval.add_friend("@alex")
	await _done(keval, "add_friend")
	await _settle(keval)
	alex.refresh_friends()
	await _done(alex, "friends")
	if keval.friends.size() != 1 or alex.friends.size() != 1 or alex.friends[0]["username"] != "keval":
		_fail("Adding a friend connects both ways (%s / %s)" % [str(keval.friends), str(alex.friends)])

	# Tasks: one for Keval himself, due today 18:30 IST (13:00 UTC), one given to Alex.
	var at_1830 := int(Time.get_unix_time_from_datetime_string("2026-12-18T18:30:00"))
	keval.create_task("Buy milk", at_1830, "high", "personal", "")
	await _done(keval, "create")
	keval.create_task("Fix the bike", 0, "medium", "work", "alex")
	var gave: Array = await _done(keval, "create")
	await _settle(keval)
	var milk := _find(keval.tasks, "Buy milk")
	if str(milk.get("due_at", "")) != "2026-12-18T13:00:00.000Z" or keval.due_local(milk) != at_1830:
		_fail("18:30 in India should go up as 13:00 UTC and come back as 18:30 (%s)" % str(milk.get("due_at")))
	if not gave[0] or keval.filtered("by_me").size() != 1 or keval.badge(keval.filtered("by_me")[0]) != "To @alex":
		_fail("Keval's 'I gave away' list should show 'Fix the bike' To @alex")
	keval.create_task("Ghost task", 0, "low", "other", "nobody_here")
	var nobody: Array = await _done(keval, "create")
	if nobody[0] or not str(nobody[1]).contains("nobody_here"):
		_fail("Giving a task to someone who doesn't exist should say so (%s)" % str(nobody))

	# Alex gets an alert, once.
	var alex_alerts := []
	alex.new_assignments.connect(func(list: Array) -> void: alex_alerts.append_array(list))
	alex.poll()
	await _done(alex, "poll")
	await _settle(alex)
	if alex_alerts.size() != 1 or not str(alex_alerts[0].get("body", "")).contains("Fix the bike") \
			or SynvyClient.alert_task_id(alex_alerts[0]) != str(_find(alex.tasks, "Fix the bike").get("id", "?")):
		_fail("Alex should get one alert for 'Fix the bike' (%s)" % str(alex_alerts))
	alex.poll()
	await _done(alex, "poll")
	if alex_alerts.size() != 1:
		_fail("The same alert shouldn't come twice")
	var to_alex := alex.filtered("to_me")
	if to_alex.size() != 1 or alex.badge(to_alex[0]) != "From @keval":
		_fail("Alex's 'Given to me' should have it From @keval")

	# Alex gives Keval a task with a time (today 19:00 IST): it lands in Keval's planner.
	var at_1900 := int(Time.get_unix_time_from_datetime_string("2026-12-18T19:00:00"))
	alex.create_task("Water the plants", at_1900, "medium", "personal", "")
	await _done(alex, "create")
	await _settle(alex)
	alex.assign(str(_find(alex.tasks, "Water the plants")["id"]), "keval")
	var assigned: Array = await _done(alex, "assign")
	if not assigned[0]:
		_fail("Alex should be able to give Keval a task (%s)" % str(assigned))
	var planner := Planner.new()
	planner.path = PLANNER
	planner.clock = func() -> Dictionary: return Time.get_datetime_dict_from_unix_time(keval.now_local())
	root.add_child(planner)
	keval.tasks_changed.connect(func() -> void: SynvyPlannerLink.sync(keval, planner))
	planner.changed.connect(func() -> void: SynvyPlannerLink.push_done(keval, planner))
	var keval_alerts := []
	keval.new_assignments.connect(func(list: Array) -> void: keval_alerts.append_array(list))
	keval.poll()
	await _done(keval, "poll")
	await _settle(keval)
	if keval_alerts.size() != 1 or not str(keval_alerts[0].get("body", "")).contains("@alex"):
		_fail("Keval should be told Alex gave him a task (%s)" % str(keval_alerts))
	var water := _planner_item(planner, "Water the plants (from @alex)")
	var milk_item := _planner_item(planner, "Buy milk")
	if water.is_empty() or water["time"] != "19:00" or water["date"] != "2026-12-18" or milk_item.is_empty() or milk_item["time"] != "18:30":
		_fail("Timed Synvy tasks should be planner items at their local time (%s)" % str(planner.items))
	if not _planner_item(planner, "Fix the bike").is_empty() or planner.items.size() != 2:
		_fail("Tasks given to others (or with no time) stay out of the planner (%s)" % str(planner.items))
	SynvyPlannerLink.sync(keval, planner)
	if planner.items.size() != 2:
		_fail("Syncing again shouldn't add duplicates")

	# Ticking it off in the planner finishes it in Synvy, and it leaves the planner.
	planner.set_done(int(milk_item["id"]), true)
	await _settle(keval)
	await _settle(keval)
	if not SynvyClient.is_completed(_find(keval.tasks, "Buy milk")) or not _planner_item(planner, "Buy milk").is_empty():
		_fail("Ticking 'Buy milk' in the planner should finish it in Synvy and take it out (%s)" % str(planner.items))
	if keval.filtered("done").size() != 1 or keval.filtered("today").size() != 1:
		_fail("Done should hold 'Buy milk', today 'Water the plants' (%d / %d)" % [keval.filtered("done").size(), keval.filtered("today").size()])

	# Done in Synvy (here or on the phone): the planner item goes.
	keval.set_done(str(water["synvy_id"]), true)
	await _done(keval, "done")
	await _settle(keval)
	if not _planner_item(planner, "Water the plants (from @alex)").is_empty():
		_fail("Finishing a task in Synvy should take it out of the planner")

	# Delete, unfriend, and a dead token.
	keval.delete_task(str(_find(keval.tasks, "Fix the bike")["id"]))
	await _done(keval, "delete")
	await _settle(keval)
	if not _find(keval.tasks, "Fix the bike").is_empty():
		_fail("Deleting should remove the task")
	keval.remove_friend(str(keval.friends[0]["id"]))
	await _done(keval, "remove_friend")
	await _settle(keval)
	if not keval.friends.is_empty():
		_fail("Removing a friend should empty the list")
	keval.token = "expired"
	keval.refresh_tasks()
	var expired: Array = await _done(keval, "tasks")
	if expired[0] or keval.signed_in() or not str(expired[1]).contains("ran out"):
		_fail("A token the server refuses should sign you out and say so (%s)" % str(expired))

	if _failures.is_empty():
		print("SYNVY TEST PASSED")
		quit(0)
	else:
		for failure in _failures:
			printerr("FAIL: " + failure)
		quit(1)


func _client(session: String, now_utc: float) -> SynvyClient:
	var client := SynvyClient.new()
	client.base_url = _base
	client.session_path = session
	client.auto_poll = false
	client.tz_bias_minutes = IST
	client.clock = func() -> float: return now_utc
	root.add_child(client)
	return client


## Waits for one call to finish: [ok, message].
func _done(client: SynvyClient, action: String) -> Array:
	while true:
		var result: Array = await client.finished
		if result[0] == action:
			return [result[1], result[2]]
	return []


## Waits until nothing is in flight (follow-up refreshes included).
func _settle(client: SynvyClient) -> void:
	for k in 3:
		await process_frame
	while client.is_busy():
		await process_frame
	for k in 3:
		await process_frame


func _find(tasks: Array, title: String) -> Dictionary:
	for task: Dictionary in tasks:
		if task.get("title") == title:
			return task
	return {}


func _planner_item(planner: Planner, text: String) -> Dictionary:
	for item: Dictionary in planner.items:
		if item["text"] == text:
			return item
	return {}


func _saved_token(path: String) -> String:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return ""
	return str(cfg.get_value("auth", "token", ""))


func _fail(message: String) -> void:
	_failures.append(message)
	printerr("FAIL: " + message)
