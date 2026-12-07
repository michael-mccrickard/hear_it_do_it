extends Node2D
## The digital order board on the produce store wall:
##     Pedido #1
##     Cliente: Panadería                 1 de 4
## show_welcome() puts up "Welcome to Jorge's!" (the board's first message on
## each visit); show_order() changes it. Each change is a smooth crossfade
## (crossfade_time). Text that's too wide for the board is drawn smaller.
## Text comes from UiText ("sign_…", "shop_…") in L2. The node's
## origin is the board's top-left corner.

@export var size := Vector2(390, 112)
@export var padding := Vector2(20, 12)
@export var led_color := Color(1.0, 0.68, 0.16)
@export var board_color := Color(0.07, 0.07, 0.08)
@export var bezel_color := Color(0.32, 0.32, 0.34)
@export var title_font_size := 34
@export var customer_font_size := 23
## The small "1 de 4" (order n of the day's total) in the bottom-right corner.
@export var count_font_size := 16
## Faint horizontal lines over the text, for an LED-panel look.
@export var scanlines := true
## Seconds for the crossfade from one message to the next.
@export var crossfade_time := 0.5

var _title: Label
var _customer: Label
var _count: Label
var _text_layer: Control
## The second set of labels the next message fades in on; the two swap.
var _next_title: Label
var _next_customer: Label
var _next_count: Label
var _next_layer: Control
var _fade: Tween


## The message showing, for its translation on mouseover: [] (blank),
## ["welcome"] or ["order", n, shop_id].
var _message := []


func _ready() -> void:
	var board := Panel.new()
	board.size = size
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.set_meta(HoverNames.META_TRANSLATE, _translation)
	var sb := StyleBoxFlat.new()
	sb.bg_color = board_color
	sb.border_color = bezel_color
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	board.add_theme_stylebox_override("panel", sb)
	add_child(board)

	_text_layer = _make_layer()
	_title = _make_label(_text_layer, title_font_size, padding)
	_customer = _make_label(_text_layer, customer_font_size, padding + Vector2(0, title_font_size * 1.3))
	_count = _make_count_label(_text_layer)
	_next_layer = _make_layer()
	_next_layer.modulate.a = 0.0
	_next_title = _make_label(_next_layer, title_font_size, padding)
	_next_customer = _make_label(_next_layer, customer_font_size, padding + Vector2(0, title_font_size * 1.3))
	_next_count = _make_count_label(_next_layer)

	if scanlines:
		var lines := Control.new()
		lines.size = size
		lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lines.draw.connect(func():
			var y := 8.0
			while y < size.y - 8.0:
				lines.draw_line(Vector2(8, y), Vector2(size.x - 8, y), Color(0, 0, 0, 0.28), 1.0)
				y += 3.0
		)
		add_child(lines)
	clear()


func _make_layer() -> Control:
	var c := Control.new()
	c.size = size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _make_label(layer: Control, font_size: int, pos: Vector2) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = Vector2(size.x - padding.x * 2, font_size * 1.3)
	l.clip_text = true
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", led_color)
	l.add_theme_color_override("font_shadow_color", Color(led_color, 0.45))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("shadow_outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(l)
	return l


## The "n de total" label, right-aligned in the bottom-right corner.
func _make_count_label(layer: Control) -> Label:
	var l := _make_label(layer, count_font_size, Vector2.ZERO)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.position = Vector2(padding.x, size.y - padding.y - count_font_size * 1.3)
	return l


## Shows an order: "Pedido #n" over "Cliente: <shop name>", with "n de total"
## in the corner (left off when total is 0).
func show_order(n: int, shop_id: String, total := 0) -> void:
	_message = ["order", n, shop_id, total]
	var lang: String = Episode.language
	var count: String = UiText.t("sign_count", lang) % [n, total] if total > 0 else ""
	_switch_to(UiText.t("sign_order", lang) % n, UiText.t("sign_customer", lang) % UiText.t("shop_" + shop_id, lang), count)


## "Welcome to Jorge's!" in the current language.
func show_welcome() -> void:
	_message = ["welcome"]
	_switch_to(UiText.t("sign_welcome", Episode.language), "")


## A blank board.
func clear() -> void:
	_message = []
	_title.text = ""
	_customer.text = ""
	_count.text = ""


## Crossfades from the message showing to a new one.
func _switch_to(title: String, customer: String, count := "") -> void:
	if _fade:
		_fade.kill()
		# Finish the interrupted fade: whichever layer was coming in is current.
		if _next_layer.modulate.a > _text_layer.modulate.a:
			_swap_layers()
		_next_layer.modulate.a = 0.0
		_text_layer.modulate.a = 1.0
	_next_title.text = title
	_next_customer.text = customer
	_next_count.text = count
	_fit(_next_title, title_font_size)
	_fit(_next_customer, customer_font_size)
	_fade = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fade.tween_property(_text_layer, "modulate:a", 0.0, crossfade_time)
	_fade.tween_property(_next_layer, "modulate:a", 1.0, crossfade_time)
	_fade.chain().tween_callback(_swap_layers)


func _swap_layers() -> void:
	var l := _text_layer
	_text_layer = _next_layer
	_next_layer = l
	var t := _title
	_title = _next_title
	_next_title = t
	var c := _customer
	_customer = _next_customer
	_next_customer = c
	var k := _count
	_count = _next_count
	_next_count = k


## Shrinks a label's font until its text fits the board's width.
func _fit(l: Label, base_size: int) -> void:
	var font := l.get_theme_font("font")
	var max_w := size.x - padding.x * 2
	var fs := base_size
	while fs > 10 and font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w:
		fs -= 1
	l.add_theme_font_size_override("font_size", fs)


## The message showing, in L1 (the mouseover popup, with captions on).
func _translation() -> String:
	var lang := Episode.l1()
	if _message.is_empty():
		return ""
	if _message[0] == "welcome":
		return UiText.t("sign_welcome", lang)
	var s := "%s\n%s" % [UiText.t("sign_order", lang) % _message[1],
			UiText.t("sign_customer", lang) % UiText.t("shop_" + _message[2], lang)]
	if _message[3] > 0:
		s += "\n" + UiText.t("sign_count", lang) % [_message[1], _message[3]]
	return s
