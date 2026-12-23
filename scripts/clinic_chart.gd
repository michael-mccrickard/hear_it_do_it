class_name ClinicChart
extends Node2D
## Episode 7's patient chart: a clipboard with an outline of a body from the
## front, and a smaller one from the back (for "la espalda" only). Drawn in
## code. The front figure faces the player, so the patient's right side is on
## the viewer's left: region "mano_r" (the patient's right hand) is the hand
## on the left of the picture.
##
##   region_at(local)   the region under a point (this node's coordinates), or ""
##   mark(ids)          fills regions red (the complaint, once it's right)
##   clear()            unmarks everything
##   pulse(ids, keep)   a help cue: regions glow once, or until stop_pulse()
##   scan(id, secs)     a scanner sweeps up and down a region (awaitable), which
##                      ends up green: nothing wrong there
##   show_photo(p) / hide_photo()  the patient's photo on the paper instead of the
##                      bodies (awaitable): p is Episode7Story.photo_for's
##   active             whether mouseover outlines a region (while a click is wanted)
##   patient            the name shown above the board ("" for none)
##   status             the text on the sign at the top ("" for the default, "Ficha")
##   lit                the board's outline in its active color: this patient's
##                      problem is still to be found
##
## Region ids: cabeza, ojo_r/_l, oreja_r/_l, nariz, boca, cuello, hombro_r/_l,
## pecho, estomago, brazo_r/_l, codo_r/_l, mano_r/_l, pierna_r/_l, rodilla_r/_l, pie_r/_l,
## espalda.

const BOARD := Vector2(340, 490)
## The Status sign: the gray plate at the top of the board.
const SIGN := Rect2(14, -24, 312, 60)
const SIGN_FONT := 32
const SIGN_MIN_FONT := 25  # smaller than this on one line: two lines
## The patient's photo: where on the paper, and its white border.
const PHOTO := Rect2(22, 44, 296, 424)
const PHOTO_BORDER := 8.0
const NAME_FONT := 60
const NAME_HEIGHT := 60.0
## How far the name is above the sign.
const NAME_GAP := 31.0
## The front figure: its middle and top (it's FRONT_H tall), and the back one.
const FRONT_ORIGIN := Vector2(112, 44)
const FRONT_SCALE := 1.04
const BACK_ORIGIN := Vector2(272, 168)
const BACK_SCALE := 0.62

var skin := Color(0.98, 0.96, 0.93)
var line := Color(0.3, 0.3, 0.33)
var marked_color := Color(0.9, 0.22, 0.2)
var hover_color := Color(1.0, 0.55, 0.1)
var healthy_color := Color(0.45, 0.85, 0.5)
var scan_color := Color(0.35, 1.0, 0.6)
var glow_color := Color(1.0, 0.85, 0.2)

## The board's edge, resting and lit.
var edge_color := Color(0.38, 0.25, 0.13)
var lit_color := Color(0.1, 0.78, 0.35)
var sign_color := Color(0.72, 0.74, 0.78)
var ink := Color(0.12, 0.12, 0.15)

var active := false
var patient := "":
	set(v):
		patient = v
		queue_redraw()
var status := "":
	set(v):
		status = v
		queue_redraw()
## What the sign says in the learner's own language (its mouseover popup).
var status_l1 := ""
var lit := false:
	set(v):
		lit = v
		queue_redraw()
var _shapes := {}       # region -> PackedVector2Array (this node's coordinates)
var _plain: Array = []  # drawn but not clickable: [PackedVector2Array, ...]
var _marked := {}
var _hover := ""
var _photo: Photo
var _healthy := {}      # regions scanned and found fine
var _scanning := ""
var _scan_t := 0.0      # 0 to 1 through the scan
var _pulsing := {}      # region -> seconds left (INF: until stop_pulse)
var _t := 0.0

## Hit order: small parts first, so an eye wins over the head around it.
const HIT_ORDER := ["ojo_r", "ojo_l", "nariz", "boca", "oreja_r", "oreja_l", "mano_r", "mano_l",
	"codo_r", "codo_l", "rodilla_r", "rodilla_l", "pie_r", "pie_l", "hombro_r", "hombro_l", "cuello", "cabeza",
	"pecho", "estomago", "brazo_r", "brazo_l", "pierna_r", "pierna_l", "espalda"]
## Draw order (back to front).
const DRAW_ORDER := ["brazo_r", "brazo_l", "codo_r", "codo_l", "mano_r", "mano_l", "pierna_r", "pierna_l",
	"rodilla_r", "rodilla_l", "pie_r", "pie_l", "estomago", "pecho", "hombro_r", "hombro_l",
	"cuello", "oreja_r", "oreja_l", "cabeza", "ojo_r", "ojo_l", "nariz", "boca", "espalda"]


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	set_meta(HoverNames.META_ID, "name_e7_chart")
	var sign_area := Node2D.new()  # for the sign's mouseover translation
	sign_area.set_meta(HoverNames.META_RECT, SIGN)
	sign_area.set_meta(HoverNames.META_TRANSLATE, func():
		return status_l1 if status != "" else UiText.t("e7_chart_sign", Episode.l1()))
	add_child(sign_area)
	_photo = Photo.new()
	_photo.modulate.a = 0.0
	add_child(_photo)
	_build()


func _build() -> void:
	var f := func(pts: PackedVector2Array) -> PackedVector2Array:
		return _place(pts, FRONT_ORIGIN, FRONT_SCALE)
	var b := func(pts: PackedVector2Array) -> PackedVector2Array:
		return _place(pts, BACK_ORIGIN, BACK_SCALE)
	# The front. x: right of the picture is +; the patient's right side is -.
	_shapes["cabeza"] = f.call(_ellipse(Vector2(0, 48), Vector2(40, 46)))
	_shapes["ojo_r"] = f.call(_ellipse(Vector2(-15, 40), Vector2(8, 6)))
	_shapes["ojo_l"] = f.call(_ellipse(Vector2(15, 40), Vector2(8, 6)))
	_shapes["nariz"] = f.call(_ellipse(Vector2(0, 56), Vector2(6, 9)))
	_shapes["boca"] = f.call(_ellipse(Vector2(0, 75), Vector2(15, 6)))
	_shapes["oreja_r"] = f.call(_ellipse(Vector2(-42, 48), Vector2(7, 13)))
	_shapes["oreja_l"] = f.call(_ellipse(Vector2(42, 48), Vector2(7, 13)))
	_shapes["cuello"] = f.call(_rect(Vector2(-13, 90), Vector2(13, 112)))
	_shapes["hombro_r"] = f.call(_ellipse(Vector2(-44, 121), Vector2(17, 14)))
	_shapes["hombro_l"] = f.call(_ellipse(Vector2(44, 121), Vector2(17, 14)))
	_shapes["pecho"] = f.call(PackedVector2Array([Vector2(-40, 110), Vector2(40, 110), Vector2(36, 170), Vector2(-36, 170)]))
	_shapes["estomago"] = f.call(PackedVector2Array([Vector2(-36, 170), Vector2(36, 170), Vector2(34, 228), Vector2(-34, 228)]))
	_shapes["brazo_r"] = f.call(PackedVector2Array([Vector2(-58, 122), Vector2(-40, 130), Vector2(-56, 242), Vector2(-76, 238)]))
	_shapes["brazo_l"] = f.call(_mirror(PackedVector2Array([Vector2(-58, 122), Vector2(-40, 130), Vector2(-56, 242), Vector2(-76, 238)])))
	_shapes["codo_r"] = f.call(_ellipse(Vector2(-57.5, 183), Vector2(12, 12)))
	_shapes["codo_l"] = f.call(_ellipse(Vector2(57.5, 183), Vector2(12, 12)))
	_shapes["mano_r"] = f.call(_ellipse(Vector2(-67, 258), Vector2(13, 17)))
	_shapes["mano_l"] = f.call(_ellipse(Vector2(67, 258), Vector2(13, 17)))
	var leg := PackedVector2Array([Vector2(-34, 244), Vector2(-4, 244), Vector2(-9, 390), Vector2(-30, 390)])
	_shapes["pierna_r"] = f.call(leg)
	_shapes["pierna_l"] = f.call(_mirror(leg))
	_shapes["rodilla_r"] = f.call(_ellipse(Vector2(-19, 316), Vector2(13, 12)))
	_shapes["rodilla_l"] = f.call(_ellipse(Vector2(19, 316), Vector2(13, 12)))
	_shapes["pie_r"] = f.call(_ellipse(Vector2(-25, 398), Vector2(18, 9)))
	_shapes["pie_l"] = f.call(_ellipse(Vector2(25, 398), Vector2(18, 9)))
	_plain.append(f.call(_rect(Vector2(-34, 226), Vector2(34, 250))))  # hips
	# The back: only the back itself is a region.
	_plain.append(b.call(PackedVector2Array([Vector2(-58, 122), Vector2(-40, 130), Vector2(-56, 242), Vector2(-76, 238)])))
	_plain.append(b.call(_mirror(PackedVector2Array([Vector2(-58, 122), Vector2(-40, 130), Vector2(-56, 242), Vector2(-76, 238)]))))
	_plain.append(b.call(_ellipse(Vector2(-67, 258), Vector2(13, 17))))
	_plain.append(b.call(_ellipse(Vector2(67, 258), Vector2(13, 17))))
	_plain.append(b.call(leg))
	_plain.append(b.call(_mirror(leg)))
	_plain.append(b.call(_ellipse(Vector2(-25, 398), Vector2(18, 9))))
	_plain.append(b.call(_ellipse(Vector2(25, 398), Vector2(18, 9))))
	_plain.append(b.call(_rect(Vector2(-34, 226), Vector2(34, 250))))
	_plain.append(b.call(_rect(Vector2(-13, 90), Vector2(13, 112))))
	_plain.append(b.call(_ellipse(Vector2(0, 48), Vector2(40, 46))))
	_shapes["espalda"] = b.call(PackedVector2Array([Vector2(-44, 108), Vector2(44, 108), Vector2(36, 228), Vector2(-36, 228)]))


static func _ellipse(c: Vector2, r: Vector2, n := 28) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		out.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	return out


static func _rect(a: Vector2, b: Vector2) -> PackedVector2Array:
	return PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])


static func _mirror(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(Vector2(-p.x, p.y))
	out.reverse()
	return out


static func _place(pts: PackedVector2Array, origin: Vector2, s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(origin + p * s)
	return out


func region_at(p: Vector2) -> String:
	for id in HIT_ORDER:
		if Geometry2D.is_point_in_polygon(p, _shapes[id]):
			return id
	return ""


func mark(ids: Array) -> void:
	for id in ids:
		_marked[id] = true
	queue_redraw()


## A blank chart: nothing marked, no patient, the sign's default text.
func clear() -> void:
	_marked.clear()
	_healthy.clear()
	patient = ""
	show_status()
	lit = false
	stop_pulse()
	queue_redraw()


## Puts `text` on the sign (`l1`: the same in the learner's language).
func show_status(text := "", l1 := "") -> void:
	status_l1 = l1
	status = text


func pulse(ids: Array, keep := false) -> void:
	for id in ids:
		_pulsing[id] = INF if keep else 1.2
	queue_redraw()


func stop_pulse() -> void:
	_pulsing.clear()
	queue_redraw()


## `sweeps` passes of the scanner over region `id`, up and down.
func scan(id: String, secs := 2.8, sweeps := 4) -> void:
	_scanning = id
	var t := create_tween()
	t.tween_method(func(f: float):
		_scan_t = pingpong(f, 1.0)
		queue_redraw(),
		0.0, float(sweeps), secs)
	await t.finished
	_scanning = ""
	_marked.erase(id)
	_healthy[id] = true
	queue_redraw()


## The scanner over a region: a dark screen, and a bright line with a glow.
func _draw_scan(pts: PackedVector2Array) -> void:
	draw_colored_polygon(pts, scan_color.darkened(0.75))
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		box = box.expand(p)
	var y := lerpf(box.position.y + 2, box.end.y - 2, _scan_t)
	for band: Array in [[14.0, 0.3], [7.0, 0.5], [2.0, 1.0]]:
		var strip := _rect(Vector2(box.position.x - 1, y - band[0]), Vector2(box.end.x + 1, y + band[0]))
		for piece in Geometry2D.intersect_polygons(pts, strip):
			draw_colored_polygon(piece, Color(scan_color, band[1]))


## With a photo up already, the new one fades in over it.
func show_photo(p: Dictionary, secs := 0.35) -> void:
	var old: Photo = null
	if _photo.modulate.a > 0.0:
		old = _photo
		_photo = Photo.new()
		_photo.modulate.a = 0.0
		old.add_sibling(_photo)
	_photo.show_picture(p)
	var t := create_tween()
	t.tween_property(_photo, "modulate:a", 1.0, secs)
	await t.finished
	if old:
		old.queue_free()


func hide_photo(secs := 0.35) -> void:
	var t := create_tween()
	t.tween_property(_photo, "modulate:a", 0.0, secs)
	await t.finished


## The middle of a region, in this node's coordinates.
func region_center(id: String) -> Vector2:
	var pts: PackedVector2Array = _shapes.get(id, PackedVector2Array())
	if pts.is_empty():
		return BOARD / 2.0
	var c := Vector2.ZERO
	for p in pts:
		c += p
	return c / pts.size()


func _process(delta: float) -> void:
	_t += delta
	var redraw := not _pulsing.is_empty()
	for id in _pulsing.keys():
		_pulsing[id] -= delta
		if _pulsing[id] <= 0.0:
			_pulsing.erase(id)
	var h := region_at(get_local_mouse_position()) if active else ""
	if h != _hover:
		_hover = h
		redraw = true
	if redraw:
		queue_redraw()


func _draw() -> void:
	# The clipboard and its paper.
	draw_rect(Rect2(Vector2.ZERO, BOARD), Color(0.55, 0.38, 0.22))
	draw_rect(Rect2(Vector2(14, 24), BOARD - Vector2(28, 38)), Color.WHITE)
	draw_rect(Rect2(Vector2.ZERO, BOARD), lit_color if lit else edge_color, false, 10.0 if lit else 4.0)
	draw_rect(SIGN, sign_color)
	draw_rect(SIGN, Color(0.4, 0.42, 0.45), false, 3.0)
	_draw_sign(status if status != "" else UiText.t("e7_chart_sign", Episode.language))
	if patient != "":
		_draw_text(patient.to_upper(), Rect2(0, SIGN.position.y - NAME_HEIGHT - NAME_GAP, BOARD.x, NAME_HEIGHT), NAME_FONT, true)
	for pts in _plain:
		draw_colored_polygon(pts, skin)
		draw_polyline(_closed(pts), line, 2.0, true)
	for id in DRAW_ORDER:
		var pts: PackedVector2Array = _shapes[id]
		var fill := marked_color if _marked.has(id) else (healthy_color if _healthy.has(id) else skin)
		draw_colored_polygon(pts, fill)
		if id == _scanning:
			_draw_scan(pts)
		if _pulsing.has(id):
			var a := 0.35 + 0.35 * sin(_t * 9.0)
			draw_colored_polygon(pts, Color(glow_color, a))
		draw_polyline(_closed(pts), line, 2.0, true)
	if _hover != "":
		draw_polyline(_closed(_shapes[_hover]), hover_color, 4.0, true)


## The sign's text, in capitals, on two lines if it's long ("DUELE LA RODILLA /
## IZQUIERDA").
func _draw_sign(text: String) -> void:
	text = text.to_upper()
	var r := SIGN.grow_individual(-8, -4, -8, -4)
	var w := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIGN_MIN_FONT).x
	var cut := text.rfind(" ")
	if w <= r.size.x or cut < 0:
		_draw_text(text, r, SIGN_FONT)
		return
	var half := Vector2(r.size.x, r.size.y / 2.0)
	_draw_text(text.substr(0, cut), Rect2(r.position, half), SIGN_MIN_FONT)
	_draw_text(text.substr(cut + 1), Rect2(r.position + Vector2(0, half.y), half), SIGN_MIN_FONT)


## One line of text centered in `r`, smaller if it doesn't fit; `edged`: with
## a white edge, to read on the wall.
func _draw_text(text: String, r: Rect2, font_size: int, edged := false) -> void:
	var font := ThemeDB.fallback_font
	var size := font_size
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if w > r.size.x:
		size = int(size * r.size.x / w)
		w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := Vector2(r.get_center().x - w / 2.0, r.get_center().y + size * 0.36)
	if edged:
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 10, Color.WHITE)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)


static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out


## A patient's photo: a figure over a place (art/patient_photos/), the middle of it, as
## tall as the paper allows. Every figure is on the same canvas, so they all go in the
## same spot (FIGURE_AT) in every place.
class Photo:
	extends Node2D
	const DIR := "res://art/patient_photos/"
	## The picture is PICTURE (px); the figure's canvas goes at FIGURE_AT in it.
	const PICTURE := Vector2(1280, 720)
	const FIGURE_AT := Rect2(360, 228, 640, 480)
	var _place: Texture2D
	var _figure: Texture2D
	var _wide := 0.0  # how much of the picture's width shows
	var _whole: Texture2D  # a finished picture, the paper's shape, instead of the two

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	## p: {place, figure, wide (a figure too wide for the paper's shape: this
	## much of the picture shows, so the photo is less tall; 0: fills the paper)},
	## or {whole: a finished picture's path under DIR} (Carlos's).
	func show_picture(p: Dictionary) -> void:
		_whole = load(DIR + p["whole"] + ".png") if p.has("whole") else null
		if _whole:
			queue_redraw()
			return
		_place = load(DIR + "places/%s.png" % p["place"])
		_figure = load(DIR + "figures/%s.png" % p["figure"])
		var inner := PHOTO.size - Vector2.ONE * PHOTO_BORDER * 2.0
		_wide = maxf(p.get("wide", 0.0), PICTURE.y * inner.x / inner.y)
		queue_redraw()

	func _draw() -> void:
		if _whole:
			draw_rect(Rect2(14, 38, BOARD.x - 28, BOARD.y - 52), Color.WHITE)
			draw_rect(Rect2(PHOTO.position + Vector2(3, 4), PHOTO.size), Color(0, 0, 0, 0.25))
			draw_rect(PHOTO, Color(0.99, 0.99, 0.97))
			draw_rect(PHOTO, Color(0.55, 0.55, 0.55), false, 1.5)
			draw_texture_rect(_whole, PHOTO.grow(-PHOTO_BORDER), false)
			return
		if _place == null:
			return
		draw_rect(Rect2(14, 38, BOARD.x - 28, BOARD.y - 52), Color.WHITE)  # over the bodies
		var k := (PHOTO.size.x - PHOTO_BORDER * 2.0) / _wide
		var size := Vector2(_wide, PICTURE.y) * k
		var at := PHOTO.get_center() - size / 2.0
		var card := Rect2(at, size).grow(PHOTO_BORDER)
		draw_rect(Rect2(card.position + Vector2(3, 4), card.size), Color(0, 0, 0, 0.25))
		draw_rect(card, Color(0.99, 0.99, 0.97))
		draw_rect(card, Color(0.55, 0.55, 0.55), false, 1.5)
		var view := Rect2(FIGURE_AT.get_center().x - _wide / 2.0, 0, _wide, PICTURE.y)
		_draw_part(_place, Rect2(Vector2.ZERO, PICTURE), view, at, k)
		_draw_part(_figure, FIGURE_AT, view, at, k)

	## The part of `tex` (which covers `area` of the picture) that's in `view`.
	func _draw_part(tex: Texture2D, area: Rect2, view: Rect2, at: Vector2, k: float) -> void:
		var part := area.intersection(view)
		var px := tex.get_size() / area.size
		draw_texture_rect_region(tex, Rect2(at + (part.position - view.position) * k, part.size * k),
			Rect2((part.position - area.position) * px, part.size * px))
