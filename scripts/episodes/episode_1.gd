class_name Episode1Story
extends DeliveryStory
## Episode 1, "Rosa's Birthday". Two rounds of packing and delivering at
## Jorge's stand (DeliveryStory), then the shopping act: Jorge's list, the
## money and the bag, checked back at the stand. Registered as the autoload
## "Ep1", so the state survives scene changes. Also draws the shopping HUD
## (Jorge's list and the money).
##
## Shared machinery (language, voice, the opening card, the carried crate)
## is in the "Episode" autoload; the lines' text is in Phrases.

## The two working rounds from the Episode 1 Story doc. Within a round,
## crates are packed and delivered in this order. Played as written only
## with randomize_content off; otherwise _draw_rounds() draws them by the
## same rules.
const ROUNDS := [
	{"runner": "jorge", "crates": [
		{"shop": "bakery", "fruit": ["apple", "orange"]},
		{"shop": "clothing", "fruit": ["banana", "apple"]},
		{"shop": "beverage", "fruit": ["orange", "banana"]},
	]},
	# Rosa's orders are three fruit: two of one kind ("Dame dos ...") and one other.
	{"runner": "rosa", "crates": [
		{"shop": "beverage", "fruit": ["apple", "apple", "orange"]},
		{"shop": "bakery", "fruit": ["banana", "banana", "apple"]},
		{"shop": "clothing", "fruit": ["orange", "orange", "banana"]},
	]},
]

## The shop owner's thanks for each delivery, naming what's in the crate
## (see DeliveryStory.thanks_lines): every crate either round can draw.
## Round 1: each pair of different fruits. Round 2: each fruit as the pair,
## with each of the others.
const THANKS_LINE := {
	"apple,orange": "th1", "banana,apple": "th2", "orange,banana": "th3",
	"apples,orange": "th4", "bananas,apple": "th5", "oranges,banana": "th6",
	"apples,banana": "th7", "bananas,orange": "th8", "oranges,apple": "th9",
}
const FRUITS := ["apple", "orange", "banana"]

## On the counter: two of each fruit, so a "banana, banana" crate always has
## a distractor next to it.
const COUNTER_ITEMS := ["banana", "banana", "apple", "apple", "orange", "orange"]

## Destination line per shop (doc codes J2-J4), said as a crate comes in
## for packing.
const HANDOFF_LINE := {"bakery": "j2", "clothing": "j3", "beverage": "j4"}
## "Lleva esto a la panadería." etc., said when a packed crate is handed over
## (and replayed by the delivery help on the map).
const TAKE_LINE := {"bakery": "t1", "clothing": "t2", "beverage": "t3"}
## Each character's self-introduction, said the first time you meet them.
const HELLO_LINE := {"jorge": "h1", "rosa": "h2", "baker": "h3", "dress_owner": "h4", "wine_seller": "h5"}
## A shop owner's greeting every time you come back in ("¡Hola!", G1).
const GREETING_LINE := "g1"
## "Pedido número uno." etc., said as each order starts (o1-o6, numbered
## through the day: round 1 is orders 1-3, round 2 orders 4-6).
const ORDER_LINES := ["o1", "o2", "o3", "o4", "o5", "o6"]
## "Dame un plátano." etc. (doc codes J5-J7).
const FRUIT_LINE := {"banana": "j5", "apple": "j6", "orange": "j7"}
## "Dame dos plátanos." etc. for two of the same fruit in one request (every
## round 2 crate starts with a pair).
const FRUIT_PAIR_LINE := {"banana": "j16", "apple": "j17", "orange": "j18"}
## Reactions while packing: right fruit (R1 / R2), wrong fruit (R3).
const PACK_OK := ["r1", "r2"]
const PACK_NO := ["r3"]

## Shopping act. Jorge's list: one item from each shop, in this order.
const LIST_ORDER := ["bakery", "clothing", "beverage"]
## The list as written in the Story doc (with randomize_content off).
const FIXED_LIST := {"bakery": "cake_chocolate", "clothing": "dress_blue", "beverage": "wine_white"}
## What the list can ask for from each shop: anything it sells. Same sketch,
## same price; only the word beside the sketch and Jorge's line change.
const LIST_CHOICES := {
	"bakery": ["cake_chocolate", "cake_strawberry", "cake_lemon"],
	"clothing": ["dress_blue", "dress_red", "dress_yellow"],
	"beverage": ["wine_white", "wine_red"],
}
## Jorge reading each item ("Un pastel de chocolate.", J11-J13, J19-J23).
const LIST_LINE := {
	"cake_chocolate": "j11", "cake_strawberry": "j19", "cake_lemon": "j20",
	"dress_blue": "j12", "dress_red": "j21", "dress_yellow": "j22",
	"wine_white": "j13", "wine_red": "j23",
}
const LIST_SKETCH := {
	"bakery": preload("res://art/props/sketch_cake.png"),
	"clothing": preload("res://art/props/sketch_dress.png"),
	"beverage": preload("res://art/props/sketch_wine_bottle.png"),
}
## "¿Quieres comprar el ...?" per item (doc codes S2-S7, S12, S13).
const ASK_LINE := {
	"cake_chocolate": "s2", "cake_strawberry": "s3", "cake_lemon": "s12",
	"dress_blue": "s4", "dress_red": "s5", "dress_yellow": "s13",
	"wine_white": "s6", "wine_red": "s7",
}
const ITEM_SHOP := {
	"cake_chocolate": "bakery", "cake_strawberry": "bakery", "cake_lemon": "bakery",
	"dress_blue": "clothing", "dress_red": "clothing", "dress_yellow": "clothing",
	"wine_white": "beverage", "wine_red": "beverage",
}
## Both versions in a shop cost the same, so a wrong pick never leaves you short.
const PRICE := {"bakery": 20, "clothing": 50, "beverage": 10}
const PRICE_LINE := {"bakery": "s8", "clothing": "s9", "beverage": "s10"}
const START_MONEY := 80

## Which speaker says which episode line: the clips the dashboard counts and
## generates (audio/<lang>/<speaker>/<id>.mp3).
const SPEAKER_LINES := {
	"jorge": ["h1", "o1", "o2", "o3", "j2", "j3", "j4", "t1", "t2", "t3", "j5", "j6", "j7", "j9", "j10", "j10b", "j11", "j12", "j13", "j19", "j20", "j21", "j22", "j23", "j14", "j15", "r1", "r2", "r3"],
	"rosa": ["h2", "o4", "o5", "o6", "j2", "j3", "j4", "t1", "t2", "t3", "j5", "j6", "j7", "j16", "j17", "j18", "r1", "r2", "r3"],
	"baker": ["h3", "g1", "r1", "s1", "s2", "s3", "s12", "s8", "s11"],
	"dress_owner": ["h4", "g1", "r1", "s1", "s4", "s5", "s13", "s9", "s11"],
	"wine_seller": ["h5", "g1", "r1", "s1", "s6", "s7", "s10", "s11"],
	"you": ["y1", "y1b", "y1c", "y1d", "y1e", "y2"],  # Dialog.YES_TAKES, then No
}

## This play's list: shop -> item id (drawn at each reset).
var shopping_list: Dictionary = FIXED_LIST.duplicate()
var errand_given := false
var money := 0
var bag := {}        # shop id -> item id bought there
var confirmed := {}  # shop id -> true once Jorge has checked it against the list


func _init() -> void:
	episode_number = 1
	fixed_rounds = ROUNDS
	all_rounds = ROUNDS
	thanks_lines = THANKS_LINE
	counter_items = COUNTER_ITEMS
	handoff_lines = HANDOFF_LINE
	take_lines = TAKE_LINE
	item_lines = FRUIT_LINE
	item_pair_lines = FRUIT_PAIR_LINE
	hello_lines = HELLO_LINE
	greeting_line = GREETING_LINE
	order_lines = ORDER_LINES
	pack_ok = PACK_OK
	pack_no = PACK_NO


func _ready() -> void:
	_build_hud()
	reset()  # the first play's draws


## Every owner says every thanks line (any of them can get any crate).
func speaker_lines() -> Dictionary:
	return with_thanks_lines(with_order_lines(SPEAKER_LINES))


## Round 1 (Jorge): each pair of different fruits once, each crate's two in
## a random order. Round 2 (Rosa): each fruit is the pair once ("Dame dos
## ..."), with one of the other two. The shops come in a random order each
## round (DeliveryStory._round).
func _draw_rounds() -> Array:
	var pairs: Array = []
	for i in FRUITS.size():
		for j in range(i + 1, FRUITS.size()):
			pairs.append(shuffled([FRUITS[i], FRUITS[j]]))
	var r2: Array = []
	for f in shuffled(FRUITS):
		r2.append([f, f, pick(FRUITS.filter(func(x): return x != f))])
	return [_round("jorge", shuffled(pairs)), _round("rosa", r2)]


## The rounds, then Jorge's list: one of each shop's items.
func _draw_content() -> void:
	super()
	shopping_list = {}
	for shop in LIST_ORDER:
		shopping_list[shop] = pick(LIST_CHOICES[shop]) if randomize_content else FIXED_LIST[shop]


## Jorge saying the list's item from a shop ("Un vestido azul.").
func list_line(shop: String) -> String:
	return LIST_LINE[shopping_list[shop]]

func reset() -> void:
	errand_given = false
	money = 0
	bag = {}
	confirmed = {}
	super()

func state_vars() -> Array:
	return super() + ["errand_given", "money", "bag", "confirmed"]


## Titles for the review list. Packing doesn't name the shop: that's what
## the player is listening for. A shop is named once they've walked in.
func scene_title(place_id: String) -> String:
	var id := "scene_at"
	var stand := place_id == "produce"
	if is_packing():
		id = "scene_packing" if stand else "scene_at"
	elif is_delivering():
		id = "scene_order_stand" if stand else "scene_order_shop"
	elif is_shopping() and stand:
		id = "ep1_scene_party" if all_confirmed() else ("ep1_scene_check" if errand_given else "ep1_scene_errand")
	elif is_shopping():
		id = "ep1_scene_shopping"
	elif stand:
		id = "ep1_scene_party"
	return UiText.scene(id, Episode.l1(), place_id, order_number(round_idx, crate_idx))


## After round 2: the shopping act.
func _rounds_done() -> void:
	phase = Phase.SHOPPING

func all_confirmed() -> bool:
	for shop in LIST_ORDER:
		if not confirmed.get(shop, false):
			return false
	return true


func debug_text() -> String:
	var s := super()
	if is_shopping():
		s += " · money %d · bag %s · checked %s" % [money, bag, confirmed.keys()]
	return s


## Keys 1 / 2: carrying round 1's / round 2's first crate. 3: the shopping act.
func debug_jumps() -> Array[Callable]:
	return [debug_start_delivery.bind(0), debug_start_delivery.bind(1), debug_start_shopping]


## Debug: skip straight to the shopping act (the 3 key).
func debug_start_shopping() -> void:
	Episode.reset()
	Episode.debug_enter(1)
	round_idx = rounds.size() - 1
	phase = Phase.SHOPPING
	changed.emit()
	Episode.go_to(Episode.PRODUCE_SCENE)


# --- shopping ----------------------------------------------------------------------

## Jorge hands over the money and the list.
func give_errand() -> void:
	errand_given = true
	money = START_MONEY
	changed.emit()


func buy(shop: String, item_id: String) -> void:
	bag[shop] = item_id
	money -= PRICE[shop]
	changed.emit()


## Wrong item: it goes back to its shop and the money comes back.
func return_item(shop: String) -> void:
	if bag.has(shop):
		bag.erase(shop)
		money += PRICE[shop]
	changed.emit()


func confirm(shop: String) -> void:
	confirmed[shop] = true
	changed.emit()


func finish_episode() -> void:
	phase = Phase.DONE
	changed.emit()


# --- shopping HUD --------------------------------------------------------------------
# Jorge's list (three outline sketches; tap one to hear that item again, and
# whatever you bought shows next to it) and the money, shown in the shopping
# act on every screen. Where it sits depends on the screen (set_hud_mode):
#   "top_right"  at Jorge's stand, full size
#   "left"       in the shops, full size (clear of the dress rail and the
#                Sí / No buttons)
#   "inventory"  on the map: put down in the inventory area at the bottom
#                center, the list at half size with the money beside it
# Changing places slides and resizes it.

const LIST_TEXTURE := preload("res://art/props/shopping_list.png")
const MONEY_TEXTURE := preload("res://art/props/money.png")
## Visible part of shopping_list.png (its transparent margins trimmed).
const LIST_REGION := Rect2(365, 109, 785, 1135)

var hud_list_scale := 0.3
var hud_margin := 16.0
var hud_right_y := 12.0
var hud_left_y := 100.0
## Inventory mode (in the inventory bar, centered): the list's scale (relative
## to full size), and the gap between list and money. hud_inventory_bottom is
## no longer used.
var hud_inventory_scale := 0.25
var hud_inventory_bottom := 10.0
var hud_inventory_gap := 14.0
var hud_move_time := 0.4
## Rows inside the list's writing area, in list-display pixels: sketch,
## then its adjective, then whatever was bought.
var hud_row_top := 57.0
var hud_row_height := 81.0
var hud_sketch_x := 46.0
var hud_icon_height := 46.0
var hud_label_x := 76.0
var hud_label_width := 80.0
var hud_label_font_size := 16
var hud_ink_color := Color(0.12, 0.16, 0.42)
var hud_bought_x := 181.0
var hud_bought_height := 36.0

var _hud: Control
var _sketch_buttons := {}
var _bought_icons := {}
var _adjective_labels := {}
var _money_label: Label
var _paper: TextureRect
var _bills: TextureRect
var _hud_mode := "top_right"
var _hud_tween: Tween


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 7
	add_child(layer)
	_hud = Control.new()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.visible = false
	layer.add_child(_hud)

	var list_size := LIST_REGION.size * hud_list_scale
	var paper := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = LIST_TEXTURE
	atlas.region = LIST_REGION
	paper.texture = atlas
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_SCALE
	paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	paper.size = list_size
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(paper)
	_paper = paper

	for i in LIST_ORDER.size():
		var shop: String = LIST_ORDER[i]
		var cy := hud_row_top + hud_row_height * (i + 0.5)
		var b := TextureButton.new()
		b.texture_normal = LIST_SKETCH[shop]
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.size = Vector2(hud_icon_height * 1.3, hud_icon_height)
		b.position = Vector2(hud_sketch_x, cy) - b.size / 2.0
		b.pivot_offset = b.size / 2.0
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func(): play_list_line(shop))
		paper.add_child(b)
		_sketch_buttons[shop] = b

		var word := Label.new()
		word.position = Vector2(hud_label_x, cy - hud_label_font_size * 0.75)
		word.size = Vector2(hud_label_width, hud_label_font_size * 1.5)
		word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		word.add_theme_font_size_override("font_size", hud_label_font_size)
		word.add_theme_color_override("font_color", hud_ink_color)
		word.mouse_filter = Control.MOUSE_FILTER_IGNORE
		word.set_meta(HoverNames.META_TRANSLATE, func():
			return UiText.t("ep1_list_" + shopping_list[shop], Episode.l1()))
		paper.add_child(word)
		_adjective_labels[shop] = word

		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.size = Vector2(hud_bought_height * 1.2, hud_bought_height)
		icon.position = Vector2(hud_bought_x, cy) - icon.size / 2.0
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		paper.add_child(icon)
		_bought_icons[shop] = icon

	var bills := TextureRect.new()
	bills.texture = MONEY_TEXTURE
	bills.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bills.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bills.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bills.size = Vector2(90, 54)
	bills.position = Vector2(0, list_size.y + 6)
	bills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(bills)
	_bills = bills
	_money_label = Label.new()
	_money_label.position = Vector2(98, list_size.y + 12)
	_money_label.add_theme_font_size_override("font_size", 30)
	_money_label.add_theme_color_override("font_color", Color(0.2, 0.35, 0.15))
	_money_label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.9))
	_money_label.add_theme_constant_override("outline_size", 6)
	_hud.add_child(_money_label)

	changed.connect(_update_hud)
	Episode.language_changed.connect(_update_hud)
	_update_hud()
	_apply_hud_layout(false)


func _update_hud() -> void:
	if _hud == null:
		return
	_hud.visible = is_shopping() and errand_given
	for shop in LIST_ORDER:
		var item: String = bag.get(shop, "")
		_bought_icons[shop].texture = Episode.item_texture(item) if item != "" else null
		_adjective_labels[shop].text = UiText.t("ep1_list_" + shopping_list[shop], Episode.language)
	_money_label.text = str(money)


## "top_right", "left" or "inventory" (see the top of this section). Each
## place scene sets its own on _ready; the HUD slides there when visible.
func set_hud_mode(mode: String) -> void:
	if mode == _hud_mode:
		return
	_hud_mode = mode
	_apply_hud_layout(_hud != null and _hud.visible)


## Where the HUD's parts go in the current mode: HUD position, list scale,
## bills position and money label position (the last two inside the HUD).
func _hud_layout() -> Dictionary:
	var full := LIST_REGION.size * hud_list_scale
	if _hud_mode == "inventory":
		var list := full * hud_inventory_scale
		var bills_pos := Vector2(list.x + hud_inventory_gap, list.y - 54.0)
		var width := bills_pos.x + 98.0 + 60.0
		return {
			"pos": Vector2(640.0 - width / 2.0, Episode.bar_center_y() - list.y / 2.0),
			"scale": hud_inventory_scale,
			"bills": bills_pos,
			"label": bills_pos + Vector2(98, 6),
		}
	var pos := Vector2(hud_margin, hud_left_y) if _hud_mode == "left" else Vector2(1280 - hud_margin - full.x, hud_right_y)
	return {"pos": pos, "scale": 1.0, "bills": Vector2(0, full.y + 6), "label": Vector2(98, full.y + 12)}


func _apply_hud_layout(animate: bool) -> void:
	if _hud == null:
		return
	var l := _hud_layout()
	if _hud_tween:
		_hud_tween.kill()
	if not animate:
		_hud.position = l["pos"]
		_paper.scale = Vector2.ONE * l["scale"]
		_bills.position = l["bills"]
		_money_label.position = l["label"]
		return
	_hud_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_hud_tween.tween_property(_hud, "position", l["pos"], hud_move_time)
	_hud_tween.tween_property(_paper, "scale", Vector2.ONE * l["scale"], hud_move_time)
	_hud_tween.tween_property(_bills, "position", l["bills"], hud_move_time)
	_hud_tween.tween_property(_money_label, "position", l["label"], hud_move_time)


## Hides (or shows again) a row's bought-item icon, while the item flies in.
func show_bought_icon(shop: String, on: bool) -> void:
	_bought_icons[shop].modulate.a = 1.0 if on else 0.0


## Screen position of a list row's "bought" slot, for items flying in or out.
func list_slot_position(shop: String) -> Vector2:
	var icon: Control = _bought_icons[shop]
	return icon.get_global_rect().get_center()

func list_sketch_position(shop: String) -> Vector2:
	return _sketch_buttons[shop].get_global_rect().get_center()

## Money's screen position (for the bills flying in at the errand).
func money_position() -> Vector2:
	var l := _hud_layout()
	return l["pos"] + l["bills"] + Vector2(45, 27)

func list_position() -> Vector2:
	var l := _hud_layout()
	return l["pos"] + LIST_REGION.size * hud_list_scale * l["scale"] / 2.0


## One hop of a sketch on the list (when Jorge reads that item).
func hop_sketch(shop: String) -> void:
	var b: Control = _sketch_buttons[shop]
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(b, "scale", Vector2.ONE * 1.35, 0.15).set_ease(Tween.EASE_OUT)
	t.tween_property(b, "scale", Vector2.ONE, 0.2).set_ease(Tween.EASE_IN)


## Tapping a sketch replays Jorge saying that item.
func play_list_line(shop: String) -> void:
	hop_sketch(shop)
	await Episode.play_line(list_line(shop), "jorge")
