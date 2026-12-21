class_name CursorReset
extends Node
## Puts the normal arrow back when the game starts with another program's
## cursor. On a Mac, when the game window opens over the script editor the
## text caret cursor stays: Godot believes it's already showing the arrow and
## doesn't set it again. So this switches the shape away and back, which
## makes it really be set: at the start, when the window gets the focus or
## the mouse comes in, and on every new place (Episode.go_to calls refresh()),
## then on mouse moves for the next `hold_ms`. Buttons still get their
## pointing hand: Godot sets it right after, on the same mouse move.

## How long after a refresh() mouse moves keep putting the arrow back.
var hold_ms := 1500
var _until := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	refresh()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN, NOTIFICATION_WM_MOUSE_ENTER]:
		refresh()


func refresh() -> void:
	_until = Time.get_ticks_msec() + hold_ms
	_set_arrow()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Time.get_ticks_msec() < _until:
		_set_arrow()


func _set_arrow() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CURSOR_SHAPE):
		return
	DisplayServer.cursor_set_shape(DisplayServer.CURSOR_POINTING_HAND)
	DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)
