class_name ClinicSupplies
extends RefCounted
## Episode 7's supplies, drawn in code until there's art (the supply tiles in
## the bar): ice pack, bandage, small bandage, crutch, water, tea, hot water
## bottle, thermometer (ClinicPhrases.ITEMS).

const INK := Color(0.2, 0.18, 0.16)


## Draws `item` centered on `c`, about `s` px tall, on `ci`.
static func draw_item(ci: CanvasItem, item: String, c: Vector2, s: float) -> void:
	var u := s / 100.0
	match item:
		"hielo":
			var bag := _round_rect(Rect2(c + Vector2(-38, -30) * u, Vector2(76, 66) * u), 18 * u)
			ci.draw_colored_polygon(bag, Color(0.55, 0.78, 0.95))
			ci.draw_polyline(_closed(bag), INK, 2.5, true)
			ci.draw_rect(Rect2(c + Vector2(-12, -44) * u, Vector2(24, 16) * u), Color(0.3, 0.5, 0.8))
			for p in [Vector2(-18, -8), Vector2(6, -12), Vector2(-6, 12), Vector2(16, 10)]:
				ci.draw_rect(Rect2(c + p * u, Vector2(14, 14) * u), Color(0.95, 0.98, 1.0))
		"venda":
			ci.draw_rect(Rect2(c + Vector2(10, 8) * u, Vector2(36, 18) * u), Color(0.97, 0.94, 0.86))
			ci.draw_circle(c + Vector2(-6, 0) * u, 34 * u, Color(0.97, 0.94, 0.86))
			ci.draw_arc(c + Vector2(-6, 0) * u, 34 * u, 0, TAU, 32, INK, 2.5, true)
			ci.draw_circle(c + Vector2(-6, 0) * u, 12 * u, Color(0.85, 0.8, 0.7))
			ci.draw_arc(c + Vector2(-6, 0) * u, 12 * u, 0, TAU, 20, INK, 2.0, true)
			ci.draw_arc(c + Vector2(-6, 0) * u, 23 * u, 0, TAU, 28, Color(0.8, 0.75, 0.65), 1.5, true)
		"curita":
			var xf := Transform2D(-0.5, c)
			var band := _round_rect(Rect2(Vector2(-44, -14) * u, Vector2(88, 28) * u), 14 * u)
			ci.draw_set_transform_matrix(xf)
			ci.draw_colored_polygon(band, Color(0.93, 0.76, 0.6))
			ci.draw_polyline(_closed(band), INK, 2.5, true)
			ci.draw_rect(Rect2(Vector2(-14, -11) * u, Vector2(28, 22) * u), Color(0.98, 0.92, 0.85))
			for x in [-30, -22, 22, 30]:
				ci.draw_circle(Vector2(x, 0) * u, 2 * u, Color(0.75, 0.55, 0.4))
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		"muleta":
			var col := Color(0.62, 0.64, 0.68)
			ci.draw_line(c + Vector2(-6, -42) * u, c + Vector2(4, 44) * u, col, 7 * u)
			ci.draw_line(c + Vector2(10, -42) * u, c + Vector2(4, 44) * u, col, 7 * u)
			ci.draw_line(c + Vector2(-16, -44) * u, c + Vector2(20, -44) * u, Color(0.3, 0.3, 0.32), 10 * u)
			ci.draw_line(c + Vector2(-6, -6) * u, c + Vector2(12, -6) * u, Color(0.3, 0.3, 0.32), 8 * u)
			ci.draw_circle(c + Vector2(4, 46) * u, 6 * u, Color(0.3, 0.3, 0.32))
		"agua":
			var glass := PackedVector2Array([c + Vector2(-26, -40) * u, c + Vector2(26, -40) * u, c + Vector2(19, 40) * u, c + Vector2(-19, 40) * u])
			var water := PackedVector2Array([c + Vector2(-23, -16) * u, c + Vector2(23, -16) * u, c + Vector2(19, 40) * u, c + Vector2(-19, 40) * u])
			ci.draw_colored_polygon(glass, Color(0.92, 0.97, 1.0))
			ci.draw_colored_polygon(water, Color(0.55, 0.8, 0.98))
			ci.draw_polyline(_closed(glass), INK, 2.5, true)
		"te":
			ci.draw_colored_polygon(_ellipse(c + Vector2(0, 30) * u, Vector2(44, 10) * u), Color(0.9, 0.9, 0.9))
			var cup := PackedVector2Array([c + Vector2(-30, -16) * u, c + Vector2(30, -16) * u, c + Vector2(22, 26) * u, c + Vector2(-22, 26) * u])
			ci.draw_colored_polygon(cup, Color.WHITE)
			ci.draw_polyline(_closed(cup), INK, 2.5, true)
			ci.draw_arc(c + Vector2(34, 2) * u, 10 * u, -PI / 2, PI / 2, 12, INK, 3.0 * u, true)
			ci.draw_colored_polygon(_ellipse(c + Vector2(0, -16) * u, Vector2(30, 6) * u), Color(0.7, 0.45, 0.2))
			ci.draw_line(c + Vector2(8, -18) * u, c + Vector2(14, -40) * u, INK, 1.5)
			ci.draw_rect(Rect2(c + Vector2(10, -48) * u, Vector2(12, 10) * u), Color(0.95, 0.75, 0.2))
		"bolsa":
			var bag := _round_rect(Rect2(c + Vector2(-34, -28) * u, Vector2(68, 70) * u), 22 * u)
			ci.draw_colored_polygon(bag, Color(0.88, 0.28, 0.25))
			ci.draw_polyline(_closed(bag), INK, 2.5, true)
			ci.draw_rect(Rect2(c + Vector2(-10, -42) * u, Vector2(20, 16) * u), Color(0.95, 0.85, 0.3))
			for k in 3:
				ci.draw_line(c + Vector2(-18, -6 + k * 14) * u, c + Vector2(18, -6 + k * 14) * u, Color(0.7, 0.18, 0.16), 2.0)
		"termometro":
			ci.draw_line(c + Vector2(-26, 30) * u, c + Vector2(26, -30) * u, Color(0.95, 0.95, 0.97), 14 * u)
			ci.draw_line(c + Vector2(-26, 30) * u, c + Vector2(26, -30) * u, INK, 2.0)
			ci.draw_line(c + Vector2(-26, 30) * u, c + Vector2(4, -4) * u, Color(0.9, 0.15, 0.15), 5 * u)
			ci.draw_circle(c + Vector2(-28, 32) * u, 10 * u, Color(0.9, 0.15, 0.15))


static func _ellipse(c: Vector2, r: Vector2, n := 24) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		out.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	return out


static func _round_rect(r: Rect2, rad: float, n := 6) -> PackedVector2Array:
	var out := PackedVector2Array()
	var corners := [[r.position + Vector2(rad, rad), PI], [Vector2(r.end.x - rad, r.position.y + rad), 1.5 * PI],
		[r.end - Vector2(rad, rad), 0.0], [Vector2(r.position.x + rad, r.end.y - rad), 0.5 * PI]]
	for cr in corners:
		for i in n + 1:
			var a: float = cr[1] + (PI / 2.0) * i / n
			out.append(cr[0] + Vector2(cos(a), sin(a)) * rad)
	return out


static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out
