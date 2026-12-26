class_name CafeSetup
extends Node2D
## Episode 5's act in the café (Episode5Story.place_component makes it;
## cafe.gd adds it). The story's state is in Episode5Story; this is what the
## player sees and does: the tables in the room, Julia and Gabriel, the
## carts in the inventory bar (CafeCarts), the help ladder.
##
## A command: the speaker hops and says it (two clips joined). The player
## opens a cart, picks up an item and clicks where it goes:
##   - a table: click a free spot (it lights up under the mouse)
##   - flowers: click a table
##   - chairs: click a table once per chair (they stay in hand); the speaker
##     counts each one out loud ("Uno.", "Dos.", …, Episode 4's count clips,
##     e4_n1…, cutting the last one off when clicked faster); the right count
##     plays the complete sound (COMPLETE_SOUND) after its number, and done
##   - a move (round 3's overrules): click the table (it lifts), then a spot
## Right: a word of praise now and then, and the next command. When it was
## the last of its kind in the round (the tables, flowers or chairs), the open
## cart closes on its own, back to the three carts. Wrong: the
## item goes back to its cart, "Uy, no.", the help level goes up and the
## command is said again.
##
## Help ladder (response_window_s with no action, or a wrong move): level 1
## says the command again, level 2 also pulses the cart (or the open cart's
## item, or the table to move), level 3 also lights the spot or pulses the
## table it goes to. Click the speaker to hear the command again.
## Right click or Esc: put down what's in hand.
##
## Between the rounds come the story's beats (_julia_leaves, _gabe_arrives,
## _conflict, _finale); each moves Episode5Story.phase on when it ends. At
## the end Julia and Gabriel face each other with hearts floating up over
## their heads (Episode 4's hearts, WineErrand).

signal _cmd_done

## The café's two owners (speaker ids; their faces come from Cast).
const OWNERS := ["dress_owner", "baker"]
const NONE := Vector2i(-1, -1)
const COMPLETE_SOUND := "res://audio/effects_common/complete1.mp3"

## The people: their height, where one stands alone and where the two stand
## together (bottom center, design px), and where they walk in from.
@export var npc_height := 287.0  # Julia's, two thirds of the other episodes' 430
@export var gabe_height := 270.0
## Gabriel's first look at Julia's arrangement: how long his hands stay on
## his head before he says anything.
@export var reaction_s := 0.9
@export var solo_position := Vector2(120, 715)
@export var julia_pair_position := Vector2(10, 715)
@export var gabe_pair_position := Vector2(155, 715)
@export var offstage_x := -240.0
@export var walk_s := 1.1
## Pauses (s): between lines of a beat, and before the reaction to a move.
@export var line_gap_s := 0.25
@export var reaction_delay_s := 0.25
## The end: how long the hearts float, and the hearts themselves (as in
## Episode 4: width px, color, how often one appears, how high it floats,
## how long it lives, how far above the head it starts).
@export var hearts_s := 3.5
@export var heart_size := 30.0
@export var heart_color := Color(0.92, 0.12, 0.22)
@export var heart_every := 0.22
@export var heart_rise := 90.0
@export var heart_life := 1.5
@export var heart_above_head := 10.0
## Share of right moves that get a word of praise (the rest go straight on).
@export_range(0.0, 1.0) var praise_chance := 0.5

var place: Node2D
var e5: Episode5Story
var room: CafeRoom
var carts: CafeCarts

var _dialog: Dialog
var _npc := {}      # speaker -> StandingNpc
var _resting := {}  # speaker -> resting face
var _tables := {}   # color -> CafeTable
## The tables' layer: y-sorted, so every table, chair and vase is drawn by
## where it stands on the floor (lower on the screen = in front).
var _furniture: Node2D
var _busy := true
## A command is out, waiting for the player.
var _awaiting := false
## The table picked up to be moved.
var _moving: CafeTable = null
var _help := HelpLadder.new()
var _pulsing: Array = []


func _ready() -> void:
	e5 = Episode.story() as Episode5Story
	_checkpoint()
	room = place.room
	_help.window_s = e5.response_window_s
	_dialog = Dialog.new()
	add_child(_dialog)
	carts = CafeCarts.new()
	add_child(carts)
	_furniture = Node2D.new()
	_furniture.name = "Furniture"
	_furniture.y_sort_enabled = true
	_furniture.z_index = 1  # over the room; the people (Layers.FRONT) in front of all
	add_child(_furniture)
	for sp in OWNERS:
		_npc[sp] = _make_npc(sp)
		_resting[sp] = "neutral"
	_place_cast()
	_rebuild_tables()
	_sync_carts()
	await get_tree().create_timer(0.4, false).timeout
	_run()


func _process(_delta: float) -> void:
	var placing = _moving != null or carts.held.get("kind", "") == "table"
	# The spots' outlines only while tables are being placed or moved (the
	# command now, or the next one between beats); gone for flowers and chairs.
	var kind: String = e5.cmd.get("kind", e5.plan[0] if not e5.plan.is_empty() else "")
	room.show_spots = placing or kind in ["table", "move"]
	if placing and _awaiting:
		var cell := room.cell_at(room.get_local_mouse_position())
		room.hover_cell = cell if cell != NONE and not e5.layout.has(cell) else NONE
	else:
		room.hover_cell = NONE


# --- the story ---------------------------------------------------------------------------

func _run() -> void:
	while is_inside_tree():
		_checkpoint()  # each phase is a scene, and each part of a round
		var ok := true
		match e5.phase:
			"arrive":
				ok = await _arrive()
			"r1", "r2", "r3":
				ok = await _round()
			"julia_leaves":
				ok = await _julia_leaves()
			"gabe_arrives":
				ok = await _gabe_arrives()
			"conflict":
				ok = await _conflict()
			"finale":
				ok = await _finale()
			"done":
				_busy = false
				await Episode.end_episode(_dialog)
				return
			_:
				return
		if not ok or not is_inside_tree():
			return


func _checkpoint() -> void:
	Episode.checkpoint("cafe", place.scene_file_path)


func _arrive() -> bool:
	_busy = true
	if not await _say(e5.JULIA, "g1"):
		return false
	await _wait(line_gap_s)
	if not await _say(e5.JULIA, e5.WELCOME_LINE):
		return false
	if not await _say(e5.JULIA, e5.NEED_HELP_LINE):
		return false
	e5.begin_round(1)
	_sync_carts()
	return true


func _round() -> bool:
	_sync_carts()
	var part := e5.round_part()
	while not e5.round_done():
		var c := e5.current_cmd()
		if c.is_empty():
			break
		if e5.round_part() != part:
			part = e5.round_part()
			_checkpoint()
		await _wait(0.3)
		if not await _give(c):
			return false
		await _cmd_done
		if not is_inside_tree():
			return false
	_busy = true
	carts.drop()
	carts.close_cart()
	e5.end_round()
	await _wait(0.5)
	return true


## Round 1 done: "Así está bien.", Julia's off to the bank.
func _julia_leaves() -> bool:
	_busy = true
	if not await _say(e5.JULIA, e5.DONE_LINE):
		return false
	await _wait(line_gap_s)
	if not await _say(e5.JULIA, e5.LEAVE_LINE):
		return false
	await _walk_out(e5.JULIA)
	e5.phase = "gabe_arrives"
	return true


## Gabriel comes in, doesn't like it, starts over (round 2).
func _gabe_arrives() -> bool:
	_busy = true
	await _walk_in(e5.GABE, solo_position)
	if not await _say(e5.GABE, "g1"):
		return false
	await _wait(0.6)
	# Hands on his head at the sight of it, then startled, arms out: "¿Qué es esto?"
	_set_face(e5.GABE, "distressed")
	await _wait(reaction_s)
	_set_face(e5.GABE, "oops")
	await _wait(reaction_s * 0.5)
	_resting[e5.GABE] = "annoyed"
	if not await _say(e5.GABE, e5.WHATS_THIS_LINE, "oops"):
		return false
	await _wait(line_gap_s)
	if not await _say(e5.GABE, e5.DONT_LIKE_LINE, "annoyed"):
		return false
	_resting[e5.GABE] = "neutral"
	if not await _say(e5.GABE, e5.START_OVER_LINE):
		return false
	await _clear_room()
	e5.begin_round(2)
	_sync_carts()
	return true


## Round 2 done. Julia comes back: "¿Qué hiciste?", a little argument, then
## they make up and start over together (round 3).
func _conflict() -> bool:
	_busy = true
	if not await _say(e5.GABE, e5.DONE_LINE):
		return false
	await _wait(0.6)
	var step := create_tween()
	step.tween_property(_npc[e5.GABE], "position", gabe_pair_position, walk_s)
	await _walk_in(e5.JULIA, julia_pair_position)
	_npc[e5.GABE].flip_h = true  # he turns to her while they talk
	# "¿Qué hiciste?" with her arms out, then folded through the rest of it.
	_resting[e5.JULIA] = "annoyed"
	if not await _say(e5.JULIA, e5.WHAT_DONE_LINE, "outraged"):
		return false
	await _wait(line_gap_s)
	if not await _say(e5.GABE, e5.LIKE_IT_LINE):
		return false
	await _wait(line_gap_s)
	if not await _say(e5.JULIA, e5.NOT_LIKE_LINE, "annoyed"):
		return false
	await _wait(1.0)
	if not await _say(e5.GABE, e5.OUR_CAFE_LINE, "neutral"):
		return false
	_resting[e5.JULIA] = "neutral"
	await _wait(line_gap_s)
	if not await _say(e5.JULIA, e5.TOGETHER_LINE):
		return false
	if not await _say(e5.GABE, e5.START_OVER_LINE):
		return false
	_npc[e5.GABE].flip_h = false  # and back to the room for the new arrangement
	await _clear_room()
	e5.begin_round(3)
	_sync_carts()
	return true


## Round 3 done: both happy, and the end.
func _finale() -> bool:
	_busy = true
	if not await _say(e5.JULIA, e5.DONE_LINE):
		return false
	await _wait(line_gap_s)
	if not await _say(e5.JULIA, e5.LOVE_IT_LINE):
		return false
	if not await _say(e5.GABE, e5.ME_TOO_LINE):
		return false
	for sp in _npc:
		_resting[sp] = "happy"
		_set_face(sp, "happy")
		Fx.hop(_npc[sp], 18.0, 2)
	await _wait(0.6)
	_face_each_other()
	await _wait(0.3)
	var serial := Episode.reset_serial
	var t := 0.0
	var i := 0
	while t < hearts_s and is_inside_tree() and serial == Episode.reset_serial:
		_spawn_heart(_npc[e5.JULIA] if i % 2 == 0 else _npc[e5.GABE])
		i += 1
		t += heart_every
		await get_tree().create_timer(heart_every, false).timeout
	if not is_inside_tree():
		return false
	await _wait(heart_life * 0.5)
	e5.phase = "done"
	return true


## Julia (on the left) and Gabriel (on the right) turn to face each other.
func _face_each_other() -> void:
	_npc[e5.JULIA].flip_h = false
	_npc[e5.GABE].flip_h = true


## One heart over `who`'s head: pops in, drifts up with a little sway, fades
## (Episode 4's, WineErrand._spawn_heart).
func _spawn_heart(who: StandingNpc) -> void:
	if who == null or not is_instance_valid(who) or not who.visible:
		return
	var r: Rect2 = who.get_global_transform() * who.get_rect()
	var head := to_local(Vector2(r.get_center().x, r.position.y))
	var h := Polygon2D.new()
	h.polygon = WineErrand._heart_points()
	h.color = heart_color
	h.z_index = Layers.FRONT + 1
	h.position = head + Vector2(randf_range(-0.25, 0.25) * r.size.x / global_scale.x, -heart_above_head)
	h.rotation = randf_range(-0.3, 0.3)
	var size := heart_size * randf_range(0.7, 1.15) / 32.0  # the outline is ~32 px wide
	h.scale = Vector2.ZERO
	add_child(h)
	var tw := h.create_tween().set_parallel()
	tw.tween_property(h, "scale", Vector2.ONE * size, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(h, "position:y", h.position.y - heart_rise * randf_range(0.8, 1.2), heart_life).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var sway := randf_range(10.0, 22.0) * (1.0 if randf() < 0.5 else -1.0)
	tw.tween_property(h, "position:x", h.position.x + sway, heart_life).set_trans(Tween.TRANS_SINE)
	tw.tween_property(h, "modulate:a", 0.0, heart_life * 0.4).set_delay(heart_life * 0.6)
	tw.chain().tween_callback(h.queue_free)




# --- commands ------------------------------------------------------------------------------

## Says a command and waits for the player.
func _give(c: Dictionary) -> bool:
	_busy = true
	_awaiting = false
	Fx.hop(_npc[c["speaker"]], 14.0)
	if not await _say_cmd(c):
		return false
	_awaiting = true
	_busy = false
	_arm_help()
	return true


func _say_cmd(c: Dictionary) -> bool:
	var sp: String = c["speaker"]
	_set_face(sp, "happy")
	var talk: int = _npc[sp].start_talking()
	var ok: bool = await e5.play_joined(e5.clips(c), sp)
	if is_inside_tree() and _npc[sp].stop_talking(talk):
		_set_face(sp, _resting[sp])
	return ok


## Right: the room and the carts catch up, maybe a word of praise, and on to
## the next command. After an overrule the one overruled gives in.
func _success() -> void:
	_busy = true
	_awaiting = false
	_help.cancel()
	_help.level = 0
	_clear_hints()
	carts.drop()
	var c := e5.current_cmd()
	e5.complete()
	if c["kind"] != "move" and not c["kind"] in e5.plan:
		carts.close_cart()  # that's all of them this round: back to the three carts
	_sync_carts()
	room.occupied = e5.layout.keys()
	await _wait(reaction_delay_s)
	var next := e5.current_cmd()
	if c["kind"] == "move":
		var other := e5.GABE if c["speaker"] == e5.JULIA else e5.JULIA
		await _say(other, e5.FINE_LINE, "neutral")
	elif next.get("kind", "") != "move" and e5.rng.randf() < praise_chance:
		await _say(c["speaker"], e5.pick(e5.PRAISE_LINES))
	_cmd_done.emit()


## Wrong: "Uy, no.", one step up the help ladder, and the command again.
func _wrong() -> void:
	_busy = true
	_help.cancel()
	var c := e5.current_cmd()
	var sp: String = c["speaker"]
	Fx.shake(_npc[sp], 0.04, 3, 0.09)
	if not await _say(sp, e5.WRONG_LINE, "neutral"):
		return
	var level := _help.raise()
	_show_help(level)
	await _wait(0.2)
	if not await _say_cmd(c):
		return
	_busy = false
	_arm_help()


func _replay() -> void:
	_help.cancel()
	_busy = true
	if not await _say_cmd(e5.current_cmd()):
		return
	_busy = false
	_arm_help()


# --- help ----------------------------------------------------------------------------------

func _arm_help() -> void:
	_help.arm(self, _still_stuck, _help_cue)


func _still_stuck() -> bool:
	return _awaiting and not _busy


func _help_cue(level: int) -> void:
	if not _awaiting:
		return
	_busy = true
	_show_help(level)
	if not await _say_cmd(e5.current_cmd()):
		return
	_busy = false
	_arm_help()


## Level 2: the cart (or the open cart's item, or the table to move) pulses
## once. Level 3: the spot lights up, or the table it goes on pulses.
func _show_help(level: int) -> void:
	var c := e5.current_cmd()
	if level >= 2:
		if c["kind"] == "move":
			if _tables.has(c["color"]):
				Fx.pulse_once(_tables[c["color"]], 0.12)
		else:
			var tile := carts.tile_for(_item_for(c))
			if tile:
				Fx.pulse_once(tile, 0.15)
	if level >= 3:
		if c["kind"] in ["table", "move"]:
			room.hint_cell = c["cell"]
		elif _tables.has(c["table"]) and not _tables[c["table"]] in _pulsing:
			Fx.pulse_start(_tables[c["table"]], 0.08)
			_pulsing.append(_tables[c["table"]])


func _clear_hints() -> void:
	room.hint_cell = NONE
	for t in _pulsing:
		if is_instance_valid(t):
			Fx.pulse_stop(t)
	_pulsing.clear()


## What the command needs from the carts.
func _item_for(c: Dictionary) -> Dictionary:
	match c["kind"]:
		"table":
			return {"kind": "table", "color": c["color"]}
		"flowers":
			return {"kind": "flowers", "color": c["flowers"]}
		"chairs":
			return {"kind": "chairs"}
	return {}


# --- clicks -----------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE \
			and (_moving != null or not carts.held.is_empty()):  # with nothing in hand, Esc pauses
		_put_down()
		get_viewport().set_input_as_handled()
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventMouseButton and event.pressed):
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		_put_down()
		get_viewport().set_input_as_handled()
		return
	if event.button_index != MOUSE_BUTTON_LEFT or _busy:
		return
	var pos: Vector2 = event.position
	var who := _npc_at(pos)
	if who != "":
		get_viewport().set_input_as_handled()
		if _awaiting:
			_replay()
		else:
			Episode.replay_last(who)
		return
	if not _awaiting:
		return
	var c := e5.current_cmd()
	var held := carts.held
	var local := room.to_local(pos)
	if _moving:
		var cell := room.cell_at(local)
		if _table_at(pos) == _moving:
			_put_down()
		elif cell != NONE and not e5.layout.has(cell):
			_try_move(cell)
		get_viewport().set_input_as_handled()
		return
	match held.get("kind", ""):
		"table":
			var cell := room.cell_at(local)
			if cell != NONE and not e5.layout.has(cell):
				get_viewport().set_input_as_handled()
				_try_table(held, cell)
		"flowers", "chairs":
			var t := _table_at(pos)
			if t:
				get_viewport().set_input_as_handled()
				if held["kind"] == "flowers":
					_try_flowers(held, t)
				else:
					_try_chair(t)
		_:
			var t := _table_at(pos)
			if t and c.get("kind", "") == "move":
				get_viewport().set_input_as_handled()
				_pick_up(t)


## Puts down what's in hand (the held item, or the table being moved).
func _put_down() -> void:
	carts.drop()
	if _moving:
		_moving.lifted = false
		_moving = null


func _try_table(item: Dictionary, cell: Vector2i) -> void:
	_help.cancel()
	var c := e5.current_cmd()
	if c["kind"] == "table" and item["color"] == c["color"] and cell == c["cell"]:
		carts.take(item)
		_add_table(item["color"], cell, true)
		_success()
	else:
		carts.drop()
		_wrong()


func _try_flowers(item: Dictionary, t: CafeTable) -> void:
	_help.cancel()
	var c := e5.current_cmd()
	if c["kind"] == "flowers" and item["color"] == c["flowers"] and t.color == c["table"]:
		t.flowers = item["color"]
		carts.take(item)
		Fx.pulse_once(t, 0.06)
		_success()
	else:
		carts.drop()
		_wrong()


## One more chair at a table. The right count: the complete sound, and done.
func _try_chair(t: CafeTable) -> void:
	_help.cancel()
	var c := e5.current_cmd()
	if c["kind"] != "chairs":
		carts.drop()
		_wrong()
		return
	if t.color != c["table"]:
		_wrong()  # the chairs stay in hand
		return
	if t.chairs >= c["count"]:
		return
	t.chairs += 1
	var count_line := "e4_n%d" % t.chairs  # "Uno.", "Dos.", … in the speaker's voice
	if t.chairs < c["count"]:
		_say(c["speaker"], count_line)  # not awaited: the next click cuts it off
		_arm_help()
		return
	_busy = true
	_awaiting = false
	carts.drop()
	await _say(c["speaker"], count_line)
	if not is_inside_tree():
		return
	await _play_sound(COMPLETE_SOUND)
	if is_inside_tree():
		_success()


## Plays a sound effect and waits for it to end.
func _play_sound(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_warning("Missing sound effect: " + path)
		return
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	add_child(p)
	p.play()
	await p.finished
	p.queue_free()


## A move: the right table lifts; the wrong one is a wrong answer.
func _pick_up(t: CafeTable) -> void:
	_help.cancel()
	if t.color != e5.current_cmd()["color"]:
		_wrong()
		return
	_moving = t
	t.lifted = true


func _try_move(cell: Vector2i) -> void:
	_help.cancel()
	var t := _moving
	_moving = null
	t.lifted = false
	if cell != e5.current_cmd()["cell"]:
		_wrong()
		return
	t.cell = cell
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(t, "position", room.furniture_pos(cell), 0.45)
	tw.tween_property(t, "s", room.cell_scale(cell), 0.45)
	_success()


# --- the room ------------------------------------------------------------------------------

func _add_table(color: String, cell: Vector2i, pop := false) -> CafeTable:
	var t := CafeTable.new()
	t.color = color
	t.cell = cell
	t.s = room.cell_scale(cell)
	t.position = room.furniture_pos(cell)
	_furniture.add_child(t)
	_tables[color] = t
	if pop:
		t.scale = Vector2.ONE * 0.6
		var tw := t.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(t, "scale", Vector2.ONE, 0.3)
	return t


## The room as the story has it (arriving, or coming back).
func _rebuild_tables() -> void:
	for t in _tables.values():
		t.queue_free()
	_tables.clear()
	for cell in e5.layout:
		var e: Dictionary = e5.layout[cell]
		var t := _add_table(e["color"], cell)
		t.flowers = e["flowers"]
		t.chairs = e["chairs"]
	room.occupied = e5.layout.keys()


## Starting over: everything slides away.
func _clear_room() -> void:
	for t in _tables.values():
		var tw = t.create_tween().set_parallel()
		tw.tween_property(t, "modulate:a", 0.0, 0.5)
		tw.tween_property(t, "position:y", t.position.y + 30.0, 0.5)
		tw.chain().tween_callback(t.queue_free)
	_tables.clear()
	room.occupied = []
	await _wait(0.7)


func _sync_carts() -> void:
	carts.set_stock(e5.tables_left(), e5.flowers_left())


func _table_at(pos: Vector2) -> CafeTable:
	var best: CafeTable = null
	for t in _tables.values():
		if t.hit(t.to_local(pos)) and (best == null or t.cell.y > best.cell.y):
			best = t  # the nearest row wins
	return best


# --- the people ----------------------------------------------------------------------------

func _make_npc(sp: String) -> StandingNpc:
	var s := StandingNpc.new()
	s.speaker = sp
	s.height = gabe_height if sp == e5.GABE else npc_height
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.z_index = Layers.FRONT
	s.visible = false
	add_child(s)
	_npc[sp] = s
	_set_face(sp, "neutral")
	return s


func _set_face(sp: String, face: String) -> void:
	_npc[sp].set_pose(face)


## Who's where for the phase (on arriving, or coming back).
func _place_cast() -> void:
	var j: StandingNpc = _npc[e5.JULIA]
	var g: StandingNpc = _npc[e5.GABE]
	match e5.phase:
		"arrive", "r1", "julia_leaves":
			j.visible = true
			j.position = solo_position
		"r2", "conflict":
			g.visible = true
			g.position = solo_position
		"r3", "finale", "done":
			j.visible = true
			g.visible = true
			j.position = julia_pair_position
			g.position = gabe_pair_position
			if e5.phase == "done":
				_face_each_other()
	# "gabe_arrives": nobody yet (he walks in).


func _walk_in(sp: String, to: Vector2) -> void:
	var s: StandingNpc = _npc[sp]
	s.position = Vector2(offstage_x, to.y)
	s.visible = true
	var tw := create_tween()
	tw.tween_property(s, "position", to, walk_s)
	await tw.finished


func _walk_out(sp: String) -> void:
	var s: StandingNpc = _npc[sp]
	var tw := create_tween()
	tw.tween_property(s, "position:x", offstage_x, walk_s)
	await tw.finished
	s.visible = false


func _npc_at(pos: Vector2) -> String:
	for sp in _npc:
		var s: StandingNpc = _npc[sp]
		if s.hit_screen(pos):
			return sp
	return ""


## A line in a face (happy while talking, by default), then back to resting.
func _say(sp: String, line: String, face := "happy") -> bool:
	_set_face(sp, face)
	var talk: int = _npc[sp].start_talking()
	var ok := await Episode.play_line(line, sp)
	if is_inside_tree() and _npc[sp].stop_talking(talk):
		_set_face(sp, _resting[sp])
	return ok


func _wait(s: float) -> bool:
	await get_tree().create_timer(s, false).timeout
	return is_inside_tree()
