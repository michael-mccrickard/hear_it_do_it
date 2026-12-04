extends Node
## Writes one CSV row per event to user://playtest_<datetime>.csv.
## On a Mac, user:// is ~/Library/Application Support/Godot/app_userdata/<project name>/

const COLUMNS := [
	"t_ms", "pass", "line_id", "help_level", "event", "object", "correct", "ms_after_audio",
]

var path := ""
var _file: FileAccess
var _start_ms := 0


func open(language: String) -> void:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	path = "user://playtest_%s_%s.csv" % [stamp, language]
	_file = FileAccess.open(path, FileAccess.WRITE)
	_start_ms = Time.get_ticks_msec()
	if _file == null:
		push_error("Logger: could not open %s" % path)
		return
	_file.store_line(",".join(PackedStringArray(COLUMNS)))
	_file.flush()
	print("Logging to ", ProjectSettings.globalize_path(path))


func log_event(pass_num: int, line_id: String, help_level: int, event: String,
		object := "", correct := "", ms_after_audio := "") -> void:
	var row := PackedStringArray([
		str(Time.get_ticks_msec() - _start_ms),
		str(pass_num), line_id, str(help_level), event, object, correct, ms_after_audio,
	])
	if _file:
		_file.store_line(",".join(row))
		_file.flush()


func _exit_tree() -> void:
	if _file:
		_file.close()
