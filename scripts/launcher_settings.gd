class_name LauncherSettings
extends RefCounted
## Launcher settings saved as JSON next to games.json:
##   scan_folders  folders the scanner looks through (each subfolder = one game)
##   ignored_exes  games you unticked or removed, so scans stop suggesting them
##   steamgriddb_api_key  for cover art; the SGDB_API_KEY environment variable works too
## This file lives in Godot's user folder, outside the project, so the key never
## ends up in the repository.

const DEFAULT_PATH := "user://settings.json"

var path: String
var scan_folders: Array[String] = []
var ignored_exes: Array[String] = []
var steamgriddb_api_key := ""

# Esc menu options
var mouse_sensitivity := 1.0  # multiplier
var fov := 75.0
var volume := 0.8  # 0..1
var invert_y := false
var show_hints := true
var head_bob := true
var music_volume := 0.5  # 0..1, on top of the main volume
var third_person := false
## "battery" (lightest, the default), "balanced" or "high"
var graphics := "battery"
## Closing the window: "ask", "tray" (keep running, reminders keep coming) or "quit".
var close_action := "ask"
## Windows notifications for reminders, alarms and games starting or closing.
var notifications := true
## Start quietly in the tray when Windows starts.
var start_with_windows := true
## Where Synvy (the task app) lives. The sign-in token is kept separately
## (user://synvy_session.cfg), never here.
var synvy_url := "https://synvy.vercel.app"
var last_error := ""

const GRAPHICS_MODES := ["battery", "balanced", "high"]
const CLOSE_ACTIONS := ["ask", "tray", "quit"]


func _init(file_path: String = DEFAULT_PATH) -> void:
	path = file_path


func load_settings() -> bool:
	scan_folders.clear()
	ignored_exes.clear()
	steamgriddb_api_key = ""
	mouse_sensitivity = 1.0
	fov = 75.0
	volume = 0.8
	invert_y = false
	show_hints = true
	head_bob = true
	music_volume = 0.5
	third_person = false
	graphics = "battery"
	close_action = "ask"
	notifications = true
	start_with_windows = true
	synvy_url = "https://synvy.vercel.app"
	last_error = ""
	if not FileAccess.file_exists(path):
		return true

	var json := JSON.new()
	var data: Variant = null
	if json.parse(FileAccess.get_file_as_string(path)) == OK:
		data = json.data
	if not data is Dictionary:
		last_error = "settings.json is broken, starting with default settings"
		return false

	for folder: Variant in data.get("scan_folders", []):
		scan_folders.append(str(folder))
	for exe: Variant in data.get("ignored_exes", []):
		ignored_exes.append(str(exe))
	steamgriddb_api_key = str(data.get("steamgriddb_api_key", ""))
	mouse_sensitivity = clampf(float(data.get("mouse_sensitivity", 1.0)), 0.2, 4.0)
	fov = clampf(float(data.get("fov", 75.0)), 50.0, 110.0)
	volume = clampf(float(data.get("volume", 0.8)), 0.0, 1.0)
	invert_y = bool(data.get("invert_y", false))
	show_hints = bool(data.get("show_hints", true))
	head_bob = bool(data.get("head_bob", true))
	music_volume = clampf(float(data.get("music_volume", 0.5)), 0.0, 1.0)
	third_person = bool(data.get("third_person", false))
	graphics = str(data.get("graphics", "battery"))
	if not GRAPHICS_MODES.has(graphics):
		graphics = "battery"
	close_action = str(data.get("close_action", "ask"))
	if not CLOSE_ACTIONS.has(close_action):
		close_action = "ask"
	notifications = bool(data.get("notifications", true))
	start_with_windows = bool(data.get("start_with_windows", true))
	synvy_url = str(data.get("synvy_url", "https://synvy.vercel.app"))
	return true


func save_settings() -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		last_error = "Could not write %s (error %d)" % [path, FileAccess.get_open_error()]
		return false
	var data := {
		"scan_folders": scan_folders,
		"ignored_exes": ignored_exes,
		"steamgriddb_api_key": steamgriddb_api_key,
		"mouse_sensitivity": mouse_sensitivity,
		"fov": fov,
		"volume": volume,
		"invert_y": invert_y,
		"show_hints": show_hints,
		"head_bob": head_bob,
		"music_volume": music_volume,
		"third_person": third_person,
		"graphics": graphics,
		"close_action": close_action,
		"notifications": notifications,
		"start_with_windows": start_with_windows,
		"synvy_url": synvy_url,
	}
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true


func add_folder(folder: String) -> bool:
	var key := GameLibrary.normalize_path(folder)
	for existing in scan_folders:
		if GameLibrary.normalize_path(existing) == key:
			last_error = "That folder is already in the list"
			return false
	scan_folders.append(folder)
	return save_settings()


func remove_folder(folder: String) -> bool:
	var key := GameLibrary.normalize_path(folder)
	for i in range(scan_folders.size() - 1, -1, -1):
		if GameLibrary.normalize_path(scan_folders[i]) == key:
			scan_folders.remove_at(i)
	return save_settings()


func is_ignored(exe_path: String) -> bool:
	var key := GameLibrary.normalize_path(exe_path)
	for exe in ignored_exes:
		if GameLibrary.normalize_path(exe) == key:
			return true
	return false


func ignore(exe_paths: Array[String]) -> bool:
	for exe in exe_paths:
		if not is_ignored(exe):
			ignored_exes.append(exe)
	return save_settings()


## The key from settings.json, or the SGDB_API_KEY environment variable.
func get_api_key() -> String:
	if not steamgriddb_api_key.strip_edges().is_empty():
		return steamgriddb_api_key.strip_edges()
	return OS.get_environment("SGDB_API_KEY").strip_edges()


func set_api_key(key: String) -> bool:
	steamgriddb_api_key = key.strip_edges()
	return save_settings()


func clear_ignored() -> bool:
	ignored_exes.clear()
	return save_settings()
