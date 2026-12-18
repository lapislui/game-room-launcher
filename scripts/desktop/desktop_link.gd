class_name DesktopLink
extends Node
## Ties the launcher into Windows:
##
## - One copy at a time: the running copy writes a heartbeat file every couple
##   of seconds. Opening the game again while it sits in the tray just tells
##   that copy to show itself, then quits.
## - gameroom: links: a notification's buttons (Snooze, Dismiss) and clicking a
##   notification open gameroom:... links. Windows hands those to a tiny
##   VBScript that appends the link to commands.txt (silently, no new game
##   window); the running copy reads that file each second and acts on it.
## - The registry (all under HKEY_CURRENT_USER, no admin needed): the gameroom:
##   link handler, the "Game Room" app identity notifications show as, and the
##   "start with Windows" entry, which opens the game quietly in the tray.
## - Hiding the window off the taskbar: Godot can only minimise its main window,
##   so after minimising it a Windows ShowWindow call hides it, and showing it
##   again undoes that.
##
## Everything that touches Windows goes through run_script, so tests swap it.

signal command(text: String)

const HEARTBEAT_SECONDS := 2.0
const ALIVE_SECONDS := 6.0  # a heartbeat older than this means the copy is gone
const RUN_KEY := "HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\Run"
const RUN_VALUE := "GameRoomLauncher"

## Folder for the heartbeat, commands file and link handler (tests use their own).
var folder := "user://"
## Callable(script: String) runs PowerShell (hidden, not waited for).
var run_script: Callable = func(script: String) -> void: Notifier.run_hidden(script)
## Callable(script: String) runs PowerShell and waits (for showing the window).
var run_script_wait: Callable = func(script: String) -> void:
	if OS.get_name() == "Windows":
		OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden",
			"-ExecutionPolicy", "Bypass", "-EncodedCommand", Notifier.encode(script)], [], false)
var _beat := 0.0
var _poll := 0.0


func _init(data_folder := "user://") -> void:
	name = "DesktopLink"
	folder = data_folder
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps going while the game is paused in the tray


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	write_heartbeat()


func _process(delta: float) -> void:
	_beat -= delta
	if _beat <= 0.0:
		_beat = HEARTBEAT_SECONDS
		write_heartbeat()
	_poll -= delta
	if _poll <= 0.0:
		_poll = 1.0
		read_commands()


func _exit_tree() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(heartbeat_path()))


func heartbeat_path() -> String:
	return folder.path_join("instance.json")


func commands_path() -> String:
	return folder.path_join("commands.txt")


func write_heartbeat() -> void:
	var file := FileAccess.open(heartbeat_path(), FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"pid": OS.get_process_id(), "beat": Time.get_unix_time_from_system()}))


## Is another copy of the launcher running right now?
func other_copy_running() -> bool:
	if not FileAccess.file_exists(heartbeat_path()):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(heartbeat_path()))
	if not data is Dictionary:
		return false
	return int(data.get("pid", -1)) != OS.get_process_id() \
		and Time.get_unix_time_from_system() - float(data.get("beat", 0.0)) < ALIVE_SECONDS


## Leave a command for the running copy (what the link handler does too).
func send(text: String) -> void:
	var path := commands_path()
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file:
		file.seek_end()
		file.store_line(text)


## Act on (and clear) any commands that came in.
func read_commands() -> void:
	var path := commands_path()
	if not FileAccess.file_exists(path):
		return
	var text := FileAccess.get_file_as_string(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for line in text.split("\n", false):
		var clean := line.strip_edges().trim_suffix("/")
		if not clean.is_empty():
			command.emit(clean)


## "gameroom:snooze?id=3" -> ["snooze", 3]; "gameroom:open" -> ["open", -1]
static func parse(text: String) -> Array:
	var rest := text.trim_prefix("gameroom:").trim_prefix("//")
	var what := rest.get_slice("?", 0)
	var id := -1
	if rest.contains("id="):
		var value := rest.get_slice("id=", 1).get_slice("&", 0)
		if value.is_valid_int():
			id = int(value)
	return [what, id]


# ---------------------------------------------------------------- Windows setup

## Writes the link handler and registers the gameroom: links and the app
## identity. Cheap and safe to repeat, so it's done at every start (the game
## may have moved).
func register(icon_png: String) -> void:
	var handler := folder.path_join("gameroom_link.vbs")
	var file := FileAccess.open(handler, FileAccess.WRITE)
	if file:
		file.store_string(link_handler_vbs())
		file.close()
	run_script.call(register_script(ProjectSettings.globalize_path(handler), icon_png))


static func link_handler_vbs() -> String:
	return ("' Opened by Windows for gameroom: links (notification buttons).\r\n"
		+ "' Leaves the link for the running Game Room Launcher to pick up.\r\n"
		+ "Set fso = CreateObject(\"Scripting.FileSystemObject\")\r\n"
		+ "Set f = fso.OpenTextFile(fso.GetParentFolderName(WScript.ScriptFullName) & \"\\commands.txt\", 8, True)\r\n"
		+ "If WScript.Arguments.Count > 0 Then f.WriteLine WScript.Arguments(0)\r\n"
		+ "f.Close\r\n")


static func register_script(handler_path: String, icon_png: String) -> String:
	var command_line := 'wscript.exe "%s" "%%1"' % handler_path.replace("/", "\\")
	return ("$k = 'HKCU:\\Software\\Classes\\gameroom'\n"
		+ "New-Item -Path ($k + '\\shell\\open\\command') -Force | Out-Null\n"
		+ "Set-ItemProperty -Path $k -Name '(default)' -Value 'URL:Game Room'\n"
		+ "Set-ItemProperty -Path $k -Name 'URL Protocol' -Value ''\n"
		+ "Set-ItemProperty -Path ($k + '\\shell\\open\\command') -Name '(default)' -Value '%s'\n" % _quote(command_line)
		+ "$a = 'HKCU:\\Software\\Classes\\AppUserModelId\\%s'\n" % Notifier.APP_ID
		+ "New-Item -Path $a -Force | Out-Null\n"
		+ "Set-ItemProperty -Path $a -Name 'DisplayName' -Value 'Game Room'\n"
		+ "Set-ItemProperty -Path $a -Name 'IconUri' -Value '%s'\n" % _quote(icon_png.replace("/", "\\")))


## Start with Windows (quietly, in the tray) or not.
func set_autostart(on: bool, exe_path: String) -> void:
	run_script.call(autostart_script(on, exe_path))


static func autostart_script(on: bool, exe_path: String) -> String:
	if on:
		return "Set-ItemProperty -Path '%s' -Name '%s' -Value '%s'\n" % [RUN_KEY, RUN_VALUE, _quote('"%s" -- --tray' % exe_path.replace("/", "\\"))]
	return "Remove-ItemProperty -Path '%s' -Name '%s' -ErrorAction SilentlyContinue\n" % [RUN_KEY, RUN_VALUE]


## Take the (already minimised) window off the taskbar, or bring it back.
func set_window_hidden(hidden: bool) -> void:
	var handle := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)
	if handle == 0:
		return
	var script := show_window_script(handle, 0 if hidden else 9)  # SW_HIDE / SW_RESTORE
	if hidden:
		run_script.call(script)
	else:
		run_script_wait.call(script)  # visible again before Godot restores it


static func show_window_script(handle: int, how: int) -> String:
	return ("Add-Type -Namespace GameRoom -Name Win -MemberDefinition '[DllImport(\"user32.dll\")] public static extern bool ShowWindow(System.IntPtr h, int c);'\n"
		+ "[void][GameRoom.Win]::ShowWindow([System.IntPtr]%d, %d)\n" % [handle, how])


static func _quote(text: String) -> String:
	return text.replace("'", "''")
