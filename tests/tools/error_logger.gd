## Runtime error capture (Godot 4.5+ Logger API): with env ERROR_LOG=<file>, every engine / script error and warning
## (push_error, push_warning, "Invalid access", "Nonexistent function", "Node not found", a freed instance, a signal
## already connected...) and every printerr line is appended to <file> as one JSON line:
##   {"test", "type", "at": "file:line", "function", "message", "code", "backtrace": ["file:line function", ...]}
## The runner installs it at startup (tests/runner.gd); a `-s` script calls ErrorLogger.install(<name>) itself.
## Cluster the result with: python tests/tools/error_clusters.py <file> [more files...]
## The logger is called from any thread: the file is written under a mutex.
class_name ErrorLogger
extends Logger

const TYPES := ["error", "warning", "script", "shader"]
const MAX_FRAMES := 6

static var _installed: ErrorLogger = null

var _path := ""
var _test := ""
var _mutex := Mutex.new()
var _busy := false  # an error raised while writing (FileAccess) must not recurse


## installs the logger when env ERROR_LOG is set (once per process); returns it, or null when not enabled
static func install(test_name: String) -> ErrorLogger:
	var path := OS.get_environment("ERROR_LOG")
	if path.is_empty():
		return null
	if _installed == null:
		_installed = ErrorLogger.new()
		_installed._path = path
		OS.add_logger(_installed)
	_installed._test = test_name
	return _installed


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
		error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	var frames := []
	for bt in script_backtraces:
		if bt == null or bt.is_empty():
			continue
		for i in mini(bt.get_frame_count(), MAX_FRAMES):
			frames.append("%s:%d %s" % [bt.get_frame_file(i), bt.get_frame_line(i), bt.get_frame_function(i)])
	_write({"test": _test, "type": TYPES[error_type] if error_type >= 0 and error_type < TYPES.size() else str(error_type),
		"at": "%s:%d" % [file, line], "function": function, "message": rationale if not rationale.is_empty() else code,
		"code": code, "backtrace": frames})


func _log_message(message: String, error: bool) -> void:
	if error:  # printerr (print output is not an error)
		_write({"test": _test, "type": "printerr", "at": "", "function": "", "message": message.strip_edges(),
			"code": "", "backtrace": []})


func _write(entry: Dictionary) -> void:
	_mutex.lock()
	if _busy:
		_mutex.unlock()
		return
	_busy = true
	var f := FileAccess.open(_path, FileAccess.READ_WRITE if FileAccess.file_exists(_path) else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_line(JSON.stringify(entry))
		f.close()
	_busy = false
	_mutex.unlock()
