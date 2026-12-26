class_name CafeTables
extends CafeDining
## Episode 6, phase 2: serving the dining room (CafeShift adds it). Twelve
## diners at four tables, told apart only by looks: everyone's outfit is one
## color, with a hat in another (Episode6Story.people, CafeDiner). Julia never
## says a name. Three acts, each with its own trays in the bar
## (Episode6Story.steps, serve_trays):
##   A  four trays of three of a drink: "Lleva las cervezas a la mesa roja."
##   B  four trays, a food each: "Lleva la sopa al hombre de rojo."
##   C  four new trays: "Lleva el pastel a la mujer de azul con el sombrero
##      verde." (two of the three to the tricky pairs)
## B and C leave one tray over.
##
## Click a tray (it lights up; another tray switches to that one), then a
## table (A) or a diner (B, C; in A a diner counts as their table). Whoever
## gets something wrong, the wrong tray or the wrong person, says "No, no es
## para mí.", the tray goes back in the bar and Julia says the command again.
## Right: a praise and "¡Gracias!".
##
## Then the second scene: Julia excuses herself and goes, the diners and what's
## on the tables fade out, Gabriel comes in and new diners fade in, drawn by
## the same rules at the same tables. He gives the same three kinds of command,
## and half of the food orders have one mistake (a step's "mistake"): the diner
## sighs, the others at the table murmur something disapproving (C_BAD, half
## volume, overlapping a little), the diner says what's wrong, and the player
## fixes the tray in CafeRepair. Back on the table: "¡Ahora sí, gracias!", and
## the others approve (C_GOOD). Julia comes back for the end.
##
## Help ladder: level 1 the command again, level 2 the right tray, or once
## it's picked up the right table or diner, pulses once, level 3 keeps pulsing.
## Click Julia to hear the command again. Leaving partway: what's been served
## stays served; the command that was waiting starts over.

const FACING := {210.0: "right", 270.0: "", 330.0: "left"}
## The empty chairs' spots too (none: each table has only its diners' chairs).
const CHAIRS := Episode6Story.SERVE_SEATS

## The camera closes in on a table for what its diners say (0 = it stays put).
@export var serve_zoom := 1.6
## The pause between two commands, and between two acts.
@export var step_gap_s := 0.5
@export var act_gap_s := 0.9
## The two scenes' change: walking, fading, and where the two stand together
## at the end (Julia, Gabriel), as in Episode 5.
@export var walk_s := 1.3
@export var fade_s := 0.9
@export var offstage_x := -240.0
@export var gabe_height := 270.0
@export var julia_pair_position := Vector2(10, 715)
@export var gabe_pair_position := Vector2(155, 715)
## The pause before each companion's comment (they come in close succession).
@export var chorus_gap_s := 0.12
## The disapproving murmurs before a complaint: their level (dB, added to the
## voice's; -6 is half volume) and how much each overlaps the one before (s).
@export var murmur_db := -6.0
@export var murmur_overlap_s := 0.3

var _people: Array = []  # CafeDiner, as in e6.people
var _trays := {}         # item -> _Tray
var _held := ""          # the item on the tray picked up
var _step := {}


func _ready() -> void:
	_setup()
	zoom = serve_zoom
	for cell in e6.tables:
		var t := CafeTable.new()
		t.color = e6.tables[cell]
		t.cell = cell
		t.s = room.cell_scale(cell)
		t.position = room.furniture_pos(cell)
		_furniture.add_child(t)
		t.chair_angles = CHAIRS
		_tables[t.color] = t
	if e6.serve_round == 1:
		_host.visible = false
		_set_host(_make_host(e6.GABE, gabe_height))
		if e6.phase == "done":
			_host.position = gabe_pair_position
			var julia := _make_host(e6.JULIA, npc_height)
			julia.position = julia_pair_position
	_seat_everyone()
	for k in mini(e6.dining_index, e6.steps.size()):  # already served
		var st: Dictionary = e6.steps[k]
		_put_down(Episode6Story.step_items(st), st["table"], st["person"])


func _set_host(n: StandingNpc) -> void:
	_host = n
	_host_id = n.speaker


func _seat_everyone() -> void:
	_people.clear()
	for p in e6.people:
		_people.append(_seat_person(p))


func _seat_person(p: Dictionary) -> CafeDiner:
	var t: CafeTable = _tables[p["table"]]
	var angle: float = p["seat"]
	var d := CafeDiner.new(p["who"], diner_height * room.cell_scale(t.cell) / room.furniture_scale, FACING[angle])
	d.clothes_color = CafeArt.TINT[p["clothes"]]
	d.hat_color = CafeArt.TINT[p["hat"]]
	var spot := CafeArt.chair_offset(angle, t.s) + CafeArt.chair_nudge(angle)
	var sort_y: float = CafeArt.CHAIR_SORT_Y[angle] + 0.5  # just after their chair
	d.position = t.position + Vector2(spot.x, sort_y)
	d.feet = Vector2(0, spot.y - sort_y)
	_furniture.add_child(d)
	return d


func run() -> bool:
	await _wait(0.6)
	while is_inside_tree():
		if not await _serve_round():
			return false
		if e6.serve_round + 1 >= e6.serve_rounds.size():
			break
		if not await _change_over():
			return false
	if not is_inside_tree():
		return false
	return await _ending()


func _serve_round() -> bool:
	var act := -1
	while is_inside_tree() and e6.dining_index < e6.steps.size():
		_step = e6.steps[e6.dining_index]
		if _step["act"] != act:
			if act != -1:
				(get_parent() as CafeShift).checkpoint()  # each part is a scene
				if not await _wait(act_gap_s):
					return false
			act = _step["act"]
			_show_trays(act)
		if not await _serve_step():
			return false
		e6.next_dining()
		if not await _wait(step_gap_s):
			return false
	_busy = true
	if is_inside_tree():
		_clear_bar()
	return is_inside_tree()


## Julia goes, the room empties, Gabriel comes in, the room fills.
func _change_over() -> bool:
	if not await _say_turns([[e6.J_LEAVE]], e6.JULIA):
		return false
	e6.set_serve_round(e6.serve_round + 1)  # leaving now comes back to Gabriel's
	e6.changed.emit()
	(get_parent() as CafeShift).checkpoint()
	_walk(_host, offstage_x)
	for d: CafeDiner in _people:
		d.fade(0.0, fade_s)
	for t: CafeTable in _tables.values():
		create_tween().tween_property(t, "places_alpha", 0.0, fade_s)
	if not await _wait(maxf(walk_s, fade_s) + 0.3):
		return false
	_host.visible = false
	for d in _people:
		d.queue_free()
	for t: CafeTable in _tables.values():
		t.places = {}
		t.places_alpha = 1.0
	_set_host(_make_host(e6.GABE, gabe_height))
	_host.position.x = offstage_x
	_walk(_host, julia_position.x)
	if not await _wait(walk_s):
		return false
	if not await _say_turns([[e6.G_MORE]], e6.GABE):
		return false
	_seat_everyone()
	for d: CafeDiner in _people:
		d.fade(1.0, fade_s)
	return await _wait(fade_s + 0.5)


## Julia comes back in beside Gabriel, and they thank the player.
func _ending() -> bool:
	_busy = true
	(get_parent() as CafeShift).checkpoint()
	var gabe := _host
	var julia := _make_host(e6.JULIA, npc_height)
	julia.position.x = offstage_x
	_walk(gabe, gabe_pair_position.x)
	_walk(julia, julia_pair_position.x)
	if not await _wait(walk_s):
		return false
	_set_host(julia)
	if not await _say_turns([[e6.J_END]], e6.JULIA):
		return false
	_set_host(gabe)
	if not await _say_turns([[e6.G_END]], e6.GABE):
		return false
	for n in [julia, gabe]:
		n.set_pose("happy")
		Fx.hop(n, 18.0, 2)
	await _wait(1.0)
	e6.phase = "done"
	e6.changed.emit()
	return is_inside_tree()


func _walk(n: StandingNpc, x: float) -> void:
	create_tween().tween_property(n, "position:x", x, walk_s)


# --- one command ---------------------------------------------------------------------------

func _serve_step() -> bool:
	_busy = true
	_help.reset()
	var turns := [e6.serve_pieces(_step)]
	_hold("")
	_open_step()
	if not await _say_turns(turns, _host_id):
		return false
	while is_inside_tree():
		_aim_hint()
		var key: String = await _expect(func(_l): await _say_turns(turns, _host_id))
		if key.begins_with("tray:"):
			_toggle(key.trim_prefix("tray:"))
			continue
		if _held == "":
			continue
		var person := -1
		var color := key.trim_prefix("table:")
		if key.begins_with("person:"):
			person = int(key.trim_prefix("person:"))
			color = e6.people[person]["table"]
		if _step["act"] == 0:
			person = -1  # a tray for the whole table
		elif person == -1:
			continue  # on the tabletop: for whom?
		var item := _held
		var right: bool = item == _step["item"] and color == _step["table"] and person == _step["person"]
		_busy = true
		_close_step()
		_clear_hints()
		_set_tray_shown(item, false)
		_hold("")
		_put_down([item], color, person)
		_close_in(_tables[color])
		Fx.pulse_once(_tables[color], 0.04)
		if not await _wait(0.4):
			return false
		var them: Array = _at_table(color) if person == -1 else [person]
		var speaker: int = e6.pick(them)
		if right and _step.has("mistake"):
			if not await _fix_step(person, color):
				return false
			_back_out()
			return true
		if right:
			for i in them:
				_people[i].set_mood("happy")
				_people[i].hop(8.0)
			if not await _person_says(speaker, [[_praise()], [e6.THANKS_LINE]]):
				return false
			_back_out()
			return true
		_help.raise()
		for i in them:
			_people[i].set_mood("sad")
		if not await _person_says(speaker, [[Episode6Story.NOT_MINE_LINE]]):
			return false
		_take_back([item], color, person)
		for i in them:
			_people[i].set_mood("neutral")
		_set_tray_shown(item, true)
		_back_out()
		if not await _wait(zoom_time_s if serve_zoom > 0.0 else 0.3):
			return false
		_open_step()
		if not await _say_turns(turns, _host_id):
			return false
		_aim_hint()
		_show_hint(_help.level)
	return false


## The right tray to the right person, but the kitchen got it wrong. The
## whole table turns sad together just before the diner's sigh and stays sad
## (talking with sad talk heads) until it's fixed; then the bell rings as the
## right order lands, they all turn happy together and stay happy.
func _fix_step(person: int, color: String) -> bool:
	var d: CafeDiner = _people[person]
	var table: Array = _at_table(color)
	var others: Array = table.filter(func(i): return i != person)
	if not await _wait(sigh_pause_s):
		return false
	for i in table:
		_people[i].set_mood("sad")
	if not await _person_says(person, [[e6.pick(Episode6Story.C_SIGH)]]):
		return false
	if not await _wait(sigh_after_s):
		return false
	if not await _murmur(others, Episode6Story.C_BAD):
		return false
	if not await _person_says(person, [Episode6Story.dining_complaint(Episode6Story.mistake_wrong(_step))]):
		return false
	if not await _wait(0.3):
		return false
	# The tray goes back to be put right.
	_take_back([_step["item"]], color, person)
	_bar.visible = false
	var repair := CafeRepair.new()
	repair.order = _step
	repair.say = func(pieces: Array) -> bool: return await _person_says(person, [pieces])
	add_child(repair)
	var ok := await repair.run()
	if is_instance_valid(repair):
		repair.queue_free()
	if not ok or not is_inside_tree():
		return false
	_bar.visible = true
	_put_down(Episode6Story.step_items(_step), color, person)
	Fx.pulse_once(_tables[color], 0.04)
	CafeKitchen.ding(self)
	for i in table:
		_people[i].set_mood("happy")
	d.hop(8.0)
	if not await _wait(0.4):
		return false
	if not await _person_says(person, [[e6.C_FIXED]]):
		return false
	return await _chorus(others, Episode6Story.C_GOOD)


## Each of `who` says a different one of `lines`, one right after another.
func _chorus(who: Array, lines: Array, mood := "") -> bool:
	var said: Array = e6.shuffled(lines)
	for i in e6.shuffled(who):
		if not await _wait(chorus_gap_s):
			return false
		if mood != "":
			_people[i].set_mood(mood)
		if not await _person_says(i, [[said.pop_back()]]):
			return false
	return true


## Each of `who` says a different one of `lines`, quietly (murmur_db), each
## starting murmur_overlap_s before the last one ends. Returns once the last
## has ended (false if the scene was left or reset meanwhile).
func _murmur(who: Array, lines: Array, mood := "") -> bool:
	var said: Array = e6.shuffled(lines)
	var serial := Episode.reset_serial
	var left := 0.0  # time still to run on the last murmur started
	for i in e6.shuffled(who):
		var d: CafeDiner = _people[i]
		if mood != "":
			d.set_mood(mood)
		d.set_talking(true)
		var secs = Episode.play_aside(said.pop_back(), e6.people[i]["who"], murmur_db)
		get_tree().create_timer(maxf(secs, 0.6), false).timeout.connect(func():
			if is_instance_valid(d):
				d.set_talking(false))
		left = maxf(secs, 0.6)
		if not await _wait(maxf(left - murmur_overlap_s, 0.1)) or serial != Episode.reset_serial:
			return false
		left = murmur_overlap_s
	return await _wait(left) and serial == Episode.reset_serial


func _at_table(color: String) -> Array:
	return range(e6.people.size()).filter(func(i): return e6.people[i]["table"] == color)


func _person_says(i: int, turns: Array) -> bool:
	var d: CafeDiner = _people[i]
	d.set_talking(true)
	var ok: bool = await e6.play_turns(turns, e6.people[i]["who"])
	if is_instance_valid(d):
		d.set_talking(false)
	return ok


## Puts items before the person, or before each one at the table.
func _put_down(items: Array, color: String, person: int) -> void:
	var t: CafeTable = _tables[color]
	var places: Dictionary = t.places.duplicate(true)
	for i in (_at_table(color) if person == -1 else [person]):
		var seat: float = e6.people[i]["seat"]
		places[seat] = places.get(seat, []) + items
	t.places = places


func _take_back(items: Array, color: String, person: int) -> void:
	var t: CafeTable = _tables[color]
	var places: Dictionary = t.places.duplicate(true)
	for i in (_at_table(color) if person == -1 else [person]):
		var at: Array = places[e6.people[i]["seat"]]
		for it in items:
			at.remove_at(at.rfind(it))
	t.places = places


func _close_in(t: CafeTable) -> void:
	if serve_zoom > 0.0:
		_zoom_to(t)


func _back_out() -> void:
	if serve_zoom > 0.0:
		_zoom_out()


# --- the trays -----------------------------------------------------------------------------

## The act's trays, without the ones already served.
func _show_trays(act: int) -> void:
	_clear_bar()
	_trays.clear()
	_held = ""
	for item in e6.serve_trays[act]:
		var tray := _Tray.new()
		tray.custom_minimum_size = Vector2(268, tray_size.y)  # four of them clear the pause button
		tray.items = []
		for k in (3 if act == 0 else 1):
			tray.items.append({"item": item, "size": ""})
		tray.item_h = tray_item_height
		tray.set_meta(HoverNames.META_ID, "name_e6_" + item)
		tray.clicked.connect(func(): _pick("tray:" + item))
		_bar_row.add_child(tray)
		_trays[item] = tray
	for k in e6.dining_index:
		if e6.steps[k]["act"] == act:
			_set_tray_shown(e6.steps[k]["item"], false)
	_bar.visible = true


## A served tray leaves a gap, so the others stay where they were.
func _set_tray_shown(item: String, on: bool) -> void:
	var tray: Control = _trays[item]
	tray.modulate.a = 1.0 if on else 0.0
	tray.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE


func _hold(item: String) -> void:
	_held = item
	for i in _trays:
		_trays[i].selected = i == item


func _toggle(item: String) -> void:
	_hold("" if item == _held else item)
	_aim_hint()


## What the help points at: the right tray, then where it goes.
func _aim_hint() -> void:
	_hint_target = _trays[_step["item"]]
	if _held == _step["item"]:
		_hint_target = _tables[_step["table"]] if _step["act"] == 0 else _people[_step["person"]]


# --- clicks --------------------------------------------------------------------------------

func _pick(key: String) -> void:
	if _accepting and not _busy:
		_picked.emit(key)
		return
	if not _open or not _busy:
		return
	# Julia's talking: her line plays on. Trays pick up at once; a click on
	# where it goes waits for her to finish (_expect takes it).
	if key.begins_with("tray:"):
		_toggle(key.trim_prefix("tray:"))
	elif _held != "" and _early.is_empty():
		_early.append(key)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if not _accepting and not _open:
		return
	var pos: Vector2 = get_canvas_transform().affine_inverse() * event.position
	# The diner the click is nearest the middle of, else a table.
	var best := -1
	var best_d := 1.0
	for i in _people.size():
		var d: float = _people[i].hit_distance(pos)
		if d < best_d:
			best = i
			best_d = d
	if best >= 0:
		get_viewport().set_input_as_handled()
		_pick("person:%d" % best)
		return
	for t in _tables.values():
		if t.hit(t.to_local(pos)):
			get_viewport().set_input_as_handled()
			_pick("table:" + t.color)
			return
	if _accepting and not _busy and _host.hit_screen(event.position) and not _last.is_empty():
		get_viewport().set_input_as_handled()
		_help.cancel()
		_busy = true
		if not await _say_turns(_last[0], _last[1]):
			return
		_after_line()
