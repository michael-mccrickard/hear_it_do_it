class_name Episode3Story
extends DeliveryStory
## Episode 3, "El concurso de pasteles" (Episode 3 Story doc). The opening
## card is a note from Jorge: today is the cake contest, go to the bakery.
## Then three orders, one per shop owner (DeliveryStory, one round): at the
## shop the owner is making their contest cake and hands over a talking
## shopping list (blank numbered lines; tap one to hear that item in the
## owner's voice). Back at Jorge's, self-service (nobody there): pick the
## items off the rack into the crate; wrong ones go back. The full crate is
## carried to the owner, the fruit goes onto their cake, they pay, and send
## you to the next owner; the last one sends you to Rosa at the park. Then
## the contest: Rosa judges, and for each medal (bronze, silver, gold) she
## describes the winning cake in three clips; the player pins the medal on
## the right one of twelve cakes. Then the twist: Canela runs off with the
## gold-medal cake, Gabriel says where she went, and the player brings her
## back from that shop. Quantities, cakes, table order and the hiding place
## are drawn at each reset (_draw_content). Registered as the autoload "Ep3". Also
## draws the shopping list and money, and the medal and the dog on its
## leash, in the HUD.

## The three orders, in order. `line` is the whole order in the owner's
## voice ("Necesito dos limones y una caja de fresas."); `items` are [item
## id, count], one numbered line on the list each; `cake` is the owner's contest entry on their
## counter (CAKES), which gets its topping when the order is delivered (it's
## also the one that wins their medal); `thanks` names the fruit; `next`
## sends you on to the next owner.
##
## These are the Story doc's quantities (played with randomize_content off).
## Otherwise each item is drawn as 1 or 2 (orders), and the order and thanks
## lines are the versions for those numbers: `line` + "_" + the quantities
## in order ("e3_n2_121"), `thanks` + "_" + the number of `thanks_by` (the
## only item whose number changes the words: "el limón" / "los limones").
## A version that matches the doc's numbers keeps the plain id.
const ORDERS := [
	{"shop": "bakery", "owner": "baker", "cake": 3, "thanks": "e3_tk1", "thanks_by": "lemon", "next": "e3_g1",
		"line": "e3_n1", "items": [["lemon", 2], ["strawberry_box", 1]]},
	{"shop": "clothing", "owner": "dress_owner", "cake": 1, "thanks": "e3_tk2", "thanks_by": "lemon", "next": "e3_g2",
		"line": "e3_n2", "items": [["cherry_bag", 1], ["strawberry_box", 1], ["lemon", 1]]},
	{"shop": "beverage", "owner": "wine_seller", "cake": 2, "thanks": "e3_tk3", "thanks_by": "pear", "next": "e3_g3",
		"line": "e3_n3", "items": [["strawberry_box", 2], ["pear", 1], ["cherry_bag", 1]]},
]
## Each owner pays this for their order (pesos; not spoken).
const PAY := 30
## The stand item a cake topping comes from (it leaves the crate on delivery).
const TOPPING_ITEM := {"lemon": "lemon", "cherry": "cherry_bag", "strawberry": "strawberry_box", "pear": "pear"}
## An owner's greeting when you're back with their order (H1).
const HELLO_AGAIN_LINE := "e3_h1"
## The owner's "Estoy haciendo mi pastel para el concurso." (C1), before the list.
const CAKE_LINE := "e3_c1"
## The stand sells strawberries by the box and cherries by the bag
## ("una bolsa de cerezas"); lemons and pears singly. The red apple and banana are
## lookalikes, never ordered.
const COUNTER_ITEMS := ["strawberry_box", "cherry_bag", "lemon", "pear", "apple", "banana"]

# --- the contest ------------------------------------------------------------------

## Rosa at the park: "¡Mira! ¡Qué pasteles tan bonitos!" (Q0).
const ARRIVE_LINE := "e3_q0"
## "¿Cuál pastel es?" (B2), after the clues.
const FIND_LINE := "e3_b2"
## "No, ese no." (X1), then the first clue the wrong cake fails.
const WRONG_CAKE_LINE := "e3_x1"

## The description clips (D1-D8): Rosa builds every description from these.
const FLAVOR_LINE := {"chocolate": "e3_d9", "strawberry": "e3_d10", "lemon": "e3_d11"}
const SIZE_LINE := {"small": "e3_d4", "big": "e3_d5"}
const TOPPING_LINE := {"strawberry": "e3_d6", "cherry": "e3_d7", "lemon": "e3_d8"}

## What a drawn cake can be.
const FLAVORS := ["chocolate", "strawberry", "lemon"]
const SIZES := ["small", "big"]
const TOPPINGS := ["strawberry", "cherry", "lemon", "pear"]

## The twelve cakes, by their number in the doc's cake table (played with
## randomize_content off; otherwise drawn into `cakes`, see _draw_contest). `baker` is the
## owner's speaker id. Pears only ever go on a near-miss, so there's no
## "Tiene peras." line.
const CAKES := {
	1: {"flavor": "lemon", "size": "big", "topping": "cherry", "baker": "dress_owner"},
	2: {"flavor": "chocolate", "size": "big", "topping": "strawberry", "baker": "wine_seller"},
	3: {"flavor": "strawberry", "size": "small", "topping": "lemon", "baker": "baker"},
	4: {"flavor": "lemon", "size": "small", "topping": "cherry", "baker": "wine_seller"},
	5: {"flavor": "chocolate", "size": "big", "topping": "cherry", "baker": "baker"},
	6: {"flavor": "lemon", "size": "big", "topping": "lemon", "baker": "baker"},
	7: {"flavor": "chocolate", "size": "small", "topping": "strawberry", "baker": "dress_owner"},
	8: {"flavor": "strawberry", "size": "big", "topping": "strawberry", "baker": "baker"},
	9: {"flavor": "strawberry", "size": "big", "topping": "lemon", "baker": "dress_owner"},
	10: {"flavor": "chocolate", "size": "small", "topping": "lemon", "baker": "wine_seller"},
	11: {"flavor": "strawberry", "size": "small", "topping": "pear", "baker": "wine_seller"},
	12: {"flavor": "lemon", "size": "small", "topping": "strawberry", "baker": "dress_owner"},
}
## The bakers behind the table, left to right: Gabriel, Carlos, Julia.
const BAKERS := ["baker", "wine_seller", "dress_owner"]
## The medals in the order Rosa gives them: the place line (L1-L3), the
## winning cake, her praise when it's found (Q1-Q3), and the four cakes on
## the table for that medal, left to right: the winner and three
## near-misses. Each cake is on the table once. This is the doc's version;
## the game plays `medals`, drawn at each reset (_draw_contest).
##   Bronze (strawberry, small, lemons): 12 swaps flavor and topping, 9 is
##     big, 11 has pears.
##   Silver (chocolate, big, strawberries): 7 is small, 10 is small with
##     lemons, 8 is strawberry.
##   Gold (lemon, big, cherries): 5 is chocolate, 6 has lemons, 4 is small.
const MEDALS := [
	{"metal": "bronze", "place_line": "e3_l1", "cake": 3, "praise": "e3_q1", "table": [12, 9, 3, 11]},
	{"metal": "silver", "place_line": "e3_l2", "cake": 2, "praise": "e3_q2", "table": [7, 2, 10, 8]},
	{"metal": "gold", "place_line": "e3_l3", "cake": 1, "praise": "e3_q3", "table": [5, 6, 4, 1]},
]
const MEDAL_COLOR := {
	"gold": Color(0.95, 0.76, 0.2), "silver": Color(0.78, 0.8, 0.84), "bronze": Color(0.78, 0.5, 0.28),
}

## The twist: Julia's "¡Mira! ¡El pastel se fue!" (W1), Rosa's "¿Canela?
## ¿Dónde está Canela?" (Episode 2's K1), Gabriel's "¿Buscas a Canela?" (S4)
## and "Se fue a ..." (Episode 2's V1-V3, his recordings): where Canela
## hides, drawn at each reset (trail_shop); the clothing store in the doc.
const STOLEN_LINE := "e3_w1"
const LOST_LINE := "e2_k1"
const ASK_LINE := "e3_s4"
const FIXED_TRAIL_SHOP := "clothing"
const HIDE_LINE := {"bakery": "e2_v1", "clothing": "e2_v2", "beverage": "e2_v3"}
## Rosa, after Gabriel's clue: "Por favor, trae a Canela de vuelta." (K5).
const BRING_BACK_LINE := "e3_k5"
## The end: Rosa's "¡Canela!" (K4), Julia's "¡Qué perro tan malo!" (M4).
const FOUND_LINE := "e2_k4"
const BAD_DOG_LINE := "e2_m4"

## Which speaker says which line (the g/s/r/y and e2_ ones are already
## recorded). Nobody speaks at the stand: it's self-service.
const NOTE_LINE := "e3_note"  # Jorge (the card's note): Hoy es el concurso de pasteles. Por favor, ve a la panadería ahora.

const SPEAKER_LINES := {
	"jorge": [NOTE_LINE],
	"rosa": ["e3_q0", "e3_l1", "e3_l2", "e3_l3", "e3_b2", "e3_d9", "e3_d10", "e3_d11", "e3_d4", "e3_d5",
		"e3_d6", "e3_d7", "e3_d8", "e3_x1", "e3_q1", "e3_q2", "e3_q3", "e2_k1", "e3_k5", "e2_k4"],
	"baker": ["g1", "e3_h1", "e3_c1", "e3_n1", "e3_tk1", "e3_g1", "s1", "r1", "e3_s4", "e2_v1", "e2_v2", "e2_v3", "s11"],
	"dress_owner": ["g1", "e3_h1", "e3_c1", "e3_n2", "e3_tk2", "e3_g2", "s1", "r1", "e3_w1", "e2_m4"],
	"wine_seller": ["g1", "e3_h1", "e3_c1", "e3_n3", "e3_tk3", "e3_g3", "s1", "r1"],
	"you": ["y1", "y1b", "y1c", "y1d", "y1e", "y2"],  # Dialog.YES_TAKES, then No
}

## This play's draws (see _draw_content): the orders with their quantities
## and lines, the cakes, the medals (table order, praise) and where Canela
## hides.
var orders: Array = ORDERS.duplicate(true)
var cakes: Dictionary = CAKES.duplicate(true)
var medals: Array = MEDALS.duplicate(true)
var trail_shop := FIXED_TRAIL_SHOP

## True once the current order's owner has handed over their list.
var list_given := false
## What's in the crate so far for the current order: item id -> count.
## Kept if you leave the stand halfway (the crate waits on the counter).
var packed := {}
## Pesos earned from deliveries.
var money := 0
## True once Rosa has welcomed you to the contest (Q0).
var contest_begun := false
## The medal Rosa is on (0 bronze, 1 silver, 2 gold; 3 = all pinned).
var medal_idx := 0
## True while that medal is in the inventory bar (she has given it).
var medal_in_hand := false
## Canela ran off with the gold-medal cake.
var stolen := false
## Gabriel has said where she went.
var trail_told := false
## Canela is on her leash (with the cake), heading back to the park.
var canela_carried := false
var found := false


func _init() -> void:
	episode_number = 3
	var crates: Array = []
	for o in ORDERS:
		var fruit: Array = []
		for it in o["items"]:
			for n in it[1]:
				fruit.append(it[0])
		crates.append({"shop": o["shop"], "fruit": fruit})
	all_rounds = [{"runner": "", "crates": crates}]
	counter_items = COUNTER_ITEMS


func _ready() -> void:
	_build_hud()
	reset()  # the first play's draws


func intro_note() -> String:
	return "ep3_intro_note"

## Jorge reads his note when the card opens.
func intro_note_line() -> Array:
	return [NOTE_LINE, "jorge"]

## Every version of each owner's order and thanks (any can be drawn).
func speaker_lines() -> Dictionary:
	var out := SPEAKER_LINES.duplicate(true)
	for o in ORDERS:
		for q in _quantity_codes(o["items"].size()):
			var id: String = _line_for(o, q)
			if not id in out[o["owner"]]:
				out[o["owner"]].append(id)
		for n in [1, 2]:
			var id: String = _thanks_for(o, n)
			if not id in out[o["owner"]]:
				out[o["owner"]].append(id)
	return out

## START on the opening card: the card goes and the map is ready (the note
## says where to go).
func start() -> void:
	Episode.go_to(Episode.TOWN_SCENE)

## Everyone already knows you.
func starting_met() -> Dictionary:
	return {"baker": true, "dress_owner": true, "wine_seller": true}

func reset() -> void:
	list_given = false
	packed = {}
	money = 0
	contest_begun = false
	medal_idx = 0
	medal_in_hand = false
	stolen = false
	trail_told = false
	canela_carried = false
	found = false
	super()

func state_vars() -> Array:
	return super() + ["list_given", "packed", "money", "contest_begun", "medal_idx", "medal_in_hand",
			"stolen", "trail_told", "canela_carried", "found"]


func scene_title(place_id: String) -> String:
	if is_packing() and place_id != "produce" and not list_given and delivery_target() == place_id:
		return _title("ep3_scene_list")
	if not is_contest():
		return super(place_id)
	if place_id != "park":
		var hunting := stolen and trail_told and not canela_carried
		return _title("scene_search" if hunting else "scene_at", place_id)
	if canela_carried:
		return _title("ep3_scene_back")
	if stolen:
		return _title("ep3_scene_stolen")
	if not contest_begun:
		return _title("ep3_scene_contest")
	return _title("ep3_scene_surprise" if all_medals_pinned() else "ep3_scene_" + current_medal()["metal"])


func settle_hud() -> void:
	_medal.scale = Vector2.ONE
	_medal.position = medal_slot_position() - _medal.size / 2.0
	_apply_list_layout(false)


## After round 2: the contest (it starts when you get back to the stand).
func _rounds_done() -> void:
	phase = Phase.CONTEST


# --- random draws ---------------------------------------------------------------------

## The orders' quantities, the cakes and medals, and where Canela hides;
## then the one round of crates from the orders.
func _draw_content() -> void:
	_draw_orders()
	_draw_contest()
	trail_shop = pick(HIDE_LINE.keys()) if randomize_content else FIXED_TRAIL_SHOP
	var crates: Array = []
	for o in orders:
		var fruit: Array = []
		for it in o["items"]:
			for n in it[1]:
				fruit.append(it[0])
		crates.append({"shop": o["shop"], "fruit": fruit})
	all_rounds = [{"runner": "", "crates": crates}]


## Each item 1 or 2, with the matching order and thanks lines.
func _draw_orders() -> void:
	orders = []
	for o in ORDERS:
		var d: Dictionary = o.duplicate(true)
		if randomize_content:
			for it in d["items"]:
				it[1] = rng.randi_range(1, 2)
		d["line"] = _line_for(o, _quantity_code(d))
		d["thanks"] = _thanks_for(o, _count_of(d, o["thanks_by"]))
		orders.append(d)


## The quantities of an order's items, in order: "121".
static func _quantity_code(o: Dictionary) -> String:
	return "".join(PackedStringArray(o["items"].map(func(it): return str(it[1]))))


static func _count_of(o: Dictionary, kind: String) -> int:
	for it in o["items"]:
		if it[0] == kind:
			return it[1]
	return 0


## Every quantity code for n items, 1 or 2 each ("11", "12", "21", "22").
static func _quantity_codes(n: int) -> Array:
	var out: Array = [""]
	for i in n:
		var next: Array = []
		for c in out:
			next.append(c + "1")
			next.append(c + "2")
		out = next
	return out


## The order line for quantities `code` (the doc's own numbers: the plain id).
static func _line_for(o: Dictionary, code: String) -> String:
	return o["line"] if code == _quantity_code(o) else "%s_%s" % [o["line"], code]


## The thanks for `n` of the order's thanks_by item.
static func _thanks_for(o: Dictionary, n: int) -> String:
	return o["thanks"] if n == _count_of(o, o["thanks_by"]) else "%s_%d" % [o["thanks"], n]


## The contest: each medal's winner, three near-misses (one wrong in flavor,
## one in size, one in topping, like Episode 2's dogs), the four in a random
## order on the table, and the praise. A winner's topping is the fruit its
## owner ordered, so it stays; bronze and silver get a random flavor and
## size. The gold cake stays as drawn in its art (Canela runs off with it:
## dog_with_winning_cake.png, cake_mess_winner.png).
func _draw_contest() -> void:
	cakes = CAKES.duplicate(true)
	medals = MEDALS.duplicate(true)
	if not randomize_content:
		return
	var choices := {"flavor": FLAVORS, "size": SIZES, "topping": TOPPINGS}
	var next_id := 1
	for m in medals:
		next_id = maxi(next_id, m["cake"] + 1)
	for m in medals:
		var w: Dictionary = cakes[m["cake"]]
		if m["metal"] != "gold":
			w["flavor"] = pick(FLAVORS)
			w["size"] = pick(SIZES)
		var table: Array = [m["cake"]]
		for field in ["flavor", "size", "topping"]:
			var c: Dictionary = w.duplicate()
			c[field] = pick(choices[field].filter(func(x): return x != w[field]))
			c["baker"] = pick(BAKERS)
			cakes[next_id] = c
			table.append(next_id)
			next_id += 1
		m["table"] = shuffled(table)
	# "¡Qué pastel tan grande!" only for a big cake (gold always is).
	var praise: Array = MEDALS.map(func(m): return m["praise"])
	for attempt in 50:
		var p := shuffled(praise)
		var ok := true
		for i in medals.size():
			if p[i] == "e3_q2" and cakes[medals[i]["cake"]]["size"] != "big":
				ok = false
		if ok:
			for i in medals.size():
				medals[i]["praise"] = p[i]
			break


## Gabriel's "Se fue a ..." for where Canela hides: [line, speaker].
func trail_line() -> Array:
	return [HIDE_LINE[trail_shop], "baker"]


# --- map help ----------------------------------------------------------------------
# The orders: points at the owner whose list you need (replaying the last
# owner's "Ve a ver a ..."), then at the stand, then back at the owner with
# the crate. The contest: points at the park (Carlos's "Ve a ver a Rosa en el
# parque.") until you get there; the twist: points at the clothing store
# (Gabriel's "Se fue a la tienda de ropa.") until Canela is on her leash.

func help_active() -> bool:
	if is_packing() or is_delivering():
		return true
	if not is_contest():
		return false
	if not contest_begun:
		return true
	return stolen and trail_told and not canela_carried

func help_target() -> String:
	if is_delivering():
		return delivery_target()
	if is_packing():
		return "produce" if list_given else delivery_target()
	return "park" if not contest_begun else trail_shop

func help_line() -> Array:
	if is_packing() and not list_given and crate_idx > 0:
		var prev: Dictionary = orders[crate_idx - 1]
		return [prev["next"], prev["owner"]]
	if is_packing() or is_delivering():
		return []
	if not contest_begun:
		var last: Dictionary = orders[orders.size() - 1]
		return [last["next"], last["owner"]]
	return trail_line()


# --- queries -------------------------------------------------------------------------

func is_contest() -> bool:
	return phase == Phase.CONTEST

## True while the shop owners are at the park (the contest and the twist).
func owners_away() -> bool:
	return is_contest() or is_done()

func current_medal() -> Dictionary:
	return medals[mini(medal_idx, medals.size() - 1)]

func all_medals_pinned() -> bool:
	return medal_idx >= medals.size()

## The medal pinned on a cake ("" for none).
func medal_on(cake: int) -> String:
	for i in mini(medal_idx, medals.size()):
		if medals[i]["cake"] == cake:
			return medals[i]["metal"]
	return ""

## Rosa's three clues for a cake: flavor, size, topping.
func description(cake: int) -> Array:
	var c: Dictionary = cakes[cake]
	return [FLAVOR_LINE[c["flavor"]], SIZE_LINE[c["size"]], TOPPING_LINE[c["topping"]]]

## The first clue of the current winner that `cake` doesn't match (flavor,
## size, topping), or "" if it is the winner.
func fails_line(cake: int) -> String:
	var want: Dictionary = cakes[current_medal()["cake"]]
	var got: Dictionary = cakes[cake]
	if got["flavor"] != want["flavor"]:
		return FLAVOR_LINE[want["flavor"]]
	if got["size"] != want["size"]:
		return SIZE_LINE[want["size"]]
	if got["topping"] != want["topping"]:
		return TOPPING_LINE[want["topping"]]
	return ""

## Which of the three clue fields a line is ("flavor", "size", "topping").
func clue_field(line: String) -> String:
	if line in FLAVOR_LINE.values():
		return "flavor"
	if line in SIZE_LINE.values():
		return "size"
	return "topping"

## True if `cake` matches the current winner on the clue `line` names.
func matches_clue(cake: int, line: String) -> bool:
	var f := clue_field(line)
	return cakes[cake][f] == cakes[current_medal()["cake"]][f]


# --- flow ------------------------------------------------------------------------------

# --- orders ----------------------------------------------------------------------------

func current_order() -> Dictionary:
	return orders[mini(crate_idx, orders.size() - 1)]

## The order a shop's owner gives (-1 if none).
func order_index(shop: String) -> int:
	for i in orders.size():
		if orders[i]["shop"] == shop:
			return i
	return -1

## True once a shop's order has been delivered (its cake has its topping).
func order_delivered(shop: String) -> bool:
	var i := order_index(shop)
	return i >= 0 and (i < crate_idx or not (is_packing() or is_delivering()))

## How many more of an item the current order needs.
func still_needed(kind: String) -> int:
	var want := 0
	for it in current_order()["items"]:
		if it[0] == kind:
			want += it[1]
	return want - packed.get(kind, 0)

func order_complete() -> bool:
	for it in current_order()["items"]:
		if still_needed(it[0]) > 0:
			return false
	return true

## The crate's contents so far, as item ids (for rebuilding it).
func packed_list() -> Array:
	var out: Array = []
	for it in current_order()["items"]:
		for n in packed.get(it[0], 0):
			out.append(it[0])
	return out

## The thanks for the crate being delivered (TK1-TK3).
func delivery_thanks_line() -> String:
	return current_order()["thanks"]

func give_list() -> void:
	list_given = true
	help.level = 0
	changed.emit()

## An item went into the crate.
func pack(kind: String) -> void:
	packed[kind] = packed.get(kind, 0) + 1
	changed.emit()

## Delivered: on to the next order (or, after the last, the contest).
func deliver_correct() -> void:
	list_given = false
	packed = {}
	super()

func pay() -> void:
	money += PAY
	changed.emit()

func begin_contest() -> void:
	contest_begun = true
	help.level = 0
	changed.emit()

func give_medal() -> void:
	medal_in_hand = true
	changed.emit()

## The medal in hand was pinned on the right cake: on to the next.
func pin_medal() -> void:
	medal_in_hand = false
	medal_idx += 1
	changed.emit()

func steal_cake() -> void:
	stolen = true
	changed.emit()

func tell_trail() -> void:
	trail_told = true
	help.level = 0
	changed.emit()

func carry_canela() -> void:
	canela_carried = true
	changed.emit()

func find_canela() -> void:
	found = true
	canela_carried = false
	phase = Phase.DONE
	changed.emit()


## Keys 1 / 2: on the map, about to fetch the bakery's / the clothing
## store's order. 3: the contest.
func debug_jumps() -> Array[Callable]:
	return [debug_start_order.bind(0), debug_start_order.bind(1), debug_start_contest]


## Debug: on the map, about to fetch order `k` (the 1 / 2 keys: the
## bakery's, or the clothing store's with the bakery's delivered).
func debug_start_order(k: int) -> void:
	Episode.reset()
	Episode.debug_enter(3)
	crate_idx = k
	money = PAY * k
	changed.emit()
	Episode.go_to(Episode.TOWN_SCENE)


## Debug: skip to the contest, on the map with the orders done (the 3 key).
func debug_start_contest() -> void:
	Episode.reset()
	Episode.debug_enter(3)
	crate_idx = 0
	money = PAY * ORDERS.size()
	phase = Phase.CONTEST
	changed.emit()
	Episode.go_to(Episode.TOWN_SCENE)


# --- shopping list and money HUD ----------------------------------------------------------
# While an order is on, the owner's list: a speaker button at the top (tap:
# the whole order in the owner's voice) and one blank numbered line per item;
# a packed line gets a check mark and the item's picture. Where it sits depends on the
# screen (set_hud_mode): "top_right" at the stand, "left" in a shop (both at
# hud_display_scale), "inventory" on the map (in the bar). The money earned
# goes straight into the inventory bar with the first payment and stays
# there (money_bar_position), its total going up.

const LIST_TEXTURE := preload("res://art/props/shopping_list.png")
const MONEY_TEXTURE := preload("res://art/props/money.png")
## Visible part of shopping_list.png (its transparent margins trimmed).
const LIST_REGION := Rect2(365, 109, 785, 1135)

var hud_list_scale := 0.3
var hud_margin := 16.0
var hud_right_y := 12.0
var hud_left_y := 100.0
var hud_inventory_scale := 0.25
## The list's size at the stand and in the shops (1 = Episode 1's list size).
var hud_display_scale := 0.75
## The money in the inventory bar: the bills' top-left corner (screen).
var money_bar_position := Vector2(780, 0)
var hud_inventory_gap := 14.0
var hud_move_time := 0.4
## Rows inside the list's writing area, in list-display pixels.
var hud_row_top := 57.0
var hud_row_height := 64.0
var hud_number_x := 22.0
var hud_speaker_x := 78.0
var hud_item_x := 150.0
var hud_icon_size := 40.0
var hud_font_size := 26
var hud_ink_color := Color(0.12, 0.16, 0.42)

var _list_root: Control
var _paper: TextureRect
var _rows: Array = []  # [{number, check, icon}]
var _speaker: Control  # plays the whole order
var _bills: TextureRect
var _money_label: Label
var _list_tween: Tween


## A speaker (play) glyph or a check mark, drawn in ink.
class InkIcon:
	extends Control
	var kind := "speaker"
	var ink := Color(0.12, 0.16, 0.42)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if kind == "check":
			draw_polyline(PackedVector2Array([Vector2(w * 0.12, h * 0.55), Vector2(w * 0.4, h * 0.85),
				Vector2(w * 0.9, h * 0.15)]), Color(0.15, 0.55, 0.2), maxf(3.0, w * 0.12), true)
			return
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.08, h * 0.35), Vector2(w * 0.3, h * 0.35),
			Vector2(w * 0.55, h * 0.12), Vector2(w * 0.55, h * 0.88), Vector2(w * 0.3, h * 0.65),
			Vector2(w * 0.08, h * 0.65)]), ink)
		for r in [0.18, 0.32]:
			draw_arc(Vector2(w * 0.55, h * 0.5), w * r + w * 0.08, -0.8, 0.8, 12, ink, maxf(2.0, w * 0.06), true)


func _build_list_hud(layer: CanvasLayer) -> void:
	_list_root = Control.new()
	_list_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_root.visible = false
	layer.add_child(_list_root)
	var atlas := AtlasTexture.new()
	atlas.atlas = LIST_TEXTURE
	atlas.region = LIST_REGION
	_paper = TextureRect.new()
	_paper.texture = atlas
	_paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paper.stretch_mode = TextureRect.STRETCH_SCALE
	_paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_paper.size = LIST_REGION.size * hud_list_scale
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_root.add_child(_paper)
	# The speaker button on the first line; the items on the lines below it.
	_speaker = InkIcon.new()
	_speaker.ink = hud_ink_color
	_speaker.size = Vector2(hud_icon_size, hud_icon_size) * 1.2
	_speaker.position = Vector2(_paper.size.x / 2.0, hud_row_top + hud_row_height * 0.5) - _speaker.size / 2.0
	_speaker.pivot_offset = _speaker.size / 2.0
	_speaker.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_speaker.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			play_list())
	_paper.add_child(_speaker)
	for i in 3:
		var cy := hud_row_top + hud_row_height * (i + 1.5)
		var num := Label.new()
		num.text = "%d." % (i + 1)
		num.position = Vector2(hud_number_x, cy - hud_font_size * 0.75)
		num.add_theme_font_size_override("font_size", hud_font_size)
		num.add_theme_color_override("font_color", hud_ink_color)
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_paper.add_child(num)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.size = Vector2(hud_icon_size, hud_icon_size)
		icon.position = Vector2(hud_speaker_x, cy) - icon.size / 2.0
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_paper.add_child(icon)
		var check := InkIcon.new()
		check.kind = "check"
		check.size = Vector2(hud_icon_size * 0.8, hud_icon_size * 0.8)
		check.position = Vector2(hud_speaker_x + hud_icon_size * 0.9, cy) - check.size / 2.0
		check.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_paper.add_child(check)
		_rows.append({"check": check, "icon": icon, "number": num})
	_bills = TextureRect.new()
	_bills.texture = MONEY_TEXTURE
	_bills.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bills.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bills.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bills.size = Vector2(90, 54)
	_bills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_bills)
	_money_label = Label.new()
	_money_label.add_theme_font_size_override("font_size", 30)
	_money_label.add_theme_color_override("font_color", Color(0.2, 0.35, 0.15))
	_money_label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.9))
	_money_label.add_theme_constant_override("outline_size", 6)
	layer.add_child(_money_label)
	_bills.position = money_slot() - _bills.size / 2.0
	_money_label.position = _bills.position + Vector2(_bills.size.x + 8, 6)
	_apply_list_layout(false)


func _update_list_hud() -> void:
	var ordering := is_packing() or is_delivering()
	_list_root.visible = ordering and list_given
	var items: Array = current_order()["items"] if ordering else []
	for i in _rows.size():
		var r: Dictionary = _rows[i]
		var on := i < items.size()
		r["number"].visible = on
		var done := on and (is_delivering() or still_needed(items[i][0]) <= 0)
		r["check"].visible = done
		r["icon"].visible = done
		if done:
			r["icon"].texture = Items.texture(items[i][0])
	_bills.visible = money > 0
	_money_label.visible = money > 0
	_money_label.text = str(money)


## Where the list HUD's parts go in the current mode.
func _list_layout() -> Dictionary:
	var full := LIST_REGION.size * hud_list_scale
	if _hud_mode == "inventory":
		var list := full * hud_inventory_scale
		return {"pos": Vector2(470.0, Episode.bar_center_y() - list.y / 2.0), "scale": hud_inventory_scale}
	if _hud_mode == "left":
		return {"pos": Vector2(hud_margin, hud_left_y), "scale": hud_display_scale}
	return {"pos": Vector2(1280 - hud_margin - full.x * hud_display_scale, hud_right_y), "scale": hud_display_scale}


func _apply_list_layout(animate: bool) -> void:
	if _list_root == null:
		return
	var l := _list_layout()
	if _list_tween:
		_list_tween.kill()
	if not animate:
		_list_root.position = l["pos"]
		_paper.scale = Vector2.ONE * l["scale"]
		return
	_list_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_list_tween.tween_property(_list_root, "position", l["pos"], hud_move_time)
	_list_tween.tween_property(_paper, "scale", Vector2.ONE * l["scale"], hud_move_time)


## Screen center of the list / the money (for things flying in).
func list_position() -> Vector2:
	var l := _list_layout()
	return l["pos"] + LIST_REGION.size * hud_list_scale * l["scale"] / 2.0

func money_position() -> Vector2:
	return money_slot()

## Center of the money's spot in the inventory bar.
func money_slot() -> Vector2:
	return Vector2(money_bar_position.x + 45, Episode.bar_center_y())


## The owner hands over the list: it flies from `from` (screen) to its spot.
func fly_list_in(from: Vector2) -> void:
	give_list()
	var l := _list_layout()
	if _list_tween:
		_list_tween.kill()
	_list_root.position = from - LIST_REGION.size * hud_list_scale * 0.15
	_paper.scale = Vector2.ONE * 0.3
	_list_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_list_tween.tween_property(_list_root, "position", l["pos"], 0.6)
	_list_tween.tween_property(_paper, "scale", Vector2.ONE * l["scale"], 0.6)
	await _list_tween.finished


## Money flies from `from` (screen) into the HUD, and the total goes up.
func fly_money_in(from: Vector2) -> void:
	var serial: int = Episode.reset_serial
	var bills := TextureRect.new()
	bills.texture = MONEY_TEXTURE
	bills.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bills.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bills.size = Vector2(90, 54)
	bills.position = from - bills.size / 2.0
	bills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.get_parent().add_child(bills)
	var t := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(bills, "position", money_position() - bills.size / 2.0, 0.6)
	await t.finished
	bills.queue_free()
	if serial == Episode.reset_serial:  # not if the episode was reset or rewound meanwhile
		pay()


## One hop of the list's speaker button (as the order is heard).
func hop_speaker() -> void:
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(_speaker, "scale", Vector2.ONE * 1.4, 0.15).set_ease(Tween.EASE_OUT)
	t.tween_property(_speaker, "scale", Vector2.ONE, 0.2).set_ease(Tween.EASE_IN)


## The whole order in the owner's voice ("Necesito ..."): the list's speaker
## button, the owner reading it, and the stand's help. Awaitable.
func play_list() -> void:
	hop_speaker()
	await Episode.play_line(current_order()["line"], current_order()["owner"])


# --- medal and dog HUD -------------------------------------------------------------------
# While Rosa's medal is in hand it sits in the inventory spot; tap it to hear
# the place and the description again. During the twist Canela sits there on
# her leash (with the cake) on the way back to the park.

const LEASH := preload("res://art/props/leash.png")
## Canela on her leash in the inventory spot, the gold cake in her mouth.
const CANELA_SIT := preload("res://art/props/dog_with_winning_cake.png")

var medal_size := 80.0
var hud_dog_height := 84.0

## Emitted when the medal in the inventory bar is tapped (the park replays
## the description).
signal medal_tapped

var _hud: Control
var _medal: Control
var _dog: Control
var _hud_mode := "top_right"


## A medal drawn as a Control: art/props/medal_<metal>.png if it exists,
## otherwise a disc on a ribbon drawn in code.
class MedalIcon:
	extends Control
	var metal := "gold"
	var _tex: Texture2D

	func set_metal(m: String) -> void:
		metal = m
		var path := "res://art/props/medal_%s.png" % m
		_tex = load(path) if ResourceLoader.exists(path) else null
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if _tex:
			var s := minf(size.x / _tex.get_width(), size.y / _tex.get_height())
			var ts := _tex.get_size() * s
			draw_texture_rect(_tex, Rect2((size - ts) / 2.0, ts), false)
			return
		var c: Color = Episode3Story.MEDAL_COLOR[metal]
		var cx := r.size.x / 2.0
		var rad := r.size.x * 0.32
		var cy := r.size.y - rad - 2.0
		# The ribbon: two strips meeting behind the disc.
		var ribbon := Color(0.2, 0.35, 0.75)
		draw_colored_polygon(PackedVector2Array([Vector2(cx - rad, 0), Vector2(cx - rad * 0.2, 0),
			Vector2(cx + rad * 0.15, cy), Vector2(cx - rad * 0.35, cy)]), ribbon)
		draw_colored_polygon(PackedVector2Array([Vector2(cx + rad * 0.2, 0), Vector2(cx + rad, 0),
			Vector2(cx + rad * 0.35, cy), Vector2(cx - rad * 0.15, cy)]), ribbon.darkened(0.2))
		draw_circle(Vector2(cx, cy), rad + 2.0, c.darkened(0.45))
		draw_circle(Vector2(cx, cy), rad, c)
		draw_circle(Vector2(cx - rad * 0.25, cy - rad * 0.25), rad * 0.3, c.lightened(0.35))


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 7
	add_child(layer)
	_build_list_hud(layer)
	_hud = Control.new()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hud)

	_medal = MedalIcon.new()
	_medal.size = Vector2(medal_size, medal_size)
	_medal.pivot_offset = _medal.size / 2.0
	_medal.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_medal.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			Fx.pulse_once(_medal, 0.12)
			medal_tapped.emit()
	)
	_hud.add_child(_medal)

	_dog = Control.new()
	_dog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_dog)
	var dog_w := hud_dog_height * CANELA_SIT.get_width() / CANELA_SIT.get_height()
	var leash := TextureRect.new()
	leash.texture = LEASH
	leash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	leash.stretch_mode = TextureRect.STRETCH_SCALE
	leash.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	leash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lh := hud_dog_height * 0.9
	var lw := lh * LEASH.get_width() / LEASH.get_height()
	leash.size = Vector2(lw, lh)
	leash.position = Vector2(dog_w * 0.55 - lw * 0.5, hud_dog_height * 0.45 - lh)
	_dog.add_child(leash)
	var dog_tex := TextureRect.new()
	dog_tex.texture = CANELA_SIT
	dog_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dog_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dog_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	dog_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dog_tex.size = Vector2(dog_w, hud_dog_height)
	_dog.add_child(dog_tex)
	_dog.size = dog_tex.size

	changed.connect(_update_hud)
	_update_hud()


func _update_hud() -> void:
	if _hud == null:
		return
	_update_list_hud()
	_medal.visible = is_contest() and medal_in_hand
	_dog.visible = is_contest() and canela_carried
	_hud.visible = _medal.visible or _dog.visible
	Episode.caption_raised = _hud.visible
	if _medal.visible:
		(_medal as MedalIcon).set_metal(current_medal()["metal"])
		_medal.position = medal_slot_position() - _medal.size / 2.0
	_dog.position = dog_slot_position() - _dog.size / 2.0


func set_hud_mode(mode: String) -> void:
	if mode == _hud_mode:
		return
	_hud_mode = mode
	_apply_list_layout(_list_root != null and _list_root.visible)


## Screen center of the medal / the dog in the inventory spot.
func medal_slot_position() -> Vector2:
	return Vector2(640, Episode.bar_center_y())

func dog_slot_position() -> Vector2:
	return Vector2(640, Episode.bar_center_y())

func medal_node() -> Control:
	return _medal
