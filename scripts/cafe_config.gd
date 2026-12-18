class_name CafeConfig
extends CanvasLayer
## Episode 6's configuration overlay for a composite item (the kitchen opens
## it when a composite item is clicked on the shelf; see
## Cafe6Phrases.COMPOSITE). Over the whole screen: a translucent gray cover,
## a large bold circle in the middle with the item in its center at double
## size, the item's configurable parts spaced evenly round it, each with a
## checkbox (checked when it's part of the default configuration), and two
## buttons under the circle: a NO sign (cancel) on the left and a check mark
## (OK) on the right.
## Clicking a part or its box toggles it.
##
## Once the configuration differs from the default, the item shrinks to half
## size and moves up, and under it a centered row shows the changes, in the
## parts' order, at half their size on the circle: each addition as its icon,
## each removal as its icon with a NO sign over it. Back to the default, the
## item goes back to double size in the center. At most `max_changes` (4)
## changes, so the row fits: a click that would make one more doesn't toggle,
## and its checkbox pulses; undoing a change always works.
##
## Every drink opens the overlay too, fixed ones (beer, juice) included, since
## a drink needs its size: two size tiles, pequeño on the left of the circle
## and grande on the right, each showing the drink at that size. Neither is
## picked at first; both pulse until one is, the drink in the circle grows or
## shrinks to match, and OK stays dimmed until then (a click on it then
## pulses the tiles instead).
##
## `confirmed(selection)` (the checked options; `chosen_size` holds the size)
## or `cancelled`; the kitchen frees the overlay either way.
##
## Editing an item already built (the dining room's repairs, CafeRepair): set
## `preset` (the options checked, as selection() would give them) and
## `chosen_size` before adding it, and it opens as built; fixed items open
## too (the item alone in the circle). `show_trash` adds a trash can between
## cancel and OK: `trashed` (take the item off).

signal confirmed(selection: Array)
signal cancelled
signal trashed

## The item (a Cafe6Phrases.COMPOSITE key, or any drink). Set before adding it.
var item := ""
## "small" / "big" once the player picks a drink's size ("" for food).
var chosen_size := ""
## The options checked when it opens (null: the item's default).
var preset = null
## A trash can button between cancel and OK (TRASH_ART, a round button; drawn
## in code if the file is missing).
var show_trash := false
const TRASH_ART := "res://art/ui/trash.png"

## Layout (screen px; the overlay covers the inventory bar too).
@export var circle_center := Vector2(640, 320)
@export var circle_radius := 320.0
@export var circle_width := 10.0
## The item in the center: double the tray's 110 px.
@export var item_height := 220.0
## The parts: their distance from the center, tile size and checkbox size.
@export var ring_radius := 220.0
@export var option_size := 92.0
@export var check_size := 36.0
@export var check_gap := 8.0
@export var buttons_y := 655.0
@export var button_size := 76.0
@export var button_gap := 160.0
@export var cover_color := Color(0.25, 0.25, 0.25, 0.6)
## The change summary: how far the shrunk item moves up, and the row of
## changes (its center below the circle's center, and the gap between icons).
@export var changed_item_up := 45.0
@export var summary_row_down := 55.0
@export var summary_gap := 4.0
## The most changes from the default the player can make.
@export var max_changes := 4
## The size tiles (drinks): their size, and their centers' distance left and
## right of the circle's center. The drink in the circle is drawn at
## size_scale[size] of its full size ("" before a size is picked).
@export var size_tile_size := Vector2(190, 230)
@export var size_tile_dx := 500.0
var size_scale := {"": 0.86, "small": 0.72, "big": 1.0}

const INK := Color(0.13, 0.11, 0.1)

var _boxes := {}  # option -> _Check
var _base: Array = []
var _pic: Cafe6Art.Icon
var _full_size := Vector2.ZERO  # the item at double size
var _row: Control  # the change summary
var _size_tiles := {}  # "small" / "big" -> _SizeTile
var _ok: Control


func _ready() -> void:
	layer = 6
	_build()


func selection() -> Array:
	var out: Array = []
	for o in _boxes:
		if _boxes[o].checked:
			out.append(o)
	return out


func _build() -> void:
	var c: Dictionary = Cafe6Phrases.COMPOSITE.get(item, {"base": [item], "options": []})
	var root := Control.new()
	root.size = Vector2(1280, 720)
	root.mouse_filter = Control.MOUSE_FILTER_STOP  # nothing under the cover takes clicks
	add_child(root)
	var cover := ColorRect.new()
	cover.color = cover_color
	cover.size = root.size
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.set_meta(HoverNames.META_ID, "")
	root.add_child(cover)
	var disc := _Disc.new()
	disc.radius = circle_radius
	disc.width = circle_width
	disc.size = Vector2.ONE * (circle_radius + circle_width) * 2.0
	disc.position = circle_center - disc.size / 2.0
	disc.set_meta(HoverNames.META_ID, "")
	root.add_child(disc)
	# The item, double size.
	var tex := Cafe6Art.item_texture(item, "kitchen")
	var pic := Cafe6Art.Icon.new()
	pic.group = "item"
	pic.use_art = true
	pic.art_set = "kitchen"
	pic.tile = false
	pic.kind = item
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE  # not clickable; still named on mouseover
	var box := Vector2(item_height * 1.2, item_height)
	if tex:
		box = Cafe6Art.fit_rect(tex, Rect2(Vector2.ZERO, box)).size
	_pic = pic
	_full_size = box
	root.add_child(pic)
	_base = c["base"]
	_row = Control.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_row)
	# The parts, evenly round the item, starting at the top.
	var opts: Array = c["options"]
	for i in opts.size():
		var o: String = opts[i]
		var ang := -PI / 2.0 + TAU * i / opts.size()
		var p := circle_center + Vector2(cos(ang), sin(ang)) * ring_radius
		# The tile and its box, side by side, centered on p.
		var group_w := option_size + check_gap + check_size
		var tile_c := p - Vector2(group_w / 2.0 - option_size / 2.0, 0)
		var ic := _option_icon(o)
		ic.position = tile_c - Vector2.ONE * option_size / 2.0
		root.add_child(ic)
		var lab := Label.new()
		lab.text = Cafe6Phrases.label(Episode.language, o)
		lab.add_theme_font_size_override("font_size", 18)
		lab.add_theme_color_override("font_color", INK)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.size = Vector2(option_size + 40, 24)
		lab.position = Vector2(tile_c.x - lab.size.x / 2.0, tile_c.y + option_size / 2.0 + 1)
		lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(lab)
		var chk := _Check.new()
		chk.size = Vector2.ONE * check_size
		chk.position = Vector2(tile_c.x + option_size / 2.0 + check_gap, tile_c.y - check_size / 2.0)
		chk.checked = (o in preset) if preset is Array else (o in c["base"])
		root.add_child(chk)
		_boxes[o] = chk
		ic.clicked.connect(func(_i): _try_toggle(o))
		chk.clicked.connect(func(): _try_toggle(o))
		chk.toggled.connect(_update_summary)
	# The size tiles, for a drink.
	if item in Cafe6Phrases.DRINKS:
		for sz in Cafe6Phrases.SIZES:
			var t := _SizeTile.new()
			t.tex = tex
			t.k = 0.62 if sz == "small" else 1.0
			t.label = Cafe6Phrases.size_word(Episode.language, item, sz)
			t.size = size_tile_size
			var dx := -size_tile_dx if sz == "small" else size_tile_dx
			t.position = circle_center + Vector2(dx, 0) - size_tile_size / 2.0
			t.pressed.connect(_pick_size.bind(sz))
			root.add_child(t)
			_size_tiles[sz] = t
			if chosen_size == "":
				Cafe6Art.pulse(t, 0.06, true)
			else:
				t.selected = sz == chosen_size
	# OK and cancel (and the trash can between them).
	var gap := button_gap * 1.5 if show_trash else button_gap
	var ok := _RoundButton.new()
	ok.kind = "ok"
	ok.size = Vector2.ONE * button_size
	ok.position = Vector2(circle_center.x + gap / 2.0, buttons_y) - ok.size / 2.0  # OK on the right
	ok.pressed.connect(_on_ok)
	root.add_child(ok)
	_ok = ok
	ok.modulate.a = 0.35 if _size_missing() else 1.0
	var no := _RoundButton.new()
	no.kind = "cancel"
	no.size = Vector2.ONE * button_size
	no.position = Vector2(circle_center.x - gap / 2.0, buttons_y) - no.size / 2.0  # cancel on the left
	no.pressed.connect(func(): cancelled.emit())
	root.add_child(no)
	if show_trash:
		var bin := _RoundButton.new()
		bin.kind = "trash"
		bin.size = Vector2.ONE * button_size
		bin.position = Vector2(circle_center.x, buttons_y) - bin.size / 2.0
		bin.pressed.connect(func(): trashed.emit())
		root.add_child(bin)
	_update_summary()


func _size_missing() -> bool:
	return not _size_tiles.is_empty() and chosen_size == ""


func _on_ok() -> void:
	if _size_missing():
		for t in _size_tiles.values():
			Fx.pulse_stop(t)
			Cafe6Art.pulse(t, 0.15)
		await get_tree().create_timer(0.45).timeout
		if is_inside_tree() and _size_missing():
			for t in _size_tiles.values():
				Cafe6Art.pulse(t, 0.06, true)
		return
	confirmed.emit(selection())


## A drink's size: its tile selected, the drink in the circle at that size, OK lit.
func _pick_size(sz: String) -> void:
	chosen_size = sz
	for k in _size_tiles:
		Fx.pulse_stop(_size_tiles[k])
		_size_tiles[k].scale = Vector2.ONE
		_size_tiles[k].selected = k == sz
	_ok.modulate.a = 1.0
	_update_summary()


## Toggles a part, unless that would make one change too many.
func _try_toggle(o: String) -> void:
	var chk: _Check = _boxes[o]
	var is_change: bool = chk.checked != (o in _base)
	if not is_change and _changes().size() >= max_changes:
		Cafe6Art.pulse(chk, 0.25)
		return
	chk.toggle()


## The changes from the default, in the parts' order: [option, removed].
func _changes() -> Array:
	var out: Array = []
	for o in _boxes:
		var on: bool = _boxes[o].checked
		if on != (o in _base):
			out.append([o, not on])
	return out


## The item (double size, or half and moved up once anything's changed) and
## the row of changes under it.
func _update_summary() -> void:
	for ch in _row.get_children():
		ch.queue_free()
	var changes: Array = _changes()
	var full := _full_size * (float(size_scale.get(chosen_size, 1.0)) if item in Cafe6Phrases.DRINKS else 1.0)
	if changes.is_empty():
		_pic.size = full
		_pic.position = circle_center - full / 2.0
		return
	var half := full / 2.0
	_pic.size = half
	_pic.position = circle_center + Vector2(0, -changed_item_up) - half / 2.0
	var sz := option_size / 2.0
	var w := changes.size() * sz + (changes.size() - 1) * summary_gap
	var x := circle_center.x - w / 2.0
	var y := circle_center.y + summary_row_down - sz / 2.0
	for ch in changes:
		var ic := _option_icon(ch[0], sz)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.position = Vector2(x, y)
		_row.add_child(ic)
		if ch[1]:
			var no := _NoSign.new()
			no.size = Vector2.ONE * sz
			no.position = Vector2(x, y)
			_row.add_child(no)
		x += sz + summary_gap


## A part's tile: its add-on sprite (in a tile), its framed icon (no tile),
## or the microwave for "hot".
func _option_icon(o: String, sz := -1.0) -> Cafe6Art.Icon:
	if sz < 0.0:
		sz = option_size
	var ic := Cafe6Art.Icon.new()
	if o == "hot":
		ic.group = "tool"
		ic.kind = "microwave"
	else:
		ic.group = "addon"
		ic.kind = o
		ic.tile = not Cafe6Art.addon_framed(o)
	ic.use_art = true
	ic.art_set = "kitchen"
	ic.custom_minimum_size = Vector2.ONE * sz
	ic.size = Vector2.ONE * sz
	return ic


## A size tile: the drink at that size, standing on the tile's floor, and its
## L2 word under it; orange border when it's the one picked.
class _SizeTile extends Control:
	signal pressed
	var tex: Texture2D
	var k := 1.0  # the drink's height, as a share of the biggest
	var label := ""
	var selected := false:
		set(v):
			selected = v
			queue_redraw()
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
		var r := Rect2(Vector2.ZERO, size)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1.0, 0.97, 0.8) if _hover else Color(0.98, 0.96, 0.9)
		sb.set_corner_radius_all(14)
		sb.border_color = Color(0.95, 0.6, 0.15) if selected else CafeConfig.INK
		sb.set_border_width_all(7 if selected else 3)
		draw_style_box(sb, r)
		var font := ThemeDB.fallback_font
		var fs := 24
		var label_h := 40.0
		var floor_y := size.y - label_h - 8.0
		if tex:
			var full := Vector2(size.x - 40.0, floor_y - 18.0)
			var at := Cafe6Art.fit_rect(tex, Rect2(Vector2.ZERO, full * k))
			at.position = Vector2((size.x - at.size.x) / 2.0, floor_y - at.size.y)
			draw_texture_rect(tex, at, false)
		draw_string(font, Vector2(0, size.y - 16.0), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs,
			CafeConfig.INK)


## The large bold circle.
class _Disc extends Control:
	var radius := 280.0
	var width := 10.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		draw_circle(c, radius, Color(0.98, 0.96, 0.9))
		draw_arc(c, radius, 0.0, TAU, 96, CafeConfig.INK, width, true)


## A checkbox: white rounded box, bold border, a check mark when checked.
class _Check extends Control:
	signal toggled
	signal clicked  # the overlay decides whether to toggle
	var checked := false:
		set(v):
			checked = v
			queue_redraw()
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

	func toggle() -> void:
		checked = not checked
		toggled.emit()

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			clicked.emit()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1.0, 0.97, 0.8) if _hover else Color.WHITE
		sb.set_corner_radius_all(6)
		sb.border_color = CafeConfig.INK
		sb.set_border_width_all(3)
		draw_style_box(sb, r)
		if checked:
			var s := size.x
			draw_polyline(PackedVector2Array([Vector2(0.2, 0.52) * s, Vector2(0.42, 0.74) * s,
				Vector2(0.8, 0.26) * s]), Color(0.15, 0.55, 0.2), maxf(3.0, s * 0.13), true)


## The OK (green, white check mark) and cancel (a NO sign) buttons.
class _RoundButton extends Control:
	signal pressed
	var kind := "ok"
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
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0 - 2.0
		var lw := r * 0.16
		if kind == "trash":
			var tex: Texture2D = load(CafeConfig.TRASH_ART) if ResourceLoader.exists(CafeConfig.TRASH_ART) else null
			if tex:  # the round button art, filling the button
				draw_texture_rect(tex, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false,
					Color(1.12, 1.12, 1.12) if _hover else Color.WHITE)
			else:
				draw_circle(c, r, Color(0.92, 0.92, 0.94) if _hover else Color.WHITE)
				draw_arc(c, r, 0.0, TAU, 48, CafeConfig.INK, 3.0, true)
				CafeConfig.draw_trash(self, c, r * 0.62)
		elif kind == "ok":
			var fill := Color(0.22, 0.62, 0.28)
			draw_circle(c, r, fill.lightened(0.15) if _hover else fill)
			draw_arc(c, r, 0.0, TAU, 48, CafeConfig.INK, 3.0, true)
			draw_polyline(PackedVector2Array([c + Vector2(-0.45, 0.02) * r, c + Vector2(-0.12, 0.36) * r,
				c + Vector2(0.48, -0.32) * r]), Color.WHITE, lw * 1.1, true)
		else:
			draw_circle(c, r, Color(1.0, 0.95, 0.93) if _hover else Color.WHITE)
			CafeConfig.draw_no(self, c, r)


## A trash can, `h` tall, centered on `c`: lid with a handle, a tapered can
## with three ribs.
static func draw_trash(ci: CanvasItem, c: Vector2, h: float) -> void:
	var lw := maxf(2.0, h * 0.09)
	var grey := Color(0.55, 0.57, 0.6)
	var top := c.y - h * 0.5
	var lid_y := top + h * 0.2
	# handle and lid
	ci.draw_rect(Rect2(c.x - h * 0.12, top, h * 0.24, h * 0.12), INK, false, lw)
	ci.draw_line(Vector2(c.x - h * 0.42, lid_y), Vector2(c.x + h * 0.42, lid_y), INK, lw * 1.2, true)
	# the can
	var can := PackedVector2Array([Vector2(c.x - h * 0.33, lid_y + lw), Vector2(c.x + h * 0.33, lid_y + lw),
		Vector2(c.x + h * 0.26, c.y + h * 0.5), Vector2(c.x - h * 0.26, c.y + h * 0.5)])
	ci.draw_colored_polygon(can, grey)
	var closed := can.duplicate()
	closed.append(can[0])
	ci.draw_polyline(closed, INK, lw, true)
	for k in [-1, 0, 1]:
		var x = c.x + k * h * 0.12
		ci.draw_line(Vector2(x, lid_y + h * 0.14), Vector2(x * 1.0 - k * h * 0.02, c.y + h * 0.4), INK, lw * 0.8, true)


## The NO sign: a red ring with a diagonal, top left to bottom right.
static func draw_no(ci: CanvasItem, c: Vector2, r: float) -> void:
	var red := Color(0.85, 0.15, 0.12)
	var lw := r * 0.16
	ci.draw_arc(c, r - lw / 2.0, 0.0, TAU, 48, red, lw, true)
	var d := Vector2(1, 1).normalized() * (r - lw)
	ci.draw_line(c - d, c + d, red, lw, true)


## A NO sign over a removed part in the change summary.
class _NoSign extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_meta(HoverNames.META_ID, "")

	func _draw() -> void:
		CafeConfig.draw_no(self, size / 2.0, minf(size.x, size.y) / 2.0)
