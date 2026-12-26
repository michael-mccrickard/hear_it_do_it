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
## Above the button while paused: the episode menu (the playable episodes by
## title, in L2, translated on a click; each one's play button starts it from
## its opening card, the one being played too) and Exit, which asks first. Esc pauses, closes one of those
## two, or goes on.
##
## Playing a row uses this layer's own audio player, so the line that was cut
## short by the pause isn't touched. Episode makes this (Episode.pause_menu).

## Layout (screen pixels).
var button_rect := Rect2(1280.0 - 16.0 - 64.0, Episode.BAR_TOP + 18.0, 64, 64)
var rewind_gap := 12.0  # between the rewind, pause, menu and exit buttons
var list_position := Vector2(174, 16)  # beside the CC button, like the captions
var max_list_width := 1014.0  # as wide as its longest speech needs, up to this (clear of the menu buttons)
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
## The episode menu and the exit question, left of their buttons.
var popup_pad := 16.0
var popup_font_size := 24
var popup_title_size := 28
var popup_row_height := 48.0
var popup_gap := 8.0
var popup_button_width := 170.0

var dim_color := Color(0.1, 0.08, 0.06, 0.35)
var list_color := Color(1.0, 1.0, 1.0, 0.94)
var npc_row_color := Color(0.95, 0.94, 0.91)
var you_row_color := Color(0.86, 0.94, 0.84)
var l1_row_color := Color(0.82, 0.9, 1.0)  # a translated row, as in the captions
var playing_edge_color := Color(0.9, 0.55, 0.15)
var header_color := Color(0.24, 0.36, 0.52)
var header_ink := Color.WHITE
var popup_edge_color := Color.BLACK
var popup_row_hover := Color(1.0, 0.93, 0.75)
var divider_color := Color(0.6, 0.55, 0.48)
var ink := Color(0.15, 0.12, 0.1)

var _button: _Icon
var _rewind: _Icon
var _menu: _Icon
var _exit: _Icon
var _popup: Panel      # the episode menu or the exit question, while one is open
var _popup_kind := ""  # "menu", "exit", or "" for none
var _menu_l1 := {}     # episode number -> true while its title is translated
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
	elif event.keycode == KEY_ESCAPE:
		if _popup_kind != "":
			_close_popup()
		else:
			toggle()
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
	_close_popup()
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
	_menu = _side_button("menu", 1)
	_exit = _side_button("exit", 2)
	_exit.visible = not OS.has_feature("web")  # a browser tab can't be quit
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


# --- the episode menu and Exit -------------------------------------------------------------

## A button that opens a popup, `n` places above the pause button.
func _side_button(kind: String, n: int) -> _Icon:
	var b := _Icon.new(kind)
	b.position = button_rect.position - Vector2(0, (button_rect.size.y + rewind_gap) * n)
	b.size = button_rect.size
	b.pressed.connect(_toggle_popup.bind(kind))
	_screen.add_child(b)
	return b


func _toggle_popup(kind: String) -> void:
	var same := kind == _popup_kind
	_close_popup()
	if same:
		return
	_stop()  # a speech being played again
	_popup_kind = kind
	_menu_l1.clear()  # the titles start in L2 each time
	_popup = Panel.new()
	_popup.add_theme_stylebox_override("panel", _box(Color.WHITE, 12, 4))
	_screen.add_child(_popup)
	if kind == "menu":
		_fill_menu()
	else:
		_fill_exit()
	# Its right edge beside the buttons, its bottom level with the lower one's.
	_popup.position = Vector2(button_rect.position.x - rewind_gap - _popup.size.x,
			_menu.position.y + _menu.size.y - _popup.size.y)


func _close_popup() -> void:
	if _popup:
		_popup.queue_free()
		_popup = null
	_popup_kind = ""


## The playable episodes, as CONTINUE finds them (not the dance test): a play
## button that starts the episode, and its title in L2, which a click
## translates into L1 and back, as in the review list.
func _fill_menu() -> void:
	var font := _list.get_theme_default_font()
	var heading := UiText.t("pause_episodes", Episode.l1())
	var w := font.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, popup_title_size).x
	var text_x := row_pad.x + play_size + column_gap
	var episodes: Array = Episode.EPISODES.keys().filter(func(n):
		return Episode.story(n).built() and Episode.story(n).in_sequence())
	for n in episodes:  # wide enough for either language
		for lang in [Episode.language, Episode.l1()]:
			w = maxf(w, text_x + row_pad.x * 2.0 + font.get_string_size(_menu_title(n, lang), HORIZONTAL_ALIGNMENT_LEFT, -1, popup_font_size).x)
	w = ceilf(w) + 4.0
	var y := _popup_text(heading, popup_pad, w, popup_title_size) + popup_gap
	for n in episodes:
		var here: bool = n == Episode.episode_num
		var in_l1: bool = _menu_l1.has(n)
		var row := Panel.new()
		row.position = Vector2(popup_pad, y)
		row.size = Vector2(w, popup_row_height)
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var sb := _box(l1_row_color if in_l1 else (header_color if here else npc_row_color), 8, 3 if here else 0)
		sb.border_color = header_color
		row.add_theme_stylebox_override("panel", sb)
		row.gui_input.connect(_on_menu_row_input.bind(n))
		_popup.add_child(row)
		var play := _Icon.new("play")
		play.position = Vector2(row_pad.x, (popup_row_height - play_size) / 2.0)
		play.size = Vector2(play_size, play_size)
		play.pressed.connect(func(): Episode.set_episode.call_deferred(n))
		row.add_child(play)
		var title := Label.new()
		title.text = _menu_title(n, Episode.l1() if in_l1 else Episode.language)
		title.add_theme_font_size_override("font_size", popup_font_size)
		title.add_theme_color_override("font_color", header_ink if here and not in_l1 else ink)
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.position = Vector2(text_x, 0)
		title.size = Vector2(w - text_x - row_pad.x, popup_row_height)
		row.add_child(title)
		y += popup_row_height + popup_gap
	_popup.size = Vector2(w + popup_pad * 2.0, y - popup_gap + popup_pad)


func _menu_title(n: int, lang: String) -> String:
	return "%d.  %s" % [n, Episode.episode_title(n, lang)]


func _on_menu_row_input(event: InputEvent, n: int) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if _menu_l1.has(n):
		_menu_l1.erase(n)
	else:
		_menu_l1[n] = true
	get_viewport().set_input_as_handled()
	_refill_menu.call_deferred()  # not while the row is still handling its click


func _refill_menu() -> void:
	if _popup_kind != "menu":
		return
	for c in _popup.get_children():
		_popup.remove_child(c)
		c.queue_free()
	_fill_menu()


## Exit asks first: the episode starts over the next time.
func _fill_exit() -> void:
	var lang: String = Episode.l1()
	var font := _list.get_theme_default_font()
	var note := UiText.t("pause_exit_note", lang)
	var w := ceilf(maxf(font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, popup_font_size).x,
			popup_button_width * 2.0 + popup_gap)) + 4.0
	var y := _popup_text(UiText.t("pause_exit_title", lang), popup_pad, w, popup_title_size) + popup_gap
	y = _popup_text(note, y, w, popup_font_size) + popup_gap * 2.0
	var x := popup_pad + w - popup_button_width
	var yes := _popup_button(UiText.t("pause_exit", lang), Rect2(x, y, popup_button_width, popup_row_height), header_color, header_ink)
	yes.pressed.connect(func(): get_tree().quit())
	x -= popup_button_width + popup_gap
	var no := _popup_button(UiText.t("pause_cancel", lang), Rect2(x, y, popup_button_width, popup_row_height), npc_row_color, ink)
	no.pressed.connect(_close_popup)
	_popup.size = Vector2(w + popup_pad * 2.0, y + popup_row_height + popup_pad)


## A line of text in the popup at y; returns where it ends.
func _popup_text(text: String, y: float, w: float, fs: int) -> float:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", ink)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = Vector2(popup_pad, y)
	l.size = Vector2(w, ceilf(l.get_theme_default_font().get_height(fs)))
	_popup.add_child(l)
	return y + l.size.y


func _popup_button(text: String, rect: Rect2, color: Color, text_color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", popup_font_size)
	b.add_theme_stylebox_override("normal", _box(color, 8, 0))
	b.add_theme_color_override("font_color", text_color)
	for state in ["hover", "pressed"]:
		b.add_theme_stylebox_override(state, _box(popup_row_hover, 8, 0))
		b.add_theme_color_override("font_%s_color" % state, ink)
	b.position = rect.position
	b.size = rect.size
	_popup.add_child(b)
	return b


func _box(color: Color, radius: int, edge: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.border_color = popup_edge_color
	sb.set_border_width_all(edge)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	return sb


# --- the list's contents -------------------------------------------------------------------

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


## The newest speech in view. The scroll range is only known a few frames
## later, more for a long list, so it tries until it's there.
func _scroll_to_end() -> void:
	var end := int(_content.custom_minimum_size.y - _scroll.size.y)
	for k in 20:
		await get_tree().process_frame
		_scroll.scroll_vertical = end
		if _scroll.scroll_vertical >= end - 1:
			return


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
## "play", "stop", "rewind" (back to the start), "menu" (a list) or "exit"
## (an arrow out of a door).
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
			"menu":
				for k in 3:
					var y := s * (0.3 + 0.2 * k)
					draw_circle(Vector2(s * 0.28, y), s * 0.05, black, true, -1.0, true)
					draw_rect(Rect2(s * 0.4, y - s * 0.04, s * 0.36, s * 0.08), black)
			"exit":
				var w := s * 0.075
				draw_polyline(PackedVector2Array([Vector2(s * 0.5, s * 0.25), Vector2(s * 0.25, s * 0.25),
						Vector2(s * 0.25, s * 0.75), Vector2(s * 0.5, s * 0.75)]), black, w)
				draw_line(Vector2(s * 0.4, s * 0.5), Vector2(s * 0.66, s * 0.5), black, w)
				draw_colored_polygon(PackedVector2Array([Vector2(s * 0.62, s * 0.35),
						Vector2(s * 0.8, s * 0.5), Vector2(s * 0.62, s * 0.65)]), black)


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
