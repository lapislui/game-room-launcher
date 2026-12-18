class_name SynvyPlannerLink
extends RefCounted
## Keeps your planner in step with Synvy: every open task of yours with a due
## time (today or later) becomes a one-off planner item, so the heads-up, the
## alarm banner, Windows notifications and the townspeople bringing it to you
## all work for Synvy tasks too. Tasks you gave to someone else stay out:
## they're theirs to do.
##
## The planner item carries the task's id (synvy_id). Ticking it off in the
## planner marks the task done in Synvy; finishing or deleting the task in
## Synvy (here, on the web or on your phone) takes the planner item away.


## After the task list changes: add, update and remove planner items.
static func sync(client: SynvyClient, planner: Planner) -> void:
	push_done(client, planner)
	var today := _local_date(client.now_local())
	var wanted: Dictionary = {}
	if client.signed_in():
		for task: Dictionary in client.tasks:
			var due := client.due_local(task)
			if due > 0 and not SynvyClient.is_completed(task) and client.is_mine_to_do(task) and _local_date(due) >= today:
				wanted[str(task["id"])] = task
	var changed := false
	for item: Dictionary in planner.items.duplicate():
		var id := str(item.get("synvy_id", ""))
		if id.is_empty():
			continue
		if not wanted.has(id):
			planner.items.erase(item)
			changed = true
			continue
		var task: Dictionary = wanted[id]
		wanted.erase(id)
		var text := planner_text(client, task)
		var due := client.due_local(task)
		var time_text := _local_time(due)
		var date := _local_date(due)
		if item["text"] != text or item["time"] != time_text or item["date"] != date:
			if item["time"] != time_text or item["date"] != date:
				for key: String in ["warned_on", "fired_on", "sent_on", "snooze"]:
					item[key] = ""
			item["text"] = text
			item["time"] = time_text
			item["date"] = date
			changed = true
	for id: String in wanted:
		var task: Dictionary = wanted[id]
		var due := client.due_local(task)
		var item := planner.add(planner_text(client, task), _local_time(due), "once", false, "")
		item["synvy_id"] = id
		item["date"] = _local_date(due)
		changed = true
	if changed:
		planner.save()
		planner.changed.emit()


## Planner items ticked off here: tell Synvy (once each).
static func push_done(client: SynvyClient, planner: Planner) -> void:
	if not client.signed_in():
		return
	for item: Dictionary in planner.items:
		var id := str(item.get("synvy_id", ""))
		if id.is_empty() or not planner.is_done(item) or bool(item.get("synvy_pushed", false)):
			continue
		var task := client.find_task(id)
		if not task.is_empty() and not SynvyClient.is_completed(task):
			item["synvy_pushed"] = true
			client.set_done(id, true)


static func planner_text(client: SynvyClient, task: Dictionary) -> String:
	var text := str(task.get("title", "Task"))
	var tag := client.badge(task)
	if tag.begins_with("From "):
		text += " (from %s)" % tag.trim_prefix("From ")
	return text


static func _local_date(local_unix: int) -> String:
	return Time.get_date_string_from_unix_time(local_unix)


static func _local_time(local_unix: int) -> String:
	return Time.get_time_string_from_unix_time(local_unix).substr(0, 5)
