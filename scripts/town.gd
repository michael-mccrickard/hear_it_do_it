extends Node2D
## The town map: the game's starting screen.
##
## Shows the buildings the current episode uses (Story.places(); Episode 2
## adds the park, and the road below the crossroads gives way to it).
## Outside a delivery, clicking a building goes inside it.
## During a delivery the player is carrying a crate: clicking a shop takes
## the crate there.
##
## The help ladder runs here while the episode says so (Story.help_active():
## delivering, or in Episode 2 following Canela's trail). It points at
## Story.help_target() and replays Story.help_line():
##   - Tap the carried crate (bottom center) or the produce store while
##     delivering, or the poster while searching: hear the line again.
##   - A wrong shop or no action for response_window_s: help level +1.
##   - Level 1: the line replays when you come back to the map.
##   - Level 2: the right building also wiggles as the line plays.
##   - Level 3: the right building pulses until you click it.
##
## Episode 2's search: the first time you're on the map after each clue, the
## ruckus from the shop you're heading for plays (Episode2Story.pending_ruckus)
## with a wait cursor, and the map takes no clicks until it's over.
##
## At the very start of the episode the opening card (Episode.show_intro)
## covers the map; its START button goes straight to the produce store.
##
## Debug: ` (or F1) shows the episode state. The jump keys (1-6, 0) are in
## Episode and work on every screen. Esc quits.

@onready var _buildings: Node2D = $Buildings
@onready var _ground: Node2D = $Ground
@onready var _crate_button: TextureButton = $HUD/CrateButton
@onready var _debug: Label = $HUD/DebugLabel

@onready var story: Story = Episode.story()
@onready var ds := story as DeliveryStory

## The pause (clicks already blocked) before the ruckus plays.
@export var ruckus_delay_s := 0.5


func _ready() -> void:
	Episode.fit_place(self)
	story.set_hud_mode("inventory")  # HUDs go down to the inventory area
	var places := story.places()
	for b in _buildings.get_children():
		b.visible = b.place_id in places
		b.chosen.connect(_on_chosen)
	_ground.road_below = not "park" in places
	_ground.road_above = not "post_office" in places
	_crate_button.visible = false  # the carried crate at the bottom does this now
	Episode.carried_crate_clicked.connect(_on_crate_clicked)
	var e4 := story as Episode4Story
	if e4:
		e4.box_tapped.connect(_on_box_tapped)  # a box on the map: "¿Puedes llevar la caja ...?"
	_update_debug()
	if Episode.needs_intro():
		Episode.show_intro()
		return
	var e2 := story as Episode2Story
	if e2 and e2.pending_ruckus() != "":
		await _play_ruckus(e2)
	if not story.help_active():
		return
	_target().set_pulsing(story.help.level >= 3)
	if story.help.level >= 1:
		await get_tree().create_timer(0.4).timeout
		await _speak()
	_arm_timeout()


## Plays the ruckus with every click blocked (wait cursor) until it ends.
func _play_ruckus(e2: Episode2Story) -> void:
	var path := e2.pending_ruckus()
	e2.mark_ruckus_heard()
	if not ResourceLoader.exists(path):
		push_warning("Missing ruckus sound: " + path)
		return
	var blocker := CanvasLayer.new()
	blocker.layer = 9  # over the inventory bar, HUDs and captions; under the dashboard
	var shield := Control.new()
	shield.set_anchors_preset(Control.PRESET_FULL_RECT)
	shield.mouse_filter = Control.MOUSE_FILTER_STOP
	shield.mouse_default_cursor_shape = Control.CURSOR_WAIT
	blocker.add_child(shield)
	add_child(blocker)
	await get_tree().create_timer(ruckus_delay_s).timeout
	var player := AudioStreamPlayer.new()
	player.stream = load(path)
	add_child(player)
	player.play()
	await player.finished
	player.queue_free()
	blocker.queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_ESCAPE:
			get_tree().quit()
		KEY_QUOTELEFT, KEY_F1:
			_debug.visible = not _debug.visible


func _on_box_tapped(_i: int) -> void:
	if story.help_active() and story.help_target() == "post_office":
		_replay()


func _on_crate_clicked() -> void:
	if ds and ds.is_delivering():
		_replay()


func _on_chosen(b: TextureButton) -> void:
	if ds and ds.is_delivering():
		if b.place_id == "produce":
			_replay()  # the stand is where the order came from: ask again
			return
		story.help.cancel()
		Episode.go_to_shop(b.place_id)
		return
	story.help.cancel()
	Episode.go_to(b.target_scene)


func _target() -> TextureButton:
	for b in _buildings.get_children():
		if b.place_id == story.help_target():
			return b
	return null


## The help line ("Lleva esto a ...", "Se fue a ..."), with the level 2
## wiggle when it applies.
func _speak() -> void:
	if story.help.level >= 2:
		_target().wiggle()
	var line: Array = story.help_line()
	if line.size() < 2:
		return  # nothing to say (Episode 3's orders): the wiggle and pulse are the help
	await Episode.play_line(line[0], line[1])


## Tapping to hear it again never raises the help level.
func _replay() -> void:
	story.help.cancel()
	await _speak()
	_arm_timeout()


## The map's help window (the Story's ladder, so the level carries over from
## the shops and back).
func _arm_timeout() -> void:
	story.help.arm(self, story.help_active, _give_help)


## The cue after a timeout: the level 3 pulse, then the line (with the level 2 wiggle).
func _give_help(level: int) -> void:
	_update_debug()
	_target().set_pulsing(level >= 3)
	await _speak()
	_arm_timeout()


func _update_debug() -> void:
	if ds == null:
		_debug.text = "episode %d (card only)" % Episode.episode_num
		return
	var s := "episode %d · seed %d · %s · round %d" % [Episode.episode_num, story.rng.seed, ds.phase_name(), ds.round_idx + 1]
	var e1 := story as Episode1Story
	var e2 := story as Episode2Story
	if e1 and e1.is_shopping():
		s += " · money %d · bag %s · checked %s" % [e1.money, e1.bag, e1.confirmed.keys()]
	if e2 and e2.is_searching():
		s += " · trail %d → %s · dog %s" % [e2.trail_idx, e2.search_target(), e2.dog_carried]
	if ds.is_delivering():
		s += " · crate %d → %s" % [ds.crate_idx + 1, ds.delivery_target()]
	var e4 := story as Episode4Story
	if e4:
		s += " · orders %s · in bar %s" % [e4.orders.map(func(o): return o["status"]), e4.boxes_in_bar()]
	if story.help_active():
		s += " · help %d" % story.help.level
	_debug.text = s
