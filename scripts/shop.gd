extends Node2D
## A shop interior (bakery, clothing store, beverage store).
##
## First visit: the owner introduces themselves ("Hola. Me llamo ...").
## Every later visit: "¡Hola!".
##
## Delivering: the carried crate stays at the bottom of the screen until the
## player clicks it. Right shop: it slides onto the left counter, the owner
## turns to face it, hops and says "¡Gracias!", and the map button pulses (the player walks
## back to the stand: map, then the produce store). Wrong shop: the crate
## shakes, the owner shakes their head and says "No, no es para mí.", the
## help level goes up and the map button pulses.
##
## Shopping: click an item on the counter. The owner asks "¿Quieres comprar
## el ...?" and Sí / No buttons appear (each plays the player's voice).
##   No  -> "Está bien." and nothing changes.
##   Sí  -> "Cuesta ... pesos. ¿Lo quieres?" and the buttons again:
##          Sí -> "¡Gracias!", the item flies onto Jorge's list, money goes down.
##          No -> "Está bien."
## One purchase per shop; a wrong one gets swapped after Jorge checks it.
##
## Searching (Episode 2, once Rosa has handed over the poster): after the
## hello, the owner asks "¿Buscas un perro?" and Sí / No appear.
##   No  -> "Está bien." (click the owner to be asked again).
##   Sí, and this is the next stop on Canela's trail -> the owner points out
##        her mess ("¡Mira mi pastel!") and where she went ("Se fue a ...").
##   Sí, a stop already followed -> where she went, again.
##   Sí, anywhere else -> "No, no está aquí.", and the map's help level goes up.
## Canela's mess (placeholder art for now) shows in the shops she's been
## through.
##
## Episode 3's orders: the owner's contest cake (a plain base) is on the
## counter. Coming for their order: "¡Hola!", "Estoy haciendo mi pastel para
## el concurso.", and their list flies into the HUD as they read it. Click
## them to hear it again. Bringing the crate: it lands on the counter, the
## fruit goes onto the cake, they thank you naming the fruit, pay (money
## flies to the HUD) and send you on ("Ve a ver a ..."). The wrong shop for
## the order: help level up.
##
## Episode 3, after the deliveries: the owners are at the contest in the park,
## so the shop is empty. During the twist, once Gabriel has said where she
## went, Canela is in the clothing store with the gold-medal cake, barking
## and hopping every few seconds (then pulsing) until you click her: she
## comes along on her leash. Any other shop then: the map's help
## level goes up.
##
## Episode 4: the clothing store is Julia's order desk (order_desk.gd); the
## bakery and the beverage store run the twist (wine_errand.gd: Julia and
## Gabriel, the wine) and otherwise just say hello.
##
## Otherwise the shop is just a place to look.

const CrateScene := preload("res://scenes/crate.tscn")
## Canela's mess in each shop, drawn on the left counter (mess_position,
## mess_scale) in the shops she's been through.
const MESS_TEXTURE := {
	"bakery": preload("res://art/props/cake_store_mess.png"),
	"beverage": preload("res://art/props/mess_wine_red.png"),
	"clothing": preload("res://art/props/mess_dress_red.png"),
}

enum Shopping { IDLE, BUSY }

@export_enum("bakery", "clothing", "beverage") var shop_id := "bakery"
## Voice for this shop's owner: audio/<lang>/<speaker>/<clip>.mp3
@export var speaker := "baker"
@export var owner_path: NodePath
## Center of the delivered crate on the left counter.
@export var crate_position := Vector2(300, 382)
@export var hop_height := 22.0
## What's on the shelves: item kinds (art/props/<id>.png). Every Marker2D in
## Slots gets one, each kind an equal run of slots in marker order (kinds in a
## new random order each visit). A bought item isn't replaced during the
## visit; the shelves are full again on the next one.
@export var stock: Array[String] = []
## How tall each item is drawn, in design pixels.
@export var item_height := 60.0
## Items hang from their marker (top center, the dresses on their rails)
## instead of standing on it (bottom center).
@export var hanging := false
## Canela's mess (Episode 2's search): bottom center (on the floor, just
## right of the No button), and its scale.
@export var mess_position := Vector2(300, 462)
@export var mess_scale := 1.0
## The item kind Canela knocked off the rack: one goes missing (the last of
## that kind in slot order) when her mess is shown. "" for none.
@export var mess_item := ""
## While she's on this shop's trail, stock mess_item in the last slots (the
## lower rail), so the missing one is from there.
@export var mess_item_last := false
## Where the Sí / No buttons sit (center of the pair).
@export var answer_buttons_center := Vector2(640, 570)

## The episode being played; e1 / e2 for the episode-specific parts.
@onready var story := Episode.story() as DeliveryStory
@onready var e1 := story as Episode1Story
@onready var e2 := story as Episode2Story
@onready var e3 := story as Episode3Story
@onready var e4 := story as Episode4Story

var _shopping := Shopping.IDLE
## Searching: true until the owner has answered about the dog (a No leaves
## it open: click the owner to be asked again).
var _search_open := false
## True once the owner has told you where Canela went this visit: clicking
## them then says "Se fue a ..." again.
var _mess_said := false
var _dialog: Dialog



func _ready() -> void:
	Episode.fit_place(self)
	if e4 and shop_id == "clothing":
		# Episode 4: Julia's orders (order_desk.gd runs the store).
		story.set_hud_mode("left")
		var desk := OrderDesk.new()
		desk.shop = self
		add_child(desk)
		return
	if e4 and shop_id in ["bakery", "beverage"]:
		# Episode 4: the twist (wine_errand.gd); otherwise just hello.
		_stock_shelves()
		story.set_hud_mode("left")
		var errand := WineErrand.new()
		errand.shop = self
		add_child(errand)
		return
	_stock_shelves()
	_shopping = Shopping.BUSY  # until the owner has said hello
	story.set_hud_mode("left")
	if e3 and e3.owners_away():
		_run_owner_away()
		return
	if e3:
		_show_entry_cake()
	var shopping := e1 != null and e1.is_shopping() and e1.errand_given
	if shopping:
		_setup_shopping()
	var searching := e2 != null and e2.is_searching() and e2.poster_given and e2.dog_carried == ""
	if e2 and e2.is_searching():
		# Her mess is there in every shop she's been through, up to the next stop.
		_show_mess(e2.trail_position(shop_id) >= 0 and e2.trail_position(shop_id) <= e2.trail_idx)
	if searching:
		_build_answer_buttons()
		_search_open = true
	if story.is_delivering():
		Episode.carried_crate_clicked.connect(_on_crate_clicked)
	await _introduce()
	if e3:
		await _e3_after_hello()
	_shopping = Shopping.IDLE
	if searching:
		await get_tree().create_timer(0.3).timeout
		_ask_about_dog()


## The owner introduces themselves the first time you come in, and says
## "¡Hola!" every time after.
func _introduce() -> void:
	var line: String = story.greeting_line
	if e3 and e3.is_delivering() and e3.delivery_target() == shop_id:
		line = e3.HELLO_AGAIN_LINE  # back with their order: "¡Hola otra vez!"
	if not story.has_met(speaker):
		story.meet(speaker)
		line = story.hello_lines.get(speaker, line)
	await get_tree().create_timer(0.5).timeout
	_hop(get_node(owner_path))
	await _say(line)


# --- delivering ----------------------------------------------------------------------

## The player clicked the carried crate.
func _on_crate_clicked() -> void:
	if _shopping != Shopping.IDLE or not story.is_delivering():
		return
	_shopping = Shopping.BUSY
	var npc: Node2D = get_node(owner_path)
	if story.delivery_target() == shop_id:
		var order: Dictionary = e3.current_order() if e3 else {}
		Episode.pulse_map_button(false)
		var fruit: Array = story.current_crate()["fruit"]
		var thanks := story.delivery_thanks_line()
		var crate_from := Episode.take_carried()
		# The delivery counts from here: leaving mid-animation or mid-thanks
		# (map button) must not leave the crate neither carried nor delivered.
		story.deliver_correct()
		var crate: Node2D = CrateScene.instantiate()
		add_child(crate)
		crate.fill(fruit)
		# From the inventory bar (screen space) into the shop (scaled place),
		# above the bar on the way.
		Episode.lift_to_top(crate, self)
		crate.global_position = crate_from
		crate.scale = Vector2.ONE * Episode.carry_scale
		var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(crate, "position", to_global(crate_position), 0.5)
		t.tween_property(crate, "scale", Vector2.ONE * Episode.WORLD_SCALE, 0.5)
		await t.finished
		Episode.set_down(crate, self, Layers.ITEMS)
		_face_crate(npc)
		await get_tree().create_timer(0.2).timeout
		_hop(npc)
		_resting_face = "happy"  # stays happy after a delivery
		if e3:
			await _top_entry_cake(crate)
		await _say(thanks)
		if e3:
			await get_tree().create_timer(0.3).timeout
			await e3.fly_money_in(get_viewport().get_canvas_transform() * npc.global_position \
				+ Vector2(0, -150))
			await get_tree().create_timer(0.3).timeout
			await _say(order["next"])
			_next_line = order["next"]
			_shopping = Shopping.IDLE  # click them to hear it again
		Episode.pulse_map_button(true)
	else:
		Episode.shake_carried()
		_shake(npc)
		await _say("s1")
		story.raise_help()
		Episode.pulse_map_button(true)
		_shopping = Shopping.IDLE


# --- shopping ------------------------------------------------------------------------

func _setup_shopping() -> void:
	_build_answer_buttons()


## Fills every slot with the stock (see `stock`).
func _stock_shelves() -> void:
	for old in $Items.get_children():
		old.free()
	var slots: Array = $Slots.get_children() if has_node("Slots") else []
	var kinds: Array = []
	for k in stock:
		if not k in kinds:
			kinds.append(k)
	if kinds.is_empty() or slots.is_empty():
		return
	kinds.shuffle()
	if mess_item_last and mess_item in kinds and e2 and e2.is_searching() \
			and e2.trail_position(shop_id) >= 0:
		kinds.erase(mess_item)
		kinds.append(mess_item)
	var per := slots.size() / kinds.size()
	var extra := slots.size() % kinds.size()
	var i := 0
	for k in kinds.size():
		var kind: String = kinds[k]
		var tex := Episode.item_texture(kind)
		for j in per + (1 if k < extra else 0):
			var s := Sprite2D.new()
			s.name = "%s_%d" % [kind, i]
			s.set_meta("item_id", kind)
			s.texture = tex
			s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			s.offset = Vector2(0, (1.0 if hanging else -1.0) * tex.get_height() / 2.0)
			s.scale = Vector2.ONE * (item_height / tex.get_height())
			s.position = slots[i].position
			$Items.add_child(s)
			i += 1


func _build_answer_buttons() -> void:
	_dialog = Dialog.new()
	_dialog.center = answer_buttons_center
	add_child(_dialog)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if _hiding_canela and _hiding_canela.visible and _shopping == Shopping.IDLE:
		var local: Vector2 = _hiding_canela.get_global_transform().affine_inverse() * event.position
		if _hiding_canela.get_rect().has_point(local) and _hiding_canela.is_pixel_opaque(local):
			get_viewport().set_input_as_handled()
			_take_canela()
		return
	if _search_open and _shopping == Shopping.IDLE and _owner_at(event.position):
		get_viewport().set_input_as_handled()
		_ask_about_dog()
		return
	if e3 and _next_line != "" and _shopping == Shopping.IDLE and _owner_at(event.position):
		get_viewport().set_input_as_handled()
		_shopping = Shopping.BUSY
		await _say(_next_line)
		_shopping = Shopping.IDLE
		return
	if e3 and _shopping == Shopping.IDLE and _owner_at(event.position) and e3.is_packing() \
			and e3.list_given and e3.delivery_target() == shop_id:
		get_viewport().set_input_as_handled()
		_shopping = Shopping.BUSY
		await _read_list()
		_shopping = Shopping.IDLE
		return
	if _mess_said and _shopping == Shopping.IDLE and _owner_at(event.position):
		get_viewport().set_input_as_handled()
		_shopping = Shopping.BUSY
		var clue: Array = e2.clue_from(shop_id)
		await _say_as(clue)
		_shopping = Shopping.IDLE
		return
	if not (e1 and e1.is_shopping() and e1.errand_given):
		return
	if _shopping != Shopping.IDLE or e1.bag.has(shop_id):
		return
	var item := _item_at(event.position)
	if item:
		get_viewport().set_input_as_handled()
		_offer(item)


## The item sprite under a screen point (opaque pixels only), or null.
func _item_at(pos: Vector2) -> Sprite2D:
	var items := $Items.get_children()
	items.reverse()  # the one drawn on top first
	for item in items:
		if not (item is Sprite2D and item.visible):
			continue
		var local: Vector2 = item.get_global_transform().affine_inverse() * pos
		if item.get_rect().has_point(local) and item.is_pixel_opaque(local):
			return item
	return null


func _offer(item: Sprite2D) -> void:
	_shopping = Shopping.BUSY
	var item_id: String = item.get_meta("item_id", String(item.name))
	var npc: Node2D = get_node(owner_path)
	_lift(item, true)

	await _say(e1.ASK_LINE[item_id])
	if await _ask():
		await _say(e1.PRICE_LINE[shop_id])
		if await _ask():
			# The purchase counts from here (leaving mid-thanks or mid-flight
			# keeps it); its icon on the list shows once the item lands.
			e1.show_bought_icon(shop_id, false)
			e1.buy(shop_id, item_id)
			_hop(npc)
			await _say("r1")
			await _fly_to_list(item)
			e1.show_bought_icon(shop_id, true)
			_shopping = Shopping.IDLE
			return
	await _say("s11")
	_lift(item, false)
	_shopping = Shopping.IDLE


## Shows Sí / No, waits for one, plays the player's voice saying it.
func _ask() -> bool:
	return await _dialog.ask_yes_no()


## Lifts the item being discussed a little off the counter (or sets it back).
func _lift(item: Sprite2D, up: bool) -> void:
	if not item.has_meta("rest_y"):
		item.set_meta("rest_y", item.position.y)
	var y: float = item.get_meta("rest_y") - (14.0 if up else 0.0)
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(item, "position:y", y, 0.15)


## The bought item shrinks into its row on Jorge's list (above the bar and
## the list on the way).
func _fly_to_list(item: Sprite2D) -> void:
	var target := e1.list_slot_position(shop_id)
	Episode.lift_to_top(item, self)
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(item, "global_position", target, 0.6)
	t.tween_property(item, "scale", item.scale * 0.25, 0.6)
	t.tween_property(item, "modulate:a", 0.0, 0.6).set_delay(0.3)
	await t.finished
	item.visible = false


func _exit_tree() -> void:
	if e1:
		e1.show_bought_icon(shop_id, true)  # left before the item landed


# --- searching (Episode 2) ------------------------------------------------------------

## "¿Buscas un perro?", Sí / No, and what the owner knows.
func _ask_about_dog() -> void:
	_shopping = Shopping.BUSY
	var npc: Node2D = get_node(owner_path)
	await _say(e2.ASK_LINE)
	if not await _ask():
		await _say("s11")
		_shopping = Shopping.IDLE
		return
	_search_open = false
	var pos := e2.trail_position(shop_id)
	if pos == e2.trail_idx:
		# The next stop: Canela was here. Her mess, then where she went.
		_show_mess(true)
		# Distressed through both complaints, then neutral again.
		_resting_face = "distressed"
		await _say_mess_line()
		_mess_said = true
		await get_tree().create_timer(0.3).timeout
		_shake(npc)
		_resting_face = "neutral"
		await _say(e2.BAD_DOG_LINE, "distressed")
		await get_tree().create_timer(0.4).timeout
		e2.follow_trail(shop_id)
		await _say_as(e2.last_clue)
		Episode.pulse_map_button(true)
	elif pos >= 0 and pos < e2.trail_idx:
		# Already followed from here: where she went, again.
		var clue: Array = e2.clue_from(shop_id)
		await _say_as(clue)
		Episode.pulse_map_button(true)
	else:
		_shake(npc)
		await _say(e2.NOT_HERE_LINE)
		e2.raise_help()
		Episode.pulse_map_button(true)
	_shopping = Shopping.IDLE


## "¡Mira mi pastel!" etc.: a hop for the line. The owner already faces the
## mess on the floor, so no turn.
func _say_mess_line() -> void:
	var npc: Node2D = get_node(owner_path)
	_hop(npc)
	await _say(e2.MESS_LINE[shop_id], "distressed")


## Canela's mess on the floor (MESS_TEXTURE), with one mess_item gone from the rack.
func _show_mess(on: bool) -> void:
	if on:
		_take_mess_item()
	if has_node("Mess"):
		get_node("Mess").visible = on
		return
	if not on or not MESS_TEXTURE.has(shop_id):
		return
	var tex: Texture2D = MESS_TEXTURE[shop_id]
	var s := Sprite2D.new()
	s.name = "Mess"
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.offset = Vector2(0, -tex.get_height() / 2.0)
	s.scale = Vector2.ONE * mess_scale
	s.position = mess_position
	s.z_index = Layers.ITEMS
	add_child(s)


var _mess_item_taken := false

func _take_mess_item() -> void:
	if mess_item == "" or _mess_item_taken:
		return
	_mess_item_taken = true
	var of_kind := $Items.get_children().filter(func(n): return n.get_meta("item_id", "") == mess_item)
	if not of_kind.is_empty():
		of_kind.back().queue_free()


## True if a screen point is on the owner's opaque pixels.
func _owner_at(pos: Vector2) -> bool:
	var npc = get_node(owner_path)
	if not npc is Sprite2D:
		return false
	var local: Vector2 = npc.get_global_transform().affine_inverse() * pos
	return npc.get_rect().has_point(local) and npc.is_pixel_opaque(local)


# --- Episode 3: orders ------------------------------------------------------------------

## The owner's contest entry on the counter (bottom center) and its scale.
## (Every entry is drawn at a big cake's size here, small ones included.)
@export var entry_cake_position := Vector2(420, 474)
@export var entry_cake_scale := 1.4
var _entry_cake: ContestCake
## After this owner's delivery: where they sent you ("Ve a ver a ..."),
## said again when you click them.
var _next_line := ""


func _show_entry_cake() -> void:
	var i := e3.order_index(shop_id)
	if i < 0:
		return
	_entry_cake = ContestCake.make(e3.orders[i]["cake"])
	_entry_cake.set_toppings_visible(e3.order_delivered(shop_id))
	_entry_cake.position = entry_cake_position
	var grow := 1.0 if _entry_cake.info["size"] == "big" else 1.0 / ContestCake.small_scale
	_entry_cake.scale = Vector2.ONE * entry_cake_scale * grow
	# Back here before the next order is handed over: they'll say again where to go.
	if e3.order_index(shop_id) == e3.crate_idx - 1 and e3.is_packing() and not e3.list_given:
		_next_line = e3.orders[i]["next"]
	_entry_cake.z_index = Layers.ITEMS
	add_child(_entry_cake)


## After the hello: hand over the list (this owner's order is next), or a
## nudge (the wrong shop to be getting an order from).
func _e3_after_hello() -> void:
	if not e3.is_packing() or e3.list_given:
		return
	if e3.delivery_target() != shop_id:
		if _next_line == "":
			e3.raise_help()  # not the owner whose list you need (and not the one who sent you)
		Episode.pulse_map_button(true)
		return
	await get_tree().create_timer(0.3).timeout
	await _say(e3.CAKE_LINE)
	await get_tree().create_timer(0.3).timeout
	var npc: Node2D = get_node(owner_path)
	await e3.fly_list_in(get_viewport().get_canvas_transform() * npc.global_position + Vector2(0, -150))
	await get_tree().create_timer(0.3).timeout
	await _read_list()
	Episode.pulse_map_button(true)


## The owner reads their list, happy face while speaking.
func _read_list() -> void:
	_set_face("happy")
	await e3.play_list()
	_set_face(_resting_face)


## The fruit that goes on the cake (its topping) leaves the crate, flying
## to the cake, and appears on top; the rest stays in the crate.
func _top_entry_cake(crate: Node2D) -> void:
	if _entry_cake == null:
		return
	await get_tree().create_timer(0.3).timeout
	var item: String = e3.TOPPING_ITEM[_entry_cake.info["topping"]]
	var dest: Vector2 = _entry_cake.to_global(Vector2(0, -60))
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	var moved := false
	for s in crate.get_node("Contents").get_children():
		if s.get_meta("kind", "") == item:
			moved = true
			t.tween_property(s, "global_position", dest, 0.45)
			t.tween_property(s, "modulate:a", 0.0, 0.45).set_delay(0.15)
	if moved:
		await t.finished
	else:
		t.kill()
	await _entry_cake.reveal_toppings()


# --- Episode 3: the owners are at the park -------------------------------------------

## Canela and the cake on the floor (clothing store, during the twist).
var _hiding_canela: Sprite2D
var _hiding_cake: Node2D
## Where Canela sits with the cake (bottom center: y 720 is the top of the
## inventory bar, so she stands on it) and her height.
@export var hiding_canela_position := Vector2(560, 720)
@export var hiding_canela_height := 150.0
## Seconds between Canela's nudges (a bark and a hop) until she's clicked.
@export var hiding_canela_nudge_s := 4.0
var _canela_pulse: Tween


func _pulse_canela() -> void:
	var base := _hiding_canela.scale
	_canela_pulse = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_canela_pulse.tween_property(_hiding_canela, "scale", base * 1.12, 0.4)
	_canela_pulse.tween_property(_hiding_canela, "scale", base, 0.4)


func _run_owner_away() -> void:
	get_node(owner_path).visible = false
	_shopping = Shopping.IDLE
	if e3.is_done():
		# The episode is over: RESTART, as at the park and the stand.
		_build_answer_buttons()
		await _dialog.ask_restart()
		Episode.set_episode(Episode.episode_num)
		return
	var hunting := e3.is_contest() and e3.stolen and e3.trail_told and not e3.canela_carried
	if hunting and shop_id == e3.trail_shop:
		_show_hiding_canela()
		return
	if hunting:
		e3.raise_help()
	Episode.pulse_map_button(true)


func _show_hiding_canela() -> void:
	var tex: Texture2D = Episode2Story.DOGS["canela"]["texture"]
	_hiding_canela = Sprite2D.new()
	_hiding_canela.texture = tex
	_hiding_canela.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_hiding_canela.offset = Vector2(0, -tex.get_height() / 2.0)
	_hiding_canela.scale = Vector2.ONE * (hiding_canela_height / tex.get_height())
	_hiding_canela.position = hiding_canela_position
	_hiding_canela.z_index = Layers.FRONT
	_hiding_canela.flip_h = true
	add_child(_hiding_canela)
	var gold: int = e3.medals[2]["cake"]
	var cake := ContestCake.make(gold)
	cake.pin_medal(e3.medals[2]["metal"])
	cake.show_bitten()
	cake.scale = Vector2.ONE * 1.3
	cake.position = hiding_canela_position + Vector2(-130, 0)
	cake.z_index = Layers.ITEMS
	add_child(cake)
	_hiding_cake = cake
	# She barks (and hops) as you come in, and again every few seconds until
	# she's clicked; after a few tries she keeps pulsing too.
	await get_tree().create_timer(0.4).timeout
	_canela_bark()
	for i in 6:
		await get_tree().create_timer(hiding_canela_nudge_s).timeout
		if not is_inside_tree() or _hiding_canela == null or not _hiding_canela.visible \
				or _shopping != Shopping.IDLE:
			return
		_canela_bark()
		if i == 2:
			_pulse_canela()


func _canela_bark() -> void:
	if _hiding_canela == null or not _hiding_canela.visible:
		return
	var path := "res://audio/effects_common/dogBark.mp3"
	if ResourceLoader.exists(path):
		var p := AudioStreamPlayer.new()
		p.stream = load(path)
		add_child(p)
		p.play()
		p.finished.connect(p.queue_free)
	else:
		push_warning("Missing sound effect: " + path)
	var y := _hiding_canela.position.y
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(_hiding_canela, "position:y", y - 18.0, 0.12).set_ease(Tween.EASE_OUT)
	t.tween_property(_hiding_canela, "position:y", y, 0.14).set_ease(Tween.EASE_IN)


## Canela hops and goes on her leash, the cake with her, into the inventory bar.
func _take_canela() -> void:
	_shopping = Shopping.BUSY
	var s := _hiding_canela
	if _canela_pulse:
		_canela_pulse.kill()
		s.scale = Vector2.ONE * (hiding_canela_height / s.texture.get_height())
	var y := s.position.y
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(s, "position:y", y - 24.0, 0.14).set_ease(Tween.EASE_OUT)
	t.tween_property(s, "position:y", y, 0.16).set_ease(Tween.EASE_IN)
	await t.finished
	var slot := e3.dog_slot_position() + Vector2(0, e3.hud_dog_height / 2.0)
	Episode.lift_to_top(s, self)
	Episode.lift_to_top(_hiding_cake, self)
	var fly := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	fly.tween_property(s, "global_position", slot, 0.5)
	fly.tween_property(s, "scale", Vector2.ONE * (e3.hud_dog_height / s.texture.get_height()), 0.5)
	fly.tween_property(_hiding_cake, "global_position", slot, 0.5)
	fly.tween_property(_hiding_cake, "scale", Vector2.ONE * 0.4, 0.5)
	fly.tween_property(_hiding_cake, "modulate:a", 0.0, 0.5)
	await fly.finished
	s.visible = false
	_hiding_cake.visible = false
	e3.carry_canela()
	Episode.pulse_map_button(true)
	_shopping = Shopping.IDLE


# --- owner faces ----------------------------------------------------------------------
# Each owner has three complete sprites next to the scene's one:
# <name>_neutral.png (resting), <name>_happy.png (while speaking, and resting
# after a delivery) and <name>_distressed.png (complaining about Canela).
# Each is drawn at the scene sprite's height, whatever its resolution.

## The face the owner goes back to after a line ("happy" once delivered).
var _resting_face := "neutral"
var _faces := {}
var _owner_height := 0.0


func _set_face(face: String) -> void:
	var npc = get_node(owner_path)
	if not npc is Sprite2D:
		return
	if _faces.is_empty():
		var base: String = npc.texture.resource_path
		_owner_height = npc.texture.get_height() * npc.scale.y
		for f in ["neutral", "happy", "distressed"]:
			var path := base.replace("_neutral.", "_%s." % f)
			_faces[f] = load(path) if ResourceLoader.exists(path) else npc.texture
	var tex: Texture2D = _faces.get(face, _faces["neutral"])
	npc.texture = tex
	npc.scale = Vector2.ONE * (_owner_height / tex.get_height())
	npc.offset = Vector2(0, -tex.get_height() / 2.0)


## The owner says a line: happy while speaking (or another face), then back
## to their resting face. Awaitable.
func _say(clip_id: String, face := "happy") -> void:
	_set_face(face)
	await Episode.play_line(clip_id, speaker)
	_set_face(_resting_face)


## A [line, speaker] pair (Canela's trail): through _say when it's this owner's.
func _say_as(clue: Array) -> void:
	if clue[1] == speaker:
		await _say(clue[0])
	else:
		await Episode.play_line(clue[0], clue[1])


# --- owner reactions ------------------------------------------------------------------

func _hop(npc: Node2D) -> void:
	var y := npc.position.y
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	for i in 2:
		t.tween_property(npc, "position:y", y - hop_height, 0.12).set_ease(Tween.EASE_OUT)
		t.tween_property(npc, "position:y", y, 0.14).set_ease(Tween.EASE_IN)


## Turns the owner around (flips the sprite) to face the delivered crate on
## the left counter. Their art faces away from it, so this is a flip.
func _face_crate(npc: Node2D) -> void:
	if npc is Sprite2D:
		npc.flip_h = not npc.flip_h


## Side-to-side tilt around the feet (the sprite's origin), a "no" shake.
func _shake(npc: Node2D) -> void:
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	for i in 3:
		t.tween_property(npc, "rotation", 0.04, 0.09)
		t.tween_property(npc, "rotation", -0.04, 0.18)
	t.tween_property(npc, "rotation", 0.0, 0.09)
