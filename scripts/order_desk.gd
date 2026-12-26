class_name OrderDesk
extends Node2D
## Episode 4 in the clothing store (Episode4Story.place_component makes it
## and hands over the shop; shop.gd adds it). Rebuilds the store from its own art: the bare background
## (clothing_store_background.jpeg, no awning, no big counter), the shirt rack
## on the left, the dress rack on the right, Julia at the small counter in
## the middle with the box on it, and a bulletin board on the wall above her
## for the order papers. The shirt rack's three bars hold one size each (large
## on the top bar at the back, medium in the middle, small on the lower bar);
## the dress rack's two bars hold one dress of each of the 8 colors.
##
## Julia, by where the episode is:
##   - first visit: "¿Me ayudas con este pedido?" (Sí / No). Sí: Ana's paper
##     flies to the display spot, the rack is rebuilt for her order, an empty
##     box is on the counter and Julia says the order.
##   - packing: click shirts and dresses. One the order still needs flies into
##     the box; anything else shakes, "Uy, no.", and the help goes up. Full:
##     "¡Perfecto!" and the box closes. The first box: "¿Puedes llevar la caja
##     a la oficina de correos?" (Sí / No), then "Toma el dinero." Later
##     boxes go straight into the inventory bar.
##   - back after the first mailing: "¡Gracias!", "Tengo cuatro pedidos más.",
##     and four papers appear on the board. Click one to start it.
##   - the last of the four boxes into the bar: "Tengo que salir ahora.
##     ¡Adiós!" and she goes out (the twist).
##   - Julia away, everything mailed: her note on the board flies out to the
##     middle of the screen and reads itself in her voice ("Estoy en la
##     panadería. Por favor, ven a verme allí."). Tap it to hear it again.
##   - the episode over: CONTINUE or RESTART (Episode.end_episode).
## Click Julia (or the display paper's speaker) to hear the order again.
## Help, after a wrong item or response_window_s with no click: level 1 the
## part of the order still to pack, level 2 those items hop, level 3 they pulse.

var shop: Node2D
@onready var e4: Episode4Story = Episode.story() as Episode4Story

## The store's art (Episode 4 only; Episodes 1-3 keep clothing_interior.png).
const BACKGROUND_ART := preload("res://art/Buildings/clothing_store_background.jpeg")
const SHIRT_RACK_ART := preload("res://art/Buildings/clothing_shirt_rack.png")
const DRESS_RACK_ART := preload("res://art/Buildings/clothing_dress_rack.png")
const COUNTER_ART := preload("res://art/Buildings/counter_small.png")
## Each bar's two ends, center of the rod (art pixels in the rack's image),
## back bar first. Measured from the art: re-measure if it's redrawn.
const SHIRT_BARS := [
	[Vector2(105, 167), Vector2(806, 91)],
	[Vector2(136, 442), Vector2(860, 366)],
	[Vector2(176, 740), Vector2(915, 662)],
]
const DRESS_BARS := [
	[Vector2(203, 101), Vector2(905, 153)],
	[Vector2(138, 453), Vector2(870, 508)],
]

## Where the background's wall meets its floor (design px), and the bleed
## colors past its sides (sampled from its edges).
@export var floor_y := 616.0
@export var wall_color := Color8(178, 184, 200)
@export var floor_color := Color8(165, 146, 134)
## Both racks' scale (same for both, so they read as the same furniture)
## and the floor line their feet stand on.
@export var rack_scale := 0.42
@export var rack_feet_y := 690.0
## The shirt rack's left edge and the dress rack's right edge (design px).
@export var shirt_rack_left := 0.0
@export var dress_rack_right := 1280.0
## Which shirt size hangs on each bar, back (top) bar first.
@export var bar_sizes: PackedStringArray = PackedStringArray(["l", "m", "s"])
## Shirts per bar (Ep4.rack_per_size builds that many of each size).
@export var shirts_per_bar := 4
## A large shirt's height (medium and small are Clothes.SIZE_SCALE of it).
## About one bar's spacing, so a row doesn't hang over the next bar.
@export var shirt_height := 110.0
## Dresses per bar, and their height.
@export var dresses_per_bar := 4
@export var dress_height := 140.0
## How far below the rod's center a hanging item's top sits.
@export var hang_drop := 3.0
## Julia's spot (bottom center; the counter hides her from the waist down).
@export var julia_position := Vector2(600, 616)
## The small counter: bottom center and width.
@export var counter_bottom := Vector2(640, 680)
@export var counter_width := 260.0
## Where the box sits on the counter (its bottom center).
@export var box_position := Vector2(650, 487)
## The box's scale on the counter.
@export var box_scale := 0.85
## The bulletin board's rect and the papers' scale on it.
@export var board_rect := Rect2(557, 30, 166, 146)
@export var board_paper_scale := 0.22

var _busy := true
## The shirts on the rack now (keys, as _show_rack laid them out).
var _rack_keys: Array = []
## Julia is reading the order (the rack still takes clicks).
var _reading := false
var _read_id := 0
var _shirts: Node2D
var _dresses: Node2D
var _shirt_rack: Sprite2D
var _dress_rack: Sprite2D
var _parcel: Parcel
var _board: Node2D
var _board_papers := {}  # order index -> OrderPaper
var _dialog: Dialog
var _pulses: Array = []  # the items pulsing (help level 3)


func _ready() -> void:
	_rearrange()
	_build_board()
	_dialog = Dialog.new()
	add_child(_dialog)
	e4.card_pressed.connect(_on_paper_speaker)
	e4.list_item_pressed.connect(_on_item_speaker)
	e4.note_tapped.connect(_on_note)
	if e4.julia_away:
		_owner().visible = false
		_show_rack(e4.idle_rack())
		await _away()
		return
	if e4.active >= 0:
		_show_rack(e4.rack_for(e4.active))
		_show_parcel(e4.active)
		e4.show_order_hud(e4.active)
	else:
		_show_rack(e4.idle_rack())
	await get_tree().create_timer(0.5, false).timeout
	shop._hop(_owner())
	await shop._say("g1")
	await _after_hello()


func _owner() -> StandingNpc:
	return shop.get_node(shop.owner_path)


# --- Julia away (the twist) ----------------------------------------------------------

var _note_pin: Control


## Julia's gone: the shop is quiet until everything's mailed; then her note
## flies off the board and reads itself. After the end: CONTINUE or RESTART.
func _away() -> void:
	_busy = false
	if e4.finished:
		await Episode.end_episode(_dialog)
		return
	if not e4.note_waiting():
		Episode.pulse_map_button(true)
		return
	_busy = true
	await get_tree().create_timer(0.7, false).timeout
	var from := Rect2()
	if _note_pin:
		var xf := _note_pin.get_global_transform()
		from = Rect2(xf.origin, e4.note_rect.size * xf.get_scale().x)
		_note_pin.visible = false
	# Read as soon as it leaves the board, so leaving mid-note still finds
	# Julia at the bakery.
	e4.read_note()
	await e4.show_note(from)
	await get_tree().create_timer(0.3, false).timeout
	await _read_note()
	_busy = false
	Episode.pulse_map_button(true)


func _read_note() -> void:
	await Episode.play_line(e4.NOTE_LINE, "dress_owner")


func _on_note() -> void:
	if _busy or not is_inside_tree() or not e4.julia_away:
		return
	_busy = true
	await _read_note()
	_busy = false


## Julia goes out: a step to the right and she fades.
func _julia_exit() -> void:
	var j := _owner()
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_property(j, "position:x", j.position.x + 160.0, 0.9)
	await j.fade_out(0.9)


# --- the store, rearranged ---------------------------------------------------------

func _rearrange() -> void:
	if shop.has_node("Front"):
		shop.get_node("Front").visible = false
	var bg: Node = shop.get_node("Background")
	var interior: Sprite2D = bg.get_node("Interior")
	interior.texture = BACKGROUND_ART
	interior.scale = Vector2.ONE * (720.0 / BACKGROUND_ART.get_height())
	interior.position = Vector2((1280.0 - BACKGROUND_ART.get_width() * interior.scale.x) / 2.0, 0)
	var wall: ColorRect = bg.get_node("Wall")
	wall.color = wall_color
	var fl: ColorRect = bg.get_node("Floor")
	fl.color = floor_color
	fl.offset_top = floor_y
	_owner().position = julia_position
	# The racks (behind what hangs on them).
	_shirt_rack = _rack_sprite(SHIRT_RACK_ART, shirt_rack_left)
	_dress_rack = _rack_sprite(DRESS_RACK_ART, dress_rack_right - DRESS_RACK_ART.get_width() * rack_scale)
	_shirts = Node2D.new()
	_shirts.z_index = Layers.ITEMS
	add_child(_shirts)
	# The small counter in front of Julia.
	var counter := Sprite2D.new()
	counter.texture = COUNTER_ART
	counter.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	counter.centered = false
	var s := counter_width / COUNTER_ART.get_width()
	counter.scale = Vector2.ONE * s
	counter.position = counter_bottom - Vector2(counter_width / 2.0, COUNTER_ART.get_height() * s)
	counter.z_index = Layers.COUNTER
	add_child(counter)
	# One dress of each color on the dress rack, in a new order each visit.
	for old in shop.get_node("Items").get_children():
		old.free()
	_dresses = shop.get_node("Items")
	var colors: Array = OrderPhrases.COLORS.duplicate()
	colors.shuffle()
	var spots := _bar_spots(_dress_rack, DRESS_BARS, dresses_per_bar, false)
	for n in mini(spots.size(), colors.size()):
		var d := Clothes.make_sprite(Clothes.key("dress", colors[n]), dress_height)
		d.position = spots[n]
		_dresses.add_child(d)


## A rack sprite, top left at (x, its top), feet on rack_feet_y.
func _rack_sprite(tex: Texture2D, x: float) -> Sprite2D:
	var r := Sprite2D.new()
	r.texture = tex
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.centered = false
	r.scale = Vector2.ONE * rack_scale
	r.position = Vector2(x, rack_feet_y - tex.get_height() * rack_scale)
	r.z_index = Layers.WALL
	add_child(r)
	return r


## Where the items hang on a rack's bars (design px, in this node), `per_bar`
## evenly along each bar, back bar first. In drawing order: within a bar the
## nearer end comes last, so its items overlap the farther ones (the shirt
## rack's bars rise to the right, so its left end is nearer; the dress rack's
## fall to the right). `nearer_left` says which.
func _bar_spots(rack: Sprite2D, bars: Array, per_bar: int, nearer_left: bool) -> Array:
	var out: Array = []
	for bar in bars:
		var row: Array = []
		for n in per_bar:
			var f := (n + 0.5) / per_bar
			var art: Vector2 = bar[0].lerp(bar[1], f)
			row.append(rack.position + art * rack_scale + Vector2(0, hang_drop))
		if nearer_left:
			row.reverse()
		out.append_array(row)
	return out


## Hangs a rack of shirts (keys): each size on its own bar (bar_sizes), in
## the order given within it.
func _show_rack(keys: Array) -> void:
	_rack_keys = keys.duplicate()
	for old in _shirts.get_children():
		old.free()
	for b in mini(bar_sizes.size(), SHIRT_BARS.size()):
		var row := keys.filter(func(k): return Clothes.parse(k)["size"] == bar_sizes[b])
		var spots := _bar_spots(_shirt_rack, [SHIRT_BARS[b]], shirts_per_bar, true)
		for n in mini(row.size(), spots.size()):
			var s := Clothes.make_sprite(row[n], shirt_height)
			s.position = spots[n]
			_shirts.add_child(s)


func _build_board() -> void:
	_board = Node2D.new()
	_board.z_index = Layers.WALL
	_board.draw.connect(func():
		_board.draw_rect(board_rect.grow(6), Color(0.5, 0.33, 0.18))
		_board.draw_rect(board_rect, Color(0.8, 0.62, 0.4))
		_board.draw_rect(board_rect.grow(6), Color(0.28, 0.18, 0.08), false, 2.0))
	add_child(_board)
	if not e4.julia_asked:
		_pin_paper(0, 0, false)
	for i in e4.board_orders():
		_pin_paper(i, i - 1, false)
	if e4.note_waiting():
		# Julia's note, pinned in the middle of the board.
		_note_pin = Episode4Story.NoteCard.new()
		_note_pin.text = Phrases.text(Episode.language, e4.NOTE_LINE).replace(". ", ".\n")
		_note_pin.size = e4.note_rect.size
		_note_pin.font_size = e4.note_font_size
		_note_pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sc := (board_rect.size.x - 24.0) / e4.note_rect.size.x
		_note_pin.scale = Vector2.ONE * sc
		_note_pin.position = board_rect.get_center() - e4.note_rect.size * sc / 2.0
		_note_pin.rotation_degrees = -3.0
		_board.add_child(_note_pin)


## Pins order i's paper in board spot k (2 x 2).
func _pin_paper(i: int, k: int, pop: bool) -> void:
	var p := OrderPaper.new()
	p.customer = e4.customer(i)
	p.show_speaker = false
	p.pinned = true
	p.scale = Vector2.ONE * board_paper_scale
	var w := OrderPaper.BASE_SIZE * board_paper_scale
	var gap := (board_rect.size - w * 2.0) / 3.0
	p.position = board_rect.position + gap + Vector2((k % 2) * (w.x + gap.x), (k / 2) * (w.y + gap.y))
	p.rotation_degrees = [-2.0, 1.5, 2.0, -1.5][k % 4]
	p.pressed.connect(func(): _on_board_paper(i))
	_board.add_child(p)
	_board_papers[i] = p
	if pop:
		p.scale = Vector2.ONE * 0.01
		create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
			.tween_property(p, "scale", Vector2.ONE * board_paper_scale, 0.35)


## A board paper's screen rect (for flying it to the display spot).
func _paper_screen_rect(p: Control) -> Rect2:
	var xf := p.get_global_transform()
	return Rect2(xf.origin, OrderPaper.BASE_SIZE * xf.get_scale().x)


func _show_parcel(i: int) -> void:
	if _parcel:
		_parcel.queue_free()
	_parcel = Parcel.new()
	_parcel.customer = e4.customer(i)
	_parcel.position = box_position
	_parcel.scale = Vector2.ONE * box_scale
	_parcel.z_index = Layers.ITEMS
	add_child(_parcel)
	for k in e4.packed_keys(i):
		_parcel.add_item(k)
	if e4.order_complete(i):
		_parcel.close()


# --- Julia ---------------------------------------------------------------------------

func _after_hello() -> void:
	if e4.finished:
		_busy = false
		await Episode.end_episode(_dialog)
		return
	if not e4.julia_asked:
		await _ask_help()
		return
	if e4.active >= 0:
		if e4.order_complete(e4.active):
			_busy = false
			await _box_done(e4.active)
			return
		await get_tree().create_timer(0.3, false).timeout
		await _read_then_arm(false)
		return
	if e4.all_packed():
		await get_tree().create_timer(0.3, false).timeout
		await _mail_all_and_leave()
		return
	if e4.status(0) == "mailed" and not e4.board_posted:
		await get_tree().create_timer(0.3, false).timeout
		await shop._say("r1")
		await get_tree().create_timer(0.2, false).timeout
		shop._hop(_owner())
		await shop._say(e4.MORE_LINE)
		e4.post_board()
		for i in e4.board_orders():
			_pin_paper(i, i - 1, true)
			await get_tree().create_timer(0.15, false).timeout
		_busy = false
		return
	_busy = false
	if not e4.boxes_in_bar().is_empty():
		Episode.pulse_map_button(true)


## "¿Me ayudas con este pedido?" and Sí / No.
func _ask_help() -> void:
	_busy = true
	await get_tree().create_timer(0.3, false).timeout
	await shop._say(e4.ASK_LINE)
	if not await _dialog.ask_yes_no():
		await shop._say("s11")
		_busy = false
		return
	e4.ask_accepted()
	await _start_order(0)


## Order i begins: its card flies down to the inventory bar and its list
## comes up top right, the rack is rebuilt for it, an empty box is on the
## counter, and Julia reads the order as a list.
func _start_order(i: int) -> void:
	_busy = true
	var from := Rect2()
	if _board_papers.has(i):
		from = _paper_screen_rect(_board_papers[i])
		_board_papers[i].queue_free()
		_board_papers.erase(i)
	e4.start_order(i)
	_show_rack(e4.rack_for(i, _rack_keys))
	Episode.checkpoint("clothing", shop.scene_file_path)  # each order is a scene: coming back in reads it
	_show_parcel(i)
	_parcel.scale = Vector2.ONE * 0.2
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
		.tween_property(_parcel, "scale", Vector2.ONE * box_scale, 0.35)
	await e4.show_order_hud(i, from)
	await get_tree().create_timer(0.3, false).timeout
	await _read_then_arm(false)


## Julia says the order (or what's left of it), happy while speaking.
## The rack stays clickable while she reads (_busy is off; _reading is on).
func _read_order(remaining_only: bool) -> void:
	if e4.active < 0:
		return
	_read_id += 1
	var id := _read_id
	_reading = true
	shop._set_face("happy")
	var talk: int = shop._talk()
	await e4.play_order(e4.active, remaining_only)
	if id == _read_id:
		_reading = false
		if is_inside_tree():
			shop._end_talk(talk)


## Reads the order with the rack clickable, then starts the help timer (unless
## something else took over meanwhile: a wrong pick, the box filling).
func _read_then_arm(remaining_only: bool) -> void:
	_busy = false
	await _read_order(remaining_only)
	if is_inside_tree() and not _busy and not _reading and e4.active >= 0 and not e4.order_complete(e4.active):
		_arm_help()


func _on_paper_speaker() -> void:
	if _busy or _reading or e4.active < 0 or not is_inside_tree():
		return
	await _read_then_arm(false)


## A speaker on the list: just that item.
func _on_item_speaker(n: int) -> void:
	if e4.active < 0 or e4.order_complete(e4.active) or not is_inside_tree():
		return
	e4.help.cancel()
	await e4.play_item(e4.active, n)
	if is_inside_tree() and not _busy and not _reading:
		_arm_help()


func _on_board_paper(i: int) -> void:
	if _busy or e4.active >= 0 or e4.status(i) != "waiting" or not e4.board_posted:
		return
	await _start_order(i)


# --- packing --------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if _busy or e4.julia_away:
		return
	if shop._owner_at(event.position):
		get_viewport().set_input_as_handled()
		if _reading:
			return
		if e4.active >= 0 and not e4.order_complete(e4.active):
			await _read_then_arm(false)
		elif not e4.julia_asked:
			await _ask_help()
		elif e4.active >= 0:
			await _box_done(e4.active)
		elif e4.all_packed():
			await _mail_all_and_leave()
		return
	if e4.active < 0 or e4.order_complete(e4.active):
		return
	var item := _item_at(event.position)
	if item:
		get_viewport().set_input_as_handled()
		_pick(item)


## The shirt or dress under a screen point (opaque pixels only), or null.
func _item_at(pos: Vector2) -> Sprite2D:
	for group in [_shirts, _dresses]:
		var items: Array = group.get_children()
		items.reverse()
		for it in items:
			if not (it is Sprite2D and it.visible):
				continue
			var local: Vector2 = it.get_global_transform().affine_inverse() * pos
			if it.get_rect().has_point(local) and it.is_pixel_opaque(local):
				return it
	return null


func _pick(item: Sprite2D) -> void:
	var i := e4.active
	var k: String = item.get_meta("item_key")
	if e4.needed(i, k) <= 0:
		Fx.shake(item, 0.12)
		_busy = true
		await shop._say("r3", "neutral")
		e4.raise_help()
		_busy = false
		await _give_help()
		return
	_stop_pulses()
	var n := e4.packed_keys(i).size()
	e4.pack(i, k)  # it counts from here, even if you leave mid-flight
	var done := e4.order_complete(i)
	if done:
		_busy = true
	# A copy flies into the box; the rack's one stays (it's replaced at once).
	var fly := Clothes.make_sprite(k, shirt_height if k.begins_with("shirt") else dress_height)
	fly.z_index = Layers.ITEMS + 1
	add_child(fly)
	fly.global_position = item.global_position
	var dest := _parcel.to_global(_parcel.slot(n))
	var end_scale := fly.scale * box_scale * (_parcel.item_height / (shirt_height if k.begins_with("shirt") else dress_height))
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(fly, "global_position", dest, 0.45)
	t.tween_property(fly, "scale", end_scale, 0.45)
	await t.finished
	fly.queue_free()
	if is_instance_valid(_parcel):
		_parcel.add_item(k)
	if done:
		await _box_done(i)
	else:
		_arm_help()


## The box is full: "¡Perfecto!", it closes, and (the first one) Julia asks
## you to mail it and hands over the money; later ones go to the bar.
func _box_done(i: int) -> void:
	_busy = true
	e4.help.cancel()
	_stop_pulses()
	if not _parcel.closed:
		await get_tree().create_timer(0.2, false).timeout
		shop._hop(_owner())
		await shop._say("r2")
		_parcel.close()
		await get_tree().create_timer(0.4, false).timeout
	if i == 0 and not e4.mail_agreed:
		await shop._say(e4.MAIL_LINE)
		if not await _dialog.ask_yes_no():
			await shop._say("s11")
			_busy = false  # click Julia to be asked again
			return
		e4.agree_to_mail()
		e4.give_money(true)  # counts now, even if you leave before it flies over
		await _send_to_bar(i)
		await get_tree().create_timer(0.2, false).timeout
		var from := _owner().global_position + Vector2(0, -220)
		e4.fly_money_in(from)
		await shop._say(e4.MONEY_LINE)
		Episode.pulse_map_button(true)
		_busy = false
		return
	await _send_to_bar(i)
	# The rack stays as it is; the next order changes only what it needs.
	if e4.all_packed() and not e4.julia_away:
		# The last box is packed: Julia asks you to mail them, then goes out.
		await get_tree().create_timer(0.4, false).timeout
		Episode.checkpoint("clothing", shop.scene_file_path)
		await _mail_all_and_leave()
		return
	_busy = false
	if e4.board_orders().is_empty():
		Episode.pulse_map_button(true)


## Every box packed: "¿Puedes llevar las cajas a la oficina de correos?"
## ("la caja" if only one is left in the bar) and Sí / No. Sí: "Tengo que
## salir ahora. ¡Adiós!" and she steps out (the twist). No: "Está bien.";
## click her, or come back, to be asked again.
func _mail_all_and_leave() -> void:
	_busy = true
	await shop._say(e4.mail_line())
	if not await _dialog.ask_yes_no():
		await shop._say("s11")
		_busy = false
		return
	e4.julia_leaves()
	await get_tree().create_timer(0.4, false).timeout
	await shop._say(e4.LEAVE_LINE)
	await _julia_exit()
	_busy = false
	Episode.pulse_map_button(true)


func _send_to_bar(i: int) -> void:
	var from := _parcel.global_position + Vector2(0, -50)
	e4.finish_packing(i)
	e4.hide_order_hud()
	_parcel.visible = false
	await e4.fly_box_in(i, from)


# --- help -------------------------------------------------------------------------------

func _arm_help() -> void:
	e4.help.arm(self, _still_stuck, _give_help)


func _still_stuck() -> bool:
	return not _busy and not _reading and e4.active >= 0 and not e4.order_complete(e4.active)


## The cue for `level` (the ladder's current level if not given): level 1 the
## rest of the order, level 2 those items hop as well, level 3 they pulse
## (until one is picked).
func _give_help(level := -1) -> void:
	if level < 0:
		level = e4.help.level
	if e4.active < 0 or level < 1:
		return
	_busy = true
	var want := e4.needed_keys(e4.active)
	var targets: Array = []
	for group in [_shirts, _dresses]:
		for it in group.get_children():
			if it.get_meta("item_key", "") in want:
				targets.append(it)
	if level >= 2:
		for it in targets:
			Fx.hop(it, 14.0)
	if level >= 3:
		_stop_pulses()
		for it in targets:
			Fx.pulse_start(it, 0.15, 0.4)
			_pulses.append(it)
	await _read_then_arm(true)


func _stop_pulses() -> void:
	for it in _pulses:
		Fx.pulse_stop(it)
	_pulses.clear()


func _exit_tree() -> void:
	e4.land_money()
	e4.hide_paper()
	e4.hide_order_hud()
	e4.hide_note()
