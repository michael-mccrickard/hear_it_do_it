class_name CafeService
extends Node2D
## Episode 6, phase 3: the pickups, in the dining room (CafeShift adds it;
## it's in the café's coordinates, under the room). The eight colored tables
## are out (Episode6Story.tables) with a few background diners.
##
## The clock (top right) moves on to each pickup time, through an
## intermediate time when there's a free half hour between (cross-fading).
##   For here: the customer is at their table; the tray comes up in the bar
##     and Julia says "Es para Rosa." / "Está en la mesa roja." (or "Está en
##     la mesa" + "a la derecha de la mesa verde."). Click the tray, then the
##     table. The wrong table: "Uy, no." and the directions again.
##   To go: the customer walks up ("Hola, soy María. Vengo a buscar mi
##     pedido.") and four named bags come up in the bar. The wrong bag: "No,
##     ese no es mío. Soy María."
## Then "¡Gracias!" and the player's reply (De nada), or a complaint (Gabriel
## was in a hurry: Episode6Story.complaint_pieces). For a complaint: the
## reply (Lo siento, ahora lo cambio.), the fix (a row of tools in the bar:
## the microwave, a new cup without sugar, the bag, a plate, a clean glass, a
## clean spoon, and the menu for a wrong or missing item; Episode6Story.fix_for),
## "Aquí tiene.", "¡Ahora sí, gracias!" and "De nada." A wrong reply gets
## "¿Cómo?"; a wrong fix gets the complaint again.
##
## Help ladder (response_window_s): level 1 the last line again, level 2 the
## thing to click pulses once, level 3 it keeps pulsing (the table, the bag,
## the reply, the tool).
## At the end Julia and Gabriel thank the player.

signal _picked(key: String)

@export var npc_height := 287.0
@export var julia_position := Vector2(10, 715)
@export var gabe_position := Vector2(155, 715)
@export var counter_position := Vector2(155, 715)
@export var offstage_x := -240.0
@export var walk_s := 1.1
## A seated customer's height (times the row's scale) and where they sit
## from their table's spot.
@export var seated_height := 150.0
## Seated customers drawn from sprites (Rosa, Jorge, Carlos) are this much
## larger than the drawn stand-ins.
@export var sprite_seated_scale := 1.35
@export var seated_offset := Vector2(-62, -6)
@export var chairs_per_table := 2
@export var line_gap_s := 0.3
@export var clock_fade_s := 0.6
@export var clock_hold_s := 0.9

var place: Node2D
var e6: Episode6Story
var room: CafeRoom

var _furniture: Node2D
var _tables := {}       # color -> CafeTable
var _seated := {}       # caller / diner key -> Person
var _julia: Sprite2D
var _gabe: Sprite2D
var _walker: Cafe6Art.Person = null
var _bar: CanvasLayer
var _bar_row: HBoxContainer
var _tray: _Tray = null
var _tray_held := false
var _clock_layer: CanvasLayer
var _clock_a: Label
var _clock_b: Label
var _busy := true
var _accepting := false
## True while a step's targets are up (the tray and tables, the bags, the fix
## tools, the reply buttons): a click on one is taken even while someone is
## talking. It cuts the line off, as in the earlier episodes, and the step
## gets it as soon as the line has stopped (any line still to come before
## that step is skipped).
var _open := false
var _early: Array = []     # a click taken while someone was talking
var _cut := false          # the voice was stopped by that click, not by leaving
var _cue := Callable()      # the help cue for the step waiting now
var _hint_target = null     # what levels 2 and 3 point at
var _help := HelpLadder.new()
var _pulsing: Array = []
var _last := []             # [pieces, speaker] of the last line, for level 1 and clicks
var _complainer: Cafe6Art.Person = null  # clicking them repeats the complaint
var _complaint_line: Array = []


func _ready() -> void:
	e6 = Episode.story() as Episode6Story
	room = place.room
	_help.window_s = e6.response_window_s
	_furniture = Node2D.new()
	_furniture.y_sort_enabled = true
	_furniture.z_index = 1
	add_child(_furniture)
	for cell in e6.tables:
		var t := CafeTable.new()
		t.color = e6.tables[cell]
		t.cell = cell
		t.s = room.cell_scale(cell)
		t.position = room.furniture_pos(cell)
		_furniture.add_child(t)
		t.chairs = chairs_per_table
		_tables[t.color] = t
	room.occupied = e6.tables.keys()
	room.show_spots = false  # no tables to place in Episode 6
	_julia = _sprite(e6.JULIA)
	_julia.position = julia_position
	_gabe = _sprite(e6.GABE)
	_gabe.visible = false
	_build_bar()
	_build_clock()
	# Background diners, and the for-here customers already served.
	var n := 0
	for color in e6.diners:
		_seat("diner_" + "abcd"[n % 4], color)
		n += 1
	for k in e6.service_order.slice(0, e6.service_index):
		var o: Dictionary = e6.orders[k]
		if o["here"]:
			_seat(o["caller"], o["table"]).set_face("happy")
	_show_time(e6.previous_time(), false)


## The phase, from Julia's "Ahora vienen…" to the thanks at the end.
func run() -> bool:
	if e6.service_index == 0:
		await _wait(0.4)
		if not await _say([e6.J_PICKUPS], e6.JULIA):
			return false
	while e6.phase == "service" and is_inside_tree():
		if not await _pickup(e6.current_pickup()):
			return false
		e6.next_pickup()
		await _wait(0.6)
	if not is_inside_tree():
		return false
	return await _finale()


# --- one pickup --------------------------------------------------------------------------------

func _pickup(o: Dictionary) -> bool:
	_busy = true
	var mid := e6.intermediate_time()
	if mid > 0:
		_show_time(mid)
		await _wait(clock_fade_s + clock_hold_s)
	_show_time(o["time"])
	await _wait(clock_fade_s + 0.3)
	var who: Cafe6Art.Person
	if o["here"]:
		who = _seat(o["caller"], o["table"])
		who.modulate.a = 0.0
		create_tween().tween_property(who, "modulate:a", 1.0, 0.5)
		await _wait(0.6)
		if not await _deliver_here(o):
			return false
	else:
		who = await _walk_in(o["caller"])
		if not await _deliver_togo(o, who):
			return false
	# Handed over: thanks, or a complaint.
	await _wait(0.4)
	if o["complaint"] == "":
		who.set_face("happy")
		if not await _say([e6.THANKS_LINE], o["caller"]):
			return false
		if not await _reply(o, e6.R_WELCOME):
			return false
	else:
		if not await _complaint(o, who):
			return false
	if not o["here"]:
		await _walk_out()
	return true


func _deliver_here(o: Dictionary) -> bool:
	_show_tray(o)
	_open_step()
	var turns := [[Cafe6Phrases.for_name(o["caller"])], e6.where_pieces(o)]
	if not await _say_turns(turns, e6.JULIA):
		return false
	var table: CafeTable = _tables[o["table"]]
	while is_inside_tree():
		_hint_target = table if _tray_held else _tray
		var key: String = await _expect(func(_l): await _say_turns(turns, e6.JULIA))
		if key == "tray":
			_tray_held = not _tray_held
			_tray.selected = _tray_held
			continue
		if not key.begins_with("table:") or not _tray_held:
			continue
		if key == "table:" + o["table"]:
			_close_step()
			break
		_busy = true
		_help.raise()
		Fx.shake(_julia, 0.04, 3, 0.09)
		if not await _say([e6.WRONG_LINE], e6.JULIA):
			return false
		if not await _say_turns(turns, e6.JULIA):
			return false
		_show_hint(_help.level)
	_tray_held = false
	_clear_bar()
	Fx.pulse_once(table, 0.06)
	return true


func _deliver_togo(o: Dictionary, who: Cafe6Art.Person) -> bool:
	var me: String = Cafe6Phrases.name_of(o["caller"], Episode.language)
	var bags := {}
	for name in e6.bag_names():
		var ic := _bar_icon("tool", "bag", Vector2(130, 92))
		ic.label = name
		ic.queue_redraw()
		ic.clicked.connect(func(_i): _pick("bag:" + name))
		bags[name] = ic
	_open_step()
	if not await _say([e6.pickup_line(o["caller"])], o["caller"]):
		return false
	while is_inside_tree():
		_hint_target = bags.get(me, null)
		var key: String = await _expect(func(_l): await _say([e6.pickup_line(o["caller"])], o["caller"]))
		if key == "bag:" + me:
			_close_step()
			break
		if not key.begins_with("bag:"):
			continue
		_busy = true
		_help.raise()
		Fx.shake(who, 0.04, 3, 0.09)
		if not await _say([e6.not_mine_line(o["caller"])], o["caller"]):
			return false
		_show_hint(_help.level)
	_clear_bar()
	return true


## A complaint: the reply, the fix, "Aquí tiene.", the thanks, "De nada."
func _complaint(o: Dictionary, who: Cafe6Art.Person) -> bool:
	who.set_face("sad")
	var pieces := e6.complaint_pieces(o)
	_complainer = who
	_complaint_line = [[pieces], o["caller"]]
	if not await _say([pieces], o["caller"]):
		return false
	if not e6.complained:
		e6.complained = true
		await _wait(0.2)
		if not await _say([[e6.G_SORRY]], e6.GABE):
			return false
	if not await _reply(o, e6.R_SORRY, pieces):
		return false
	# The fix.
	var fix := Episode6Story.fix_for(o)
	var tools := {}
	for t in ["heat", "remake", "bag", "plate", "glass", "spoon"]:
		var kind: String = {"heat": "microwave"}.get(t, t)
		var ic := _bar_icon("tool", kind, Vector2(64, 82))
		ic.clicked.connect(func(_i): _pick("fix:" + t))
		tools[t] = ic
	if fix.begins_with("item:"):
		for id in Cafe6Phrases.ITEMS:
			var ic := _bar_icon("item", id, Vector2(64, 82))
			ic.opts = {"cold": true}
			ic.clicked.connect(func(_i): _pick("fix:item:" + id))
			tools["item:" + id] = ic
	_open_step()
	while is_inside_tree():
		_hint_target = tools.get(fix, null)
		var key: String = await _expect(func(_l): await _say([pieces], o["caller"]))
		if key == "fix:" + fix:
			_close_step()
			Cafe6Art.pulse(tools[fix], 0.2)
			break
		if not key.begins_with("fix:"):
			continue
		_busy = true
		_help.raise()
		if not await _say([pieces], o["caller"]):
			return false
		_show_hint(_help.level)
	_complainer = null
	await _wait(0.5)
	_clear_bar()
	if not await _reply(o, e6.R_GIVE, pieces):
		return false
	who.set_face("happy")
	Fx.hop(who, 10.0)
	if not await _say([[e6.C_FIXED]], o["caller"]):
		return false
	return await _reply(o, e6.R_WELCOME, [e6.C_FIXED])


## The player's reply: three buttons, one right. A wrong one: "¿Cómo?".
## `again` is what level 1 repeats (the customer's last line).
func _reply(o: Dictionary, right: String, again := []) -> bool:
	var options: Array = e6.shuffled([e6.R_SORRY, e6.R_GIVE, e6.R_WELCOME])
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
	while is_inside_tree():
		_hint_target = buttons[right]
		var key: String = await _expect(func(_l):
			if not again.is_empty():
				await _say([again], o["caller"]))
		if not key.begins_with("reply:"):
			continue
		var id := key.trim_prefix("reply:")
		_busy = true
		_close_step()  # the buttons go; the player's own line isn't cut off
		_clear_bar()
		if not await Episode.play_line(id, e6.YOU):
			return false
		if id == right:
			break
		_help.raise()
		if not await _say([[e6.C_WHAT]], o["caller"]):
			return false
		# The buttons again.
		for k in options:
			var b := Button.new()
			b.text = Phrases.text(Episode.language, k)
			b.set_meta(HoverNames.META_TRANSLATE, func(): return Phrases.translation(Episode.l1(), k))
			b.custom_minimum_size = Vector2(360, 72)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_style_button(b, Color(0.32, 0.55, 0.36))
			b.pressed.connect(func(): _pick("reply:" + k))
			_bar_row.add_child(b)
			buttons[k] = b
		_bar.visible = true
		_open_step()
		_show_hint(_help.level)
	_close_step()
	_clear_bar()
	return true


func _finale() -> bool:
	_busy = true
	_gabe.position = Vector2(offstage_x, gabe_position.y)
	_gabe.visible = true
	var tw := create_tween()
	tw.tween_property(_gabe, "position", gabe_position, walk_s)
	await tw.finished
	if not await _say([e6.J_END], e6.JULIA):
		return false
	if not await _say([e6.G_END], e6.GABE):
		return false
	for s in [_julia, _gabe]:
		_face(s, "happy")
		Fx.hop(s, 18.0, 2)
	for p in _seated.values():
		p.set_face("happy")
	await _wait(1.2)
	e6.phase = "done"
	return true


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
	if not _open or not _busy or not _early.is_empty():
		return
	# Someone's talking: the click cuts them off and the step takes it.
	_early.append(key)
	_cut = true
	Episode.stop_voice()
	# stop_voice() resumes the cut-off line's code at once: that may already
	# have taken the click (_expect pops _early) and be waiting again, so
	# hand it over only if it's still here.
	if _accepting and not _early.is_empty():
		_picked.emit(_early.pop_front())


func _open_step() -> void:
	_open = true
	_early.clear()
	_cut = false


func _close_step() -> void:
	_open = false
	_early.clear()
	_cut = false


func _arm_help() -> void:
	_help.arm(self, func(): return _accepting and not _busy, func(level: int):
		_busy = true
		_show_hint(level)
		if _cue.is_valid():
			await _cue.call(level)
		_busy = false
		if _accepting:
			_arm_help())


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
	var free := _accepting and not _busy
	# The customer with a complaint: they say it again.
	if free and _complainer and is_instance_valid(_complainer) and _complainer.hit(pos):
		get_viewport().set_input_as_handled()
		await _replay(_complaint_line)
		return
	# A table, or someone sitting at one.
	var best: CafeTable = null
	for t in _tables.values():
		if t.hit(t.to_local(pos)) and (best == null or t.cell.y > best.cell.y):
			best = t
	for k in _seated:
		if _seated[k].hit(pos):
			best = _tables.get(_seated[k].get_meta("table"), best)
	if best:
		get_viewport().set_input_as_handled()
		_pick("table:" + best.color)
		return
	if free and (_hit_sprite(_julia, pos) or (_walker and _walker.hit(pos))):
		get_viewport().set_input_as_handled()
		if not _last.is_empty():
			await _replay(_last)


## Says a line again on a click ([turns or pieces, speaker]), pausing the help ladder.
func _replay(line: Array) -> void:
	_help.cancel()
	_busy = true
	if not await _say(line[0], line[1]):
		return
	_busy = false
	if _accepting:
		_arm_help()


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


func _bar_icon(group: String, kind: String, sz: Vector2) -> Cafe6Art.Icon:
	var ic := Cafe6Art.Icon.new()
	ic.group = group
	ic.kind = kind
	ic.custom_minimum_size = sz
	_bar_row.add_child(ic)
	_bar.visible = true
	return ic


func _clear_bar() -> void:
	for c in _bar_row.get_children():
		_bar_row.remove_child(c)
		c.queue_free()
	_bar.visible = false
	_tray = null
	_clear_hints()


## The tray for a for-here order, as Gabriel made it (with his mistake).
func _show_tray(o: Dictionary) -> void:
	_tray = _Tray.new()
	_tray.custom_minimum_size = Vector2(420, 88)
	var items: Array = []
	for l in o["lines"]:
		var id: String = l[0]
		var opts := {"hot": true}
		if id == o["complaint_item"]:
			match o["complaint"]:
				"missing":
					continue
				"wrong":
					id = o["swapped"]
				"cold":
					opts["cold"] = true
				"dirty":
					opts["dirty"] = true
		for q in l[1]:
			items.append([id, opts])
	_tray.items = items
	_tray.bagged = o["complaint"] == "togo"
	_tray.clicked.connect(func(): _pick("tray"))
	_bar_row.add_child(_tray)
	_bar.visible = true


# --- the clock ------------------------------------------------------------------------------

func _build_clock() -> void:
	_clock_layer = CanvasLayer.new()
	_clock_layer.layer = 5
	add_child(_clock_layer)
	var panel := Panel.new()
	panel.position = Vector2(1080, 14)
	panel.size = Vector2(180, 74)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.1, 0.12)
	sb.set_corner_radius_all(10)
	sb.border_color = Color(0.4, 0.4, 0.45)
	sb.set_border_width_all(3)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_meta(HoverNames.META_ID, "name_e6_clock")
	_clock_layer.add_child(panel)
	_clock_a = _clock_label(panel)
	_clock_b = _clock_label(panel)


func _clock_label(parent: Control) -> Label:
	var l := Label.new()
	l.size = parent.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 46)
	l.add_theme_color_override("font_color", Color(0.95, 0.35, 0.2))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## The clock cross-fades to a new time.
func _show_time(m: int, fade := true) -> void:
	var txt := Cafe6Phrases.clock_text(m)
	if not fade:
		_clock_a.text = txt
		_clock_a.modulate.a = 1.0
		_clock_b.modulate.a = 0.0
		return
	_clock_b.text = txt
	_clock_b.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(_clock_a, "modulate:a", 0.0, clock_fade_s)
	tw.tween_property(_clock_b, "modulate:a", 1.0, clock_fade_s)
	var a := _clock_a
	_clock_a = _clock_b
	_clock_b = a


# --- people ---------------------------------------------------------------------------------

func _sprite(sp: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.z_index = Layers.FRONT
	s.set_meta("speaker", sp)
	add_child(s)
	_face(s, "neutral")
	return s


func _face(s: Sprite2D, face: String) -> void:
	Cast.dress(s, s.get_meta("speaker"), face, npc_height)


func _hit_sprite(s: Sprite2D, pos: Vector2) -> bool:
	if not s.visible:
		return false
	var local := s.to_local(pos)
	return s.get_rect().has_point(local) and s.is_pixel_opaque(local)


## Someone sitting at a table (beside it, a little behind).
func _seat(key: String, color: String) -> Cafe6Art.Person:
	var t: CafeTable = _tables[color]
	var k := room.cell_scale(t.cell) / room.furniture_scale
	var h := seated_height * k
	if key in ["rosa", "jorge", "wine_seller"]:
		h *= sprite_seated_scale
	var p := Cafe6Art.Person.new(key, h)
	p.position = t.position + seated_offset * k
	p.set_meta("table", color)
	_furniture.add_child(p)
	_seated[key] = p
	return p


func _walk_in(caller: String) -> Cafe6Art.Person:
	_walker = Cafe6Art.Person.new(caller, npc_height)
	_walker.z_index = Layers.FRONT
	_walker.position = Vector2(offstage_x, counter_position.y)
	add_child(_walker)
	var tw := create_tween()
	tw.tween_property(_walker, "position", counter_position, walk_s)
	await tw.finished
	return _walker


func _walk_out() -> void:
	if _walker == null:
		return
	var w := _walker
	_walker = null
	var tw := create_tween()
	tw.tween_property(w, "position:x", offstage_x, walk_s)
	await tw.finished
	w.queue_free()


# --- speech ------------------------------------------------------------------------------------

## One joined line. `pieces` is [ids…] (or [[ids…]] for one turn).
func _say(pieces: Array, sp: String) -> bool:
	var turns: Array = pieces if not pieces.is_empty() and pieces[0] is Array else [pieces]
	return await _say_turns(turns, sp)


func _say_turns(turns: Array, sp: String) -> bool:
	if _open and not _early.is_empty():
		return true  # the player already clicked: skip ahead to the step
	_last = [turns, sp]
	var s: Sprite2D = _julia if sp == e6.JULIA else (_gabe if sp == e6.GABE else null)
	if s and s.visible:
		_face(s, "happy")
	var ok: bool = await e6.play_turns(turns, sp)
	if not ok and _cut and is_inside_tree():
		_cut = false
		ok = true  # cut off by the player's click, not by leaving
	if s and is_instance_valid(s) and s.visible:
		_face(s, "neutral")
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


## The tray in the bar: what Gabriel put on it, or a paper bag when he
## bagged a for-here order. Click to pick it up (it lights up).
class _Tray extends Control:
	signal clicked
	var items: Array = []  # [id, opts]
	var bagged := false
	var selected := false:
		set(v):
			selected = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		set_meta(HoverNames.META_ID, "name_e6_tray")

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			clicked.emit()

	func _draw() -> void:
		var c := size / 2.0
		if selected:
			draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.95, 0.6, 0.5))
		Cafe6Art.draw_tool(self, "tray", c + Vector2(0, 16), size.x * 0.5)
		if bagged:
			Cafe6Art.draw_bag(self, c + Vector2(0, -6), 34.0)
			return
		var n := items.size()
		for i in n:
			var x := c.x + (i - (n - 1) / 2.0) * 72.0
			Cafe6Art.draw_item(self, items[i][0], Vector2(x, c.y - 4), 26.0, items[i][1])
