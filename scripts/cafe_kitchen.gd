class_name CafeKitchen
extends CanvasLayer
## Episode 6, phase 2: the kitchen shift (CafeShift adds it).
##
## Gabriel calls six walk-in orders (Episode6Story.kitchen), each 2–4
## different items, drinks first: "Un té grande con limón, una tostada y un
## sándwich sin tomate." The player builds it on the serving tray:
##   - click a fixed food on the shelf (medialuna, sopa, ensalada, pastel): it
##     goes straight on the tray
##   - click a drink or a composite item (Cafe6Phrases.COMPOSITE): the
##     configuration overlay (CafeConfig) opens. A drink needs its size, picked
##     there on the size tiles (pequeño left, grande right; OK stays dimmed
##     until one is picked); a composite item's parts are checked or unchecked
##     round it. OK puts the item on the tray as built; cancel puts nothing.
##   - click an item on the tray to take it off (it outlines on mouseover)
##   - the bell sends it: Gabriel corrects the first thing wrong ("No, el té
##     grande.", "No, el té con limón.", "No, el sándwich caliente."; a missing,
##     extra or wrong item gets "Uy, no." and the order again), or
##     "¡Perfecto!" and the tray flies off to the right, into the dining room.
## The tray holds up to MAX_ITEMS, side by side, centered. Mouseover on a tray
## item shows its full description ("Un té grande con limón."), even with
## captions off.
##
## Help ladder: level 1 the order again, level 2 the first thing still
## wrong pulses (the item on the shelf, or the tray item to take off), level
## 3 it keeps pulsing.

## The kitchen: fridge and sink on the left, tiled wall behind the counter work.
const BACKGROUND_ART := "res://art/Buildings/cafe_kitchen_background.jpeg"
const TRAY_ART := "res://art/props/cafe_kitchen_tray.png"
## The most items on the tray (and in an order).
const MAX_ITEMS := 4

## The background art fills the screen (1280 x 720); its floor (the fridge's
## feet) is at the top of the inventory bar. Moves it up or down if needed.
@export var background_offset_y := 0.0
## Gabriel's feet (bottom center, screen px): on the floor, the bar's top edge.
@export var gabe_position := Vector2(170, 620)
@export var gabe_height := 300.0
@export var line_gap_s := 0.25
## The serving tray (cafe_kitchen_tray.png): its center and width (screen px).
@export var tray_center := Vector2(715, 528)
@export var tray_width := 580.0
## The items on the tray: their row's center line (y), each one's slot width
## (MAX_ITEMS slots fill the tray), their height at most, and a drink's
## height by size.
@export var items_y := 522.0
@export var slot_width := 128.0
@export var item_height := 104.0
@export var size_height := {"small": 0.8, "big": 1.12}
## The bell (cafe_kitchen_bell.png): its box (top left, size).
@export var bell_position := Vector2(1045, 455)
@export var bell_size := Vector2(150, 140)
## A right order: the tray flies off to the right in this long (s).
@export var fly_time_s := 0.7

var e6: Episode6Story

var _root: Control
var _gabe: Sprite2D
var _shelf := {}    # item -> Icon
var _items: Array = []  # the _Spots on the tray, left to right
var _bell: Cafe6Art.Icon
var _busy := true
## True while an order is on (from when Gabriel starts saying it until the
## bell is right): the counter takes clicks even while he's talking. Those
## clicks are silent; the bell, which makes him speak, waits for his line to end.
var _awaiting := false
var _ring_pending := false
var _help := HelpLadder.new()
var _pulsing: Array = []
var _config: CafeConfig  # the configuration overlay, while it's open
var _config_item := ""
var _tray: TextureRect

signal _rang


func _ready() -> void:
	layer = 3
	e6 = Episode.story() as Episode6Story
	_help.window_s = e6.response_window_s
	_build()


## The phase, from Gabriel's hello to his thanks. False if cut off.
func run() -> bool:
	if e6.kitchen_index == 0:
		if not await _say(e6.HELLO_LINE):
			return false
		await _wait(line_gap_s)
		if not await _say(e6.G_HELP):
			return false
	while e6.phase == "kitchen" and is_inside_tree():
		if not await _order(e6.current_kitchen()):
			return false
		e6.next_kitchen()
		await _wait(0.5)
	if not is_inside_tree():
		return false
	if not Episode6Story.PHONE_ORDERS:
		# His thanks, then the dining room (Episode6Story.DINING) or the end.
		return await _say(e6.THANKS_LINE)
	if not await _say(e6.G_DONE):
		return false
	e6.phase = "service"
	return true


func _order(k: Dictionary) -> bool:
	_clear_build()
	_help.reset()
	await _wait(0.3)
	if e6.kitchen_index == 0:
		# "Prepara esto." before the first order (not when it's said again).
		if not await _say(e6.G_MAKE):
			return false
		await _wait(line_gap_s)
	_awaiting = true
	if not await _say_order(k):
		return false
	_busy = false
	_arm_help()
	while is_inside_tree():
		var ok: bool = await _rang
		if ok:
			break
	_awaiting = false
	return is_inside_tree()


## A click on Gabriel while an order is waiting: he says it again.
func _on_root_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	if _busy or not _awaiting or not _gabe.visible:
		return
	var local := _gabe.to_local(ev.global_position)
	if not (_gabe.get_rect().has_point(local) and _gabe.is_pixel_opaque(local)):
		return
	_help.cancel()
	if not await _say_order(e6.current_kitchen()):
		return
	_busy = false
	_arm_help()


func _say_order(k: Dictionary) -> bool:
	_busy = true
	_set_face("happy")
	Fx.hop(_gabe, 12.0)
	var ok := await e6.play_joined(Episode6Story.kitchen_pieces(k), e6.GABE)
	if is_inside_tree():
		_set_face("neutral")
	return ok


func _say(line: String, face := "happy") -> bool:
	_set_face(face)
	var ok := await Episode.play_line(line, e6.GABE)
	if is_inside_tree():
		_set_face("neutral")
	return ok


# --- grading ----------------------------------------------------------------------------------

## The bell: the first thing wrong, in the order's order, as [kind, item,
## …]: ["item"] (one missing, extra or twice), ["size", item, size wanted],
## ["con" / "sin", item, add-on], ["hot", item], or [] if it's right.
func _check(k: Dictionary) -> Array:
	var want := {}
	for l in k["lines"]:
		want[l["item"]] = l
	var have := {}
	for s in _items:
		if have.has(s.item) or not want.has(s.item):
			return ["item"]
		have[s.item] = s
	if have.size() != want.size():
		return ["item"]
	for l in k["lines"]:
		var wrong := _line_wrong(have[l["item"]], l)
		if not wrong.is_empty():
			return wrong
	return []


## What's wrong with one tray item against its order line ([] if nothing).
func _line_wrong(s: _Spot, l: Dictionary) -> Array:
	var id: String = l["item"]
	if l["size"] != "" and s.cup_size != l["size"]:
		return ["size", id, l["size"]]
	for a in l["con"]:
		if not a in s.adds:
			return ["con", id, a]
	for a in l["sin"]:
		if not a in s.removed:
			return ["sin", id, a]
	for a in s.adds:
		if not a in l["con"]:
			return ["sin", id, a]  # added and not asked for: "… sin …"
	for a in s.removed:
		if not a in l["sin"]:
			return ["con", id, a]  # taken off and not asked for: "… con …"
	if l["hot"] and not s.hot:
		return ["hot", id]
	if s.hot and not l["hot"]:
		return ["item"]
	return []


func _ring() -> void:
	if not _awaiting or _ring_pending or _config:
		return
	Cafe6Art.pulse(_bell, 0.15)
	if _busy:
		# Rung while Gabriel is talking: he answers when he's done.
		_ring_pending = true
		while _busy and _awaiting and is_inside_tree():
			await get_tree().process_frame
		_ring_pending = false
		if not _awaiting or not is_inside_tree():
			return
	_help.cancel()
	_busy = true
	var k := e6.current_kitchen()
	var wrong := _check(k)
	await _wait(0.3)
	if wrong.is_empty():
		_awaiting = false  # done: the counter stops taking clicks
		_clear_hints()
		if not await _say(e6.PERFECT_LINE):
			return
		await _slide_away()
		_rang.emit(true)
		return
	Fx.shake(_gabe, 0.04, 3, 0.09)
	var ok := true
	match wrong[0]:
		"size":
			ok = await e6.play_joined(Episode6Story.correction_pieces(wrong[1], "size", wrong[2]), e6.GABE)
		"con", "sin":
			ok = await e6.play_joined(Episode6Story.correction_pieces(wrong[1], wrong[0], wrong[2]), e6.GABE)
		"hot":
			ok = await e6.play_joined(Episode6Story.correction_pieces(wrong[1], "hot"), e6.GABE)
		_:
			ok = await _say(e6.WRONG_LINE, "neutral")
			if ok:
				await _wait(0.2)
				ok = await _say_order(k)
	if not ok:
		return
	var level := _help.raise()
	_show_help(level)
	_busy = false
	_arm_help()
	_rang.emit(false)


# --- the player's clicks -------------------------------------------------------------------

func _pick_item(id: String) -> void:
	if not _awaiting or _config:
		return
	_help.cancel()
	if id in Cafe6Phrases.DRINKS or Cafe6Phrases.COMPOSITE.has(id):
		_open_config(id)
		return
	_put(id, "", [], [], false)
	_rearm()


## An item onto the tray, as built (unless the tray is full).
func _put(id: String, size: String, adds: Array, removed: Array, hot: bool) -> void:
	if _items.size() >= MAX_ITEMS:
		Cafe6Art.pulse(_tray, 0.05)
		return
	var s := _Spot.new()
	s.item = id
	s.cup_size = size
	s.adds = adds
	s.removed = removed
	s.hot = hot
	s.size = Vector2(slot_width, 180)
	s.item_h = item_height * float(size_height.get(size, 1.0))
	# Mouseover: the item's full description, in this scene even with
	# captions off (HoverNames.META_ALWAYS).
	s.set_meta(HoverNames.META_TRANSLATE, func(): return _describe(s))
	s.set_meta(HoverNames.META_ALWAYS, true)
	s.add_to_group(HoverNames.META_ALWAYS)
	s.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_take_off(s))
	_root.add_child(s)
	_items.append(s)
	_layout()


## A click on a tray item takes it off.
func _take_off(s: _Spot) -> void:
	if not _awaiting or _config:
		return
	_help.cancel()
	_items.erase(s)
	s.queue_free()
	_clear_hints()
	_layout()
	_rearm()


## The tray's items side by side, centered on the tray, a slot each.
func _layout() -> void:
	var n := _items.size()
	var x0 := tray_center.x - n * slot_width / 2.0
	for i in n:
		var s: _Spot = _items[i]
		s.position = Vector2(x0 + i * slot_width, items_y - s.size.y / 2.0)


# --- the configuration overlay ---------------------------------------------------------------

func _open_config(id: String) -> void:
	if _config:
		return
	_help.cancel()
	_clear_hints()
	_config_item = id
	_config = CafeConfig.new()
	_config.item = id
	_config.confirmed.connect(_on_config_ok)
	_config.cancelled.connect(func():
		_close_config()
		_rearm())
	add_child(_config)


func _close_config() -> void:
	if _config:
		_config.queue_free()
		_config = null


## OK: the item goes on the tray as built: its size, additions (parts checked
## that aren't in the default), removals (default parts unchecked), heated.
func _on_config_ok(selection: Array) -> void:
	var size := _config.chosen_size
	_close_config()
	if not _awaiting:
		return
	var c: Dictionary = Cafe6Phrases.COMPOSITE.get(_config_item, {"base": [_config_item], "options": []})
	var adds: Array = []
	var removed: Array = []
	var hot := false
	for o in c["options"]:
		var on: bool = o in selection
		if o == "hot":
			hot = on
		elif on and not o in c["base"]:
			adds.append(o)
		elif not on and o in c["base"]:
			removed.append(o)
	_put(_config_item, size, adds, removed, hot)
	_rearm()


## After a silent click: the help ladder starts again, unless Gabriel is
## talking (his line arms it when it ends).
func _rearm() -> void:
	if not _busy:
		_arm_help()


# --- help -------------------------------------------------------------------------------------

func _arm_help() -> void:
	_help.arm(self, func(): return _awaiting and not _busy and _config == null, _help_cue)


func _help_cue(level: int) -> void:
	if not _awaiting or _busy:
		return
	_show_help(level)
	if not await _say_order(e6.current_kitchen()):
		return
	_busy = false
	_arm_help()


## The first thing to fix: a tray item that isn't in the order, or is built
## wrong (to take off), else the first order item not on the tray (on the
## shelf), else the bell.
func _hint_target() -> Control:
	var k := e6.current_kitchen()
	var want := {}
	for l in k["lines"]:
		want[l["item"]] = l
	var seen := {}
	for s in _items:
		if not want.has(s.item) or seen.has(s.item) or not _line_wrong(s, want[s.item]).is_empty():
			return s
		seen[s.item] = true
	for l in k["lines"]:
		if not seen.has(l["item"]):
			return _shelf[l["item"]]
	return _bell


func _show_help(level: int) -> void:
	_clear_hints()
	if level < 2:
		return
	var target := _hint_target()
	if level >= 3:
		Cafe6Art.pulse(target, 0.1, true)
		_pulsing.append(target)
	else:
		Cafe6Art.pulse(target, 0.15)


func _clear_hints() -> void:
	for p in _pulsing:
		if is_instance_valid(p):
			Fx.pulse_stop(p)
	_pulsing.clear()


# --- building it ---------------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.size = Vector2(1280, Episode.BAR_TOP)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_root_input)
	add_child(_root)
	var wall := TextureRect.new()
	wall.texture = load(BACKGROUND_ART)
	wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wall.stretch_mode = TextureRect.STRETCH_SCALE
	wall.position = Vector2(0, background_offset_y)
	wall.size = Vector2(1280, 1280.0 * wall.texture.get_height() / wall.texture.get_width())
	wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wall.set_meta(HoverNames.META_ID, "")
	_root.add_child(wall)
	var gn := Node2D.new()
	add_child(gn)
	_gabe = Sprite2D.new()
	_gabe.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_gabe.position = gabe_position
	gn.add_child(_gabe)
	_set_face("neutral")
	# The shelf: the menu, 6 x 2.
	var shelf := GridContainer.new()
	shelf.columns = 6
	shelf.position = Vector2(425, 14)
	shelf.add_theme_constant_override("h_separation", 8)
	shelf.add_theme_constant_override("v_separation", 8)
	_root.add_child(shelf)
	for id in Cafe6Phrases.ITEMS:
		var ic := _icon("item", id, Vector2(124, 100))
		ic.opts = {"cold": true}
		ic.caption = Cafe6Phrases.label(Episode.language, id)
		ic.clicked.connect(func(i): _pick_item(i.kind))
		shelf.add_child(ic)
		_shelf[id] = ic
	# The tray (the items go on it as they're built), and the bell.
	var tray := TextureRect.new()
	tray.texture = load(TRAY_ART)
	tray.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tray.stretch_mode = TextureRect.STRETCH_SCALE
	tray.size = Vector2(tray_width, tray_width * tray.texture.get_height() / tray.texture.get_width())
	tray.position = tray_center - tray.size / 2.0
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray.set_meta(HoverNames.META_ID, "name_e6_tray")
	_root.add_child(tray)
	_tray = tray
	_bell = _icon("tool", "bell", bell_size)
	_bell.tile = false  # the bell art alone, no tile
	_bell.position = bell_position
	_bell.clicked.connect(func(_i): _ring())
	_root.add_child(_bell)


## A tray item's full description in L2, as Gabriel would order it alone
## ("Un té grande con limón, sin azúcar."), for its mouseover popup.
func _describe(s: _Spot) -> Variant:
	var line := {"item": s.item, "size": s.cup_size, "con": s.adds, "sin": s.removed, "hot": s.hot}
	var words: Array = []
	for p in Episode6Story.kitchen_pieces({"lines": [line]}):
		words.append(Phrases.text(Episode.language, p))
	return [" ".join(PackedStringArray(words)), ""]


func _icon(group: String, kind: String, sz: Vector2) -> Cafe6Art.Icon:
	var ic := Cafe6Art.Icon.new()
	ic.group = group
	ic.use_art = true      # the kitchen sprites (cafe_kitchen_*, cafe_addon_*)
	ic.art_set = "kitchen"
	ic.kind = kind
	ic.custom_minimum_size = sz
	ic.size = sz
	return ic


## An empty tray, back in its place, for the next order.
func _clear_build() -> void:
	_tray.position = tray_center - _tray.size / 2.0
	for s in _items:
		s.queue_free()
	_items.clear()
	_clear_hints()


## A right order: the tray and what's on it fly off to the right (into the
## dining room). _clear_build brings the tray back for the next order.
func _slide_away() -> void:
	var dx := 1280.0 + 40.0 - _tray.position.x
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_tray, "position:x", _tray.position.x + dx, fly_time_s)
	for s in _items:
		tw.tween_property(s, "position:x", s.position.x + dx, fly_time_s)
	await tw.finished


func _set_face(face: String) -> void:
	var tex := Cast.texture(e6.GABE, face)  # "sad" is his Distressed sprite
	if tex == null:
		return
	_gabe.texture = tex
	# Feet at the node: the bottom of the drawn pixels, not of the canvas
	# (the sprites have empty rows under the shoes).
	_gabe.offset = Vector2(0, -_feet_y(tex) + tex.get_height() / 2.0)
	_gabe.scale = Vector2.ONE * (gabe_height / tex.get_height())


static var _feet_cache := {}

## Where a sprite's lowest drawn pixel is (rows from the top).
static func _feet_y(tex: Texture2D) -> float:
	if not _feet_cache.has(tex):
		var img := tex.get_image()
		if img and img.is_compressed():
			img.decompress()
		_feet_cache[tex] = float(img.get_used_rect().end.y) if img else float(tex.get_height())
	return _feet_cache[tex]


func _wait(s: float) -> bool:
	await get_tree().create_timer(s).timeout
	return is_inside_tree()


## One item on the tray, with how it was built. Its sprite stands on the
## slot's floor, a drink smaller or bigger by its size; on mouseover it gets
## an orange outline (a click takes it off).
class _Spot extends Control:
	var item := ""
	var cup_size := ""
	var adds: Array = []
	var removed: Array = []  # default parts taken off (CafeConfig)
	var hot := false
	var item_h := 104.0
	var _pic: TextureRect
	var _mat: ShaderMaterial
	var _hover := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_mat = Cafe6Art.outline_material()
		_pic = TextureRect.new()
		_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_pic.stretch_mode = TextureRect.STRETCH_SCALE
		_pic.material = _mat
		_pic.visible = false
		add_child(_pic)
		mouse_entered.connect(func():
			_hover = true
			queue_redraw())
		mouse_exited.connect(func():
			_hover = false
			queue_redraw())

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, get_rect().size)
		var c := r.get_center() + Vector2(0, 10)
		var tex: Texture2D = Cafe6Art.item_texture(item, "kitchen")
		_pic.visible = tex != null
		if tex == null:
			Cafe6Art.draw_item(self, item, c, 46.0, {"size": cup_size, "hot": hot, "cold": not hot})
			return
		# The item's sprite, drawn padded so its outline isn't clipped.
		var h := minf(item_h, r.size.x / 1.1)
		var box := Rect2(c + Vector2(-r.size.x / 2.0 + 4.0, 20.0 - h), Vector2(r.size.x - 8.0, h))
		var at_rect := Cafe6Art.fit_rect(tex, box)
		at_rect.position.y = c.y + 20.0 - at_rect.size.y  # standing on the tray
		var k: float = at_rect.size.x / tex.get_width()
		_pic.texture = Cafe6Art.padded(tex)
		_pic.position = at_rect.position - Vector2.ONE * Cafe6Art.PAD * k
		_pic.size = at_rect.size + Vector2.ONE * Cafe6Art.PAD * k * 2.0
		_mat.set_shader_parameter("enabled", _hover)
		_mat.set_shader_parameter("width", Cafe6Art.OUTLINE_PX / k)
