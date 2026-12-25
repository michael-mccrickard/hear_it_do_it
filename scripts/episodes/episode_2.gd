class_name Episode2Story
extends DeliveryStory
## Episode 2, "¿Dónde está Canela?" (Episode 2 Story doc). Two rounds of
## packing and delivering with colors (DeliveryStory): Jorge's singles, then
## Rosa's color pairs, with Canela at the stand. During the last crate Canela
## slips away. Then the search: Rosa describes her and hands over a poster,
## a trail of "Se fue a ..." leads through the shops to the park, and the
## player brings back a dog for Rosa to check. Registered as the autoload
## "Ep2". Also draws the poster and the dog on a leash in the inventory spot.

## Round 1 (Jorge): two items, each asked for with its color. Round 2 (Rosa):
## a color pair ("Dame dos ...") and one other item. Played as written only
## with randomize_content off; otherwise _draw_rounds() draws them by the
## same rules.
const ROUNDS := [
	{"runner": "jorge", "crates": [
		{"shop": "clothing", "fruit": ["apple_green", "pepper_red"]},
		{"shop": "bakery", "fruit": ["apple", "pepper_yellow"]},
		{"shop": "beverage", "fruit": ["pepper_green", "banana"]},
	]},
	{"runner": "rosa", "crates": [
		{"shop": "bakery", "fruit": ["apple_green", "apple_green", "pepper_red"]},
		{"shop": "beverage", "fruit": ["pepper_yellow", "pepper_yellow", "apple"]},
		{"shop": "clothing", "fruit": ["pepper_red", "pepper_red", "banana"]},
	]},
]
## One of each: every color and every noun is on at least two items, so
## neither alone picks the right one.
const COUNTER_ITEMS := ["apple", "apple_green", "pepper_red", "pepper_green", "pepper_yellow", "banana"]
const HANDOFF_LINE := {"bakery": "j2", "clothing": "j3", "beverage": "j4"}
const TAKE_LINE := {"bakery": "t1", "clothing": "t2", "beverage": "t3"}
## "Dame una manzana roja." etc. (doc codes C1-C5; the banana is Episode 1's J5).
const ITEM_LINE := {
	"apple": "e2_c1", "apple_green": "e2_c2", "pepper_red": "e2_c3",
	"pepper_green": "e2_c4", "pepper_yellow": "e2_c5", "banana": "j5",
}
## "Dame dos manzanas verdes." etc. (P1-P5; bananas are Episode 1's J16).
## Every item has one: any of them can be round 2's pair.
const ITEM_PAIR_LINE := {
	"apple_green": "e2_p1", "pepper_yellow": "e2_p2", "pepper_red": "e2_p3",
	"apple": "e2_p4", "pepper_green": "e2_p5", "banana": "j16",
}
## Hellos on first meeting: Jorge's (H1, ending "¿Todo listo?") and Rosa's
## "¡Hola!" with a wave when she runs round 2. In round 1 she introduces
## Canela instead (CANELA_LINE).
const HELLO_LINE := {"jorge": "e2_h1", "rosa": "g1"}
const CANELA_LINE := "e2_h2"
## The owner's thanks for a delivery names what's in the crate, with its
## number but not its colors ("¡Gracias por las manzanas y el pimiento!"):
## keyed by the crate's nouns, plural for a pair; every crate either round
## can draw. Where Episode 1 has the same words, its line is used.
const NOUN := {
	"apple": "apple", "apple_green": "apple", "banana": "banana",
	"pepper_red": "pepper", "pepper_green": "pepper", "pepper_yellow": "pepper",
}
const THANKS_LINE := {
	"apple,pepper": "e2_th1", "pepper,banana": "e2_th2", "apples,pepper": "e2_th3",
	"peppers,apple": "e2_th4", "peppers,banana": "e2_th5", "bananas,pepper": "e2_th6",
	# Episode 1's lines, the same words: "el plátano y la manzana",
	# "las manzanas y el plátano", "los plátanos y la manzana".
	"banana,apple": "th2", "apples,banana": "th7", "bananas,apple": "th5",
}

# --- the search ---------------------------------------------------------------------

## "¿Canela? ¿Dónde está Canela?" (K1), Rosa's description (D1-D3) and the
## poster handoff (K2).
const LOST_LINE := "e2_k1"
const DESCRIPTION := ["e2_d1", "e2_d2", "e2_d3"]
const POSTER_LINE := "e2_k2"
## The same line in two parts: "Toma." (the poster flies to the inventory
## bar), then "¡Busca a Canela, por favor!".
const POSTER_LINE_A := "e2_k2a"
const POSTER_LINE_B := "e2_k2b"
## Where Canela went: the three shops in a random order (each reset), then
## the park. With randomize_content off: FIXED_TRAIL, the Story doc's order.
const FIXED_TRAIL := ["beverage", "bakery", "clothing", "park"]
## "Se fue a ..." by where she went.
const GONE_TO_LINE := {"bakery": "e2_v1", "clothing": "e2_v2", "beverage": "e2_v3", "park": "e2_v4"}
## Who tells you at each place: Jorge at the stand (the first clue), then
## each shop's owner.
const PLACE_SPEAKER := {"produce": "jorge", "bakery": "baker", "clothing": "dress_owner", "beverage": "wine_seller"}
## What each owner says about Canela's mess before pointing you on.
const MESS_LINE := {"bakery": "e2_m1", "clothing": "e2_m2", "beverage": "e2_m3"}
## After the mess, before "Se fue a ...": "¡Qué perro tan malo!" (M4), every owner.
const BAD_DOG_LINE := "e2_m4"
## The owner's question ("¿Buscas un perro?") and "No, no está aquí."
const ASK_LINE := "e2_s2"
const NOT_HERE_LINE := "e2_s3"
## Rosa checking the dog you bring back.
const WRONG_DOG_LINE := "e2_k3"
const FOUND_LINE := "e2_k4"
## Each owner's shout (e2_x1..3) is mixed into their Ruckus effect, not played
## on its own: it's in Phrases.EXTRA_LINES, not SPEAKER_LINES.
## The commotion heard from the map on the way to each shop on the trail:
## audio/<L2>/effects/Ruckus_<name>_<L2>.wav.
const RUCKUS_NAME := {"bakery": "Bakery", "beverage": "Beverages", "clothing": "Dress"}

## The park's dogs. Each wrong one differs from Canela in one way; `fails`
## is the description line Rosa repeats for it. `height` is in screen pixels
## (the big dog is the brown, red-collar art drawn bigger, for now).
const DOGS := {
	"canela": {"texture": preload("res://art/props/dog_brown_collar_red_sit.png"), "height": 120.0, "fails": ""},
	"dog_blue": {"texture": preload("res://art/props/dog_brown_collar_blue_sit.png"), "height": 120.0, "fails": "e2_d3"},
	"dog_big": {"texture": preload("res://art/props/dog_brown_collar_red_sit.png"), "height": 185.0, "fails": "e2_d1"},
	"dog_white": {"texture": preload("res://art/props/dog_white_collar_red_sit.png"), "height": 120.0, "fails": "e2_d2"},
}
## Left to right in the park, with randomize_content off; otherwise the
## same four in a random order (lineup).
const LINEUP := ["dog_blue", "canela", "dog_big", "dog_white"]
const CANELA_WALK := preload("res://art/props/dog_brown_collar_red_walk.png")
const POSTER_SKETCH := preload("res://art/props/dog_sit.png")
const LEASH := preload("res://art/props/leash.png")

## Which speaker says which line (ids from Phrases; the j/t/o/r/s/g/y ones
## are Episode 1's, already recorded).
const SPEAKER_LINES := {
	"jorge": ["e2_h1", "o1", "o2", "o3", "j2", "j3", "j4", "e2_c1", "e2_c2", "e2_c3", "e2_c4", "e2_c5", "j5",
		"t1", "t2", "t3", "e2_v1", "e2_v2", "e2_v3", "r1", "r2", "r3"],
	"rosa": ["e2_h2", "o4", "o5", "o6", "j2", "j3", "j4", "e2_c1", "e2_c2", "e2_c3", "e2_c4", "e2_c5", "j5",
		"e2_p1", "e2_p2", "e2_p3", "e2_p4", "e2_p5", "j16", "t1", "t2", "t3", "e2_k1", "e2_d1", "e2_d2", "e2_d3", "e2_k2a", "e2_k2b",
		"e2_k3", "e2_k4", "r1", "r2", "r3", "g1"],
	# Each owner's "Se fue a ..." for every place she can go next from their shop.
	"baker": ["g1", "s1", "e2_s2", "e2_s3", "s11", "e2_m1", "e2_m4", "e2_v2", "e2_v3", "e2_v4"],
	"dress_owner": ["g1", "s1", "e2_s2", "e2_s3", "s11", "e2_m2", "e2_m4", "e2_v1", "e2_v3", "e2_v4"],
	"wine_seller": ["g1", "s1", "e2_s2", "e2_s3", "s11", "e2_m3", "e2_m4", "e2_v1", "e2_v2", "e2_v4"],
	"you": ["y1", "y1b", "y1c", "y1d", "y1e", "y2"],  # Dialog.YES_TAKES, then No
}

## True once Canela has trotted off (until she's found).
var canela_gone := false
## True once Rosa has handed over the poster (the search is on).
var poster_given := false
## This play's trail: the three shops in a random order, then "park".
var trail: Array = FIXED_TRAIL.duplicate()
## This play's dogs in the park, left to right.
var lineup: Array = LINEUP.duplicate()
## The next stop on the trail (0: its first shop; trail.size(): reached the park).
var trail_idx := 0
## The last "Se fue a ..." heard: [line, speaker]. The map replays it.
var last_clue: Array = []
## The dog on the leash ("" for none): a key of DOGS.
var dog_carried := ""
var found := false
## The trail_idx whose ruckus has been heard on the map (-1: none yet).
var ruckus_heard_idx := -1


func _init() -> void:
	episode_number = 2
	fixed_rounds = ROUNDS
	all_rounds = ROUNDS
	item_nouns = NOUN
	thanks_lines = THANKS_LINE
	counter_items = COUNTER_ITEMS
	handoff_lines = HANDOFF_LINE
	take_lines = TAKE_LINE
	item_lines = ITEM_LINE
	item_pair_lines = ITEM_PAIR_LINE
	hello_lines = HELLO_LINE


func _ready() -> void:
	_build_hud()
	reset()  # the first play's draws


## Every owner says every thanks line (any of them can get any crate).
func speaker_lines() -> Dictionary:
	return with_thanks_lines(with_order_lines(SPEAKER_LINES))

## The shop owners know you from Episode 1, so they just say "¡Hola!".
func starting_met() -> Dictionary:
	return {"baker": true, "dress_owner": true, "wine_seller": true}

func reset() -> void:
	canela_gone = false
	poster_given = false
	trail_idx = 0
	dog_carried = ""
	found = false
	ruckus_heard_idx = -1
	super()

func state_vars() -> Array:
	return super() + ["canela_gone", "poster_given", "trail_idx", "last_clue", "dog_carried", "found", "ruckus_heard_idx"]


func scene_title(place_id: String) -> String:
	if not is_searching():
		return super(place_id)
	if place_id != "produce":
		return _title("scene_search", place_id)
	if not poster_given:
		return _title("ep2_scene_favor")
	return _title("ep2_scene_dog" if dog_carried != "" else "ep2_scene_rosa")


func settle_hud() -> void:
	if _poster_tween:
		_poster_tween.kill()
	_poster.scale = Vector2.ONE


## After round 2: the search (it starts when you get back to the stand).
func _rounds_done() -> void:
	phase = Phase.SEARCHING


## Round 1 (Jorge): each of the six items once, two per crate, a pepper
## with an apple or the banana (so the noun alone never picks it, nor the
## color). Round 2 (Rosa): three different items as the pair ("Dame dos
## ..."), each with one item of another kind. Shops in a random order.
func _draw_rounds() -> Array:
	var peppers := shuffled(["pepper_red", "pepper_green", "pepper_yellow"])
	var others := shuffled(["apple", "apple_green", "banana"])
	var r1: Array = []
	for i in 3:
		r1.append(shuffled([peppers[i], others[i]]))
	var r2: Array = []
	for p in shuffled(COUNTER_ITEMS).slice(0, 3):
		r2.append([p, p, pick(COUNTER_ITEMS.filter(func(x): return NOUN[x] != NOUN[p]))])
	return [_round("jorge", r1), _round("rosa", r2)]


## The rounds, then the trail and the park's lineup.
func _draw_content() -> void:
	super()
	if randomize_content:
		trail = shuffled(DeliveryStory.SHOPS) + ["park"]
		lineup = shuffled(LINEUP)
	else:
		trail = FIXED_TRAIL.duplicate()
		lineup = LINEUP.duplicate()
	last_clue = clue_from("produce")


## "Se fue a ..." told at a place, sending you to the stop after it on the
## trail: [line, speaker]. "produce" is Jorge's first clue.
func clue_from(place: String) -> Array:
	var i := 0 if place == "produce" else trail.find(place) + 1
	return [GONE_TO_LINE[trail[i]], PLACE_SPEAKER[place]]


# --- map help -------------------------------------------------------------------------
# Delivering: as in Episode 1. Searching: points at the next stop on the trail
# and replays the last "Se fue a ..." until you reach the park.

func help_active() -> bool:
	if is_delivering():
		return true
	return is_searching() and poster_given and dog_carried == "" and not reached_park()

func help_target() -> String:
	return delivery_target() if is_delivering() else search_target()

func help_line() -> Array:
	return super() if is_delivering() else last_clue


# --- queries ---------------------------------------------------------------------------

func is_slip_crate() -> bool:
	return round_idx == rounds.size() - 1 and crate_idx == current_round()["crates"].size() - 1

## The ruckus to play on reaching the map, or "" for none: once per clue,
## the first time you're on the map heading for a shop.
func pending_ruckus() -> String:
	if not (is_searching() and poster_given) or reached_park():
		return ""
	if ruckus_heard_idx == trail_idx or not RUCKUS_NAME.has(search_target()):
		return ""
	return "res://audio/%s/effects/Ruckus_%s_%s.wav" % [
		Episode.language, RUCKUS_NAME[search_target()], Episode.language]

func mark_ruckus_heard() -> void:
	ruckus_heard_idx = trail_idx

func search_target() -> String:
	return trail[mini(trail_idx, trail.size() - 1)]

func reached_park() -> bool:
	return trail_idx >= trail.size()

## Where a place is on the trail (-1 if it isn't).
func trail_position(place: String) -> int:
	return trail.find(place)

## Rosa's line for a wrong dog: the one part of her description it fails.
func fails_line(dog: String) -> String:
	return DOGS[dog]["fails"]


# --- flow --------------------------------------------------------------------------------

func slip() -> void:
	canela_gone = true
	changed.emit()


func give_poster() -> void:
	poster_given = true
	help.level = 0
	last_clue = clue_from("produce")
	changed.emit()


var _poster_tween: Tween

## Gives the poster, flying it from `from` (screen pixels) into its inventory spot.
func fly_poster_in(from: Vector2) -> void:
	give_poster()
	var dest := _poster.position
	_poster.position = from - poster_size / 2.0
	_poster.scale = Vector2.ONE * 0.6
	_poster_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_poster_tween.tween_property(_poster, "position", dest, 0.7)
	_poster_tween.tween_property(_poster, "scale", Vector2.ONE, 0.7)
	await _poster_tween.finished
	Fx.pulse_once(_poster, 0.2)


## The player reached the next stop on the trail.
func follow_trail(place: String) -> void:
	trail_idx += 1
	help.level = 0
	if place != "park":
		last_clue = clue_from(place)
	changed.emit()


func carry_dog(dog: String) -> void:
	dog_carried = dog
	changed.emit()


## A wrong dog goes back to the park.
func drop_dog() -> void:
	dog_carried = ""
	changed.emit()


func find_canela() -> void:
	found = true
	canela_gone = false
	dog_carried = ""
	phase = Phase.DONE
	changed.emit()


func debug_text() -> String:
	var s := super()
	if is_searching():
		s += " · trail %d → %s · dog %s" % [trail_idx, search_target(), dog_carried]
	return s


## Keys 1 / 2: carrying round 1's / round 2's first crate. 3: the search.
func debug_jumps() -> Array[Callable]:
	return [debug_start_delivery.bind(0), debug_start_delivery.bind(1), debug_start_search]


## Debug: skip straight to the search, back at the stand (the 3 key).
func debug_start_search() -> void:
	Episode.reset()
	Episode.debug_enter(2)
	round_idx = rounds.size() - 1
	meet("jorge")
	meet("rosa")
	canela_gone = true
	phase = Phase.SEARCHING
	changed.emit()
	Episode.go_to(Episode.PRODUCE_SCENE)


# --- poster and dog HUD ------------------------------------------------------------------
# During the search the poster sits in the inventory spot at the bottom
# center of every screen, with the dog on its leash beside it once you've
# picked one. Tap the poster: on the map it replays the last "Se fue a ...";
# anywhere else, Rosa's description.

## Poster size, and the dog's height, in screen pixels.
var poster_size := Vector2(72, 88)
var hud_dog_height := 84.0
var hud_bottom := 8.0
var hud_gap := 24.0
var poster_paper_color := Color(0.99, 0.97, 0.9)
var poster_border_color := Color(0.75, 0.25, 0.2)

var _hud: Control
var _poster: Control
var _dog: Control
var _dog_tex: TextureRect
var _hud_mode := "top_right"


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 7
	add_child(layer)
	_hud = Control.new()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.visible = false
	layer.add_child(_hud)

	_poster = PanelContainer.new()
	_poster.set_meta(HoverNames.META_ID, "name_poster")
	var style := StyleBoxFlat.new()
	style.bg_color = poster_paper_color
	style.border_color = poster_border_color
	style.set_border_width_all(3)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(6)
	style.shadow_color = Color(0, 0, 0, 0.25)
	style.shadow_size = 4
	_poster.add_theme_stylebox_override("panel", style)
	_poster.custom_minimum_size = poster_size
	_poster.size = poster_size
	_poster.pivot_offset = poster_size / 2.0
	_poster.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_poster.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			tap_poster()
	)
	_hud.add_child(_poster)
	var sketch := TextureRect.new()
	sketch.texture = POSTER_SKETCH
	sketch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sketch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sketch.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sketch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poster.add_child(sketch)

	# The dog on its leash: the leash runs up from the collar, out of the top.
	_dog = Control.new()
	_dog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_dog)
	var leash := TextureRect.new()
	leash.texture = LEASH
	leash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	leash.stretch_mode = TextureRect.STRETCH_SCALE
	leash.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	leash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dog.add_child(leash)
	_dog_tex = TextureRect.new()
	_dog_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dog_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_dog_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_dog_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dog.add_child(_dog_tex)
	_dog.set_meta("leash", leash)

	changed.connect(_update_hud)
	_update_hud()


func _update_hud() -> void:
	if _hud == null:
		return
	_hud.visible = is_searching() and poster_given
	Episode.caption_raised = _hud.visible
	_dog.visible = dog_carried != ""
	var dog_w := 0.0
	if _dog.visible:
		var tex: Texture2D = DOGS[dog_carried]["texture"]
		dog_w = hud_dog_height * tex.get_width() / tex.get_height()
		_dog_tex.texture = tex
		_dog_tex.size = Vector2(dog_w, hud_dog_height)
		_dog_tex.position = Vector2.ZERO
		var leash: TextureRect = _dog.get_meta("leash")
		var lh := hud_dog_height * 0.9
		var lw := lh * LEASH.get_width() / LEASH.get_height()
		leash.size = Vector2(lw, lh)
		# Its loop end at the collar (about 55% across, 45% down the art).
		leash.position = Vector2(dog_w * 0.55 - lw * 0.5, hud_dog_height * 0.45 - lh)
	var total := poster_size.x + (hud_gap + dog_w if _dog.visible else 0.0)
	var left := 640.0 - total / 2.0
	var cy := Episode.bar_center_y()
	_poster.position = Vector2(left, cy - poster_size.y / 2.0)
	_dog.position = Vector2(left + poster_size.x + hud_gap, cy - hud_dog_height / 2.0)


func set_hud_mode(mode: String) -> void:
	_hud_mode = mode


## Screen center of where a carried dog stands in the inventory spot (for a
## dog flying in from the park).
func dog_slot_position(dog: String) -> Vector2:
	var tex: Texture2D = DOGS[dog]["texture"]
	var w := hud_dog_height * tex.get_width() / tex.get_height()
	var left := 640.0 - (poster_size.x + hud_gap + w) / 2.0
	return Vector2(left + poster_size.x + hud_gap + w / 2.0, Episode.bar_center_y())

func poster_position() -> Vector2:
	return _poster.get_global_rect().get_center()


## Tapping the poster: on the map, the last clue; elsewhere, the description.
func tap_poster() -> void:
	Fx.pulse_once(_poster, 0.12)
	if _hud_mode == "inventory" and help_active():
		await Episode.play_line(last_clue[0], last_clue[1])
		return
	await play_description()


## Rosa's three clues in a row. Awaitable. Stops if another line starts.
func play_description() -> void:
	for i in DESCRIPTION.size():
		if i > 0:
			var serial: int = Episode._serial
			await get_tree().create_timer(0.25, false).timeout
			if Episode._serial != serial:
				return  # left the place, or another line started
		if not await Episode.play_line(DESCRIPTION[i], "rosa"):
			return  # another line cut in
