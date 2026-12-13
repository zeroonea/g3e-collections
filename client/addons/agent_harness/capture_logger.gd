extends Logger
## Captures engine/script errors and warnings as structured dictionaries.
## Installed via OS.add_logger() by harness.gd, check.gd and test_runner.gd.
## Logger callbacks may arrive from any thread, so all access goes through a mutex.
## Never print() from inside this class (it would recurse into the logger).

const TYPE_NAMES := ["error", "warning", "script_error", "shader_error"]

var max_entries := 200
var errors: Array[Dictionary] = []
var warnings: Array[Dictionary] = []
var _mutex := Mutex.new()


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	var frames := backtrace_to_array(script_backtraces)
	if not frames.is_empty() and not frames[0].has("locals"):
		# Backtraces handed to loggers carry no variables. We are still on the failing call stack,
		# so re-capture with variables (needs debug/settings/gdscript/always_track_local_variables).
		var detailed := backtrace_to_array(Engine.capture_script_backtraces(true))
		detailed = detailed.filter(func(f): return not str(f.file).ends_with("capture_logger.gd"))
		if not detailed.is_empty() and detailed[0].line == frames[0].line and detailed[0].file == frames[0].file:
			frames = detailed
	var entry := {
		"type": TYPE_NAMES[clampi(error_type, 0, TYPE_NAMES.size() - 1)],
		"message": rationale if not rationale.is_empty() else code,
		"code": code,
		"function": function,
		"file": file,
		"line": line,
		"backtrace": frames,
	}
	_mutex.lock()
	var bucket: Array[Dictionary] = warnings if error_type == Logger.ERROR_TYPE_WARNING else errors
	if bucket.size() < max_entries:
		bucket.append(entry)
	_mutex.unlock()


func _log_message(_message: String, _error: bool) -> void:
	pass


## Returns copies so callers can read without holding the lock.
func snapshot() -> Dictionary:
	_mutex.lock()
	var result := {"errors": errors.duplicate(true), "warnings": warnings.duplicate(true)}
	_mutex.unlock()
	return result


func error_count() -> int:
	_mutex.lock()
	var n := errors.size()
	_mutex.unlock()
	return n


func clear() -> void:
	_mutex.lock()
	errors.clear()
	warnings.clear()
	_mutex.unlock()


static func backtrace_to_array(backtraces: Array[ScriptBacktrace]) -> Array:
	var frames := []
	for bt in backtraces:
		if bt == null or bt.is_empty():
			continue
		for i in bt.get_frame_count():
			var frame := {
				"function": bt.get_frame_function(i),
				"file": bt.get_frame_file(i),
				"line": bt.get_frame_line(i),
			}
			var locals := {}
			for v in bt.get_local_variable_count(i):
				locals[bt.get_local_variable_name(i, v)] = short_str(bt.get_local_variable_value(i, v))
			if not locals.is_empty():
				frame["locals"] = locals
			if i == 0:
				var members := {}
				for v in bt.get_member_variable_count(i):
					members[bt.get_member_variable_name(i, v)] = short_str(bt.get_member_variable_value(i, v))
				if not members.is_empty():
					frame["members"] = members
			frames.append(frame)
	return frames


static func short_str(value: Variant, limit := 160) -> String:
	var s := str(value)
	return s if s.length() <= limit else s.substr(0, limit) + "..."
