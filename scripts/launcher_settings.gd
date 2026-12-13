class_name LauncherSettings
extends RefCounted
## Launcher settings saved as JSON next to games.json:
##   scan_folders  folders the scanner looks through (each subfolder = one game)
##   ignored_exes  games you unticked or removed, so scans stop suggesting them

const DEFAULT_PATH := "user://settings.json"

var path: String
var scan_folders: Array[String] = []
var ignored_exes: Array[String] = []
var last_error := ""


func _init(file_path: String = DEFAULT_PATH) -> void:
	path = file_path


func load_settings() -> bool:
	scan_folders.clear()
	ignored_exes.clear()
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
	return true


func save_settings() -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		last_error = "Could not write %s (error %d)" % [path, FileAccess.get_open_error()]
		return false
	var data := {"scan_folders": scan_folders, "ignored_exes": ignored_exes}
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


func clear_ignored() -> bool:
	ignored_exes.clear()
	return save_settings()
