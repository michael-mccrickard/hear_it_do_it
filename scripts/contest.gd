extends Node2D
## Episode 3's cake contest: the Contest node in park.tscn (it does nothing
## in other episodes). Positions are in the park's 1280x720 design pixels;
## the exports below are on that node in the Inspector.
##
## The table runs across the grass, the three bakers standing behind it
## (Episode3Story.BAKERS), Rosa at the right end with Canela at her feet.
## Each medal has its own four cakes on the table (Ep3.medals[i]["table"], drawn at each reset): once
## a medal is pinned they slide off to the left and the next four slide in
## from the right. The gold medal's cakes stay for the twist and the end.
##
## Judging: for each medal (bronze, silver, gold) Rosa says the place
## ("Tercer lugar."), the medal flies into the inventory bar, then the
## winner's three clues ("El pastel es de fresa. Es pequeño. Tiene
## limones.") and "¿Cuál pastel es?". Click a cake to pin the medal on it.
##   Right: the medal flies onto the cake, Rosa's "¡Qué pastel tan ...!", the
##          baker's "¡Gracias!" (Gabriel, third, looks crushed first).
##   Wrong: the medal shakes and flies back; "No, ese no." and the first clue
##          that cake fails. Help level +1.
## No click for response_window_s also raises the help level (level 1: the
## description again; level 2: cakes failing the clue just heard fade back;
## level 3: the right cake pulses). Tap the medal or Rosa to hear it again.
##
## The twist, after the gold medal: Canela runs off with the gold cake.
## Julia: "¡Mira! ¡El pastel se fue!", Rosa: "¿Canela? ¿Dónde está Canela?",
## Gabriel: "¿Buscas a Canela?" (Sí / No) and "Se fue a la tienda de ropa.".
## Back with Canela on her leash: the cake goes back on the table, Rosa
## "¡Canela!", Julia "¡Qué perro tan malo!", everyone laughs, the end.

## The table: art/props/park_table.png placed with its bottom center at
## table_position and table_art_width wide (a placeholder is drawn if it's missing).
@export var table_position := Vector2(600, 815)
@export var table_art_width := 1180.0
## Placeholder table: its top edge's y and its width.
@export var table_top_y := 525.0
@export var table_width := 1100.0
## The four cakes stand in a row on the table (bottom centers at cake_row_y),
## at cake_xs, drawn cake_scale times a ContestCake's size.
@export var cake_row_y := 596.0
@export var cake_xs: Array[float] = [210.0, 440.0, 670.0, 900.0]
@export var cake_scale := 1.6
@export var slide_time := 0.7
## Where the bakers stand (x), left to right.
@export var group_centers: Array[float] = [253.0, 560.0, 925.0]
## The bakers behind the table: bottom center (feet hidden behind the table) and height.
@export var baker_y := 668.0
@export var baker_height := 330.0
## Rosa at the right end of the table: her figure's top-left corner and scale
## (vendor.gd art is 256x256), and Canela at her feet.
@export var rosa_position := Vector2(1100, 318)
@export var rosa_scale := 1.35
@export var canela_position := Vector2(1170, 720)
@export var canela_height := 110.0
@export var response_window_s := 15.0
@export var max_help_level := 3

const BAKER_ART := {
	"baker": "res://art/Baker/gary_neutral.png",
	"wine_seller": "res://art/WineStoreOwner/kevin_neutral.png",
	"dress_owner": "res://art/DressStoreOwner/jenny_neutral.png",
}
const DOG_BARK := "res://audio/effects_common/dogBark.mp3"
## Canela running off with the gold cake in her mouth (faces right).
const DOG_WITH_CAKE := preload("res://art/props/dog_with_winning_cake.png")

@onready var e3 := Episode.story() as Episode3Story

var _cakes := {}     # cake id -> ContestCake
var _homes := {}     # cake id -> its spot on the table
var _bakers := {}    # speaker -> Sprite2D
var _faces := {}     # speaker -> {face: Texture2D}
var _rosa            # rosa.gd
var _canela: Sprite2D
var _empty_plate: Sprite2D  # where the gold cake was, while it's gone
var _dialog: Dialog
var _busy := true
var _token := 0
var _help := 0
var _dimmed := {}
## Gabriel: click him to be asked again (after a No) or to hear where she went.
var _gabriel_open := false


func _ready() -> void:
	if e3 == null:
		return  # another episode: the park is Episode 2's
	e3.set_hud_mode("park")
	get_viewport().physics_object_picking = true
	if not (e3.is_contest() or e3.is_done()):
		# Nobody's here yet: the contest is after the deliveries.
		if e3.is_delivering():
			e3.raise_help()
		Episode.pulse_map_button(true)
		return
	_build_table()
	_build_bakers()
	_show_round(mini(e3.medal_idx, e3.medals.size() - 1))
	_build_rosa()
	_build_canela()
	_dialog = Dialog.new()
	add_child(_dialog)
	e3.medal_tapped.connect(_replay)
	if e3.is_done():
		_show_end()
		return
	if e3.stolen:
		_cakes[e3.medals[2]["cake"]].visible = false
		_show_empty_plate()
		if e3.canela_carried:
			await _canela_returns()
			return
		_canela.visible = false
		_bakers["dress_owner"].flip_h = true  # still looking the way Canela went
		_rosa.set_pose("worried", true)
		if not e3.trail_told:
			await get_tree().create_timer(0.8).timeout
			await _ask_gabriel()
		else:
			_gabriel_open = true
			_busy = false
			Episode.pulse_map_button(true)
		return
	await get_tree().create_timer(0.8).timeout
	if not e3.contest_begun:
		e3.begin_contest()
		_rosa.set_pose("pleased")
		await _rosa_says(e3.ARRIVE_LINE)
		await get_tree().create_timer(0.5).timeout
	_next_medal()


# --- building ---------------------------------------------------------------------------

func _build_table() -> void:
	var path := "res://art/props/park_table.png"
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		var s := Sprite2D.new()
		s.texture = tex
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		s.offset = Vector2(0, -tex.get_height() / 2.0)
		s.scale = Vector2.ONE * (table_art_width / tex.get_width())
		s.position = table_position
		s.z_index = 2
		add_child(s)
		return
	var t := _PlaceholderTable.new()
	t.top_y = table_top_y
	t.width = table_width
	t.center_x = table_position.x
	t.bottom_y = table_position.y
	t.z_index = 2
	add_child(t)


## A tablecloth-covered table drawn in code until the art exists.
class _PlaceholderTable:
	extends Node2D
	var top_y := 545.0
	var bottom_y := 660.0
	var width := 1120.0
	var center_x := 620.0

	func _draw() -> void:
		var l := center_x - width / 2.0
		draw_rect(Rect2(l + 10, top_y + 10, width - 20, bottom_y - top_y), Color(0, 0, 0, 0.15))
		draw_rect(Rect2(l, top_y, width, bottom_y - top_y), Color(0.98, 0.97, 0.94))
		draw_rect(Rect2(l, top_y, width, 40), Color(1, 1, 1))
		for i in int(width / 40.0):
			draw_rect(Rect2(l + i * 40, bottom_y - 18, 20, 18), Color(0.85, 0.3, 0.3, 0.8))


func _build_bakers() -> void:
	for g in e3.BAKERS.size():
		var who: String = e3.BAKERS[g]
		var base: String = BAKER_ART[who]
		_faces[who] = {}
		for f in ["neutral", "happy", "distressed"]:
			var p := base.replace("_neutral.", "_%s." % f)
			_faces[who][f] = load(p) if ResourceLoader.exists(p) else load(base)
		var s := Sprite2D.new()
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		s.position = Vector2(group_centers[g], baker_y)
		s.z_index = 1
		add_child(s)
		_bakers[who] = s
		_set_face(who, "happy" if e3.is_done() else "neutral")


## Puts a medal's four cakes on the table (sliding in from the right if
## `animate`). Awaitable.
func _show_round(r: int, animate := false) -> void:
	_cakes.clear()
	_homes.clear()
	var ids: Array = e3.medals[r]["table"]
	var t: Tween
	if animate:
		t = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in ids.size():
		var id: int = ids[i]
		var c := ContestCake.make(id)
		c.scale = Vector2.ONE * cake_scale
		var home := Vector2(cake_xs[i], cake_row_y)
		c.position = home + (Vector2(1500, 0) if animate else Vector2.ZERO)
		c.z_index = 3
		add_child(c)
		_cakes[id] = c
		_homes[id] = home
		var metal := e3.medal_on(id)
		if metal != "":
			c.pin_medal(metal)
		if animate:
			t.tween_property(c, "position", home, slide_time).set_delay(0.08 * i)
	if animate:
		await t.finished


## The cakes on the table slide off to the left. Awaitable.
func _clear_round() -> void:
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	var i := 0
	for id in _cakes:
		t.tween_property(_cakes[id], "position:x", _homes[id].x - 1500.0, slide_time).set_delay(0.08 * i)
		i += 1
	await t.finished
	for id in _cakes:
		_cakes[id].queue_free()
	_cakes.clear()
	_homes.clear()


func _build_rosa() -> void:
	var r: Node2D = load("res://scripts/rosa.gd").new()
	r.name = "Rosa"
	for fig in ["Figure", "FigureOld"]:
		var f := Node2D.new()
		f.name = fig
		r.add_child(f)
		var b := Sprite2D.new()
		b.name = "Body"
		b.centered = false
		f.add_child(b)
		var h := Sprite2D.new()
		h.name = "Head"
		h.position = Vector2(136, 47)
		f.add_child(h)
	var hand := Marker2D.new()
	hand.name = "Hand"
	hand.position = Vector2(206, 90)
	r.add_child(hand)
	var tap := Area2D.new()
	tap.name = "TapArea"
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(110, 240)
	cs.shape = shape
	cs.position = Vector2(127, 136)
	tap.add_child(cs)
	r.add_child(tap)
	r.position = rosa_position
	r.scale = Vector2.ONE * rosa_scale
	r.z_index = 6
	add_child(r)
	r.tapped.connect(_replay)
	r.set_flipped(true, true)  # facing the table
	_rosa = r


func _build_canela() -> void:
	var tex: Texture2D = Episode2Story.DOGS["canela"]["texture"]
	_canela = Sprite2D.new()
	_canela.texture = tex
	_canela.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_canela.offset = Vector2(0, -tex.get_height() / 2.0)
	_canela.scale = Vector2.ONE * (canela_height / tex.get_height())
	_canela.position = canela_position
	_canela.z_index = 7
	add_child(_canela)


# --- people -------------------------------------------------------------------------------

func _set_face(who: String, face: String) -> void:
	var s: Sprite2D = _bakers[who]
	var tex: Texture2D = _faces[who][face]
	s.texture = tex
	s.offset = Vector2(0, -tex.get_height() / 2.0)
	s.scale = Vector2.ONE * (baker_height / tex.get_height())


## A baker says a line: happy (or another face) while speaking, then `rest`.
func _baker_says(who: String, clip: String, face := "happy", rest := "neutral") -> void:
	_set_face(who, face)
	await Episode.play_line(clip, who)
	_set_face(who, rest)


func _rosa_says(clip: String) -> bool:
	_rosa.set_talking(true)
	var ok := await Episode.play_line(clip, "rosa")
	_rosa.set_talking(false)
	return ok


func _hop(node: Node2D, height := 20.0) -> void:
	var y := node.position.y
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	for i in 2:
		t.tween_property(node, "position:y", y - height, 0.12).set_ease(Tween.EASE_OUT)
		t.tween_property(node, "position:y", y, 0.14).set_ease(Tween.EASE_IN)


func _play_effect(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	add_child(p)
	p.play()
	await p.finished
	p.queue_free()


# --- judging --------------------------------------------------------------------------------

## Rosa gives the next medal (or, if it's already in hand, says it again).
func _next_medal() -> void:
	if e3.all_medals_pinned():
		await _twist()
		return
	_busy = true
	_help = 0
	_clear_help()
	var m: Dictionary = e3.current_medal()
	if not e3.medal_in_hand:
		_rosa.set_pose("asking")
		await _rosa_says(m["place_line"])
		await _fly_medal_in()
		await get_tree().create_timer(0.3).timeout
		_rosa.set_pose("waiting")
		await _say_description(false)
	else:
		await _say_description(true)
	_busy = false
	_arm_timeout()


## The three clues and "¿Cuál pastel es?" (with the place first if `with_place`).
func _say_description(with_place: bool) -> void:
	var lines: Array = []
	if with_place:
		lines.append(e3.current_medal()["place_line"])
	lines.append_array(e3.description(e3.current_medal()["cake"]))
	lines.append(e3.FIND_LINE)
	for i in lines.size():
		if i > 0:
			await get_tree().create_timer(0.25).timeout
		if not await _rosa_says(lines[i]):
			return  # another line cut in


## Tapping the medal or Rosa: the description again (never raises the help level).
func _replay() -> void:
	if _busy or not e3.medal_in_hand:
		return
	_token += 1
	_busy = true
	await _say_description(true)
	_busy = false
	_arm_timeout()


## The medal flies from Rosa's hand into the inventory bar.
func _fly_medal_in() -> void:
	var node := e3.medal_node()
	e3.give_medal()
	var dest := node.position
	node.position = _rosa.hand_position() - node.size / 2.0
	node.scale = Vector2.ONE * 0.5
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(node, "position", dest, 0.6)
	t.tween_property(node, "scale", Vector2.ONE, 0.6)
	await t.finished
	Episode.pulse_once(node, 0.2)


func _unhandled_input(event: InputEvent) -> void:
	if _busy or not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if _gabriel_open and _sprite_hit(_bakers["baker"], event.position):
		get_viewport().set_input_as_handled()
		_on_gabriel_clicked()
		return
	if not e3.medal_in_hand:
		return
	for id in _cakes:
		var c: ContestCake = _cakes[id]
		if e3.medal_on(id) == "" and c.hit(event.position):
			get_viewport().set_input_as_handled()
			_try_cake(id)
			return


func _sprite_hit(s: Sprite2D, pos: Vector2) -> bool:
	var local: Vector2 = s.get_global_transform().affine_inverse() * pos
	return s.get_rect().has_point(local) and s.is_pixel_opaque(local)


func _try_cake(id: int) -> void:
	_busy = true
	_token += 1
	Episode.stop_voice()
	var m: Dictionary = e3.current_medal()
	var c: ContestCake = _cakes[id]
	var node := e3.medal_node()
	var home := node.position
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(node, "position", c.medal_anchor() - node.size / 2.0, 0.45)
	t.tween_property(node, "scale", Vector2.ONE * 0.75, 0.45)
	await t.finished
	if id == m["cake"]:
		await _right_cake(c, m)
		return
	# Wrong: the medal shakes over the cake and goes back to the bar.
	c.shake()
	var shake := create_tween().set_trans(Tween.TRANS_SINE)
	for i in 2:
		shake.tween_property(node, "rotation", 0.25, 0.07)
		shake.tween_property(node, "rotation", -0.25, 0.14)
	shake.tween_property(node, "rotation", 0.0, 0.07)
	await shake.finished
	var back := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	back.tween_property(node, "position", home, 0.4)
	back.tween_property(node, "scale", Vector2.ONE, 0.4)
	_rosa.set_pose("puzzled")
	await _rosa_says(e3.WRONG_CAKE_LINE)
	await get_tree().create_timer(0.3).timeout
	var fail := e3.fails_line(id)
	_rosa.set_pose("asking")
	await _rosa_says(fail)
	_rosa.set_pose("waiting")
	_raise_help(fail)
	_busy = false
	_arm_timeout()


func _right_cake(c: ContestCake, m: Dictionary) -> void:
	var baker: String = c.info["baker"]
	e3.pin_medal()  # the medal leaves the bar...
	c.pin_medal(m["metal"])  # ...and hangs on the cake
	_clear_help()
	Episode.pulse_once(c, 0.12)
	_rosa.set_pose("pleased")
	await _rosa_says(m["praise"])
	await get_tree().create_timer(0.3).timeout
	if m["metal"] == "bronze":
		# Third place for the baker: a moment of dismay first.
		_set_face(baker, "distressed")
		await get_tree().create_timer(0.9).timeout
	_hop(_bakers[baker])
	await _baker_says(baker, "r1", "happy", "happy")
	await get_tree().create_timer(0.8).timeout
	if not e3.all_medals_pinned():
		# These four go, the next medal's four come in.
		await _clear_round()
		for who in _bakers:
			_set_face(who, "neutral")
		await _show_round(e3.medal_idx, true)
		await get_tree().create_timer(0.4).timeout
	_next_medal()


## A wrong cake or a timeout: help +1 and the ladder (see the top).
func _raise_help(clue: String) -> void:
	_help = mini(_help + 1, max_help_level)
	if _help >= 2:
		for id in _cakes:
			if e3.medal_on(id) == "" and not e3.matches_clue(id, clue) and not _dimmed.has(id):
				_dimmed[id] = true
				_cakes[id].set_dimmed(true)
	if _help >= 3:
		_cakes[e3.current_medal()["cake"]].set_pulsing(true)


func _clear_help() -> void:
	for id in _dimmed:
		_cakes[id].set_dimmed(false)
	_dimmed.clear()
	for id in _cakes:
		_cakes[id].set_pulsing(false)


## No click for response_window_s: help +1 and the description again. At
## level 2 the cakes failing the flavor clue fade back, then size, then topping.
func _arm_timeout() -> void:
	_token += 1
	var my := _token
	await get_tree().create_timer(response_window_s).timeout
	if my != _token or _busy or not e3.medal_in_hand or not is_inside_tree():
		return
	var clues := e3.description(e3.current_medal()["cake"])
	_raise_help(clues[clampi(_help - 1, 0, 2)])
	_busy = true
	await _say_description(true)
	_busy = false
	_arm_timeout()


# --- the twist --------------------------------------------------------------------------------

func _twist() -> void:
	_busy = true
	await get_tree().create_timer(0.6).timeout
	# Everyone cheers; Canela makes her move.
	_rosa.set_pose("joy")
	for who in _bakers:
		_set_face(who, "happy")
	var gold: ContestCake = _cakes[e3.medals[2]["cake"]]
	var walk: Texture2D = Episode2Story.CANELA_WALK
	_canela.texture = walk
	_canela.offset = Vector2(0, -walk.get_height() / 2.0)
	_canela.scale = Vector2.ONE * (canela_height * 0.95 / walk.get_height())
	_canela.flip_h = true  # the walking art faces right; she heads left
	_play_effect(DOG_BARK)
	var to_cake := create_tween()
	to_cake.tween_property(_canela, "position", Vector2(gold.position.x + 40, canela_position.y), 1.2)
	await to_cake.finished
	_hop(_canela, 26.0)
	await get_tree().create_timer(0.3).timeout
	# She takes it off the table (the plate stays) and runs off the left edge with it.
	gold.visible = false
	_show_empty_plate()
	_canela.texture = DOG_WITH_CAKE
	_canela.offset = Vector2(0, -DOG_WITH_CAKE.get_height() / 2.0)
	_canela.scale = Vector2.ONE * (canela_height * 1.15 / DOG_WITH_CAKE.get_height())
	_canela.flip_h = true
	var run := create_tween()
	run.tween_property(_canela, "position:x", -250.0, 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var bob := create_tween().set_loops(6).set_trans(Tween.TRANS_SINE)
	bob.tween_property(_canela, "rotation", 0.06, 0.15)
	bob.tween_property(_canela, "rotation", -0.06, 0.15)
	await run.finished
	bob.kill()
	_canela.rotation = 0.0
	_canela.visible = false
	e3.steal_cake()
	# Julia turns to look the way Canela went, and frets.
	_bakers["dress_owner"].flip_h = true
	_hop(_bakers["dress_owner"])
	await _baker_says("dress_owner", e3.STOLEN_LINE, "distressed", "distressed")
	await get_tree().create_timer(0.3).timeout
	_rosa.set_pose("distressed")
	await _rosa_says(e3.LOST_LINE)
	_rosa.set_pose("worried")
	await get_tree().create_timer(0.6).timeout
	await _ask_gabriel()


func _show_empty_plate() -> void:
	if _empty_plate:
		return
	var id: int = e3.medals[2]["cake"]
	var gold: ContestCake = _cakes[id]
	_empty_plate = ContestCake.make_plate(gold.base_width() * cake_scale)
	_empty_plate.position = _homes[id]
	_empty_plate.z_index = gold.z_index
	add_child(_empty_plate)


## "¿Buscas a Canela?", Sí / No. Sí: "Se fue a la tienda de ropa." and the
## map points there. No: "Está bien." (click him to be asked again).
func _ask_gabriel() -> void:
	_busy = true
	_gabriel_open = false
	_hop(_bakers["baker"])
	await _baker_says("baker", e3.ASK_LINE)
	if await _dialog.ask_yes_no():
		await get_tree().create_timer(0.2).timeout
		await _baker_says("baker", e3.trail_line()[0])
		e3.tell_trail()
		await get_tree().create_timer(0.3).timeout
		_rosa.set_pose("asking")
		await _rosa_says(e3.BRING_BACK_LINE)
		_rosa.set_pose("worried")
		Episode.pulse_map_button(true)
	else:
		await _baker_says("baker", "s11")
	_gabriel_open = true
	_busy = false


func _on_gabriel_clicked() -> void:
	if e3.trail_told:
		_busy = true
		await _baker_says("baker", e3.trail_line()[0])
		_busy = false
	else:
		await _ask_gabriel()


## Back with Canela on her leash: she trots to Rosa's feet, the cake goes
## back on the table, and the ending.
func _canela_returns() -> void:
	_busy = true
	var gold_id: int = e3.medals[2]["cake"]
	var gold: ContestCake = _cakes[gold_id]
	_rosa.set_pose("worried", true)
	_canela.visible = false
	await get_tree().create_timer(0.5).timeout
	# Out of the inventory bar (screen space) to Rosa's feet, the cake with her.
	_show_empty_plate()
	var rest := _canela.global_position
	var full := _canela.global_scale
	Episode.lift_to_top(_canela, self)
	_canela.global_position = e3.dog_slot_position() + Vector2(0, e3.hud_dog_height / 2.0)
	_canela.scale = Vector2.ONE * (e3.hud_dog_height / _canela.texture.get_height())
	_canela.visible = true
	gold.visible = true
	gold.position = _homes[gold_id]
	gold.show_bitten()
	gold.modulate.a = 0.0
	e3.find_canela()  # the dog leaves the bar
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(_canela, "global_position", rest, 0.7)
	t.tween_property(_canela, "global_scale", full, 0.7)
	t.tween_property(gold, "modulate:a", 1.0, 0.7)
	t.tween_property(_empty_plate, "modulate:a", 0.0, 0.7)
	await t.finished
	_empty_plate.visible = false
	Episode.set_down(_canela, self, 7)
	_bakers["dress_owner"].flip_h = false  # Julia turns back as Canela comes home
	await get_tree().create_timer(0.4).timeout
	_rosa.set_pose("joy")
	await _rosa_says(e3.FOUND_LINE)
	_play_effect(DOG_BARK)
	_hop(_canela)
	await get_tree().create_timer(0.4).timeout
	await _baker_says("dress_owner", e3.BAD_DOG_LINE, "distressed", "happy")
	await get_tree().create_timer(0.3).timeout
	# Everyone laughs.
	for who in _bakers:
		_set_face(who, "happy")
		_hop(_bakers[who], 14.0)
	_rosa.set_pose("amused")
	await get_tree().create_timer(1.0).timeout
	_offer_restart()


## Coming back after the end: medals on the cakes, Canela at Rosa's feet.
func _show_end() -> void:
	_rosa.set_pose("amused", true)
	_cakes[e3.medals[2]["cake"]].show_bitten()
	_offer_restart()


## The last episode: RESTART (or CONTINUE, once there's an Episode 4).
func _offer_restart() -> void:
	var next: int = Episode.episode_num + 1
	if Episode.EPISODES.has(next):
		await _dialog.ask_continue()
		Episode.set_episode(next)
	else:
		await _dialog.ask_restart()
		Episode.set_episode(Episode.episode_num)
