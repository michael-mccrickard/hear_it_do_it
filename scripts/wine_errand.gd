class_name WineErrand
extends Node2D
## Episode 4's twist in the bakery and the beverage store
## (Episode4Story.place_component makes it; shop.gd adds it).
##
## Bakery, once you've read Julia's note: Julia and Gabriel stand together
## behind the counter, facing each other, both happy. The first time: both
## "¡Hola!", Julia "¡Qué bueno verte!" and "Somos amigos.", Gabriel "Buenos
## amigos. Muy buenos amigos." (little red hearts float up over both their
## heads through those two lines), then Julia "¿Puedes comprar una botella de
## vino tinto?" (Sí / No; No: "Está bien.", click her to be asked again).
## Click Julia later to hear the request again. Tap the bottle in the bar to
## hand it over: red, it goes on the counter, "¡Muchas gracias!" from both,
## Gabriel "Vamos a abrir un café.", and the episode ends (CONTINUE or RESTART); white,
## Julia "Uy, no." and the request again, and the bottle goes back.
## Before the note (or after the end) the bakery is as usual: "¡Hola!".
##
## Beverage store, once the wine's been asked for: click a bottle, Carlos asks
## "¿Quieres comprar el vino tinto?" (or blanco), Sí / No. Sí: he names the
## price ("Quince pesos, por favor.", Ep4.wine_price, drawn from
## Ep4.WINE_PRICE) and you pay with the bills, Carlos counting
## (payment.gd). Paid: "¡Gracias!" and the bottle flies into the bar. Click
## Carlos for the price again. Otherwise just "¡Hola!".


var shop: Node2D
@onready var e4: Episode4Story = Episode.story() as Episode4Story

## Bakery: Julia beside Gabriel (bottom center, design px) and her height,
## Gabriel's spot while she's there, and whether each sprite is flipped so
## they face each other.
@export var julia_position := Vector2(390, 595)
@export var julia_height := 400.0
@export var gabriel_position := Vector2(225, 586)
@export var julia_flip := true
@export var gabriel_flip := false
## Bakery: where the wine stands on the counter (bottom center) and its height.
@export var wine_counter_position := Vector2(70, 470)
@export var wine_counter_height := 146.7  # 110 + a third
## Beverage store: where the paid bills land (design px, on the counter) and
## the piles' centers (screen).
@export var bill_spot := Vector2(250, 440)
@export var pile_centers: Array[Vector2] = [Vector2(500, 548), Vector2(640, 548), Vector2(780, 548)]
## Bakery hearts (during "Somos amigos." / "Muy buenos amigos."): width of a
## heart (design px), its color, how often a new one appears (s), how high
## each floats above the heads (px), how long it lives (s), and how far above
## the top of each sprite they start (px).
@export var heart_size := 30.0
@export var heart_color := Color(0.92, 0.12, 0.22)
@export var heart_every := 0.22
@export var heart_rise := 90.0
@export var heart_life := 1.5
@export var heart_above_head := 10.0

var _dialog: Dialog
var _busy := true:
	set(v):
		_busy = v
		if _pay:
			_pay.blocked = v
var _julia: StandingNpc
var _pay: Payment
var _bottle: Sprite2D  # the bottle being bought
var _lovers := false
var _hearts_on := false


func _ready() -> void:
	shop._stock_shelves()
	_dialog = Dialog.new()
	add_child(_dialog)
	if shop.shop_id == "bakery":
		await _bakery()
	else:
		await _beverage()


## The shop's owner (a StandingNpc).
func _owner() -> StandingNpc:
	return shop.get_node(shop.owner_path)


## Julia says a line (happy throughout, as they both are here).
func _julia_say(line: String) -> void:
	if _julia:
		_julia.set_talking(true)
	await Episode.play_line(line, "dress_owner")
	if _julia:
		_julia.set_talking(false)


# --- the bakery ---------------------------------------------------------------------------

func _bakery() -> void:
	_lovers = e4.note_read
	if not _lovers:
		await get_tree().create_timer(0.5, false).timeout
		shop._hop(_owner())
		await shop._say("g1")
		_busy = false
		return
	_show_lovers()
	e4.wine_tapped.connect(_on_wine_tapped)
	await get_tree().create_timer(0.5, false).timeout
	if e4.finished:
		_busy = false
		await Episode.end_episode(_dialog)
		return
	shop._hop(_julia)
	await _julia_say("g1")
	shop._hop(_owner())
	await shop._say("g1")
	if not e4.wine_asked:
		await get_tree().create_timer(0.3, false).timeout
		await _julia_say(e4.GLAD_LINE)
		await get_tree().create_timer(0.3, false).timeout
		_start_hearts()
		await _julia_say(e4.FRIENDS_LINE)
		await get_tree().create_timer(0.2, false).timeout
		shop._hop(_owner())
		await shop._say(e4.GOOD_FRIENDS_LINE)
		_hearts_on = false
		await get_tree().create_timer(0.4, false).timeout
		await _ask_wine()
		return
	_busy = false
	if e4.wine_carried != "":
		Fx.pulse_once(e4.wine_node(), 0.15)
	else:
		Episode.pulse_map_button(true)


## Julia and Gabriel together behind the counter, facing each other, happy.
func _show_lovers() -> void:
	shop._resting_face = "happy"
	shop._set_face("happy")
	var g: StandingNpc = _owner()
	g.position = gabriel_position
	g.flip_h = gabriel_flip
	_julia = StandingNpc.new()
	_julia.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_julia.speaker = "dress_owner"
	_julia.height = julia_height
	_julia.position = julia_position
	_julia.flip_h = julia_flip
	_julia.z_index = Layers.VENDOR
	shop.add_child(_julia)
	_julia.set_pose("happy")


## Little red hearts float up over Julia's and Gabriel's heads, one every
## heart_every s, taking turns, until _hearts_on goes false.
func _start_hearts() -> void:
	_hearts_on = true
	var i := 0
	while _hearts_on and is_inside_tree():
		_spawn_heart(_julia if i % 2 == 0 else _owner())
		i += 1
		await get_tree().create_timer(heart_every, false).timeout


## One heart over `who`'s head: pops in, drifts up with a little sway, fades.
func _spawn_heart(who: StandingNpc) -> void:
	if who == null or not is_instance_valid(who):
		return
	var r: Rect2 = who.get_global_transform() * who.get_rect()
	var head := shop.to_local(Vector2(r.get_center().x, r.position.y))
	var h := Polygon2D.new()
	h.polygon = _heart_points()
	h.color = heart_color
	h.z_index = Layers.FRONT
	h.position = head + Vector2(randf_range(-0.25, 0.25) * r.size.x / shop.global_scale.x, -heart_above_head)
	h.rotation = randf_range(-0.3, 0.3)
	var size := heart_size * randf_range(0.7, 1.15) / 32.0  # the outline is ~32 px wide
	h.scale = Vector2.ZERO
	shop.add_child(h)
	var t := h.create_tween().set_parallel()
	t.tween_property(h, "scale", Vector2.ONE * size, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(h, "position:y", h.position.y - heart_rise * randf_range(0.8, 1.2), heart_life).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var sway := randf_range(10.0, 22.0) * (1.0 if randf() < 0.5 else -1.0)
	t.tween_property(h, "position:x", h.position.x + sway, heart_life).set_trans(Tween.TRANS_SINE)
	t.tween_property(h, "modulate:a", 0.0, heart_life * 0.4).set_delay(heart_life * 0.6)
	t.chain().tween_callback(h.queue_free)


## A heart outline, about 32 px wide, centered on (0, 0).
static func _heart_points() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 40:
		var a := TAU * k / 40.0
		var x := 16.0 * pow(sin(a), 3)
		var y := 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)
		pts.append(Vector2(x, -y - 2.0))
	return pts


## "¿Puedes comprar una botella de vino tinto?" and Sí / No.
func _ask_wine() -> void:
	_busy = true
	_face_julia(not julia_flip)  # turns from Gabriel to ask you
	await _julia_say(e4.WINE_LINE)
	var yes: bool = await _dialog.ask_yes_no()
	_face_julia(julia_flip)  # back to Gabriel once you answer
	if yes:
		e4.ask_wine()
		Episode.pulse_map_button(true)
	else:
		await _julia_say("s11")
	_busy = false


func _face_julia(flip: bool) -> void:
	if _julia != null and is_instance_valid(_julia):
		_julia.flip_h = flip


func _julia_at(pos: Vector2) -> bool:
	if _julia == null or not _julia.visible:
		return false
	return _julia.hit(get_viewport().get_canvas_transform().affine_inverse() * pos)


## The bottle from the bar onto the counter: red, the end; white, back it goes.
func _on_wine_tapped() -> void:
	if _busy or not _lovers or e4.wine_carried == "" or e4.finished or not is_inside_tree():
		return
	_busy = true
	var kind := e4.wine_carried
	var tex := Episode.item_texture(kind)
	var b := Sprite2D.new()
	b.texture = tex
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.offset = Vector2(0, -tex.get_height() / 2.0)
	var counter_scale := wine_counter_height / tex.get_height()
	shop.add_child(b)
	Episode.lift_to_top(b, shop)
	b.global_position = e4.wine_slot() + Vector2(0, e4.wine_bar_height / 2.0)
	b.scale = Vector2.ONE * (e4.wine_bar_height / tex.get_height())
	var node := e4.wine_node()
	node.visible = false
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(b, "global_position", shop.to_global(wine_counter_position), 0.5)
	t.tween_property(b, "scale", Vector2.ONE * counter_scale * Episode.WORLD_SCALE, 0.5)
	await t.finished
	Episode.set_down(b, shop, Layers.ITEMS)
	if kind == "wine_red":
		e4.finish()
		await get_tree().create_timer(0.3, false).timeout
		shop._hop(_julia)
		await _julia_say(e4.THANKS_LOTS_LINE)
		shop._hop(_owner())
		await shop._say(e4.THANKS_LOTS_LINE)
		await get_tree().create_timer(0.4, false).timeout
		await shop._say(e4.CAFE_LINE)
		shop._hop(_julia)
		shop._hop(_owner())
		await get_tree().create_timer(0.6, false).timeout
		_busy = false
		await Episode.end_episode(_dialog)
		return
	# White: not what she asked for. It goes back to Carlos's.
	shop._shake(_julia)
	await _julia_say("r3")
	await get_tree().create_timer(0.2, false).timeout
	await _julia_say(e4.WINE_LINE)
	var back := create_tween().set_parallel()
	back.tween_property(b, "position:y", b.position.y - 30.0, 0.4)
	back.tween_property(b, "modulate:a", 0.0, 0.4)
	await back.finished
	b.queue_free()
	e4.return_wine()
	e4.raise_help()
	Episode.pulse_map_button(true)
	_busy = false


# --- the beverage store ----------------------------------------------------------------------

func _beverage() -> void:
	_pay = Payment.new()
	_pay.speaker = "wine_seller"
	_pay.say = _carlos_say
	_pay.on_paid = _wine_paid
	_pay.pile_centers = pile_centers
	_pay.blocked = true
	add_child(_pay)
	_pay.bill_spot = shop.to_global(bill_spot)
	await get_tree().create_timer(0.5, false).timeout
	shop._hop(_owner())
	await shop._say("g1")
	_busy = false


func _buying() -> bool:
	return e4.wine_asked and e4.wine_carried == "" and not e4.finished


## Carlos says clips back to back (his count), happy while he does.
func _carlos_say(clips: Array, gap := 0.0) -> bool:
	shop._set_face("happy")
	var talk: int = shop._talk()
	var ok := await e4.play_seq(clips, "wine_seller", gap if gap > 0.0 else e4.count_gap_s)
	shop._end_talk(talk)
	return ok


func _offer(item: Sprite2D) -> void:
	_busy = true
	var kind: String = item.get_meta("item_id", "")
	shop._lift(item, true)
	await shop._say(e4.WINE_ASK.get(kind, "s7"))
	if not await _dialog.ask_yes_no():
		await shop._say("s11")
		shop._lift(item, false)
		_busy = false
		return
	_bottle = item
	_pay.start(e4.wine_price, e4.wine_price_line())
	await _carlos_say([e4.wine_price_line()])
	_busy = false
	Fx.pulse_once(e4.money_node(), 0.15)
	_pay.arm_help()


## Paid: the bottle flies into the bar.
func _wine_paid() -> void:
	var item := _bottle
	_bottle = null
	if item == null:
		return
	e4.buy_wine(item.get_meta("item_id", "wine_red"))
	var from: Vector2 = item.get_global_transform() * Vector2.ZERO
	var h: float = item.texture.get_height() * item.get_global_transform().get_scale().y
	item.visible = false
	await e4.fly_wine_in(from, h)
	Episode.pulse_map_button(true)


# --- clicks ----------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if _busy:
		return
	if shop.shop_id == "bakery":
		if _lovers and not e4.finished and _julia_at(event.position):
			get_viewport().set_input_as_handled()
			if not e4.wine_asked:
				await _ask_wine()
			elif e4.wine_carried == "":
				_busy = true
				await _julia_say(e4.WINE_LINE)
				_busy = false
		return
	if not _buying():
		return
	if _pay.active:
		if shop._owner_at(event.position) and not _pay.counting:
			get_viewport().set_input_as_handled()
			_busy = true
			await _carlos_say([e4.wine_price_line()])
			_busy = false
			_pay.arm_help()
		return
	var item: Sprite2D = shop._item_at(event.position)
	if item:
		get_viewport().set_input_as_handled()
		await _offer(item)
