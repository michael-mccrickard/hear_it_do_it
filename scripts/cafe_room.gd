class_name CafeRoom
extends Node2D
## The café's dining room, drawn in code (design px, 1280x720; cafe.gd adds
## it as the place's backdrop): the back wall, the floor and the nine spots
## for tables, a 3 x 3 grid seen from the front.
##
## Cells are Vector2i(column, row): column 0 left to 2 right (the viewer's
## left and right), row 0 at the back wall to 2 nearest the viewer. "Behind"
## is one row back, "in front of" one row forward. The back row is drawn a
## little smaller and closer together (row_scale, row_spacing). Scale 1 is
## CafeArt's size; the rows are drawn larger than that (row_scale times
## furniture_scale).
##
## hover_cell lights the spot under the mouse while a table is being placed;
## hint_cell pulses the help ladder's level 3 spot. The empty spots' dashed
## outlines show only while show_spots is on (tables being placed or moved).

const NONE := Vector2i(-1, -1)

@export var wall_color := Color(0.96, 0.9, 0.78)
@export var wall_trim_color := Color(0.62, 0.42, 0.25)
@export var wall_bottom := 167.0
@export var floor_color := Color(0.8, 0.65, 0.48)
@export var floor_line_color := Color(0.7, 0.55, 0.39)
@export var window_color := Color(0.78, 0.9, 0.98)
## The grid: x of the middle column, each row's floor y, its column spacing
## and its drawing scale (back row first). Wide enough that two neighboring
## tables with six chairs each don't touch. The back row is as high as it
## can go with its diners' heads, and a hat, below the captions.
@export var grid_center_x := 800.0
@export var row_y: Array[float] = [290.0, 455.0, 640.0]
@export var row_spacing: Array[float] = [313.0, 352.0, 392.0]
@export var row_scale: Array[float] = [1.11, 1.25, 1.39]
## The furniture's size on top of row_scale (the spot markers grow with it).
@export var furniture_scale := 1.5
## Where a table stands relative to its spot's marker (design px): the
## tables and chairs are drawn this much lower; the markers stay put.
@export var furniture_offset := Vector2(0, 35)
## An empty spot's marker (radii at scale 1), and its colors.
@export var spot_rx := 70.0
@export var spot_ry := 27.0
@export var spot_color := Color(1, 1, 1, 0.45)
@export var hover_color := Color(1.0, 0.96, 0.65, 0.6)
@export var hint_color := Color(1.0, 0.82, 0.15)

var hover_cell := NONE:
	set(v):
		if v != hover_cell:
			hover_cell = v
			queue_redraw()
var hint_cell := NONE:
	set(v):
		hint_cell = v
		queue_redraw()
## Whether the empty spots' outlines are drawn (a hint_cell still shows).
var show_spots := true:
	set(v):
		if v != show_spots:
			show_spots = v
			queue_redraw()
## Cells with a table on them (no spot marker drawn there).
var occupied: Array = []:
	set(v):
		occupied = v
		queue_redraw()

var _t := 0.0


func cell_pos(c: Vector2i) -> Vector2:
	return Vector2(grid_center_x + (c.x - 1) * row_spacing[c.y], row_y[c.y])


## Where the table on cell `c` stands (its spot plus furniture_offset).
func furniture_pos(c: Vector2i) -> Vector2:
	return cell_pos(c) + furniture_offset


func cell_scale(c: Vector2i) -> float:
	return row_scale[c.y] * furniture_scale


static func in_grid(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < 3 and c.y >= 0 and c.y < 3


static func all_cells() -> Array:
	var out: Array = []
	for r in 3:
		for c in 3:
			out.append(Vector2i(c, r))
	return out


## The cell whose spot is under `local` (this node's coordinates), or NONE.
## Each spot takes clicks a little beyond its marker.
func cell_at(local: Vector2) -> Vector2i:
	var best := NONE
	var best_d := 1.0
	for c in all_cells():
		var p := cell_pos(c) + Vector2(0, -20 * cell_scale(c))
		var rx := row_spacing[c.y] * 0.48
		var ry := 62.0 * cell_scale(c)
		var d := pow((local.x - p.x) / rx, 2) + pow((local.y - p.y) / ry, 2)
		if d < best_d:
			best_d = d
			best = c
	return best


func _process(delta: float) -> void:
	if hint_cell != NONE:
		_t += delta
		queue_redraw()


func _draw() -> void:
	# Wall and floor (wider than the screen: fit_place leaves margins).
	draw_rect(Rect2(-200, 0, 1680, wall_bottom), wall_color)
	draw_rect(Rect2(-200, wall_bottom - 40, 1680, 40), wall_color.darkened(0.06))
	draw_rect(Rect2(-200, wall_bottom - 44, 1680, 5), wall_trim_color)
	for x in [430.0, 1010.0]:
		var w := Rect2(x - 100, 22, 200, 88)
		draw_rect(w, window_color)
		draw_rect(w, CafeArt.INK, false, 4.0)
		draw_line(Vector2(x, w.position.y), Vector2(x, w.end.y), CafeArt.INK, 3.0)
		draw_line(Vector2(x - 100, w.get_center().y), Vector2(x + 100, w.get_center().y), CafeArt.INK, 3.0)
	draw_rect(Rect2(-200, wall_bottom, 1680, 720 - wall_bottom + 20), floor_color)
	draw_line(Vector2(-200, wall_bottom), Vector2(1480, wall_bottom), CafeArt.INK, 4.0)
	# Floorboards running toward the back wall.
	var vp := Vector2(grid_center_x, -900)
	for k in range(-10, 11):
		var bottom := Vector2(grid_center_x + k * 150.0, 740)
		var t := (wall_bottom - vp.y) / (bottom.y - vp.y)
		draw_line(vp.lerp(bottom, t), bottom, floor_line_color, 2.0)
	# The spots.
	for c in all_cells():
		if (c in occupied or not show_spots) and c != hint_cell:
			continue
		var p := cell_pos(c)
		var s := cell_scale(c)
		var pts := CafeArt.ellipse(p, spot_rx * s, spot_ry * s, 40)
		if c == hint_cell:
			var a := 0.45 + 0.35 * sin(_t * 6.0)
			draw_colored_polygon(pts, Color(hint_color, a))
		elif c == hover_cell:
			draw_colored_polygon(pts, hover_color)
		for k in range(0, 40, 2):  # dashed outline
			draw_line(pts[k], pts[(k + 1) % 40], spot_color, 3.0)
