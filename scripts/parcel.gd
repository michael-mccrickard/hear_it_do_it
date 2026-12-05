class_name Parcel
extends Node2D
## Episode 4's cardboard box, drawn in code (no art yet). Origin at its bottom
## center. Open, it shows its back flaps and whatever's packed (sticking out
## of the top, behind the front face); closed, a lid and the order's label
## (the customer's face and flag) on the front.

## Size of the front face, design pixels.
var box_size := Vector2(150, 92)
var cardboard := Color(0.78, 0.6, 0.38)
var outline := Color(0.35, 0.24, 0.13)
## How tall a packed item is drawn (a large shirt; smaller ones scale down).
var item_height := 58.0

var customer: Dictionary = {}
var closed := false

var _back: Node2D
var _contents: Node2D
var _front: Node2D


func _init() -> void:
	set_meta(HoverNames.META_ID, "name_box")
	set_meta(HoverNames.META_RECT, Rect2(-box_size.x / 2.0, -box_size.y - 24.0, box_size.x, box_size.y + 24.0))
	_back = Node2D.new()
	_back.draw.connect(_draw_back)
	add_child(_back)
	_contents = Node2D.new()
	add_child(_contents)
	_front = Node2D.new()
	_front.draw.connect(_draw_front)
	add_child(_front)


## Where the n-th packed item sits (local), for up to five.
func slot(n: int) -> Vector2:
	var xs := [-44.0, 22.0, -11.0, 44.0, -30.0]
	var ys := [-box_size.y + 8.0, -box_size.y + 4.0, -box_size.y + 14.0, -box_size.y + 10.0, -box_size.y + 18.0]
	return Vector2(xs[n % 5], ys[n % 5])


func item_count() -> int:
	return _contents.get_child_count()


## Puts an item in the box at once (rebuilding a half-packed box).
func add_item(k: String) -> Sprite2D:
	var s := Clothes.make_sprite(k, item_height, false)
	s.position = slot(item_count()) + Vector2(0, item_height * 0.2)
	s.rotation = randf_range(-0.12, 0.12)
	_contents.add_child(s)
	return s


## Global position where the next item will land.
func next_slot_global() -> Vector2:
	return to_global(slot(item_count()))


func close() -> void:
	closed = true
	_contents.visible = false
	_back.queue_redraw()
	_front.queue_redraw()


func _draw_back() -> void:
	if closed:
		return
	var w := box_size.x
	var h := box_size.y
	# The inside back wall and the two back flaps tipped outward.
	_back.draw_rect(Rect2(-w / 2.0, -h - 16, w, 18), cardboard.darkened(0.35))
	_back.draw_colored_polygon(PackedVector2Array([Vector2(-w / 2.0, -h), Vector2(-w / 2.0 - 22, -h - 40),
		Vector2(-6, -h - 40), Vector2(0, -h)]), cardboard.darkened(0.12))
	_back.draw_colored_polygon(PackedVector2Array([Vector2(0, -h), Vector2(6, -h - 40),
		Vector2(w / 2.0 + 22, -h - 40), Vector2(w / 2.0, -h)]), cardboard.darkened(0.18))
	_back.draw_polyline(PackedVector2Array([Vector2(-w / 2.0, -h), Vector2(-w / 2.0 - 22, -h - 40),
		Vector2(-6, -h - 40), Vector2(0, -h), Vector2(6, -h - 40), Vector2(w / 2.0 + 22, -h - 40),
		Vector2(w / 2.0, -h)]), outline, 2.0, true)


func _draw_front() -> void:
	var w := box_size.x
	var h := box_size.y
	var face := Rect2(-w / 2.0, -h, w, h)
	_front.draw_rect(face, cardboard)
	_front.draw_rect(face, outline, false, 2.5)
	if closed:
		# The lid, seen from the front: a strip on top with the tape.
		_front.draw_rect(Rect2(-w / 2.0 - 4, -h - 14, w + 8, 16), cardboard.lightened(0.08))
		_front.draw_rect(Rect2(-w / 2.0 - 4, -h - 14, w + 8, 16), outline, false, 2.0)
		_front.draw_rect(Rect2(-12, -h - 14, 24, h * 0.45 + 14), Color(0.86, 0.78, 0.6, 0.9))
		if not customer.is_empty():
			var label := Rect2(-w / 2.0 + 14, -h * 0.55, w - 28, h * 0.48)
			_front.draw_rect(label, Color(0.99, 0.98, 0.93))
			_front.draw_rect(label, outline, false, 1.5)
			var fs := label.size.y - 8
			OrderPaper.draw_face(_front, Rect2(label.position + Vector2(4, 4), Vector2(fs, fs)), customer["face"])
			OrderPaper.draw_flag(_front, Rect2(label.position + Vector2(fs + 12, label.size.y * 0.22),
				Vector2(label.size.x - fs - 18, label.size.y * 0.56)), customer["flag"])
	else:
		# A fold line along the top edge.
		_front.draw_line(Vector2(-w / 2.0, -h + 8), Vector2(w / 2.0, -h + 8), outline.lightened(0.2), 1.5)
