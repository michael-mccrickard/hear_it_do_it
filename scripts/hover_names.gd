class_name HoverNames
extends CanvasLayer
## Mouseover popups, only while captions are on (Episode.captions.on): they
## help, so they're part of the CC crutch, never on by default.
##   - NPCs: the name (ids starting "person_"; proper names aren't translated).
##   - Things you can see or carry: the word in L2 only (the picture already
##     says what it is). WITH_L1 ids (a gloss, like the cherry bag's weight)
##     add the L1 line.
##   - Buildings: L2 and L1 (WITH_L1).
##   - Text already on screen (notes, the order board, labels, text in art,
##     the Sí / No buttons): the L1 translation only. Such a node has a
##     "translate" meta: a Callable returning the L1 text now (so it follows
##     text that changes). "" from it means no popup. It may instead return
##     [top line, L1 line]: the order cards' name, then their country.
##
## A node's name comes from its texture: an NPC's sprite by its folder in
## art/npc/ (Cast), anything else by its file name (BY_STEM, then
## BY_PREFIX), so sprites need no setup. Override with the "name_id" meta
## (a UiText id; "" for no name). Something drawn in code (no texture) gets
## the "name_id" meta, and a Node2D also a "name_rect" meta: its hover area
## as a Rect2 in its own coordinates (a Control uses its own rect).
##
## Under the mouse, the topmost thing that's drawn there wins (canvas layer,
## then z, then draw order: tree order, except that under a y-sorted node
## (the café's furniture) the lower thing on the screen is in front, as
## Godot draws it). An opaque sprite with no name (a counter, a
## background) hides what's behind it, so the counter in front of Jorge
## covers his name. Nothing shows over the captions, the dialog buttons, the
## opening card or the dashboard (GUI in canvas layers >= 8).
##
## A node with the "popup_always" meta (true), also in the "popup_always"
## group, gets its popup even with captions off: the Episode 6 kitchen's tray items, whose popup is their full
## description, so the player can check what they built.
##
## Names are deliberately bare nouns ("la camisa", not "la camisa roja
## mediana"): the attributes are what the player is listening for.

const META_ID := "name_id"
const META_RECT := "name_rect"
const META_TRANSLATE := "translate"
const META_ALWAYS := "popup_always"

## Names shown with their L1 translation too.
const WITH_L1 := [
	"name_produce_stand", "name_bakery", "name_beverage_store", "name_clothing_store",
	"name_park", "name_post_office", "name_cafe", "name_clinic", "name_cherry_bag",
]

## Texture file stems (lower case), exact.
const BY_STEM := {
	"produce_es": "name_produce_stand", "produce_en": "name_produce_stand",
	"bakery_es": "name_bakery", "bakery_en": "name_bakery",
	"beverages_es": "name_beverage_store", "beverages_en": "name_beverage_store",
	"clothing_es": "name_clothing_store", "clothing_en": "name_clothing_store",
	"park_es": "name_park", "park_en": "name_park",
	"post_office_es": "name_post_office", "post_office_en": "name_post_office",
	"cafe_es": "name_cafe", "cafe_en": "name_cafe",
	"clinic_es": "name_clinic", "clinic_en": "name_clinic",
	"bananaaccept_prop": "name_banana", "bananagive_prop": "name_banana",
	"redapple_prop": "name_apple", "greenapple_prop": "name_apple",
	"orange_prop": "name_orange",
	"fruit_sprites_0000_cherry": "name_cherry", "cherry_single": "name_cherry",
	"cake_topping_cherry": "name_cherry",
	"fruit_sprites_0001_redpear": "name_pear", "fruit_sprites_0003_greenpear": "name_pear",
	"pear_slice": "name_pear",
	"fruit_sprites_0002_lemon": "name_lemon", "lemon_slice": "name_lemon",
	"cake_topping_lemon_slice": "name_lemon",
	"fruit_sprites_0004_strawberry": "name_strawberry",
	"fruit_sprites_0005_greengrapes": "name_grapes",
	"cherry_bag": "name_cherry_bag",
	"strawberry_box": "name_strawberry_box",
	"crate_open": "name_crate", "crate_back": "name_crate",
	"cake_plate": "name_plate",
	"park_table": "name_table",
	"money": "name_money",
	"shopping_list": "name_list",
	"sketch_cake": "name_cake", "sketch_dress": "name_dress", "sketch_wine_bottle": "name_wine",
	"wine_red": "name_wine", "wine_white": "name_wine",
	"shirt": "name_shirt",
	"leash": "name_leash",
}

## Texture file-stem prefixes (lower case), checked in order.
const BY_PREFIX := [
	["cake_store_mess", ""],
	["cake_", "name_cake"],
	["dog_", "name_dog"],
	["dress_", "name_dress"],
	["pepper_", "name_pepper"],
	["medal_", "name_medal"],
]

var cursor_offset := Vector2(16, 22)
var font_size := 22
var l1_font_size := 18
var pad := Vector2(10, 5)
var line_gap := 2.0
var bg := Color(1.0, 1.0, 1.0, 0.82)
var l1_tint := Color(0.82, 0.9, 1.0, 0.82)
var ink := Color(0.15, 0.12, 0.1)
var l1_ink := Color(0.12, 0.22, 0.45)
## How often to look again while the mouse is still (things move under it).
var idle_check_s := 0.15
## Widest a popup gets before its text wraps (a note's translation).
var max_width := 440.0
## A popup up this long is logged as a "hover" (Director: playtest log).
var log_after_s := 0.5

## A popup that stayed up log_after_s: event "hover", what it was ("name_apple",
## or "translate:<the L1 text>").
signal logged(event: String, what: String)

var _panel: Panel
var _l2: Label
var _l1: Label
var _l1_bg: Panel
var _last_mouse := Vector2(-1, -1)
var _since := 0.0
var _shown_key := ""
var _shown_for := 0.0
var _logged := false

# Hit-test state for one pass.
var _mouse := Vector2.ZERO
var _best: CanvasItem
var _best_key := []
var _order := 0


func _ready() -> void:
	layer = 12  # over everything, the dashboard (11) included
	_panel = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(6)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel)
	_l1_bg = Panel.new()
	var sb1 := StyleBoxFlat.new()
	sb1.bg_color = l1_tint
	sb1.corner_radius_bottom_left = 6
	sb1.corner_radius_bottom_right = 6
	_l1_bg.add_theme_stylebox_override("panel", sb1)
	_l1_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_l1_bg)
	_l2 = _make_label(font_size, ink)
	_l1 = _make_label(l1_font_size, l1_ink)


func _make_label(fs: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(l)
	return l


func _process(delta: float) -> void:
	# With captions off, only "popup_always" nodes get a popup.
	var only_always := not Episode.popups_on()
	if only_always and not get_tree().has_group(META_ALWAYS):
		_hide()  # nothing on screen that always pops up
		return
	if _panel.visible:
		_shown_for += delta
		if not _logged and _shown_for >= log_after_s:
			_logged = true
			logged.emit("hover", _log_what)
	var m := get_viewport().get_mouse_position()
	_since += delta
	if m == _last_mouse and _since < idle_check_s:
		return
	_last_mouse = m
	_since = 0.0
	var lines := _lines_under(m, only_always)
	if lines.is_empty():
		_hide()
		return
	var key := "%s|%s" % lines
	if key != _shown_key or not _panel.visible:
		_shown_key = key
		_shown_for = 0.0
		_logged = false
		_render(lines[0], lines[1])
	_place(m)


var _log_what := ""


## Takes the popup away (the game is being paused, which stops _process).
func clear() -> void:
	_hide()


func _hide() -> void:
	_panel.visible = false
	_shown_key = ""


## The topmost thing drawn at screen point m (named or an opaque sprite), or
## null. Also for clicks on NPCs (Episode._npc_click), whatever the CC.
func topmost_at(m: Vector2) -> CanvasItem:
	_mouse = m
	_best = null
	_best_key = []
	_order = 0
	_walk(get_tree().root, 0, 0, 1.0, -INF)
	return _best


## [L2 line, L1 line] for the topmost thing under screen point m, either
## line "" for none; [] for no popup.
func _lines_under(m: Vector2, only_always := false) -> Array:
	_mouse = m
	_best = null
	_best_key = []
	_order = 0
	_walk(get_tree().root, 0, 0, 1.0, -INF)
	# GUI in a high layer (the captions, the opening card, the dashboard)
	# covers anything under it that isn't in its own layer.
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered:
		var up: Node = hovered
		while up and not up is CanvasLayer:
			up = up.get_parent()
		if up and (up as CanvasLayer).layer >= 8:
			if _best == null or _best_key[0] < (up as CanvasLayer).layer:
				return []
	if _best == null:
		return []
	if only_always and not _best.get_meta(META_ALWAYS, false):
		return []
	if _best.has_meta(META_TRANSLATE):
		var r: Variant = (_best.get_meta(META_TRANSLATE) as Callable).call()
		if r is Array:  # [a line as it is (a name), the L1 line]
			_log_what = "translate:" + " / ".join(PackedStringArray(r))
			return [str(r[0]), str(r[1])]
		var t := str(r)
		if t == "":
			return []
		_log_what = "translate:" + t
		return ["", t]
	var id := name_of(_best)
	if id == "":
		return []
	_log_what = id
	var l1 := ""
	if id in WITH_L1:
		l1 = UiText.t(id, Episode.l1())
	return [UiText.t(id, Episode.language), l1]


## `ys`: the y that n is drawn by inside a y-sort (-INF outside one). A child
## of a y-sorted node sorts by its own global y; its children go with it
## unless it's y-sorted too, then they join the same sort by their own y.
func _walk(n: Node, cl_layer: int, z: int, alpha: float, ys: float) -> void:
	if n == self:
		return
	if n is CanvasLayer:
		if not n.visible:
			return
		cl_layer = n.layer
		z = 0
		ys = -INF
	elif n is CanvasItem:
		if not n.visible:
			return
		alpha *= n.modulate.a
		if alpha < 0.05:
			return
		z = (z if n.z_as_relative else 0) + n.z_index
		var up := n.get_parent()
		if up is CanvasItem and (up as CanvasItem).y_sort_enabled and n is Node2D:
			ys = (n as Node2D).global_position.y
		_order += 1
		if alpha * n.self_modulate.a >= 0.05 and _hit(n):
			var key := [cl_layer, z, ys, _order]
			if _best == null or _key_greater(key, _best_key):
				_best = n
				_best_key = key
	for c in n.get_children():
		_walk(c, cl_layer, z, alpha, ys)


func _key_greater(a: Array, b: Array) -> bool:
	for i in a.size():
		if a[i] != b[i]:
			return a[i] > b[i]
	return false


## Is the mouse on n? Only sprites (named or not: they cover what's behind)
## and named Controls / code-drawn nodes count.
func _hit(n: CanvasItem) -> bool:
	var named := n.has_meta(META_ID) or n.has_meta(META_TRANSLATE)
	if not (n is Sprite2D or named or n is TextureRect or n is TextureButton):
		return false
	var p: Vector2 = n.get_global_transform_with_canvas().affine_inverse() * _mouse
	if n.has_meta(META_RECT):
		return (n.get_meta(META_RECT) as Rect2).has_point(p)
	if n is Sprite2D:
		var s := n as Sprite2D
		return s.texture != null and s.get_rect().has_point(p) and s.is_pixel_opaque(p)
	if n is Control:
		var c := n as Control
		if not Rect2(Vector2.ZERO, c.size).has_point(p):
			return false
		if not named and name_of(n) == "":
			return false  # an unnamed picture in the GUI doesn't cover anything
		if c is TextureButton and (c as TextureButton).texture_click_mask:
			var mask: BitMap = (c as TextureButton).texture_click_mask
			var ms := Vector2(mask.get_size())
			var q := Vector2i((p / c.size * ms).floor())
			q = q.clamp(Vector2i.ZERO, Vector2i(ms) - Vector2i.ONE)
			return mask.get_bitv(q)
		return true
	return false


## n's name id: its "name_id" meta, else from its texture's file name.
static func name_of(n: Node) -> String:
	if n.has_meta(META_ID):
		return n.get_meta(META_ID)
	var tex: Texture2D = null
	if n is Sprite2D:
		tex = n.texture
	elif n is TextureRect:
		tex = n.texture
	elif n is TextureButton:
		tex = n.texture_normal
	if tex == null or tex.resource_path == "":
		return ""
	return name_for_texture(tex.resource_path)


static func name_for_texture(path: String) -> String:
	# An NPC's sprite: the character its folder plays (Cast).
	if path.begins_with(NPC_Data.ART_DIR):
		return Cast.name_id_for_npc(path.trim_prefix(NPC_Data.ART_DIR).get_slice("/", 0))
	var stem := path.get_file().get_basename().to_lower()
	if BY_STEM.has(stem):
		return BY_STEM[stem]
	for pr in BY_PREFIX:
		if stem.begins_with(pr[0]):
			return pr[1]
	return ""


## Sizes the popup by measuring its text (not from the Labels' sizes). Either
## line may be "": an L1-only popup is all blue.
func _render(l2_text: String, l1_text: String) -> void:
	var y := pad.y
	var w := 0.0
	var sz2 := _measure(_l2, l2_text, font_size)
	var sz1 := _measure(_l1, l1_text, l1_font_size)
	w = maxf(sz2.x, sz1.x)
	_l2.visible = l2_text != ""
	_l1.visible = l1_text != ""
	_l1_bg.visible = l1_text != "" and l2_text != ""  # L1 only: the panel itself is blue
	var sb := _panel.get_theme_stylebox("panel") as StyleBoxFlat
	sb.bg_color = bg if l2_text != "" else l1_tint
	if l2_text != "":
		_l2.text = l2_text
		_l2.position = Vector2(pad.x, y)
		_l2.size = Vector2(w, sz2.y)
		y += sz2.y + pad.y
	if l1_text != "":
		var top := y - pad.y + line_gap if l2_text != "" else 0.0
		_l1.text = l1_text
		_l1.position = Vector2(pad.x, top + pad.y)
		_l1.size = Vector2(w, sz1.y)
		# The blue band: under the L2 line, or the whole popup.
		_l1_bg.position = Vector2(0, top)
		_l1_bg.size = Vector2(w + pad.x * 2.0, sz1.y + pad.y * 2.0)
		y = top + sz1.y + pad.y * 2.0
	_panel.size = Vector2(w + pad.x * 2.0, y)
	_panel.visible = true


## The size a label needs for text, wrapping past max_width.
func _measure(l: Label, text: String, fs: int) -> Vector2:
	if text == "":
		return Vector2.ZERO
	var f: Font = l.get_theme_font("font")
	var inner := max_width - pad.x * 2.0
	var sz := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	if sz.x > inner:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sz = f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, inner, fs, -1,
				TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND)
		sz.x = inner
	else:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return Vector2(ceilf(sz.x) + 2.0, ceilf(sz.y))


func _place(m: Vector2) -> void:
	var p := m + cursor_offset
	var vs := get_viewport().get_visible_rect().size
	if p.x + _panel.size.x > vs.x - 4.0:
		p.x = m.x - cursor_offset.x - _panel.size.x
	if p.y + _panel.size.y > vs.y - 4.0:
		p.y = m.y - cursor_offset.y - _panel.size.y
	_panel.position = p
