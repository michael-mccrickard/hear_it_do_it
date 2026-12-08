class_name CafeCarts
extends CanvasLayer
## Episode 5's inventory bar in the café: three carts (tables, chairs,
## flowers). Clicking a cart opens it on the bar itself: its items in a row,
## with a close button (X) at the left that goes back to the three carts.
## Clicking an item picks it up: it rides under the cursor (`held`) until
## it's placed in the room, the same item is clicked again, or drop() (right
## click, Esc). Chairs stay in hand after each one is placed, so they can be
## set around a table one after another.
##
## The carts are placeholders drawn by CafeArt (no art yet). With captions
## on, the tiles show their L2 names on mouseover ("el carrito", "la mesa",
## "la silla", "las flores").

signal held_changed

const CARTS := ["tables", "chairs", "flowers"]
const ITEM_KIND := {"tables": "table", "chairs": "chairs", "flowers": "flowers"}
const ITEM_NAME := {"table": "name_table", "chairs": "name_chair", "flowers": "name_flowers"}

var cart_size := Vector2(200, 84)
var tile_size := Vector2(112, 84)
var tile_color := Color(0.93, 0.87, 0.76)
var tile_hover_color := Color(1.0, 0.95, 0.85)
var tile_held_color := Color(1.0, 0.88, 0.45)
## How big the held item is drawn under the cursor.
var held_scale := 0.62

## What's left on the carts: table colors and flower colors (chairs never
## run out).
var tables_left: Array = []
var flowers_left: Array = []
## The cart that's open ("" = the three carts).
var open := ""
## The item in hand: {"kind": "table" | "chairs" | "flowers", "color": …}, or {}.
var held := {}

var _row: HBoxContainer
var _buttons := {}  # cart -> its tile
var _tiles := {}    # item key ("table:red", "chairs", "flowers:white") -> its tile
var _ghost: Node2D


func _ready() -> void:
	layer = 7  # over the bar (4); under the captions and the dialog buttons (8)
	_row = HBoxContainer.new()
	_row.position = Vector2(0, Episode.BAR_TOP)
	_row.size = Vector2(1280, Episode.BAR_HEIGHT)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 14)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_ghost = Node2D.new()
	_ghost.visible = false
	_ghost.draw.connect(func(): CafeArt.draw_item(_ghost, held, Vector2(0, 30), held_scale))
	add_child(_ghost)
	_rebuild()


func _process(_delta: float) -> void:
	if _ghost.visible:
		_ghost.position = get_viewport().get_mouse_position()


## The carts' stock (after a placement, a fresh start or a return to the café).
func set_stock(tables: Array, flowers: Array) -> void:
	tables_left = tables.duplicate()
	flowers_left = flowers.duplicate()
	if held.get("kind", "") == "table" and not held["color"] in tables_left:
		drop()
	if held.get("kind", "") == "flowers" and not held["color"] in flowers_left:
		drop()
	_rebuild()


func open_cart(cart: String) -> void:
	open = cart
	_rebuild()


func close_cart() -> void:
	open = ""
	_rebuild()


## Puts the held item back (nothing in hand).
func drop() -> void:
	if held.is_empty():
		return
	held = {}
	_ghost.visible = false
	_refresh_tiles()
	held_changed.emit()


## A placed item leaves its cart (tables and flowers; chairs stay in hand).
func take(item: Dictionary) -> void:
	match item.get("kind", ""):
		"table":
			tables_left.erase(item["color"])
			drop()
		"flowers":
			flowers_left.erase(item["color"])
			drop()
	_rebuild()


## The tile to pulse for the help ladder: an open cart's item, or the cart
## it's on.
func tile_for(item: Dictionary) -> Control:
	var key := _key(item)
	if _tiles.has(key):
		return _tiles[key]
	for cart in CARTS:
		if ITEM_KIND[cart] == item.get("kind", ""):
			return _buttons.get(cart)
	return null


func _key(item: Dictionary) -> String:
	if item.get("kind", "") == "chairs":
		return "chairs"
	return "%s:%s" % [item.get("kind", ""), item.get("color", "")]


func _pick(item: Dictionary) -> void:
	if _key(item) == _key(held):
		drop()
		return
	held = item.duplicate()
	_ghost.visible = true
	_ghost.position = get_viewport().get_mouse_position()
	_ghost.queue_redraw()
	_refresh_tiles()
	held_changed.emit()


func _rebuild() -> void:
	if _row == null:
		return
	for c in _row.get_children():
		c.queue_free()
	_buttons.clear()
	_tiles.clear()
	if open == "":
		for cart in CARTS:
			var drawer := func(ci: Control): CafeArt.draw_cart(ci, Rect2(Vector2.ZERO, ci.size).grow(-6), cart)
			var b := _make_tile(cart_size, drawer, open_cart.bind(cart))
			b.set_meta(HoverNames.META_ID, "name_cart")
			_buttons[cart] = b
			_row.add_child(b)
		return
	_row.add_child(_make_tile(Vector2(64, tile_size.y), _draw_close, close_cart, true))
	var items: Array = []
	match open:
		"tables":
			for c in CafePhrases.TABLE_COLORS:
				if c in tables_left:
					items.append({"kind": "table", "color": c})
		"chairs":
			items.append({"kind": "chairs"})
		"flowers":
			for c in CafePhrases.FLOWER_COLORS:
				if c in flowers_left:
					items.append({"kind": "flowers", "color": c})
	for item in items:
		var s: float = 0.6 if item["kind"] == "table" else 0.75
		var drawer := func(ci: Control): CafeArt.draw_item(ci, item, Vector2(ci.size.x / 2.0, ci.size.y - 14), s)
		var t := _make_tile(tile_size, drawer, _pick.bind(item))
		t.set_meta("item_key", _key(item))
		t.set_meta(HoverNames.META_ID, ITEM_NAME[item["kind"]])
		_tiles[_key(item)] = t
		_row.add_child(t)


func _draw_close(ci: Control) -> void:
	var c := ci.size / 2.0
	for d in [Vector2(1, 1), Vector2(1, -1)]:
		ci.draw_line(c - d * 14, c + d * 14, CafeArt.INK, 5.0, true)


func _refresh_tiles() -> void:
	for t in _tiles.values():
		t.queue_redraw()


## A clickable tile on the bar: a rounded card, with `drawer` drawing what's
## on it. Tiles pulse about their middle (Fx).
func _make_tile(size: Vector2, drawer: Callable, on_click: Callable, plain := false) -> Control:
	var t := Control.new()
	t.custom_minimum_size = size
	t.size = size
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.pivot_offset = size / 2.0
	t.mouse_filter = Control.MOUSE_FILTER_STOP
	t.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	t.set_meta("hover", false)
	t.draw.connect(func():
		var sb := StyleBoxFlat.new()
		var is_held: bool = t.has_meta("item_key") and t.get_meta("item_key") == _key(held)
		sb.bg_color = tile_held_color if is_held else (tile_hover_color if t.get_meta("hover") else tile_color)
		if plain:
			sb.bg_color = sb.bg_color.darkened(0.12)
		sb.set_corner_radius_all(12)
		sb.border_color = CafeArt.INK
		sb.set_border_width_all(2)
		t.draw_style_box(sb, Rect2(Vector2.ZERO, t.size))
		drawer.call(t))
	t.mouse_entered.connect(func():
		t.set_meta("hover", true)
		t.queue_redraw())
	t.mouse_exited.connect(func():
		t.set_meta("hover", false)
		t.queue_redraw())
	t.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			t.accept_event()
			on_click.call())
	return t
