class_name CafeRepair
extends CanvasLayer
## Episode 6's "repair the order" screen in the dining room (CafeDining opens
## it after a diner's complaint): the kitchen's ordering mechanic over the
## room. The menu shelf at the top, the serving tray with what came out of the
## kitchen on it (the order's "served" lines), and a big green check mark
## where the kitchen's bell is.
##   - click a menu item: as in the kitchen (a fixed food goes straight on the
##     tray; a drink or composite item opens the configuration overlay)
##   - click an item on the tray: the overlay opens on it as built, fixed
##     items too, with a trash can between cancel and OK. OK keeps it as
##     changed, cancel leaves it, the trash can takes it off the tray
##   - the check mark: if the tray matches the order, done; otherwise the
##     diner says what's still wrong (Episode6Story.dining_complaint)
## Clicks are taken while the diner talks (silently); the check mark waits
## for them to finish.
##
## Help ladder (response_window_s): level 1 the diner's complaint again,
## level 2 the first thing to fix pulses once (the tray item, the menu item,
## or the check mark), level 3 it keeps pulsing.

signal _done

const TRAY_ART := CafeKitchen.TRAY_ART
const MAX_ITEMS := CafeKitchen.MAX_ITEMS

## The order being fixed (from Episode6Story.dining_orders). Set before adding.
var order := {}
## The diner speaks: an async Callable(pieces: Array) -> bool. Set before adding.
var say: Callable

## Layout (screen px), as in the kitchen.
@export var cover_color := Color(0.18, 0.16, 0.14, 0.55)
@export var shelf_position := Vector2(425, 14)
@export var tray_center := Vector2(715, 528)
@export var tray_width := 580.0
@export var items_y := 522.0
@export var slot_width := 128.0
@export var item_height := 104.0
@export var size_height := {"small": 0.8, "big": 1.12}
## The check mark (where the kitchen's bell is): its box.
@export var check_position := Vector2(1045, 455)
@export var check_size := Vector2(150, 140)

var e6: Episode6Story
var _root: Control
var _shelf := {}       # item -> Icon
var _items: Array = []  # CafeKitchen._Spot on the tray, left to right
var _tray: TextureRect
var _check: _CheckMark
var _config: CafeConfig
var _config_item := ""
var _config_spot = null  # the tray item being changed (null: a new one from the menu)
var _complaint: Array = []
var _busy := false       # the diner is talking
var _checking := false
var _finished := false
var _help := HelpLadder.new()
var _pulsing: Array = []


func _ready() -> void:
	layer = 5  # over the room; under the configuration overlay (6) and the bar (8)
	e6 = Episode.story() as Episode6Story
	_help.window_s = e6.response_window_s
	_build()
	for l in order["served"]:
		_put(l["item"], l["size"], l["con"], l["sin"], l["hot"])


## Until the tray is right. False if the scene was left.
func run() -> bool:
	_complaint = Episode6Story.dining_complaint(Episode6Story.mistake_wrong(order))
	_arm_help()
	await _done
	return is_inside_tree()


## What's on the tray now, as order lines.
func tray_lines() -> Array:
	var out: Array = []
	for s in _items:
		out.append({"item": s.item, "size": s.cup_size, "con": s.adds, "sin": s.removed, "hot": s.hot})
	return out


## The first thing still wrong against the order (see
## Episode6Story.dining_complaint), or [] if the tray is right.
func first_wrong() -> Array:
	var want: Array = order["lines"]
	var have := {}
	var extra := ""  # the first item on the tray that wasn't ordered (or is there twice)
	for s in _items:
		var ordered := want.any(func(l): return l["item"] == s.item)
		if (have.has(s.item) or not ordered) and extra == "":
			extra = s.item
		have[s.item] = s
	var missing := ""
	for l in want:
		if not have.has(l["item"]):
			missing = l["item"]
			break
	if missing != "":
		return ["wrong", missing, extra] if extra != "" else ["missing", missing]
	if extra != "":
		return ["extra"]
	for l in want:
		var s = have[l["item"]]
		if l["size"] != "" and s.cup_size != l["size"]:
			return ["size", l["item"], l["size"]]
		if s.adds != l["con"] or s.removed != l["sin"] or s.hot != l["hot"]:
			return ["extra"]  # changed when nothing was asked for: "No, no."
	return []


# --- the check mark ----------------------------------------------------------------------------

func _press_check() -> void:
	if _config or _checking or _finished:
		return
	_checking = true
	Cafe6Art.pulse(_check, 0.15)
	while _busy and is_inside_tree():
		await get_tree().process_frame  # pressed while the diner talks
	if not is_inside_tree():
		return
	_help.cancel()
	_clear_hints()
	var wrong := first_wrong()
	if wrong.is_empty():
		_finished = true
		_done.emit()
		return
	_complaint = Episode6Story.dining_complaint(wrong)
	_busy = true
	if not await say.call(_complaint):
		return
	_busy = false
	_show_help(_help.raise())
	_checking = false
	_arm_help()


# --- the player's clicks -------------------------------------------------------------------

func _pick_item(id: String) -> void:
	if _config or _finished:
		return
	_help.cancel()
	if id in Cafe6Phrases.DRINKS or Cafe6Phrases.COMPOSITE.has(id):
		_open_config(id, null)
		return
	_put(id, "", [], [], false)
	_rearm()


func _put(id: String, size: String, adds: Array, removed: Array, hot: bool) -> void:
	if _items.size() >= MAX_ITEMS:
		Cafe6Art.pulse(_tray, 0.05)
		return
	var s := CafeKitchen._Spot.new()
	s.item = id
	s.size = Vector2(slot_width, 180)
	_set_spot(s, size, adds, removed, hot)
	s.set_meta(HoverNames.META_TRANSLATE, func(): return _describe(s))
	s.set_meta(HoverNames.META_ALWAYS, true)
	s.add_to_group(HoverNames.META_ALWAYS)
	s.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_open_config(s.item, s))
	_root.add_child(s)
	_items.append(s)
	_layout()


func _set_spot(s, size: String, adds: Array, removed: Array, hot: bool) -> void:
	s.cup_size = size
	s.adds = adds.duplicate()
	s.removed = removed.duplicate()
	s.hot = hot
	s.item_h = item_height * float(size_height.get(size, 1.0))
	s.queue_redraw()


func _layout() -> void:
	var n := _items.size()
	var x0 := tray_center.x - n * slot_width / 2.0
	for i in n:
		var s = _items[i]
		s.position = Vector2(x0 + i * slot_width, items_y - s.size.y / 2.0)


## The overlay: for a menu item (spot null), or on a tray item as built,
## with the trash can.
func _open_config(id: String, spot) -> void:
	if _config or _finished:
		return
	_help.cancel()
	_clear_hints()
	_config_item = id
	_config_spot = spot
	_config = CafeConfig.new()
	_config.item = id
	if spot:
		_config.preset = _selection_of(spot)
		_config.chosen_size = spot.cup_size
		_config.show_trash = true
	_config.confirmed.connect(_on_config_ok)
	_config.cancelled.connect(func():
		_close_config()
		_rearm())
	_config.trashed.connect(func():
		if is_instance_valid(_config_spot):
			_items.erase(_config_spot)
			_config_spot.queue_free()
			_layout()
		_close_config()
		_rearm())
	add_child(_config)


func _close_config() -> void:
	if _config:
		_config.queue_free()
		_config = null
	_config_spot = null


## A tray item's checked options, as CafeConfig.selection() gives them.
func _selection_of(s) -> Array:
	var c: Dictionary = Cafe6Phrases.COMPOSITE.get(s.item, {"base": [s.item], "options": []})
	var out: Array = []
	for o in c["options"]:
		if o == "hot":
			if s.hot:
				out.append(o)
		elif (o in c["base"] and not o in s.removed) or o in s.adds:
			out.append(o)
	return out


func _on_config_ok(selection: Array) -> void:
	var size := _config.chosen_size
	var spot = _config_spot
	_close_config()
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
	if spot and is_instance_valid(spot):
		_set_spot(spot, size, adds, removed, hot)
	else:
		_put(_config_item, size, adds, removed, hot)
	_rearm()


func _rearm() -> void:
	if not _busy and not _checking:
		_arm_help()


# --- help -------------------------------------------------------------------------------------

func _arm_help() -> void:
	_help.arm(self, func(): return not _busy and not _checking and not _finished and _config == null, _help_cue)


func _help_cue(level: int) -> void:
	if _busy or _finished:
		return
	_show_help(level)
	_busy = true
	if not await say.call(_complaint):
		return
	_busy = false
	_arm_help()


## The first thing to fix: an item to take off or change (on the tray), an
## item to add (on the shelf), or the check mark.
func _hint_target() -> Control:
	var wrong := first_wrong()
	match wrong[0] if not wrong.is_empty() else "":
		"size":
			for s in _items:
				if s.item == wrong[1]:
					return s
		"missing":
			return _shelf.get(wrong[1], _check)
		"wrong", "extra":
			var want: Array = order["lines"].map(func(l): return l["item"])
			var seen := {}
			for s in _items:
				if not s.item in want or seen.has(s.item):
					return s
				seen[s.item] = true
			for s in _items:  # changed when nothing was asked for
				return s
	return _check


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
	_root.mouse_filter = Control.MOUSE_FILTER_STOP  # the room under it takes no clicks
	add_child(_root)
	var cover := ColorRect.new()
	cover.color = cover_color
	cover.size = _root.size
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.set_meta(HoverNames.META_ID, "")
	_root.add_child(cover)
	# The shelf: the menu, 6 x 2.
	var shelf := GridContainer.new()
	shelf.columns = 6
	shelf.position = shelf_position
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
	# The tray, and the check mark.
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
	_check = _CheckMark.new()
	_check.position = check_position
	_check.size = check_size
	_check.pivot_offset = check_size / 2.0
	_check.pressed.connect(_press_check)
	_root.add_child(_check)


func _icon(group: String, kind: String, sz: Vector2) -> Cafe6Art.Icon:
	var ic := Cafe6Art.Icon.new()
	ic.group = group
	ic.use_art = true      # the kitchen sprites
	ic.art_set = "kitchen"
	ic.kind = kind
	ic.custom_minimum_size = sz
	ic.size = sz
	return ic


## A tray item's full description in L2 ("Un té grande con limón."), for its
## mouseover popup (as in the kitchen).
func _describe(s) -> Variant:
	var line := {"item": s.item, "size": s.cup_size, "con": s.adds, "sin": s.removed, "hot": s.hot}
	var words: Array = []
	for p in Episode6Story.kitchen_pieces({"lines": [line]}):
		words.append(Phrases.text(Episode.language, p))
	return [" ".join(PackedStringArray(words)), ""]


## The big green check mark: press it when the tray is right.
class _CheckMark extends Control:
	signal pressed
	var _hover := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		set_meta(HoverNames.META_ID, "")
		mouse_entered.connect(func():
			_hover = true
			queue_redraw())
		mouse_exited.connect(func():
			_hover = false
			queue_redraw())

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			pressed.emit()

	func _draw() -> void:
		var s := get_rect().size
		var pts := PackedVector2Array([Vector2(0.1, 0.55) * s, Vector2(0.4, 0.85) * s, Vector2(0.92, 0.15) * s])
		var w := minf(s.x, s.y) * 0.2
		var green := Color(0.2, 0.72, 0.28)
		var fill := green.lightened(0.15) if _hover else green
		# The outline first (lines and round ends), then the green over it.
		draw_polyline(pts, CafeConfig.INK, w + 8.0, false)
		for p in pts:
			draw_circle(p, (w + 8.0) / 2.0, CafeConfig.INK)
		draw_polyline(pts, fill, w, false)
		for p in pts:
			draw_circle(p, w / 2.0, fill)
