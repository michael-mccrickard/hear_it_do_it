class_name DeliveryStory
extends Story
## Base for an episode built on the stand's working day: rounds of packing a
## crate at Jorge's stand and delivering it to a shop. Holds that part's
## state (phase, round, crate, help level, who you've met) and its rules.
## The produce store's Director, the shops and the town map run it through
## Episode.story(). Each episode fills in its content in _init() (the tables
## below) and adds its own act after the rounds (_rounds_done()): Episode 1
## goes shopping, Episode 2 goes looking for Canela, Episode 3 judges the
## cake contest.

enum Phase { PACKING, DELIVERING, SHOPPING, SEARCHING, DONE, CONTEST }

## The three shops a round delivers to (each once per round).
const SHOPS := ["bakery", "clothing", "beverage"]

# --- content (set by each episode in _init) ----------------------------------

## Which episode this is (its key in Episode.EPISODES).
var episode_number := 0
## The episode's full rounds table: [{"runner": speaker, "crates": [{"shop",
## "fruit": [item ids]}]}]. Within a round, crates are packed and delivered
## in this order. `rounds` (what's played) is this with each round cut to its
## first orders_per_round crates.
var all_rounds: Array = []:
	set(v):
		all_rounds = v
		_build_rounds()
## How many orders (crates) each round has: the first ones of each round in
## the episode's table. Set it on the episode's autoload scene
## (scenes/episodes/episode_<n>.tscn). More than the table has means all of them.
@export_range(1, 3) var orders_per_round := 3:
	set(v):
		orders_per_round = v
		_build_rounds()
var rounds: Array = []
## The episode's fixed rounds (its ROUNDS table). Episodes that draw their
## orders (_draw_rounds) use these when randomize_content is off.
var fixed_rounds: Array = []
## Draw this play's content at each reset (orders, and whatever else the
## episode randomizes). Off: the fixed tables, as in the Story doc (for
## playtests that compare players on the same orders).
@export var randomize_content := true
## Item kinds on the rack (see Items); the rack is filled with them. Picked
## ones aren't replaced until the next visit.
var counter_items: Array = []
## "Para la panadería." etc., per shop, said as a crate comes in for packing.
var handoff_lines := {}
## "Lleva esto a la panadería." etc., per shop, said when a packed crate is
## handed over (and replayed by the delivery help on the map).
var take_lines := {}
## "Dame un plátano." etc., per item id.
var item_lines := {}
## "Dame dos plátanos." etc., per item id: two of the same item asked for in
## one line. A crate holding two of an item with no pair line asks twice.
## Episodes that draw their orders need one for every item a pair can be.
var item_pair_lines := {}
## Self-introductions, said the first time you meet someone. A speaker with
## no entry says nothing (Rosa just waves).
var hello_lines := {}
## A shop owner's greeting every time you come back in ("¡Hola!").
var greeting_line := "g1"
## "Pedido número uno." etc., numbered through the day.
var order_lines: Array = ["o1", "o2", "o3", "o4", "o5", "o6"]
## Reactions while packing: right item, wrong item.
var pack_ok: Array = ["r1", "r2"]
var pack_no: Array = ["r3"]
## The owner's thanks for a delivery names what's in the crate, with its
## number but not its colors ("¡Gracias por las manzanas y la naranja!").
## thanks_lines is keyed by the crate's nouns, plural ("s") for two or more:
## "apples,orange". The nouns can be in any order ("orange,apples" finds it
## too), so one line covers both orders. item_nouns maps item ids to nouns where they
## differ (Episode 2's colors); an id with no entry is its own noun. A crate
## with no entry gets the plain "¡Gracias!" (r1).
var item_nouns := {}
var thanks_lines := {}

# --- state ---------------------------------------------------------------------

var phase := Phase.PACKING
var round_idx := 0
var crate_idx := 0

## Speakers the player has met (they introduce themselves only once).
var met := {}
## True once the current crate is packed and until it's picked up. Leave the
## stand without it and it's still on the counter when you come back.
var crate_packed := false


# --- Story ----------------------------------------------------------------------

func built() -> bool:
	return true

func at_start() -> bool:
	return phase == Phase.PACKING and round_idx == 0 and crate_idx == 0

## START on the opening card: straight to the produce store, where the
## first round opens.
func start() -> void:
	Episode.go_to(Episode.PRODUCE_SCENE)

## Back to the very start of the episode: new draws, then the starting state.
func reset() -> void:
	reseed()
	_draw_content()
	phase = Phase.PACKING
	round_idx = 0
	crate_idx = 0
	help.level = 0
	met = starting_met()
	crate_packed = false
	changed.emit()

## Who the player already knows when the episode starts (a later episode
## starts with everyone from earlier ones already met).
func starting_met() -> Dictionary:
	return {}

## The map's help ladder runs while delivering: the target building and the
## line it replays.
func help_active() -> bool:
	return is_delivering()

func help_target() -> String:
	return delivery_target()

func help_line() -> Array:
	return [delivery_line(), runner()]


func state_vars() -> Array:
	return ["phase", "round_idx", "crate_idx", "met", "crate_packed"]

## Titles for the review list, for the packing and delivering; an episode
## adds its own act's. Packing doesn't name the shop: that's what the player
## is listening for. A shop is named once they've walked in.
func scene_title(place_id: String) -> String:
	var stand := place_id == "produce"
	if is_packing() and stand:
		return _title("scene_packing", place_id)
	if is_delivering():
		return _title("scene_order_stand" if stand else "scene_order_shop", place_id)
	return _title("scene_at", place_id)

## A title from UiText, with the place's name and the current order's number.
func _title(id: String, place_id := "") -> String:
	return UiText.scene(id, Episode.l1(), place_id, order_number(round_idx, crate_idx))


# --- queries --------------------------------------------------------------------

func is_packing() -> bool:
	return phase == Phase.PACKING

func is_delivering() -> bool:
	return phase == Phase.DELIVERING

func is_shopping() -> bool:
	return phase == Phase.SHOPPING

func is_searching() -> bool:
	return phase == Phase.SEARCHING

func is_done() -> bool:
	return phase == Phase.DONE

func current_round() -> Dictionary:
	return rounds[round_idx]

func runner() -> String:
	return current_round()["runner"]

func current_crate() -> Dictionary:
	return current_round()["crates"][crate_idx]

## True for the last crate of the last round.
func is_last_crate() -> bool:
	return round_idx == rounds.size() - 1 and crate_idx == current_round()["crates"].size() - 1

## Shop id the crate in hand is going to.
func delivery_target() -> String:
	return current_crate()["shop"]

func handoff_line() -> String:
	return handoff_lines[delivery_target()]

## "Take this to ..." for the crate in hand.
func delivery_line() -> String:
	return take_lines[delivery_target()]

func has_met(speaker: String) -> bool:
	return met.get(speaker, false)

func meet(speaker: String) -> void:
	met[speaker] = true

## Order number of a crate, counted through the day (round 2's first crate is order 4).
func order_number(r: int, c: int) -> int:
	var n := c + 1
	for i in r:
		n += rounds[i]["crates"].size()
	return n

## How many orders (crates) the day has, across all its rounds.
func total_orders() -> int:
	var n := 0
	for r in rounds:
		n += r["crates"].size()
	return n

## "Pedido número ..." line for an order number.
func order_line(n: int) -> String:
	return order_lines[n - 1]

func phase_name() -> String:
	return Phase.keys()[phase]

func debug_text() -> String:
	var s := "%s · round %d" % [phase_name(), round_idx + 1]
	if is_delivering():
		s += " · crate %d → %s" % [crate_idx + 1, delivery_target()]
	return s


# --- flow -------------------------------------------------------------------------

## The packed crate was picked up at the stand: it's carried until delivered.
func start_delivery() -> void:
	phase = Phase.DELIVERING
	help.level = 0
	crate_packed = false
	Episode.set_carried(current_crate()["fruit"])
	changed.emit()


## The crate reached the right shop. The player walks back to the stand
## (map, then the produce store) to pack the next crate, start the next
## round, or (after the last round) start the episode's own act.
func deliver_correct() -> void:
	help.level = 0
	Episode.clear_carried()
	crate_idx += 1
	phase = Phase.PACKING
	if crate_idx >= current_round()["crates"].size():
		crate_idx = 0
		if round_idx + 1 < rounds.size():
			round_idx += 1
		else:
			round_idx = rounds.size() - 1
			_rounds_done()
	changed.emit()


## What the shop owner says when the right crate arrives: thanks naming
## what's in it (thanks_lines), or "¡Gracias!".
func delivery_thanks_line() -> String:
	var nouns: Array = []
	var counts := {}
	for item in current_crate()["fruit"]:
		var n: String = item_nouns.get(item, item)
		if not counts.has(n):
			nouns.append(n)
		counts[n] = counts.get(n, 0) + 1
	var parts: Array = nouns.map(func(n): return n + ("s" if counts[n] > 1 else ""))
	for p in _permutations(parts):
		var key := ",".join(PackedStringArray(p))
		if thanks_lines.has(key):
			return thanks_lines[key]
	return "r1"


## Every ordering of `a` (a crate has at most three nouns).
static func _permutations(a: Array) -> Array:
	if a.size() <= 1:
		return [a]
	var out: Array = []
	for i in a.size():
		var rest := a.duplicate()
		var first = rest.pop_at(i)
		for p in _permutations(rest):
			out.append([first] + p)
	return out


# --- random draws ------------------------------------------------------------------

## This play's draws, after reseed() (each reset). Base: the rounds, drawn
## by _draw_rounds() or the fixed table. Episodes that randomize more
## (Episode 2's trail) add to it, calling super() first.
func _draw_content() -> void:
	if fixed_rounds.is_empty():
		return  # an episode with no drawn rounds sets all_rounds itself
	var drawn := _draw_rounds() if randomize_content else []
	all_rounds = drawn if not drawn.is_empty() else fixed_rounds


## The episode's drawn rounds, in the ROUNDS table's form; [] for none (the
## fixed table is used). Each episode's rules keep its teaching point.
func _draw_rounds() -> Array:
	return []


## A round from its runner and one fruit list per crate: the crates go to
## the three shops in a random order.
func _round(runner: String, crates_fruit: Array) -> Dictionary:
	var shops := shuffled(SHOPS)
	var crates: Array = []
	for i in crates_fruit.size():
		crates.append({"shop": shops[i % shops.size()], "fruit": crates_fruit[i]})
	return {"runner": runner, "crates": crates}


## A speaker-lines table with every thanks line given to every shop owner:
## with drawn orders any owner can get any crate.
func with_thanks_lines(lines: Dictionary) -> Dictionary:
	var out := lines.duplicate(true)
	for who in ["baker", "dress_owner", "wine_seller"]:
		if not out.has(who):
			out[who] = []
		for id in thanks_lines.values():
			if not id in out[who]:
				out[who].append(id)
	return out


## `rounds` from all_rounds, each cut to orders_per_round crates.
func _build_rounds() -> void:
	rounds = []
	for r in all_rounds:
		var cut: Dictionary = r.duplicate()
		cut["crates"] = r["crates"].slice(0, orders_per_round)
		rounds.append(cut)


## A speaker-lines table with each runner's "Pedido número ..." lines for
## the orders they actually announce (which depend on orders_per_round).
func with_order_lines(lines: Dictionary) -> Dictionary:
	var out := lines.duplicate(true)
	for r in rounds.size():
		var who: String = rounds[r]["runner"]
		if not out.has(who):
			out[who] = []
		for c in rounds[r]["crates"].size():
			var id := order_line(order_number(r, c))
			if not id in out[who]:
				out[who].append(id)
	return out


## What comes after the last delivery (Episode 1: shopping; Episode 2: the search).
func _rounds_done() -> void:
	phase = Phase.DONE


## Debug: skip straight to carrying a round's first crate (keys 1 / 2 in Episodes 1 and 2).
func debug_start_delivery(r: int) -> void:
	Episode.reset()
	Episode.debug_enter(episode_number)
	round_idx = r
	crate_idx = 0
	meet(rounds[0]["runner"])
	for i in r + 1:
		meet(rounds[i]["runner"])
	start_delivery()
	Episode.go_to(Episode.TOWN_SCENE)
