class_name Episode4Story
extends Story
## Episode 4, "Correos" (Episode 4 Story doc). The opening card sends you to
## Julia at the clothing store. She asks you to fill an order: its paper flies
## off her bulletin board to the display spot (the customer's picture, flag,
## name and country) and she says what goes in the box, built from order
## phrases ("Dos camisas moradas medianas. y un vestido negro."). You pick
## shirts off the rotating rack and dresses off the rail into the box; a
## wrong one goes back ("Uy, no."). She asks you to mail it and gives you the
## money. At the post office Jorge reads the label and names the price, and
## you pay with 10, 5 and 1 peso bills while he counts. Then Julia posts four
## more orders at once, to pack and mail in any order.
##
## Orders and prices are drawn fresh each play (rng_seed fixes them, for
## chasing a bug). Customers and countries are fixed.
##
## Extends Story, not DeliveryStory: there are no stand rounds, and its acts
## are components the places add (place_component). Registered as the
## autoload "Ep4". Also draws the display paper, the boxes in the
## inventory bar and the money.

## Emitted when a box in the inventory bar is tapped (the order's index).
signal box_tapped(order_idx: int)
## The money in the inventory bar was tapped.
signal money_tapped
## The display paper's speaker button was tapped.
signal paper_speaker_pressed
## The order card in the inventory bar was tapped (the clothing store reads
## the whole order).
signal card_pressed
## A speaker on the order list was tapped: phrase n (0-based, in list order).
signal list_item_pressed(n: int)
## Julia's note (the twist) was tapped: she reads it again.
signal note_tapped
## The bottle of wine in the inventory bar was tapped.
signal wine_tapped

## The five customers, in order: the first order is Ana's, the other four go
## on the board together. `tier` sets the price range (distance from Mexico),
## `label` is Jorge's "OK. Una caja para ... en ...".
const CUSTOMERS := [
	{"name": "Ana", "flag": "GT", "tier": "near", "label": "e4_l1",
		"face": {"skin": Color(0.78, 0.58, 0.42), "hair": Color(0.12, 0.08, 0.06), "style": "long", "extra": "",
			"shirt": Color(0.85, 0.35, 0.45), "bg": Color(0.85, 0.92, 0.98)}},
	{"name": "Luis", "flag": "CO", "tier": "middle", "label": "e4_l2",
		"face": {"skin": Color(0.72, 0.52, 0.38), "hair": Color(0.1, 0.08, 0.07), "style": "short", "extra": "mustache",
			"shirt": Color(0.3, 0.55, 0.35), "bg": Color(0.98, 0.93, 0.8)}},
	{"name": "Sofía", "name_en": "Sophie", "flag": "US", "tier": "middle",
		"label": "e4_l3",
		"face": {"skin": Color(0.96, 0.8, 0.68), "hair": Color(0.9, 0.75, 0.38), "style": "ponytail", "extra": "",
			"shirt": Color(0.35, 0.45, 0.85), "bg": Color(0.9, 0.95, 0.88)}},
	{"name": "Tomás", "flag": "AR", "tier": "far", "label": "e4_l4",
		"face": {"skin": Color(0.9, 0.72, 0.58), "hair": Color(0.42, 0.27, 0.15), "style": "short", "extra": "glasses",
			"shirt": Color(0.55, 0.4, 0.7), "bg": Color(0.95, 0.88, 0.9)}},
	{"name": "Elena", "flag": "ES", "tier": "far", "label": "e4_l5",
		"face": {"skin": Color(0.88, 0.68, 0.52), "hair": Color(0.55, 0.2, 0.1), "style": "curly", "extra": "",
			"shirt": Color(0.9, 0.7, 0.2), "bg": Color(0.88, 0.9, 0.98)}},
]

## A customer's name in a language ("name_<lang>" where it differs).
static func customer_name(c: Dictionary, lang: String) -> String:
	return c.get("name_" + lang, c.get("name", ""))


## Price ranges in pesos, by how far the country is from Mexico.
const TIERS := {"near": [4, 9], "middle": [10, 14], "far": [15, 20]}

## Julia's lines.
const ASK_LINE := "e4_a1"         # ¿Me ayudas con este pedido?
const MAIL_LINE := "e4_a2"        # ¿Puedes llevar la caja a la oficina de correos?
const MONEY_LINE := "e4_a3"       # Toma el dinero.
const MORE_LINE := "e4_a4"        # Tengo cuatro pedidos más.
const THANKS_HELP_LINE := "e4_a5" # ¡Gracias por tu ayuda! (no longer used: the twist ends it)

## The twist. Julia leaves after the last of the four boxes goes into the bar;
## once they're all mailed, her note is on the board: she's at the bakery,
## with Gabriel. They're friends now ("Muy buenos amigos."), and she sends
## you for a bottle of red wine, which you pay for at Carlos's with the
## bills, like at the post office (a price from WINE_PRICE).
const LEAVE_LINE := "e4_a6"       # Tengo que salir ahora. ¡Adiós!
const MAIL_ALL_LINE := "e4_a7"    # ¿Puedes llevar las cajas a la oficina de correos?
const NOTE_LINE := "e4_note"      # Estoy en la panadería. Por favor, ven a verme allí.
const GLAD_LINE := "e4_j1"        # ¡Qué bueno verte! (Julia)
const FRIENDS_LINE := "e4_j2"     # Somos amigos. (Julia)
const GOOD_FRIENDS_LINE := "e4_j3" # Buenos amigos. Muy buenos amigos. (Gabriel)
const WINE_LINE := "e4_j4"        # ¿Puedes comprar una botella de vino tinto? (Julia)
const THANKS_LOTS_LINE := "e4_j5" # ¡Muchas gracias! (Julia, then Gabriel)
const CAFE_LINE := "e4_j6"        # Vamos a abrir un café. (Gabriel)
## Carlos's question for each bottle (Episode 1's lines).
const WINE_ASK := {"wine_red": "s7", "wine_white": "s6"}
## The wine's price range, in pesos.
const WINE_PRICE := [10, 20]
## Jorge's "Uy, es mucho." (paying too much).
const TOO_MUCH_LINE := "e4_x1"

# The draws (orders and prices) use Story's rng; Story.rng_seed (on this
# scene) fixes them, for chasing a bug. Reseeded by reset().
## The most items a box holds.
@export var max_items := 5
## Shirts of each size on the rack at once (it's rebuilt around each order;
## each size hangs on its own bar). Match OrderDesk.shirts_per_bar.
@export var rack_per_size := 4
## Pause between phrases when Julia reads an order as a list.
@export var item_gap_s := 2.0
## Gap between clips Jorge and Carlos say back to back.
@export var count_gap_s := 0.05

## The five orders: {"items": [{item, qty, color, size}], "price", "packed":
## {key: count}, "status": "waiting" | "packing" | "packed" | "mailed",
## "rack": [shirt keys] (empty until it's started)}.
var orders: Array = []
## Julia has asked for help and you said Sí (the first order is on).
var julia_asked := false
## The first box is packed and Julia has asked you to mail it (and you said Sí).
var mail_agreed := false
## Julia has handed over the money.
var money_given := false
## The four more orders are on the board.
var board_posted := false
## The order whose box is on Julia's counter (-1 for none).
var active := -1
## The order whose box is on the post office counter (-1): hidden from the bar.
var on_counter := -1
## The order to put straight on the post office counter on arriving there
## (-1: the player picks one). Set only in a rewind's state (PostOffice).
var next_box := -1
## The episode is over (the lovers have their wine).
var finished := false
## The twist: Julia has gone out (after the fourth box), you've read her note,
## she's asked for the wine (and you said Sí), the bottle you're carrying
## ("" for none, "wine_red" or "wine_white"), and its price.
var julia_away := false
var note_read := false
var wine_asked := false
var wine_carried := ""
var wine_price := 15


func _ready() -> void:
	_build_hud()
	reset()


func speaker_lines() -> Dictionary:
	var julia: Array = ["g1", "r1", "r2", "r3", "s11", ASK_LINE, MAIL_LINE, MONEY_LINE, MORE_LINE,
		MAIL_ALL_LINE, LEAVE_LINE, NOTE_LINE, GLAD_LINE, FRIENDS_LINE, WINE_LINE, THANKS_LOTS_LINE]
	julia.append_array(OrderPhrases.all_ids())
	var jorge: Array = ["g1", "r1", TOO_MUCH_LINE]
	for c in CUSTOMERS:
		jorge.append(c["label"])
	for v in range(TIERS["near"][0], TIERS["far"][1] + 1):
		jorge.append("e4_p%d" % v)
	for v in range(1, 21):
		jorge.append("e4_n%d" % v)
	var carlos: Array = ["g1", "r1", "s11", WINE_ASK["wine_red"], WINE_ASK["wine_white"], TOO_MUCH_LINE]
	for v in range(WINE_PRICE[0], WINE_PRICE[1] + 1):
		carlos.append("e4_p%d" % v)
	for v in range(1, 21):
		carlos.append("e4_n%d" % v)
	var gabriel: Array = ["g1", GOOD_FRIENDS_LINE, THANKS_LOTS_LINE, CAFE_LINE]
	return {"dress_owner": julia, "jorge": jorge, "wine_seller": carlos, "baker": gabriel, "you": ["y1", "y1b", "y1c", "y1d", "y1e", "y2"]}

func built() -> bool:
	return true

func at_start() -> bool:
	return not julia_asked

## START: the card goes and the map is ready (its help points at the clothing store).
func start() -> void:
	Episode.go_to(Episode.TOWN_SCENE)

func reset() -> void:
	julia_asked = false
	mail_agreed = false
	money_given = false
	board_posted = false
	active = -1
	on_counter = -1
	next_box = -1
	finished = false
	julia_away = false
	note_read = false
	wine_asked = false
	wine_carried = ""
	help.level = 0
	reseed()
	_draw_orders()
	wine_price = rng.randi_range(WINE_PRICE[0], WINE_PRICE[1])
	changed.emit()


func state_vars() -> Array:
	return ["orders", "julia_asked", "mail_agreed", "money_given", "board_posted", "active", "on_counter",
			"next_box", "finished", "julia_away", "note_read", "wine_asked", "wine_carried"]


## The customers' names are on the papers and lists, so a title can use them;
## what's in the order, where a box goes and what Julia wants it can't.
func scene_title(place_id: String) -> String:
	match place_id:
		"clothing":
			if not julia_asked:
				return _title("scene_julia_help")
			if active >= 0:
				return _order_title("ep4_scene_pack", active)
			if note_waiting() and not note_read:
				return _title("ep4_scene_note")
			if all_packed() and not julia_away:
				return _title("ep4_scene_packed")
			if status(0) == "mailed" and not board_posted:
				return _title("ep4_scene_more")
		"post_office":
			if next_box >= 0:
				return _order_title("ep4_scene_mail", next_box)
		"bakery":
			if note_read and not wine_asked:
				return _title("ep4_scene_lovers")
			if wine_carried != "":
				return _title("ep4_scene_wine")
		"beverage":
			if wine_asked and wine_carried == "" and not finished:
				return _title("ep4_scene_buying")
		"produce":
			return ""  # closed
	return _title("scene_at", place_id)


func _order_title(id: String, i: int) -> String:
	return _title(id).replace("{who}", customer_name(CUSTOMERS[i], Episode.language))


func settle_hud() -> void:
	if _wine_tween:
		_wine_tween.kill()
	_wine.scale = Vector2.ONE
	if _wine.has_meta("flying"):
		_wine.remove_meta("flying")
	land_money()
	for i in _box_icons:
		_box_icons[i].queue_free()  # made again by _update_hud
	_box_icons.clear()


# --- drawing the orders -----------------------------------------------------------

func _draw_orders() -> void:
	orders = []
	orders.append(_new_order(_draw_items(true), 0))
	# The four on the board: at least two of them with a dress.
	var four: Array = []
	for attempt in 200:
		four = []
		for i in 4:
			four.append(_draw_items(false))
		if four.filter(func(it): return it.any(func(p): return p["item"] == "dress")).size() >= 2:
			break
	# No two of the four share a price.
	var used: Array = []
	for i in 4:
		orders.append(_new_order(four[i], i + 1, used))
		used.append(orders.back()["price"])


## An order for `customer`, its price drawn from their tier, skipping any in
## `avoid` (every tier has more prices than customers, so one is always left).
func _new_order(items: Array, customer: int, avoid: Array = []) -> Dictionary:
	var tier: Array = TIERS[CUSTOMERS[customer]["tier"]]
	var prices: Array = range(tier[0], tier[1] + 1).filter(func(p): return not p in avoid)
	return {"items": items, "price": pick(prices), "packed": {}, "status": "waiting", "rack": []}


## One order's phrases. The first order: two phrases, one item each. The
## others: two or three phrases, up to max_items items. Always at least one
## shirt, never the same item twice, and always a near-miss: two phrases
## that share a color, or two shirts that share a size.
func _draw_items(first: bool) -> Array:
	for attempt in 500:
		var n := 2 if first else rng.randi_range(2, 3)
		var items: Array = []
		var keys := {}
		while items.size() < n:
			var item := "shirt" if rng.randf() < 0.65 else "dress"
			var color: String = OrderPhrases.COLORS[rng.randi() % OrderPhrases.COLORS.size()]
			var size: String = OrderPhrases.SIZES[rng.randi() % 3] if item == "shirt" else ""
			var k := Clothes.key(item, color, size)
			if keys.has(k):
				continue
			keys[k] = true
			items.append({"item": item, "color": color, "size": size, "qty": 1 if first else rng.randi_range(1, 3)})
		var total := 0
		for p in items:
			total += p["qty"]
		while total > max_items:
			var big := items.filter(func(p): return p["qty"] > 1)
			big[rng.randi() % big.size()]["qty"] -= 1
			total -= 1
		if not items.any(func(p): return p["item"] == "shirt"):
			continue
		if not _has_near_miss(items):
			continue
		return items
	return [{"item": "shirt", "color": "red", "size": "m", "qty": 1}, {"item": "dress", "color": "red", "size": "", "qty": 1}]


func _has_near_miss(items: Array) -> bool:
	for a in items.size():
		for b in range(a + 1, items.size()):
			var p: Dictionary = items[a]
			var q: Dictionary = items[b]
			if p["color"] == q["color"]:
				return true
			if p["item"] == "shirt" and q["item"] == "shirt" and p["size"] == q["size"]:
				return true
	return false


# --- an order ----------------------------------------------------------------------

func customer(i: int) -> Dictionary:
	return CUSTOMERS[i]

static func item_key(p: Dictionary) -> String:
	return Clothes.key(p["item"], p["color"], p["size"])

## How many more of an item (key) order i still needs.
func needed(i: int, k: String) -> int:
	var want := 0
	for p in orders[i]["items"]:
		if item_key(p) == k:
			want += p["qty"]
	return want - orders[i]["packed"].get(k, 0)

func needed_keys(i: int) -> Array:
	var out: Array = []
	for p in orders[i]["items"]:
		var k := item_key(p)
		if needed(i, k) > 0:
			out.append(k)
	return out

func order_complete(i: int) -> bool:
	return needed_keys(i).is_empty()

## What's in the box so far (keys, one per item).
func packed_keys(i: int) -> Array:
	var out: Array = []
	for p in orders[i]["items"]:
		var k := item_key(p)
		for n in orders[i]["packed"].get(k, 0):
			out.append(k)
	return out

func item_total(i: int) -> int:
	var t := 0
	for p in orders[i]["items"]:
		t += p["qty"]
	return t

func status(i: int) -> String:
	return orders[i]["status"]

func price(i: int) -> int:
	return orders[i]["price"]

func price_line(i: int) -> String:
	return "e4_p%d" % price(i)

func label_line(i: int) -> String:
	return CUSTOMERS[i]["label"]

## The orders whose boxes are in the inventory bar (packed, not yet mailed).
func boxes_in_bar() -> Array:
	var out: Array = []
	for i in orders.size():
		if status(i) == "packed":
			out.append(i)
	return out

## Julia's "take it to the post office", singular or plural for the boxes in the bar.
func mail_line() -> String:
	return MAIL_ALL_LINE if boxes_in_bar().size() > 1 else MAIL_LINE

func all_mailed() -> bool:
	return orders.all(func(o): return o["status"] == "mailed")

## Orders 1-4 still on the board (posted and not started).
func board_orders() -> Array:
	var out: Array = []
	if not board_posted:
		return out
	for i in range(1, orders.size()):
		if status(i) == "waiting":
			out.append(i)
	return out


# --- the order's audio -----------------------------------------------------------------

## An order read as a list: one entry per phrase ("Dos camisas rojas
## medianas."), each [list index, clip], the last in its final form ("y un
## vestido negro."). With remaining_only, just the phrases not yet packed,
## with what's left of each ("Una camisa roja mediana." when one of two is in).
func order_clips(i: int, remaining_only := false) -> Array:
	var parts: Array = []
	var items: Array = orders[i]["items"]
	for n in items.size():
		var q: int = items[n]["qty"]
		if remaining_only:
			q = needed(i, item_key(items[n]))
		if q > 0:
			parts.append([n, q])
	var out: Array = []
	for m in parts.size():
		var p: Dictionary = items[parts[m][0]]
		var final: bool = m == parts.size() - 1 and parts.size() > 1
		out.append([parts[m][0], OrderPhrases.id_for(p["item"], parts[m][1], p["color"], p["size"], final)])
	return out


## Phrase n's packed count (how many of its items are in the box).
func phrase_packed(i: int, n: int) -> int:
	var p: Dictionary = orders[i]["items"][n]
	return mini(orders[i]["packed"].get(item_key(p), 0), p["qty"])


## Plays an order in Julia's voice as a list, item_gap_s between phrases,
## each phrase's speaker on the list hopping as it's said (awaitable). False
## if something cut it off.
func play_order(i: int, remaining_only := false) -> bool:
	var clips := order_clips(i, remaining_only)
	for m in clips.size():
		hop_list_item(clips[m][0])
		if not await Episode.play_line(clips[m][1], "dress_owner"):
			return false
		if m < clips.size() - 1:
			var serial: int = Episode._serial
			await get_tree().create_timer(item_gap_s, false).timeout
			if Episode._serial != serial:
				return false
	return true


## Phrase n alone, whole (its speaker on the list). Awaitable.
func play_item(i: int, n: int) -> bool:
	hop_list_item(n)
	var p: Dictionary = orders[i]["items"][n]
	return await Episode.play_line(OrderPhrases.id_for(p["item"], p["qty"], p["color"], p["size"]), "dress_owner")


## Plays clips back to back in one voice with a gap (Jorge's count). False if cut off.
func play_seq(clips: Array, speaker: String, gap: float) -> bool:
	for n in clips.size():
		if not await Episode.play_line(clips[n], speaker):
			return false
		if n < clips.size() - 1 and gap > 0.0:
			var serial: int = Episode._serial
			await get_tree().create_timer(gap, false).timeout
			if Episode._serial != serial:
				return false
	return true


# --- the rack ---------------------------------------------------------------------------

## The shirts on the rack for order i: rack_per_size of each size, large
## first, then medium, then small (each size hangs on its own bar). In each
## size: what the order needs, then its near-misses (the same color in the
## other sizes, the same size in other colors, a shirt matching each dress's
## color), then random ones. Kept on the order, so a half-packed box comes
## back to the same rack.
##
## `current` is the rack on show (the last order's, or the idle one): the
## new rack keeps its shirts in their places wherever it can, changing only
## the spots it needs for this order's shirts and near-misses, so the rack
## doesn't visibly reshuffle between orders.
func rack_for(i: int, current: Array = []) -> Array:
	if not orders[i]["rack"].is_empty():
		return orders[i]["rack"]
	var by_size := {}
	for s in OrderPhrases.SIZES:
		by_size[s] = []
	var near: Array = []
	for p in orders[i]["items"]:
		if p["item"] == "shirt":
			var k := item_key(p)
			if not k in by_size[p["size"]]:
				by_size[p["size"]].append(k)
			for s in OrderPhrases.SIZES:
				if s != p["size"]:
					near.append(Clothes.key("shirt", p["color"], s))
			var others := OrderPhrases.COLORS.filter(func(c): return c != p["color"])
			for n in 2:
				near.append(Clothes.key("shirt", others[rng.randi() % others.size()], p["size"]))
		else:
			near.append(Clothes.key("shirt", p["color"], OrderPhrases.SIZES[rng.randi() % 3]))
	_shuffle(near)
	for k in near:
		var row: Array = by_size[Clothes.parse(k)["size"]]
		if row.size() < rack_per_size and not k in row:
			row.append(k)
	var chosen: Array = []
	for s in ["l", "m", "s"]:
		var want: Array = by_size[s]  # needed, then near-misses
		var old: Array = current.filter(func(k): return Clothes.parse(k)["size"] == s)
		if old.is_empty():
			chosen.append_array(_fresh_row(want, s))
			continue
		# Old shirts that are wanted stay where they hang.
		var row: Array = []
		for n in rack_per_size:
			row.append(old[n] if n < old.size() and old[n] in want else "")
		var add: Array = want.filter(func(k): return not k in row)
		# The other spots: a wanted shirt if one is still missing, otherwise
		# the old shirt stays as filler.
		for n in rack_per_size:
			if row[n] != "":
				continue
			if not add.is_empty():
				row[n] = add.pop_front()
			elif n < old.size() and not old[n] in row:
				row[n] = old[n]
		# Any spot still empty (a short old row): a random shirt of that size.
		var rest: Array = []
		for c in OrderPhrases.COLORS:
			var k := Clothes.key("shirt", c, s)
			if not k in row:
				rest.append(k)
		_shuffle(rest)
		for n in rack_per_size:
			if row[n] == "" and not rest.is_empty():
				row[n] = rest.pop_back()
		chosen.append_array(row.filter(func(k): return k != ""))
	orders[i]["rack"] = chosen
	return chosen


## A row of one size with nothing on show before: the wanted shirts, random
## filler up to rack_per_size, in a random order.
func _fresh_row(want: Array, s: String) -> Array:
	var row: Array = want.duplicate()
	var rest: Array = []
	for c in OrderPhrases.COLORS:
		var k := Clothes.key("shirt", c, s)
		if not k in row:
			rest.append(k)
	_shuffle(rest)
	while row.size() < rack_per_size and not rest.is_empty():
		row.append(rest.pop_back())
	_shuffle(row)
	return row


## A rack with no order on (Act 3, before a paper is picked): random shirts,
## rack_per_size of each size.
func idle_rack() -> Array:
	var out: Array = []
	for s in ["l", "m", "s"]:
		var row: Array = []
		for c in OrderPhrases.COLORS:
			row.append(Clothes.key("shirt", c, s))
		_shuffle(row)
		out.append_array(row.slice(0, rack_per_size))
	return out


func _shuffle(a: Array) -> void:
	for n in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, n)
		var t = a[n]
		a[n] = a[j]
		a[j] = t


# --- flow ----------------------------------------------------------------------------------

func ask_accepted() -> void:
	julia_asked = true
	changed.emit()

## Order i's box goes on Julia's counter.
func start_order(i: int) -> void:
	active = i
	orders[i]["status"] = "packing"
	help.level = 0
	changed.emit()

func pack(i: int, k: String) -> void:
	orders[i]["packed"][k] = orders[i]["packed"].get(k, 0) + 1
	changed.emit()

## The box is closed and goes into the inventory bar.
func finish_packing(i: int) -> void:
	orders[i]["status"] = "packed"
	if active == i:
		active = -1
	help.level = 0
	changed.emit()

func agree_to_mail() -> void:
	mail_agreed = true
	changed.emit()

## Julia hands over the money. It counts from here, even if you leave at
## once; with `in_hand` its icon waits (hidden) until fly_money_in().
func give_money(in_hand := false) -> void:
	if in_hand:
		_money.set_meta("flying", true)
	money_given = true
	changed.emit()

func post_board() -> void:
	board_posted = true
	changed.emit()

func set_on_counter(i: int) -> void:
	on_counter = i
	changed.emit()

## Paid for: the box is mailed.
func mail(i: int) -> void:
	orders[i]["status"] = "mailed"
	if on_counter == i:
		on_counter = -1
	help.level = 0
	changed.emit()

func finish() -> void:
	finished = true
	wine_carried = ""
	changed.emit()


# --- the twist ------------------------------------------------------------------------

## All five boxes packed (the last of the four has gone into the bar).
func all_packed() -> bool:
	return board_posted and orders.all(func(o): return o["status"] in ["packed", "mailed"])

func julia_leaves() -> void:
	julia_away = true
	changed.emit()

## Back at Julia's with everything mailed: her note is on the board.
func note_waiting() -> bool:
	return julia_away and all_mailed() and not finished

func read_note() -> void:
	note_read = true
	changed.emit()

func ask_wine() -> void:
	wine_asked = true
	changed.emit()

func buy_wine(kind: String) -> void:
	wine_carried = kind
	help.level = 0
	changed.emit()

## The wrong bottle goes back (Julia wanted red).
func return_wine() -> void:
	wine_carried = ""
	changed.emit()

func wine_price_line() -> String:
	return "e4_p%d" % wine_price


# --- the places' acts -------------------------------------------------------------------

## Julia's orders run the clothing store (OrderDesk); the twist runs the
## bakery and the beverage store (WineErrand); the stand is closed.
func place_component(place_id: String, place: Node) -> Node:
	match place_id:
		"clothing":
			var desk := OrderDesk.new()
			desk.shop = place
			return desk
		"bakery", "beverage":
			var errand := WineErrand.new()
			errand.shop = place
			return errand
		"produce":
			return ClosedStand.new()
	return null


## The stand in Episode 4: closed (director.gd's close_stand).
class ClosedStand:
	extends Node

	func _ready() -> void:
		get_parent().close_stand()


# --- map help ---------------------------------------------------------------------------
# With boxes in the bar it points at the post office (replaying "¿Puedes
# llevar la caja a la oficina de correos?", or "las cajas" with more than one
# in the bar); otherwise, while there's still
# something to do at Julia's, at the clothing store (no line).

# The twist: the note (the clothing store until it's read, then the bakery),
# the wine (the beverage store), then the bakery with it.

func help_active() -> bool:
	return Episode.intro_shown and not finished

func help_target() -> String:
	if not boxes_in_bar().is_empty() and money_given:
		return "post_office"
	if note_waiting():
		if wine_carried != "":
			return "bakery"
		if wine_asked:
			return "beverage"
		if note_read:
			return "bakery"
	return "clothing"

func help_line() -> Array:
	match help_target():
		"post_office":
			return [mail_line(), "dress_owner"]
		"beverage":
			return [WINE_LINE, "dress_owner"]
		"bakery":
			return [] if wine_asked else [NOTE_LINE, "dress_owner"]
	return []


# --- debug ---------------------------------------------------------------------------------

func debug_text() -> String:
	return "orders %s · in bar %s" % [orders.map(func(o): return o["status"]), boxes_in_bar()]


## Keys 1-5, in story order (below).
func debug_jumps() -> Array[Callable]:
	return [debug_carry_first, debug_board, debug_four_boxes, debug_note, debug_wine]


## Key 1: on the map carrying the first box, money in hand.
func debug_carry_first() -> void:
	Episode.reset()
	Episode.debug_enter(4)
	julia_asked = true
	mail_agreed = true
	for k in packed_needs(0):
		pack(0, k)
	finish_packing(0)
	give_money()
	Episode.go_to(Episode.TOWN_SCENE)

## Key 2: the four orders on the board (first one mailed), on the map.
func debug_board() -> void:
	debug_carry_first()
	mail(0)
	post_board()
	Episode.go_to(Episode.TOWN_SCENE)

## Key 3: at the post office with the four boxes.
func debug_four_boxes() -> void:
	debug_board()
	for i in range(1, orders.size()):
		for k in packed_needs(i):
			pack(i, k)
		finish_packing(i)
	Episode.go_to(Episode.POST_OFFICE_SCENE)

## Key 4: everything mailed, Julia gone: on the map, her note waiting.
func debug_note() -> void:
	debug_board()
	for i in range(1, orders.size()):
		for k in packed_needs(i):
			pack(i, k)
		finish_packing(i)
		mail(i)
	julia_away = true
	Episode.go_to(Episode.TOWN_SCENE)

## Key 5: the note read and the wine asked for: on the map, off to Carlos's.
func debug_wine() -> void:
	debug_note()
	note_read = true
	wine_asked = true
	Episode.go_to(Episode.TOWN_SCENE)

## Every item an order needs, one key per item.
func packed_needs(i: int) -> Array:
	var out: Array = []
	for p in orders[i]["items"]:
		for n in p["qty"]:
			out.append(item_key(p))
	return out


# --- HUD: the display paper, the boxes and the money ------------------------------------------
# The display paper (top right) shows the order being worked on in the
# clothing store or at the post office; its speaker replays the order (or
# the label). The boxes waiting to be mailed sit in the inventory bar, each
# with its label; tap one at the post office to put it on the counter. The
# money sits at the right of the bar once Julia has handed it over.

## Top-left corner of the display paper (screen) and its scale.
var display_position := Vector2(948, 14)
var display_scale := 1.0
## The boxes in the bar: center of the first and the step between them.
var bar_box_first := Vector2(420, 0)
var bar_box_step := 110.0
var bar_box_size := Vector2(92, 70)
## Center of the money in the bar.
var money_bar_x := 900.0
## The order card in the inventory bar while its box is packed: its center's
## x and its scale.
var card_bar_x := 210.0
var card_bar_scale := 0.4
## The order list (top right, clothing store): its rect (screen), the header
## and the cells (one per phrase, so at most three: one column).
var list_rect := Rect2(990, 12, 278, 214)
var list_rows_per_col := 3
var list_header_font_size := 28
var list_row_top := 66.0
var list_row_height := 48.0
var list_col_x: Array = [18.0, 186.0]
var list_font_size := 26
var list_icon_size := 34.0
## Distance between the sketches in a cell (one per item of the phrase).
var list_sketch_step := 40.0
var list_ink := Color(0.12, 0.16, 0.42)

const MONEY_TEXTURE := preload("res://art/props/money.png")
## The order list's header, in L2 (like the papers' countries).

var _layer: CanvasLayer
var _paper: OrderPaper
var _paper_order := -1
var _paper_tween: Tween
var _box_icons := {}  # order index -> BoxIcon
var _card: OrderPaper
var _card_tween: Tween
var _list: OrderList
var _list_order := -1
var _note: NoteCard
var _wine: TextureRect
var _wine_tween: Tween
## Julia's note when it's shown (screen rect), its text size.
var note_rect := Rect2(330, 60, 620, 270)
var note_font_size := 38
## The wine in the inventory bar: its center's x and height.
var wine_bar_x := 420.0
var wine_bar_height := 84.0
var _money: TextureRect
var _money_tween: Tween


## A closed box in the inventory bar, with its label.
class BoxIcon:
	extends Control

	func _init() -> void:
		set_meta(HoverNames.META_ID, "name_box")

	var customer: Dictionary = {}

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cb := Color(0.78, 0.6, 0.38)
		var ol := Color(0.35, 0.24, 0.13)
		draw_rect(Rect2(0, h * 0.18, w, h * 0.82), cb)
		draw_rect(Rect2(-3, h * 0.04, w + 6, h * 0.18), cb.lightened(0.08))
		draw_rect(Rect2(0, h * 0.18, w, h * 0.82), ol, false, 2.0)
		draw_rect(Rect2(-3, h * 0.04, w + 6, h * 0.18), ol, false, 2.0)
		var label := Rect2(w * 0.1, h * 0.36, w * 0.8, h * 0.52)
		draw_rect(label, Color(0.99, 0.98, 0.93))
		draw_rect(label, ol, false, 1.5)
		if customer.is_empty():
			return
		var fs := label.size.y - 6
		OrderPaper.draw_face(self, Rect2(label.position + Vector2(3, 3), Vector2(fs, fs)), customer["face"])
		OrderPaper.draw_flag(self, Rect2(label.position + Vector2(fs + 8, label.size.y * 0.22),
			Vector2(label.size.x - fs - 12, label.size.y * 0.56)), customer["flag"])


## The order list: a paper with "Nombre: Ana" and one cell per phrase ("dos
## camisas rojas medianas" is one cell): its number and a speaker that plays
## the phrase; each packed item adds its sketch, and a full cell gets a check.
class OrderList:
	extends Control

	func _init() -> void:
		set_meta(HoverNames.META_ID, "name_list")

	var ink := Color(0.12, 0.16, 0.42)
	var cells: Array = []  # [{speaker, sketch, check}]

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(Rect2(r.position + Vector2(4, 5), r.size), Color(0, 0, 0, 0.18))
		draw_rect(r, Color(0.99, 0.98, 0.93))
		draw_rect(r, Color(0.75, 0.7, 0.55), false, 2.0)
		draw_line(Vector2(14, 52), Vector2(size.x - 14, 52), Color(0.75, 0.7, 0.55), 1.5)


## A speaker or a check mark, drawn in ink.
class ListIcon:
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
		OrderPaper.draw_speaker(self, Rect2(Vector2.ZERO, size), ink)


## Julia's note: a sheet of paper with her message in L2 and her name.
class NoteCard:
	extends Control

	func _init() -> void:
		set_meta(HoverNames.META_TRANSLATE, func():
			return Phrases.translation(Episode.l1(), Episode4Story.NOTE_LINE))

	var text := ""
	var signature := "Julia"
	var font_size := 40
	var ink := Color(0.12, 0.16, 0.42)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(Rect2(r.position + Vector2(5, 6), r.size), Color(0, 0, 0, 0.2))
		draw_rect(r, Color(1.0, 0.97, 0.78))
		draw_rect(r, Color(0.78, 0.72, 0.5), false, 2.0)
		draw_circle(Vector2(size.x / 2.0, 12), 9, Color(0.8, 0.15, 0.15))
		var font := ThemeDB.fallback_font
		draw_multiline_string(font, Vector2(32, 34.0 + font_size), text, HORIZONTAL_ALIGNMENT_LEFT,
			size.x - 64, font_size, -1, ink)
		var sig := "— " + signature
		var fs := int(font_size * 0.85)
		var w := font.get_string_size(sig, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(size.x - 30 - w, size.y - 28), sig, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)


func _build_hud() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 7
	add_child(_layer)
	_paper = OrderPaper.new()
	_paper.visible = false
	_paper.speaker_pressed.connect(func(): paper_speaker_pressed.emit())
	_paper.pressed.connect(func(): paper_speaker_pressed.emit())
	_layer.add_child(_paper)
	_card = OrderPaper.new()
	_card.visible = false
	_card.show_speaker = false
	_card.pressed.connect(func():
		Fx.pulse_once(_card, 0.05)
		card_pressed.emit())
	_layer.add_child(_card)
	_list = OrderList.new()
	_list.ink = list_ink
	_list.visible = false
	_list.position = list_rect.position
	_list.size = list_rect.size
	_list.pivot_offset = Vector2(list_rect.size.x, 0)
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_list)
	_note = NoteCard.new()
	_note.visible = false
	_note.size = note_rect.size
	_note.font_size = note_font_size
	_note.pivot_offset = note_rect.size / 2.0
	_note.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_note.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			Fx.pulse_once(_note, 0.04)
			note_tapped.emit())
	_layer.add_child(_note)
	_wine = TextureRect.new()
	_wine.visible = false
	_wine.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_wine.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_wine.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_wine.size = Vector2(wine_bar_height, wine_bar_height)
	_wine.pivot_offset = _wine.size / 2.0
	_wine.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_wine.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			Fx.pulse_once(_wine, 0.1)
			wine_tapped.emit())
	_layer.add_child(_wine)
	_money = TextureRect.new()
	_money.texture = MONEY_TEXTURE
	_money.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_money.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_money.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_money.size = Vector2(110, 66)
	_money.pivot_offset = _money.size / 2.0
	_money.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_money.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			Fx.pulse_once(_money, 0.1)
			money_tapped.emit())
	_layer.add_child(_money)
	changed.connect(_update_hud)


func money_slot() -> Vector2:
	return Vector2(money_bar_x, Episode.bar_center_y())

func money_node() -> Control:
	return _money

## Center of the k-th box spot in the bar.
func box_slot(k: int) -> Vector2:
	return Vector2(bar_box_first.x + bar_box_step * k, Episode.bar_center_y())


func _update_hud() -> void:
	if _layer == null:
		return
	_update_list()
	if not _wine.has_meta("flying"):
		_wine.visible = wine_carried != ""
		if wine_carried != "":
			_wine.texture = Episode.item_texture(wine_carried)
			_wine.position = wine_slot() - _wine.size / 2.0
	if not _money.has_meta("flying"):
		_money.visible = money_given
		_money.position = money_slot() - _money.size / 2.0
	var shown: Array = boxes_in_bar().filter(func(i): return i != on_counter)
	for i in _box_icons.keys():
		if not i in shown:
			_box_icons[i].queue_free()
			_box_icons.erase(i)
	for k in shown.size():
		var i: int = shown[k]
		if not _box_icons.has(i):
			var icon := BoxIcon.new()
			icon.customer = CUSTOMERS[i]
			icon.size = bar_box_size
			icon.pivot_offset = bar_box_size / 2.0
			icon.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			icon.gui_input.connect(func(e: InputEvent):
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
					box_tapped.emit(i))
			_layer.add_child(icon)
			_box_icons[i] = icon
			icon.position = box_slot(k) - bar_box_size / 2.0
		else:
			var icon: Control = _box_icons[i]
			if not icon.has_meta("flying"):
				icon.position = box_slot(k) - bar_box_size / 2.0


func box_icon(i: int) -> Control:
	return _box_icons.get(i)


## A box flies from a screen point into its spot in the bar (call after
## finish_packing, which puts it there).
func fly_box_in(i: int, from: Vector2, from_scale := 1.6) -> void:
	var icon: Control = _box_icons.get(i)
	if icon == null:
		return
	var dest := icon.position
	icon.set_meta("flying", true)
	icon.position = from - bar_box_size / 2.0
	icon.scale = Vector2.ONE * from_scale
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(icon, "position", dest, 0.6)
	t.tween_property(icon, "scale", Vector2.ONE, 0.6)
	await t.finished
	if is_instance_valid(icon):
		icon.remove_meta("flying")
		_update_hud()


## The money flies from a screen point into the bar (call after give_money).
func fly_money_in(from: Vector2) -> void:
	_money.set_meta("flying", true)
	_money.visible = true
	_money.position = from - _money.size / 2.0
	_money_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_money_tween.tween_property(_money, "position", money_slot() - _money.size / 2.0, 0.6)
	await _money_tween.finished
	land_money()


## The money icon to its slot: its flight ended, or the place closed first.
func land_money() -> void:
	if _money_tween and _money_tween.is_valid():
		_money_tween.kill()
	_money_tween = null
	if _money.has_meta("flying"):
		_money.remove_meta("flying")
	_update_hud()


## Shows order i's paper in the display spot, flying in from `from` (a screen
## rect: where its copy on the board is) if given.
func show_paper(i: int, from := Rect2()) -> void:
	_paper_order = i
	_paper.customer = CUSTOMERS[i]
	_paper.show_speaker = true
	_paper.pinned = false
	_paper.visible = true
	if _paper_tween:
		_paper_tween.kill()
	if from.size == Vector2.ZERO:
		_paper.position = display_position
		_paper.scale = Vector2.ONE * display_scale
		return
	_paper.position = from.position
	_paper.scale = Vector2.ONE * (from.size.x / OrderPaper.BASE_SIZE.x)
	_paper_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_paper_tween.tween_property(_paper, "position", display_position, 0.55)
	_paper_tween.tween_property(_paper, "scale", Vector2.ONE * display_scale, 0.55)
	await _paper_tween.finished


func hide_paper() -> void:
	_paper_order = -1
	if _paper:
		_paper.visible = false


func paper_order() -> int:
	return _paper_order


## One hop of the display paper's speaker (as the order plays).
func hop_paper() -> void:
	if _paper.visible:
		Fx.pulse_once(_paper, 0.05)


# --- the order card and the order list (clothing store, while a box is packed) ---------

## Order i's card goes to the inventory bar (flying from `from`, a screen
## rect: its copy on the board, if given) and its list comes up top right.
## Awaitable.
func show_order_hud(i: int, from := Rect2()) -> void:
	_card.customer = CUSTOMERS[i]
	_card.visible = true
	var dest_scale := card_bar_scale
	var dest := Vector2(card_bar_x, Episode.bar_center_y()) - OrderPaper.BASE_SIZE * dest_scale / 2.0
	_build_list(i)
	if _card_tween:
		_card_tween.kill()
	if from.size == Vector2.ZERO:
		_card.position = dest
		_card.scale = Vector2.ONE * dest_scale
		_list.visible = true
		_list.scale = Vector2.ONE
		return
	_list.visible = false
	_card.position = from.position
	_card.scale = Vector2.ONE * (from.size.x / OrderPaper.BASE_SIZE.x)
	_card_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_card_tween.tween_property(_card, "position", dest, 0.6)
	_card_tween.tween_property(_card, "scale", Vector2.ONE * dest_scale, 0.6)
	await _card_tween.finished
	if _list_order != i:
		return
	_list.visible = true
	_list.scale = Vector2.ONE * 0.2
	var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_list, "scale", Vector2.ONE, 0.35)
	await t.finished


# --- the twist's HUD: Julia's note and the wine -------------------------------------------

## The note flies off the board (from `from`, a screen rect) to the middle of
## the screen. Awaitable.
func show_note(from := Rect2()) -> void:
	_note.text = Phrases.text(Episode.language, NOTE_LINE).replace(". ", ".\n")
	_note.queue_redraw()
	_note.visible = true
	if from.size == Vector2.ZERO:
		_note.position = note_rect.position
		_note.scale = Vector2.ONE
		return
	_note.position = from.position
	_note.scale = Vector2.ONE * (from.size.x / note_rect.size.x)
	_note.rotation = -0.05
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(_note, "position", note_rect.position, 0.6)
	t.tween_property(_note, "scale", Vector2.ONE, 0.6)
	t.tween_property(_note, "rotation", 0.0, 0.6)
	await t.finished


func hide_note() -> void:
	if _note:
		_note.visible = false


func wine_slot() -> Vector2:
	return Vector2(wine_bar_x, Episode.bar_center_y())

func wine_node() -> Control:
	return _wine


## The bought bottle flies from a screen point into the bar (call after buy_wine).
func fly_wine_in(from: Vector2, from_height: float) -> void:
	_wine.texture = Episode.item_texture(wine_carried)
	_wine.set_meta("flying", true)
	_wine.visible = true
	_wine.position = from - _wine.size / 2.0
	_wine.scale = Vector2.ONE * (from_height / wine_bar_height)
	_wine_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_wine_tween.tween_property(_wine, "position", wine_slot() - _wine.size / 2.0, 0.6)
	_wine_tween.tween_property(_wine, "scale", Vector2.ONE, 0.6)
	await _wine_tween.finished
	_wine.remove_meta("flying")
	_update_hud()


func hide_order_hud() -> void:
	_list_order = -1
	if _card:
		_card.visible = false
		_list.visible = false


func _build_list(i: int) -> void:
	_list_order = i
	for c in _list.get_children():
		c.queue_free()
	_list.cells.clear()
	var head := Label.new()
	head.text = "%s %s" % [UiText.t("name_label", Episode.language), customer_name(CUSTOMERS[i], Episode.language)]
	head.position = Vector2(18, 8)
	head.size = Vector2(list_rect.size.x - 36.0, list_header_font_size * 1.4)
	var who := customer_name(CUSTOMERS[i], Episode.language)
	head.set_meta(HoverNames.META_TRANSLATE, func():
		return "%s %s" % [UiText.t("name_label", Episode.l1()), who])
	head.add_theme_font_size_override("font_size", list_header_font_size)
	head.add_theme_color_override("font_color", list_ink)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(head)
	var items: Array = orders[i]["items"]
	var ic := list_icon_size
	var box := ic * 1.25
	for n in items.size():
		var col: int = n / list_rows_per_col
		var cy := list_row_top + list_row_height * (n % list_rows_per_col + 0.5)
		var x: float = list_col_x[mini(col, list_col_x.size() - 1)]
		var num := Label.new()
		num.text = "%d." % (n + 1)
		num.position = Vector2(x, cy - list_font_size * 0.72)
		num.add_theme_font_size_override("font_size", list_font_size)
		num.add_theme_color_override("font_color", list_ink)
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_list.add_child(num)
		var sp := ListIcon.new()
		sp.ink = list_ink
		sp.size = Vector2(ic, ic)
		sp.position = Vector2(x + 34, cy - ic / 2.0)
		sp.pivot_offset = sp.size / 2.0
		sp.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		sp.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				sp.accept_event()
				list_item_pressed.emit(n))
		_list.add_child(sp)
		# One sketch per item in the phrase, shown as each is packed.
		var k := item_key(items[n])
		var info := Clothes.parse(k)
		var ss: float = box * (Clothes.SIZE_SCALE[info["size"]] if info["item"] == "shirt" else 1.0)
		var sketches: Array = []
		var x0 := x + 34 + ic + 6
		for m in int(items[n]["qty"]):
			var sketch := TextureRect.new()
			sketch.texture = Clothes.texture(k)
			sketch.modulate = Clothes.tint(k)
			sketch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			sketch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			sketch.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			sketch.size = Vector2(ss, ss)
			sketch.position = Vector2(x0 + m * list_sketch_step + (box - ss) / 2.0, cy - ss / 2.0)
			sketch.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_list.add_child(sketch)
			sketches.append(sketch)
		var check := ListIcon.new()
		check.kind = "check"
		check.size = Vector2(ic * 0.8, ic * 0.8)
		check.position = Vector2(x0 + (int(items[n]["qty"]) - 1) * list_sketch_step + box + 2, cy - check.size.y / 2.0)
		check.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_list.add_child(check)
		_list.cells.append({"speaker": sp, "sketches": sketches, "check": check, "qty": int(items[n]["qty"])})
	_update_list()


## Each packed item puts a sketch in its phrase's cell; a full cell gets a
## check mark.
func _update_list() -> void:
	if _list == null or _list_order < 0 or _list_order >= orders.size():
		return
	for n in _list.cells.size():
		var c: Dictionary = _list.cells[n]
		var got := phrase_packed(_list_order, n)
		for m in c["sketches"].size():
			c["sketches"][m].visible = m < got
		c["check"].visible = got >= c["qty"]


## One hop of item n's speaker on the list (as it's said).
func hop_list_item(n: int) -> void:
	if _list == null or not _list.visible or n >= _list.cells.size():
		return
	Fx.pulse_once(_list.cells[n]["speaker"], 0.3)


## Each place says where the HUD goes: the display paper, the order card and
## the list only show where a place puts them up, so a new place starts with
## them down.
func set_hud_mode(_mode: String) -> void:
	hide_paper()
	hide_order_hud()
	hide_note()
