class_name ContestCake
extends Node2D
## One of Episode 3's contest cakes (Episode3Story.cakes, drawn at each reset), built from layers:
## a base in its flavor, drawn big or small, with its topping fruit placed on
## the top surface. Its origin is the bottom center of the base (the plate),
## so it stands on the table. Twelve cakes from three bases and four toppings.
##
## Art: art/props/cake_base_<flavor>.png (plain cakes, no fruit on top); if
## one is missing, Episode 1's cut cake (cake_<flavor>.png) stands in. Toppings:
## art/props/cherry_single.png (one cherry) and lemon_slice.png, drawn at
## the cake top's angle (the older cake_topping_* names and the fruit sprites
## are fallbacks), and pear_slice.png. Strawberries use the fruit sprite.

const BASE_FALLBACK := {
	"chocolate": "res://art/props/cake_chocolate.png",
	"strawberry": "res://art/props/cake_strawberry.png",
	"lemon": "res://art/props/cake_lemon.png",
}
const TOPPING_ART := {
	"strawberry": ["res://art/props/cake_topping_strawberry.png", "res://art/props/Fruit_Sprites_0004_Strawberry.png"],
	"cherry": ["res://art/props/cherry_single.png", "res://art/props/cake_topping_cherry.png",
		"res://art/props/Fruit_Sprites_0000_Cherry.png"],
	"lemon": ["res://art/props/lemon_slice.png", "res://art/props/cake_topping_lemon_slice.png",
		"res://art/props/Fruit_Sprites_0002_Lemon.png"],
	"pear": ["res://art/props/pear_slice.png", "res://art/props/cake_topping_pear.png",
		"res://art/props/Fruit_Sprites_0003_GreenPear.png"],
}

# --- tuning (shared by every cake) ------------------------------------------------------
## Height of a big cake's base, in design pixels; a small one is small_scale of it.
static var big_height := 100.0
static var small_scale := 0.7
## The top surface in the base art, as fractions of the art's size: the
## center of its ellipse and its radii. Toppings are placed inside it.
static var top_center := Vector2(0.42, 0.2)
static var top_radius := Vector2(0.28, 0.1)
## How tall each topping is drawn, as a fraction of the cake's height.
static var topping_height := 0.2
## Where a pinned medal hangs: fractions of the base art (front of the cake).
static var medal_anchor_frac := Vector2(0.3, 0.62)
static var medal_size := 58.0

## Topping spots on the top surface (unit ellipse coordinates), back to front.
const SPOTS_BIG := [Vector2(-0.55, -0.45), Vector2(0.15, -0.6), Vector2(-0.1, 0.0),
	Vector2(0.6, 0.05), Vector2(-0.6, 0.4), Vector2(0.25, 0.55)]
const SPOTS_SMALL := [Vector2(-0.4, -0.35), Vector2(0.35, -0.2), Vector2(-0.05, 0.45)]
## Toppings drawn bigger than topping_height (a multiplier).
const TOPPING_SIZE := {"pear": 1.35}
## Lemon and pear slices are big: two on any cake, one on each side.
const SPOTS_LEMON := [Vector2(-0.55, 0.05), Vector2(0.5, -0.05)]

const PLATE := "res://art/props/cake_plate.png"
## The gold-medal cake after Canela has had it (no plate in the art).
const BITTEN := "res://art/props/cake_mess_winner.png"

var cake_id := 0
var _toppings: Array = []
var info: Dictionary
var _base: Sprite2D
var _medal: Control
var _height := 0.0


static func make(id: int) -> ContestCake:
	var c := ContestCake.new()
	c.setup(id)
	return c


static func _load_first(paths: Array) -> Texture2D:
	for p in paths:
		if ResourceLoader.exists(p):
			return load(p)
	return null


func setup(id: int) -> void:
	cake_id = id
	info = Ep3.cakes[id]
	_height = big_height * (1.0 if info["size"] == "big" else small_scale)
	var flavor: String = info["flavor"]
	var tex := _load_first(["res://art/props/cake_base_%s.png" % flavor, BASE_FALLBACK[flavor]])
	_base = Sprite2D.new()
	_base.texture = tex
	_base.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_base.offset = Vector2(0, -tex.get_height() / 2.0)
	_base.scale = Vector2.ONE * (_height / tex.get_height())
	add_child(_base)
	var spots: Array = SPOTS_BIG if info["size"] == "big" else SPOTS_SMALL
	if info["topping"] in ["lemon", "pear"]:
		spots = SPOTS_LEMON
	var ttex := _load_first(TOPPING_ART[info["topping"]])
	for spot in spots:
		var t := Sprite2D.new()
		t.texture = ttex
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if ttex.get_height() <= 64 \
			else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		t.offset = Vector2(0, -ttex.get_height() / 2.0)  # sits on the surface
		t.scale = Vector2.ONE * (_height * topping_height * TOPPING_SIZE.get(info["topping"], 1.0) / ttex.get_height())
		t.position = _art_to_local(top_center + Vector2(spot.x * top_radius.x, spot.y * top_radius.y))
		add_child(t)
		_toppings.append(t)


## A point given as fractions of the base art, in this node's coordinates.
func _art_to_local(frac: Vector2) -> Vector2:
	var size := _base.texture.get_size() * _base.scale
	return Vector2((frac.x - 0.5) * size.x, -size.y + frac.y * size.y)


## The base's drawn width (the plate's width), in this node's units.
func base_width() -> float:
	return _base.texture.get_width() * _base.scale.x


## An empty plate the size of this cake's, standing where a cake would.
static func make_plate(width: float) -> Sprite2D:
	var tex: Texture2D = load(PLATE)
	var p := Sprite2D.new()
	p.texture = tex
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	p.offset = Vector2(0, -tex.get_height() / 2.0)
	p.scale = Vector2.ONE * (width / tex.get_width())
	return p


## Swaps this cake for the bitten one (cake_mess_winner.png) on its plate.
## The medal stays on top.
func show_bitten() -> void:
	if has_node("Bitten"):
		return
	var w := base_width()
	_base.visible = false
	for t in _toppings:
		t.visible = false
	var plate := make_plate(w)
	plate.name = "Plate"
	add_child(plate)
	var tex: Texture2D = load(BITTEN)
	var b := Sprite2D.new()
	b.name = "Bitten"
	b.texture = tex
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.offset = Vector2(0, -tex.get_height() / 2.0)
	b.scale = Vector2.ONE * (w * 0.82 / tex.get_width())
	b.position = Vector2(0, -plate.texture.get_height() * plate.scale.y * 0.3)
	add_child(b)
	if _medal:
		move_child(_medal, -1)


## True if a global (screen) point is on the cake's opaque pixels.
func hit(global_pos: Vector2) -> bool:
	if not visible:
		return false
	var local: Vector2 = _base.get_global_transform().affine_inverse() * global_pos
	return _base.get_rect().has_point(local) and _base.is_pixel_opaque(local)


## Global position where a pinned medal hangs.
func medal_anchor() -> Vector2:
	return to_global(_art_to_local(medal_anchor_frac))


## Pins a medal on the front of the cake.
func pin_medal(metal: String) -> void:
	if _medal:
		_medal.queue_free()
	var m := Episode3Story.MedalIcon.new()
	m.size = Vector2(medal_size, medal_size)
	m.position = _art_to_local(medal_anchor_frac) - m.size / 2.0
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.set_metal(metal)
	add_child(m)
	_medal = m


## Shows or hides the toppings at once (an owner's base cake before delivery).
func set_toppings_visible(on: bool) -> void:
	for t in _toppings:
		t.visible = on
		t.modulate.a = 1.0


## The toppings drop onto the cake one by one. Awaitable.
func reveal_toppings() -> void:
	for t in _toppings:
		t.visible = true
		t.modulate.a = 0.0
		var y: float = t.position.y
		t.position.y = y - 30.0
		var tw := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(t, "modulate:a", 1.0, 0.18)
		tw.tween_property(t, "position:y", y, 0.18)
		await tw.finished


## Help level 2: cakes that fail the clue just replayed fade back.
func set_dimmed(on: bool) -> void:
	create_tween().tween_property(self, "modulate", Color(1, 1, 1, 0.35) if on else Color.WHITE, 0.25)


## Help level 3: the right cake pulses until it's clicked.
var _pulse: Tween
var _rest_scale := Vector2.ZERO

func set_pulsing(on: bool) -> void:
	if _rest_scale == Vector2.ZERO:
		_rest_scale = scale
	if _pulse:
		_pulse.kill()
		_pulse = null
		scale = _rest_scale
	if on:
		_pulse = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		_pulse.tween_property(self, "scale", _rest_scale * 1.1, 0.4)
		_pulse.tween_property(self, "scale", _rest_scale, 0.4)


func shake() -> void:
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	for i in 2:
		t.tween_property(self, "rotation", 0.06, 0.07)
		t.tween_property(self, "rotation", -0.06, 0.14)
	t.tween_property(self, "rotation", 0.0, 0.07)
