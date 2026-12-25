class_name PauseMenu
extends CanvasLayer
## The pause button (bottom right, or the space bar), on every screen of every
## episode, and what it opens: the review list of everything said so far in
## the episode (Episode.history), newest at the bottom.
##
## Pausing is Godot's own (get_tree().paused): the places, their tweens, their
## timers and the voices all stop where they are and go on from there. This
## layer and the dashboard are the only things that keep running. A script's
## own waits must be create_timer(seconds, false): without the false a timer
## keeps counting while the game is paused.
##
## Each row of the list is a speech: who said it (their head; the player has
## a plain figure and a tinted row), a button that plays it again, and its
## text in L2. Click the text for its translation into L1, again for L2, as
## with the captions. With captions off (CC button, or C) the rows are heads
## and play buttons only, to review by ear.
##
## Each scene (Episode.scenes) has a header with its title in L1; its play
## button goes back to the start of the scene and plays on from there. The
## rewind button, left of the pause button while paused, does the same for
## the scene going on now. In an episode without scenes yet, a thin line
## separates one visit to a place from the next.
##
## Playing a row uses this layer's own audio player, so the line that was cut
## short by the pause isn't touched. Episode makes this (Episode.pause_menu).

## Layout (screen pixels).
var button_rect := Rect2(1280.0 - 16.0 - 64.0, Episode.BAR_TOP + 18.0, 64, 64)
var rewind_gap := 12.0  # between the rewind and pause buttons
var list_position := Vector2(174, 16)  # beside the CC button, like the captions
var max_list_width := 1090.0  # as wide as its longest speech needs, up to this
var min_list_width := 420.0
var list_bottom := Episode.BAR_TOP - 12.0  # the list grows down to here, then scrolls
var list_pad := 10.0
var scrollbar_width := 14.0
var row_gap := 4.0
var row_pad := Vector2(8, 5)
var head_size := 44.0
var play_size := 36.0
var column_gap := 10.0
var divider_height := 13.0
var font_size := 24
var header_height := 40.0
var header_font_size := 21
var header_play_size := 30.0

var dim_color := Color(0.1, 0.08, 0.06, 0.35)
var list_color := Color(1.0, 1.0, 1.0, 0.94)
var npc_row_color := Color(0.95, 0.94, 0.91)
var you_row_color := Color(0.86, 0.94, 0.84)
var l1_row_color := Color(0.82, 0.9, 1.0)  # a translated row, as in the captions
var playing_edge_color := Color(0.9, 0.55, 0.15)
var header_color := Color(0.24, 0.36, 0.52)
var header_ink := Color.WHITE
var divider_color := Color(0.6, 0.55, 0.48)
var ink := Color(0.15, 0.12, 0.1)

var _button: _Icon
var _rewind: _Icon
var _screen: Control  # everything that shows only while paused
var _cc: TextureButton
var _list: Panel
var _scroll: ScrollContainer
var _content: Control
var _player: AudioStreamPlayer
var _rows: Array = []  # [{panel style, play button}] by history index
var _translated := {}  # history index -> true
var _playing := -1     # history index, or -1
var _play_serial := 0
var _heads := {}       # speaker -> their head, trimmed


func _ready() -> void:
	layer = 10  # over the bar, HUDs, captions and town.gd's shield (9), under the dashboard (11)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	add_child(_player)
	_build_screen()
	_button = _Icon.new("pause")
	_button.position = button_rect.position
	_button.size = button_rect.size
	_button.pressed.connect(toggle)
	add_child(_button)


func _process(_delta: float) -> void:
	_button.visible = is_paused() or can_pause()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_SPACE:
		toggle()
	elif is_paused() and event.keycode == KEY_ESCAPE:
		resume()
	elif is_paused() and event.keycode == KEY_C:
		_toggle_captions()
	else:
		return
	get_viewport().set_input_as_handled()


func is_paused() -> bool:
	return _screen.visible


## Not over the opening card (nothing's running yet) or in the sprite tools.
func can_pause() -> bool:
	if Episode.intro_up():
		return false
	var scene := get_tree().current_scene
	return scene != null and not scene.scene_file_path.begins_with("res://scenes/tools/")


func toggle() -> void:
	if is_paused():
		resume()
	else:
		pause()


func pause() -> void:
	if is_paused() or not can_pause():
		return
	get_tree().paused = true
	Episode.captions.visible = false  # the list takes its place
	Episode.hover.clear()
	_translated.clear()
	_screen.visible = true
	_button.kind = "play"
	_rewind.visible = not Episode.scenes.is_empty()
	Episode.captions.style_cc_button(_cc, Episode.captions.on)
	_rebuild()
	_scroll_to_end()
	Episode.captions.logged.emit("pause", "")


## Back to the game where it stopped. Also called on every change of place
## (Episode.go_to), so a jump from the dashboard never leaves it frozen.
func resume() -> void:
	if not is_paused():
		return
	_stop()
	_screen.visible = false
	_button.kind = "pause"
	Episode.captions.visible = true
	get_tree().paused = false
	Episode.captions.logged.emit("resume", "")


# --- the review list -----------------------------------------------------------------

func _build_screen() -> void:
	_screen = Control.new()
	_screen.size = Vector2(1280, 720)
	_screen.visible = false
	add_child(_screen)
	var dim := ColorRect.new()  # takes every click meant for the game: a click on it goes on
	dim.color = dim_color
	dim.size = _screen.size
	dim.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			resume())
	_screen.add_child(dim)
	_cc = Episode.captions.make_cc_button(Episode.captions.button_rect)
	_cc.pressed.connect(_toggle_captions)
	_screen.add_child(_cc)
	_rewind = _Icon.new("rewind")
	_rewind.position = button_rect.position - Vector2(button_rect.size.x + rewind_gap, 0)
	_rewind.size = button_rect.size
	_rewind.pressed.connect(func(): _play_from(Episode.scenes.size() - 1))
	_screen.add_child(_rewind)
	_list = Panel.new()
	_list.position = list_position
	var sb := StyleBoxFlat.new()
	sb.bg_color = list_color
	sb.set_corner_radius_all(10)
	_list.add_theme_stylebox_override("panel", sb)
	_screen.add_child(_list)
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(list_pad, list_pad)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.add_child(_scroll)
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_content)


func _toggle_captions() -> void:
	Episode.captions.toggle()
	Episode.captions.style_cc_button(_cc, Episode.captions.on)
	_rebuild()
	_scroll_to_end()


## Draws the list again from Episode.history. Every size is worked out here,
## from the measured text, not read back from the Labels.
func _rebuild() -> void:
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	_rows.clear()
	var text_on: bool = Episode.captions.on
	var history: Array = Episode.history
	_list.visible = not history.is_empty()
	var row_w := row_pad.x * 2.0 + head_size + column_gap + play_size
	if text_on:
		row_w = _text_row_width()
	else:
		for i in _titled_scenes():
			row_w = maxf(row_w, _header_width(i))
	var y := 0.0
	for i in history.size():
		if i > 0:
			y += row_gap
		var scene: int = history[i]["scene"]
		if scene >= 0:
			if i == 0 or history[i - 1]["scene"] != scene:
				_add_header(scene, y, row_w)
				y += header_height + row_gap
		elif i > 0:
			if history[i]["visit"] != history[i - 1]["visit"]:
				_add_divider(y, row_w)
				y += divider_height
		y += _add_row(i, y, row_w, text_on)
	_content.custom_minimum_size = Vector2(row_w, y)
	var h := minf(y, list_bottom - list_position.y - list_pad * 2.0)
	_scroll.size = Vector2(row_w + scrollbar_width, h)
	_list.size = Vector2(row_w + scrollbar_width + list_pad * 2.0, h + list_pad * 2.0)


## The row width that fits the longest speech in either language, so that
## translating a row doesn't resize the list.
func _text_row_width() -> float:
	var font := _list.get_theme_default_font()
	var w := 0.0
	for speech in Episode.history:
		for in_l1 in [false, true]:
			var text := Phrases.joined(Episode.l1() if in_l1 else Episode.language, speech["ids"], in_l1)
			w = maxf(w, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	w += _text_x() + row_pad.x + 4.0
	for i in _titled_scenes():
		w = maxf(w, _header_width(i))
	var frame := list_pad * 2.0 + scrollbar_width
	return clampf(w, min_list_width - frame, max_list_width - frame)


## Where a row's text starts.
func _text_x() -> float:
	return row_pad.x + head_size + column_gap + play_size + column_gap


## The scenes with something said in them: the ones the list has headers for.
func _titled_scenes() -> Array:
	var out: Array = []
	for speech in Episode.history:
		if speech["scene"] >= 0 and not speech["scene"] in out:
			out.append(speech["scene"])
	return out


func _header_width(scene: int) -> float:
	var font := _list.get_theme_default_font()
	return ceilf(font.get_string_size(Episode.scenes[scene]["title"], HORIZONTAL_ALIGNMENT_LEFT, -1, header_font_size).x) \
			+ header_play_size + column_gap + row_pad.x * 2.0 + 6.0


## A scene's title and the button that plays from there.
func _add_header(scene: int, y: float, w: float) -> void:
	var bar := Panel.new()
	bar.position = Vector2(0, y)
	bar.size = Vector2(w, header_height)
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	var sb := StyleBoxFlat.new()
	sb.bg_color = header_color
	sb.set_corner_radius_all(8)
	bar.add_theme_stylebox_override("panel", sb)
	_content.add_child(bar)
	var play := _Icon.new("play")
	play.position = Vector2(row_pad.x, (header_height - header_play_size) / 2.0)
	play.size = Vector2(header_play_size, header_play_size)
	play.pressed.connect(_play_from.bind(scene))
	bar.add_child(play)
	var title := Label.new()
	title.text = Episode.scenes[scene]["title"]
	title.add_theme_font_size_override("font_size", header_font_size)
	title.add_theme_color_override("font_color", header_ink)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.position = Vector2(row_pad.x + header_play_size + column_gap, 0)
	title.size = Vector2(w - title.position.x - row_pad.x, header_height)
	bar.add_child(title)


## Back to the start of a scene, and on from there (unpaused).
func _play_from(scene: int) -> void:
	Episode.captions.logged.emit("rewind", Episode.scenes[scene]["title"])
	Episode.rewind.call_deferred(scene)  # not while its button is still handling the click


func _add_divider(y: float, w: float) -> void:
	var line := ColorRect.new()
	line.color = divider_color
	line.position = Vector2(0, y + (divider_height - row_gap - 2.0) / 2.0)
	line.size = Vector2(w, 2)
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	_content.add_child(line)


## Adds the row for history[i] at y; returns its height.
func _add_row(i: int, y: float, w: float, text_on: bool) -> float:
	var speech: Dictionary = Episode.history[i]
	var you: bool = speech["speaker"] == "you"
	var in_l1: bool = _translated.has(i)
	var text_x := _text_x()
	var text_w := w - text_x - row_pad.x
	var h := head_size
	var label: Label
	if text_on:
		label = Label.new()
		label.text = Phrases.joined(Episode.l1() if in_l1 else Episode.language, speech["ids"], in_l1)
		label.add_theme_font_size_override("font_size", font_size)
		label.add_theme_color_override("font_color", ink)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var font := label.get_theme_font("font")
		h = maxf(h, ceilf(font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, text_w, font_size).y))
	var row := Panel.new()
	row.position = Vector2(0, y)
	row.size = Vector2(w, h + row_pad.y * 2.0)
	row.mouse_filter = Control.MOUSE_FILTER_PASS  # the wheel scrolls the list
	var sb := StyleBoxFlat.new()
	sb.bg_color = l1_row_color if text_on and in_l1 else (you_row_color if you else npc_row_color)
	sb.border_color = playing_edge_color
	sb.set_corner_radius_all(8)
	row.add_theme_stylebox_override("panel", sb)
	_content.add_child(row)
	var middle := row.size.y / 2.0
	row.add_child(_make_head(speech["speaker"], Vector2(row_pad.x, middle - head_size / 2.0)))
	var play := _Icon.new("play")
	play.position = Vector2(row_pad.x + head_size + column_gap, middle - play_size / 2.0)
	play.size = Vector2(play_size, play_size)
	play.disabled = not _has_recording(speech)
	play.pressed.connect(_on_play.bind(i))
	row.add_child(play)
	if text_on:
		label.position = Vector2(text_x, row_pad.y)
		label.size = Vector2(text_w, h)
		row.add_child(label)
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.gui_input.connect(_on_row_input.bind(i))
	_rows.append({"style": sb, "play": play})
	_mark_row(i)
	return row.size.y


## The speaker's own head, or a plain figure (the player, and anyone with no
## art yet).
func _make_head(speaker: String, pos: Vector2) -> Control:
	var tex := _head_texture(speaker)
	var head: Control
	if tex:
		var r := TextureRect.new()
		r.texture = tex
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		head = r
	else:
		head = _Figure.new()
	head.position = pos
	head.size = Vector2(head_size, head_size)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return head


## The speaker's Neutral head without its empty margins, so everyone's is the
## same size in the list (null if they have no art).
func _head_texture(speaker: String) -> Texture2D:
	if not _heads.has(speaker):
		var tex: AtlasTexture = null
		var data := Cast.data(speaker)
		if data and data.head_sprites.has("Neutral"):
			tex = AtlasTexture.new()
			tex.atlas = load(data.head_sprites["Neutral"])
			tex.region = tex.atlas.get_image().get_used_rect()
		_heads[speaker] = tex
	return _heads[speaker]


func _on_row_input(event: InputEvent, i: int) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if _translated.has(i):
		_translated.erase(i)
	else:
		_translated[i] = true
	var id := "+".join(PackedStringArray(Episode.history[i]["ids"]))
	Episode.captions.logged.emit("translate" if _translated.has(i) else "untranslate", id)
	get_viewport().set_input_as_handled()
	_rebuild.call_deferred()  # not while the row is still handling its click


## The newest speech in view (the scroll range is only known a frame later).
func _scroll_to_end() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_scroll.scroll_vertical = int(_content.custom_minimum_size.y)


# --- hearing a speech again ------------------------------------------------------------

func _has_recording(speech: Dictionary) -> bool:
	for id in speech["ids"]:
		if Episode._clip_path(id, speech["speaker"]) == "":
			return false
	return true


## Plays a row, or stops it if it's the one playing.
func _on_play(i: int) -> void:
	var same := i == _playing
	_stop()
	if same:
		return
	_play_serial += 1
	var serial := _play_serial
	_playing = i
	_mark_row(i)
	var speech: Dictionary = Episode.history[i]
	Episode.captions.logged.emit("review", "+".join(PackedStringArray(speech["ids"])))
	_player.bus = speech["bus"]
	for id in speech["ids"]:
		_player.stream = Episode._load_clip(Episode._clip_path(id, speech["speaker"]))
		_player.volume_db = Episode.voice_gain_db(speech["speaker"], id)
		_player.play()
		await _player.finished
		if serial != _play_serial:
			return
	_stop()


func _stop() -> void:
	_play_serial += 1
	_player.stop()
	var was := _playing
	_playing = -1
	_mark_row(was)


func _mark_row(i: int) -> void:
	if i < 0 or i >= _rows.size():
		return
	_rows[i]["style"].set_border_width_all(3 if i == _playing else 0)
	_rows[i]["play"].kind = "stop" if i == _playing else "play"


# --- drawn in code ---------------------------------------------------------------------

## A button in the CC button's style (white, thick black outline): "pause",
## "play", "stop" or "rewind" (back to the start).
class _Icon:
	extends BaseButton
	var kind: String:
		set(v):
			kind = v
			queue_redraw()

	func _init(k: String) -> void:
		kind = k
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _draw() -> void:
		var s := size.x
		var black := Color(0, 0, 0, 0.3) if disabled else Color.BLACK
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1.0, 0.93, 0.75) if is_hovered() and not disabled else Color.WHITE
		sb.border_color = black
		sb.set_border_width_all(maxi(2, roundi(s * 0.065)))
		sb.set_corner_radius_all(roundi(s * 0.2))
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		match kind:
			"pause":
				draw_rect(Rect2(s * 0.29, s * 0.26, s * 0.14, s * 0.48), black)
				draw_rect(Rect2(s * 0.57, s * 0.26, s * 0.14, s * 0.48), black)
			"play":
				draw_colored_polygon(PackedVector2Array([Vector2(s * 0.34, s * 0.24),
						Vector2(s * 0.76, s * 0.5), Vector2(s * 0.34, s * 0.76)]), black)
			"stop":
				draw_rect(Rect2(s * 0.31, s * 0.31, s * 0.38, s * 0.38), black)
			"rewind":
				draw_rect(Rect2(s * 0.25, s * 0.27, s * 0.09, s * 0.46), black)
				draw_colored_polygon(PackedVector2Array([Vector2(s * 0.74, s * 0.25),
						Vector2(s * 0.38, s * 0.5), Vector2(s * 0.74, s * 0.75)]), black)


## The player: a plain head and shoulders.
class _Figure:
	extends Control

	func _draw() -> void:
		var s := size.x
		var c := Color(0.36, 0.5, 0.36)
		draw_circle(Vector2(s * 0.5, s * 0.32), s * 0.2, c, true, -1.0, true)
		var pts := PackedVector2Array()
		for k in 25:
			var a := PI + PI * k / 24.0
			pts.append(Vector2(s * 0.5 + cos(a) * s * 0.36, s * 0.94 + sin(a) * s * 0.36))
		draw_colored_polygon(pts, c)
