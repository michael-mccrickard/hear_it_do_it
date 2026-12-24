class_name CafeDining
extends Node2D
## PARKED (Episode6Story.DINING_ORDERS): one order per diner, by name, some of
## them wrong and fixed in CafeRepair. The dining room now plays CafeTables,
## which extends this for the room, the bar, the help ladder and the camera.
##
## Episode 6, phase 2: the dining room after the kitchen (CafeShift adds it;
## it's in the café's coordinates, under the room). A table in each of the
## nine cells (Episode6Story.tables), chairs only at DINING_CHAIR_ANGLES and
## only at the DINING_CHAIR_CELLS tables, a diner in each of those tables'
## back chair (Episode6Story.dining_seats: Rosa, Jorge, Carlos, Isabella).
##
## Each diner's order in turn (Episode6Story.dining_orders; three of the five
## come out of the kitchen wrong): the serving tray comes up in the bar with
## the items as served on it, and Julia
## says "Es para Rosa." / "Está" + "en la mesa roja.". Click the tray (it
## lights up), then a table: the items go onto that table.
## The camera zooms in on that table and stays until "De nada." (a wrong
## table: until the tray is back in the bar).
##   The wrong table: its diner says "No, ese no es mío. Soy Jorge." (Julia
##     says "Uy, no." at an empty table), the items come off it, the tray is
##     back in the bar and Julia says where again.
##   The right table: "¡Gracias!" and the player's reply (Lo siento, ahora lo
##     cambio. / Aquí tiene. / De nada.: the three buttons as in the pickups;
##     De nada is right, a wrong one gets "¿Cómo?").
## A wrong order, at the right table: the diner says what's wrong ("Me falta
## una sopa.", "No, el té grande.", "Esto no es lo que pedí. Pedí una
## tostada."), the player replies (Lo siento, ahora lo cambio. is right), the
## items come off the table onto the tray in the repair screen (CafeRepair:
## the kitchen's menu and overlay, a trash can, the green check mark), and
## once it's right they go back on the table: "¡Ahora sí, gracias!" and the
## reply again (De nada).
## Then Julia: "¡Qué día! Muchas gracias." and the end.
##
## Help ladder (response_window_s): level 1 Julia's directions (or the
## diner's thanks) again, level 2 the thing to click pulses once, level 3 it
## keeps pulsing (the tray, the table, the reply).
## Leaving partway: the orders already served stay on their tables; the one
## waiting starts over.

signal _picked(key: String)

## Julia (whole sprite): her height and where she stands (bottom center).
@export var npc_height := 287.0
@export var julia_position := Vector2(120, 715)
## A seated diner's height (times the row's scale, room.cell_scale /
## furniture_scale) and their feet from the back chair's floor spot.
@export var diner_height := 150.0
@export var diner_offset := Vector2(0, 0)
## The tray in the bar: its size, and the items' height on it at most.
@export var tray_size := Vector2(340, 88)
@export var tray_item_height := 52.0
@export var line_gap_s := 0.3
## A wrong order: the pause before the diner's sigh, and after it.
@export var sigh_pause_s := 0.5
@export var sigh_after_s := 0.4
## TEMPORARY placement test: Lucía (wom2) in a vacant chair at each table
## with chairs (back left or back right; the front chairs have no sprites
## for her yet), and once alone at a table without chairs (sit_facing, on
## her own stool). She's an extra here: she doesn't speak or take clicks.
@export var test_extras := false  # off: Lucía is now the fifth diner
## The camera move: putting the tray down on a table zooms the room in on it
## (zoom times its normal size, over zoom_time_s), framed zoom_focus_lift
## above the table (times the row's scale) so the diner is in view. It stays
## there until the player's "De nada." (at a wrong table, until the items
## come off and the tray is back in the bar), then zooms back out.
@export var zoom := 2.0
@export var zoom_time_s := 0.7
@export var zoom_focus_lift := 75.0

## Who sits in each chair: [pose, flipped] (the whole-sprite sit poses;
## head/body NPCs use sit_facing for now), and where they sort around the
## table (just after their chair: CafeArt.CHAIR_SORT_Y + 0.5).
const SEAT_POSE := {
	270.0: ["sit_facing", false],     # back: facing us
	210.0: ["sit_isometric", false],  # back left: facing down-right
	330.0: ["sit_isometric", true],   # back right: facing down-left
}

var place: Node2D
var e6: Episode6Story
var room: CafeRoom

var _furniture: Node2D
var _tables := {}   # color -> CafeTable
var _diners := {}   # speaker -> _Diner
## Who runs the room (Julia; Gabriel in CafeTables' second scene): the figure,
## and their speaker id.
var _host: StandingNpc
var _host_id := Episode6Story.JULIA
var _bar: CanvasLayer
var _bar_row: HBoxContainer
var _tray: _Tray = null
var _tray_held := false
var _busy := true
var _accepting := false
## True while a step's targets are up: a click on one is taken even while
## someone is talking. The line isn't cut off: the click waits until it ends
## (the tray picks up or puts down at once).
var _open := false
var _early: Array = []
var _cue := Callable()
var _hint_target = null
var _help := HelpLadder.new()
var _pulsing: Array = []
var _last := []  # [turns, speaker]: the last line, for a click on Julia
var _view_tween: Tween
## While the reply buttons are up: the diner being answered and what they
## last said (the complaint, or the thanks). A click on them says it again.
var _reply_diner := ""
var _reply_again: Array = []


func _ready() -> void:
	_setup()
	for cell in e6.tables:
		var t := CafeTable.new()
		t.color = e6.tables[cell]
		t.cell = cell
		t.s = room.cell_scale(cell)
		t.position = room.furniture_pos(cell)
		_furniture.add_child(t)
		if cell in Episode6Story.DINING_CHAIR_CELLS:
			t.chair_angles = Episode6Story.DINING_CHAIR_ANGLES
		_tables[t.color] = t
	for d in e6.dining_seats:
		_diners[d] = _seat(d, e6.dining_seats[d], 270.0)
	if test_extras:
		for cell in Episode6Story.DINING_CHAIR_CELLS:
			_seat("lucia", e6.tables[cell], e6.pick([210.0, 330.0]))
		# And alone at a table without chairs, facing us (on her own stool).
		var bare: Array = CafeRoom.all_cells().filter(func(c): return not c in Episode6Story.DINING_CHAIR_CELLS)
		_seat("lucia", e6.tables[e6.pick(bare)], 270.0)
	# The orders already served stay on their tables.
	for k in mini(e6.dining_index, e6.dining_orders.size()):
		var o: Dictionary = e6.dining_orders[k]
		_tables[o["table"]].dishes = o["lines"]
		_diners[o["diner"]].set_mood("happy")


## The room, Julia and the bar (CafeTables uses it too).
func _setup() -> void:
	e6 = Episode.story() as Episode6Story
	room = place.room
	room.occupied = e6.tables.keys()
	room.show_spots = false
	_help.window_s = e6.response_window_s
	_furniture = Node2D.new()
	_furniture.y_sort_enabled = true
	_furniture.z_index = 1  # over the room
	add_child(_furniture)
	_host = _make_host(e6.JULIA, npc_height)
	_face_host("neutral")
	_build_bar()


func _make_host(sp: String, h: float) -> StandingNpc:
	var n := StandingNpc.new()
	n.speaker = sp
	n.height = h
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	n.z_index = Layers.FRONT
	n.position = julia_position
	add_child(n)
	return n


## The phase: each order in turn, then Julia's thanks. False if cut off.
func run() -> bool:
	await _wait(0.6)
	while is_inside_tree() and e6.dining_index < e6.dining_orders.size():
		if not await _serve(e6.current_dining()):
			return false
		e6.next_dining()
		await _wait(0.6)
	if not is_inside_tree():
		return false
	_busy = true
	if not await _say_turns([[e6.J_END]], e6.JULIA):
		return false
	_face_host("happy")
	Fx.hop(_host, 18.0, 2)
	await _wait(1.0)
	e6.phase = "done"
	e6.changed.emit()
	return true


# --- one order ---------------------------------------------------------------------------------

func _serve(o: Dictionary) -> bool:
	_busy = true
	_help.reset()
	var turns := e6.dining_turns(o)
	var right: CafeTable = _tables[o["table"]]
	var diner: _Diner = _diners[o["diner"]]
	_show_tray(o)
	_open_step()
	if not await _say_turns(turns, e6.JULIA):
		return false
	while is_inside_tree():
		_hint_target = right if _tray_held else _tray
		var key: String = await _expect(func(_l): await _say_turns(turns, e6.JULIA))
		if key == "tray":  # (while someone talks, _pick toggles it at once)
			_tray_held = not _tray_held
			_tray.selected = _tray_held
			continue
		if not key.begins_with("table:") or not _tray_held:
			continue
		var t: CafeTable = _tables[key.trim_prefix("table:")]
		t.dishes = o["served"]
		_tray_held = false
		_clear_bar()
		_zoom_to(t)
		if t == right:
			_close_step()
			break
		# The wrong table: whoever sits there says so, and the tray comes back.
		_busy = true
		_close_step()
		_help.raise()
		Fx.pulse_once(t, 0.06)
		await _wait(0.3)
		var who := _diner_at(t.color)
		if who:
			who.set_mood("sad")
			if not await _say_turns([[Episode6Story.not_mine_line(who.who)]], who.who):
				return false
		else:
			Fx.shake(_host, 0.04, 3, 0.09)
			if not await _say_turns([[e6.WRONG_LINE]], e6.JULIA):
				return false
		t.dishes = []
		if who:
			who.set_mood("neutral")
		_zoom_out()
		if not await _wait(maxf(0.3, zoom_time_s)):
			return false
		_show_tray(o)
		_open_step()
		if not await _say_turns(turns, e6.JULIA):
			return false
		_show_hint(_help.level)
	Fx.pulse_once(right, 0.06)
	await _wait(0.4)
	var ok := false
	if not o["mistake"].is_empty():
		ok = await _fix(o, right, diner)
	else:
		diner.set_mood("happy")
		diner.hop(8.0)
		if not await _say_turns([[_praise()], [e6.THANKS_LINE]], o["diner"]):
			return false
		ok = await _reply(o, e6.R_WELCOME, [e6.THANKS_LINE])
	if not ok:
		return false
	# "De nada." is said: back out to the whole room.
	_zoom_out()
	return await _wait(zoom_time_s)


var _last_praise := ""

## A praise line (Episode6Story.C_PRAISE), never the same twice running.
func _praise() -> String:
	var pool: Array = Episode6Story.C_PRAISE.filter(func(p): return p != _last_praise)
	_last_praise = e6.pick(pool)
	return _last_praise


## Something's wrong with the order: the diner says what, the player says
## "Lo siento, ahora lo cambio.", fixes it on the tray (CafeRepair), and it
## goes back on the table: "¡Ahora sí, gracias!" and "De nada."
func _fix(o: Dictionary, table: CafeTable, diner: _Diner) -> bool:
	_help.reset()
	var complaint := Episode6Story.dining_complaint(Episode6Story.mistake_wrong(o))
	# A beat, a sigh ("Mmm..." / "Uy, no..."), another beat, then what's wrong.
	await _wait(sigh_pause_s)
	diner.set_mood("sad")
	if not await _say_turns([[e6.pick(Episode6Story.C_SIGH)]], o["diner"]):
		return false
	await _wait(sigh_after_s)
	if not await _say_turns([complaint], o["diner"]):
		return false
	if not await _reply(o, e6.R_SORRY, complaint):
		return false
	await _wait(0.3)
	table.dishes = []
	var repair := CafeRepair.new()
	repair.order = o
	repair.say = func(pieces: Array) -> bool: return await _say_turns([pieces], o["diner"])
	add_child(repair)
	var ok := await repair.run()
	if is_instance_valid(repair):
		repair.queue_free()
	if not ok or not is_inside_tree():
		return false
	table.dishes = o["lines"]
	Fx.pulse_once(table, 0.06)
	await _wait(0.4)
	diner.set_mood("happy")
	diner.hop(8.0)
	if not await _say_turns([[e6.C_FIXED]], o["diner"]):
		return false
	_help.reset()
	return await _reply(o, e6.R_WELCOME, [e6.C_FIXED])


func _diner_at(color: String) -> _Diner:
	for d in _diners:
		if e6.dining_seats[d] == color:
			return _diners[d]
	return null


## The player's reply: the three buttons, one right (as in the pickups). A
## wrong one: "¿Cómo?" from the diner, and the buttons again. `again` is the
## diner's line that level 1 of the help says again.
func _reply(o: Dictionary, right: String, again: Array) -> bool:
	var options: Array = e6.shuffled([e6.R_SORRY, e6.R_GIVE, e6.R_WELCOME])
	_reply_diner = o["diner"]
	_reply_again = again
	while is_inside_tree():
		var buttons := {}
		for id in options:
			var b := Button.new()
			b.text = Phrases.text(Episode.language, id)
			b.set_meta(HoverNames.META_TRANSLATE, func(): return Phrases.translation(Episode.l1(), id))
			b.custom_minimum_size = Vector2(360, 72)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_style_button(b, Color(0.32, 0.55, 0.36))
			b.pressed.connect(func(): _pick("reply:" + id))
			_bar_row.add_child(b)
			buttons[id] = b
		_bar.visible = true
		_open_step()
		_hint_target = buttons[right]
		_show_hint(_help.level)
		var key := ""
		while not key.begins_with("reply:"):
			key = await _expect(func(_l): await _say_turns([again], o["diner"]))
		var id := key.trim_prefix("reply:")
		_reply_diner = ""
		_busy = true
		_close_step()  # the buttons go; the player's own line isn't cut off
		_clear_bar()
		if not await Episode.play_line(id, e6.YOU):
			return false
		if id == right:
			return true
		_help.raise()
		if not await _say_turns([[e6.C_WHAT]], o["diner"]):
			return false
		_reply_diner = o["diner"]
	return false


# --- waiting for a click -------------------------------------------------------------------

## Waits for the player's next click (a key from _pick), with the help ladder
## running: `cue` (level 1) is what to say again.
func _expect(cue: Callable) -> String:
	_cue = cue
	if not _early.is_empty():
		_busy = false
		return _early.pop_front()  # clicked while the line was playing
	_busy = false
	_accepting = true
	_arm_help()
	var key: String = await _picked
	_help.cancel()
	_accepting = false
	return key


func _pick(key: String) -> void:
	if _accepting and not _busy:
		_picked.emit(key)
		return
	if not _open or not _busy:
		return
	# Someone's talking: the line plays on, and the click waits for the step
	# (_expect takes it when the line is done; a help replay hands it over
	# in _after_line). Picking up or putting down the tray shows at once.
	if key == "tray":
		if _tray:
			_tray_held = not _tray_held
			_tray.selected = _tray_held
		return
	if key.begins_with("table:") and not _tray_held:
		return
	if _early.is_empty():
		_early.append(key)


## After a help replay or a click-replay while _expect waits: a click taken
## during the line goes to the step now; otherwise the ladder runs on.
func _after_line() -> void:
	_busy = false
	if not _accepting:
		return
	if not _early.is_empty():
		_picked.emit(_early.pop_front())
	else:
		_arm_help()


func _open_step() -> void:
	_open = true
	_early.clear()


func _close_step() -> void:
	_open = false
	_early.clear()


func _arm_help() -> void:
	_help.arm(self, func(): return _accepting and not _busy, func(level: int):
		_busy = true
		_show_hint(level)
		if _cue.is_valid():
			await _cue.call(level)
		_after_line())


func _show_hint(level: int) -> void:
	_clear_hints()
	if _hint_target == null or not is_instance_valid(_hint_target):
		return
	if level >= 3:
		Cafe6Art.pulse(_hint_target, 0.08, true)
		_pulsing.append(_hint_target)
	elif level >= 2:
		Cafe6Art.pulse(_hint_target, 0.12)


func _clear_hints() -> void:
	for p in _pulsing:
		if is_instance_valid(p):
			Fx.pulse_stop(p)
	_pulsing.clear()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var pos: Vector2 = event.position
	if not _accepting and not _open:
		return
	# The reply buttons are up: a click on the diner being answered says
	# their line again (the complaint, or the thanks); other tables do nothing.
	if _reply_diner != "":
		var rd: _Diner = _diners.get(_reply_diner)
		if rd and rd.hit(pos):
			get_viewport().set_input_as_handled()
			if _accepting and not _busy:
				_help.cancel()
				_busy = true
				if not await _say_turns([_reply_again], _reply_diner):
					return
				_after_line()
		return
	# A table, or someone sitting at one (the nearest row wins).
	var best: CafeTable = null
	for t in _tables.values():
		if t.hit(t.to_local(pos)) and (best == null or t.cell.y > best.cell.y):
			best = t
	for d in _diners:
		if _diners[d].hit(pos):
			best = _tables.get(e6.dining_seats[d], best)
	if best:
		get_viewport().set_input_as_handled()
		_pick("table:" + best.color)
		return
	if _accepting and not _busy and _host.hit_screen(pos) and not _last.is_empty():
		get_viewport().set_input_as_handled()
		_help.cancel()
		_busy = true
		if not await _say_turns(_last[0], _last[1]):
			return
		_after_line()


# --- the camera move ---------------------------------------------------------------------------

## Zooms the room in on table `t`: the place's root (scaled by
## Episode.fit_place) is scaled up and moved so the table and its diner sit
## in the middle of the screen above the bar, without showing past the
## room's edges. Clicks still land right (everything hit-tests through its
## own transform); the bar, captions and the repair screen are CanvasLayers,
## so they don't move.
func _zoom_to(t: CafeTable) -> void:
	var k := room.cell_scale(t.cell) / room.furniture_scale
	var focus := place.to_local(t.global_position) + Vector2(0, -zoom_focus_lift * k)
	var s := Episode.WORLD_SCALE * maxf(zoom, 1.0 / Episode.WORLD_SCALE)
	var pos := Vector2(640.0, Episode.BAR_TOP / 2.0) - focus * s
	# Not past the sides of the whole-room view, which shows a little more
	# than 0 to 1280.
	var left := -Episode.WORLD_OFFSET_X / Episode.WORLD_SCALE
	pos.x = clampf(pos.x, 1280.0 - (1280.0 - left) * s, -left * s)
	pos.y = clampf(pos.y, Episode.BAR_TOP - 720.0 * s, 0.0)
	_move_view(s, pos)


## Back to the whole room (as Episode.fit_place left it).
func _zoom_out() -> void:
	_move_view(Episode.WORLD_SCALE, Vector2(Episode.WORLD_OFFSET_X, 0))


func _move_view(s: float, pos: Vector2) -> void:
	if _view_tween:
		_view_tween.kill()
	# Scale and position both move linearly, so the focus point travels in a
	# straight line to the middle of the screen.
	_view_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_view_tween.tween_property(place, "scale", Vector2.ONE * s, zoom_time_s)
	_view_tween.tween_property(place, "position", pos, zoom_time_s)


# --- the bar ---------------------------------------------------------------------------------

func _build_bar() -> void:
	_bar = CanvasLayer.new()
	_bar.layer = 8
	_bar.visible = false
	add_child(_bar)
	_bar.add_child(Episode.make_bar_panel())
	_bar_row = HBoxContainer.new()
	_bar_row.position = Vector2(0, Episode.BAR_TOP + 6)
	_bar_row.size = Vector2(1280, Episode.BAR_HEIGHT - 12)
	_bar_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_bar_row.add_theme_constant_override("separation", 8)
	_bar.add_child(_bar_row)


func _clear_bar() -> void:
	for c in _bar_row.get_children():
		_bar_row.remove_child(c)
		c.queue_free()
	_bar.visible = false
	_tray = null
	_clear_hints()


## The kitchen's serving tray in the bar with the order on it.
func _show_tray(o: Dictionary) -> void:
	_tray = _Tray.new()
	_tray.custom_minimum_size = tray_size
	_tray.items = o["served"]  # as it came out of the kitchen
	_tray.item_h = tray_item_height
	_tray.clicked.connect(func(): _pick("tray"))
	_bar_row.add_child(_tray)
	_bar.visible = true
	_tray_held = false


# --- people ---------------------------------------------------------------------------------

## Someone in the chair at `angle` of the table `color` (SEAT_POSE): drawn
## right after that chair, so before the chairs and table in front of it.
func _seat(who: String, color: String, angle: float) -> _Diner:
	var t: CafeTable = _tables[color]
	var k := room.cell_scale(t.cell) / room.furniture_scale
	var seat: Array = SEAT_POSE.get(angle, SEAT_POSE[270.0])
	var d := _Diner.new(who, diner_height * k, seat[0], seat[1])
	var spot := CafeArt.chair_offset(angle, t.s) + CafeArt.chair_nudge(angle)
	var sort_y: float = CafeArt.CHAIR_SORT_Y.get(angle, -1.0) + 0.5
	d.position = t.position + Vector2(spot.x, sort_y)
	var off := diner_offset * k
	if seat[1]:
		off.x = -off.x
	d.feet = Vector2(0, spot.y - sort_y) + off
	_furniture.add_child(d)
	return d


func _face_host(face: String) -> void:
	_host.set_pose(face)


# --- speech ------------------------------------------------------------------------------------

func _say_turns(turns: Array, sp: String) -> bool:
	if _open and not _early.is_empty():
		return true  # the player already clicked: on to the step, no more lines
	_last = [turns, sp]
	var d: _Diner = _diners.get(sp)
	var talk := 0
	if sp == _host_id:
		_face_host("happy")
		talk = _host.start_talking()
	elif d:
		d.set_talking(true)
	var ok: bool = await e6.play_turns(turns, sp)
	if sp == _host_id and is_instance_valid(_host):
		if _host.stop_talking(talk):
			_face_host("neutral")
	elif d and is_instance_valid(d):
		d.set_talking(false)
	return ok


func _style_button(b: Button, color: Color) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 24)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color.lightened(0.15) if state == "hover" else (color.darkened(0.15) if state == "pressed" else color)
		sb.set_corner_radius_all(16)
		sb.border_color = Color(0.1, 0.1, 0.1)
		sb.set_border_width_all(3)
		b.add_theme_stylebox_override(state, sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color.WHITE)


func _wait(s: float) -> bool:
	await get_tree().create_timer(s, false).timeout
	return is_inside_tree()


## The serving tray in the bar (the kitchen's tray art) with up to four
## items on it, side by side; three stand in a triangle, one in front and
## two behind (TRI_*). Click to pick it up (it lights up).
class _Tray extends Control:
	signal clicked
	const TRAY_ART := "res://art/props/cafe_kitchen_tray.png"
	const SIZE_H := {"small": 0.8, "big": 1.12}
	## Three items: their size, and the back pair's and the front one's feet
	## from the tray's middle (the pair TRI_DX either side).
	const TRI_SCALE := 0.9
	const TRI_BACK_Y := -4.0
	const TRI_FRONT_Y := 9.0
	const TRI_DX := 30.0
	var items: Array = []  # [{item, size}, …]
	var item_h := 52.0
	var selected := false:
		set(v):
			selected = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		set_meta(HoverNames.META_ID, "name_e6_tray")

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			clicked.emit()

	func _draw() -> void:
		var sz := get_rect().size
		if selected:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(1, 0.95, 0.6, 0.5)
			sb.set_corner_radius_all(12)
			draw_style_box(sb, Rect2(Vector2.ZERO, sz))
		var tray: Texture2D = Cafe6Art.art(TRAY_ART)
		var tray_r := Rect2(Vector2(8, 0), Vector2(sz.x - 16, sz.y - 4))
		if tray:
			tray_r = Cafe6Art.fit_rect(tray, Rect2(Vector2(8, sz.y * 0.45), Vector2(sz.x - 16, sz.y * 0.55 - 2)))
			draw_texture_rect(tray, tray_r, false)
		# The items standing on the tray, a slot each (three in a triangle).
		var n := items.size()
		var slot := (sz.x - 40.0) / 4.0
		var x0 := sz.x / 2.0 - n * slot / 2.0
		var floor_y := tray_r.get_center().y + 4.0
		var feet: Array = []
		if n == 3:
			var mid := tray_r.get_center()
			feet = [mid + Vector2(-TRI_DX, TRI_BACK_Y), mid + Vector2(TRI_DX, TRI_BACK_Y), mid + Vector2(0, TRI_FRONT_Y)]
		else:
			for i in n:
				feet.append(Vector2(x0 + (i + 0.5) * slot, floor_y))
		var k := TRI_SCALE if n == 3 else 1.0
		for i in n:
			var d: Dictionary = items[i]
			var tex: Texture2D = Cafe6Art.item_texture(d.get("item", ""), "kitchen")
			if tex == null:
				continue
			var h: float = item_h * k * SIZE_H.get(d.get("size", ""), 1.0)
			var foot: Vector2 = feet[i]
			var r := Cafe6Art.fit_rect(tex, Rect2(Vector2(foot.x - slot / 2.0 + 2, foot.y - h), Vector2(slot - 4, h)))
			r.position.y = foot.y - r.size.y
			draw_texture_rect(tex, r, false)


## A diner sitting at a table (the sit_facing pose), its feet at `feet` from
## the node (the node itself sits at its sort spot). Head/body NPCs change
## their face for a mood and talk with their talking head; whole-sprite ones
## use their sit_facing_happy / _talk_neutral / _talk_sad poses where they
## have them.
class _Diner extends Node2D:
	var who := ""
	var height := 150.0
	var feet := Vector2.ZERO:
		set(v):
			feet = v
			_place()
	var mood := "neutral"
	var talking := false
	## The sit pose ("sit_facing", "sit_isometric", …) and whether mirrored.
	var base := "sit_facing"
	var flipped := false
	var _figure: NpcFigure
	var _body: Sprite2D
	var _ref_h := 0.0  # the sit_facing sprite's height: `height` is drawn at its scale

	func _init(speaker: String, h: float, pose := "sit_facing", flip := false) -> void:
		who = speaker
		height = h
		base = pose
		flipped = flip

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if Cast.is_head_body(who):
			_figure = NpcFigure.new()
			_figure.npc = Cast.npc_for(who)
			_figure.tappable = false  # clicks go through hit()
			add_child(_figure)  # sized in _place
		else:
			_body = Sprite2D.new()
			_body.flip_h = flipped
			add_child(_body)
			var ref := Cast.texture(who, "sit_facing")
			_ref_h = ref.get_height() if ref else 0.0
		_place()
		_show()

	func _place() -> void:
		if _figure:
			_figure.stand_at(feet, height, "sit_facing")
		elif _body:
			_body.position = feet

	func set_mood(m: String) -> void:
		mood = m
		_show()

	func set_talking(on: bool) -> void:
		talking = on
		if _figure:
			_figure.set_talking(on)
		else:
			_show()

	func _show() -> void:
		if _figure:
			_figure.set_pose("sit_facing")
			if mood == "happy":
				_figure.set_face("Happy")
			elif mood == "sad":
				_figure.set_face("Sad", "TalkSad")
		elif _body:
			var want: Array = [base]
			if talking:
				want = [base + ("_talk_sad" if mood == "sad" else "_talk_neutral"), base]
			elif mood == "happy":
				want = [base + "_happy", base]
			var d := Cast.data(who)
			for p in want:
				if d and not d.pose_entry(p).is_empty():
					# Every pose at sit_facing's scale (the poses' files differ in height).
					var tex := Cast.texture(who, p)
					var h := height
					if tex and _ref_h > 0.0:
						h = height * tex.get_height() / _ref_h
					Cast.dress(_body, who, p, h)
					break

	## A little hop. Only the drawing moves, not the node: the node's y is
	## its place in the room's y-sort (just after its chair), and moving it up
	## would put it behind the chair for a moment.
	func hop(h: float) -> void:
		var n: CanvasItem = _figure if _figure else _body
		if n:
			Fx.hop(n, h)

	## True if `global` is on the figure.
	func hit(global: Vector2) -> bool:
		var p := to_local(global) - feet
		return Rect2(-height * 0.25, -height, height * 0.5, height).has_point(p)
