class_name Captions
extends CanvasLayer
## Captions of what the NPCs say, along the top of the screen beside the CC
## button (which sits next to the map button). Captions are the learner's own
## crutch, outside the help ladder: the CC button (or C) turns them on and
## off for the whole game, saved in user://settings.cfg.
##
## While captions are on, each NPC line appears in L2 as it starts; click the
## caption for its translation into L1 (Phrases.translation), click again for
## L2. The next line always arrives in L2. A caption fades hide_after_s after
## its line ends (not while the mouse is on it). The player's own Sí / No
## (speaker "you") isn't captioned.
##
## Episode creates this (Episode.captions) and calls show_line() / line_done()
## from play_line(). A command joined from pieces (Episode 5) is captioned
## whole: show_joined() with all its pieces, then line_done() at the end. Each toggle and translation is emitted as `logged`, which
## the stand's Director writes to the playtest log.

signal logged(event: String, line_id: String)

const SETTINGS_SECTION := "game"
const SETTINGS_KEY := "captions"

## Layout (screen pixels). The map button is 16..88 on both axes.
var button_rect := Rect2(98, 20, 64, 64)
var caption_x := 174.0
var caption_center_y := 52.0  # lined up with the buttons' middle
var max_width := 1280.0 - 174.0 - 16.0
var pad := Vector2(16, 8)
var font_size := 26
## A long line is drawn smaller to stay on one line (so it doesn't hang down
## over the room), but no smaller than this; past that it wraps.
var min_font_size := 20
var corner_radius := 10

var hide_after_s := 6.0
var fade_in_s := 0.12
var fade_out_s := 0.4

## Slightly translucent; a translation gets a blue tint so it reads as L1.
var bg_l2 := Color(1.0, 1.0, 1.0, 0.72)
var bg_l1 := Color(0.82, 0.9, 1.0, 0.78)
var ink := Color(0.15, 0.12, 0.1)

var on := false

const ICON_ON := preload("res://art/ui/TextOn.png")
const ICON_OFF := preload("res://art/ui/TextOff.png")

var _button: TextureButton
var _panel: Panel
var _label: Label
var _style: StyleBoxFlat
var _timer: Timer
var _tween: Tween
var _line_id := ""  # for the log: the pieces joined by "+"
var _line_ids: Array = []
var _speaking := false
var _translated := false
var _hovered := false


func _ready() -> void:
	layer = 8  # with the caption fallback: over the HUDs, under the opening card (9)
	_load()
	_build_button()
	_build_panel()
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_fade_out)
	add_child(_timer)
	_update_button()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C:
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	on = not on
	_save()
	_update_button()
	logged.emit("captions_on" if on else "captions_off", _line_id)
	if on and _speaking:
		_show()  # the line that's playing now
	elif not on:
		_hide_now()


## Hides the caption on screen at once (the map button). Captions stay on.
func clear() -> void:
	_speaking = false
	_hide_now()


## The language changed (Episode.language_changed): the tooltip's language,
## and the caption on screen was in the old one.
func refresh() -> void:
	_update_button()
	_hide_now()


## A line has started (Episode.play_line). Remembered even with captions off,
## so turning them on mid-line shows it.
func show_line(clip_id: String) -> void:
	show_joined([clip_id])


## A line made of pieces played back to back, captioned as one.
func show_joined(clip_ids: Array) -> void:
	_line_ids = clip_ids.duplicate()
	_line_id = "+".join(PackedStringArray(clip_ids))
	_speaking = true
	_translated = false
	_timer.stop()
	if on:
		_show()


## The line has ended or been cut off: the caption fades in hide_after_s.
func line_done() -> void:
	if not _speaking:
		return
	_speaking = false
	if _panel.visible and not _hovered:
		_timer.start(hide_after_s)


# --- the caption ---------------------------------------------------------------------

func _build_panel() -> void:
	_panel = Panel.new()
	_style = StyleBoxFlat.new()
	_style.set_corner_radius_all(corner_radius)
	_panel.add_theme_stylebox_override("panel", _style)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_panel.visible = false
	_panel.gui_input.connect(_on_panel_input)
	_panel.mouse_entered.connect(func():
		_hovered = true
		_timer.stop()
		_cancel_fade()
	)
	_panel.mouse_exited.connect(func():
		_hovered = false
		if _panel.visible and not _speaking:
			_timer.start(hide_after_s)
	)
	add_child(_panel)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_color_override("font_color", ink)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_label)


func _on_panel_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_translated = not _translated
		logged.emit("translate" if _translated else "untranslate", _line_id)
		_render()
		_panel.accept_event()


func _show() -> void:
	_render()
	_cancel_fade()
	if not _panel.visible:
		_panel.modulate.a = 0.0
		_panel.visible = true
		_tween = create_tween()
		_tween.tween_property(_panel, "modulate:a", 1.0, fade_in_s)
	else:
		_panel.modulate.a = 1.0


## Sizes the panel to its text by measuring it (not from the Label's size).
func _render() -> void:
	var lang: String = Episode.l1() if _translated else Episode.language
	var text: String = Phrases.joined(lang, _line_ids, _translated)
	if text == "":
		text = _line_id
	_label.text = text
	_style.bg_color = bg_l1 if _translated else bg_l2
	var font: Font = _label.get_theme_font("font")
	var inner := max_width - 2.0 * pad.x
	var fs := font_size
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	while w > inner and fs > min_font_size:
		fs -= 1
		w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_label.add_theme_font_size_override("font_size", fs)
	var h := font.get_height(fs)
	if w > inner:
		_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w = inner
		h = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, inner, fs).y
	else:
		_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	w = ceilf(w) + 2.0
	_label.position = pad
	_label.size = Vector2(w, h)
	var box := Vector2(w, h) + 2.0 * pad
	_panel.size = box
	_panel.position = Vector2(caption_x, maxf(8.0, caption_center_y - box.y / 2.0))


func _fade_out() -> void:
	if _hovered or _speaking:
		return
	_cancel_fade()
	_tween = create_tween()
	_tween.tween_property(_panel, "modulate:a", 0.0, fade_out_s)
	_tween.tween_callback(func(): _panel.visible = false)


func _hide_now() -> void:
	_timer.stop()
	_cancel_fade()
	_panel.visible = false


func _cancel_fade() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	if _panel.visible:
		_panel.modulate.a = 1.0


# --- the CC button -----------------------------------------------------------------

func _build_button() -> void:
	_button = make_cc_button(button_rect)
	_button.pressed.connect(toggle)
	add_child(_button)


func _update_button() -> void:
	style_cc_button(_button, on)


## Makes a CC button (art/ui/TextOn / TextOff, no tooltip), shown off. Also
## the opening card's.
func make_cc_button(rect: Rect2) -> TextureButton:
	var b := TextureButton.new()
	b.position = rect.position
	b.size = rect.size
	b.custom_minimum_size = rect.size
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	style_cc_button(b, false)
	return b


## A CC button's art, on or off.
func style_cc_button(b: TextureButton, is_on: bool) -> void:
	b.texture_normal = ICON_ON if is_on else ICON_OFF


# --- settings ----------------------------------------------------------------------

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(Episode.SETTINGS_PATH) == OK:
		on = cfg.get_value(SETTINGS_SECTION, SETTINGS_KEY, false)


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(Episode.SETTINGS_PATH)  # keep anything else in it
	cfg.set_value(SETTINGS_SECTION, SETTINGS_KEY, on)
	cfg.save(Episode.SETTINGS_PATH)
