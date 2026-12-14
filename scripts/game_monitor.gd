class_name GameMonitor
extends Node
## Watches which library games are running, however they were started.
##
## Every few seconds it lists the computer's processes on a background thread
## (PowerShell Get-Process: id, name, path) and matches them against the
## library. A game counts as running when a process has the same name as its
## .exe, or runs from inside the game's own folder: that catches games whose
## .exe is only a small starter for the real one (Game.exe starting
## Binaries/Win64/Game-Shipping.exe).
##
## close() asks a game to close the normal way (taskkill without /F, which
## sends the game's windows a close message, like clicking X), so the game
## can save. It never force-kills.
##
## lister and closer can be swapped for tests.

signal running_changed

const POLL_SECONDS := 8.0  # light on the CPU; launches and close requests check sooner
## Folders too general to mean "this game's folder" (C:/Games, Program Files...).
const GENERIC_FOLDERS := [
	"games", "program files", "program files (x86)", "programs", "steamapps", "common",
	"windows", "system32", "users", "desktop", "downloads", "documents", "appdata", "local", "roaming",
]

## exe path (as in the library) -> Array of process ids
var running := {}
## exe path -> unix time it was first seen running
var started_at := {}
## Callable() -> Array of {"pid": int, "name": String, "path": String}
var lister: Callable
## Callable(pids: Array) -> String: "" when the close request went out, else an error
var closer: Callable
## Polls on its own (in _process) when true. Tests poll by hand.
var auto_poll := true

var _games: Array[String] = []
var _thread: Thread
var _timer := 0.0


func _init() -> void:
	lister = list_processes
	closer = request_close


func _exit_tree() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null


func set_games(exe_paths: Array) -> void:
	_games.clear()
	for exe in exe_paths:
		_games.append(str(exe))
	# Forget games that left the library.
	for exe in running.keys():
		if not _games.has(exe):
			running.erase(exe)
			started_at.erase(exe)


func is_running(exe_path: String) -> bool:
	return running.has(exe_path)


## The game that started most recently, or "" when none is running.
func current() -> String:
	var newest := ""
	for exe in running:
		if newest.is_empty() or float(started_at[exe]) > float(started_at[newest]):
			newest = exe
	return newest


func seconds_running(exe_path: String) -> int:
	if not started_at.has(exe_path):
		return 0
	return int(Time.get_unix_time_from_system() - float(started_at[exe_path]))


## Asks the game to close. Returns "" if the request went out, else a message.
func close(exe_path: String) -> String:
	var pids: Array = running.get(exe_path, [])
	if pids.is_empty():
		return "%s isn't running." % exe_path.get_file().get_basename()
	return closer.call(pids)


func _process(delta: float) -> void:
	if not auto_poll:
		return
	if _thread != null and not _thread.is_alive():
		var processes: Array = _thread.wait_to_finish()
		_thread = null
		apply(processes)
	_timer -= delta
	if _timer <= 0.0 and _thread == null and not _games.is_empty():
		_timer = POLL_SECONDS
		_thread = Thread.new()
		_thread.start(lister)


## Checks again within a second (after a launch or a close request).
func poll_soon() -> void:
	_timer = minf(_timer, 1.0)


## Checks right away, on this thread (tests).
func poll_now() -> void:
	apply(lister.call())


func apply(processes: Array) -> void:
	var own_pid := OS.get_process_id()
	var now_running := {}
	for exe in _games:
		var pids := matching_pids(exe, processes, own_pid)
		if not pids.is_empty():
			now_running[exe] = pids
	var changed := now_running.keys().size() != running.keys().size()
	for exe in now_running:
		if not running.has(exe):
			changed = true
			started_at[exe] = Time.get_unix_time_from_system()
	for exe in running:
		if not now_running.has(exe):
			started_at.erase(exe)
	running = now_running
	if changed:
		running_changed.emit()


## The ids of processes that belong to the game at exe_path.
static func matching_pids(exe_path: String, processes: Array, own_pid := -1) -> Array:
	var exe := _clean(exe_path)
	var exe_name := exe.get_file().get_basename()
	var folder := exe.get_base_dir()
	var check_folder := is_specific_folder(folder)
	var pids := []
	for process in processes:
		var pid := int(process.get("pid", -1))
		if pid == own_pid:
			continue
		var process_name := str(process.get("name", "")).to_lower()
		var path := _clean(str(process.get("path", "")))
		if process_name == exe_name or path == exe or (check_folder and path.begins_with(folder + "/")):
			pids.append(pid)
	return pids


## True for a folder that is clearly one game's own (C:/Games/Hollow Knight),
## false for drive roots and shared folders (C:/Games, Program Files).
static func is_specific_folder(folder: String) -> bool:
	var parts := _clean(folder).split("/", false)
	if parts.size() < 3:  # "c:", "games", "<game>" at the least
		return false
	return not GENERIC_FOLDERS.has(parts[parts.size() - 1])


static func _clean(path: String) -> String:
	return path.strip_edges().replace("\\", "/").to_lower().trim_suffix("/")


# ---------------------------------------------------------------- Windows

## Runs on the background thread. Lists every process: "id|name|path" lines.
static func list_processes() -> Array:
	if OS.get_name() != "Windows":
		return []
	var script := "Get-Process | ForEach-Object { '{0}|{1}|{2}' -f $_.Id, $_.ProcessName, $_.Path }"
	var output := []
	var code := OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", script], output)
	if code != 0 or output.is_empty():
		return []
	return parse_process_list(str(output[0]))


static func parse_process_list(text: String) -> Array:
	var processes := []
	for line in text.split("\n", false):
		var parts := line.strip_edges().split("|")
		if parts.size() < 2 or not parts[0].is_valid_int():
			continue
		processes.append({"pid": int(parts[0]), "name": parts[1], "path": parts[2] if parts.size() > 2 else ""})
	return processes


## Normal close: taskkill without /F sends the game's windows WM_CLOSE.
static func request_close(pids: Array) -> String:
	if OS.get_name() != "Windows":
		return "Closing games only works on Windows."
	var args := PackedStringArray()
	for pid in pids:
		args.append_array(["/PID", str(pid)])
	args.append("/T")
	var output := []
	var code := OS.execute("taskkill.exe", args, output, true)
	if code == 0:
		return ""
	var text := str(output[0]) if not output.is_empty() else ""
	if text.to_lower().contains("access is denied"):
		return "Windows won't let the launcher close it (it's running as administrator). Close it from inside the game."
	if text.to_lower().contains("forcefully"):
		return "It has no window to close. Close it from inside the game or with Task Manager."
	return "Couldn't ask it to close: %s" % text.strip_edges()
