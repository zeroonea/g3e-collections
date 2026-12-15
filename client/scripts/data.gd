extends Node
## g3e-client data: index.json + resource packs from the g3e-collections release `packs-latest` (or a local folder),
## mounted with ProjectSettings.load_resource_pack, then every source's catalogue (res://g3e/<source>/catalog.json).
## Flags: --index=<url | path to index.json> (also env G3E_INDEX). Packs are cached in user://cache by sha256.

signal status(text: String)
signal progress(label: String, done: int, total: int)  # a download running (total 0 = unknown size); done = total ends it
signal loaded

const CLIENT_VERSION := 1  # index.json min_client must be <= this
const DEFAULT_INDEX := "https://github.com/zeroonea/g3e-collections/releases/download/packs-latest/index.json"
const CACHE := "user://cache"

var index: Dictionary = {}
var kinds: Dictionary = {}
var effects: Array = []  # catalogue entries, each + "source"
var sources: Array = []  # [{id, author, title, url, effects}]
var index_url := ""
var error := ""
var busy := false
var restart_needed := false
var _mounted := {}
var _req: HTTPRequest
var _req_label := ""


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(CACHE)
	index_url = arg("index", OS.get_environment("G3E_INDEX"))
	if index_url == "":
		index_url = DEFAULT_INDEX
	load_all.call_deferred()


func arg(name: String, fallback := "") -> String:
	for a in OS.get_cmdline_user_args():
		var s := str(a)
		if s == "--" + name:
			return "1"
		if s.begins_with("--" + name + "="):
			return s.substr(name.length() + 3)
	for a in OS.get_environment("G3E_ARGS").split(" ", false):
		if a.begins_with("--" + name + "="):
			return a.substr(name.length() + 3)
	return fallback


func platform() -> String:
	return "android" if OS.has_feature("android") else "desktop"


func is_local(url: String) -> bool:
	return not (url.begins_with("http://") or url.begins_with("https://"))


func kind_label(kind: String) -> String:
	var k: Dictionary = kinds.get(kind, {})
	return str(k.get("label", kind))


func stage_of(entry: Dictionary) -> String:
	var k: Dictionary = kinds.get(str(entry.get("kind", "other")), {})
	return str(k.get("stage", "free"))


## Loads the INDEX only (a few KB: sources with effect count and pack size). A source's pack is downloaded when the user
## picks it (`load_source`, the browser's Download button); packs already on this device (user://cache) are mounted
## again without the network, and --sources=<id,id | all> / --open=<effect id> load the named ones (automation).
## A pack already mounted stays (Godot cannot unmount): a new pack version shows after a restart.
func load_all(force := false) -> void:
	if busy:
		return
	busy = true
	error = ""
	status.emit("Loading index ...")
	var text := await _fetch_text(index_url, CACHE + "/index.json", force)
	var parsed: Variant = JSON.parse_string(text) if text != "" else null
	if typeof(parsed) != TYPE_DICTIONARY or str(parsed.get("format", "")) != "g3e.index/1":
		_fail("No effect index (offline and nothing cached?) from %s" % index_url)
		return
	index = parsed
	kinds = index.get("kinds", {})
	if int(index.get("min_client", 1)) > CLIENT_VERSION:
		error = "These packs need a newer g3e-client: install the latest APK."
	effects.clear()
	sources.clear()
	var wanted := _wanted_sources()
	for s in index.get("sources", []):
		var id := str(s["id"])
		if wanted.has("all") or wanted.has(id) or _mounted.has(id) or (not is_local(index_url) and _cached(s)):
			await _load_source(s)
	busy = false
	_finish()


## One source of the index, chosen by the user: downloads its pack (when it is not cached), mounts it, adds its effects.
func load_source(id: String) -> void:
	if busy or is_source_loaded(id):
		return
	for s in index.get("sources", []):
		if str(s["id"]) == id:
			busy = true
			error = ""
			await _load_source(s)
			busy = false
			_finish()
			return


func is_source_loaded(id: String) -> bool:
	for s in sources:
		if str(s["id"]) == id:
			return true
	return false


## "loaded" | "download" (nothing on this device yet) | "update" (an older pack is cached, the index has a new one).
func source_state(s: Dictionary) -> String:
	if is_source_loaded(str(s["id"])):
		return "loaded"
	var pk: Dictionary = s.get("packs", {}).get(platform(), {})
	if not is_local(index_url) and not pk.is_empty() and not _cached(s):
		var dir := DirAccess.open(CACHE)
		if dir:
			for f in dir.get_files():
				if f.ends_with("-" + str(pk.get("file", "-"))):
					return "update"
	return "download"


func pack_size(s: Dictionary) -> int:
	return int(s.get("packs", {}).get(platform(), {}).get("size", 0))


func _cached(s: Dictionary) -> bool:
	var pk: Dictionary = s.get("packs", {}).get(platform(), {})
	return not pk.is_empty() and FileAccess.file_exists(_cache_file(pk))


func _cache_file(pk: Dictionary) -> String:
	return CACHE.path_join("%s-%s" % [str(pk.get("sha256", "")).substr(0, 12), str(pk.get("file", ""))])


func _wanted_sources() -> Dictionary:
	var want := {}
	for id in arg("sources").split(",", false):
		want[id.strip_edges()] = true
	var open := arg("open")
	if open != "":
		want[open.split(".")[0]] = true
	return want


func _load_source(s: Dictionary) -> void:
	var pk: Dictionary = s.get("packs", {}).get(platform(), {})
	if pk.is_empty():
		return
	var id := str(s["id"])
	var path := await _fetch_pack(pk)
	if path == "":
		return
	if not _mounted.has(id):
		if not ProjectSettings.load_resource_pack(path, false):
			error = "Could not mount %s" % path
			return
		_mounted[id] = path
	elif _mounted[id] != path:
		restart_needed = true
	var cat: Variant = JSON.parse_string(FileAccess.get_file_as_string(str(s["catalog"])))
	if typeof(cat) != TYPE_DICTIONARY:
		error = "No catalogue in pack %s" % pk.get("file", "")
		return
	var driver: Dictionary = cat.get("driver", {})
	var author := str(cat.get("author", id))
	for e in cat.get("effects", []):
		e["source"] = id
		e["author"] = author
		e["driver"] = driver
		effects.append(e)
	sources.append({"id": id, "author": author, "title": str(cat.get("title", "")),
		"url": str(cat.get("url", "")), "effects": int(cat.get("effects", []).size())})


func _finish() -> void:
	var total := (index.get("sources", []) as Array).size()
	var line := "%d effects · %d of %d sources downloaded · packs %s" % [effects.size(), sources.size(), total,
		str(index.get("built", "?"))]
	if sources.is_empty():
		line = "Pick a source above to download its effects (%d available)." % total
	if restart_needed:
		line += " · restart the app to use the new packs"
	if error != "":
		line = error + " · " + line
	status.emit(line)
	loaded.emit()


func _fail(msg: String) -> void:
	error = msg
	busy = false
	status.emit(msg)
	loaded.emit()


func _fetch_text(url: String, cache_path: String, force: bool) -> String:
	if is_local(url):
		return FileAccess.get_file_as_string(url) if FileAccess.file_exists(url) else ""
	var res: Array = await _http(url, "", "index")
	if int(res[0]) == HTTPRequest.RESULT_SUCCESS and int(res[1]) == 200:
		var body: PackedByteArray = res[3]
		var f := FileAccess.open(cache_path, FileAccess.WRITE)
		if f:
			f.store_buffer(body)
			f.close()
		return body.get_string_from_utf8()
	if not force and FileAccess.file_exists(cache_path):
		return FileAccess.get_file_as_string(cache_path)  # offline: last index
	return ""


func _fetch_pack(pk: Dictionary) -> String:
	var file := str(pk.get("file", ""))
	var sha := str(pk.get("sha256", ""))
	if is_local(index_url):
		var p := index_url.get_base_dir().path_join(file)
		return p if FileAccess.file_exists(p) else ""
	var dest := _cache_file(pk)
	if FileAccess.file_exists(dest) and FileAccess.get_sha256(dest) == sha:
		return dest
	status.emit("Downloading %s (%.1f MB) ..." % [file, float(pk.get("size", 0)) / 1e6])
	var res: Array = await _http(index_url.get_base_dir() + "/" + file, dest, file)
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS or int(res[1]) != 200 or FileAccess.get_sha256(dest) != sha:
		error = "Download failed: %s (result %s, HTTP %s)" % [file, res[0], res[1]]
		DirAccess.remove_absolute(dest)
		return ""
	return dest


func _http(url: String, download_to: String, label: String) -> Array:
	var req := HTTPRequest.new()
	req.max_redirects = 8  # GitHub release assets redirect to their storage host
	req.download_file = download_to
	req.timeout = 120.0
	add_child(req)
	var err := req.request(url)
	if err != OK:
		req.queue_free()
		return [HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray()]
	_req = req
	_req_label = label
	var res: Array = await req.request_completed
	_req = null
	var n := req.get_downloaded_bytes()
	progress.emit(label, n, n)
	req.queue_free()
	return res


func _process(_dt: float) -> void:
	if _req and is_instance_valid(_req):
		progress.emit(_req_label, _req.get_downloaded_bytes(), maxi(_req.get_body_size(), 0))
