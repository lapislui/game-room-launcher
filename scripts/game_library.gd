class_name GameLibrary
extends RefCounted
## The list of games in the room, saved as JSON.
## Each entry is {"name": String, "exe": String} plus "last_played" (Unix time)
## once it has been launched from the room.
## Lives in Godot's user folder: %APPDATA%\Godot\app_userdata\Game Room Launcher\games.json

const DEFAULT_PATH := "user://games.json"

# Folder names that say nothing about the game, skipped when guessing a name.
const GENERIC_FOLDERS: Array[String] = [
	"bin", "binaries", "win64", "win32", "x64", "x86", "game", "release", "build", "shipping", "engine",
]

var path: String
var games: Array[Dictionary] = []
var last_error := ""


func _init(file_path: String = DEFAULT_PATH) -> void:
	path = file_path


func load_games() -> bool:
	games.clear()
	last_error = ""
	if not FileAccess.file_exists(path):
		return true  # first run: empty room

	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		var err := FileAccess.get_open_error()
		if err != OK:
			last_error = "Could not read %s (error %d)" % [path, err]
			return false
		return true

	var json := JSON.new()
	var data: Variant = json.data if json.parse(text) == OK else null
	if not data is Array:
		last_error = "games.json is broken, expected a list of games"
		return false

	for entry: Variant in data:
		if entry is Dictionary and entry.has("name") and entry.has("exe"):
			var game := {"name": str(entry["name"]), "exe": str(entry["exe"])}
			if entry.has("last_played"):
				game["last_played"] = float(entry["last_played"])
			games.append(game)
	return true


func save_games() -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		last_error = "Could not write %s (error %d)" % [path, FileAccess.get_open_error()]
		return false
	file.store_string(JSON.stringify(games, "\t"))
	file.close()
	return true


func has_exe(exe_path: String) -> bool:
	var key := normalize_path(exe_path)
	for game in games:
		if normalize_path(game["exe"]) == key:
			return true
	return false


func add_game(game_name: String, exe_path: String) -> bool:
	last_error = ""
	var clean_name := game_name.strip_edges()
	if clean_name.is_empty():
		last_error = "Game name can't be empty"
		return false
	if has_exe(exe_path):
		last_error = "That game is already in the room"
		return false
	games.append({"name": clean_name, "exe": exe_path})
	return save_games()


## Remembers that a game was just launched, for the "recently played" ledges.
func mark_played(exe_path: String, when := -1.0) -> bool:
	var key := normalize_path(exe_path)
	for game in games:
		if normalize_path(game["exe"]) == key:
			game["last_played"] = Time.get_unix_time_from_system() if when < 0.0 else when
			return save_games()
	return false


## Indices into `games`: most recently played first, then never-played games
## in the order they were added.
func recent_order() -> Array[int]:
	var order: Array[int] = []
	for i in games.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		var played_a := float(games[a].get("last_played", 0.0))
		var played_b := float(games[b].get("last_played", 0.0))
		if played_a != played_b:
			return played_a > played_b
		return a < b
	)
	return order


func remove_game(exe_path: String) -> bool:
	last_error = ""
	var key := normalize_path(exe_path)
	for i in range(games.size() - 1, -1, -1):
		if normalize_path(games[i]["exe"]) == key:
			games.remove_at(i)
	return save_games()


## Best guess at a game's name from its exe path:
## C:/Games/Hollow Knight/x64/hollow_knight.exe -> "Hollow Knight"
static func suggest_name(exe_path: String) -> String:
	var dir := exe_path.replace("\\", "/").get_base_dir()
	for i in 4:
		var folder := dir.get_file()
		if folder.is_empty():
			break
		if not GENERIC_FOLDERS.has(folder.to_lower()):
			return folder
		dir = dir.get_base_dir()
	return exe_path.get_file().get_basename()


## Comparable form of a Windows path: forward slashes, no "..", lowercase.
static func normalize_path(file_path: String) -> String:
	return file_path.replace("\\", "/").simplify_path().to_lower()
