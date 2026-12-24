class_name CafePhone
extends CanvasLayer
## Episode 6, phase 1: the phone orders, at the café's counter (CafeShift
## adds it; everything is drawn in code over the dining room).
##
## Julia says hello and asks the player to answer the phone. Each call:
##   1. The phone rings (on the counter, left); click it to answer.
##   2. The caller says hello with their name ("Hola, buenos días, soy
##      Jorge."), and the name writes itself on a blank order slip.
##   3. The caller says what they volunteer (Episode6Story.CALL_RAMP); the
##      player asks for the rest with the question buttons in the bar
##      (¿Qué desea? / ¿Algo más? / ¿A qué hora pasa? / ¿Para aquí o para
##      llevar?: L2 text and the player's voice in L2,
##      translated on mouseover with CC on, like Sí / No).
##   4. The player fills the slip: items from the tablet (right; click an item
##      on the slip to take one off), the time on the slip's digital clock
##      (click the hour or the minutes to move it on; past the caller's time:
##      "Uy, no, demasiado tarde." and back to 10:00), and the plate (for
##      here) or bag (to go).
##   5. ENVIAR: the caller corrects whatever's wrong ("No, no. Un café…", "No,
##      a las doce.", "No, es para llevar."), or says goodbye and the slip
##      goes up on the rail.
## Callers' voices go through the phone filter (Episode.PHONE_BUS).
##
## Help ladder (response_window_s with nothing done): level 1 the caller says
## their last turn again, level 2 the question button for what's still
## missing pulses (or ENVIAR), level 3 the slip's part for it pulses too.
## Click the phone during a call to hear the caller's last turn again.

signal _clicked_phone

const PAPER := Color(0.99, 0.97, 0.88)
const WALL := Color(0.93, 0.86, 0.74)
const COUNTER_ART := "res://art/props/cafe_counter.png"
const PHONE_ART := "res://art/props/cafe_phone.png"
## The phone with its handset lifted, during a call (same canvas as PHONE_ART).
const PHONE_ANSWERED_ART := "res://art/props/cafe_phone_answered.png"

## Julia: where she stands (feet, screen px), her height, and where she walks off to.
@export var julia_position := Vector2(150, 610)
@export var julia_height := 300.0
@export var offstage_x := -200.0
@export var walk_s := 1.1
@export var line_gap_s := 0.25
## The counter art (`cafe_counter.png`, its right end): where its top right
## corner goes (screen px) and its scale. It runs off the left edge and under the bar.
@export var counter_top_right := Vector2(400, 470)
@export var counter_scale := 0.38
## The phone (`cafe_phone.png`): its box on the counter (bottom center, screen px) and width.
@export var phone_bottom_center := Vector2(290, 522)
@export var phone_width := 150.0
## The ring: on and off times (s) and how loud.
@export var ring_db := -12.0

var e6: Episode6Story
var shift  # CafeShift

var _root: Control
var _julia: Sprite2D
var _phone: Control
var _slip: Panel
var _slip_name: Label
var _slip_rows: HFlowContainer
var _clock_h: Button
var _clock_m: Button
var _plate: Cafe6Art.Icon
var _bag: Cafe6Art.Icon
var _send: Button
var _tablet: GridContainer
var _rail: HBoxContainer
var _questions := {}  # line id -> Button
var _qlayer: CanvasLayer
var _ring_player: AudioStreamPlayer

var _busy := true
var _in_call := false
## The slip takes clicks (items, clock, plate / bag) from when the name is
## written until the call ends, even while the caller is talking: those clicks
## are silent, so they never cut a line off. A click that makes someone speak
## (ENVIAR, the clock past the caller's time) waits for the line to end.
var _slip_open := false
var _late_pending := false
var _send_pending := false
var _order := {}
var _items := {}       # the slip: item -> qty
var _time := Cafe6Phrases.START_TIME
var _here = null       # null (unset), true, false
var _said := {}        # "items", "more", "time", "here" -> true once the caller has said it
var _last_turn: Array = []
var _help := HelpLadder.new()
var _pulsing: Array = []


func _ready() -> void:
	layer = 3
	e6 = Episode.story() as Episode6Story
	_help.window_s = e6.response_window_s
	_build()
	_ring_player = AudioStreamPlayer.new()
	_ring_player.stream = _ring_stream()
	_ring_player.volume_db = ring_db
	add_child(_ring_player)


# --- the phase ------------------------------------------------------------------------------

## The whole phase, from Julia's hello to the last call. False if cut off.
func run() -> bool:
	_julia.visible = e6.phase == "arrive" or e6.call_index == 0
	_julia.position = julia_position
	_refresh_rail()
	if e6.phase == "arrive":
		if not await _say_julia(e6.HELLO_LINE):
			return false
		await _wait(line_gap_s)
		if not await _say_julia(e6.J_CALLS):
			return false
		if not await _say_julia(e6.J_PHONE):
			return false
		e6.phase = "calls"
	while e6.phase == "calls" and is_inside_tree():
		var first := e6.call_index == 0
		if not await _call(e6.current_order()):
			return false
		e6.next_call()
		_refresh_rail()
		if first and _julia.visible:
			await _wait(0.4)
			if not await _say_julia(e6.J_TO_BACK):
				return false
			var tw := create_tween()
			tw.tween_property(_julia, "position:x", offstage_x, walk_s)
			await tw.finished
			_julia.visible = false
		await _wait(0.8)
	if not is_inside_tree():
		return false
	# All five taken: Julia comes back and sends the player to the kitchen.
	_julia.position = Vector2(offstage_x, julia_position.y)
	_julia.visible = true
	var tw := create_tween()
	tw.tween_property(_julia, "position", julia_position, walk_s)
	await tw.finished
	if not await _say_julia(e6.J_KITCHEN):
		return false
	await _wait(0.4)
	e6.phase = "kitchen"
	return true


## One call, from the ring to the goodbye.
func _call(o: Dictionary) -> bool:
	_order = o
	_items = {}
	_time = Cafe6Phrases.START_TIME
	_here = null
	_said = {}
	_last_turn = []
	_slip_open = false
	_clear_slip()
	_show_questions(false)
	_busy = true
	# The ring, until the phone's clicked (help: the phone pulses).
	_ringing(true)
	_help.reset()
	_arm_ring_help()
	await _clicked_phone
	_help.cancel()
	_ringing(false)
	if not is_inside_tree():
		return false
	_in_call = true
	_phone.answered = true
	var c: String = o["caller"]
	await _wait(0.3)
	if not await _caller([[e6.hi_line(c)]]):
		return false
	_write_name(Cafe6Phrases.name_of(c, Episode.language))
	_slip_open = true
	await _wait(0.4)
	var turns: Array = []
	match o["volunteer"]:
		"all":
			turns = [e6.items_pieces(o), e6.arrive_pieces(o), e6.here_pieces(o)]
			_said = {"items": true, "time": true, "here": true}
		"items_time":
			turns = [e6.items_pieces(o), e6.arrive_pieces(o)]
			_said = {"items": true, "time": true}
		"items", "partial":
			turns = [e6.items_pieces(o)]
			_said = {"items": true}
		_:
			turns = [[e6.C_ORDER]]
	if not await _caller(turns):
		return false
	_show_questions(true)
	_busy = false
	_arm_help()
	# The call goes on (questions, the slip) until ENVIAR is right.
	while is_inside_tree():
		var done: bool = await _sent
		if done:
			break
	_in_call = false
	_phone.answered = false
	_slip_open = false
	_show_questions(false)
	return is_inside_tree()

signal _sent(ok: bool)


func _caller(turns: Array) -> bool:
	_last_turn = turns
	return await e6.play_turns(turns, _order["caller"], true)


func _say_julia(line: String) -> bool:
	_set_julia("happy")
	var ok := await Episode.play_line(line, e6.JULIA)
	if is_inside_tree():
		_set_julia("neutral")
	return ok


# --- the player's questions ----------------------------------------------------------------

func _ask(line: String) -> void:
	if _busy or not _in_call:
		return
	_help.cancel()
	_busy = true
	_set_questions_enabled(false)
	if not await Episode.play_line(line, e6.YOU):
		return
	await _wait(0.2)
	var o := _order
	var turn: Array = []
	match line:
		e6.Q_WHAT:
			turn = e6.items_pieces(o)
			_said["items"] = true
		e6.Q_MORE:
			if o["hold_last"] and not _said.get("more", false) and _said.get("items", false):
				turn = e6.also_pieces(o)
				_said["more"] = true
			else:
				turn = [e6.C_NOTHING]
		e6.Q_TIME:
			turn = e6.time_pieces(o)
			_said["time"] = true
		e6.Q_HERE:
			turn = e6.here_pieces(o)
			_said["here"] = true
	if not await _caller([turn]):
		return
	_busy = false
	_set_questions_enabled(true)
	_arm_help()


## A click on the tablet or the slip (not on an item or button): the caller
## says the order again (and the time, if they gave it unasked),
## as much of it as they've said.
func _repeat_order() -> void:
	if not _in_call or _busy or not _said.get("items", false):
		return
	_help.cancel()
	_busy = true
	_set_questions_enabled(false)
	var o := _order
	var turn: Array = e6.items_pieces(o)
	if _said.get("more", false):
		turn = [e6.C_WANT] + Episode6Story.list_pieces(o["lines"])
	var turns: Array = [turn]
	if o["volunteer"] in ["all", "items_time"]:
		turns.append(e6.arrive_pieces(o))  # the time they gave unasked: "Llego a las once."
	if not await _caller(turns):
		return
	_busy = false
	_set_questions_enabled(true)
	_arm_help()


# --- the slip --------------------------------------------------------------------------------

func _add_item(id: String) -> void:
	if not _slip_open:
		return
	_help.cancel()
	_items[id] = mini(_items.get(id, 0) + 1, 2)
	_render_items()
	_rearm()


func _remove_item(id: String) -> void:
	if not _slip_open:
		return
	_items[id] = _items.get(id, 0) - 1
	if _items[id] <= 0:
		_items.erase(id)
	_render_items()
	_rearm()


func _bump_time(minutes: int) -> void:
	if not _slip_open or _late_pending:
		return
	_help.cancel()
	_time += minutes
	_render_clock()
	if _time > _order["time"]:
		_late_pending = true  # the clock waits for "demasiado tarde"
		if not await _when_free():
			_late_pending = false
			return
		_busy = true
		_set_questions_enabled(false)
		await _wait(0.3)
		if not await _caller([[e6.C_LATE]]):
			_late_pending = false
			return
		_time = Cafe6Phrases.START_TIME
		_render_clock()
		_late_pending = false
		_busy = false
		_set_questions_enabled(true)
	_rearm()


func _set_here(v: bool) -> void:
	if not _slip_open:
		return
	_help.cancel()
	_here = v
	_plate.selected = v
	_bag.selected = not v
	_rearm()


## After a silent slip click: the help ladder starts again, unless a line is
## playing (its sequence arms it when it ends).
func _rearm() -> void:
	if not _busy:
		_arm_help()


## Waits until nobody is speaking (or the call ends). False if the call ended.
func _when_free() -> bool:
	while _busy and _in_call and is_inside_tree():
		await get_tree().process_frame
	return _in_call and is_inside_tree()


## ENVIAR: corrections for what's wrong, or the goodbye.
func _on_send() -> void:
	if not _slip_open or _send_pending:
		return
	if _busy:
		# Pressed while the caller is talking: it's taken when they finish.
		_send_pending = true
		var ok := await _when_free()
		_send_pending = false
		if not ok or _late_pending:
			return
	_help.cancel()
	_busy = true
	_set_questions_enabled(false)
	var o := _order
	var turns: Array = []
	var items_ok := _items == Episode6Story.as_counts(o["lines"])
	if not items_ok:
		turns.append([e6.C_NONO] + Episode6Story.list_pieces(o["lines"]))
		_said["items"] = true
		_said["more"] = true
	if _time != o["time"]:
		turns.append([e6.C_NO, Cafe6Phrases.time(o["time"])])
		_said["time"] = true
	if _here == null or _here != o["here"]:
		turns.append([e6.C_NO_HERE if o["here"] else e6.C_NO_TOGO])
		_said["here"] = true
	if turns.is_empty():
		if not await _caller([[e6.C_BYE]]):
			return
		await _slip_to_rail()
		_sent.emit(true)
		return
	var level := _help.raise()
	_show_help(level)
	if not await _caller(turns):
		return
	_busy = false
	_set_questions_enabled(true)
	_arm_help()
	_sent.emit(false)


# --- help ----------------------------------------------------------------------------------

func _arm_ring_help() -> void:
	_help.arm(self, func(): return not _in_call, func(_level: int):
		Cafe6Art.pulse(_phone, 0.12)
		_arm_ring_help())


func _arm_help() -> void:
	_help.arm(self, func(): return _in_call and not _busy, _help_cue)


func _help_cue(level: int) -> void:
	if not _in_call or _busy:
		return
	_busy = true
	_set_questions_enabled(false)
	_show_help(level)
	if not await _caller(_last_turn if not _last_turn.is_empty() else [[e6.hi_line(_order["caller"])]]):
		return
	_busy = false
	_set_questions_enabled(true)
	_arm_help()


## What the player still needs: the question for it (level 2) and the
## slip's part for it (level 3).
func _show_help(level: int) -> void:
	_clear_hints()
	var o := _order
	var q := ""
	var part: Control = null
	if not _said.get("items", false):
		q = e6.Q_WHAT
		part = _tablet
	elif o["hold_last"] and not _said.get("more", false):
		q = e6.Q_MORE
		part = _tablet
	elif _items != Episode6Story.as_counts(o["lines"]):
		part = _tablet
	elif not _said.get("time", false):
		q = e6.Q_TIME
		part = _clock_h
	elif _time != o["time"]:
		part = _clock_h if _time / 60 != o["time"] / 60 else _clock_m
	elif not _said.get("here", false):
		q = e6.Q_HERE
		part = _plate
	elif _here == null or _here != o["here"]:
		part = _plate if o["here"] else _bag
	else:
		part = _send
	if level >= 2:
		var b: Control = _questions.get(q, null)
		Cafe6Art.pulse(b if b else part, 0.12)
	if level >= 3 and part and not part in _pulsing:
		Cafe6Art.pulse(part, 0.06, true)
		_pulsing.append(part)


func _clear_hints() -> void:
	for p in _pulsing:
		if is_instance_valid(p):
			Fx.pulse_stop(p)
	_pulsing.clear()


# --- building it ------------------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.size = Vector2(1280, Episode.BAR_TOP)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var wall := ColorRect.new()
	wall.color = WALL
	wall.size = Vector2(1280, Episode.BAR_TOP)
	wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(wall)
	# The counter: the right end of cafe_counter.png, clipped at the bar.
	var counter_tex: Texture2D = load(COUNTER_ART)
	var csize := counter_tex.get_size() * counter_scale
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.position = Vector2(0, counter_top_right.y)
	clip.size = Vector2(counter_top_right.x, Episode.BAR_TOP - counter_top_right.y)
	_root.add_child(clip)
	var counter := TextureRect.new()
	counter.texture = counter_tex
	counter.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	counter.stretch_mode = TextureRect.STRETCH_SCALE
	counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counter.position = Vector2(counter_top_right.x - csize.x, 0)
	counter.size = csize
	counter.set_meta(HoverNames.META_ID, "")
	clip.add_child(counter)
	# Julia
	var jn := Node2D.new()
	add_child(jn)
	_julia = Sprite2D.new()
	_julia.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	jn.add_child(_julia)
	_set_julia("neutral")
	# The phone, on the counter
	_phone = _PhoneArt.new()
	_phone.texture = load(PHONE_ART)
	_phone.answered_texture = load(PHONE_ANSWERED_ART)
	var psize: Vector2 = _phone.texture.get_size() * (phone_width / _phone.texture.get_size().x)
	_phone.size = psize
	_phone.position = phone_bottom_center - Vector2(psize.x / 2.0, psize.y)
	_phone.set_meta(HoverNames.META_ID, "name_e6_phone")
	_phone.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if _in_call and not _busy:
				_help.cancel()
				_busy = true
				_set_questions_enabled(false)
				await _caller(_last_turn)
				_busy = false
				_set_questions_enabled(true)
				_arm_help()
			elif not _in_call:
				_clicked_phone.emit())
	_root.add_child(_phone)
	# The rail of taken slips, along the top
	_rail = HBoxContainer.new()
	_rail.position = Vector2(420, 12)
	_rail.add_theme_constant_override("separation", 10)
	_root.add_child(_rail)
	_build_slip()
	_build_tablet()
	_build_questions()


func _build_slip() -> void:
	_slip = Panel.new()
	_slip.position = Vector2(425, 112)
	_slip.size = Vector2(330, 455)
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.border_color = Color(0.6, 0.5, 0.35)
	sb.set_border_width_all(3)
	sb.shadow_size = 6
	sb.shadow_color = Color(0, 0, 0, 0.25)
	_slip.add_theme_stylebox_override("panel", sb)
	_slip.set_meta(HoverNames.META_ID, "name_e6_slip")
	_slip.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_repeat_order())
	_root.add_child(_slip)
	_slip_name = Label.new()
	_slip_name.position = Vector2(16, 8)
	_slip_name.size = Vector2(298, 56)
	_slip_name.add_theme_font_override("font", Cafe6Art.hand_font())
	_slip_name.add_theme_font_size_override("font_size", 40)
	_slip_name.add_theme_color_override("font_color", Color(0.1, 0.12, 0.35))
	_slip.add_child(_slip_name)
	var rule := ColorRect.new()
	rule.color = Color(0.75, 0.65, 0.5)
	rule.position = Vector2(14, 66)
	rule.size = Vector2(302, 2)
	_slip.add_child(rule)
	# The items, at the tablet's picture size, wrapping onto a second row.
	_slip_rows = HFlowContainer.new()
	_slip_rows.position = Vector2(14, 74)
	_slip_rows.size = Vector2(302, 206)
	_slip_rows.add_theme_constant_override("h_separation", 6)
	_slip_rows.add_theme_constant_override("v_separation", 4)
	_slip.add_child(_slip_rows)
	# The clock: [hour] : [minutes], each a button.
	var clock := HBoxContainer.new()
	clock.position = Vector2(42, 290)
	clock.add_theme_constant_override("separation", 0)
	_slip.add_child(clock)
	var face := TextureRect.new()
	face.texture = Cafe6Art.tool_texture("clock")
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.custom_minimum_size = Vector2(64, 64)
	clock.add_child(face)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(8, 0)
	clock.add_child(gap)
	_clock_h = _digit_button()
	_clock_h.pressed.connect(func(): _bump_time(60))
	clock.add_child(_clock_h)
	var colon := Label.new()
	colon.text = ":"
	colon.add_theme_font_size_override("font_size", 44)
	colon.add_theme_color_override("font_color", Color(0.95, 0.35, 0.2))
	clock.add_child(colon)
	_clock_m = _digit_button()
	_clock_m.pressed.connect(func(): _bump_time(30))
	clock.add_child(_clock_m)
	# For here / to go
	_plate = _tool_icon("plate", Vector2(58, 362))
	_plate.clicked.connect(func(_i): _set_here(true))
	_bag = _tool_icon("bag", Vector2(176, 362))
	_bag.clicked.connect(func(_i): _set_here(false))
	# ENVIAR
	_send = Button.new()
	_send.text = UiText.t("e6_send", Episode.language)
	_send.set_meta(HoverNames.META_TRANSLATE, func(): return UiText.t("e6_send", Episode.l1()))
	_send.position = Vector2(910, 500)
	_send.size = Vector2(220, 72)
	_style_button(_send, Color(0.27, 0.45, 0.72), 30)
	_send.pressed.connect(_on_send)
	_root.add_child(_send)
	_render_clock()


func _build_tablet() -> void:
	var frame := Panel.new()
	frame.position = Vector2(785, 112)
	frame.size = Vector2(470, 370)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.17, 0.2)
	sb.set_corner_radius_all(24)
	frame.add_theme_stylebox_override("panel", sb)
	frame.set_meta(HoverNames.META_ID, "name_e6_tablet")
	frame.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_repeat_order())
	_root.add_child(frame)
	_tablet = GridContainer.new()
	_tablet.mouse_filter = Control.MOUSE_FILTER_IGNORE  # the gaps fall through to the frame
	_tablet.columns = 4
	_tablet.position = Vector2(795, 122)
	_tablet.add_theme_constant_override("h_separation", 8)
	_tablet.add_theme_constant_override("v_separation", 8)
	_root.add_child(_tablet)
	for id in Cafe6Phrases.ITEMS:
		var ic := Cafe6Art.Icon.new()
		ic.group = "item"
		ic.use_art = true
		ic.kind = id
		ic.caption = Cafe6Phrases.label(Episode.language, id)
		ic.custom_minimum_size = Vector2(106, 112)
		ic.clicked.connect(func(i): _add_item(i.kind))
		_tablet.add_child(ic)


func _build_questions() -> void:
	_qlayer = CanvasLayer.new()
	_qlayer.layer = 8
	_qlayer.visible = false
	add_child(_qlayer)
	_qlayer.add_child(Episode.make_bar_panel())
	var lines := [e6.Q_WHAT, e6.Q_MORE, e6.Q_TIME, e6.Q_HERE]
	var w := 290.0
	var gap := 14.0
	var x0 := 640.0 - (w * 4 + gap * 3) / 2.0
	for n in lines.size():
		var b := Button.new()
		var id: String = lines[n]
		b.text = Phrases.text(Episode.language, id)
		b.set_meta(HoverNames.META_TRANSLATE, func(): return Phrases.translation(Episode.l1(), id))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.position = Vector2(x0 + n * (w + gap), Episode.bar_center_y() - 36)
		b.size = Vector2(w, 72)
		_style_button(b, Color(0.32, 0.55, 0.36), 24)
		b.pressed.connect(func(): _ask(id))
		_qlayer.add_child(b)
		_questions[id] = b


func _show_questions(on: bool) -> void:
	_qlayer.visible = on
	_set_questions_enabled(on)


func _set_questions_enabled(on: bool) -> void:
	for b in _questions.values():
		b.disabled = not on


func _digit_button() -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(76, 64)
	b.add_theme_font_size_override("font_size", 44)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.1, 0.12)
	sb.set_corner_radius_all(6)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var s2: StyleBoxFlat = sb.duplicate()
		if st == "hover":
			s2.bg_color = Color(0.2, 0.2, 0.24)
		b.add_theme_stylebox_override(st, s2)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color(0.95, 0.35, 0.2))
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


func _tool_icon(kind: String, pos: Vector2) -> Cafe6Art.Icon:
	var ic := Cafe6Art.Icon.new()
	ic.group = "tool"
	ic.use_art = true
	ic.tile = false
	ic.kind = kind
	ic.position = pos
	ic.size = Vector2(96, 86)
	_slip.add_child(ic)
	return ic


func _style_button(b: Button, color: Color, font_size: int) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", font_size)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color.lightened(0.15) if state == "hover" else (color.darkened(0.15) if state == "pressed" else color)
		if state == "disabled":
			sb.bg_color = Color(0.55, 0.55, 0.55, 0.7)
		sb.set_corner_radius_all(16)
		sb.border_color = Color(0.1, 0.1, 0.1)
		sb.set_border_width_all(3)
		b.add_theme_stylebox_override(state, sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.6))


# --- drawing the slip ---------------------------------------------------------------------------

func _clear_slip() -> void:
	_slip_name.text = ""
	_items = {}
	_render_items()
	_render_clock()
	_plate.selected = false
	_bag.selected = false
	_clear_hints()
	_slip.modulate.a = 1.0


func _write_name(name: String) -> void:
	_slip_name.text = name
	_slip_name.visible_characters = 0
	var tw := create_tween()
	tw.tween_property(_slip_name, "visible_characters", name.length(), 0.08 * name.length())


func _render_items() -> void:
	for c in _slip_rows.get_children():
		c.queue_free()
	for id in Cafe6Phrases.ITEMS:
		if not _items.has(id):
			continue
		var row := HBoxContainer.new()
		var ic := Cafe6Art.Icon.new()
		ic.group = "item"
		ic.use_art = true
		ic.tile = false
		ic.kind = id
		ic.custom_minimum_size = Vector2(94, 86)  # the tablet's picture area
		ic.clicked.connect(func(i): _remove_item(i.kind))
		row.add_child(ic)
		if _items[id] > 1:
			var q := Label.new()
			q.text = "× %d" % _items[id]
			q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			q.add_theme_font_override("font", Cafe6Art.hand_font())
			q.add_theme_font_size_override("font_size", 34)
			q.add_theme_color_override("font_color", Color(0.1, 0.12, 0.35))
			row.add_child(q)
		_slip_rows.add_child(row)


func _render_clock() -> void:
	_clock_h.text = "%2d" % Cafe6Phrases.hour12(_time)
	_clock_m.text = "%02d" % (_time % 60)


## The finished slip shrinks onto the rail.
func _slip_to_rail() -> void:
	var tw := create_tween()
	tw.tween_property(_slip, "modulate:a", 0.0, 0.35)
	await tw.finished
	_slip.modulate.a = 1.0


func _refresh_rail() -> void:
	for c in _rail.get_children():
		c.queue_free()
	for n in e6.call_index:
		var o: Dictionary = e6.orders[n]
		var mini := _MiniSlip.new()
		mini.order = o
		mini.custom_minimum_size = Vector2(150, 88)
		_rail.add_child(mini)


# --- the rest -------------------------------------------------------------------------------

func _ringing(on: bool) -> void:
	_phone.ringing = on
	if on:
		_ring_player.play()
	else:
		_ring_player.stop()


func _set_julia(face: String) -> void:
	Cast.dress(_julia, e6.JULIA, face, julia_height)


func _wait(s: float) -> bool:
	await get_tree().create_timer(s, false).timeout
	return is_inside_tree()


## A phone ring (two-tone, ring-ring, pause), made in code, looping.
static func _ring_stream() -> AudioStreamWAV:
	var rate := 22050
	var data := PackedByteArray()
	var total := int(rate * 3.0)
	data.resize(total * 2)
	for i in total:
		var t := float(i) / rate
		var cycle := fmod(t, 3.0)
		var on := cycle < 0.4 or (cycle > 0.6 and cycle < 1.0)
		var v := 0.0
		if on:
			v = 0.35 * (sin(TAU * 440.0 * t) + sin(TAU * 480.0 * t)) * (1.0 if fmod(t, 0.05) < 0.025 else 0.6)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = total
	return w


## The phone on the counter (cafe_phone.png): shakes while it rings, with
## ring arcs above it; the handset is lifted during a call (cafe_phone_answered.png).
class _PhoneArt extends Control:
	var texture: Texture2D
	var answered_texture: Texture2D
	var answered := false:
		set(v):
			answered = v
			queue_redraw()
	var ringing := false:
		set(v):
			ringing = v
			if not v:
				_t = 0.0
			queue_redraw()
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _process(delta: float) -> void:
		if ringing:
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var wob := Vector2(sin(_t * 40.0) * 3.0, 0) if ringing else Vector2.ZERO
		var tex := answered_texture if answered and answered_texture else texture
		if tex:
			draw_texture_rect(tex, Rect2(wob, size), false)
		if ringing:
			var c := Vector2(size.x / 2.0, size.y * 0.25)
			for k in 3:
				draw_arc(c, size.x * 0.22 + k * size.x * 0.1, -2.3, -0.84, 12, CafeArt.INK, 3.0)


## A taken slip on the rail: name, item icons, time and plate or bag.
class _MiniSlip extends Control:
	var order := {}

	func _ready() -> void:
		set_meta(HoverNames.META_ID, "name_e6_slip")

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, CafePhone.PAPER)
		draw_rect(r, Color(0.6, 0.5, 0.35), false, 2.0)
		var f := Cafe6Art.hand_font()
		draw_string(f, Vector2(6, 24), Cafe6Phrases.name_of(order["caller"], Episode.language), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.1, 0.12, 0.35))
		draw_string(ThemeDB.fallback_font, Vector2(size.x - 52, 24), Cafe6Phrases.clock_text(order["time"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.8, 0.3, 0.15))
		var x := 16.0
		for l in order["lines"]:
			Cafe6Art.draw_item_art(self, l[0], Vector2(x, 58), 13.0, {"cold": true})
			if l[1] > 1:
				draw_string(ThemeDB.fallback_font, Vector2(x + 10, 76), "×2", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, CafeArt.INK)
			x += 30.0
		Cafe6Art.draw_tool_art(self, "plate" if order["here"] else "bag", Vector2(size.x - 20, 62), 16.0)
