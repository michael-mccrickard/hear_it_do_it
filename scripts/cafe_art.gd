class_name CafeArt
extends RefCounted
## Episode 5's placeholder drawings, made in code (no art files yet): a round
## café table on a pedestal, a chair, a vase of flowers, and the three carts
## of the inventory bar. All static; each draws on any CanvasItem (the
## tables in the room, the tiles in the bar, the item under the cursor).
##
## `p` is where the thing stands on the floor and `s` its scale (1 = the
## front row of the room, in design px).

const INK := Color(0.13, 0.11, 0.1)
const WOOD := Color(0.62, 0.42, 0.25)
const METAL := Color(0.32, 0.32, 0.35)
const GLASS := Color(0.74, 0.87, 0.95)
const STEM := Color(0.25, 0.55, 0.25)

## Table colors (Episode 4's shirt and dress tints, plus green).
const TINT := {
	"red": Color(0.9, 0.16, 0.18), "blue": Color(0.22, 0.42, 0.92),
	"green": Color(0.25, 0.68, 0.3), "yellow": Color(1.0, 0.86, 0.15),
	"white": Color(1.0, 1.0, 1.0), "black": Color(0.24, 0.24, 0.27),
	"purple": Color(0.58, 0.32, 0.8), "orange": Color(1.0, 0.55, 0.12),
}
const FLOWER_TINT := {
	"red": Color(0.92, 0.14, 0.2), "yellow": Color(1.0, 0.85, 0.1),
	"white": Color(1.0, 1.0, 1.0), "purple": Color(0.6, 0.3, 0.85),
}

## The table: its top's radii and height above the floor.
const TOP_RX := 58.0
const TOP_RY := 22.0
const TOP_HEIGHT := 50.0
## Where the chairs go around a table: their floor spots on an ellipse
## (radii), filled in this order (degrees; 90 is toward the viewer). Pulled
## in close: the seats tuck under the tabletop's edge (the room y-sorts the
## pieces, so the front chairs are drawn over it and the back ones behind).
const CHAIR_RX := 70.0
const CHAIR_RY := 32.0
const CHAIR_ORDER := [30.0, 150.0, 210.0, 330.0, 90.0, 270.0]
## Hand nudges (design px, not scaled) for the chairs (CafeTable): the one
## straight in front (90) goes up; the front pair (30, 150) and the back pair
## (210, 330) go up and in toward the table's center. Only the right-hand
## chair of each pair is listed (30, 330); the left one is mirrored.
const CHAIR_NUDGE := {90.0: Vector2(0, -30), 30.0: Vector2(-30, -20), 330.0: Vector2(-30, -20)}


static func ellipse(c: Vector2, rx: float, ry: float, n := 32) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n:
		var a := TAU * k / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func shape(ci: CanvasItem, pts: PackedVector2Array, col: Color, w := 2.0) -> void:
	ci.draw_colored_polygon(pts, col)
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, INK, w, true)


static func line_w(s: float) -> float:
	return maxf(1.5, 2.5 * s)


## A round table on a pedestal, with `chairs` chairs around it (0–6) and a
## vase of `flowers` ("" for none) on top.
static func draw_table(ci: CanvasItem, p: Vector2, s: float, col: Color, chairs := 0, flowers := "") -> void:
	var spots: Array = []
	for k in mini(chairs, CHAIR_ORDER.size()):
		spots.append(CHAIR_ORDER[k])
	for a in spots:  # the chairs behind the table first
		if sin(deg_to_rad(a)) < 0.0:
			draw_chair(ci, p + chair_offset(a, s), s, a)
	draw_table_top(ci, p, s, col)
	if flowers != "":
		draw_vase(ci, p + Vector2(0, -TOP_HEIGHT * s), s, flowers)
	for a in spots:
		if sin(deg_to_rad(a)) >= 0.0:
			draw_chair(ci, p + chair_offset(a, s), s, a)


## Just the table: its pedestal and round top, standing at `p`. (The room's
## tables draw their chairs and vase as separate pieces: CafeTable.)
static func draw_table_top(ci: CanvasItem, p: Vector2, s: float, col: Color) -> void:
	var w := line_w(s)
	var top := p + Vector2(0, -TOP_HEIGHT * s)
	shape(ci, ellipse(p, 22.0 * s, 7.0 * s, 20), METAL, w)
	shape(ci, PackedVector2Array([top + Vector2(-5 * s, 0), top + Vector2(5 * s, 0),
		p + Vector2(5 * s, -3 * s), p + Vector2(-5 * s, -3 * s)]), METAL, w)
	shape(ci, ellipse(top + Vector2(0, 6 * s), TOP_RX * s, TOP_RY * s), col.darkened(0.3), w)
	shape(ci, ellipse(top, TOP_RX * s, TOP_RY * s), col, w)


static func chair_offset(angle: float, s: float) -> Vector2:
	var a := deg_to_rad(angle)
	return Vector2(cos(a) * CHAIR_RX * s, sin(a) * CHAIR_RY * s)


## A chair's nudge (CHAIR_NUDGE), mirrored for the left side.
static func chair_nudge(angle: float) -> Vector2:
	if CHAIR_NUDGE.has(angle):
		return CHAIR_NUDGE[angle]
	var m := fposmod(540.0 - angle, 360.0)  # mirror across the vertical
	if CHAIR_NUDGE.has(m):
		var n: Vector2 = CHAIR_NUDGE[m]
		return Vector2(-n.x, n.y)
	return Vector2.ZERO


## A chair standing at `q`, its back turned away from the table (`angle`:
## the direction from the table, in degrees).
static func draw_chair(ci: CanvasItem, q: Vector2, s: float, angle: float) -> void:
	var w := line_w(s)
	var out := Vector2(cos(deg_to_rad(angle)), sin(deg_to_rad(angle)))
	var seat := q + Vector2(0, -26 * s)
	for dx in [-10.0, 10.0]:
		ci.draw_line(seat + Vector2(dx * s, 2 * s), q + Vector2(dx * s, 0), INK, w)
	var bc := seat + Vector2(out.x * 12 * s, out.y * 4 * s)
	var back := PackedVector2Array([bc + Vector2(-13 * s, 0), bc + Vector2(13 * s, 0),
		bc + Vector2(13 * s, -32 * s), bc + Vector2(-13 * s, -32 * s)])
	var seat_pts := ellipse(seat, 16 * s, 6.5 * s, 20)
	if out.y >= 0.0:  # its back is toward us: drawn over the seat
		shape(ci, seat_pts, WOOD, w)
		shape(ci, back, WOOD.darkened(0.15), w)
	else:
		shape(ci, back, WOOD.darkened(0.15), w)
		shape(ci, seat_pts, WOOD, w)


## A glass vase of flowers standing at `p` (the middle of a tabletop).
static func draw_vase(ci: CanvasItem, p: Vector2, s: float, flowers: String) -> void:
	var w := line_w(s)
	var col: Color = FLOWER_TINT.get(flowers, Color.WHITE)
	var neck := p + Vector2(0, -18 * s)
	var tips := [Vector2(-13, -40), Vector2(0, -47), Vector2(13, -40), Vector2(-6, -33), Vector2(7, -32)]
	for t in tips:
		ci.draw_line(neck, p + t * s, STEM, w)
	shape(ci, PackedVector2Array([p + Vector2(-8 * s, 0), p + Vector2(8 * s, 0),
		p + Vector2(5 * s, -18 * s), p + Vector2(-5 * s, -18 * s)]), GLASS, w)
	for t in tips:
		ci.draw_circle(p + t * s, 6.5 * s, col)
		ci.draw_arc(p + t * s, 6.5 * s, 0, TAU, 16, INK, w * 0.8, true)


## A cart (a placeholder for its art) in `r`, holding what it carries:
## "tables", "chairs" or "flowers".
static func draw_cart(ci: CanvasItem, r: Rect2, kind: String) -> void:
	var body := Rect2(r.position.x + 12, r.end.y - 30, r.size.x - 24, 14)
	var deck := body.position.y
	match kind:
		"tables":
			for k in 3:
				var c: Color = TINT[["red", "blue", "yellow"][k]]
				draw_table(ci, Vector2(r.position.x + r.size.x * (0.25 + 0.25 * k), deck), 0.34, c)
		"chairs":
			for k in 3:
				draw_chair(ci, Vector2(r.position.x + r.size.x * (0.28 + 0.22 * k), deck + 1), 0.62, 270.0)
		"flowers":
			for k in 3:
				var f: String = ["red", "yellow", "purple"][k]
				draw_vase(ci, Vector2(r.position.x + r.size.x * (0.28 + 0.22 * k), deck), 0.75, f)
	ci.draw_rect(body, WOOD)
	ci.draw_rect(body, INK, false, 2.0)
	ci.draw_line(Vector2(body.end.x, body.position.y), Vector2(body.end.x + 8, body.position.y - 22), INK, 3.0)
	for x in [body.position.x + 14, body.end.x - 14]:
		ci.draw_circle(Vector2(x, body.end.y + 4), 7, METAL)
		ci.draw_arc(Vector2(x, body.end.y + 4), 7, 0, TAU, 16, INK, 2.0, true)


## One item as it's drawn in a cart's tile and under the cursor:
## {"kind": "table" | "chairs" | "flowers", "color": …}, standing at `p`.
static func draw_item(ci: CanvasItem, item: Dictionary, p: Vector2, s: float) -> void:
	match item.get("kind", ""):
		"table":
			draw_table(ci, p, s, TINT.get(item.get("color", ""), Color.WHITE))
		"chairs":
			draw_chair(ci, p, s * 1.5, 270.0)
		"flowers":
			draw_vase(ci, p, s * 1.6, item.get("color", ""))
