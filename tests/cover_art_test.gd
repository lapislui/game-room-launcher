extends SceneTree
## End-to-end cover art test against the mock SteamGridDB server:
##   python tests/mock_sgdb.py 8765
##   MOCK_SGDB=http://127.0.0.1:8765/api/v2 godot --headless --path . --script res://tests/cover_art_test.gd
## Real HTTP requests, real downloads, real cache on disk.

const CACHE := "user://test_covers_live"

var _failures: Array[String] = []
var _arrived: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var base_url := OS.get_environment("MOCK_SGDB")
	if base_url.is_empty():
		printerr("Set MOCK_SGDB to the mock server's /api/v2 URL")
		quit(2)
		return
	_remove_dir(ProjectSettings.globalize_path(CACHE))

	var games: Array[Dictionary] = [
		{"name": "Hollow Knight", "exe": "C:/Games/Hollow Knight/hollow_knight.exe"},
		{"name": "Celeste", "exe": "C:/Games/Celeste/Celeste.exe"},
		{"name": "No Art Game", "exe": "C:/Games/No Art/noart.exe"},
		{"name": "Totally Unknown", "exe": "C:/Games/Unknown/x.exe"},
	]

	# 1. Normal batch: one with 600x900 art, one that needs the any-size fallback,
	#    one with no grids, one SteamGridDB has never heard of.
	var art := _make(base_url, "testkey")
	art.art_ready.connect(func(exe: String, _texture: Texture2D) -> void: _arrived.append(exe))
	var queued := art.fetch_missing(games)
	if queued != 4:
		_fail("Expected 4 games queued, got %d" % queued)
	var result: Array = await art.batch_finished
	if result != [2, 2, 0]:
		_fail("Expected 2 found, 2 missing, 0 failed; got %s (last error: %s)" % [str(result), art.last_error])
	if _arrived.size() != 2:
		_fail("art_ready should fire for the 2 games with art, fired %d times" % _arrived.size())

	var hollow := art.cached_texture(games[0]["exe"])
	if hollow == null:
		_fail("Hollow Knight cover was not cached")
	elif hollow.get_size() != Vector2(60, 90):
		_fail("Hollow Knight cover is %s, expected 60x90" % str(hollow.get_size()))
	if art.cached_texture(games[1]["exe"]) == null:
		_fail("Celeste should fall back to its non-600x900 art")
	if art.cached_texture(games[2]["exe"]) != null or art.cached_texture(games[3]["exe"]) != null:
		_fail("Games without art should have no cover")

	# 2. Everything is now known: nothing to fetch, not even the missing ones.
	if art.fetch_missing(games) != 0:
		_fail("Second run should not look anything up again")

	# 3. A fresh instance reads the cache from disk, no network needed.
	var reopened := _make("http://127.0.0.1:1/unreachable", "testkey")
	if reopened.cached_texture(games[0]["exe"]) == null:
		_fail("Cache did not survive a restart")
	if reopened.fetch_missing(games) != 0:
		_fail("Restarted instance should know every game already")

	# 4. Wrong key: reported, and the game is NOT remembered as missing.
	var bad := _make(base_url, "wrong-key")
	var new_games: Array[Dictionary] = [
		{"name": "Hollow Knight", "exe": "D:/Other/hk.exe"},
		{"name": "Celeste", "exe": "D:/Other/celeste.exe"},
	]
	bad.fetch_missing(new_games)
	var bad_result: Array = await bad.batch_finished
	if bad_result != [0, 0, 2]:
		_fail("Wrong key should fail both games without retrying each, got %s" % str(bad_result))
	if not bad.last_error.contains("API key"):
		_fail("Wrong key error should mention the API key, got '%s'" % bad.last_error)
	bad.api_key = "testkey"
	if bad.fetch_missing(new_games) != 2:
		_fail("After fixing the key, failed games should be retried")
	await bad.batch_finished
	if bad.cached_texture("D:/Other/hk.exe") == null:
		_fail("Retry with the right key did not fetch the cover")

	# 5. Unreachable server: an error, not "missing".
	var offline := _make("http://127.0.0.1:1/api/v2", "testkey")
	var offline_games: Array[Dictionary] = [{"name": "Hollow Knight", "exe": "E:/x/hk.exe"}]
	offline.fetch_missing(offline_games)
	var offline_result: Array = await offline.batch_finished
	if offline_result != [0, 0, 1]:
		_fail("Unreachable server should count as failed, got %s" % str(offline_result))

	# 6. Refetch replaces the cached file.
	art.refetch(games.slice(0, 1))
	await art.batch_finished
	if art.cached_texture(games[0]["exe"]) == null:
		_fail("Refetch lost the Hollow Knight cover")

	_remove_dir(ProjectSettings.globalize_path(CACHE))
	if _failures.is_empty():
		print("COVER ART TEST PASSED")
		quit(0)
		return
	for f in _failures:
		printerr("FAIL: ", f)
	quit(1)


func _make(base_url: String, key: String) -> CoverArt:
	var art := CoverArt.new()
	art.base_url = base_url
	art.cache_dir = CACHE
	art.api_key = key
	root.add_child(art)
	return art


func _fail(message: String) -> void:
	_failures.append(message)


func _remove_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_dir(path.path_join(sub))
	for file in dir.get_files():
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
