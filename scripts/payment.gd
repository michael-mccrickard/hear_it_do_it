class_name Payment
extends Node
## Episode 4's paying with bills, shared by the post office (Jorge) and the
## beverage store (Carlos). The place starts it with a price and the line
## that names it; tapping the money in the bar opens it into three piles of
## bills, 10, 5 and 1, each unlimited. Each bill clicked flies onto the
## counter (bill_spot) and the seller counts, in their own voice:
##   - each bill: the running total ("Diez.", "Quince.", "Dieciséis.");
##     clicked faster than they can say it, they skip to the latest total;
##   - the exact amount: the last total, "¡Gracias!", then the place's on_paid
##     (the box goes behind the counter, the wine comes over) while the bills
##     fade;
##   - too much: "Uy, es mucho." in place of the total, the bills fly back,
##     the count starts over and the help goes up.
## Help (Episode 4's ladder, e4.help), after its window with the total still
## short: level 1 the price again, level 2 the next useful bill (the largest
## that still fits) pulses once (the money, if it isn't open yet), level 3 it
## pulses until a bill is clicked.

const DENOMINATIONS := [10, 5, 1]
const BILL_COLOR := {10: Color(0.55, 0.72, 0.95), 5: Color(0.96, 0.7, 0.42), 1: Color(0.6, 0.84, 0.52)}

## Who counts (audio/<lang>/<speaker>/...).
var speaker := "jorge"
## Says clips back to back: func(clips: Array, gap: float) -> bool, awaitable.
## Set by the place (so the seller talks or smiles while speaking).
var say: Callable
## Awaited once the amount is exact, after "¡Gracias!".
var on_paid: Callable
## Where the paid bills land (screen).
var bill_spot := Vector2(985, 360)
## Centers of the three piles when the money is opened (screen), and a bill's size.
var pile_centers: Array = [Vector2(500, 548), Vector2(640, 548), Vector2(780, 548)]
var bill_size := Vector2(104, 56)
## The place is busy (talking, an animation): bills and help wait.
var blocked := false

var e4: Episode4Story
var price := 0
var price_line := ""
var active := false
var counting := false

var _total := 0
var _locked := false
var _queue: Array = []
var _layer: CanvasLayer
var _piles: Array = []
var _counter_bills: Array = []
var _pulsing: CanvasItem  # the level 3 cue's target (Fx.pulse_start)


## One bill, drawn in code: its color, a border and the numeral.
class Bill:
	extends Control
	var value := 1
	var color := Color.GREEN

	func _init() -> void:
		set_meta(HoverNames.META_ID, "name_bill")

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, color)
		draw_rect(r.grow(-5), color.lightened(0.25), false, 2.0)
		draw_rect(r, color.darkened(0.45), false, 2.0)
		var font := ThemeDB.fallback_font
		var fs := int(size.y * 0.6)
		var text := "$%d" % value
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2((size.x - w) / 2.0, size.y * 0.72), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			color.darkened(0.6))


## A pile of one kind of bill (a few drawn offset); clicking it hands one over.
class BillPile:
	extends Control
	signal clicked
	var value := 1
	var color := Color.GREEN

	func _init() -> void:
		set_meta(HoverNames.META_ID, "name_bill")

	func _draw() -> void:
		var bw := size.x - 12
		var bh := size.y - 12
		for n in 3:
			var o := Vector2(n * 6, 12 - n * 6)
			var r := Rect2(o, Vector2(bw, bh))
			draw_rect(r, color.darkened(0.08 * (2 - n)))
			draw_rect(r, color.darkened(0.45), false, 2.0)
		var font := ThemeDB.fallback_font
		var fs := int(bh * 0.6)
		var text := "$%d" % value
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(12 + (bw - w) / 2.0, bh * 0.72), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			color.darkened(0.6))

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			clicked.emit()


func _ready() -> void:
	e4 = Episode.story() as Episode4Story
	_layer = CanvasLayer.new()
	_layer.layer = 6
	add_child(_layer)
	for n in DENOMINATIONS.size():
		var v: int = DENOMINATIONS[n]
		var p := BillPile.new()
		p.value = v
		p.color = BILL_COLOR[v]
		p.size = bill_size + Vector2(12, 12)
		p.pivot_offset = p.size / 2.0
		p.position = pile_centers[n] - p.size / 2.0
		p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		p.visible = false
		p.clicked.connect(func(): _on_bill(v))
		_layer.add_child(p)
		_piles.append(p)
	e4.money_tapped.connect(open_piles)


## Something is to be paid: `p` pesos, named by `line` (said by the place).
func start(p: int, line: String) -> void:
	price = p
	price_line = line
	active = true
	_total = 0
	_locked = false


## Nothing to pay any more (the piles close; bills on the counter go).
func stop() -> void:
	active = false
	e4.help.cancel()
	_stop_pulse()
	for p in _piles:
		p.visible = false
	for b in _counter_bills:
		b.queue_free()
	_counter_bills.clear()
	_total = 0


func piles_open() -> bool:
	return not _piles.is_empty() and _piles[0].visible


## The money opens into its three piles, out of the bar.
func open_piles() -> void:
	if not active or _piles.is_empty() or not is_inside_tree() or piles_open():
		return
	var from := e4.money_slot()
	for p in _piles:
		var n := _piles.find(p)
		var dest: Vector2 = pile_centers[n] - p.size / 2.0
		p.position = from - p.size / 2.0
		p.scale = Vector2.ONE * 0.5
		p.visible = true
		var t := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(p, "position", dest, 0.35)
		t.tween_property(p, "scale", Vector2.ONE, 0.35)


func _on_bill(v: int) -> void:
	if _locked or not active or blocked:
		return
	e4.help.cancel()
	_stop_pulse()
	_total += v
	_fly_bill(v)
	if _total > price:
		_locked = true
		_enqueue({"type": "over"})
		return
	_enqueue({"type": "total", "total": _total})
	if _total == price:
		_locked = true
		_enqueue({"type": "done"})


## A bill flies from its pile onto the counter.
func _fly_bill(v: int) -> void:
	var b := Bill.new()
	b.value = v
	b.color = BILL_COLOR[v]
	b.size = bill_size
	b.pivot_offset = bill_size / 2.0
	var pile: Control = _piles[DENOMINATIONS.find(v)]
	b.position = pile.position + Vector2(6, 6)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(b)
	_counter_bills.append(b)
	var n := _counter_bills.size() - 1
	var dest := bill_spot - bill_size / 2.0 + Vector2((n % 4) * 7, -n * 5)
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(b, "position", dest, 0.35)
	t.tween_property(b, "rotation", randf_range(-0.15, 0.15), 0.35)
	t.tween_property(b, "scale", Vector2.ONE * 0.8, 0.35)


# --- the count -------------------------------------------------------------------------

func _say(clips: Array, gap := -1.0) -> bool:
	return await say.call(clips, e4.count_gap_s if gap < 0.0 else gap)


func _enqueue(ev: Dictionary) -> void:
	_queue.append(ev)
	if not counting:
		_run_queue()


func _run_queue() -> void:
	counting = true
	while not _queue.is_empty() and is_inside_tree():
		var ev: Dictionary = _queue.pop_front()
		match ev["type"]:
			"total":
				# Behind the clicks: skip to the latest total.
				if _queue.is_empty() or _queue[0]["type"] != "total":
					await _say(["e4_n%d" % ev["total"]])
			"over":
				await _say([e4.TOO_MUCH_LINE])
				await _return_bills()
				e4.raise_help()
				_locked = false
				await give_help()
			"done":
				await get_tree().create_timer(0.15, false).timeout
				await _say(["r1"])
				await _paid()
	counting = false
	if is_inside_tree() and active and not _locked:
		arm_help()


## Too much: the bills fly back to their piles and the count starts over.
func _return_bills() -> void:
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	for b in _counter_bills:
		var pile: Control = _piles[DENOMINATIONS.find(b.value)]
		t.tween_property(b, "position", pile.position + Vector2(6, 6), 0.45)
		t.tween_property(b, "rotation", 0.0, 0.45)
		t.tween_property(b, "scale", Vector2.ONE, 0.45)
	await t.finished
	for b in _counter_bills:
		b.queue_free()
	_counter_bills.clear()
	_total = 0


## Paid: the piles close, the bills fade while the place does its part.
func _paid() -> void:
	active = false
	for p in _piles:
		p.visible = false
	var bills := _counter_bills.duplicate()
	_counter_bills.clear()
	if not bills.is_empty():
		var t := create_tween().set_parallel()
		for b in bills:
			t.tween_property(b, "modulate:a", 0.0, 0.45)
		t.finished.connect(func():
			for b in bills:
				if is_instance_valid(b):
					b.queue_free())
	_total = 0
	_locked = false
	if on_paid.is_valid():
		await on_paid.call()


# --- help ----------------------------------------------------------------------------------

## Starts the help window (again). Called by the places too (WineErrand,
## the post office) when they hand the payment back to the player.
func arm_help() -> void:
	e4.help.arm(self, _still_stuck, give_help)


func _still_stuck() -> bool:
	return active and not blocked and not counting and not _locked


## The cue for `level` (the ladder's current level if not given). Level 1:
## the price again. Level 2: the next useful bill pulses once (or the money,
## if it isn't open yet). Level 3: it pulses until a bill is clicked.
func give_help(level := -1) -> void:
	if level < 0:
		level = e4.help.level
	if not active or level < 1:
		return
	var target: Control = e4.money_node()
	if piles_open():
		var left := price - _total
		for n in DENOMINATIONS.size():
			if DENOMINATIONS[n] <= left:
				target = _piles[n]
				break
	if level >= 3:
		_start_pulse(target)
	elif level >= 2:
		Fx.pulse_once(target, 0.18)
	blocked = true
	await _say([price_line])
	blocked = false
	arm_help()


func _start_pulse(c: Control) -> void:
	_stop_pulse()
	_pulsing = c
	Fx.pulse_start(c, 0.15, 0.4)


func _stop_pulse() -> void:
	if _pulsing != null:
		Fx.pulse_stop(_pulsing)
		_pulsing = null


## The pulse's tween belongs to its target, which can outlive this node (the
## money in the bar), so it's stopped here when the place closes.
func _exit_tree() -> void:
	_stop_pulse()
