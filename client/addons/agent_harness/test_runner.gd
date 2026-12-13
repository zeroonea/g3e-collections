extends SceneTree
## Minimal test runner (no third-party addon needed).
## Discovers res://tests/**/test_*.gd, runs each test_* method (async OK) with a timeout,
## and fails a test on any failed assertion OR any engine/script error logged while it ran.
## Usage (via gdh.py test):
##   godot --headless --path <game> -s res://addons/agent_harness/test_runner.gd -- --out=<abs json> [--filter=substr] [--timeout=30]

const CaptureLogger := preload("res://addons/agent_harness/capture_logger.gd")

var _logger: CaptureLogger


func _initialize() -> void:
	_logger = CaptureLogger.new()
	OS.add_logger(_logger)
	_run.call_deferred()


func _run() -> void:
	var args := _parse_args(OS.get_cmdline_user_args())
	var name_filter := str(args.get("filter", ""))
	var timeout_s := float(args.get("timeout", 30.0))
	var files: Array[String] = []
	_walk("res://tests", files)
	files.sort()
	var results := []
	var started := Time.get_ticks_msec()

	for path in files:
		_logger.clear()
		var script: Script = load(path)
		if script == null or not script.can_instantiate():
			results.append({"file": path, "test": "<load>", "passed": false,
					"failures": ["test script failed to load/compile"], "errors": _logger.snapshot().errors, "ms": 0})
			continue
		var methods: Array[String] = []
		for m in script.get_script_method_list():
			var mname: String = m.name
			if mname.begins_with("test_") and not mname in methods:
				if name_filter.is_empty() or name_filter in mname or name_filter in path:
					methods.append(mname)
		if methods.is_empty():
			continue
		var suite = script.new()
		if not suite.has_method("_harness_reset"):
			results.append({"file": path, "test": "<load>", "passed": false,
					"failures": ['test script must extend "res://addons/agent_harness/test_case.gd"'], "errors": [], "ms": 0})
			suite.free()
			continue
		suite.name = path.get_file().get_basename()
		root.add_child(suite)
		for method in methods:
			results.append(await _run_one(suite, path, method, timeout_s))
		suite.queue_free()
		await process_frame

	var passed := results.filter(func(r): return r.passed).size()
	var failed := results.size() - passed
	var report := {
		"total": results.size(), "passed": passed, "failed": failed,
		"ms": Time.get_ticks_msec() - started, "results": results,
	}
	if args.has("out"):
		var f := FileAccess.open(str(args["out"]), FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(report, "  "))
			f.close()
	for r in results:
		print("[test] %s %s::%s (%d ms)" % ["PASS" if r.passed else "FAIL", r.file.get_file(), r.test, r.ms])
		for msg in r.failures:
			print("[test]     - " + msg)
		for e in r.errors:
			print("[test]     ! %s (%s:%s)" % [e.message, e.file, e.line])
	print("[test] total=%d passed=%d failed=%d" % [results.size(), passed, failed])
	quit(0 if failed == 0 and results.size() > 0 else 1)


func _run_one(suite, path: String, method: String, timeout_s: float) -> Dictionary:
	_logger.clear()
	suite._harness_reset()
	var t0 := Time.get_ticks_msec()
	var state := {"done": false}
	var body := func() -> void:
		await suite.before_each()
		await suite.call(method)
		await suite.after_each()
		state.done = true
	body.call()
	var deadline := t0 + int(timeout_s * 1000.0)
	while not state.done and Time.get_ticks_msec() < deadline:
		await process_frame
	var failures: Array = suite._failures.duplicate()
	if not state.done:
		failures.append("timed out after %.1fs (or a script error aborted the coroutine)" % timeout_s)
	await suite._harness_cleanup()
	var errors: Array = _logger.snapshot().errors
	return {
		"file": path, "test": method,
		"passed": failures.is_empty() and errors.is_empty(),
		"failures": failures, "errors": errors,
		"ms": Time.get_ticks_msec() - t0,
	}


func _walk(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		if not sub.begins_with("."):
			_walk(dir_path.path_join(sub), out)
	for file in dir.get_files():
		if file.begins_with("test_") and file.ends_with(".gd"):
			out.append(dir_path.path_join(file))


static func _parse_args(args: PackedStringArray) -> Dictionary:
	var out := {}
	for a in args:
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			out[kv[0]] = kv[1] if kv.size() > 1 else true
	return out
