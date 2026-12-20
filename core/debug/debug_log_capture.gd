## Keeps the last few engine errors and warnings for the debug panel's
## "Log" view (a custom [Logger], added only while debug mode is on).
##
## Godot calls loggers from whichever thread reports the problem, so the
## list is guarded by a mutex and the panel reads a copy.
class_name DebugLogCapture
extends Logger

## Most entries kept; older ones are dropped.
const MAX_ENTRIES: int = 50

## Prefixes shown in front of each entry, by [enum Logger.ErrorType].
const TYPE_PREFIXES: Dictionary = {
	ERROR_TYPE_ERROR: "ERROR",
	ERROR_TYPE_WARNING: "WARNING",
	ERROR_TYPE_SCRIPT: "SCRIPT ERROR",
	ERROR_TYPE_SHADER: "SHADER ERROR",
}

var _entries: PackedStringArray = []
var _mutex: Mutex = Mutex.new()


## Called by the engine for push_error / push_warning and engine errors.
func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	var message: String = rationale if not rationale.is_empty() else code
	var where: String = "%s:%d %s()" % [file.get_file(), line, function]
	var stamp: String = Time.get_time_string_from_system()
	_add("%s %s: %s  (%s)" % [stamp, TYPE_PREFIXES.get(error_type, "ERROR"), message, where])


## Plain prints are not kept (only errors and warnings are interesting).
func _log_message(_message: String, _error: bool) -> void:
	pass


## The captured lines, oldest first (a copy).
func get_entries() -> PackedStringArray:
	_mutex.lock()
	var copy: PackedStringArray = _entries.duplicate()
	_mutex.unlock()
	return copy


## Forgets everything captured so far.
func clear() -> void:
	_mutex.lock()
	_entries.clear()
	_mutex.unlock()


func _add(line: String) -> void:
	_mutex.lock()
	_entries.append(line)
	if _entries.size() > MAX_ENTRIES:
		_entries.remove_at(0)
	_mutex.unlock()
