extends Node
class_name ScriptRunner
## Runs a Python script on the Mac the way the dashboard's Voices panel does:
## through zsh with ~/.zshrc loaded, so it sees the same PATH (python3,
## ffmpeg) and API keys (GEMINI_API_KEY, ELEVENLABS_API_KEY, ...) as
## Terminal. One run at a time; its output (stdout and stderr) comes back line
## by line through `line`, and `finished` gives the exit code. Only works when
## running from the editor (or a Mac build), like the dashboard.
##
##   var r := ScriptRunner.new(); add_child(r)
##   r.line.connect(func(t): print(t))
##   r.run("~/hear_it_bin/make_sprites.py wom2 --force")
##
## `args_text` is a script path and its arguments as you'd type them after
## `python3` in Terminal (zsh does the parsing: quote a path with spaces).

signal line(text: String)
signal finished(code: int)

## Defaults to the dashboard's python_path.
var python_path := ""

var _pid := 0
var _thread: Thread


func is_running() -> bool:
	return _pid > 0


## Starts `python_path args_text` in `cwd` (default: the project folder).
## False if a run is going or zsh couldn't start.
func run(args_text: String, cwd := "") -> bool:
	if is_running():
		return false
	var py := python_path
	if py == "":
		py = Dashboard.python_path
	if cwd == "":
		cwd = ProjectSettings.globalize_path("res://")
	var cmd := "source ~/.zshrc >/dev/null 2>&1; export PYTHONUNBUFFERED=1; cd %s && %s %s 2>&1" % [quote(cwd), quote(py), args_text]
	var p := OS.execute_with_pipe("/bin/zsh", ["-c", cmd], true)
	if p.is_empty():
		return false
	_pid = p.pid
	_thread = Thread.new()
	_thread.start(_pump.bind(p.stdio, p.pid))
	return true


## Stops the run (the Python under zsh, then zsh).
func stop() -> void:
	if _pid > 0 and OS.is_process_running(_pid):
		OS.execute("/usr/bin/pkill", ["-TERM", "-P", str(_pid)])
		OS.kill(_pid)


## `s` single-quoted for zsh.
static func quote(s: String) -> String:
	return "'" + s.replace("'", "'\\''") + "'"


func _exit_tree() -> void:
	stop()
	if _thread:
		_thread.wait_to_finish()
		_thread = null


## Thread: forwards output lines, then reports the exit code.
func _pump(stdio: FileAccess, pid: int) -> void:
	while stdio.is_open():
		var text := stdio.get_line()
		var err := stdio.get_error()
		if text != "" or err == OK:
			line.emit.call_deferred(text)
		if err != OK:
			break
	while OS.is_process_running(pid):
		OS.delay_msec(50)
	_done.call_deferred(OS.get_process_exit_code(pid))


func _done(code: int) -> void:
	if _thread:
		_thread.wait_to_finish()
		_thread = null
	_pid = 0
	finished.emit(code)
