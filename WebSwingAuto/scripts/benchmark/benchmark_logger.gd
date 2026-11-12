extends Logger

# Counts engine/script errors and warnings during a benchmark or soak run.
# Loaded with load() so a signature mismatch can't break the benchmark itself.

var runner

func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
	if runner == null:
		return
	var text := "%s %s:%d %s" % [function, file.get_file(), line, rationale if rationale != "" else code]
	runner.note_log(error_type != ERROR_TYPE_WARNING, text)

func _log_message(_message: String, _error: bool) -> void:
	pass
