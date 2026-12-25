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
	5: {"story": "Ep5"},
	6: {"story": "Ep6"},
	7: {"story": "Ep7"},
	8: {"story": "Ep8"},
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
## Goes up on every reset() and rewind(), so work left over from before one can tell.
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
	_bar = make_bar_panel()
	layer.add_child(_bar)


## A plain strip of inventory bar (the bar itself, and the Dialog's cover
## that hides the items while the answer buttons are up). Takes the clicks.
func make_bar_panel() -> Panel:
	var p := Panel.new()
	p.position = Vector2(0, BAR_TOP)
	p.size = Vector2(1280, BAR_HEIGHT)
	p.mouse_filter = Control.MOUSE_FILTER_STOP  # clicks on the bar don't reach the place
	var sb := StyleBoxFlat.new()
	sb.bg_color = bar_color
	sb.border_color = bar_edge_color
	sb.border_width_top = bar_edge_width
	p.add_theme_stylebox_override("panel", sb)
	return p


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

## Per-speaker voice level compensation, in dB, by L2 language, measured
## against Rosa/Jorge (about -17.7 LUFS). Dec 7 2026 (es): Gabriel -19.7 LUFS,
## Carlos's new voice -16.7. Speakers not listed play at 0 dB. Voice lines go
## through the "Voice" bus, whose limiter catches any peaks a boost pushes
## over full scale. Remeasure when a voice is replaced.
const VOICE_GAIN_DB := {
	"es": {"baker": 2.0, "wine_seller": -1.5},
	"en": {},
}
const VOICE_BUS := "Voice"
## The phone filter (Episode 6's callers): a bus into Voice that narrows the
## band and roughens it a little, made in code (_phone_bus). Lines play
## through it while voice_bus_override is PHONE_BUS.
const PHONE_BUS := "Phone"
## A bus for the voice lines in place of VOICE_BUS ("" = none): set it around
## the lines that need it (Episode6Story.play_joined's phone lines).
var voice_bus_override := "":
	set(v):
		voice_bus_override = v
		if v == PHONE_BUS:
			_phone_bus()
var _caption: Label  # the "[no audio]" fallback and show_note(), above the bar
## The NPC captions along the top and their CC button (captions.gd).
var captions: Captions
## The mouseover popups (hover_names.gd).
var hover: HoverNames
## The pause button and the review list (pause_menu.gd).
var pause_menu: PauseMenu
var _cursor: CursorReset
var _serial := 0


func _ready() -> void:
	_load_last_episode()
	_player = AudioStreamPlayer.new()
	_player.bus = _voice_bus()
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
	captions = Captions.new()
	add_child(captions)
	language_changed.connect(captions.refresh)
	hover = HoverNames.new()  # popups on mouseover (with captions on)
	add_child(hover)
	_cursor = CursorReset.new()
	add_child(_cursor)
	_build_bar()
	_build_flight()
	_update_title()
	episode_changed.connect(_update_title)
	_build_carry()
	_build_intro()
	pause_menu = PauseMenu.new()
	add_child(pause_menu)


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


## The end of an episode, on its last screen: RESTART (this episode again,
## from its opening card) and CONTINUE (the next playable episode's opening
## card), CONTINUE disabled when this is the last one. "Playable" is the
## Story's built(): an episode in EPISODES with only its card isn't
## continued to, so nothing needs updating as episodes are added.
func end_episode(dialog: Dialog) -> void:
	var next := next_episode()
	var choice := await dialog.ask_end(next > 0)
	if choice == "continue" and next > 0:
		set_episode(next)
	else:
		set_episode(episode_num)


## The first playable episode after the current one, or 0 if there's none.
func next_episode() -> int:
	for n in EPISODES.keys():
		if n > episode_num and story(n).built() and story(n).in_sequence():
			return n
	return 0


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
	history.clear()
	scenes.clear()
	hide_intro()
	clear_carried()
	for s in all_stories():
		s.reset()


## Debug jump keys, on every screen. Number keys (top row or keypad)
## rather than F keys, which macOS keeps for brightness, volume and so on.
##   1-9: the current episode's jumps, numbered from 1 in each episode
##        (Story.debug_jumps; each episode's scene notes them in
##        debug_commands). Pick the episode on the dashboard first.
##   0:   restart the current episode (opening card on the map)
## The map and the produce store also toggle their debug line with ` (or F1).
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _npc_click(event.position):
			get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k: int = event.keycode
	if k >= KEY_KP_0 and k <= KEY_KP_9:
		k = KEY_0 + (k - KEY_KP_0)
	if k == KEY_0:
		reset()
		go_to(TOWN_SCENE)
		get_viewport().set_input_as_handled()
		return
	# 1-9: the current episode's own jumps (Story.debug_jumps), 1 first.
	if k < KEY_1 or k > KEY_9 or event.shift_pressed:
		return
	var jumps := story().debug_jumps()
	var n := k - KEY_1
	if n >= jumps.size():
		return
	get_viewport().set_input_as_handled()
	jumps[n].call()


## Debug jumps (the current episode's number keys, above) go past its opening card.
func debug_enter(n: int) -> void:
	if episode_num != n:
		episode_num = n
		_save_last_episode()
		episode_changed.emit()
	intro_shown = true
	hide_intro()


func go_to(scene_path: String) -> void:
	pause_menu.resume()
	stop_voice()
	clear_last_lines()
	_cursor.refresh()
	get_tree().change_scene_to_file(scene_path)


func go_to_shop(shop_id: String) -> void:
	go_to(SHOP_SCENES[shop_id])


## For a place the current episode doesn't use (every place is on the map
## in every episode): nobody's there. Arriving with a crate is a wrong stop
## (help +1); either way the map button pulses.
func unused_place() -> void:
	var ds := story() as DeliveryStory
	if ds and ds.is_delivering():
		ds.raise_help()
	pulse_map_button(true)


func item_texture(item_id: String) -> Texture2D:
	return load("res://art/props/%s.png" % item_id)


# --- voice -------------------------------------------------------------------------

## Plays an episode line in a speaker's voice and returns when it ends (or is
## stopped). With no recording, shows the text as a caption for a reading-length pause.
## Returns true if the line played to the end, false if something cut it off.
## caption = false: the caller captions it (a piece of a joined command:
## Captions.show_joined, with remember()) and it isn't remembered for replay_last.
func play_line(clip_id: String, speaker: String, caption := true) -> bool:
	if _rewinding:
		await _never  # said by a place that's closing
	stop_voice()
	_serial += 1
	var serial := _serial
	if caption:
		remember([clip_id], speaker)
	if speaker != "you" and caption:
		captions.show_line(clip_id)
		_last_line[speaker] = clip_id
	var path := _clip_path(clip_id, speaker)
	var stream: AudioStream = _load_clip(path) if path != "" else null
	if stream:
		_set_voice(stream, speaker, clip_id, path)
		_player.play()
		await _line_done
		if serial == _serial:
			if caption:
				captions.line_done()
			return true
		return false
	Dashboard.note_clip("(missing) res://audio/%s/%s/%s.mp3" % [language, speaker, clip_id])
	var text: String = Phrases.text(language, clip_id)
	if text == "":
		text = clip_id
	_place_caption()
	_caption.text = "[no audio] %s: %s" % [UiText.t("speaker_" + speaker, l1()), text]
	_caption.visible = true
	var secs := 0.6 + 0.3 * text.split(" ").size()
	get_tree().create_timer(secs, false).timeout.connect(func():
		if serial == _serial:
			_line_done.emit()
	)
	await _line_done
	if serial == _serial:
		_caption.visible = false
		if caption:
			captions.line_done()
		return true
	return false


## Everything said so far in this episode, for the pause menu's review list,
## oldest first: {ids: the clips (several for a joined line), speaker, bus:
## the audio bus it played on (the phone filter's), visit: which visit to a
## place it was said in, scene: its index in `scenes`, -1 for none}. Cleared by
## reset().
var history: Array = []


## Adds a speech to the history: play_line does, and so does whoever captions
## a joined line. The same speech twice running (the help ladder repeating it)
## is kept once.
func remember(ids: Array, speaker: String) -> void:
	var scene := get_tree().current_scene
	var visit := scene.get_instance_id() if scene else 0
	if not history.is_empty():
		var last: Dictionary = history[-1]
		if last["ids"] == ids and last["speaker"] == speaker and last["visit"] == visit:
			return
	history.append({"ids": ids.duplicate(), "speaker": speaker, "visit": visit,
			"scene": scenes.size() - 1,
			"bus": voice_bus_override if voice_bus_override != "" else VOICE_BUS})


# --- scenes to go back to -------------------------------------------------------------

## The scenes played so far, oldest first, each with what it takes to play it
## again: {title (L1), path (the place's scene file), carried (the crate's
## contents, [] for none), state (Story.save_state)}. Cleared by reset().
var scenes: Array = []
var _rewinding := false
signal _never


## A scene starts here: the state now is kept, so the pause menu can go back
## to it. Each place calls it first thing in _ready, before it changes
## anything, and a place may call it again where a new scene starts without
## leaving (Episode 1's party): coming in with the same state must then lead
## to the same scene. Does nothing if the episode has no title for it.
func checkpoint(place_id: String, scene_path: String) -> void:
	var title := story().scene_title(place_id)
	if title == "":
		return
	var i := scenes.size() - 1
	# Nothing said yet since the last one, in the same place: this replaces it.
	if i >= 0 and scenes[i]["path"] == scene_path and (history.is_empty() or history[-1]["scene"] != i):
		scenes.remove_at(i)
	scenes.append({"title": title, "path": scene_path,
			"carried": _carried_contents.duplicate(), "state": story().save_state()})


## Back to the start of scenes[i], to play on from there. What came after it
## is forgotten (the place adds the scene itself again as it opens).
func rewind(i: int) -> void:
	var to: Dictionary = scenes[i]
	# Leaving first: the place's unfinished business (a crate still in the
	# air) lands in the old state, which is then replaced. Whatever was waiting
	# for the voice goes no further than its next line (_rewinding).
	reset_serial += 1
	_rewinding = true
	var old := get_tree().current_scene
	go_to(to["path"])
	_rewinding = false
	if is_instance_valid(old) and not old.is_inside_tree():
		old.free()  # now, not at the end of the frame: one of its timers could still go off
	voice_bus_override = ""
	captions.clear()
	history = history.filter(func(s): return s["scene"] < i)
	scenes.resize(i)
	if to["carried"].is_empty():
		clear_carried()
	else:
		set_carried(to["carried"])
	story().load_state(to["state"])


## Each speaker's last line in this place (speaker → clip id), for an NPC
## click with nothing else to do: replay_last(). Cleared on leaving a place.
var _last_line := {}

## The person (HoverNames "person_" id) → their speaker id.
const PERSON_SPEAKER := {
	"person_jorge": "jorge", "person_rosa": "rosa", "person_gabriel": "baker",
	"person_julia": "dress_owner", "person_carlos": "wine_seller",
	"person_maria": "maria", "person_lucia": "lucia", "person_isabella": "isabella",
	"person_juan": "juan", "person_manuel": "manuel",
}


func clear_last_lines() -> void:
	_last_line.clear()


## True while a recording is playing.
func is_speaking() -> bool:
	return _player.playing


## Replays a speaker's last line in this place, if nobody's speaking. It
## stays out of the scripted lines' way: no stop_voice(), no new serial (a
## sequence waiting between lines isn't cut off), and the help ladder never
## hears of it. True if it played.
func replay_last(speaker: String) -> bool:
	if is_speaking():
		return false
	var id: String = _last_line.get(speaker, "")
	if id == "":
		return false
	var path := _clip_path(id, speaker)
	var stream: AudioStream = _load_clip(path) if path != "" else null
	if stream == null:
		return false
	var serial := _serial
	_set_voice(stream, speaker, id, path)
	_player.play()
	captions.show_line(id)
	_finish_replay(serial)
	return true


func _finish_replay(serial: int) -> void:
	await _line_done
	if serial == _serial:
		captions.line_done()


## A click on an NPC that the place didn't take (it has nothing for it):
## replay what they last said here. NPCs with a TapArea (the stand's
## vendors, Jorge at the post office, Rosa at the contest) are handled by
## their places, since their taps arrive after this.
func _npc_click(pos: Vector2) -> bool:
	var n := hover.topmost_at(pos)
	if n == null:
		return false
	var person := HoverNames.name_of(n)
	if not PERSON_SPEAKER.has(person):
		return false
	var up: Node = n
	for k in 4:
		if up == null:
			break
		if up.get_node_or_null("TapArea"):
			return false
		up = up.get_parent()
	return replay_last(PERSON_SPEAKER[person])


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
	stop_asides()
	_caption.visible = false
	if captions:
		captions.line_done()
	if _player.playing:
		_player.stop()
	_line_done.emit()


## Plays a line on its own player, beside whatever else is talking: for
## background voices that overlap (the café diners' murmurs). No caption, and
## it doesn't stop or wait for the main voice, or count as a line for
## replay_last. `gain_db` is added to the speaker's level (-6: half volume).
## Returns the clip's length in seconds (0 if there's no recording).
func play_aside(clip_id: String, speaker: String, gain_db := 0.0) -> float:
	var path := _clip_path(clip_id, speaker)
	var stream: AudioStream = _load_clip(path) if path != "" else null
	if stream == null:
		Dashboard.note_clip("(missing) res://audio/%s/%s/%s.mp3" % [language, speaker, clip_id])
		return 0.0
	Dashboard.note_clip(path)
	var p := AudioStreamPlayer.new()
	p.bus = voice_bus_override if voice_bus_override != "" else VOICE_BUS
	p.stream = stream
	p.volume_db = voice_gain_db(speaker, clip_id) + gain_db
	p.add_to_group("voice_aside")
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	return stream.get_length()


func stop_asides() -> void:
	for p in get_tree().get_nodes_in_group("voice_aside"):
		p.queue_free()


## Loads a clip into the voice player at its speaker's compensation level.
func _set_voice(stream: AudioStream, speaker: String, clip_id: String, path: String) -> void:
	Dashboard.note_clip(path)
	_player.bus = voice_bus_override if voice_bus_override != "" else VOICE_BUS
	_player.stream = stream
	_player.volume_db = voice_gain_db(speaker, clip_id)


## The level compensation (dB) for a speaker's clip in the current language.
func voice_gain_db(speaker: String, clip_id: String) -> float:
	return float(VOICE_GAIN_DB.get(language, {}).get(speaker, 0.0))


## The "Voice" bus (made here if the bus layout doesn't have it): into Master,
## with a hard limiter so the boosted voices can't clip.
func _voice_bus() -> String:
	if AudioServer.get_bus_index(VOICE_BUS) == -1:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, VOICE_BUS)
		AudioServer.set_bus_send(i, "Master")
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(i, lim)
	return VOICE_BUS


## The "Phone" bus (made here if the bus layout doesn't have it): a telephone
## band (high-pass ~350 Hz, low-pass ~3.4 kHz) and light
## distortion, into Voice (so its limiter still catches the peaks).
func _phone_bus() -> String:
	_voice_bus()
	if AudioServer.get_bus_index(PHONE_BUS) == -1:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, PHONE_BUS)
		AudioServer.set_bus_send(i, VOICE_BUS)
		var hp := AudioEffectHighPassFilter.new()
		hp.cutoff_hz = 350.0
		AudioServer.add_bus_effect(i, hp)
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 3400.0
		AudioServer.add_bus_effect(i, lp)
		var dist := AudioEffectDistortion.new()
		dist.mode = AudioEffectDistortion.MODE_OVERDRIVE
		dist.drive = 0.25
		dist.pre_gain = 4.0
		dist.post_gain = -2.0
		AudioServer.add_bus_effect(i, dist)
	return PHONE_BUS


func _clip_path(clip_id: String, speaker: String) -> String:
	for ext in ["mp3", "ogg", "wav"]:
		var p := "res://audio/%s/%s/%s.%s" % [language, speaker, clip_id, ext]
		if ResourceLoader.exists(p) or FileAccess.file_exists(p):
			return p
	return ""


## The imported clip, or (not imported yet, or its import failed: the
## .import says valid=false and load() gives null) the file read directly.
func _load_clip(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		var stream: AudioStream = load(path)
		if stream:
			return stream
		push_warning("Clip didn't import, reading the file instead (reimport it): " + path)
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
var _intro_note_id := ""
## The opening card's own CC button (only on a card with a note: Episode 3).
## Separate from the main captions: it only allows the note's translation on
## mouseover, and it's off each time the card opens (not saved).
var intro_cc := false
var _intro_cc_button: TextureButton
var intro_cc_rect := Rect2(-26, -26, 64, 64)  # from the card's content corner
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
	_intro_note_id = note
	intro_cc = false
	_intro_cc_button.visible = note != ""
	captions.style_cc_button(_intro_cc_button, false)
	_intro_start.visible = story().built()  # not built yet: the card is all there is
	_intro.visible = true
	_intro.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_intro, "modulate:a", 1.0, 0.35)
	if note != "" and not story().intro_note_line().is_empty():
		await t.finished
		await get_tree().create_timer(0.3, false).timeout
		_read_intro_note()


## The card's note in its writer's voice (Story.intro_note_line), if the card
## is still up.
func _read_intro_note() -> void:
	var line := story().intro_note_line()
	if line.is_empty() or _intro == null or not _intro.visible:
		return
	remember([line[0]], line[1])
	await play_line(line[0], line[1], false)


func hide_intro() -> void:
	intro_cc = false
	if _intro:
		_intro.visible = false


## True while the opening card is up.
func intro_up() -> bool:
	return _intro != null and _intro.visible


## Mouseover popups are allowed. While the opening card is up only its own
## CC counts (the main captions don't); otherwise the main captions.
func popups_on() -> bool:
	if _intro != null and _intro.visible:
		return intro_cc
	return captions.on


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
	# Over the box, the card's own CC button in its upper-left corner.
	var over := Control.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(over)
	_intro_cc_button = captions.make_cc_button(intro_cc_rect)
	_intro_cc_button.visible = false
	_intro_cc_button.pressed.connect(func():
		intro_cc = not intro_cc
		captions.style_cc_button(_intro_cc_button, intro_cc))
	over.add_child(_intro_cc_button)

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
	_intro_note.set_meta(HoverNames.META_TRANSLATE, func():
		return UiText.t(_intro_note_id, l1()) if _intro_note_id != "" else "")
	_intro_note.visible = false
	box.add_child(_intro_note)
	_intro_note.mouse_filter = Control.MOUSE_FILTER_STOP
	_intro_note.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT \
				and not story().intro_note_line().is_empty():
			_intro_note.accept_event()
			_read_intro_note())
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
	Fx.shake(_carry_root, 0.08)


## Starts (or stops) the map button pulsing in the current scene.
func pulse_map_button(on := true) -> void:
	for b in get_tree().get_nodes_in_group("map_button"):
		b.set_pulsing(on)
