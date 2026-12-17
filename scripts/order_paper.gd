class_name OrderPaper
extends Control
## One of Episode 4's order papers: the customer's picture and flag, their
## name and their country (written in L2), and a speaker button that plays
## Julia's order. Pinned small on the clothing store's bulletin board, shown
## big in the display spot (Episode 4's HUD), and drawn tiny as a box's label.
##
## The faces and flags are stand-ins drawn in code (draw_face, draw_flag),
## until there's art for them.

signal pressed
signal speaker_pressed

const BASE_SIZE := Vector2(320, 200)

var customer: Dictionary = {}:
	set(v):
		customer = v
		_refresh()
## The speaker button (off on the bulletin board, where a click picks the order).
var show_speaker := true:
	set(v):
		show_speaker = v
		queue_redraw()
## A pin at the top (on the bulletin board).
var pinned := false:
	set(v):
		pinned = v
		queue_redraw()
var paper_color := Color(0.99, 0.98, 0.93)
var ink := Color(0.12, 0.16, 0.42)

var _name: Label
var _country: Label


func _init() -> void:
	# Two lines: the name (never translated), then the country in L1.
	set_meta(HoverNames.META_TRANSLATE, func():
		var flag: String = customer.get("flag", "")
		var country := UiText.t("country_" + flag, Episode.l1()) if flag != "" else ""
		return [Episode4Story.customer_name(customer, Episode.language), country])
	size = BASE_SIZE
	custom_minimum_size = BASE_SIZE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_name = Label.new()
	_name.position = Vector2(138, 26)
	_name.size = Vector2(176, 44)
	_name.add_theme_font_size_override("font_size", 36)
	_name.add_theme_color_override("font_color", ink)
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name)
	_country = Label.new()
	_country.position = Vector2(138, 76)
	_country.size = Vector2(176, 60)
	_country.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_country.add_theme_font_size_override("font_size", 24)
	_country.add_theme_color_override("font_color", ink.lightened(0.15))
	_country.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_country)


func _refresh() -> void:
	if _name == null:
		return
	_name.text = Episode4Story.customer_name(customer, Episode.language)
	var flag: String = customer.get("flag", "")
	_country.text = UiText.t("country_" + flag, Episode.language) if flag != "" else ""
	queue_redraw()


func speaker_rect() -> Rect2:
	return Rect2(246, 128, 58, 58)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if show_speaker and speaker_rect().grow(8).has_point(e.position):
			speaker_pressed.emit()
		else:
			pressed.emit()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, BASE_SIZE)
	draw_rect(Rect2(r.position + Vector2(4, 5), r.size), Color(0, 0, 0, 0.18))
	draw_rect(r, paper_color)
	draw_rect(r, Color(0.75, 0.7, 0.55), false, 2.0)
	if customer.is_empty():
		return
	draw_face(self, Rect2(16, 16, 108, 108), customer["face"])
	draw_flag(self, Rect2(22, 134, 96, 56), customer["flag"])
	if show_speaker:
		draw_speaker(self, speaker_rect(), ink)
	if pinned:
		draw_circle(Vector2(BASE_SIZE.x / 2.0, 10), 9, Color(0.8, 0.15, 0.15))
		draw_circle(Vector2(BASE_SIZE.x / 2.0 - 3, 7), 3, Color(1, 0.6, 0.6))


## A speaker (play) glyph in a rect.
static func draw_speaker(ci: CanvasItem, r: Rect2, color: Color) -> void:
	var w := r.size.x
	var h := r.size.y
	var o := r.position
	ci.draw_colored_polygon(PackedVector2Array([o + Vector2(w * 0.08, h * 0.35), o + Vector2(w * 0.3, h * 0.35),
		o + Vector2(w * 0.55, h * 0.12), o + Vector2(w * 0.55, h * 0.88), o + Vector2(w * 0.3, h * 0.65),
		o + Vector2(w * 0.08, h * 0.65)]), color)
	for k in [0.18, 0.32]:
		ci.draw_arc(o + Vector2(w * 0.55, h * 0.5), w * k + w * 0.08, -0.8, 0.8, 12, color, maxf(2.0, w * 0.06), true)


## A stand-in portrait: a head and shoulders with hair, eyes and a smile.
## `f`: skin, hair (colors), style ("long", "short", "ponytail", "curly",
## "bun"), extra ("", "mustache", "glasses"), shirt (color), bg (color).
static func draw_face(ci: CanvasItem, r: Rect2, f: Dictionary) -> void:
	var o := r.position
	var s := r.size.x / 100.0
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	ci.draw_rect(r, f.get("bg", Color(0.8, 0.88, 0.95)))
	var skin: Color = f["skin"]
	var hair: Color = f["hair"]
	var style: String = f.get("style", "short")
	var outline := Color(0.15, 0.12, 0.1)
	# Hair behind the head.
	if style == "long":
		ci.draw_colored_polygon(PackedVector2Array([P.call(24, 40), P.call(76, 40), P.call(80, 86), P.call(20, 86)]), hair)
	elif style == "curly":
		for c in [Vector2(26, 44), Vector2(74, 44), Vector2(24, 62), Vector2(76, 62), Vector2(30, 76), Vector2(70, 76)]:
			ci.draw_circle(P.call(c.x, c.y), 12 * s, hair)
	elif style == "ponytail":
		ci.draw_circle(P.call(78, 46), 11 * s, hair)
		ci.draw_colored_polygon(PackedVector2Array([P.call(76, 44), P.call(88, 50), P.call(84, 76), P.call(76, 70)]), hair)
	# Shoulders.
	ci.draw_colored_polygon(PackedVector2Array([P.call(14, 100), P.call(22, 84), P.call(40, 78), P.call(60, 78),
		P.call(78, 84), P.call(86, 100)]), f.get("shirt", Color(0.4, 0.6, 0.8)))
	ci.draw_rect(Rect2(P.call(44, 66), Vector2(12, 14) * s), skin)
	# Head.
	ci.draw_circle(P.call(50, 46), 24 * s, skin)
	ci.draw_arc(P.call(50, 46), 24 * s, 0, TAU, 32, outline, 1.5 * s, true)
	# Hair on top.
	match style:
		"short", "long", "ponytail":
			ci.draw_colored_polygon(PackedVector2Array([P.call(26, 44), P.call(28, 30), P.call(40, 21), P.call(60, 21),
				P.call(72, 30), P.call(74, 44), P.call(66, 32), P.call(48, 30), P.call(34, 34)]), hair)
		"curly":
			for c in [Vector2(32, 30), Vector2(44, 23), Vector2(56, 23), Vector2(68, 30)]:
				ci.draw_circle(P.call(c.x, c.y), 10 * s, hair)
		"bun":
			ci.draw_circle(P.call(50, 16), 10 * s, hair)
			ci.draw_colored_polygon(PackedVector2Array([P.call(26, 42), P.call(30, 28), P.call(50, 22), P.call(70, 28),
				P.call(74, 42), P.call(62, 32), P.call(38, 32)]), hair)
	# Eyes and smile.
	ci.draw_circle(P.call(41, 47), 2.8 * s, outline)
	ci.draw_circle(P.call(59, 47), 2.8 * s, outline)
	ci.draw_arc(P.call(50, 54), 9 * s, 0.35, PI - 0.35, 12, outline, 1.8 * s, true)
	ci.draw_circle(P.call(36, 55), 3.5 * s, Color(0.95, 0.5, 0.5, 0.35))
	ci.draw_circle(P.call(64, 55), 3.5 * s, Color(0.95, 0.5, 0.5, 0.35))
	match f.get("extra", ""):
		"mustache":
			ci.draw_colored_polygon(PackedVector2Array([P.call(40, 56), P.call(50, 53), P.call(60, 56),
				P.call(56, 59), P.call(50, 57), P.call(44, 59)]), hair)
		"glasses":
			ci.draw_arc(P.call(41, 47), 7 * s, 0, TAU, 20, outline, 1.6 * s, true)
			ci.draw_arc(P.call(59, 47), 7 * s, 0, TAU, 20, outline, 1.6 * s, true)
			ci.draw_line(P.call(48, 47), P.call(52, 47), outline, 1.6 * s)
	ci.draw_rect(r, outline, false, 1.5)


## A simple flag by country code (GT, CO, US, AR, ES).
static func draw_flag(ci: CanvasItem, r: Rect2, code: String) -> void:
	var o := r.position
	var w := r.size.x
	var h := r.size.y
	match code:
		"GT":  # light blue, white, light blue (vertical)
			var b := Color(0.29, 0.59, 0.82)
			ci.draw_rect(Rect2(o, Vector2(w / 3.0, h)), b)
			ci.draw_rect(Rect2(o + Vector2(w / 3.0, 0), Vector2(w / 3.0, h)), Color.WHITE)
			ci.draw_rect(Rect2(o + Vector2(w * 2.0 / 3.0, 0), Vector2(w / 3.0, h)), b)
			ci.draw_circle(o + Vector2(w / 2.0, h / 2.0), h * 0.14, Color(0.35, 0.6, 0.3))
		"CO":  # yellow (half), blue, red
			ci.draw_rect(Rect2(o, Vector2(w, h / 2.0)), Color(0.99, 0.82, 0.09))
			ci.draw_rect(Rect2(o + Vector2(0, h / 2.0), Vector2(w, h / 4.0)), Color(0.0, 0.22, 0.58))
			ci.draw_rect(Rect2(o + Vector2(0, h * 0.75), Vector2(w, h / 4.0)), Color(0.81, 0.07, 0.15))
		"US":  # 13 stripes and a blue canton with dots for stars
			for i in 13:
				ci.draw_rect(Rect2(o + Vector2(0, h * i / 13.0), Vector2(w, h / 13.0 + 0.5)),
					Color(0.7, 0.13, 0.2) if i % 2 == 0 else Color.WHITE)
			var cw := w * 0.42
			var ch := h * 7.0 / 13.0
			ci.draw_rect(Rect2(o, Vector2(cw, ch)), Color(0.24, 0.23, 0.43))
			for yy in 4:
				for xx in 5:
					ci.draw_circle(o + Vector2(cw * (xx + 0.5) / 5.0, ch * (yy + 0.5) / 4.0), maxf(0.8, h * 0.025), Color.WHITE)
		"AR":  # light blue, white with a sun, light blue
			var lb := Color(0.46, 0.67, 0.86)
			ci.draw_rect(Rect2(o, Vector2(w, h / 3.0)), lb)
			ci.draw_rect(Rect2(o + Vector2(0, h / 3.0), Vector2(w, h / 3.0)), Color.WHITE)
			ci.draw_rect(Rect2(o + Vector2(0, h * 2.0 / 3.0), Vector2(w, h / 3.0)), lb)
			ci.draw_circle(o + Vector2(w / 2.0, h / 2.0), h * 0.12, Color(0.96, 0.7, 0.1))
		"ES":  # red, yellow (double), red
			ci.draw_rect(Rect2(o, Vector2(w, h / 4.0)), Color(0.67, 0.08, 0.11))
			ci.draw_rect(Rect2(o + Vector2(0, h / 4.0), Vector2(w, h / 2.0)), Color(0.98, 0.75, 0.0))
			ci.draw_rect(Rect2(o + Vector2(0, h * 0.75), Vector2(w, h / 4.0)), Color(0.67, 0.08, 0.11))
			ci.draw_rect(Rect2(o + Vector2(w * 0.22, h * 0.38), Vector2(w * 0.1, h * 0.24)), Color(0.67, 0.08, 0.11))
		_:
			ci.draw_rect(r, Color(0.8, 0.8, 0.8))
	ci.draw_rect(r, Color(0.2, 0.2, 0.2), false, 1.0)
