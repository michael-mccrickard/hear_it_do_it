extends Node
## The machinery every episode shares. Registered as the autoload "Episode",
## so it survives scene changes. Holds the language, which episode is being
## played, the voice player (with a caption fallback for lines that have no
## recording yet), the opening card and the carried crate.
##
## Each episode's own content and state live in its Story
## (scripts/episodes/episode_<n>.gd, autoloads Ep1, Ep2, ...); every line's
## text lives in Phrases.
##
## Languages: `language` is L2, the language being learned and spoken by
## every character. L1 (l1()) is the one the learner already knows: the
## other of es / en. Text meant for the learner (the opening card, the
## dashboard's language buttons) is in L1.

## The places, shared by every episode.
const TOWN_SCENE := "res://scenes/town.tscn"
const PRODUCE_SCENE := "res://scenes/produce_store.tscn"
const POST_OFFICE_SCENE := "res://scenes/post_office.tscn"
const SHOP_SCENES := {
	"bakery": "res://scenes/bakery.tscn",
	"clothing": "res://scenes/clothing_store.tscn",
	"beverage": "res://scenes/beverage_store.tscn",
}

## The episodes, by number: the autoload holding each one's Story. The
## dashboard's episode menu lists them. Titles are UiText "ep<n>_title"
## (episode_title()).
const EPISODES := {
	1: {"story": "Ep1"},
	2: {"story": "Ep2"},
	3: {"story": "Ep3"},
	4: {"story": "Ep4"},
}

signal language_changed
signal episode_changed
## The carried crate at the bottom of the screen was clicked.
signal carried_crate_clicked
signal _line_done

## L2: the language being learned ("es" = Learn Spanish, the default).
var language := "es"
## The episode being played (a key of EPISODES). Episodes don't share game
## state: picking one resets everything and starts it from its opening card.
## Only the language carries over.
var episode_num := 1
## True once the player has pressed START on the opening card.
var intro_shown := false
## Goes up on every reset(), so work left over from before one can tell.
var reset_serial := 0

# --- inventory bar and the world ------------------------------------------------
## The inventory bar: the bottom BAR_HEIGHT px of every screen, drawn over the
## place. Whatever the player carries (crate, list and money, poster, dog)
## sits in it. Each place is authored at 1280x720 and fit_place() shrinks it
## into the area above the bar (scaled about the screen's center line).
const BAR_HEIGHT := 100.0
const BAR_TOP := 720.0 - BAR_HEIGHT
const WORLD_SCALE := BAR_TOP / 720.0
const WORLD_OFFSET_X := 640.0 * (1.0 - WORLD_SCALE)
var bar_color := Color(0.33, 0.27, 0.21)
var bar_edge_color := Color(0.2, 0.16, 0.12)
var bar_edge_width := 4

var _bar: Panel


## Called by each place on _ready with its scene root: shrinks the place
## into the area above the inventory bar. The scenes stay authored in
## 1280x720 design pixels (what the editor shows); global positions are
## screen positions as before.
func fit_place(root: Node2D) -> void:
	root.scale = Vector2.ONE * WORLD_SCALE
	root.position = Vector2(WORLD_OFFSET_X, 0)


## Vertical center of the inventory bar.
func bar_center_y() -> float:
	return BAR_TOP + BAR_HEIGHT / 2.0


func _build_bar() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4  # under the map button (5), carried crate (6), HUDs (7), captions (8)
	add_child(layer)
	_bar = Panel.new()
	_bar.position = Vector2(0, BAR_TOP)
	_bar.size = Vector2(1280, BAR_HEIGHT)
	_bar.mouse_filter = Control.MOUSE_FILTER_STOP  # clicks on the bar don't reach the place
	var sb := StyleBoxFlat.new()
	sb.bg_color = bar_color
	sb.border_color = bar_edge_color
	sb.border_width_top = bar_edge_width
	_bar.add_theme_stylebox_override("panel", sb)
	layer.add_child(_bar)


var _flight: CanvasLayer


func _build_flight() -> void:
	_flight = CanvasLayer.new()
	_flight.layer = Layers.FLIGHT_CANVAS
	add_child(_flight)


## Moves a place's sprite onto the flight layer, above the inventory bar and
## the HUDs, for its trip into or out of the bar. It keeps its look (global
## transform); from here on its position and scale are screen values. If
## `keeper` (the place) leaves first, the sprite goes with it.
func lift_to_top(node: Node2D, keeper: Node) -> void:
	node.reparent(_flight, true)
	node.z_index = 0
	var ref = weakref(node)  # it may be freed before the keeper leaves
	keeper.tree_exiting.connect(func():
		var n = ref.get_ref()
		if n and n.get_parent() == _flight:
			n.queue_free()
	, CONNECT_ONE_SHOT)


## Puts a flown sprite back into a place (keeping its look), in a layer.
func set_down(node: Node2D, parent: Node, layer: int) -> void:
	node.reparent(parent, true)
	node.z_index = layer


## An episode's HUD sits in the inventory spot (Episode 2's poster): captions
## move up above it, to caption_raise px from the bottom.
var caption_raised := false
var caption_raise := 130.0

var _player: AudioStreamPlayer
var _caption: Label
var _serial := 0


func _ready() -> void:
	_load_last_episode()
	_player = AudioStreamPlayer.new()
	add_child(_player)
	_player.finished.connect(func(): _line_done.emit())

	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	_caption = Label.new()
	_caption.position = Vector2(0, BAR_TOP - 54.0)
	_caption.size = Vector2(1280, 46)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 26)
	_caption.add_theme_color_override("font_color", Color(0.25, 0.2, 0.15))
	_caption.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.85))
	_caption.add_theme_constant_override("outline_size", 6)
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.visible = false
	layer.add_child(_caption)
	_build_bar()
	_build_flight()
	_update_title()
	episode_changed.connect(_update_title)
	_build_carry()
	_build_intro()


## L1: the language the learner already knows.
## With two languages it's simply the other one; a third language would make
## this a setting of its own. Everything that needs L1 asks here.
func l1() -> String:
	return l1_for(language)


## The learner's L1 when learning `l2` (the dashboard labels each language
## button in it).
func l1_for(l2: String) -> String:
	return "en" if l2 == "es" else "es"


## An episode's title, in `lang` (L1 by default).
func episode_title(n: int, lang := "") -> String:
	return UiText.t("ep%d_title" % n, lang if lang != "" else l1())


## Switches the language being learned and starts the episode over from the
## opening card (lines already heard were in the other language).
func set_language(lang: String) -> void:
	if lang == language:
		return
	language = lang
	reset()
	language_changed.emit()
	go_to(TOWN_SCENE)


## Starts an episode from its opening card (the dashboard's episode menu).
## Picking the current one restarts it.
## The window title: "Hear It, Do It -- Episode <n>".
## Waits a frame first: at startup the window takes the project name after
## the autoloads' _ready.
func _update_title() -> void:
	await get_tree().process_frame
	get_window().title = "Hear It, Do It -- Episode %d" % episode_num


func set_episode(n: int) -> void:
	episode_num = n
	_save_last_episode()
	reset()
	episode_changed.emit()
	go_to(TOWN_SCENE)


## The last episode started is saved here and opens again next launch.
const SETTINGS_PATH := "user://settings.cfg"


func _load_last_episode() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	var n: int = cfg.get_value("game", "last_episode", episode_num)
	if EPISODES.has(n):
		episode_num = n


func _save_last_episode() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)  # keep anything else in it
	cfg.set_value("game", "last_episode", episode_num)
	cfg.save(SETTINGS_PATH)


## The Story of an episode (the current one by default).
func story(n := episode_num) -> Story:
	return get_node("/root/" + EPISODES[n]["story"])


func all_stories() -> Array:
	return EPISODES.keys().map(func(n): return story(n))


## Back to the very start: every episode's state, the opening card, the
## carried crate (the 0 key, a language switch, picking an episode).
func reset() -> void:
	reset_serial += 1
	intro_shown = false
	hide_intro()
	clear_carried()
	for s in all_stories():
		s.reset()


## Debug jump keys, on every screen. Number keys (top row or keypad)
## rather than F keys, which macOS keeps for brightness, volume and so on.
##   1 / 2: Episode 1, carrying round 1 / round 2's first crate
##   3:     Episode 1, the shopping act
##   4 / 5: Episode 2, carrying round 1 / round 2's first crate
##   6:     Episode 2, the search (back at the stand, as it starts)
##   7 / 8: Episode 3, on the map about to fetch the bakery's / the
##          clothing store's order
##   9:     Episode 3, the contest (on the map, orders done)
##   0:     restart the current episode (opening card on the map)
##   Shift+1: Episode 4, on the map carrying the first box (money in hand)
##   Shift+2: Episode 4, on the map with the four orders on the board
##   Shift+3: Episode 4, at the post office with the four boxes
##   Shift+4: Episode 4, everything mailed, on the map (Julia's note waiting)
##   Shift+5: Episode 4, the wine asked for, on the map
## The map and the produce store also toggle their debug line with ` (or F1).
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k: int = event.keycode
	if k >= KEY_KP_0 and k <= KEY_KP_9:
		k = KEY_0 + (k - KEY_KP_0)
	if event.shift_pressed:
		match k:
			KEY_1, KEY_EXCLAM: Ep4.debug_carry_first()
			KEY_2, KEY_AT: Ep4.debug_board()
			KEY_3, KEY_NUMBERSIGN: Ep4.debug_four_boxes()
			KEY_4, KEY_DOLLAR: Ep4.debug_note()
			KEY_5, KEY_PERCENT: Ep4.debug_wine()
			_:
				return
		get_viewport().set_input_as_handled()
		return
	match k:
		KEY_1: Ep1.debug_start_delivery(0)
		KEY_2: Ep1.debug_start_delivery(1)
		KEY_3: Ep1.debug_start_shopping()
		KEY_4: Ep2.debug_start_delivery(0)
		KEY_5: Ep2.debug_start_delivery(1)
		KEY_6: Ep2.debug_start_search()
		KEY_7: Ep3.debug_start_order(0)
		KEY_8: Ep3.debug_start_order(1)
		KEY_9: Ep3.debug_start_contest()
		KEY_0:
			reset()
			go_to(TOWN_SCENE)
		_:
			return
	get_viewport().set_input_as_handled()


## Debug jumps (number keys, above) go into an episode past its opening card.
func debug_enter(n: int) -> void:
	if episode_num != n:
		episode_num = n
		_save_last_episode()
		episode_changed.emit()
	intro_shown = true
	hide_intro()


func go_to(scene_path: String) -> void:
	stop_voice()
	get_tree().change_scene_to_file(scene_path)


func go_to_shop(shop_id: String) -> void:
	go_to(SHOP_SCENES[shop_id])


func item_texture(item_id: String) -> Texture2D:
	return load("res://art/props/%s.png" % item_id)


# --- voice -------------------------------------------------------------------------

## Plays an episode line in a speaker's voice and returns when it ends (or is
## stopped). With no recording, shows the text as a caption for a reading-length pause.
## Returns true if the line played to the end, false if something cut it off.
func play_line(clip_id: String, speaker: String) -> bool:
	stop_voice()
	_serial += 1
	var serial := _serial
	var path := _clip_path(clip_id, speaker)
	var stream: AudioStream = _load_clip(path) if path != "" else null
	if stream:
		_player.stream = stream
		_player.play()
		await _line_done
		return serial == _serial
	var text: String = Phrases.text(language, clip_id)
	if text == "":
		text = clip_id
	_place_caption()
	_caption.text = "[no audio] %s: %s" % [UiText.t("speaker_" + speaker, l1()), text]
	_caption.visible = true
	var secs := 0.6 + 0.3 * text.split(" ").size()
	get_tree().create_timer(secs).timeout.connect(func():
		if serial == _serial:
			_line_done.emit()
	)
	await _line_done
	if serial == _serial:
		_caption.visible = false
		return true
	return false


## A caption that stays up until the next line or stop_voice() (for notes like
## "not built yet").
func show_note(text: String) -> void:
	_place_caption()
	_caption.text = text
	_caption.visible = true


## Captions sit just above the inventory bar.
func _place_caption() -> void:
	_caption.position.y = BAR_TOP - 54.0


## Milliseconds left in the line now playing (-1 if no recording is playing).
func remaining_ms() -> int:
	if _player.playing and _player.stream:
		return int((_player.stream.get_length() - _player.get_playback_position()) * 1000.0)
	return -1


func stop_voice() -> void:
	_serial += 1
	_caption.visible = false
	if _player.playing:
		_player.stop()
	_line_done.emit()


func _clip_path(clip_id: String, speaker: String) -> String:
	for ext in ["mp3", "ogg", "wav"]:
		var p := "res://audio/%s/%s/%s.%s" % [language, speaker, clip_id, ext]
		if ResourceLoader.exists(p) or FileAccess.file_exists(p):
			return p
	return ""


func _load_clip(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path)
	if path.ends_with(".mp3"):
		var mp3 := AudioStreamMP3.new()
		mp3.data = FileAccess.get_file_as_bytes(path)
		return mp3
	if path.ends_with(".ogg"):
		return AudioStreamOggVorbis.load_from_file(path)
	return null


# --- opening card --------------------------------------------------------------------
# Shown on the town map at the very start of the episode, in L1, over a dim
# backdrop that blocks the map. Its text is UiText "ep<n>_intro_title" /
# "ep<n>_intro_body" (plus the Story's intro_note()), and START does whatever the Story's start() does. An episode
# that isn't built yet shows its card with no START button.

var intro_width := 760.0
var intro_title_size := 52
var intro_body_size := 28
var intro_button_size := 30
var intro_paper_color := Color(0.99, 0.96, 0.88)
var intro_border_color := Color(0.85, 0.55, 0.2)
var intro_ink_color := Color(0.25, 0.2, 0.15)
var intro_title_color := Color(0.75, 0.3, 0.1)
var intro_button_color := Color(0.3, 0.6, 0.25)

var _intro: Control
var _intro_title: Label
var _intro_body: Label
var _intro_start: Button
var _intro_note: PanelContainer
var _intro_note_label: Label
var intro_note_size := 30
var intro_note_paper := Color(1.0, 0.98, 0.8)


func needs_intro() -> bool:
	return not intro_shown and story().at_start()


func show_intro() -> void:
	var n := episode_num
	_intro_title.text = UiText.t("ep%d_intro_title" % n, l1(), language)
	_intro_body.text = UiText.t("ep%d_intro_body" % n, l1(), language)
	_intro_start.text = UiText.t("intro_start", l1())
	var note := story().intro_note()  # a UiText id, in L2
	_intro_note.visible = note != ""
	_intro_note_label.text = UiText.t(note, language) if note != "" else ""
	_intro_start.visible = story().built()  # not built yet: the card is all there is
	_intro.visible = true
	_intro.modulate.a = 0.0
	create_tween().tween_property(_intro, "modulate:a", 1.0, 0.35)


func hide_intro() -> void:
	if _intro:
		_intro.visible = false


func _on_intro_start() -> void:
	intro_shown = true
	hide_intro()
	story().start()


func _build_intro() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 9  # over the HUD and captions, under the dashboard
	add_child(layer)
	_intro = Control.new()
	_intro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro.mouse_filter = Control.MOUSE_FILTER_STOP
	_intro.visible = false
	layer.add_child(_intro)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(intro_width, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = intro_paper_color
	style.border_color = intro_border_color
	style.set_border_width_all(6)
	style.set_corner_radius_all(24)
	style.set_content_margin_all(40)
	style.shadow_color = Color(0, 0, 0, 0.3)
	style.shadow_size = 12
	style.shadow_offset = Vector2(0, 6)
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	card.add_child(box)

	_intro_title = Label.new()
	_intro_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_title.add_theme_font_size_override("font_size", intro_title_size)
	_intro_title.add_theme_color_override("font_color", intro_title_color)
	box.add_child(_intro_title)

	_intro_body = Label.new()
	_intro_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intro_body.custom_minimum_size = Vector2(intro_width - 80, 0)
	_intro_body.add_theme_font_size_override("font_size", intro_body_size)
	_intro_body.add_theme_color_override("font_color", intro_ink_color)
	_intro_body.add_theme_constant_override("line_spacing", 8)
	box.add_child(_intro_body)

	# A note on the card (Episode 3's, from Jorge), in L2: a slightly tilted
	# sheet of notepaper.
	_intro_note = PanelContainer.new()
	_intro_note.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ns := StyleBoxFlat.new()
	ns.bg_color = intro_note_paper
	ns.border_color = Color(0.8, 0.72, 0.45)
	ns.set_border_width_all(2)
	ns.set_content_margin_all(22)
	ns.shadow_color = Color(0, 0, 0, 0.2)
	ns.shadow_size = 6
	ns.shadow_offset = Vector2(3, 4)
	_intro_note.add_theme_stylebox_override("panel", ns)
	_intro_note.rotation_degrees = -1.5
	_intro_note.visible = false
	box.add_child(_intro_note)
	_intro_note_label = Label.new()
	_intro_note_label.add_theme_font_size_override("font_size", intro_note_size)
	_intro_note_label.add_theme_color_override("font_color", Color(0.12, 0.16, 0.42))
	_intro_note_label.custom_minimum_size = Vector2(440, 0)
	_intro_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intro_note.add_child(_intro_note_label)

	_intro_start = Button.new()
	_intro_start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_intro_start.custom_minimum_size = Vector2(240, 64)
	_intro_start.focus_mode = Control.FOCUS_NONE
	_intro_start.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_intro_start.add_theme_font_size_override("font_size", intro_button_size)
	_intro_start.add_theme_color_override("font_color", Color.WHITE)
	_intro_start.add_theme_color_override("font_hover_color", Color.WHITE)
	_intro_start.add_theme_color_override("font_pressed_color", Color.WHITE)
	for state in ["normal", "hover", "pressed"]:
		var b := StyleBoxFlat.new()
		b.bg_color = intro_button_color
		if state == "hover":
			b.bg_color = intro_button_color.lightened(0.15)
		elif state == "pressed":
			b.bg_color = intro_button_color.darkened(0.15)
		b.set_corner_radius_all(16)
		_intro_start.add_theme_stylebox_override(state, b)
	_intro_start.pressed.connect(_on_intro_start)
	box.add_child(_intro_start)


# --- carried crate -------------------------------------------------------------------
# While a crate is being delivered it's drawn at the bottom center of every
# screen (where the inventory bar will go). Clicking it emits
# carried_crate_clicked: the map replays the order, a shop takes delivery.

const CrateScene := preload("res://scenes/crate.tscn")
const CRATE_FRONT := preload("res://art/props/crate_open.png")
## Scale of crate.tscn's Front sprite (the crate art's size at scale 1).
const CRATE_ART_SCALE := 0.2

## Center of the carried crate on screen, and its scale relative to the crate
## on the counter.
var carry_position := Vector2(640, BAR_TOP + BAR_HEIGHT / 2.0)
var carry_scale := 0.4

## True while something is carried (drawn at the bottom of the screen).
var carrying := false
## What's in the carried crate (fruit ids).
var _carried_contents: Array = []

var _carry_root: Control
var _carry_crate: Node2D


func carry_height() -> float:
	return CRATE_FRONT.get_height() * CRATE_ART_SCALE * carry_scale


func _build_carry() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	_carry_root = Control.new()
	var box := CRATE_FRONT.get_size() * CRATE_ART_SCALE * carry_scale
	_carry_root.size = box
	_carry_root.position = carry_position - box / 2.0
	_carry_root.pivot_offset = box / 2.0
	_carry_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_carry_root.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_carry_root.visible = false
	_carry_root.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			carried_crate_clicked.emit()
	)
	layer.add_child(_carry_root)
	_update_carried()


## A packed crate is now carried: shown at the bottom of every screen until
## clear_carried().
func set_carried(contents: Array) -> void:
	carrying = true
	_carried_contents = contents.duplicate()
	_update_carried()


func clear_carried() -> void:
	carrying = false
	_carried_contents = []
	_update_carried()


## Shows the carried crate (with its fruit) while carrying.
func _update_carried() -> void:
	if _carry_root == null:
		return
	_carry_root.visible = carrying
	_carry_root.rotation = 0.0
	_carry_root.scale = Vector2.ONE
	if _carry_crate:
		_carry_crate.queue_free()
		_carry_crate = null
	if not carrying:
		return
	_carry_crate = CrateScene.instantiate()
	_carry_crate.scale = Vector2.ONE * carry_scale
	_carry_crate.position = _carry_root.size / 2.0
	_carry_root.add_child(_carry_crate)
	_carry_crate.fill(_carried_contents)


## Hides the carried crate (a shop is taking it) and returns where it was.
func take_carried() -> Vector2:
	_carry_root.visible = false
	return carry_position


## A small "not here" shake of the carried crate.
func shake_carried() -> void:
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	for i in 2:
		t.tween_property(_carry_root, "rotation", 0.08, 0.07)
		t.tween_property(_carry_root, "rotation", -0.08, 0.14)
	t.tween_property(_carry_root, "rotation", 0.0, 0.07)


## One pulse of a Node2D or Control (scale up and back).
func pulse_once(node: CanvasItem, amount := 0.15) -> void:
	var base: Vector2 = node.scale
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(node, "scale", base * (1.0 + amount), 0.18).set_ease(Tween.EASE_OUT)
	t.tween_property(node, "scale", base, 0.22).set_ease(Tween.EASE_IN)
	await t.finished


## Starts (or stops) the map button pulsing in the current scene.
func pulse_map_button(on := true) -> void:
	for b in get_tree().get_nodes_in_group("map_button"):
		b.set_pulsing(on)
