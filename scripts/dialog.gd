extends CanvasLayer
## The player's answer buttons, centered on the inventory bar: Sí / No (in
## L2, each plays the player's voice), or at an episode's end RESTART and
## CONTINUE side by side (CONTINUE disabled on the last episode). While they're up, a plain strip of bar covers the bar, so the
## inventory items are hidden (and can't be clicked) until the answer.
## Each place that needs them adds its own (they go away with the place):
##
##   var dialog := Dialog.new(); add_child(dialog)
##   if await dialog.ask_yes_no(): ...
##   var choice := await dialog.ask_end(can_continue)  # "restart" / "continue"
class_name Dialog

signal _answered(choice: String)

## Button height (the bar is Episode.BAR_HEIGHT tall).
const BUTTON_HEIGHT := 76.0

var _cover: Panel
var _yes: Button
var _no: Button
var _continue: Button
var _restart: Button


func _ready() -> void:
	layer = 8  # over the bar (4), the carried crate (6) and the HUDs (7)
	visible = false
	_cover = Episode.make_bar_panel()
	add_child(_cover)
	var l2: String = Episode.language  # the player's answers
	var center := Vector2(640, Episode.bar_center_y())
	_yes = _make_button(UiText.t("dialog_yes", l2), Color(0.3, 0.62, 0.32), Vector2(170, BUTTON_HEIGHT))
	_no = _make_button(UiText.t("dialog_no", l2), Color(0.78, 0.3, 0.27), Vector2(170, BUTTON_HEIGHT))
	_yes.set_meta(HoverNames.META_TRANSLATE, func(): return UiText.t("dialog_yes", Episode.l1()))
	_no.set_meta(HoverNames.META_TRANSLATE, func(): return UiText.t("dialog_no", Episode.l1()))
	_continue = _make_button(UiText.t("dialog_continue", l2), Color(0.27, 0.45, 0.72), Vector2(320, BUTTON_HEIGHT))
	_yes.position = center + Vector2(-_yes.size.x - 20, -_yes.size.y / 2.0)
	_no.position = center + Vector2(20, -_no.size.y / 2.0)
	# RESTART on the left, CONTINUE on the right.
	_restart = _make_button(UiText.t("dialog_restart", l2), Color(0.45, 0.45, 0.5), Vector2(320, BUTTON_HEIGHT))
	_restart.position = center + Vector2(-_restart.size.x - 20, -_restart.size.y / 2.0)
	_continue.position = center + Vector2(20, -_continue.size.y / 2.0)
	_continue.set_meta(HoverNames.META_TRANSLATE, func(): return UiText.t("dialog_continue", Episode.l1()))
	_restart.set_meta(HoverNames.META_TRANSLATE, func(): return UiText.t("dialog_restart", Episode.l1()))
	_restart.pressed.connect(func(): _answered.emit("restart"))
	_yes.pressed.connect(func(): _answered.emit("yes"))
	_no.pressed.connect(func(): _answered.emit("no"))
	_continue.pressed.connect(func(): _answered.emit("continue"))


## The takes of the player's "Sí." (same text, voiced differently: see
## tools/elevenlabs_performance.json). One is picked at random each time,
## never the same twice running, from those with a recording.
const YES_TAKES := ["y1", "y1b", "y1c", "y1d", "y1e"]

## Not Story.rng: which take plays changes nothing in the story, so it
## mustn't shift the episode's seeded draws.
static var _takes_rng := RandomNumberGenerator.new()
static var _last_yes := ""


## Shows Sí / No, waits for one, plays the player's voice saying it.
func ask_yes_no() -> bool:
	_show([_yes, _no])
	var yes: bool = (await _answered) == "yes"
	visible = false
	await Episode.play_line(_yes_take() if yes else "y2", "you")
	return yes


static func _yes_take() -> String:
	var takes: Array = []
	for t in YES_TAKES:
		if t != _last_yes and Episode._clip_path(t, "you") != "":
			takes.append(t)
	if takes.is_empty():
		return "y1"
	_last_yes = takes[_takes_rng.randi_range(0, takes.size() - 1)]
	return _last_yes


## The end of an episode: RESTART and CONTINUE, CONTINUE greyed out and
## unclickable when `can_continue` is false (the last episode). Returns
## "restart" or "continue".
func ask_end(can_continue: bool) -> String:
	_continue.disabled = not can_continue
	_continue.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_continue else Control.CURSOR_ARROW
	_show([_restart, _continue])
	var choice: String = await _answered
	visible = false
	return choice


func _show(buttons: Array) -> void:
	for b in [_yes, _no, _continue, _restart]:
		b.visible = b in buttons
	visible = true


func _make_button(text: String, color: Color, size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size = size
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 40)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color.lightened(0.15) if state == "hover" else (color.darkened(0.15) if state == "pressed" else color)
		if state == "disabled":
			sb.bg_color = Color(0.55, 0.55, 0.55, 0.6)
		sb.set_corner_radius_all(18)
		sb.border_color = Color(0.1, 0.1, 0.1)
		sb.set_border_width_all(4)
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.5))
	add_child(b)
	return b
