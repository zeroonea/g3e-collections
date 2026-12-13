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


## Loads index + packs + catalogues. A pack already mounted stays (Godot cannot unmount): a new pack version shows
## after a restart; the status line says so.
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
	var restart_needed := false
	for s in index.get("sources", []):
		var packs: Dictionary = s.get("packs", {})
		var pk: Dictionary = packs.get(platform(), {})
		if pk.is_empty():
			continue
		var path := await _fetch_pack(pk)
		if path == "":
			continue
		if not _mounted.has(str(s["id"])):
			if not ProjectSettings.load_resource_pack(path, false):
				error = "Could not mount %s" % path
				continue
			_mounted[str(s["id"])] = path
		elif _mounted[str(s["id"])] != path:
			restart_needed = true
		var cat: Variant = JSON.parse_string(FileAccess.get_file_as_string(str(s["catalog"])))
		if typeof(cat) != TYPE_DICTIONARY:
			error = "No catalogue in pack %s" % pk.get("file", "")
			continue
		var driver: Dictionary = cat.get("driver", {})
		var author := str(cat.get("author", s["id"]))
		for e in cat.get("effects", []):
			e["source"] = str(s["id"])
			e["author"] = author
			e["driver"] = driver
			effects.append(e)
		sources.append({"id": str(s["id"]), "author": author, "title": str(cat.get("title", "")),
			"url": str(cat.get("url", "")), "effects": int(cat.get("effects", []).size())})
	var line := "%d effects · %d source(s) · packs %s" % [effects.size(), sources.size(), str(index.get("built", "?"))]
	if restart_needed:
		line += " · restart the app to use the new packs"
	if error != "":
		line = error + " · " + line
	busy = false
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
	var dest := CACHE.path_join("%s-%s" % [sha.substr(0, 12), file])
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
