class_name GameScanner
extends RefCounted
## Finds installed games in two places:
##   1. Scan folders: every subfolder of a folder like D:/Games is treated as one game.
##   2. The Windows "installed programs" list in the registry (Uninstall keys).
## For each game it picks the most likely main .exe. Static functions only,
## so it can run on a background thread.
## Every result: {"name": String, "exe": String, "source": "folder"|"registry", "suggested": bool}

const MAX_DEPTH := 3  # how deep inside a game folder to look for its exe
const MAX_CANDIDATES := 300  # stop collecting exes after this many per game

# Folders inside a game that never hold the game's own exe.
const SKIP_DIRS: Array[String] = [
	"_commonredist", "redist", "redistributables", "directx", "vcredist", "__installer",
	"installer", "support", "dotnet", "prereqs", "engine", "monobleedingedge",
	"crashreport", "crashreporter", "logs", "saves", "screenshots",
]

# Exe names (lowercase, partial match) that are never the game itself.
const BLOCKED_EXE_PARTS: Array[String] = [
	"unins", "setup", "install", "crash", "report", "redist", "vc_redist", "dxsetup",
	"dxwebsetup", "prereq", "update", "dotnet", "helper", "uploader", "cleanup",
	"easyanticheat", "battleye", "be_service", "notification", "touchup", "activation",
]

# Installed-program names (lowercase, partial match) that are not games.
const BLOCKED_PROGRAM_PARTS: Array[String] = [
	"redistributable", "runtime", "driver", "sdk", "update for", "visual c++", ".net",
	"directx", "microsoft edge", "webview", "vulkan", "physx", "chipset", "bios",
	"firmware", "service pack", "hotfix", "language pack",
]

# PowerShell reads all three Uninstall locations and returns compact JSON.
# No double quotes inside, so Godot can pass it as one quoted argument.
const REGISTRY_SCRIPT := (
	"[Console]::OutputEncoding = [System.Text.Encoding]::UTF8; "
	+ "$paths = 'HKLM:\\Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\*',"
	+ "'HKLM:\\Software\\WOW6432Node\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\*',"
	+ "'HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\*'; "
	+ "Get-ItemProperty -Path $paths -ErrorAction SilentlyContinue | "
	+ "Where-Object { $_.DisplayName -and -not $_.SystemComponent } | "
	+ "Select-Object DisplayName, InstallLocation, DisplayIcon, Publisher | "
	+ "ConvertTo-Json -Compress"
)


## Full scan. Results are de-duplicated by exe; registry names win (they are
## usually the nicer "Hollow Knight" style), folder hits stay suggested.
static func scan(folders: Array[String], include_registry: bool) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for folder in folders:
		found.append_array(scan_folder(folder))
	if include_registry:
		found.append_array(parse_registry_json(read_registry_json()))

	var by_exe := {}
	var order: Array[String] = []
	for entry in found:
		var key := GameLibrary.normalize_path(entry["exe"])
		if not by_exe.has(key):
			by_exe[key] = entry
			order.append(key)
			continue
		var existing: Dictionary = by_exe[key]
		if entry["source"] == "registry":
			existing["name"] = entry["name"]
		existing["suggested"] = existing["suggested"] or entry["suggested"]

	var results: Array[Dictionary] = []
	for key in order:
		results.append(by_exe[key])
	results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["suggested"] != b["suggested"]:
			return a["suggested"]
		return String(a["name"]).naturalnocasecmp_to(b["name"]) < 0
	)
	return results


## Each subfolder of `root` is one game. If `root` itself has an exe in it,
## it is treated as a single game folder too.
static func scan_folder(root: String) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var dir := DirAccess.open(root)
	if dir == null:
		return results

	for file in dir.get_files():
		if file.get_extension().to_lower() == "exe" and not is_blocked_exe(file):
			var root_exe := find_main_exe(root, root.get_file())
			if not root_exe.is_empty():
				results.append(_entry(clean_name(root.get_file()), root_exe, "folder", true))
			break

	for sub in dir.get_directories():
		if SKIP_DIRS.has(sub.to_lower()):
			continue
		var exe := find_main_exe(root.path_join(sub), sub)
		if not exe.is_empty():
			results.append(_entry(clean_name(sub), exe, "folder", true))
	return results


## Picks the exe most likely to be the game: name close to the folder name,
## shallow in the folder tree, and big. "" if nothing usable was found.
static func find_main_exe(game_dir: String, game_name: String) -> String:
	var candidates: Array[Dictionary] = []
	_collect_exes(game_dir, 0, candidates)
	var target := simplify(game_name)
	var best := ""
	var best_score := -INF
	for c in candidates:
		var score := _score(c, target)
		if score > best_score:
			best_score = score
			best = c["path"]
	return best


static func read_registry_json() -> String:
	if OS.get_name() != "Windows":
		return ""
	var output: Array = []
	var code := OS.execute(
		"powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", REGISTRY_SCRIPT], output, true
	)
	if code != 0 or output.is_empty():
		return ""
	return str(output[0])


## Turns the PowerShell JSON into scan results. Separate from the PowerShell
## call so it can be tested on any OS.
static func parse_registry_json(text: String) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if text.strip_edges().is_empty():
		return results
	var json := JSON.new()
	if json.parse(text) != OK:
		return results
	var data: Variant = json.data
	if data is Dictionary:  # ConvertTo-Json returns an object, not a list, for one item
		data = [data]
	if not data is Array:
		return results

	for item: Variant in data:
		if not item is Dictionary:
			continue
		var display_name := clean_name(str(item.get("DisplayName", "")))
		if display_name.is_empty() or _is_blocked_program(display_name):
			continue
		var exe := _exe_from_registry(item, display_name)
		if exe.is_empty():
			continue
		var lowered := exe.to_lower()
		var suggested := lowered.contains("game") or lowered.contains("steamapps")
		results.append(_entry(display_name, exe, "registry", suggested))
	return results


## "Tool [FitGirl Repack] (v1.2)™" -> "Tool"
static func clean_name(raw: String) -> String:
	var text := raw.replace("™", "").replace("®", "").replace("©", "")
	var brackets := RegEx.create_from_string("\\[[^\\]]*\\]|\\([^)]*\\)")
	var cleaned := brackets.sub(text, "", true)
	var spaces := RegEx.create_from_string("\\s+")
	cleaned = spaces.sub(cleaned, " ", true).strip_edges()
	return cleaned if not cleaned.is_empty() else raw.strip_edges()


## Lowercase letters and digits only: "Hollow_Knight" -> "hollowknight"
static func simplify(text: String) -> String:
	var out := ""
	for ch in text.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
	return out


static func is_blocked_exe(file_name: String) -> bool:
	var lowered := file_name.to_lower()
	for part in BLOCKED_EXE_PARTS:
		if lowered.contains(part):
			return true
	return false


static func _is_blocked_program(display_name: String) -> bool:
	var lowered := display_name.to_lower()
	for part in BLOCKED_PROGRAM_PARTS:
		if lowered.contains(part):
			return true
	return false


static func _exe_from_registry(item: Dictionary, display_name: String) -> String:
	# DisplayIcon is often the game's exe: "C:\Games\X\x.exe,0" or with quotes.
	var icon := str(item.get("DisplayIcon", "")).replace("\"", "").strip_edges()
	var comma := icon.rfind(",")
	if comma != -1 and icon.substr(comma + 1).strip_edges().is_valid_int():
		icon = icon.substr(0, comma)
	icon = icon.replace("\\", "/")
	if icon.to_lower().ends_with(".exe") and not is_blocked_exe(icon.get_file()) and FileAccess.file_exists(icon):
		return icon

	var location := str(item.get("InstallLocation", "")).replace("\"", "").strip_edges().replace("\\", "/")
	if not location.is_empty() and DirAccess.dir_exists_absolute(location):
		return find_main_exe(location, display_name)
	return ""


static func _collect_exes(dir_path: String, depth: int, out: Array[Dictionary]) -> void:
	if depth > MAX_DEPTH or out.size() >= MAX_CANDIDATES:
		return
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for file in dir.get_files():
		if file.get_extension().to_lower() != "exe" or is_blocked_exe(file):
			continue
		var full := dir_path.path_join(file)
		out.append({"path": full, "depth": depth, "size": _file_size(full)})
	for sub in dir.get_directories():
		if not SKIP_DIRS.has(sub.to_lower()):
			_collect_exes(dir_path.path_join(sub), depth + 1, out)


static func _score(candidate: Dictionary, target: String) -> float:
	var exe_name := simplify(String(candidate["path"]).get_file().get_basename())
	var score := 0.0
	if not target.is_empty() and not exe_name.is_empty():
		if exe_name == target:
			score += 120.0
		elif exe_name.contains(target) or target.contains(exe_name):
			score += 80.0
		elif exe_name.substr(0, 4) == target.substr(0, 4):
			score += 30.0
	score -= 15.0 * int(candidate["depth"])
	score += minf(float(candidate["size"]) / 1048576.0, 200.0) / 10.0
	if exe_name.ends_with("win64shipping"):
		score -= 25.0  # Unreal: prefer the small launcher exe in the game's root
	return score


static func _file_size(file_path: String) -> int:
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		return 0
	var size := file.get_length()
	file.close()
	return size


static func _entry(game_name: String, exe: String, source: String, suggested: bool) -> Dictionary:
	return {"name": game_name, "exe": exe, "source": source, "suggested": suggested}
