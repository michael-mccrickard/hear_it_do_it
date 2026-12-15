class_name Cafe6Art
extends RefCounted
## Episode 6's placeholder drawings, made in code (no art files yet): the 12
## menu items, the kitchen's add-ons and tools, the to-go bag and the tray,
## and stand-in figures for the two new callers. All static, each drawing on
## any CanvasItem at a center `c` and size `s` (about the icon's half width).
##
##   Cafe6Art.Icon     a Control that draws one thing (tablet, shelves, bar)
##   Cafe6Art.Person   a caller or diner: the real sprites where they exist
##                     (Rosa, Jorge, Carlos), a drawn stand-in otherwise

const INK := CafeArt.INK
const COFFEE := Color(0.33, 0.2, 0.12)
const LATTE := Color(0.72, 0.53, 0.36)
const TEA := Color(0.78, 0.48, 0.15)
const COCOA := Color(0.42, 0.24, 0.14)
const ORANGE := Color(1.0, 0.6, 0.1)
const BEER := Color(0.95, 0.72, 0.2)
const WATER := Color(0.75, 0.9, 1.0)
const MUG := Color(0.97, 0.96, 0.92)
const BREAD := Color(0.9, 0.7, 0.4)
const CRUST := Color(0.7, 0.46, 0.2)
const PAPER := Color(0.82, 0.68, 0.48)
const DIRT := Color(0.45, 0.36, 0.2, 0.8)

## Art files (the phone scene uses them; elsewhere the drawings above still stand in).
## Menu items come in two sets: "tablet" (the phone orders) and "kitchen".
## Art files are named in English (cafe_kitchen_coffee.png); the game's ids
## are Spanish, so ART_NAME maps one to the other.
const ITEM_ART := "res://art/props/cafe_%s_%s.png"
const ADDON_ART := "res://art/props/cafe_addon_%s.png"
const ART_NAME := {
	"cafe": "coffee", "cerveza": "beer", "te": "tea", "chocolate": "hot_chocolate",
	"jugo": "orange_juice", "agua": "water", "medialuna": "croissant", "tostada": "toast",
	"sandwich": "sandwich", "sopa": "soup", "ensalada": "salad", "pastel": "cake",
	"leche": "milk", "azucar": "sugar", "hielo": "ice", "limon": "lemon",
	"crema": "whipped_cream", "cremacafe": "creamer", "mantequilla": "butter",
	"mermelada": "jam", "jamon": "ham", "queso": "cheese", "tomate": "tomato",
	"lechuga": "lettuce", "pollo": "chicken", "cebolla": "onion", "aguacate": "avocado",
	"malvaviscos": "marshmallows",
}
## Framed icons (their own tile), used for an add-on with no cafe_addon_ sprite.
const ICON_ART := "res://art/props/cafe_icon_%s.png"
const TOOL_ART := {
	"small": "res://art/props/cafe_kitchen_small.png",
	"big": "res://art/props/cafe_kitchen_big.png",
	"microwave": "res://art/props/cafe_kitchen_microwave.png",
	"bell": "res://art/props/cafe_kitchen_bell.png",
	"plate": "res://art/props/cafe_icon_for_here.png",
	"bag": "res://art/props/cafe_icon_to_go.png",
	"clock": "res://art/props/cafe_icon_clock.png",
}
static var _art_cache := {}


## The selection outline: its width on screen (px), and the transparent
## border added round a sprite so the outline has room (texture px).
const OUTLINE_PX := 4.0
const PAD := 24
const OUTLINE_COLOR := Color(0.95, 0.6, 0.15)
const _OUTLINE_SHADER := """
shader_type canvas_item;
uniform bool enabled = false;
uniform float width = 8.0;  // texture pixels
uniform vec4 outline_color : source_color = vec4(0.95, 0.6, 0.15, 1.0);
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (enabled && c.a < 1.0) {
		float a = 0.0;
		for (int i = 0; i < 24; i++) {
			float ang = 6.2831853 * float(i) / 24.0;
			vec2 o = vec2(cos(ang), sin(ang)) * TEXTURE_PIXEL_SIZE;
			a = max(a, texture(TEXTURE, UV + o * width).a);
			a = max(a, texture(TEXTURE, UV + o * width * 0.5).a);
		}
		c = vec4(mix(outline_color.rgb, c.rgb, c.a), max(c.a, a * outline_color.a));
	}
	COLOR = c;  // (the COLOR input already holds the texture alpha: don't multiply by it)
}
"""
static var _outline_shader: Shader = null
static var _padded := {}


## A new material that draws an orange outline round a sprite while its
## "enabled" parameter is on. Use it with padded() textures.
static func outline_material() -> ShaderMaterial:
	if _outline_shader == null:
		_outline_shader = Shader.new()
		_outline_shader.code = _OUTLINE_SHADER
	var m := ShaderMaterial.new()
	m.shader = _outline_shader
	m.set_shader_parameter("outline_color", OUTLINE_COLOR)
	return m


## A copy of a texture with PAD transparent pixels all round (cached).
static func padded(tex: Texture2D) -> Texture2D:
	if not _padded.has(tex):
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var out := Image.create(img.get_width() + PAD * 2, img.get_height() + PAD * 2, false, Image.FORMAT_RGBA8)
		out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(PAD, PAD))
		_padded[tex] = ImageTexture.create_from_image(out)
	return _padded[tex]


## A texture by path, or null if the file isn't there (cached either way).
static func art(path: String) -> Texture2D:
	if not _art_cache.has(path):
		_art_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _art_cache[path]


## A menu item's picture from a set ("tablet" or "kitchen"), or null.
static func item_texture(id: String, set_name := "tablet") -> Texture2D:
	return art(ITEM_ART % [set_name, ART_NAME.get(id, id)])


## An add-on's picture (cafe_addon_<english>.png, else the framed
## cafe_icon_<english>.png), or null.
static func addon_texture(a: String) -> Texture2D:
	var tex := art(ADDON_ART % ART_NAME.get(a, a))
	return tex if tex else art(ICON_ART % ART_NAME.get(a, a))


## True if an add-on's picture is a framed icon (drawn without a tile).
static func addon_framed(a: String) -> bool:
	return art(ADDON_ART % ART_NAME.get(a, a)) == null and art(ICON_ART % ART_NAME.get(a, a)) != null


## A framed icon for the order slip ("plate" = for here, "bag" = to go, "clock"), or null.
static func tool_texture(t: String) -> Texture2D:
	return art(TOOL_ART[t]) if TOOL_ART.has(t) else null


## `tex` scaled to fit `box`, centered, keeping its shape. Returns where it went.
static func fit_rect(tex: Texture2D, box: Rect2) -> Rect2:
	var sz := tex.get_size()
	var k := minf(box.size.x / sz.x, box.size.y / sz.y)
	var d := sz * k
	return Rect2(box.position + (box.size - d) / 2.0, d)


## Draws a menu item from its art if there is any, else the code drawing.
static func draw_item_art(ci: CanvasItem, id: String, c: Vector2, s: float, opts := {}) -> void:
	var tex := item_texture(id)
	if tex:
		ci.draw_texture_rect(tex, fit_rect(tex, Rect2(c - Vector2(s, s), Vector2(s, s) * 2.0)), false)
	else:
		draw_item(ci, id, c, s, opts)


## Draws a tool from its framed icon if there is one, else the code drawing.
static func draw_tool_art(ci: CanvasItem, t: String, c: Vector2, s: float) -> void:
	var tex := tool_texture(t)
	if tex:
		ci.draw_texture_rect(tex, fit_rect(tex, Rect2(c - Vector2(s, s), Vector2(s, s) * 2.0)), false)
	else:
		draw_tool(ci, t, c, s)


## The mouseover word for an item or add-on (UiText ids).
static func name_id(kind: String) -> String:
	return "name_e6_" + kind


## Fx's pulses, with a Control scaled about its center (not its corner).
## `loop` keeps it going until Fx.pulse_stop().
static func pulse(node: CanvasItem, amount := 0.12, loop := false) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node is Control:
		(node as Control).pivot_offset = (node as Control).size / 2.0
	if loop:
		Fx.pulse_start(node, amount)
	else:
		Fx.pulse_once(node, amount)


# --- the menu ------------------------------------------------------------------------------

## One menu item. opts: "size" ("small" / "big": the cup drawn smaller or
## larger), "cold" (no steam on a hot item), "dirty" (a dirty glass or spoon),
## "adds" (add-ons drawn on it).
static func draw_item(ci: CanvasItem, id: String, c: Vector2, s: float, opts := {}) -> void:
	var k := 1.0
	match opts.get("size", ""):
		"small":
			k = 0.8
		"big":
			k = 1.15
	var sk := s * k
	var lw := maxf(1.5, s * 0.06)
	match id:
		"cafe", "te", "chocolate":
			var liquid: Color = {"cafe": COFFEE, "te": TEA, "chocolate": COCOA}[id]
			_mug(ci, c, sk, liquid, lw)
			if id == "chocolate" or "crema" in opts.get("adds", []):
				ci.draw_circle(c + Vector2(0, -0.5 * sk), 0.32 * sk, Color.WHITE)
			if not opts.get("cold", false):
				_steam(ci, c + Vector2(0, -0.75 * sk), sk, lw)
		"jugo", "agua":
			_glass(ci, c, sk, ORANGE if id == "jugo" else WATER, lw, opts.get("dirty", false))
		"cerveza":
			_glass(ci, c, sk, BEER, lw, opts.get("dirty", false))
			ci.draw_colored_polygon(CafeArt.ellipse(c + Vector2(0, -0.38) * sk, 0.48 * sk, 0.14 * sk, 16), Color.WHITE)
			for d in [Vector2(-0.25, -0.5), Vector2(0.05, -0.55), Vector2(0.3, -0.48)]:
				ci.draw_circle(c + d * sk, 0.13 * sk, Color.WHITE)
		"medialuna":
			var pts := PackedVector2Array()
			for i in 21:
				var a := PI * (0.1 + 0.8 * i / 20.0)
				pts.append(c + Vector2(cos(a) * 0.85 * s, -sin(a) * 0.55 * s + 0.25 * s))
			for i in 21:
				var a := PI * (0.9 - 0.8 * i / 20.0)
				pts.append(c + Vector2(cos(a) * 0.5 * s, -sin(a) * 0.25 * s + 0.25 * s))
			CafeArt.shape(ci, pts, BREAD.darkened(0.05), lw)
			if not opts.get("cold", false) and opts.get("hot", false):
				_steam(ci, c + Vector2(0, -0.4 * s), s, lw)
		"tostada":
			var r := Rect2(c - Vector2(0.6, 0.55) * s, Vector2(1.2, 1.1) * s)
			ci.draw_rect(r, CRUST)
			ci.draw_rect(r.grow(-0.12 * s), BREAD)
			ci.draw_rect(r, INK, false, lw)
			if opts.get("hot", false) and not opts.get("cold", false):
				_steam(ci, c + Vector2(0, -0.7 * s), s, lw)
		"sandwich":
			var p := PackedVector2Array([c + Vector2(-0.75, 0.5) * s, c + Vector2(0.75, 0.5) * s, c + Vector2(0, -0.6) * s])
			CafeArt.shape(ci, p, BREAD, lw)
			ci.draw_line(c + Vector2(-0.45, 0.2) * s, c + Vector2(0.45, 0.2) * s, Color(0.95, 0.5, 0.55), 0.14 * s)
			ci.draw_line(c + Vector2(-0.3, 0.0) * s, c + Vector2(0.3, 0.0) * s, Color(0.4, 0.75, 0.3), 0.1 * s)
		"sopa", "ensalada":
			_bowl(ci, c, s, Color(0.9, 0.42, 0.2) if id == "sopa" else Color(0.35, 0.7, 0.3), lw, id == "ensalada")
			if id == "sopa":
				_spoon(ci, c + Vector2(0.45, -0.35) * s, s * 0.7, lw, opts.get("dirty", false))
				if not opts.get("cold", false):
					_steam(ci, c + Vector2(-0.1, -0.55) * s, s, lw)
		"pastel":
			var p := PackedVector2Array([c + Vector2(-0.7, 0.45) * s, c + Vector2(0.7, 0.45) * s,
				c + Vector2(0.7, -0.25) * s, c + Vector2(-0.3, -0.45) * s])
			CafeArt.shape(ci, p, Color(0.98, 0.88, 0.72), lw)
			ci.draw_line(c + Vector2(-0.6, 0.05) * s, c + Vector2(0.65, 0.05) * s, Color(0.9, 0.4, 0.55), 0.14 * s)
			ci.draw_circle(c + Vector2(0.2, -0.45) * s, 0.12 * s, Color(0.85, 0.1, 0.2))
	# Add-ons drawn small beside the item (the kitchen build).
	var adds: Array = opts.get("adds", [])
	for i in adds.size():
		if adds[i] == "crema":
			continue
		draw_addon(ci, adds[i], c + Vector2(-0.7 * s + i * 0.5 * s, 0.95 * s), s * 0.3)


static func _mug(ci: CanvasItem, c: Vector2, s: float, liquid: Color, lw: float) -> void:
	var body := Rect2(c + Vector2(-0.5, -0.45) * s, Vector2(1.0, 1.0) * s)
	ci.draw_arc(c + Vector2(0.55, 0.05) * s, 0.25 * s, -PI / 2, PI / 2, 12, INK, lw * 1.6)
	ci.draw_rect(body, MUG)
	ci.draw_rect(Rect2(body.position + Vector2(0.06, 0.06) * s, Vector2(0.88, 0.2) * s), liquid)
	ci.draw_rect(body, INK, false, lw)


static func _glass(ci: CanvasItem, c: Vector2, s: float, liquid: Color, lw: float, dirty := false) -> void:
	var top_w := 0.5 * s
	var bot_w := 0.38 * s
	var outline := PackedVector2Array([c + Vector2(-top_w, -0.6 * s), c + Vector2(top_w, -0.6 * s),
		c + Vector2(bot_w, 0.6 * s), c + Vector2(-bot_w, 0.6 * s)])
	var fill := PackedVector2Array([c + Vector2(-top_w * 0.92, -0.3 * s), c + Vector2(top_w * 0.92, -0.3 * s),
		c + Vector2(bot_w * 0.95, 0.58 * s), c + Vector2(-bot_w * 0.95, 0.58 * s)])
	ci.draw_colored_polygon(outline, Color(0.9, 0.96, 1.0, 0.6))
	ci.draw_colored_polygon(fill, liquid)
	var closed := outline.duplicate()
	closed.append(outline[0])
	ci.draw_polyline(closed, INK, lw)
	if dirty:
		for d in [Vector2(-0.2, -0.4), Vector2(0.15, -0.1), Vector2(-0.05, 0.3), Vector2(0.25, -0.45)]:
			ci.draw_circle(c + d * s, 0.08 * s, DIRT)


static func _bowl(ci: CanvasItem, c: Vector2, s: float, food: Color, lw: float, leafy: bool) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var a := PI * i / 16.0
		pts.append(c + Vector2(cos(a) * 0.8 * s, sin(a) * 0.55 * s))
	CafeArt.shape(ci, pts, MUG, lw)
	ci.draw_colored_polygon(CafeArt.ellipse(c, 0.72 * s, 0.16 * s, 24), food)
	if leafy:
		for d in [Vector2(-0.35, -0.12), Vector2(0.1, -0.2), Vector2(0.4, -0.08), Vector2(-0.05, -0.02)]:
			ci.draw_circle(c + d * s, 0.17 * s, food.lightened(0.2))
		ci.draw_circle(c + Vector2(0.2, -0.1) * s, 0.1 * s, Color(0.9, 0.2, 0.2))


static func _spoon(ci: CanvasItem, c: Vector2, s: float, lw: float, dirty := false) -> void:
	ci.draw_line(c, c + Vector2(0.5, -0.7) * s, CafeArt.METAL, lw * 1.5)
	ci.draw_colored_polygon(CafeArt.ellipse(c, 0.18 * s, 0.12 * s, 12), Color(0.75, 0.75, 0.8))
	if dirty:
		ci.draw_circle(c, 0.08 * s, DIRT)
		ci.draw_circle(c + Vector2(0.25, -0.35) * s, 0.06 * s, DIRT)


static func _steam(ci: CanvasItem, c: Vector2, s: float, lw: float) -> void:
	for dx in [-0.22, 0.0, 0.22]:
		var pts := PackedVector2Array()
		for i in 7:
			var t := i / 6.0
			pts.append(c + Vector2(dx * s + sin(t * TAU) * 0.06 * s, -t * 0.45 * s))
		ci.draw_polyline(pts, Color(0.6, 0.6, 0.65, 0.8), lw)


# --- the kitchen ---------------------------------------------------------------------------

static func draw_addon(ci: CanvasItem, a: String, c: Vector2, s: float) -> void:
	var lw := maxf(1.2, s * 0.08)
	match a:
		"leche":
			var r := Rect2(c - Vector2(0.4, 0.5) * s, Vector2(0.8, 1.1) * s)
			ci.draw_rect(r, Color.WHITE)
			ci.draw_rect(Rect2(r.position, Vector2(0.8, 0.3) * s), Color(0.3, 0.55, 0.9))
			ci.draw_rect(r, INK, false, lw)
		"azucar":
			for d in [Vector2(-0.3, 0.15), Vector2(0.3, 0.15), Vector2(0.0, -0.35)]:
				var r := Rect2(c + d * s - Vector2(0.25, 0.25) * s, Vector2(0.5, 0.5) * s)
				ci.draw_rect(r, Color.WHITE)
				ci.draw_rect(r, INK, false, lw)
		"hielo":
			for d in [Vector2(-0.3, 0.15), Vector2(0.3, 0.15), Vector2(0.0, -0.35)]:
				var r := Rect2(c + d * s - Vector2(0.27, 0.27) * s, Vector2(0.54, 0.54) * s)
				ci.draw_rect(r, Color(0.8, 0.94, 1.0, 0.9))
				ci.draw_rect(r, Color(0.4, 0.6, 0.8), false, lw)
		"limon":
			ci.draw_circle(c, 0.6 * s, Color(1.0, 0.88, 0.2))
			ci.draw_circle(c, 0.45 * s, Color(1.0, 0.96, 0.6))
			for i in 6:
				var ang := TAU * i / 6.0
				ci.draw_line(c, c + Vector2(cos(ang), sin(ang)) * 0.45 * s, Color(1.0, 0.85, 0.2), lw)
		"crema":
			for i in 3:
				ci.draw_colored_polygon(CafeArt.ellipse(c + Vector2(0, (0.3 - i * 0.3) * s), (0.6 - i * 0.15) * s, 0.2 * s, 16), Color.WHITE)
			ci.draw_arc(c, 0.6 * s, 0.0, TAU, 16, Color(0.8, 0.8, 0.8), lw * 0.6)
		"cremacafe":
			# Placeholder until there's art (cafe_addon_creamer.png): a small
			# white creamer jug with a spout and a handle.
			var body := PackedVector2Array([c + Vector2(-0.4, -0.45) * s, c + Vector2(0.35, -0.45) * s,
				c + Vector2(0.45, 0.55) * s, c + Vector2(-0.45, 0.55) * s])
			ci.draw_colored_polygon(body, Color(0.98, 0.97, 0.93))
			ci.draw_polyline(body + PackedVector2Array([body[0]]), INK, lw)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.4, -0.45) * s, c + Vector2(-0.7, -0.6) * s,
				c + Vector2(-0.42, -0.25) * s]), Color(0.98, 0.97, 0.93))
			ci.draw_arc(c + Vector2(0.5, 0.0) * s, 0.22 * s, -1.4, 1.4, 10, INK, lw)
			ci.draw_rect(Rect2(c + Vector2(-0.36, -0.38) * s, Vector2(0.7, 0.12) * s), Color(0.93, 0.88, 0.75))
		"mantequilla":
			var r := Rect2(c - Vector2(0.6, 0.3) * s, Vector2(1.2, 0.6) * s)
			ci.draw_rect(r, Color(1.0, 0.92, 0.5))
			ci.draw_rect(r, INK, false, lw)
		"mermelada":
			var r := Rect2(c - Vector2(0.4, 0.45) * s, Vector2(0.8, 0.95) * s)
			ci.draw_rect(r, Color(0.75, 0.1, 0.2))
			ci.draw_rect(Rect2(r.position - Vector2(0.05, 0.15) * s, Vector2(0.9, 0.22) * s), Color(0.95, 0.95, 0.95))
			ci.draw_rect(r, INK, false, lw)
		"jamon":
			ci.draw_colored_polygon(CafeArt.ellipse(c, 0.65 * s, 0.42 * s, 20), Color(0.96, 0.6, 0.65))
			ci.draw_arc(c, 0.55 * s, 0.0, TAU, 20, Color(1.0, 0.85, 0.85), lw)
		"queso":
			var p := PackedVector2Array([c + Vector2(-0.6, 0.4) * s, c + Vector2(0.6, 0.4) * s, c + Vector2(0.6, -0.4) * s])
			CafeArt.shape(ci, p, Color(1.0, 0.85, 0.3), lw)
			ci.draw_circle(c + Vector2(0.3, 0.15) * s, 0.09 * s, Color(0.9, 0.7, 0.2))
		"tomate":
			ci.draw_circle(c, 0.6 * s, Color(0.9, 0.15, 0.15))
			ci.draw_circle(c, 0.42 * s, Color(1.0, 0.4, 0.35))
			for d in [Vector2(-0.18, -0.1), Vector2(0.18, -0.1), Vector2(0, 0.18)]:
				ci.draw_circle(c + d * s, 0.07 * s, Color(1.0, 0.9, 0.5))


## The kitchen and pickup tools: "microwave", "bag", "plate", "glass",
## "spoon", "remake", "tray", "small", "big", "bell".
static func draw_tool(ci: CanvasItem, t: String, c: Vector2, s: float, label := "") -> void:
	var lw := maxf(1.5, s * 0.06)
	match t:
		"microwave":
			var r := Rect2(c - Vector2(0.85, 0.55) * s, Vector2(1.7, 1.1) * s)
			ci.draw_rect(r, Color(0.85, 0.85, 0.88))
			ci.draw_rect(Rect2(r.position + Vector2(0.12, 0.15) * s, Vector2(1.05, 0.8) * s), Color(0.2, 0.25, 0.3))
			for i in 3:
				ci.draw_circle(r.position + Vector2(1.45 * s, (0.3 + i * 0.25) * s), 0.07 * s, INK)
			ci.draw_rect(r, INK, false, lw)
		"bag":
			draw_bag(ci, c, s, label)
		"plate":
			ci.draw_colored_polygon(CafeArt.ellipse(c, 0.85 * s, 0.4 * s, 28), Color.WHITE)
			ci.draw_arc(c, 0.85 * s, 0.0, TAU, 28, INK, lw)
			ci.draw_colored_polygon(CafeArt.ellipse(c, 0.55 * s, 0.25 * s, 24), Color(0.93, 0.93, 0.95))
		"glass":
			_glass(ci, c, s * 0.9, Color(0.9, 0.96, 1.0, 0.4), lw)
		"spoon":
			_spoon(ci, c + Vector2(-0.25, 0.3) * s, s * 1.3, lw)
		"remake":
			_mug(ci, c + Vector2(0, 0.1) * s, s * 0.7, COFFEE, lw)
			ci.draw_arc(c, 0.85 * s, -2.6, 1.6, 20, Color(0.2, 0.55, 0.25), lw * 2.0)
		"tray":
			var r := Rect2(c - Vector2(0.95, 0.35) * s, Vector2(1.9, 0.7) * s)
			ci.draw_rect(r, Color(0.55, 0.36, 0.2))
			ci.draw_rect(r, INK, false, lw)
		"small", "big":
			_mug(ci, c + Vector2(0, 0.1) * s, s * (0.55 if t == "small" else 0.85), MUG, lw)
		"bell":
			var p := PackedVector2Array()
			for i in 17:
				var a := PI + PI * i / 16.0
				p.append(c + Vector2(cos(a) * 0.65 * s, sin(a) * 0.65 * s + 0.3 * s))
			CafeArt.shape(ci, p, Color(0.85, 0.7, 0.2), lw)
			ci.draw_rect(Rect2(c + Vector2(-0.8, 0.3) * s, Vector2(1.6, 0.15) * s), Color(0.4, 0.4, 0.42))
			ci.draw_circle(c + Vector2(0, -0.42) * s, 0.1 * s, Color(0.85, 0.7, 0.2))


## A paper bag with a handwritten name on it (`name`, "" for none).
static func draw_bag(ci: CanvasItem, c: Vector2, s: float, name := "") -> void:
	var lw := maxf(1.5, s * 0.05)
	var r := Rect2(c - Vector2(0.7, 0.75) * s, Vector2(1.4, 1.55) * s)
	ci.draw_rect(r, PAPER)
	for x in [0.25, 0.5, 0.75]:
		var px: float = r.position.x + r.size.x * x
		ci.draw_line(Vector2(px, r.position.y), Vector2(px - 0.05 * s, r.position.y + 0.12 * s), PAPER.darkened(0.2), lw * 0.7)
	ci.draw_rect(r, INK, false, lw)
	if name != "":
		var f := hand_font()
		var fs := int(0.5 * s)
		var w := f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		ci.draw_string(f, c + Vector2(-w / 2.0, 0.15 * s), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.1, 0.12, 0.35))


static var _hand_font: Font = null

## A handwriting font for names (the slips and the bags): one of macOS's,
## else the default.
static func hand_font() -> Font:
	if _hand_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Bradley Hand", "Marker Felt", "Noteworthy", "Chalkboard SE", "Comic Sans MS"])
		_hand_font = f
	return _hand_font


# --- Icon -----------------------------------------------------------------------------------

## A Control that draws one menu item, add-on or tool, sized to fit, with a
## highlight when hovered and an optional selected frame. Mouseover word:
## its "name_id" meta (set by `kind`).
class Icon extends Control:
	signal clicked(icon)

	var group := "item"   # "item" / "addon" / "tool"
	var kind := "":
		set(v):
			kind = v
			var nid := ""
			if group in ["item", "addon"]:
				nid = Cafe6Art.name_id(kind)
			elif kind in ["bag", "plate", "glass", "spoon", "microwave", "tray", "bell"]:
				nid = Cafe6Art.name_id(kind)
			set_meta(HoverNames.META_ID, nid)
			queue_redraw()
	var opts := {}
	var label := ""
	var selected := false:
		set(v):
			selected = v
			queue_redraw()
	var tile := true
	## Draw the art file (item: its tablet sprite; plate / bag: the framed
	## for-here / to-go icon) instead of the code drawing, when there is one.
	var use_art := false
	## Which item sprites: "tablet" or "kitchen".
	var art_set := "tablet"
	## Text under the picture (the item's name), "" for none.
	var caption := "":
		set(v):
			caption = v
			queue_redraw()
	var _hover := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func():
			_hover = true
			queue_redraw())
		mouse_exited.connect(func():
			_hover = false
			queue_redraw())

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			clicked.emit(self)

	func _art() -> Texture2D:
		if not use_art:
			return null
		if group == "item":
			return Cafe6Art.item_texture(kind, art_set)
		if group == "addon":
			return Cafe6Art.addon_texture(kind)
		if group == "tool" and label == "":
			return Cafe6Art.tool_texture(kind)
		return null

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var tex := _art()
		if tex and not tile:
			# A framed icon: its own frame is the tile; selected gets an orange ring.
			var at := Cafe6Art.fit_rect(tex, r.grow(-4))
			draw_texture_rect(tex, at, false, Color(1.0, 0.96, 0.85) if _hover else Color.WHITE)
			if selected:
				var ring := StyleBoxFlat.new()
				ring.draw_center = false
				ring.set_corner_radius_all(int(at.size.y * 0.12))
				ring.border_color = Color(0.95, 0.6, 0.15)
				ring.set_border_width_all(5)
				draw_style_box(ring, at.grow(3))
			return
		if tile:
			var bg := Color(1, 1, 1, 0.9) if not _hover else Color(1.0, 0.97, 0.8)
			var sb := StyleBoxFlat.new()
			sb.bg_color = bg
			sb.set_corner_radius_all(10)
			sb.border_color = Color(0.95, 0.6, 0.15) if selected else Color(0.3, 0.25, 0.2)
			sb.set_border_width_all(5 if selected else 2)
			draw_style_box(sb, r)
		var c := size / 2.0
		var s := minf(size.x, size.y) * 0.36
		var cap_h := 0.0
		if caption != "":
			cap_h = clampf(size.y * 0.2, 14.0, 22.0)
			c.y -= cap_h * 0.55
			s = minf(size.x, size.y - cap_h) * 0.36
		if kind == "bag" and label != "":
			s *= 1.25
		if tex:
			# A sprite in a tile: fill the tile above the caption (below the price, if any).
			var top := 24.0 if opts.has("price") else 3.0
			var bottom := size.y - (cap_h + 2.0 if caption != "" else 3.0)
			draw_texture_rect(tex, Cafe6Art.fit_rect(tex, Rect2(4, top, size.x - 8, bottom - top)), false)
		else:
			match group:
				"item":
					Cafe6Art.draw_item(self, kind, c, s, opts)
				"addon":
					Cafe6Art.draw_addon(self, kind, c, s * 0.9)
				"tool":
					Cafe6Art.draw_tool(self, kind, c, s, label)
		var f := ThemeDB.fallback_font
		if opts.has("price"):
			var txt := str(opts["price"])
			var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			draw_string(f, Vector2(size.x - w - 8, 22), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.2, 0.45, 0.2))
		if caption != "":
			var fs := int(cap_h * 0.8)
			while fs > 9 and f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x - 8:
				fs -= 1
			var w := f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(f, Vector2((size.x - w) / 2.0, size.y - 7), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, CafeArt.INK)


# --- Person ---------------------------------------------------------------------------------

## A caller or diner standing (or sitting) with its origin at the feet,
## `height` px tall. Faces: "neutral", "happy", "sad", poses of the speaker's
## NPC (Cast). A head/body NPC (Rosa, Jorge) is an NpcFigure, one drawn whole
## (Carlos) a Sprite2D; María and Lucía (and the background diners) are drawn
## stand-ins until their art exists (Cast lists them with no npc).
class Person extends Node2D:
	## Stand-ins: [shirt color, hair color, long hair].
	const STAND_IN := {
		"maria": [Color(0.85, 0.3, 0.45), Color(0.2, 0.12, 0.08), true],
		"lucia": [Color(0.3, 0.6, 0.55), Color(0.55, 0.3, 0.12), true],
		"diner_a": [Color(0.45, 0.5, 0.7), Color(0.15, 0.15, 0.15), false],
		"diner_b": [Color(0.75, 0.6, 0.3), Color(0.35, 0.2, 0.1), true],
		"diner_c": [Color(0.4, 0.65, 0.35), Color(0.6, 0.6, 0.6), false],
		"diner_d": [Color(0.6, 0.4, 0.7), Color(0.1, 0.08, 0.05), true],
	}

	var who := ""
	var height := 260.0
	var face := "neutral"
	var _body: Sprite2D
	var _figure: NpcFigure

	func _init(speaker := "", h := 260.0) -> void:
		who = speaker
		height = h

	func _ready() -> void:
		if Cast.is_head_body(who):
			_figure = NpcFigure.new()
			_figure.npc = Cast.npc_for(who)
			_figure.tappable = false  # clicks go through hit()
			add_child(_figure)  # its _ready sets canvas
			_figure.scale = Vector2.ONE * (height / _figure.canvas.y)
			_figure.position = Vector2(-_figure.canvas.x / 2.0, -_figure.canvas.y) * _figure.scale
		elif Cast.data(who) != null:
			_body = Sprite2D.new()
			add_child(_body)
		else:
			var tag := Cast.name_id(who)
			set_meta(HoverNames.META_ID, tag)
			set_meta(HoverNames.META_RECT, Rect2(-height * 0.2, -height, height * 0.4, height))
		set_face(face)

	func set_face(f: String) -> void:
		face = f
		if _figure:
			_figure.set_pose(f)
		elif _body:
			Cast.dress(_body, who, f, height)
		queue_redraw()

	## True if `global` is on the figure.
	func hit(global: Vector2) -> bool:
		var p := to_local(global)
		return Rect2(-height * 0.22, -height, height * 0.44, height).has_point(p)

	func _draw() -> void:
		if _figure or _body:
			return
		var st: Array = STAND_IN.get(who, STAND_IN["diner_a"])
		var h := height
		var shirt: Color = st[0]
		var hair: Color = st[1]
		var skin := Color(0.92, 0.75, 0.6) if who != "lucia" else Color(0.8, 0.6, 0.45)
		# legs, body, arms
		draw_rect(Rect2(-0.09 * h, -0.4 * h, 0.07 * h, 0.4 * h), Color(0.25, 0.25, 0.35))
		draw_rect(Rect2(0.02 * h, -0.4 * h, 0.07 * h, 0.4 * h), Color(0.25, 0.25, 0.35))
		var torso := PackedVector2Array([Vector2(-0.16, -0.78) * h, Vector2(0.16, -0.78) * h,
			Vector2(0.14, -0.38) * h, Vector2(-0.14, -0.38) * h])
		CafeArt.shape(self, torso, shirt, 2.0)
		# head and hair
		var hc := Vector2(0, -0.88 * h)
		if st[2]:
			draw_rect(Rect2(hc + Vector2(-0.13, -0.02) * h, Vector2(0.26, 0.2) * h), hair)
		draw_circle(hc, 0.11 * h, skin)
		draw_arc(hc, 0.11 * h, 0.0, TAU, 24, CafeArt.INK, 2.0)
		draw_arc(hc + Vector2(0, -0.01 * h), 0.115 * h, PI, TAU, 16, hair, 0.06 * h)
		# face
		draw_circle(hc + Vector2(-0.04, -0.01) * h, 0.012 * h, CafeArt.INK)
		draw_circle(hc + Vector2(0.04, -0.01) * h, 0.012 * h, CafeArt.INK)
		match face:
			"happy":
				draw_arc(hc + Vector2(0, 0.02 * h), 0.05 * h, 0.2, PI - 0.2, 10, CafeArt.INK, 2.0)
			"sad":
				draw_arc(hc + Vector2(0, 0.08 * h), 0.045 * h, PI + 0.3, TAU - 0.3, 10, CafeArt.INK, 2.0)
			_:
				draw_line(hc + Vector2(-0.035, 0.05) * h, hc + Vector2(0.035, 0.05) * h, CafeArt.INK, 2.0)
