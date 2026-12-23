class_name ClinicRoom
extends Node2D
## The clinic's room, drawn in code until there's art (1280 x 720 design
## pixels, like every place): the back wall with the window (the café across
## the street), the wall clock and the exam-room door, and the floor. The
## waiting room's row of chairs, across the space left of the desk, are nodes
## of their own (add_chairs), so people can walk behind them; so is the
## reception desk (Desk), drawn over whoever stands behind it.
##
## Where things go (ClinicDay reads these):
##   SEATS        each chair's spot: the seated patient's feet
##   DESK_SPOT    the feet of whoever stands at the desk (behind it)
##   DOOR_SPOT    the exam-room door, where patients go in and come out
##   INSIDE_SPOT  just inside it, out of sight
##   JUAN_SPOT    where Juan waits, beside the door
##   ENTRANCE     off the left edge, where patients come in and leave

const WALL_BOTTOM := 452.0
const SEAT_XS := [0.0, 200.0, 400.0, 600.0]
const SEAT_FEET_Y := 690.0
const CHAIR_SCALE := 1.875
const DESK_SPOT := Vector2(834, 735)
## The floor's front edge, for how big people are drawn (ClinicDay.height_at).
const FRONT_Y := 712.0
const DOOR_SPOT := Vector2(672, 454)
## Out of sight inside the exam room, past the door frame's right side.
const INSIDE_SPOT := Vector2(790, 448)
const JUAN_SPOT := Vector2(500, 470)
const ENTRANCE := Vector2(-140, 723)
## The exam-room door, in its frame; open, it's a picture over the closed one.
const DOOR_RECT := Rect2(592, 150, 126, WALL_BOTTOM - 150)
const DOOR_OPEN_ART := "res://art/Buildings/clinic_exam_door.png"
## What shows through the open door: whoever is inside it is cut off at the
## frame (ClinicDay's doorway).
const DOORWAY := Rect2(500, 142, 218, 318)
## The desk's front panel (Desk draws it).
const DESK_RECT := Rect2(730, 575, 562, 160)

var wall_color := Color(0.84, 0.92, 0.89)
var trim_color := Color(0.62, 0.74, 0.72)
var floor_color := Color(0.92, 0.91, 0.86)
var tile_line := Color(0.82, 0.81, 0.76)
var door_color := Color(0.66, 0.5, 0.34)
var ink := Color(0.2, 0.18, 0.16)

## The clock on the wall, in minutes after midnight (shown as 9:00, 1:15...).
var clock_minutes := 9 * 60:
	set(v):
		clock_minutes = v
		queue_redraw()


var _open_door: Sprite2D


func _ready() -> void:
	_open_door = Sprite2D.new()
	_open_door.texture = load(DOOR_OPEN_ART)
	_open_door.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_open_door.centered = false
	var frame := DOOR_RECT.grow(8)
	_open_door.position = frame.position
	_open_door.scale = frame.size / _open_door.texture.get_size()
	_open_door.modulate.a = 0.0
	add_child(_open_door)


## Opens or closes the exam-room door (awaitable).
func set_door(open: bool, secs := 0.3) -> void:
	var t := create_tween()
	t.tween_property(_open_door, "modulate:a", 1.0 if open else 0.0, secs)
	await t.finished


static func seat(i: int) -> Vector2:
	return Vector2(SEAT_XS[i], SEAT_FEET_Y)


## The waiting room's chairs, as children of `parent` (y-sorted there with
## the people: each chair is just behind whoever sits in it).
static func add_chairs(parent: Node2D) -> void:
	for i in SEAT_XS.size():
		var c := Chair.new()
		c.position = seat(i) - Vector2(0, 1)
		c.scale = Vector2.ONE * CHAIR_SCALE
		parent.add_child(c)


func _draw() -> void:
	# Wall and floor.
	draw_rect(Rect2(-200, -200, 1680, WALL_BOTTOM + 200), wall_color)
	draw_rect(Rect2(-200, WALL_BOTTOM, 1680, 520), floor_color)
	for k in range(0, 30):
		var y := WALL_BOTTOM + 34.0 * k
		draw_line(Vector2(-200, y), Vector2(1480, y), tile_line, 2.0)
	for k in range(-6, 30):
		var x := 64.0 * k
		draw_line(Vector2(x, WALL_BOTTOM), Vector2(x + (x - 640.0) * 0.6, 740), tile_line, 2.0)
	draw_rect(Rect2(-200, WALL_BOTTOM - 14, 1680, 14), trim_color)
	_draw_window(Rect2(110, 128, 300, 200))
	_draw_door(DOOR_RECT)
	_draw_clock(Rect2(452, 136, 108, 52))


func _draw_window(r: Rect2) -> void:
	draw_rect(r.grow(10), Color.WHITE)
	draw_rect(r, Color(0.62, 0.82, 0.95))
	# Across the street: the café, its striped awning and a cup on the sign.
	var b := Rect2(r.position.x + 60, r.position.y + 70, 180, r.size.y - 70)
	draw_rect(b, Color(0.93, 0.83, 0.68))
	var stripes := 8
	for k in stripes:
		var w := b.size.x / stripes
		draw_rect(Rect2(b.position.x + k * w, b.position.y - 6, w, 28), Color(0.78, 0.2, 0.2) if k % 2 == 0 else Color.WHITE)
	draw_rect(Rect2(b.position.x + 30, b.position.y + 46, 50, b.size.y - 46), Color(0.45, 0.3, 0.2))
	draw_rect(Rect2(b.position.x + 104, b.position.y + 46, 52, 40), Color(0.8, 0.9, 1.0))
	var cup := Vector2(b.get_center().x, b.position.y - 28)
	draw_circle(cup, 14, Color(0.45, 0.3, 0.2))
	draw_rect(Rect2(cup.x - 9, cup.y - 8, 18, 14), Color.WHITE)
	draw_rect(Rect2(r.position.x, r.position.y + r.size.y - 8, r.size.x, 8), Color(0.6, 0.6, 0.6))
	# The frame and its bars.
	draw_rect(r, Color.WHITE, false, 6.0)
	draw_line(Vector2(r.get_center().x, r.position.y), Vector2(r.get_center().x, r.end.y), Color.WHITE, 6.0)
	draw_line(Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), Color.WHITE, 6.0)


func _draw_door(r: Rect2) -> void:
	draw_rect(r.grow(8), trim_color)
	draw_rect(r, door_color)
	draw_rect(Rect2(r.position.x + 24, r.position.y + 26, r.size.x - 48, 70), Color(0.85, 0.93, 0.97))
	draw_rect(Rect2(r.position.x + 24, r.position.y + 26, r.size.x - 48, 70), ink, false, 3.0)
	draw_circle(Vector2(r.end.x - 18, r.get_center().y + 30), 7, Color(0.85, 0.75, 0.3))
	# A red cross over the door.
	var c := Vector2(r.get_center().x, r.position.y - 34)
	draw_rect(Rect2(c.x - 26, c.y - 26, 52, 52), Color.WHITE)
	draw_rect(Rect2(c.x - 7, c.y - 20, 14, 40), Color(0.85, 0.15, 0.15))
	draw_rect(Rect2(c.x - 20, c.y - 7, 40, 14), Color(0.85, 0.15, 0.15))


func _draw_clock(r: Rect2) -> void:
	draw_rect(r.grow(4), Color(0.3, 0.3, 0.3))
	draw_rect(r, Color(0.08, 0.1, 0.08))
	draw_time(self, r, clock_minutes, 36)


## The clock's digits, centered in `r` on `ci` (the exam room's clock too).
static func draw_time(ci: CanvasItem, r: Rect2, minutes: int, size: int) -> void:
	var h := (minutes / 60) % 12
	if h == 0:
		h = 12
	var text := "%d:%02d" % [h, minutes % 60]
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	ci.draw_string(font, Vector2(r.get_center().x - w / 2.0, r.get_center().y + size * 0.36), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.4, 1.0, 0.5))


## One waiting-room chair; the node is at its feet.
class Chair:
	extends Node2D
	var color := Color(0.27, 0.48, 0.72)
	var dark := Color(0.18, 0.33, 0.52)

	func _draw() -> void:
		# Legs, back and seat: the patient sits in front of the back.
		draw_rect(Rect2(-36, -60, 8, 60), dark)
		draw_rect(Rect2(28, -60, 8, 60), dark)
		draw_rect(Rect2(-42, -150, 84, 76), color)
		draw_rect(Rect2(-42, -150, 84, 76), dark, false, 3.0)
		draw_rect(Rect2(-46, -76, 92, 18), color)
		draw_rect(Rect2(-46, -76, 92, 18), dark, false, 3.0)


## The reception desk, drawn over whoever stands behind it.
class Desk:
	extends Node2D
	var wood := Color(0.62, 0.44, 0.28)
	var top := Color(0.78, 0.62, 0.44)

	func _draw() -> void:
		var r := ClinicRoom.DESK_RECT
		draw_rect(Rect2(r.position.x - 10, r.position.y - 18, r.size.x + 20, 22), top)
		draw_rect(r, wood)
		draw_rect(Rect2(r.position.x + 30, r.position.y + 24, 200, 80), wood.darkened(0.12))
		draw_rect(Rect2(r.position.x + 260, r.position.y + 24, 200, 80), wood.darkened(0.12))
		draw_rect(r, wood.darkened(0.4), false, 3.0)
