extends CanvasLayer
## Top-of-screen dev dashboard, toggled with TAB on any screen. It's an
## autoload (scenes/dashboard.tscn), so it's there from the opening card on.
## The episode menu (left) starts any episode from its opening card.
## Learn Spanish / Aprenda inglés pick the language being learned (L2); each
## button is written in the language its learner already knows (L1).
## Switching restarts the episode from the opening card.
##
## The status line tracks which lines of every episode (each Story's
## speaker_lines(), text from Phrases) have a recording in
## audio/<lang>/<speaker>/. Generate opens the voice panel under the bar
## (built in code, _build_voice_panel): engine (ElevenLabs or Polly),
## languages, NPCs, an optional list of line ids, Replace existing, Dry run
## and Voice test (ElevenLabs only), Generate, Stop, buttons that open the
## voice files, and a log. Its choices are saved in user://settings.cfg
## ([dashboard]).
##
## ElevenLabs runs tools/elevenlabs_tts.py on tools/voice_script.txt (every
## clip, both languages, "[lang/speaker/id] text"), which this dashboard
## rewrites from the Phrases text whenever it opens. Polly runs
## tools/polly_tts.py per speaker and language (VOICES). Both run through
## zsh with ~/.zshrc loaded (as godot_presentation's dashboard does), so
## they see the same API keys and PATH as Terminal; output streams into the
## log. One run at a time.
## The second row, Tools, opens the Sprite Manager and the Sprite Catalog
## (scenes/tools/); Esc in a tool comes back to the screen you left
## (tool_return_scene).
## Generation writes into the project folder, so it only works when run
## from the editor, not from an exported build.

## Polly voice per speaker and language: [language code, voice id].
## All are generative voices. Jorge keeps PlanetLingo's Man1 voices.
const VOICES := {
	"jorge": {"es": ["es-US", "Pedro"], "en": ["en-US", "Matthew"]},
	"rosa": {"es": ["es-MX", "Mia"], "en": ["en-US", "Joanna"]},
	"baker": {"es": ["es-MX", "Andres"], "en": ["en-US", "Stephen"]},
	"dress_owner": {"es": ["es-US", "Lupe"], "en": ["en-US", "Ruth"]},
	"wine_seller": {"es": ["es-US", "Carlos"], "en": ["en-US", "Kenneth"]},
	"maria": {"es": ["es-US", "Penelope"], "en": ["en-US", "Kimberly"]},
	"lucia": {"es": ["es-MX", "Mia"], "en": ["en-US", "Salli"]},
	"isabella": {"es": ["es-US", "Lupe"], "en": ["en-US", "Kimberly"]},
	"juan": {"es": ["es-MX", "Andres"], "en": ["en-US", "Stephen"]},
	"manuel": {"es": ["es-MX", "Andres"], "en": ["en-US", "Stephen"]},
	"you": {"es": ["es-ES", "Lucia"], "en": ["en-US", "Danielle"]},
}
## Speaker folders in panel order, with the names the panel shows.
const NPCS := [["jorge", "Jorge"], ["rosa", "Rosa"], ["baker", "Gabriel"],
	["dress_owner", "Julia"], ["wine_seller", "Carlos"], ["maria", "María"], ["lucia", "Lucía"], ["isabella", "Isabella"],
	["juan", "Juan"], ["manuel", "Manuel"],
	["you", "You (player)"]]
const LANGS := ["es", "en"]
const EL_VOICES := "res://tools/elevenlabs_voices.json"
const EL_PERFORMANCE := "res://tools/elevenlabs_performance.json"
const EL_SCRIPT := "res://tools/elevenlabs_tts.py"
const EL_MANIFEST := "res://tools/elevenlabs_manifest.json"
const POLLY_SCRIPT := "res://tools/polly_tts.py"
const VOICE_SCRIPT := "res://tools/voice_script.txt"
const VOICETEST_DIR := "~/hear_it_bin/elevenlabs_voicetest"
const SETTINGS_PATH := "user://settings.cfg"
const SPRITE_MANAGER_SCENE := "res://scenes/tools/sprite_manager.tscn"
const SPRITE_CATALOG_SCENE := "res://scenes/tools/sprite_catalog.tscn"
const SECTION := "dashboard"
## How many missing clip names the status line lists before "+N more".
const MAX_LISTED := 6

const C_DIM := Color(0.62, 0.64, 0.7)
const C_INFO := Color(0.55, 0.75, 1.0)
const C_DONE := Color(0.5, 0.85, 0.5)
const C_WARN := Color(1.0, 0.72, 0.35)

@export var python_path := "/opt/anaconda3/bin/python3"
@export var polly_engine := "generative"
@export var start_visible := false
## Height of the voice panel's log.
@export var log_height := 220.0

@onready var _bar: Control = $Bar
@onready var _generate: Button = %GenerateButton
@onready var _close: Button = %CloseButton
@onready var _status: Label = %StatusLabel
@onready var _learn_es: Button = %LearnSpanishButton
@onready var _learn_en: Button = %LearnEnglishButton
@onready var _episode_menu: OptionButton = %EpisodeMenu
@onready var _sprite_manager_button: Button = %SpriteManagerButton
@onready var _sprite_catalog_button: Button = %SpriteCatalogButton

## The scene a tool returns to on Esc ("" when the tool was run on its own).
var tool_return_scene := ""

var _panel: PanelContainer
var _engine: OptionButton
var _lang_boxes := {}
var _npc_boxes := {}
var _ids: LineEdit
var _replace: CheckBox
var _dry_button: Button
var _test_button: Button
var _run_button: Button
var _stop_button: Button
var _log: RichTextLabel
var _confirm_dialog: ConfirmationDialog
var _opts := {}
## Monitor filenames: each voice clip's res:// path, as it plays, in a line at
## the bottom left (shown with the dashboard hidden too), the log and Output.
var monitor_files := false
var _monitor_label: Label
var _monitor_fade: Tween

var _thread: Thread
var _pid := 0
var _run_label := ""


func _ready() -> void:
	_load_opts()
	_build_voice_panel()
	_build_monitor_label()
	_bar.visible = start_visible
	_panel.visible = start_visible and _opt("panel_open", false)
	_generate.text = "Voices..."
	_generate.tooltip_text = "Show / hide the voice panel (generate, dry run, voice test)"
	_generate.pressed.connect(func(): _set_panel_visible(not _panel.visible))
	_close.pressed.connect(func(): _set_bar_visible(false))
	_sprite_manager_button.pressed.connect(open_tool.bind(SPRITE_MANAGER_SCENE))
	_sprite_catalog_button.pressed.connect(open_tool.bind(SPRITE_CATALOG_SCENE))
	_bar.resized.connect(func(): _panel.offset_top = _bar.size.y)
	var group := ButtonGroup.new()
	_learn_es.button_group = group
	_learn_en.button_group = group
	# Each language button in its learner's L1 ("Learn Spanish", "Aprenda inglés").
	_learn_es.text = UiText.t("learn_es", Episode.l1_for("es"))
	_learn_en.text = UiText.t("learn_en", Episode.l1_for("en"))
	_learn_es.pressed.connect(func(): Episode.set_language("es"))
	_learn_en.pressed.connect(func(): Episode.set_language("en"))
	Episode.language_changed.connect(_sync_language_buttons)
	_sync_language_buttons()
	_build_episode_menu()
	Episode.episode_changed.connect(_sync_episode_menu)
	refresh_status()


## Opens a tool scene; its Esc comes back here (see tool_return_scene).
func open_tool(scene_path: String) -> void:
	var current := get_tree().current_scene
	if current and current.scene_file_path != scene_path and not current.scene_file_path.begins_with("res://scenes/tools/"):
		tool_return_scene = current.scene_file_path
	_set_bar_visible(false)
	# The opening card is an autoload's: hide it, or it stays over the tool.
	# It isn't marked seen, so the map shows it again on the way back.
	Episode.hide_intro()
	Episode.go_to(scene_path)


## Leaves a tool: back to the scene it was opened from, or quits if it was
## run on its own (F6).
func close_tool() -> void:
	if tool_return_scene == "":
		get_tree().quit()
		return
	var back := tool_return_scene
	tool_return_scene = ""
	Episode.go_to(back)


func _set_bar_visible(on: bool) -> void:
	_bar.visible = on
	_panel.visible = on and _opt("panel_open", false)
	if on:
		refresh_status()


func _set_panel_visible(on: bool) -> void:
	_set_opt("panel_open", on)
	_panel.visible = on and _bar.visible


## Shows which language is being learned (Episode.language is L2).
func _sync_language_buttons() -> void:
	_learn_es.set_pressed_no_signal(Episode.language == "es")
	_learn_en.set_pressed_no_signal(Episode.language == "en")


## One entry per episode, its id the episode number. Choosing one (even the
## current one) starts it from its opening card.
func _build_episode_menu() -> void:
	_episode_menu.clear()
	for n in Episode.EPISODES:
		var label := "Episode %d: %s" % [n, Episode.episode_title(n, "en")]
		if not Episode.story(n).built():
			label += " (card only)"
		_episode_menu.add_item(label, n)
	_episode_menu.item_selected.connect(func(i): Episode.set_episode(_episode_menu.get_item_id(i)))
	_sync_episode_menu()


func _sync_episode_menu() -> void:
	_episode_menu.select(_episode_menu.get_item_index(Episode.episode_num))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		# TAB typed into the line-id field shouldn't close the dashboard.
		if _ids and _ids.has_focus():
			return
		_set_bar_visible(not _bar.visible)
		get_viewport().set_input_as_handled()


# ---------- clips and status ----------

## Every clip the game can play, in any episode, plus the extra lines
## (Phrases.EXTRA_LINES, extra: true): {lang, speaker, id, text, dir}. dir is the speaker's folder under res://audio/<lang>/. A line two
## episodes share is one clip per speaker.
func all_clips() -> Array:
	var out: Array = []
	var seen := {}
	for lang in LANGS:
		for story in Episode.all_stories():
			var lines: Dictionary = story.speaker_lines()
			for speaker in lines:
				for clip_id in lines[speaker]:
					var key := "%s/%s/%s" % [lang, speaker, clip_id]
					if seen.has(key):
						continue
					seen[key] = true
					out.append({"lang": lang, "speaker": speaker, "id": clip_id,
						"text": Phrases.text(lang, clip_id), "dir": speaker})
		# Lines made for other uses (sound effects...), never played directly.
		for x in Phrases.EXTRA_LINES:
			var key := "%s/%s/%s" % [lang, x["speaker"], x["id"]]
			if seen.has(key):
				continue
			seen[key] = true
			out.append({"lang": lang, "speaker": x["speaker"], "id": x["id"],
				"text": Phrases.text(lang, x["id"]), "dir": x["speaker"], "extra": true})
	return out


func missing_clips() -> Array:
	return all_clips().filter(func(c): return not _has_recording(c))


func refresh_status() -> void:
	var clips := all_clips()
	_write_voice_script(clips)
	var missing := missing_clips()
	var parts: Array = []
	for lang in LANGS:
		var total := clips.filter(func(c): return c.lang == lang).size()
		var miss := missing.filter(func(c): return c.lang == lang).size()
		parts.append("%s %d/%d" % [lang, total - miss, total])
	var text := "Recordings: " + " · ".join(PackedStringArray(parts))
	if missing.is_empty():
		text += "  (all found)"
	else:
		var names: Array = []
		for c in missing.slice(0, MAX_LISTED):
			names.append(_clip_name(c))
		text += "  missing: " + ", ".join(PackedStringArray(names))
		if missing.size() > MAX_LISTED:
			text += " +%d more" % (missing.size() - MAX_LISTED)
	_status.text = text
	_status.tooltip_text = "\n".join(PackedStringArray(missing.map(_clip_name)))


func _clip_name(c: Dictionary) -> String:
	return "%s/%s%s" % [c.lang, (c.dir + "/") if c.dir != "" else "", c.id]


func _has_recording(c: Dictionary) -> bool:
	var folder := "res://audio/%s/%s" % [c.lang, (c.dir + "/") if c.dir != "" else ""]
	for ext in ["mp3", "ogg", "wav"]:
		if FileAccess.file_exists(folder + c.id + "." + ext):
			return true
	return false


## tools/voice_script.txt: one "[lang/speaker/id] text" line per clip, from
## the Phrases text. Rewritten only when it changes, so hand edits there
## don't last: change the line in phrases.gd, or just its voicing in
## tools/elevenlabs_performance.json.
func _write_voice_script(clips: Array) -> void:
	var rows := PackedStringArray()
	for c in clips:
		var text: String = str(c.text).replace("\n", " ").strip_edges()
		rows.append("[%s/%s/%s] %s" % [c.lang, c.dir, c.id, text])
	var body := "\n".join(rows) + "\n"
	var path := ProjectSettings.globalize_path(VOICE_SCRIPT)
	if FileAccess.file_exists(path) and FileAccess.get_file_as_string(path) == body:
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(body)


# ---------- saved panel options ----------

func _load_opts() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK and cfg.has_section(SECTION):
		for k in cfg.get_section_keys(SECTION):
			_opts[k] = cfg.get_value(SECTION, k)


func _opt(key: String, default: Variant) -> Variant:
	return _opts.get(key, default)


## Loads the file first: Episode and Captions keep their settings in it too.
func _set_opt(key: String, value: Variant) -> void:
	_opts[key] = value
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value(SECTION, key, value)
	cfg.save(SETTINGS_PATH)


# ---------- the voice panel ----------

func _build_voice_panel() -> void:
	_panel = PanelContainer.new()
	_panel.visible = false
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_panel.offset_top = 84.0  # under the bar's two rows (kept in step on resize)
	var panel_bg := StyleBoxFlat.new()  # more opaque than the default panel
	panel_bg.bg_color = Color(0.1, 0.1, 0.12, 0.88)
	panel_bg.set_content_margin_all(0)
	_panel.add_theme_stylebox_override("panel", panel_bg)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	_panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	margin.add_child(v)

	# Row 1: engine, languages, NPCs.
	var r1 := _flow(v)
	r1.add_child(_label("Engine"))
	_engine = OptionButton.new()
	_engine.focus_mode = Control.FOCUS_NONE
	_engine.add_item("ElevenLabs", 0)
	_engine.add_item("Amazon Polly", 1)
	_engine.select(1 if _opt("engine", "elevenlabs") == "polly" else 0)
	_engine.item_selected.connect(func(i):
		_set_opt("engine", "polly" if i == 1 else "elevenlabs")
		_sync_panel())
	r1.add_child(_engine)
	r1.add_child(VSeparator.new())
	r1.add_child(_label("Languages"))
	for lang in LANGS:
		_lang_boxes[lang] = _check(r1, lang, "lang_" + lang, true,
			"Generate %s clips" % ("Spanish" if lang == "es" else "English"))
	r1.add_child(VSeparator.new())
	r1.add_child(_label("NPCs"))
	for n in NPCS:
		_npc_boxes[n[0]] = _check(r1, n[1], "npc_" + n[0], n[0] != "you",
			"Speaker folder: audio/<lang>/%s/" % n[0])
	r1.add_child(_small_button("All", "Check every NPC", func(): _set_all_npcs(true)))
	r1.add_child(_small_button("None", "Uncheck every NPC", func(): _set_all_npcs(false)))

	# Row 2: lines, replace, actions.
	var r2 := _flow(v)
	r2.add_child(_label("Lines"))
	_ids = LineEdit.new()
	_ids.placeholder_text = "clip ids, e.g. e2_c1, e4_a1  (empty = all)"
	_ids.tooltip_text = ("Only these clip ids, separated by commas or spaces. They're regenerated even if they "
		+ "exist, for the languages and NPCs checked above. Ids are the file names (see voice_script.txt).")
	_ids.custom_minimum_size = Vector2(300, 30)
	_ids.text = _opt("ids", "")
	_ids.text_changed.connect(func(t): _set_opt("ids", t.strip_edges()))
	r2.add_child(_ids)
	_replace = _check(r2, "Replace existing", "replace", false, "")
	r2.add_child(VSeparator.new())
	_dry_button = _small_button("Dry run", "What would be generated and about how many ElevenLabs credits it costs. Free, no API calls", _dry_run)
	r2.add_child(_dry_button)
	_test_button = _small_button("Voice test", "One sample line per checked NPC and language, into %s (a few credits)" % VOICETEST_DIR, _voice_test)
	r2.add_child(_test_button)
	_run_button = _small_button("Generate...", "", _ask_generate)
	_run_button.add_theme_color_override("font_color", C_WARN)
	r2.add_child(_run_button)
	_stop_button = _small_button("Stop", "Stop the running script (clips already written stay)", _stop)
	_stop_button.disabled = true
	r2.add_child(_stop_button)

	# Row 3: files.
	var r3 := _flow(v)
	r3.add_child(_label("Open"))
	r3.add_child(_small_button("voice_script.txt", "Every clip's text, rewritten from phrases.gd whenever the dashboard opens (edit lines in phrases.gd; hand edits here are overwritten)",
		func(): _open_file(VOICE_SCRIPT, "")))
	r3.add_child(_small_button("elevenlabs_voices.json", "ElevenLabs voice id per speaker and language, model and voice settings",
		func(): _open_file(EL_VOICES, "")))
	r3.add_child(_small_button("elevenlabs_performance.json", "Per-clip text sent to ElevenLabs instead of the script's, e.g. {\"es/jorge/e1_j9\": \"...\"} (voice only; captions keep phrases.gd)",
		func(): _open_file(EL_PERFORMANCE, "{\n}\n")))
	r3.add_child(_small_button("Voice tests folder", "Open %s in Finder" % VOICETEST_DIR, _open_voicetests))
	r3.add_child(_small_button("Extra lines", "List the lines generated but not played directly (Phrases.EXTRA_LINES), e.g. voices mixed into sound effects: their files, how they were made and what they feed", _list_extra_lines))
	r3.add_child(_small_button("Clear log", "", func(): _log.clear()))
	r3.add_child(VSeparator.new())
	var mon := CheckButton.new()
	mon.text = "Monitor filenames"
	mon.tooltip_text = "Show each voice clip's res:// path as it plays (bottom left, the log and Output)"
	mon.focus_mode = Control.FOCUS_NONE
	monitor_files = _opt("monitor_files", false)
	mon.button_pressed = monitor_files
	mon.toggled.connect(func(on):
		monitor_files = on
		_set_opt("monitor_files", on)
		if not on and _monitor_label:
			_monitor_label.visible = false)
	r3.add_child(mon)

	_log = RichTextLabel.new()
	_log.custom_minimum_size = Vector2(0, log_height)
	_log.scroll_following = true
	_log.selection_enabled = true
	_log.focus_mode = Control.FOCUS_CLICK
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Menlo", "Monaco", "Courier New", "monospace"])
	_log.add_theme_font_override("normal_font", mono)
	_log.add_theme_font_size_override("normal_font_size", 13)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.06, 0.08, 0.95)
	bg.set_content_margin_all(6)
	_log.add_theme_stylebox_override("normal", bg)
	v.add_child(_log)

	_confirm_dialog = ConfirmationDialog.new()
	_confirm_dialog.dialog_autowrap = true
	_confirm_dialog.min_size = Vector2i(460, 0)
	add_child(_confirm_dialog)
	_sync_panel()


# ---------- Extra lines ----------

## Logs Phrases.EXTRA_LINES per language: speaker, text, file, and whether the
## file is ElevenLabs (in the manifest, same size) or something else (Polly);
## then what each one feeds and where that's made.
func _list_extra_lines() -> void:
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(EL_MANIFEST))
	if typeof(manifest) != TYPE_DICTIONARY:
		manifest = {}
	var ids := PackedStringArray()
	_log_line("Extra lines (generated, not played directly; Phrases.EXTRA_LINES):", C_INFO)
	for x in Phrases.EXTRA_LINES:
		var id: String = x["id"]
		var speaker: String = x["speaker"]
		ids.append(id)
		_log_line("  %s (%s): %s" % [id, speaker, x.get("use", "")], C_INFO)
		for lang in LANGS:
			var path := "res://audio/%s/%s/%s.mp3" % [lang, speaker, id]
			var made := "missing"
			if FileAccess.file_exists(path):
				made = "Polly / other"
				var m: Dictionary = manifest.get("%s/%s/%s" % [lang, speaker, id], {})
				var f := FileAccess.open(path, FileAccess.READ)
				if not m.is_empty() and f and int(m.get("bytes", -1)) == f.get_length():
					made = "ElevenLabs " + str(m.get("voice_name", ""))
			_log_line("    %s  \"%s\"  %s  [%s]" % [lang, Phrases.text(lang, id), path, made])
			if x.has("output"):
				_log_line("        → %s" % str(x["output"]).replace("{lang}", lang), C_DIM)
		if x.has("source"):
			_log_line("        made in %s" % x["source"], C_DIM)
	_log_line("To regenerate: put %s in Lines and Generate, then remake what they feed." % " ".join(ids), C_INFO)


# ---------- Monitor filenames ----------

func _build_monitor_label() -> void:
	_monitor_label = Label.new()
	_monitor_label.position = Vector2(8, 720.0 - 100.0 - 30.0)  # just above the inventory bar
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Menlo", "Monaco", "Courier New", "monospace"])
	_monitor_label.add_theme_font_override("font", mono)
	_monitor_label.add_theme_font_size_override("font_size", 14)
	_monitor_label.add_theme_color_override("font_color", C_INFO)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.06, 0.08, 0.8)
	bg.set_content_margin_all(4)
	bg.set_corner_radius_all(4)
	_monitor_label.add_theme_stylebox_override("normal", bg)
	_monitor_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_monitor_label.visible = false
	add_child(_monitor_label)


## Called by Episode for each voice clip it plays (or would play: a line with
## no recording shows "(missing)" and the path it looked for).
func note_clip(path: String) -> void:
	if not monitor_files:
		return
	_log_line("♪ " + path, C_INFO)
	_monitor_label.text = path
	_monitor_label.visible = true
	_monitor_label.modulate.a = 1.0
	if _monitor_fade:
		_monitor_fade.kill()
	_monitor_fade = create_tween()
	_monitor_fade.tween_interval(4.0)
	_monitor_fade.tween_property(_monitor_label, "modulate:a", 0.0, 0.6)


func _flow(parent: Control) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 6)
	parent.add_child(f)
	return f


func _label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", C_INFO)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _small_button(t: String, tip: String, handler: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(handler)
	return b


func _check(parent: Control, t: String, key: String, default: bool, tip: String) -> CheckBox:
	var c := CheckBox.new()
	c.text = t
	c.tooltip_text = tip
	c.focus_mode = Control.FOCUS_NONE
	c.button_pressed = _opt(key, default)
	c.toggled.connect(func(on): _set_opt(key, on))
	parent.add_child(c)
	return c


func _set_all_npcs(on: bool) -> void:
	for k in _npc_boxes:
		_npc_boxes[k].button_pressed = on  # emits toggled, which saves


func _is_el() -> bool:
	return _engine.selected == 0


## Enables what the engine and the run state allow.
func _sync_panel() -> void:
	var busy := _busy()
	var el := _is_el()
	_dry_button.disabled = busy or not el
	_test_button.disabled = busy or not el
	_run_button.disabled = busy
	_stop_button.disabled = not busy
	_engine.disabled = busy
	_replace.tooltip_text = ("Also replace clips that exist but weren't made with ElevenLabs (the Polly ones). "
		+ "Each old file is copied to ~/hear_it_bin/polly_audio first.") if el else \
		"Overwrite existing clips with new Polly takes (without this, only missing clips are made)."
	_run_button.tooltip_text = ("Make missing and changed clips with ElevenLabs (paid; asks first)" if el
		else "Make missing clips with Polly (asks first)")


func _sel_langs() -> PackedStringArray:
	var out := PackedStringArray()
	for lang in LANGS:
		if _lang_boxes[lang].button_pressed:
			out.append(lang)
	return out


func _sel_npcs() -> PackedStringArray:
	var out := PackedStringArray()
	for n in NPCS:
		if _npc_boxes[n[0]].button_pressed:
			out.append(n[0])
	return out


func _sel_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for t in _ids.text.replace(",", " ").split(" ", false):
		out.append(t.strip_edges())
	return out


## Shared selection check; logs why and returns false if nothing's selected.
func _selection_ok() -> bool:
	if _sel_langs().is_empty():
		_log_line("Check at least one language.", C_WARN)
		return false
	if _sel_npcs().is_empty():
		_log_line("Check at least one NPC.", C_WARN)
		return false
	return true


func _what() -> String:
	var who := PackedStringArray()
	for n in NPCS:
		if _npc_boxes[n[0]].button_pressed:
			who.append(n[1])
	var s := "%s, %s" % ["/".join(_sel_langs()), ", ".join(who)]
	if not _sel_ids().is_empty():
		s += ", lines " + ", ".join(_sel_ids())
	return s


# ---------- ElevenLabs ----------

func _el_args() -> PackedStringArray:
	var a := PackedStringArray([ProjectSettings.globalize_path(EL_SCRIPT),
		ProjectSettings.globalize_path(VOICE_SCRIPT),
		"--lang", ",".join(_sel_langs()), "--speaker", ",".join(_sel_npcs())])
	var ids := _sel_ids()
	if not ids.is_empty():
		a.append_array(["--only", ",".join(ids), "--force"])
	if _replace.button_pressed:
		a.append("--replace-polly")
	return a


func _dry_run() -> void:
	if not _selection_ok():
		return
	refresh_status()
	_run_python("Dry run", [_el_args() + PackedStringArray(["--dry-run"])])


func _voice_test() -> void:
	if not _selection_ok():
		return
	refresh_status()
	_run_python("Voice test", [PackedStringArray([ProjectSettings.globalize_path(EL_SCRIPT),
		ProjectSettings.globalize_path(VOICE_SCRIPT), "--voice-test",
		"--lang", ",".join(_sel_langs()), "--speaker", ",".join(_sel_npcs())])])


func _open_voicetests() -> void:
	var dir := VOICETEST_DIR.replace("~", OS.get_environment("HOME"))
	DirAccess.make_dir_recursive_absolute(dir)
	OS.shell_open(dir)


# ---------- generate ----------

func _ask_generate() -> void:
	if not _selection_ok():
		return
	refresh_status()
	if _is_el():
		var el_body := "This calls ElevenLabs for %s and uses credits." % _what()
		if _replace.button_pressed:
			el_body += "\n\nReplace existing is on: Polly clips get replaced too."
		el_body += "\n\nRun Dry run first to see what will be made and what it costs."
		_confirm("Generate with ElevenLabs?", el_body, func(): _run_python("ElevenLabs", [_el_args()]))
		return
	var jobs := _polly_jobs()
	if jobs.is_empty():
		_log_line("Polly: nothing to make for %s (everything's recorded; use Lines or Replace existing to redo clips)." % _what(), C_INFO)
		return
	var count := 0
	for j in jobs:
		count += j.count
	var body := "Make %d clip%s with Polly for %s?" % [count, "" if count == 1 else "s", _what()]
	if _replace.button_pressed or not _sel_ids().is_empty():
		body += "\n\nExisting clips (ElevenLabs ones too) will be overwritten."
	var argvs: Array = jobs.map(func(j): return j.args)
	_confirm("Generate with Polly?", body, func(): _run_python("Polly", argvs))


## One polly_tts.py run per language and speaker: the selected clips that are
## missing, or with Lines / Replace existing, the ones asked for.
func _polly_jobs() -> Array:
	var langs := _sel_langs()
	var npcs := _sel_npcs()
	var ids := _sel_ids()
	var groups := {}
	for c in all_clips():
		if not langs.has(c.lang) or not npcs.has(c.speaker):
			continue
		if not ids.is_empty():
			if not ids.has(c.id):
				continue
		elif not _replace.button_pressed and _has_recording(c):
			continue
		var key: String = c.lang + "|" + c.dir
		if not groups.has(key):
			groups[key] = []
		groups[key].append(c)
	var jobs: Array = []
	for key in groups:
		var first: Dictionary = groups[key][0]
		var voice: Array = VOICES[first.speaker][first.lang]
		var args := PackedStringArray([
			ProjectSettings.globalize_path(POLLY_SCRIPT),
			"--out-dir", ProjectSettings.globalize_path("res://audio/%s/%s" % [first.lang, first.dir]),
			"--lang-code", voice[0],
			"--voice", voice[1],
			"--engine", polly_engine,
			"--items",
		])
		for c in groups[key]:
			args.append(c.text)
			args.append(c.id + ".mp3")
		jobs.append({"args": args, "count": groups[key].size()})
	return jobs


func _confirm(title: String, body: String, on_yes: Callable) -> void:
	_confirm_dialog.title = title
	_confirm_dialog.dialog_text = body
	_confirm_dialog.ok_button_text = "Generate"
	for c in _confirm_dialog.confirmed.get_connections():
		_confirm_dialog.confirmed.disconnect(c.callable)
	_confirm_dialog.confirmed.connect(on_yes, CONNECT_ONE_SHOT)
	_confirm_dialog.popup_centered()


# ---------- running scripts ----------

func _busy() -> bool:
	return _pid > 0


func _q(s: String) -> String:
	return "'" + s.replace("'", "'\\''") + "'"


func _open_file(res_path: String, template: String) -> void:
	var path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(path) and template != "":
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f:
			f.store_string(template)
			f.close()
	if FileAccess.file_exists(path):
		OS.shell_open(path)
	else:
		_log_line("Not found: " + path, C_WARN)


## Runs each argv (python_path + args) in turn through one zsh with ~/.zshrc
## loaded, streaming the output into the log. Exit code 1 if any run failed.
func _run_python(label: String, argvs: Array) -> void:
	if _busy():
		return
	var cmds := PackedStringArray()
	for argv in argvs:
		var quoted := PackedStringArray([_q(python_path)])
		for a in argv:
			quoted.append(_q(a))
		cmds.append(" ".join(quoted) + " 2>&1 || rc=1")
	var cmd := "source ~/.zshrc >/dev/null 2>&1; export PYTHONUNBUFFERED=1; rc=0; %s; exit $rc" % "; ".join(cmds)
	var p := OS.execute_with_pipe("/bin/zsh", ["-c", cmd], true)
	if p.is_empty():
		_log_line("Could not start zsh.", C_WARN)
		return
	_pid = p.pid
	_run_label = label
	_log_line("")
	_log_line("%s: %s" % [label, _what()], C_INFO)
	_sync_panel()
	_thread = Thread.new()
	_thread.start(_pump.bind(p.stdio, p.pid))


## Thread: forwards output lines, then reports the exit code.
func _pump(stdio: FileAccess, pid: int) -> void:
	while stdio.is_open():
		var line := stdio.get_line()
		var err := stdio.get_error()
		if line != "" or err == OK:
			_log_line.call_deferred(line)
		if err != OK:
			break
	while OS.is_process_running(pid):
		OS.delay_msec(50)
	_finished.call_deferred(OS.get_process_exit_code(pid))


func _finished(code: int) -> void:
	if _thread:
		_thread.wait_to_finish()
		_thread = null
	_pid = 0
	if code == 0:
		_log_line("%s finished." % _run_label, C_DONE)
	else:
		_log_line("%s stopped with exit code %d." % [_run_label, code], C_WARN)
	_sync_panel()
	refresh_status()


func _stop() -> void:
	if _pid > 0 and OS.is_process_running(_pid):
		OS.execute("/usr/bin/pkill", ["-TERM", "-P", str(_pid)])  # the Python under zsh
		OS.kill(_pid)
		_log_line("Stopping %s..." % _run_label, C_WARN)


func _log_line(text: String, color := Color(0.85, 0.85, 0.88)) -> void:
	print(text)
	if _log == null:
		return
	if text.begins_with("FAILED") or text.begins_with("FAIL "):
		color = C_WARN
	_log.push_color(color)
	_log.add_text(text + "\n")
	_log.pop()


func _exit_tree() -> void:
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	if _thread:
		_thread.wait_to_finish()
