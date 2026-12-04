extends CanvasLayer
## Top-of-screen dev dashboard, toggled with TAB on any screen. It's an
## autoload (scenes/dashboard.tscn), so it's there from the opening card on.
## The episode menu (left) starts any episode from its opening card.
## Learn Spanish / Aprenda inglés pick the language being learned (L2); each
## button is written in the language its learner already knows (L1).
## Switching restarts the episode from the opening card.
## Tracks which lines of every episode (each Story's speaker_lines(), text
## from Phrases) have a recording in audio/<lang>/<speaker>/ and generates
## the missing ones
## with Amazon Polly (tools/polly_tts.py), each speaker in their own voice
## (VOICES).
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
	"you": {"es": ["es-ES", "Lucia"], "en": ["en-US", "Danielle"]},
}
const LANGS := ["es", "en"]
## How many missing clip names the status line lists before "+N more".
const MAX_LISTED := 6

@export var python_path := "/opt/anaconda3/bin/python3"
@export var polly_engine := "generative"
@export var start_visible := false

@onready var _bar: Control = $Bar
@onready var _generate: Button = %GenerateButton
@onready var _close: Button = %CloseButton
@onready var _status: Label = %StatusLabel
@onready var _learn_es: Button = %LearnSpanishButton
@onready var _learn_en: Button = %LearnEnglishButton
@onready var _episode_menu: OptionButton = %EpisodeMenu

var _thread: Thread


func _ready() -> void:
	_bar.visible = start_visible
	_generate.pressed.connect(_on_generate)
	_close.pressed.connect(func(): _bar.visible = false)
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
		_bar.visible = not _bar.visible
		if _bar.visible:
			refresh_status()
		get_viewport().set_input_as_handled()


## Every clip the game can play, in any episode: {lang, speaker, id, text,
## dir}. dir is the speaker's folder under res://audio/<lang>/. A line two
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
	return out


func missing_clips() -> Array:
	return all_clips().filter(func(c): return not _has_recording(c))


func refresh_status() -> void:
	var clips := all_clips()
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
	_generate.disabled = missing.is_empty() or _busy()


func _clip_name(c: Dictionary) -> String:
	return "%s/%s%s" % [c.lang, (c.dir + "/") if c.dir != "" else "", c.id]


func _has_recording(c: Dictionary) -> bool:
	var folder := "res://audio/%s/%s" % [c.lang, (c.dir + "/") if c.dir != "" else ""]
	for ext in ["mp3", "ogg", "wav"]:
		if FileAccess.file_exists(folder + c.id + "." + ext):
			return true
	return false


func _busy() -> bool:
	return _thread != null and _thread.is_alive()


func _on_generate() -> void:
	if _busy():
		return
	# One Polly run per (language, folder): each folder is one speaker's voice.
	var groups := {}
	var missing := missing_clips()
	for c in missing:
		var key: String = c.lang + "|" + c.dir
		if not groups.has(key):
			groups[key] = []
		groups[key].append(c)
	if groups.is_empty():
		return
	var jobs: Array = []
	for key in groups:
		var first: Dictionary = groups[key][0]
		var voice: Array = VOICES[first.speaker][first.lang]
		var out_dir := "res://audio/%s/%s" % [first.lang, first.dir]
		var args := PackedStringArray([
			ProjectSettings.globalize_path("res://tools/polly_tts.py"),
			"--out-dir", ProjectSettings.globalize_path(out_dir),
			"--lang-code", voice[0],
			"--voice", voice[1],
			"--engine", polly_engine,
			"--items",
		])
		for c in groups[key]:
			args.append(c.text)
			args.append(c.id + ".mp3")
		jobs.append({"lang": "%s %s (%s)" % [first.lang, first.speaker, voice[1]], "args": args})
	var count := missing.size()
	_generate.disabled = true
	_status.text = "Generating %d clips with Polly..." % count
	_thread = Thread.new()
	_thread.start(_run_jobs.bind(jobs))


## Runs on the worker thread: OS.execute blocks, so the game keeps running.
func _run_jobs(jobs: Array) -> void:
	var errors: Array = []
	for job in jobs:
		var output: Array = []
		var code := OS.execute(python_path, job.args, output, true)
		var text := "\n".join(PackedStringArray(output)).strip_edges()
		print("[Polly %s] exit %d\n%s" % [job.lang, code, text])
		if code != 0:
			errors.append("%s: %s" % [job.lang, text.get_slice("\n", text.get_slice_count("\n") - 1)])
	_on_jobs_done.call_deferred(errors)


func _on_jobs_done(errors: Array) -> void:
	_thread.wait_to_finish()
	_thread = null
	refresh_status()
	if not errors.is_empty():
		_status.text = "Polly error (see Output): " + " | ".join(PackedStringArray(errors))


func _exit_tree() -> void:
	if _thread:
		_thread.wait_to_finish()
