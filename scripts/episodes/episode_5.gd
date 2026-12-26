class_name Episode5Story
extends Story
## Episode 5, "El café nuevo": setting up the dining room of Julia and
## Gabriel's new café. Content and state; the café itself is cafe.gd (the
## place, with its CafeRoom) and CafeSetup (this episode's act there).
##
## The opening card has Julia's note ("Estoy en el café nuevo..."). START goes
## to the map, where the café now stands in the middle row.
##
## Three rounds of furnishing, each a list of commands (`plan`): tables, then
## flowers, then chairs. Every command is drawn when it comes up, from the
## room as it is (see _draw_command), so a round is different every play:
##   - the first table goes in the center; each next one goes next to a
##     table already placed (right, left, behind, in front of), in a free
##     spot, with a color still on the cart
##   - flowers go on a table without flowers, in a color not used yet
##   - chairs (4, 5 or 6, from a shuffled bag) go at a table without chairs
## Round 1 is Julia's. She leaves; Gabriel comes in, doesn't like it, and
## starts over (round 2). Julia comes back, they argue, make up and start
## over together (round 3): they take turns giving the commands, and now and
## then one overrules the other's last table ("No... mueve la mesa ...").
## At the end the two of them turn to each other, hearts floating up.
##
## Each command is two clips joined (CafePhrases): "Pon la mesa roja" +
## "a la derecha de la mesa verde." (play_joined).

const JULIA := "dress_owner"
const GABE := "baker"
const CENTER := Vector2i(1, 1)
const NONE := Vector2i(-1, -1)
const DIRS := {"right": Vector2i(1, 0), "left": Vector2i(-1, 0), "behind": Vector2i(0, -1), "front": Vector2i(0, 1)}

# The story lines (Phrases): Julia (J) and Gabriel (G).
const NOTE_LINE := "e5_note"      # J (the card's note): Estoy en el café nuevo. Por favor, ven a ayudarme.
const WELCOME_LINE := "e5_j1"     # J: ¡Hola! Este es nuestro café nuevo.
const NEED_HELP_LINE := "e5_j2"   # J: Necesito tu ayuda.
const DONE_LINE := "e5_ok"        # both: Así está bien.
const LEAVE_LINE := "e5_j3"       # J: Voy al banco. Vuelvo pronto.
const WHATS_THIS_LINE := "e5_g1"  # G: ¿Qué es esto?
const DONT_LIKE_LINE := "e5_g2"   # G: No, no me gusta.
const START_OVER_LINE := "e5_g3"  # G: Vamos a empezar otra vez.
const WHAT_DONE_LINE := "e5_j4"   # J: ¡Gabriel! ¿Qué hiciste?
const LIKE_IT_LINE := "e5_g4"     # G: Me gusta así.
const NOT_LIKE_LINE := "e5_j5"    # J: ¡Pero a mí no me gusta así!
const OUR_CAFE_LINE := "e5_g5"    # G: Bueno... es nuestro café.
const TOGETHER_LINE := "e5_j6"    # J: Sí. Vamos a hacerlo juntos.
const LOVE_IT_LINE := "e5_j7"     # J: ¡Me encanta!
const ME_TOO_LINE := "e5_g6"      # G: ¡A mí también!
const WRONG_LINE := "r3"          # both: Uy, no.
const FINE_LINE := "s11"          # both: Está bien. (giving in to an overrule)
## After a right move, one of these (both speakers).
const PRAISE_LINES := ["r2", "e5_r1", "e5_r2"]  # ¡Perfecto! / Muy bien. / ¡Eso es!

## Commands per round.
@export_range(2, 8) var tables_per_round := 5
@export_range(0, 4) var flowers_per_round := 3
@export_range(0, 8) var chairs_per_round := 3
## Overrules in round 3 (each after one of the tables, not the first).
@export_range(0, 3) var overrules := 2
## Silence between a command's two pieces, and after "No..." (s).
@export_range(0.0, 1.0, 0.01) var join_gap_s := 0.0
@export_range(0.0, 1.5, 0.01) var lead_in_gap_s := 0.25
## Help ladder: seconds with no action before the next cue.
@export var response_window_s := 8.0

## Where the story is: "arrive" (Julia waiting), "r1", "julia_leaves",
## "gabe_arrives", "r2", "conflict", "r3", "finale", "done". A beat (the
## lines between rounds) moves it on when it ends, so leaving the café in the
## middle of one plays it again on the way back in.
var phase := "arrive"
var round_num := 0
## The room: cell (Vector2i) -> {"color", "flowers" ("" for none), "chairs"}.
var layout := {}
## What's left of the round: "table", "flowers", "chairs".
var plan: Array = []
## The command waiting to be done ({} = none drawn yet). See _draw_command.
var cmd := {}
## Round 3: whose turn it is (counts the commands done).
var turn := 0
## Round 3: after which tables (0-based) the other speaker overrules.
var overrule_after: Array = []
var tables_done := 0
var _chair_bag: Array = []


func built() -> bool:
	return true

func intro_note() -> String:
	return "ep5_intro_note"

## Julia reads her note when the card opens.
func intro_note_line() -> Array:
	return [NOTE_LINE, JULIA]

func at_start() -> bool:
	return phase == "arrive"

func start() -> void:
	Episode.go_to(Episode.TOWN_SCENE)

func reset() -> void:
	phase = "arrive"
	round_num = 0
	layout = {}
	plan = []
	cmd = {}
	turn = 0
	overrule_after = []
	tables_done = 0
	_chair_bag = []
	help.level = 0
	super.reset()


func state_vars() -> Array:
	return ["phase", "round_num", "layout", "plan", "cmd", "turn", "overrule_after", "tables_done", "_chair_bag"]


## Which part of the round is on: 1 the tables, 2 the flowers, 3 the chairs.
func round_part() -> int:
	var kind: String = "table" if cmd.get("kind", "") == "move" else (plan[0] if not plan.is_empty() else "chairs")
	return ["table", "flowers", "chairs"].find(kind) + 1


func scene_title(place_id: String) -> String:
	if place_id != "cafe":
		return ""  # the shops are empty
	match phase:
		"arrive":
			return _title("scene_julia_help")
		"r1", "r2", "r3":
			return _title("ep5_scene_" + phase).replace("{part}", str(round_part()))
		"julia_leaves":
			return _title("ep5_scene_julia_done")
		"gabe_arrives":
			return _title("ep5_scene_gabe")
		"conflict":
			return _title("ep5_scene_conflict")
		"finale":
			return _title("ep5_scene_finale")
	return ""  # done: nothing more happens


func places() -> Array:
	return MAP_PLACES + ["cafe"]


func place_component(place_id: String, place: Node) -> Node:
	match place_id:
		"cafe":
			var act := CafeSetup.new()
			act.place = place
			return act
		"produce":
			return Episode4Story.ClosedStand.new()
		"bakery", "clothing", "beverage":
			var empty := EmptyShop.new()
			empty.shop = place
			return empty
	return null


func speaker_lines() -> Dictionary:
	var pieces := CafePhrases.all_ids()
	var both: Array = [WRONG_LINE, FINE_LINE, DONE_LINE, "g1"] + PRAISE_LINES + pieces
	for n in range(1, CafePhrases.CHAIR_COUNTS.max() + 1):
		both.append("e4_n%d" % n)  # counting the chairs (Episode 4's count clips)
	var julia := both + [NOTE_LINE, WELCOME_LINE, NEED_HELP_LINE, LEAVE_LINE, WHAT_DONE_LINE, NOT_LIKE_LINE,
		TOGETHER_LINE, LOVE_IT_LINE]
	var gabe := both + [WHATS_THIS_LINE, DONT_LIKE_LINE, START_OVER_LINE, LIKE_IT_LINE,
		OUR_CAFE_LINE, ME_TOO_LINE]
	return {JULIA: julia, GABE: gabe}


# --- rounds ---------------------------------------------------------------------------

## A fresh round: the room is cleared and the carts are full again.
func begin_round(n: int) -> void:
	round_num = n
	phase = "r%d" % n
	layout = {}
	cmd = {}
	turn = 0
	tables_done = 0
	plan = []
	for k in tables_per_round:
		plan.append("table")
	for k in mini(flowers_per_round, CafePhrases.FLOWER_COLORS.size()):
		plan.append("flowers")
	for k in mini(chairs_per_round, tables_per_round):
		plan.append("chairs")
	overrule_after = []
	if n == 3:
		var after: Array = shuffled(range(1, tables_per_round))
		overrule_after = after.slice(0, overrules)
	help.level = 0
	changed.emit()


func round_done() -> bool:
	return plan.is_empty() and cmd.is_empty()


## The phase that follows each round's end.
func end_round() -> void:
	phase = {1: "julia_leaves", 2: "conflict", 3: "finale"}.get(round_num, "done")
	changed.emit()


## The command waiting to be done, drawing it when it comes up.
func current_cmd() -> Dictionary:
	if cmd.is_empty() and not plan.is_empty():
		cmd = _draw_command(plan[0])
	return cmd


## Who gives the regular commands now.
func speaker() -> String:
	match round_num:
		1:
			return JULIA
		2:
			return GABE
	return JULIA if turn % 2 == 0 else GABE


## The current command is done: the room changes, and the next one (if any)
## is drawn when asked for. After one of round 3's chosen tables the other
## speaker overrules it, moving it somewhere else.
func complete() -> void:
	var c := cmd
	cmd = {}
	match c.get("kind", ""):
		"table":
			layout[c["cell"]] = {"color": c["color"], "flowers": "", "chairs": 0}
			plan.pop_front()
			turn += 1
			tables_done += 1
			if (tables_done - 1) in overrule_after:
				var other := GABE if c["speaker"] == JULIA else JULIA
				cmd = _draw_move(c["color"], other)
		"move":
			var entry: Dictionary = layout[c["from"]]
			layout.erase(c["from"])
			layout[c["cell"]] = entry
		"flowers":
			layout[cell_of(c["table"])]["flowers"] = c["flowers"]
			plan.pop_front()
			turn += 1
		"chairs":
			layout[cell_of(c["table"])]["chairs"] = c["count"]
			plan.pop_front()
			turn += 1
	changed.emit()


func cell_of(color: String) -> Vector2i:
	for cell in layout:
		if layout[cell]["color"] == color:
			return cell
	return NONE


## Table colors still on the cart, flower colors not used yet.
func tables_left() -> Array:
	return CafePhrases.TABLE_COLORS.filter(func(c): return cell_of(c) == NONE)

func flowers_left() -> Array:
	var used := layout.values().map(func(e): return e["flowers"])
	return CafePhrases.FLOWER_COLORS.filter(func(f): return not f in used)


## One command, from the room as it is:
##   {"kind": "table", "color", "cell", "rel" (a DIRS key or "center"), "anchor" (a color), "speaker"}
##   {"kind": "move", the same, plus "from"}
##   {"kind": "flowers", "flowers" (a color), "table" (a color), "speaker"}
##   {"kind": "chairs", "count", "table", "speaker"}
func _draw_command(kind: String) -> Dictionary:
	var sp := speaker()
	match kind:
		"table":
			var color: String = pick(tables_left())
			if layout.is_empty():
				return {"kind": "table", "color": color, "cell": CENTER, "rel": "center", "anchor": "", "speaker": sp}
			var o: Array = pick(_free_spots(""))
			return {"kind": "table", "color": color, "cell": o[0], "rel": o[2], "anchor": o[1], "speaker": sp}
		"flowers":
			var bare := layout.values().filter(func(e): return e["flowers"] == "")
			return {"kind": "flowers", "flowers": pick(flowers_left()), "table": pick(bare)["color"], "speaker": sp}
		"chairs":
			if _chair_bag.is_empty():
				_chair_bag = shuffled(CafePhrases.CHAIR_COUNTS)
			var empty := layout.values().filter(func(e): return e["chairs"] == 0)
			return {"kind": "chairs", "count": _chair_bag.pop_back(), "table": pick(empty)["color"], "speaker": sp}
	return {}


## Moving `color` somewhere new, next to another table; {} if there's nowhere.
func _draw_move(color: String, sp: String) -> Dictionary:
	var spots := _free_spots(color)
	if spots.is_empty():
		return {}
	var o: Array = pick(spots)
	return {"kind": "move", "color": color, "from": cell_of(color), "cell": o[0], "rel": o[2],
		"anchor": o[1], "speaker": sp}


## Every free cell next to a placed table (except `moving`): [cell, that
## table's color, the direction from it].
func _free_spots(moving: String) -> Array:
	var out: Array = []
	for p in layout:
		if layout[p]["color"] == moving:
			continue
		for d in DIRS:
			var q: Vector2i = p + DIRS[d]
			if CafeRoom.in_grid(q) and not layout.has(q):
				out.append([q, layout[p]["color"], d])
	return out


## A command's clips, joined when it's said.
func clips(c: Dictionary) -> Array:
	match c.get("kind", ""):
		"table", "move":
			var where := CafePhrases.CENTER if c["rel"] == "center" else CafePhrases.next_to(c["rel"], c["anchor"])
			if c["kind"] == "move":
				return [CafePhrases.NO, CafePhrases.move_table(c["color"]), where]
			return [CafePhrases.put_table(c["color"]), where]
		"flowers":
			return [CafePhrases.put_flowers(c["flowers"]), CafePhrases.at_table(c["table"])]
		"chairs":
			return [CafePhrases.put_chairs(c["count"]), CafePhrases.at_table(c["table"])]
	return []


## Plays a command's pieces back to back in one voice, captioned as one
## line. False if cut off.
func play_joined(pieces: Array, sp: String) -> bool:
	Episode.remember(pieces, sp)
	Episode.captions.show_joined(pieces)
	var ok := await _play_pieces(pieces, sp)
	Episode.captions.line_done()
	return ok


func _play_pieces(pieces: Array, sp: String) -> bool:
	for n in pieces.size():
		if not await Episode.play_line(pieces[n], sp, false):
			return false
		if n < pieces.size() - 1:
			var gap := lead_in_gap_s if pieces[n] == CafePhrases.NO else join_gap_s
			if gap > 0.0:
				var serial: int = Episode._serial
				await get_tree().create_timer(gap, false).timeout
				if Episode._serial != serial:
					return false
	return true


# --- map help ---------------------------------------------------------------------------
# Until the end, the map points at the café (no line: the wiggle and pulse).

func help_active() -> bool:
	return Episode.intro_shown and phase != "done"

func help_target() -> String:
	return "cafe"

func help_line() -> Array:
	return []


# --- debug ---------------------------------------------------------------------------------

func debug_text() -> String:
	return "%s · tables %d · plan %s · cmd %s" % [phase, layout.size(), plan, cmd.get("kind", "-")]


func debug_jumps() -> Array[Callable]:
	return [debug_round1, debug_gabe, debug_conflict, debug_round3, debug_finale]


func _debug_go(make: Callable) -> void:
	Episode.reset()
	Episode.debug_enter(5)
	make.call()
	Episode.go_to(CAFE_SCENE)

const CAFE_SCENE := "res://scenes/cafe.tscn"

## Key 1: in the café, round 1's first command (Julia's hello skipped).
func debug_round1() -> void:
	_debug_go(func(): begin_round(1))

## Key 2: round 1 done, Gabriel walking in.
func debug_gabe() -> void:
	_debug_go(func():
		_play_through(1)
		phase = "gabe_arrives")

## Key 3: round 2 done, Julia coming back (the argument).
func debug_conflict() -> void:
	_debug_go(func():
		_play_through(2)
		phase = "conflict")

## Key 4: round 3's first command.
func debug_round3() -> void:
	_debug_go(func(): begin_round(3))

## Key 5: round 3 done (the end).
func debug_finale() -> void:
	_debug_go(func():
		_play_through(3)
		phase = "finale")


## Does a whole round's commands at once (the debug jumps).
func _play_through(n: int) -> void:
	begin_round(n)
	while not round_done():
		if current_cmd().is_empty():
			break
		complete()


# --- the other places -------------------------------------------------------------------

## A shop in Episode 5: nobody's there (they're all at the café).
class EmptyShop:
	extends Node
	var shop  # the shop (shop.gd)

	func _ready() -> void:
		var o: Node = shop.get_node_or_null(shop.owner_path)
		if o:
			o.visible = false
		shop._stock_shelves()
		Episode.unused_place()
