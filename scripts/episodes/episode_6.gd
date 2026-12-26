class_name Episode6Story
extends Story
## Episode 6, "Pedidos": a busy day at Julia and Gabriel's café. Content and
## state; the café is cafe.gd, and this episode's act there is CafeShift,
## which runs the phases with CafePhone, CafeKitchen and CafeService.
##
## For now the episode is the kitchen only (PHONE_ORDERS is off): the phone
## orders and the pickups that follow them are parked, their code kept as is.
## When they come back (a later episode), the phone orders should use the
## kitchen's ordering: sizes, configurable items, 2–3 items an order.
##
## 1. Phone orders. Five calls, one from each of the five callers (Rosa,
##    Jorge, Carlos, María, Lucía), in a random order. Each fills an order
##    slip: the items (tablet), the pickup time (digital clock, 10:30 to
##    4:30) and for here or to go. The player asks the caller questions
##    (dialog buttons); later callers volunteer less (CALL_RAMP).
## 2. The kitchen. Gabriel calls six walk-in orders of 2–3 different items,
##    drinks first (KITCHEN_RAMP). The player builds each on the tray,
##    picking every drink's size and configuring composite items
##    (Cafe6Phrases.COMPOSITE) in an overlay (CafeConfig), graded on the bell.
## 3. Pickups. The clock moves on to each pickup time, in time order. For
##    here: Julia says whose order it is and which table they're at, and the
##    player takes the tray there. To go: the customer gives their name and
##    the player picks their bag. Three of the five find something wrong
##    (Gabriel was in a hurry) and complain; the player picks a reply, fixes
##    it and hands it back.
##
## Everything is drawn from `rng` at reset (see _draw_all), so every play is
## different; set rng_seed on the scene to replay one.

## The phone orders (phase 1) and the pickups (phase 3) are parked: off, the
## episode opens in the kitchen and ends after Gabriel's last order.
const PHONE_ORDERS := false
## The dining room after the kitchen (Julia's part; with the phone orders
## parked): CafeTables, drawn by _draw_tables().
const DINING := true
## The older dining room (CafeDining: one order per diner, by name, with
## mistakes to fix), parked. Its tables are the next few constants.
const DINING_ORDERS := false
## The dining room: a table in each of the nine cells, chairs only at these
## spots (CafeArt.CHAIR_ORDER degrees) and only at these tables (back
## center, middle left, middle right, front center).
const DINING_CHAIR_ANGLES := [90.0, 270.0, 210.0, 330.0, 30.0]
const DINING_CHAIR_CELLS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 2)]
## The ninth table's color ("la mesa rosada"; Episode 5 keeps its eight).
const NINTH_TABLE_COLOR := "pink"
## The dining room's diners (speaker ids), one for-here order each. All but
## SOLO_DINER sit at the DINING_CHAIR_CELLS tables (back chair); SOLO_DINER
## sits alone at a table without chairs (on her own, no chair drawn).
const DINERS := ["rosa", "jorge", "wine_seller", "isabella", "lucia"]
const SOLO_DINER := "lucia"
## The diners' orders, in the order they come: drinks and foods (plain items,
## a drink in a random size). DINING_MISTAKES of them come out of the kitchen
## wrong, one of each kind (dining_complaint):
##   "size"     a drink in the other size      "No, el té grande."
##   "wrong"    a food swapped for another     "Pedí una tostada, no un pastel."
##   "missing"  a food left off               "Me falta una sopa."
## The player fixes it on the tray (CafeRepair).
const DINING_RAMP := [
	{"drinks": 1, "foods": 1}, {"drinks": 1, "foods": 2},
	{"drinks": 2, "foods": 1}, {"drinks": 2, "foods": 2}, {"drinks": 1, "foods": 3},
]
const DINING_MISTAKES := ["size", "wrong", "missing"]

## The dining room (CafeTables): six characters, each there twice in different
## colors, three at each of four tables. Julia never uses a name.
const SERVE_CAST := {"m": ["jorge", "wine_seller", "juan"], "f": ["rosa", "lucia", "isabella"]}
## An outfit is one color, top and bottom; hats use the same eight.
const SERVE_COLORS := CafePhrases.TABLE_COLORS
## The seats: the three chairs behind the table (everyone's face shows).
const SERVE_SEATS := [210.0, 270.0, 330.0]
## Commands per act: A (a tray of drinks for a table), B (to someone by their
## outfit), C (by outfit and hat). B and C show four food trays.
const SERVE_B := 3
const SERVE_C := 3
## The second scene (Gabriel's): this many of its food orders come out of the
## kitchen with one mistake (half of them), at least one of each kind:
##   "wrong"    another food   "Pedí una sopa, no un pastel."
##   "missing"  a food left off  "Me falta una sopa."
const SERVE_MISTAKES := 3
## TESTING (temporary): every food order in Gabriel's scene has a mistake. Set false to go back to SERVE_MISTAKES.
const TEST_ALL_MISTAKES := true
const NOT_MINE_LINE := "s1"        # C: No, no es para mí.

const JULIA := "dress_owner"
const GABE := "baker"
const YOU := "you"
const CALLERS := Cafe6Phrases.CALLERS

# --- lines (Phrases) ---------------------------------------------------------------------
# Julia (J), Gabriel (G), every caller (C), the player (Y).
const HELLO_LINE := "g1"           # J, G: ¡Hola!
const WRONG_LINE := "r3"           # J, G: Uy, no.
const PERFECT_LINE := "r2"         # G: ¡Perfecto!
const THANKS_LINE := "r1"          # C: ¡Gracias!
const J_CALLS := "e6_j1"           # J: ¡Hola! Hoy hay muchas llamadas.
const J_PHONE := "e6_j2"           # J: ¿Puedes contestar el teléfono, por favor?
const J_TO_BACK := "e6_j3"         # J: Muy bien. Voy a la cocina.
const J_KITCHEN := "e6_j4"         # J: Gabriel necesita ayuda en la cocina.
const J_PICKUPS := "e6_j5"         # J: Ahora vienen los pedidos de esta mañana.
const J_END := "e6_j6"             # J: ¡Qué día! Muchas gracias.
const J_LEAVE := "e6_j7"           # J: Con permiso. Tengo que ir a la cocina.
const G_MORE := "e6_g6"            # G: ¡Hola! Hay más clientes.
const G_HELP := "e6_g1"            # G: ¡Hola! Necesito tu ayuda aquí.
const G_DONE := "e6_g2"            # G: ¡Gracias! Ahora preparo los pedidos de esta mañana.
const G_SORRY := "e6_g3"           # G: ¡Ay, perdón!
const G_MAKE := "e6_g5"            # G: Prepara esto. (before the first order)
const G_END := "e6_g4"             # G: ¡Sí, muchas gracias!
const G_BIG := "e6_fb_big"         # G: ¡Grande, no pequeño!
const G_SMALL := "e6_fb_small"     # G: ¡Pequeño, no grande!
const G_HOT := "e6_fb_hot"         # G: ¡Caliente!
const C_WANT := "e6_want"          # C: Quiero (+ items)
const C_ORDER := "e6_order"        # C: Quiero hacer un pedido.
const C_ARRIVE := "e6_arrive"      # C: Llego (+ a time: "Llego a las once.")
const C_ALSO := "e6_also"          # C: Sí, también (+ an item)
const C_NOTHING := "e6_nothing"    # C: No, nada más.
const C_HERE := "e6_here"          # C: Para aquí.
const C_TOGO := "e6_togo"          # C: Para llevar.
const C_NO_HERE := "e6_no_here"    # C: No, es para aquí.
const C_NO_TOGO := "e6_no_togo"    # C: No, es para llevar.
const C_NONO := "e6_nono"          # C: No, no. (+ the items again)
const C_NO := "e6_no"              # C: No, (+ a time)
const C_BYE := "e6_bye"            # C: Perfecto, gracias. Hasta luego.
const C_LATE := "e6_late"          # C: Uy, no, demasiado tarde.
const C_FIXED := "e6_fixed"        # C: ¡Ahora sí, gracias!
const C_WHAT := "e6_what"          # C: ¿Cómo?
## A diner's praise for an order that's right the first time (dining room):
## one of these, then "¡Gracias!".
const C_PRAISE := ["e6_pr_marvelous", "e6_pr_excellent", "e6_pr_good"]  # ¡Maravilloso! ¡Excelente! ¡Muy bueno!
## A diner's sigh before saying what's wrong with an order (voiced with a
## sigh: elevenlabs_performance.json): one of these, a pause, the complaint.
const C_SIGH := ["e6_hmm", "e6_uy"]  # Mmm... / Uy, no...
## Quiet reactions for any of the diners, with no exclamation marks: pleased
## ("calm and friendly, relieved") and not ("quietly disapproving", with a
## sigh or a tongue click: elevenlabs_performance.json). In the second scene,
## where orders have problems: the others at the table, after a complaint and
## after it's put right.
const C_GOOD := ["e6_ok_yes", "e6_ok_good", "e6_ok_thatsit", "e6_ok_great"]  # Sí, sí. / Bien, bien. / Eso es. / Qué bien.
const C_BAD := ["e6_bad_pity", "e6_bad_toobad", "e6_bad_unlucky", "e6_bad_no"]  # Qué pena. / Qué lástima. / Qué mala suerte. / No, no.
const C_COMPLAINTS := {
	"wrong": "e6_c_wrong",         # Esto no es lo que pedí. Pedí (+ an item)
	"missing": "e6_c_missing",     # Me falta (+ an item)
	"here": "e6_c_here",           # Pedí para aquí. (a for-here order in a bag: kind "togo")
	"sweet": "e6_c_sweet",         # Está muy dulce.
	"cold_m": "e6_c_cold_m",       # Está frío.
	"cold_f": "e6_c_cold_f",       # Está fría.
	"glass": "e6_c_glass",         # El vaso está sucio.
	"spoon": "e6_c_spoon",         # La cuchara está sucia.
}
## The player's questions on the phone, and replies at pickup (Y).
const Q_WHAT := "e6_y_what"        # ¿Qué desea?
const Q_MORE := "e6_y_more"        # ¿Algo más?
const Q_TIME := "e6_y_time"        # ¿A qué hora pasa?
const Q_HERE := "e6_y_here"        # ¿Para aquí o para llevar?
const R_SORRY := "e6_y_sorry"      # Lo siento, ahora lo cambio.
const R_GIVE := "e6_y_give"        # Aquí tiene.
const R_WELCOME := "e6_y_welcome"  # De nada.

## Each caller's own lines (the name is in them).
static func hi_line(c: String) -> String:
	return "e6_hi_" + c          # Hola, buenos días, soy Rosa.

static func pickup_line(c: String) -> String:
	return "e6_pick_" + c        # Hola, soy Rosa. Vengo a buscar mi pedido.

static func not_mine_line(c: String) -> String:
	return "e6_notmine_" + c     # No, ese no es mío. Soy Rosa.

## Complaints that name the fix, and ones that only name the problem.
const EXPLICIT := ["wrong", "togo", "missing"]
const IMPLICIT := ["sweet", "cold", "dirty"]

## The calls, in order: how many lines (items) and whether one is two of an
## item, and what the caller says before being asked.
##   "all": items, time and here/to-go; "items_time"; "items"; "partial": the
##   items but the last (¿Algo más?); "none": only "Quiero hacer un pedido."
const CALL_RAMP := [
	{"lines": 1, "double": false, "volunteer": "all"},
	{"lines": 2, "double": false, "volunteer": "items_time"},
	{"lines": 2, "double": true, "volunteer": "items"},
	{"lines": 3, "double": false, "volunteer": "partial"},
	{"lines": [2, 3], "double": false, "volunteer": "none"},
]
## The kitchen's orders, each 2–3 different items (4 was too much, Dec 2026): its drinks, then its
## foods (Gabriel says them in that order), each with how many "con" and "sin"
## changes it has and whether it's heated. No drink has a "sin" (their
## defaults are just the drink); only the sandwich has "sin" options and the
## microwave. Every order has a drink and a food, so drinks are only ever
## said first or in the middle, foods in the middle or last (k_forms()).
const KITCHEN_RAMP := [
	{"drinks": [{"con": 0}], "foods": [{"con": 0}]},
	{"drinks": [{"con": 1}], "foods": [{"con": 0}]},
	{"drinks": [{"con": 0}], "foods": [{"con": 0, "hot": true}, {"con": 0}]},
	{"drinks": [{"con": 1}, {"con": 0}], "foods": [{"con": 0, "sin": 1}]},
	{"drinks": [{"con": 1}, {"con": 0}], "foods": [{"con": 1}]},
	{"drinks": [{"con": 2}, {"con": 0}], "foods": [{"con": 1, "sin": 1}]},
]

## Silences (s): between a joined line's pieces, and between the separate
## lines of one turn (the caller's items, then the time).
@export_range(0.0, 1.0, 0.01) var join_gap_s := 0.0
@export_range(0.0, 1.5, 0.01) var line_gap_s := 0.35
## Help ladder: seconds with no action before the next cue.
@export var response_window_s := 9.0
## Background diners in the dining room during the pickups.
@export_range(0, 4) var background_diners := 3

## "arrive", "calls", "to_kitchen", "kitchen", "to_service", "service",
## "finale", "dining", "done".
var phase := "arrive"
## The five phone orders, in call order. Each:
##   caller, lines ([[item, qty], …]), time (minutes), here (bool),
##   volunteer, hold_last (bool: the last line comes only with ¿Algo más?),
##   complaint ("" / "wrong" / "togo" / "missing" / "sweet" / "cold" / "dirty"),
##   complaint_item (an item id), swapped (the wrong item, for "wrong"),
##   table (a color, for here), dir_level ("color" / "rel"), rel / anchor,
##   taken (the call is done), served (picked up).
var orders: Array = []
var call_index := 0
## Gabriel's six orders: {"lines": [{item, size, con, sin, hot}, …]}, drinks first.
var kitchen: Array = []
var kitchen_index := 0
## The pickups, in time order (indexes into `orders`).
var service_order: Array = []
var service_index := 0
## The dining room: cell -> table color. During the pickups 8 tables, one
## cell empty; in the dining phase (DINING) all nine. And the background
## diners' tables (pickups).
var tables := {}
var diners: Array = []
var complained := false  # Gabriel's "¡Ay, perdón!" comes once
## The dining phase: where each diner sits (speaker -> table color), and
## their orders in turn: {"diner", "table", "lines": [{item, size, con, sin,
## hot}, …] (what they ordered), "served" (what came out of the kitchen: the
## lines, or a mistake), "mistake": {} or {"kind", "item", "size"}}.
var dining_seats := {}
var dining_orders: Array = []
var dining_index := 0


## The draw happens in reset(), which Episode.reset() calls when an episode
## is picked; a launch that reopens this episode doesn't reset, so draw here.
func _ready() -> void:
	if orders.is_empty():
		reset()


func built() -> bool:
	return true

func at_start() -> bool:
	return phase == "arrive" or (not PHONE_ORDERS and phase == "kitchen" and kitchen_index == 0)

func start() -> void:
	Episode.go_to(Episode.TOWN_SCENE)

func reset() -> void:
	phase = "arrive" if PHONE_ORDERS else "kitchen"
	call_index = 0
	kitchen_index = 0
	service_index = 0
	dining_index = 0
	serve_round = 0
	complained = false
	help.level = 0
	super.reset()
	_draw_all()
	changed.emit()


func state_vars() -> Array:
	return ["phase", "orders", "call_index", "kitchen_index", "service_index", "complained",
			"dining_index", "serve_round", "people", "steps", "serve_trays"]


## Which part of the scene in the dining room is on (its steps' act), from 1.
func serve_part() -> int:
	return int(steps[mini(dining_index, steps.size() - 1)]["act"]) + 1


## The kitchen's orders, then each scene in the dining room in its three
## parts. (The phone orders and pickups, parked, have no scenes yet.)
func scene_title(place_id: String) -> String:
	if place_id != "cafe" or PHONE_ORDERS or DINING_ORDERS:
		return ""
	if phase == "kitchen":
		return _title("ep6_scene_kitchen").replace("{n}", str(kitchen_index + 1))
	if phase == "dining":
		if serve_round == serve_rounds.size() - 1 and dining_index >= steps.size():
			return _title("ep6_scene_end")
		return _title("ep6_scene_serve_%d" % serve_round).replace("{part}", str(serve_part()))
	return ""


func places() -> Array:
	return MAP_PLACES + ["cafe"]


func place_component(place_id: String, place: Node) -> Node:
	match place_id:
		"cafe":
			var act := CafeShift.new()
			act.place = place
			return act
		"produce":
			return Episode4Story.ClosedStand.new()
		"bakery", "clothing", "beverage":
			var empty := Episode5Story.EmptyShop.new()
			empty.shop = place
			return empty
	return null


func speaker_lines() -> Dictionary:
	var out := {}
	out[GABE] = [HELLO_LINE, WRONG_LINE, PERFECT_LINE, THANKS_LINE, C_NO, G_HELP, G_MAKE] \
		+ Cafe6Phrases.gabe_ids(k_forms())
	if not PHONE_ORDERS:
		if DINING and not DINING_ORDERS:
			# What can be said about a wrong tray: a food that's missing or not
			# what was ordered, instead of anything on the menu.
			var about: Array = [C_FIXED, C_COMPLAINTS["missing"], C_NONO] + C_SIGH
			for id in _foods():
				about += [Cafe6Phrases.ordered(id), Cafe6Phrases.item(id, 1, "solo")]
			about += Cafe6Phrases.ITEMS.map(Cafe6Phrases.not_item)
			for g in SERVE_CAST:
				for d in SERVE_CAST[g]:
					out[d] = [THANKS_LINE, NOT_MINE_LINE] + C_PRAISE + C_GOOD + C_BAD + about
			var serve := Cafe6Phrases.serve_ids(_foods(), SERVE_COLORS, _serve_table_colors())
			out[JULIA] = [J_LEAVE, J_END] + serve
			out[GABE] += [G_MORE, G_END] + serve
			out[YOU] = [R_SORRY]
		elif DINING:
			var julia: Array = [WRONG_LINE, J_END, Cafe6Phrases.ESTA]
			for c in CafePhrases.TABLE_COLORS + [NINTH_TABLE_COLOR]:
				julia.append(CafePhrases.at_table(c))
			# Every complaint a diner could make about any item (dining_complaint).
			var complaints: Array = [C_COMPLAINTS["wrong"], C_COMPLAINTS["missing"], C_NO, C_NONO, C_FIXED] + C_PRAISE + C_SIGH
			for id in Cafe6Phrases.ITEMS:
				complaints.append(Cafe6Phrases.ordered(id))
				complaints.append(Cafe6Phrases.not_item(id))
			for id in _foods():
				complaints.append(Cafe6Phrases.item(id, 1, "solo"))
			for id in Cafe6Phrases.DRINKS:
				complaints.append(Cafe6Phrases.item(id, 1, "solo"))
				for sz in Cafe6Phrases.SIZES:
					complaints.append(Cafe6Phrases.the_item(id, sz))
			for d in DINERS:
				julia.append(Cafe6Phrases.for_name(d))
				out[d] = [THANKS_LINE, C_WHAT, not_mine_line(d)] + complaints
			out[JULIA] = julia
			out[YOU] = [R_SORRY, R_GIVE, R_WELCOME]
		return out
	var caller_shared: Array = Cafe6Phrases.caller_ids() + [THANKS_LINE, C_WANT, C_ORDER, C_ARRIVE, C_ALSO,
		C_NOTHING, C_HERE, C_TOGO, C_NO_HERE, C_NO_TOGO, C_NONO, C_NO, C_BYE, C_LATE, C_FIXED, C_WHAT]
	caller_shared += C_COMPLAINTS.values()
	for c in CALLERS:
		out[c] = caller_shared + [hi_line(c), pickup_line(c), not_mine_line(c)]
	var julia: Array = [HELLO_LINE, WRONG_LINE, J_CALLS, J_PHONE, J_TO_BACK, J_KITCHEN, J_PICKUPS, J_END]
	julia += Cafe6Phrases.julia_ids()
	for col in CafePhrases.TABLE_COLORS:
		julia.append(CafePhrases.at_table(col))
		for d in CafePhrases.DIRS:
			julia.append(CafePhrases.next_to(d, col))
	out[JULIA] = julia
	out[GABE] += [G_DONE, G_SORRY, G_END]
	out[YOU] = [Q_WHAT, Q_MORE, Q_TIME, Q_HERE, R_SORRY, R_GIVE, R_WELCOME]
	return out


## Which k_item forms each item can be said in, from KITCHEN_RAMP: where in
## an order it can stand and whether something follows it (see kitchen_pieces).
func k_forms() -> Dictionary:
	var out := {}
	for r in KITCHEN_RAMP:
		var specs: Array = []
		for d in r.get("drinks", []):
			specs.append([Cafe6Phrases.DRINKS, d])
		for f in r.get("foods", []):
			specs.append([_foods(), f])
		for n in specs.size():
			var spec: Dictionary = specs[n][1]
			var has_mods: bool = spec.get("con", 0) + spec.get("sin", 0) > 0 or spec.get("hot", false)
			for id in _fits(specs[n][0], spec):
				var f := _k_form(n, specs.size(), has_mods)
				if not out.has(id):
					out[id] = []
				if not f in out[id]:
					out[id].append(f)
	return out


## The k_item form for the nth of `count` items: first ("Un té grande"),
## middle ("una tostada,") or last ("y un sándwich."); "lead" when its
## modifiers or the "y …" item come next, "comma" before another middle item.
static func _k_form(n: int, count: int, has_mods: bool) -> String:
	if n == count - 1 and count > 1:
		return "ylead" if has_mods else "yplain"
	var pre := "" if n == 0 else "m"
	if has_mods or n == count - 2:
		return pre + "lead"
	if count == 1:
		return "plain"
	return pre + "comma"


static func _foods() -> Array:
	return Cafe6Phrases.ITEMS.filter(func(i): return not i in Cafe6Phrases.DRINKS)


# --- the draw --------------------------------------------------------------------------------

func _draw_all() -> void:
	_draw_kitchen()
	if PHONE_ORDERS:
		_draw_calls()
		_draw_service()
	elif DINING and DINING_ORDERS:
		_draw_dining()
	elif DINING:
		_draw_tables()


# The dining room's draw. `people` (12): {who, gender, table (color), seat
# (chair angle), clothes, hat, pair: "" / "clothes" / "hat"}. The two tricky
# tables each have a pair only one detail tells apart:
#   "clothes"  two of one gender in the same color, different hats
#   "hat"      two of the other gender in the same hat, different clothes
# `steps`: {act: 0–2, item, table, person (index, or -1 for a whole table)}.
# `serve_trays`: each act's trays (items, left to right).
# All that twice: `serve_rounds` holds Julia's scene and Gabriel's (the same
# tables, new people); these are the one being played (`serve_round`).
# In Gabriel's, SERVE_MISTAKES of the food steps also have "lines" (what the
# person ordered), "served" (what came out of the kitchen) and "mistake".
var serve_rounds: Array = []
var serve_round := 0
var people: Array = []
var steps: Array = []
var serve_trays: Array = []


static func _serve_table_colors() -> Array:
	return CafePhrases.TABLE_COLORS + [NINTH_TABLE_COLOR]


func _draw_tables() -> void:
	var colors: Array = shuffled(_serve_table_colors()).slice(0, 4)
	tables = {}
	var cells := _serve_cells()
	for i in 4:
		tables[cells[i]] = colors[i]
	serve_rounds = []
	for n in 2:
		var tries := 0
		while not _try_people(shuffled(colors)):
			tries += 1
			if tries > 2000:
				push_error("Episode 6: no dining room fits the rules")
				break
		if n == 1:
			_draw_mistakes()
		serve_rounds.append({"people": people, "steps": steps, "trays": serve_trays})
	set_serve_round(0)


func set_serve_round(n: int) -> void:
	serve_round = n
	dining_index = 0
	people = serve_rounds[n]["people"]
	steps = serve_rounds[n]["steps"]
	serve_trays = serve_rounds[n]["trays"]


## Who runs the dining room in this scene.
func serve_host() -> String:
	return [JULIA, GABE][serve_round]


## Spoils SERVE_MISTAKES of the food steps. The food that's wanted instead (or
## as well) isn't on any of that act's trays: it has to come from the kitchen.
func _draw_mistakes() -> void:
	var food: Array = range(steps.size()).filter(func(i): return steps[i]["act"] > 0)
	var kinds: Array = ["wrong", "missing"]
	while kinds.size() < SERVE_MISTAKES:
		kinds.append(pick(["wrong", "missing"]))
	kinds = shuffled(kinds)
	var bad: Array = shuffled(food) if TEST_ALL_MISTAKES else shuffled(food).slice(0, SERVE_MISTAKES)
	while kinds.size() < bad.size():
		kinds.append(pick(["wrong", "missing"]))
	for i in bad.size():
		var s: Dictionary = steps[bad[i]]
		var item: String = s["item"]
		var want: String = pick(_foods().filter(func(f): return not f in serve_trays[s["act"]]))
		s["served"] = [_plain(item)]
		s["lines"] = [_plain(want)] if kinds[i] == "wrong" else [_plain(item), _plain(want)]
		s["mistake"] = {"kind": kinds[i], "item": want, "size": ""}
		if kinds[i] == "wrong":
			s["mistake"]["got"] = item


static func _plain(id: String) -> Dictionary:
	return {"item": id, "size": "", "con": [], "sin": [], "hot": false}


## What a step leaves on the table once it's done.
static func step_items(s: Dictionary) -> Array:
	return s["lines"].map(func(l): return l["item"]) if s.has("lines") else [s["item"]]


## One try at the people and their orders (false: a rule can't be met).
func _try_people(colors: Array) -> bool:
	# Everyone twice. The tricky pairs first, then the rest fill the tables.
	var g: String = pick(["m", "f"])
	var other := "f" if g == "m" else "m"
	var seated := [[], [], [], []]  # by table: [who, gender, pair]
	var left := {"m": SERVE_CAST["m"] + SERVE_CAST["m"], "f": SERVE_CAST["f"] + SERVE_CAST["f"]}
	for t in 2:
		var sex: String = [g, other][t]
		for who in shuffled(SERVE_CAST[sex]).slice(0, 2):
			seated[t].append([who, sex, ["clothes", "hat"][t]])
			left[sex].erase(who)
	var rest: Array = []
	for sex in left:
		for who in left[sex]:
			rest.append([who, sex, ""])
	rest = shuffled(rest)
	for t in [0, 1, 2, 2, 2, 3, 3, 3]:
		seated[t].append(rest.pop_back())
	for t in 4:
		var whos: Array = seated[t].map(func(p): return p[0])
		var sexes: Array = seated[t].map(func(p): return p[1])
		for who in whos:  # nobody beside their own double
			if whos.count(who) > 1:
				return false
		if t >= 2 and not ("m" in sexes and "f" in sexes):
			return false
	# Colors. Nobody's hat matches their outfit.
	var c: Array = shuffled(SERVE_COLORS)
	var pair_clothes: Array = [c[0], c[0], c[1], c[2]]
	if rng.randf() < 0.4:  # the second pair may share the first one's color
		pair_clothes[2] = c[0]
	var h1: Array = shuffled(SERVE_COLORS.filter(func(x): return x != c[0]))
	var shared: String = pick(SERVE_COLORS.filter(func(x): return not x in pair_clothes.slice(2)))
	var pair_hats: Array = [h1[0], h1[1], shared, shared]
	people = []
	for t in 4:
		var seats: Array = shuffled(SERVE_SEATS)
		var looks: Array = []
		for i in 3:
			var p: Array = seated[t][i]
			var clothes: String
			var hat: String
			if p[2] != "":
				clothes = pair_clothes[t * 2 + i]
				hat = pair_hats[t * 2 + i]
			else:
				clothes = pick(SERVE_COLORS)
				hat = pick(SERVE_COLORS.filter(func(x): return x != clothes))
			var look := [p[1], clothes, hat]
			if look in looks:
				return false  # two alike at one table
			looks.append(look)
			people.append({"who": p[0], "gender": p[1], "table": colors[t], "seat": seats[i],
				"clothes": clothes, "hat": hat, "pair": p[2]})
	return _draw_steps(colors, pair_clothes)


## The commands. False if the room hasn't enough people to single out.
func _draw_steps(colors: Array, pair_clothes: Array) -> bool:
	steps = []
	# A: each drink to a table.
	var drinks: Array = shuffled(Cafe6Phrases.SERVE_DRINKS)
	var to: Array = shuffled(colors)
	for i in 4:
		steps.append({"act": 0, "item": drinks[i], "table": to[i], "person": -1})
	# B: "the man in red", so nobody else in the room fits. Not the tricky
	# pairs, nor anyone in their colors.
	var alone: Array = range(people.size()).filter(func(i):
		var p: Dictionary = people[i]
		return p["pair"] == "" and not p["clothes"] in pair_clothes and people.filter(func(q):
			return q["gender"] == p["gender"] and q["clothes"] == p["clothes"]).size() == 1)
	if alone.size() < SERVE_B:
		return false
	var b: Array = shuffled(alone).slice(0, SERVE_B)
	var food_b: Array = shuffled(_foods()).slice(0, 4)
	for i in SERVE_B:
		steps.append({"act": 1, "item": food_b[i], "table": people[b[i]]["table"], "person": b[i]})
	# C: "the man in red with the green hat", one from each tricky pair and
	# others not served yet. Nobody else in the room looks the same.
	var one_look: Array = range(people.size()).filter(func(i):
		var p: Dictionary = people[i]
		var look := [p["gender"], p["clothes"], p["hat"]]
		return people.filter(func(q): return [q["gender"], q["clothes"], q["hat"]] == look).size() == 1)
	var who: Array = []
	for pair in ["clothes", "hat"]:
		var of_pair: Array = one_look.filter(func(i): return people[i]["pair"] == pair)
		if of_pair.is_empty():
			return false
		who.append(pick(of_pair))
	var others: Array = one_look.filter(func(i): return people[i]["pair"] == "" and not i in b)
	if others.size() < SERVE_C - 2:
		return false
	who += shuffled(others).slice(0, SERVE_C - 2)
	who = shuffled(who)
	var food_c: Array = shuffled(_foods()).slice(0, 4)
	for i in SERVE_C:
		steps.append({"act": 2, "item": food_c[i], "table": people[who[i]]["table"], "person": who[i]})
	serve_trays = [shuffled(drinks), shuffled(food_b), shuffled(food_c)]
	return true


## Four cells for the tables, none right in front of another (a diner's head
## would cover the table behind).
func _serve_cells() -> Array:
	while true:
		var cells: Array = shuffled(CafeRoom.all_cells()).slice(0, 4)
		if cells.all(func(a): return not (a + Vector2i(0, 1)) in cells):
			return cells
	return []


## Julia's command for a step, in pieces.
func serve_pieces(s: Dictionary) -> Array:
	if s["act"] == 0:
		return [Cafe6Phrases.take_all(s["item"]), Cafe6Phrases.to_table(s["table"])]
	var p: Dictionary = people[s["person"]]
	if s["act"] == 1:
		return [Cafe6Phrases.take(s["item"]), Cafe6Phrases.to_person(p["gender"], p["clothes"], true)]
	return [Cafe6Phrases.take(s["item"]), Cafe6Phrases.to_person(p["gender"], p["clothes"], false),
		Cafe6Phrases.with_hat(p["hat"])]


## The dining phase's room: the eight colors and the ninth table on the nine
## cells, shuffled.
func _draw_dining() -> void:
	tables = {}
	var cells: Array = shuffled(CafeRoom.all_cells())
	var colors: Array = shuffled(CafePhrases.TABLE_COLORS) + [NINTH_TABLE_COLOR]
	colors = shuffled(colors)
	for i in cells.size():
		tables[cells[i]] = colors[i]
	# A diner at each table with chairs, and their orders in a random order.
	dining_seats = {}
	var seats: Array = shuffled(DINING_CHAIR_CELLS)
	var who: Array = shuffled(DINERS.filter(func(d): return d != SOLO_DINER))
	for i in who.size():
		dining_seats[who[i]] = tables[seats[i]]
	var bare: Array = CafeRoom.all_cells().filter(func(c): return not c in DINING_CHAIR_CELLS)
	dining_seats[SOLO_DINER] = tables[pick(bare)]
	dining_orders = []
	var order: Array = shuffled(DINERS)
	for n in order.size():
		var r: Dictionary = DINING_RAMP[n]
		var lines: Array = []
		var used: Array = []
		for k in r["drinks"]:
			lines.append(_kitchen_line(Cafe6Phrases.DRINKS, {}, used))
		for k in r["foods"]:
			lines.append(_kitchen_line(_foods(), {}, used))
		dining_orders.append({"diner": order[n], "table": dining_seats[order[n]], "lines": lines,
			"served": lines.duplicate(true), "mistake": {}})
	# Mistakes in DINING_MISTAKES.size() of the orders, one of each kind.
	var bad: Array = shuffled(range(dining_orders.size())).slice(0, DINING_MISTAKES.size())
	var kinds: Array = shuffled(DINING_MISTAKES)
	for i in bad.size():
		_dining_mistake(dining_orders[bad[i]], kinds[i])


## Spoils an order's "served" lines with one mistake of `kind`.
func _dining_mistake(o: Dictionary, kind: String) -> void:
	var served: Array = o["served"]
	var drinks: Array = []
	var foods: Array = []
	for i in served.size():
		if served[i]["item"] in Cafe6Phrases.DRINKS:
			drinks.append(i)
		else:
			foods.append(i)
	match kind:
		"size":
			var i: int = pick(drinks)
			var l: Dictionary = served[i]
			o["mistake"] = {"kind": "size", "item": l["item"], "size": l["size"]}
			l["size"] = "small" if l["size"] == "big" else "big"
		"wrong":
			var i: int = pick(foods)
			var l: Dictionary = served[i]
			var ordered: Array = served.map(func(x): return x["item"])
			var other: String = pick(_foods().filter(func(f): return not f in ordered))
			o["mistake"] = {"kind": "wrong", "item": l["item"], "size": "", "got": other}
			served[i] = {"item": other, "size": "", "con": [], "sin": [], "hot": false}
		"missing":
			var i: int = pick(foods)
			o["mistake"] = {"kind": "missing", "item": served[i]["item"], "size": ""}
			served.remove_at(i)


## What a diner says about what's wrong on their tray. `wrong` is
## CafeRepair.first_wrong(): ["size", item, size wanted], ["wrong", item
## wanted, item brought instead], ["missing", item], ["extra"] (something not
## ordered, nothing missing), or [] (right).
static func dining_complaint(wrong: Array) -> Array:
	match wrong[0] if not wrong.is_empty() else "":
		"size":
			return [C_NO, Cafe6Phrases.the_item(wrong[1], wrong[2])]
		"wrong":  # "Pedí una tostada, no un pastel."
			if wrong.size() > 2:
				return [Cafe6Phrases.ordered(wrong[1]), Cafe6Phrases.not_item(wrong[2])]
			return [C_COMPLAINTS["wrong"], Cafe6Phrases.item(wrong[1], 1, "solo")]
		"missing":
			return [C_COMPLAINTS["missing"], Cafe6Phrases.item(wrong[1], 1, "solo")]
		"extra":
			return [C_NONO]
	return []


## The complaint about an order's mistake as it came out of the kitchen.
static func mistake_wrong(o: Dictionary) -> Array:
	var m: Dictionary = o["mistake"]
	match m.get("kind", ""):
		"size":
			return ["size", m["item"], m["size"]]
		"wrong":
			return ["wrong", m["item"], m["got"]]
		"missing":
			return ["missing", m["item"]]
	return []


func current_dining() -> Dictionary:
	return dining_orders[dining_index] if dining_index < dining_orders.size() else {}


func next_dining() -> void:
	dining_index += 1
	help.level = 0
	changed.emit()


## Julia's directions for a dining order: "Es para Rosa." / "Está" + "en la
## mesa roja." (by color only, for now).
func dining_turns(o: Dictionary) -> Array:
	return [[Cafe6Phrases.for_name(o["diner"])], [Cafe6Phrases.ESTA, CafePhrases.at_table(o["table"])]]


func _draw_calls() -> void:
	orders = []
	var callers: Array = shuffled(CALLERS)
	var times: Array = shuffled(Cafe6Phrases.times()).slice(0, 5)
	if times.max() < 750:  # at least one at 12:30 or later ("a la una" can come up)
		var late: Array = Cafe6Phrases.times().filter(func(m): return m >= 750 and not m in times)
		times[0] = pick(late)
	var here: Array = shuffled([true, true, false, false, rng.randf() < 0.5])
	for n in 5:
		var r: Dictionary = CALL_RAMP[n]
		var count: int = r["lines"] if r["lines"] is int else rng.randi_range(r["lines"][0], r["lines"][1])
		var items: Array = shuffled(Cafe6Phrases.ITEMS).slice(0, count)
		var lines: Array = []
		for id in items:
			lines.append([id, 1])
		if r["double"]:
			# One line becomes two of an item: swap a pluralizable item in if needed.
			var k := -1
			for i in lines.size():
				if lines[i][0] in Cafe6Phrases.PLURAL:
					k = i
			if k == -1:
				var options: Array = Cafe6Phrases.PLURAL.filter(func(p): return not p in items)
				k = 0
				lines[0][0] = pick(options)
			lines[k][1] = 2
		var vol: String = r["volunteer"]
		orders.append({
			"caller": callers[n], "lines": lines, "time": times[n], "here": here[n],
			"volunteer": vol, "hold_last": vol == "partial" or (vol == "none" and lines.size() >= 3),
			"complaint": "", "complaint_item": "", "swapped": "", "table": "", "dir_level": "color",
			"rel": "", "anchor": "", "taken": false, "served": false,
		})


func _draw_kitchen() -> void:
	kitchen = []
	for r in KITCHEN_RAMP:
		var lines: Array = []
		var used: Array = []
		for d in r.get("drinks", []):
			lines.append(_kitchen_line(Cafe6Phrases.DRINKS, d, used))
		for f in r.get("foods", []):
			lines.append(_kitchen_line(_foods(), f, used))
		kitchen.append({"lines": lines})


## The items in `pool` that allow `spec`'s count of con / sin changes (and
## heating).
static func _fits(pool: Array, spec: Dictionary) -> Array:
	var n_con: int = spec.get("con", 0)
	var n_sin: int = spec.get("sin", 0)
	var want_hot: bool = spec.get("hot", false)
	return pool.filter(func(i):
		var m: Dictionary = Cafe6Phrases.mods(i)
		if want_hot and not m["hot"]:
			return false
		return m["con"].size() >= n_con and m["sin"].size() >= n_sin)


## One kitchen item with `spec`'s changes, not one already in the order
## (`used`, which it's added to).
func _kitchen_line(pool: Array, spec: Dictionary, used: Array) -> Dictionary:
	var fits := _fits(pool, spec).filter(func(i): return not i in used)
	if fits.is_empty():
		fits = pool.filter(func(i): return not i in used)
	var id: String = pick(fits)
	used.append(id)
	var m: Dictionary = Cafe6Phrases.mods(id)
	var want_hot: bool = spec.get("hot", false)
	var sin: Array = shuffled(m["sin"]).slice(0, spec.get("sin", 0))
	var con: Array = shuffled(m["con"]).slice(0, spec.get("con", 0))
	var size := ""
	if id in Cafe6Phrases.DRINKS:
		size = pick(Cafe6Phrases.SIZES)
	return {"item": id, "size": size, "con": con, "sin": sin, "hot": want_hot and m["hot"]}


func _draw_service() -> void:
	# Pickups in time order.
	var idx: Array = range(orders.size())
	idx.sort_custom(func(a, b): return orders[a]["time"] < orders[b]["time"])
	service_order = idx
	# The dining room: 8 tables in the 9 cells.
	tables = {}
	var cells: Array = shuffled(CafeRoom.all_cells())
	var colors: Array = shuffled(CafePhrases.TABLE_COLORS)
	for i in colors.size():
		tables[cells[i]] = colors[i]
	# Tables for the for-here customers, and how Julia says where they are:
	# the first by color only, the rest by a neighboring table.
	var free: Array = shuffled(tables.keys())
	var n_here := 0
	for k in service_order:
		var o: Dictionary = orders[k]
		if not o["here"]:
			continue
		var cell: Vector2i = free.pop_back()
		o["table"] = tables[cell]
		o["dir_level"] = "color" if n_here == 0 else "rel"
		if o["dir_level"] == "rel":
			var anchors: Array = []
			for d in CafePhrases.DIRS:
				var from: Vector2i = cell - Episode5Story.DIRS[d]
				if tables.has(from):
					anchors.append([d, tables[from]])
			if anchors.is_empty():
				o["dir_level"] = "color"
			else:
				var a: Array = pick(anchors)
				o["rel"] = a[0]
				o["anchor"] = a[1]
		n_here += 1
	diners = []
	for k in mini(background_diners, free.size()):
		diners.append(tables[free[k]])
	_draw_complaints()


## Three of the five pickups complain: the first of them about something
## that names its fix, the last about something that doesn't.
func _draw_complaints() -> void:
	for attempt in 60:
		var chosen: Array = shuffled(range(5)).slice(0, 3)
		chosen.sort()
		var plan := []
		var ok := true
		for j in 3:
			var o: Dictionary = orders[service_order[chosen[j]]]
			var kinds: Array = EXPLICIT if j == 0 else (IMPLICIT if j == 2 else EXPLICIT + IMPLICIT)
			var options: Array = []
			for kind in shuffled(kinds):
				var item := _complaint_item(kind, o)
				if item != "" or (kind == "togo" and o["here"]):
					options.append([kind, item])
			if options.is_empty():
				ok = false
				break
			plan.append([o, options[0]])
		if not ok:
			continue
		for p in plan:
			var o: Dictionary = p[0]
			o["complaint"] = p[1][0]
			o["complaint_item"] = p[1][1]
			if o["complaint"] == "wrong":
				var others: Array = Cafe6Phrases.ITEMS.filter(func(i):
					return i != o["complaint_item"] and not o["lines"].any(func(l): return l[0] == i))
				o["swapped"] = pick(others)
		return


## The item a complaint is about in this order ("" if it can't be made).
func _complaint_item(kind: String, o: Dictionary) -> String:
	var singles: Array = o["lines"].filter(func(l): return l[1] == 1).map(func(l): return l[0])
	var all: Array = o["lines"].map(func(l): return l[0])
	var pool: Array = []
	match kind:
		"wrong":
			pool = singles
		"missing":
			if o["lines"].size() >= 2:
				pool = singles
		"togo":
			return ""
		"sweet":
			pool = all.filter(func(i): return i in ["cafe", "te"])
		"cold":
			pool = all.filter(func(i): return i in Cafe6Phrases.HOT)
		"dirty":
			pool = all.filter(func(i): return i in ["jugo", "agua", "cerveza", "sopa"])
	return "" if pool.is_empty() else pick(pool)


# --- the calls ---------------------------------------------------------------------------------

func current_order() -> Dictionary:
	return orders[call_index] if call_index < orders.size() else {}


## The item pieces of an order's lines (all, or all but the held-back last).
static func list_pieces(lines: Array) -> Array:
	var out: Array = []
	if lines.size() == 1:
		return [Cafe6Phrases.item(lines[0][0], lines[0][1], "solo")]
	for i in lines.size():
		var form := "fin" if i == lines.size() - 1 else "mid"
		out.append(Cafe6Phrases.item(lines[i][0], lines[i][1], form))
	return out


## The lines the caller says before "¿Algo más?".
func said_lines(o: Dictionary) -> Array:
	var lines: Array = o["lines"]
	return lines.slice(0, lines.size() - 1) if o["hold_last"] else lines


func items_pieces(o: Dictionary) -> Array:
	return [C_WANT] + list_pieces(said_lines(o))


func also_pieces(o: Dictionary) -> Array:
	var last: Array = o["lines"][-1]
	return [C_ALSO, Cafe6Phrases.item(last[0], last[1], "solo")]


## The time as an answer to "¿A qué hora pasa?": "A las once."
func time_pieces(o: Dictionary) -> Array:
	return [Cafe6Phrases.time(o["time"])]


## The time when the caller gives it unasked, its own sentence: "Llego a las once."
func arrive_pieces(o: Dictionary) -> Array:
	return [C_ARRIVE, Cafe6Phrases.time(o["time"])]


func here_pieces(o: Dictionary) -> Array:
	return [C_HERE if o["here"] else C_TOGO]


## The order as {item: qty}, for checking the slip.
static func as_counts(lines: Array) -> Dictionary:
	var out := {}
	for l in lines:
		out[l[0]] = out.get(l[0], 0) + l[1]
	return out


func next_call() -> void:
	orders[call_index]["taken"] = true
	call_index += 1
	if call_index >= orders.size():
		phase = "to_kitchen"
	help.level = 0
	changed.emit()


# --- the kitchen --------------------------------------------------------------------------------

func current_kitchen() -> Dictionary:
	return kitchen[kitchen_index] if kitchen_index < kitchen.size() else {}


## Gabriel's order, as pieces: "Un té grande" "con limón," "una tostada" "y
## un sándwich" "sin tomate." (forms: _k_form).
static func kitchen_pieces(k: Dictionary) -> Array:
	var out: Array = []
	var lines: Array = k["lines"]
	for n in lines.size():
		var l: Dictionary = lines[n]
		var mods := line_mods(l)
		var last_line := n == lines.size() - 1
		out.append(Cafe6Phrases.k_item(l["item"], l["size"], _k_form(n, lines.size(), not mods.is_empty())))
		for i in mods.size():
			var end := last_line and i == mods.size() - 1
			out.append(Cafe6Phrases.mod(mods[i][0], mods[i][1], "fin" if end else "mid"))
	return out


## An order line's modifiers, in the order they're said: [["con", a], …,
## ["sin", a], …, ["hot", ""]].
static func line_mods(l: Dictionary) -> Array:
	var mods: Array = []
	for a in l["con"]:
		mods.append(["con", a])
	for a in l["sin"]:
		mods.append(["sin", a])
	if l["hot"]:
		mods.append(["hot", ""])
	return mods


## Gabriel's correction at the bell: "No, el té grande." / "No, el té con
## limón." / "No, el sándwich caliente." `kind` "size" (with the size wanted),
## "con" / "sin" (with an add-on) or "hot".
static func correction_pieces(item: String, kind: String, what := "") -> Array:
	match kind:
		"size":
			return [C_NO, Cafe6Phrases.the_item(item, what)]
		"hot":
			return [C_NO, Cafe6Phrases.the_item(item), Cafe6Phrases.mod("hot", "", "fin")]
	return [C_NO, Cafe6Phrases.the_item(item), Cafe6Phrases.mod(kind, what, "fin")]


func next_kitchen() -> void:
	kitchen_index += 1
	if kitchen_index >= kitchen.size():
		phase = "to_service" if PHONE_ORDERS else ("dining" if DINING else "done")
	help.level = 0
	changed.emit()


# --- the pickups --------------------------------------------------------------------------------

func current_pickup() -> Dictionary:
	return orders[service_order[service_index]] if service_index < service_order.size() else {}


## The clock time before the current pickup (10:00 before the first).
func previous_time() -> int:
	if service_index == 0:
		return Cafe6Phrases.START_TIME
	return orders[service_order[service_index - 1]]["time"]


## A half hour between the last pickup and this one that's nobody's pickup
## time, shown on the way (or -1 if they're too close).
func intermediate_time() -> int:
	var from := previous_time()
	var to: int = current_pickup()["time"]
	var taken: Array = orders.map(func(o): return o["time"])
	var mids: Array = []
	var m := from + 30
	while m < to:
		if not m in taken:
			mids.append(m)
		m += 30
	if mids.is_empty():
		return -1
	return mids[mids.size() / 2]


## Julia's "Es para Rosa." and where they're sitting.
func where_pieces(o: Dictionary) -> Array:
	if o["dir_level"] == "rel":
		return [Cafe6Phrases.ESTA_MESA, CafePhrases.next_to(o["rel"], o["anchor"])]
	return [Cafe6Phrases.ESTA, CafePhrases.at_table(o["table"])]


func complaint_pieces(o: Dictionary) -> Array:
	var item: String = o["complaint_item"]
	match o["complaint"]:
		"wrong":
			return [C_COMPLAINTS["wrong"], Cafe6Phrases.item(item, 1, "solo")]
		"missing":
			return [C_COMPLAINTS["missing"], Cafe6Phrases.item(item, 1, "solo")]
		"togo":  # a for-here order Gabriel bagged
			return [C_COMPLAINTS["here"]]
		"sweet":
			return [C_COMPLAINTS["sweet"]]
		"cold":
			return [C_COMPLAINTS["cold_f"] if item in Cafe6Phrases.FEMININE else C_COMPLAINTS["cold_m"]]
		"dirty":
			return [C_COMPLAINTS["spoon"] if item == "sopa" else C_COMPLAINTS["glass"]]
	return []


## The fix a complaint needs (CafeService's fix tools): "item:<id>",
## "bag", "plate", "remake", "heat", "glass", "spoon".
static func fix_for(o: Dictionary) -> String:
	match o["complaint"]:
		"wrong", "missing":
			return "item:" + o["complaint_item"]
		"togo":
			return "plate"
		"sweet":
			return "remake"
		"cold":
			return "heat"
		"dirty":
			return "spoon" if o["complaint_item"] == "sopa" else "glass"
	return ""


func next_pickup() -> void:
	orders[service_order[service_index]]["served"] = true
	service_index += 1
	if service_index >= service_order.size():
		phase = "finale"
	help.level = 0
	changed.emit()


## Names on the to-go bags: the to-go customers still to come, plus
## lookalikes so there are always four.
const LOOKALIKES := {"maria": "Mario", "lucia": "Lucas", "wine_seller": "Carla", "rosa": "Rocío",
	"jorge": "Jordi"}

func bag_names() -> Array:
	var names: Array = []
	for k in service_order.slice(service_index):
		var o: Dictionary = orders[k]
		if not o["here"]:
			names.append(Cafe6Phrases.name_of(o["caller"], Episode.language))
	var me: Dictionary = current_pickup()
	var extra: Array = []
	if not me.is_empty() and LOOKALIKES.has(me["caller"]):
		extra.append(LOOKALIKES[me["caller"]])
	for v in shuffled(LOOKALIKES.values()):
		if not v in extra:
			extra.append(v)
	for v in extra:
		if names.size() >= 4:
			break
		if not v in names:
			names.append(v)
	return shuffled(names)


# --- joined lines ---------------------------------------------------------------------------------

## Plays pieces back to back in one voice, captioned as one line. False if
## cut off. `phone` plays them through the phone filter.
func play_joined(pieces: Array, sp: String, phone := false) -> bool:
	if phone:
		Episode.voice_bus_override = Episode.PHONE_BUS
	Episode.remember(pieces, sp)
	Episode.captions.show_joined(pieces)
	var ok := true
	for n in pieces.size():
		if not await Episode.play_line(pieces[n], sp, false):
			ok = false
			break
		if n < pieces.size() - 1 and join_gap_s > 0.0:
			var serial: int = Episode._serial
			await get_tree().create_timer(join_gap_s, false).timeout
			if Episode._serial != serial:
				ok = false
				break
	Episode.captions.line_done()
	if phone:
		Episode.voice_bus_override = ""
	return ok


## Several joined lines in a row (the caller's items, then the time, …).
func play_turns(turns: Array, sp: String, phone := false) -> bool:
	for n in turns.size():
		if not await play_joined(turns[n], sp, phone):
			return false
		if n < turns.size() - 1:
			var serial: int = Episode._serial
			await get_tree().create_timer(line_gap_s, false).timeout
			if Episode._serial != serial:
				return false
	return true


# --- map help ---------------------------------------------------------------------------------

func help_active() -> bool:
	return Episode.intro_shown and phase != "done"

func help_target() -> String:
	return "cafe"

func help_line() -> Array:
	return []


# --- debug ---------------------------------------------------------------------------------

func debug_text() -> String:
	return "%s · call %d · kitchen %d · pickup %d" % [phase, call_index, kitchen_index, service_index]


func debug_jumps() -> Array[Callable]:
	if not PHONE_ORDERS:
		if DINING:
			return [debug_kitchen, debug_last_kitchen, debug_dining, debug_serve.bind(0, 1), debug_serve.bind(0, 2), debug_serve.bind(0, 3), debug_serve.bind(1, 1), debug_finale]
		return [debug_kitchen, debug_last_kitchen, debug_finale]
	return [debug_calls, debug_last_call, debug_kitchen, debug_service, debug_finale]


const CAFE_SCENE := "res://scenes/cafe.tscn"

func _debug_go(make: Callable) -> void:
	Episode.reset()
	Episode.debug_enter(6)
	make.call()
	Episode.go_to(CAFE_SCENE)

## Key 1: the first call (Julia's hello skipped).
func debug_calls() -> void:
	_debug_go(func(): phase = "calls")

## Key 2: the fifth call.
func debug_last_call() -> void:
	_debug_go(func():
		phase = "calls"
		while call_index < 4:
			orders[call_index]["taken"] = true
			call_index += 1)

## The kitchen (key 3; key 1 with the phone orders parked).
func debug_kitchen() -> void:
	_debug_go(func():
		for o in orders:
			o["taken"] = true
		call_index = orders.size()
		phase = "kitchen")

## The kitchen's last order (key 2 with the phone orders parked).
func debug_last_kitchen() -> void:
	_debug_go(func():
		for o in orders:
			o["taken"] = true
		call_index = orders.size()
		kitchen_index = kitchen.size() - 1
		phase = "kitchen")

## Key 4: the pickups.
func debug_service() -> void:
	_debug_go(func():
		for o in orders:
			o["taken"] = true
		call_index = orders.size()
		kitchen_index = kitchen.size()
		phase = "service")

## The dining room (key 3 with the phone orders parked).
func debug_dining() -> void:
	_debug_go(func():
		kitchen_index = kitchen.size()
		dining_index = 0
		phase = "dining")

## The dining room from a later point: an act of scene `n` (0 or 1), or with
## act 3 the end of it (keys 4 to 7).
func debug_serve(n: int, act: int) -> void:
	_debug_go(func():
		kitchen_index = kitchen.size()
		set_serve_round(n)
		while dining_index < steps.size() and steps[dining_index]["act"] < act:
			dining_index += 1
		phase = "dining")

## The end (key 5; key 3 with the phone orders parked, 8 with DINING).
func debug_finale() -> void:
	_debug_go(func():
		for o in orders:
			o["taken"] = true
			o["served"] = true
		call_index = orders.size()
		kitchen_index = kitchen.size()
		service_index = service_order.size()
		if not serve_rounds.is_empty():
			set_serve_round(serve_rounds.size() - 1)
			dining_index = steps.size()
		phase = "finale" if PHONE_ORDERS else "done")
