class_name CoverArt
extends Node
## Fetches box art (600x900 "grids") from SteamGridDB and caches it on disk,
## so each game is downloaded once. Requests run one at a time in the
## background; art_ready fires as each cover lands.
##
## Flow per game: search by name -> take the best match's id -> ask for a
## static 600x900 grid (any size if there's none) -> download -> save as PNG.
## Games SteamGridDB doesn't know are remembered as "missing" so they aren't
## looked up on every start. Network or key problems are NOT remembered, so
## those games are retried next time.

signal art_ready(exe_path: String, texture: Texture2D)
signal progress(done: int, total: int)
signal batch_finished(found: int, missing: int, failed: int)

const BASE_URL := "https://www.steamgriddb.com/api/v2"
const CACHE_DIR := "user://covers"
const INDEX_FILE := "index.json"
const MAX_WIDTH := 600  # bigger art is scaled down to keep memory low
const GRID_FILTERS := "mimes=image/png,image/jpeg&types=static&nsfw=false"

## Overridable before the node enters the tree (tests point these at a mock server).
var base_url := BASE_URL
var cache_dir := CACHE_DIR
var api_key := ""
var last_error := ""

var _http: HTTPRequest
var _index := {}  # normalized exe -> {"file", "game_id", "name"} or {"missing": true}
var _queue: Array[Dictionary] = []  # {"name", "exe"}
var _busy := false
var _done := 0
var _total := 0
var _found := 0
var _missing := 0
var _failed := 0


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.name = "HTTP"
	_http.timeout = 20.0
	add_child(_http)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(cache_dir))
	_load_index()


func is_busy() -> bool:
	return _busy


func has_key() -> bool:
	return not api_key.strip_edges().is_empty()


## The cached cover for a game, or null if there is none (yet).
func cached_texture(exe_path: String) -> Texture2D:
	var entry: Variant = _index.get(GameLibrary.normalize_path(exe_path))
	if not entry is Dictionary or not entry.has("file"):
		return null
	var image := Image.load_from_file(ProjectSettings.globalize_path(cache_dir.path_join(entry["file"])))
	if image == null or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)


## Queues every game that has never been looked up. Returns how many were queued.
func fetch_missing(games: Array[Dictionary]) -> int:
	if not has_key():
		return 0
	var queued := 0
	for game in games:
		var key := GameLibrary.normalize_path(game["exe"])
		if _index.has(key) or _is_queued(key):
			continue
		_queue.append({"name": game["name"], "exe": game["exe"]})
		queued += 1
	if queued > 0 and not _busy:
		_run_queue()
	return queued


## Forgets what's cached for these games and looks them all up again.
func refetch(games: Array[Dictionary]) -> int:
	for game in games:
		var key := GameLibrary.normalize_path(game["exe"])
		var entry: Variant = _index.get(key)
		if entry is Dictionary and entry.has("file"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(cache_dir.path_join(entry["file"])))
		_index.erase(key)
	_save_index()
	return fetch_missing(games)


func _is_queued(key: String) -> bool:
	for item in _queue:
		if GameLibrary.normalize_path(item["exe"]) == key:
			return true
	return false


func _run_queue() -> void:
	_busy = true
	last_error = ""
	_done = 0
	_found = 0
	_missing = 0
	_failed = 0
	_total = _queue.size()
	while not _queue.is_empty():
		var game: Dictionary = _queue.pop_front()
		var outcome: String = await _fetch_one(game)
		match outcome:
			"found":
				_found += 1
			"missing":
				_missing += 1
			"bad_key":
				_failed += 1 + _queue.size()
				_queue.clear()  # every other request would fail the same way
			_:
				_failed += 1
		_done += 1
		_total = maxi(_total, _done + _queue.size())
		progress.emit(_done, _total)
	_busy = false
	batch_finished.emit(_found, _missing, _failed)


## "found", "missing", "bad_key" or "error".
func _fetch_one(game: Dictionary) -> String:
	var search: Array = await _get_json("/search/autocomplete/" + String(game["name"]).uri_encode())
	if search[0] != "ok":
		return search[0]
	var matches: Array = search[1]
	if matches.is_empty():
		_remember_missing(game["exe"])
		return "missing"
	var game_id := int(matches[0]["id"])

	var grids: Array = await _get_json("/grids/game/%d?dimensions=600x900&%s" % [game_id, GRID_FILTERS])
	if grids[0] == "ok" and grids[1].is_empty():  # no 600x900 art: take any static grid
		grids = await _get_json("/grids/game/%d?%s" % [game_id, GRID_FILTERS])
	if grids[0] != "ok":
		return grids[0]
	if grids[1].is_empty():
		_remember_missing(game["exe"])
		return "missing"

	var image_url := String(grids[1][0]["url"])
	var download: Array = await _request(image_url, false)
	if download[0] != OK or download[1] != 200:
		last_error = "Could not download cover for %s (HTTP %d)" % [game["name"], download[1]]
		return "error"
	var image := _decode(download[2])
	if image == null:
		last_error = "Cover for %s is not a PNG or JPEG" % game["name"]
		return "error"
	if image.get_width() > MAX_WIDTH:
		var height := int(image.get_height() * float(MAX_WIDTH) / image.get_width())
		image.resize(MAX_WIDTH, height, Image.INTERPOLATE_LANCZOS)

	var key := GameLibrary.normalize_path(game["exe"])
	var file_name := key.md5_text() + ".png"
	var err := image.save_png(ProjectSettings.globalize_path(cache_dir.path_join(file_name)))
	if err != OK:
		last_error = "Could not save cover for %s (error %d)" % [game["name"], err]
		return "error"
	_index[key] = {"file": file_name, "game_id": game_id, "name": str(matches[0].get("name", ""))}
	_save_index()
	art_ready.emit(game["exe"], ImageTexture.create_from_image(image))
	return "found"


## ["ok", data_array] or [error_kind, null]. Retries once on rate limiting.
func _get_json(path: String) -> Array:
	for attempt in 2:
		var response: Array = await _request(base_url + path, true)
		var result: int = response[0]
		var code: int = response[1]
		if result != HTTPRequest.RESULT_SUCCESS:
			last_error = "Can't reach SteamGridDB (network error %d)" % result
			return ["error", null]
		if code == 401 or code == 403:
			last_error = "SteamGridDB rejected the API key"
			return ["bad_key", null]
		if code == 429 and attempt == 0:
			await get_tree().create_timer(2.0).timeout
			continue
		if code == 404:
			return ["ok", []]  # SteamGridDB answers 404 when a game has no grids
		if code != 200:
			last_error = "SteamGridDB answered HTTP %d" % code
			return ["error", null]
		var json := JSON.new()
		if json.parse(PackedByteArray(response[2]).get_string_from_utf8()) != OK or not json.data is Dictionary:
			last_error = "SteamGridDB sent something that isn't JSON"
			return ["error", null]
		var data: Variant = json.data.get("data", [])
		return ["ok", data if data is Array else []]
	last_error = "SteamGridDB is rate limiting, try again later"
	return ["error", null]


## [result, http_code, body]
func _request(url: String, with_key: bool) -> Array:
	var headers := PackedStringArray(["Accept: application/json"])
	if with_key:
		headers.append("Authorization: Bearer " + api_key.strip_edges())
	var err := _http.request(url, headers)
	if err != OK:
		return [HTTPRequest.RESULT_CANT_CONNECT, 0, PackedByteArray()]
	var done: Array = await _http.request_completed  # result, code, headers, body
	return [done[0], done[1], done[3]]


static func _decode(bytes: PackedByteArray) -> Image:
	if bytes.size() < 4:
		return null
	var image := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	if bytes[0] == 0x89 and bytes[1] == 0x50:  # PNG
		err = image.load_png_from_buffer(bytes)
	elif bytes[0] == 0xFF and bytes[1] == 0xD8:  # JPEG
		err = image.load_jpg_from_buffer(bytes)
	return image if err == OK else null


func _remember_missing(exe_path: String) -> void:
	_index[GameLibrary.normalize_path(exe_path)] = {"missing": true}
	_save_index()


func _load_index() -> void:
	var path := cache_dir.path_join(INDEX_FILE)
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary:
		_index = json.data


func _save_index() -> void:
	var file := FileAccess.open(cache_dir.path_join(INDEX_FILE), FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(_index, "\t"))
		file.close()
