extends SceneTree
## Static-ish project check: loads every script, scene and resource and reports failures.
## Scenes are also instantiated (runs _init, not _ready) and freed.
## Usage (via gdh.py check):
##   godot --headless --path <game> -s res://addons/agent_harness/check.gd -- --out=<abs json path>

const CaptureLogger := preload("res://addons/agent_harness/capture_logger.gd")
const EXTENSIONS := ["gd", "tscn", "scn", "tres", "res", "gdshader"]

var _logger: CaptureLogger


func _initialize() -> void:
	_logger = CaptureLogger.new()
	OS.add_logger(_logger)
	_run.call_deferred()


func _run() -> void:
	var args := _parse_args(OS.get_cmdline_user_args())
	var files: Array[String] = []
	_walk("res://", files)
	var checked := []
	var failures := []
	for path in files:
		var before := _logger.error_count()
		var res: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REUSE)
		var problem := ""
		if res == null:
			problem = "load failed"
		elif res is Script and not res.can_instantiate() and not (res as Script).is_abstract():
			problem = "script cannot be instantiated (parse/compile error)"
		elif res is PackedScene:
			var inst: Node = res.instantiate()
			if inst == null:
				problem = "scene instantiate() returned null"
			else:
				inst.free()
		var new_errors: Array = _logger.snapshot().errors.slice(before)
		if problem.is_empty() and not new_errors.is_empty():
			problem = "errors while loading"
		checked.append(path)
		if not problem.is_empty():
			failures.append({"path": path, "problem": problem, "errors": new_errors})
	var logs := _logger.snapshot()
	var report := {
		"checked": checked.size(),
		"failures": failures,
		"errors": logs.errors,
		"warnings": logs.warnings,
	}
	if args.has("out"):
		var f := FileAccess.open(str(args["out"]), FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(report, "  "))
			f.close()
	print("[check] checked=%d failures=%d errors=%d warnings=%d"
			% [checked.size(), failures.size(), logs.errors.size(), logs.warnings.size()])
	for fail in failures:
		print("[check] FAIL %s: %s" % [fail.path, fail.problem])
	quit(1 if not failures.is_empty() else 0)


func _walk(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	if FileAccess.file_exists(dir_path.path_join(".gdignore")):
		return
	dir.include_hidden = false
	for sub in dir.get_directories():
		if sub.begins_with("."):
			continue
		_walk(dir_path.path_join(sub), out)
	for file in dir.get_files():
		if file.get_extension() in EXTENSIONS:
			out.append(dir_path.path_join(file))


static func _parse_args(args: PackedStringArray) -> Dictionary:
	var out := {}
	for a in args:
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			out[kv[0]] = kv[1] if kv.size() > 1 else true
	return out
