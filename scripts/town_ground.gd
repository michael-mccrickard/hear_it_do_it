@tool
extends Node2D
## Draws the town map's ground: grass, two crossing roads with sidewalks and
## dashed center lines (the vertical one can stop at the crossroads:
## road_below). Every value is an export so the layout can be tuned
## in the inspector.

@export var size := Vector2(1280, 720):
	set(v): size = v; queue_redraw()
## Top and bottom edge of the horizontal road.
@export var road_y := Vector2(352, 412):
	set(v): road_y = v; queue_redraw()
## Left and right edge of the vertical road.
@export var road_x := Vector2(610, 670):
	set(v): road_x = v; queue_redraw()
## False when something stands on the vertical road below the crossroads
## (Episode 2's park): the road then ends at the crossroads.
@export var road_below := true:
	set(v): road_below = v; queue_redraw()
## False when something stands on the vertical road above the crossroads
## (Episode 4's post office): the road then starts at the crossroads.
@export var road_above := true:
	set(v): road_above = v; queue_redraw()
## How far the grass and the horizontal road reach past 0 and size.x (fills
## the sides of the screen once the map is shrunk above the inventory bar).
@export var bleed := 120.0:
	set(v): bleed = v; queue_redraw()
@export var sidewalk_width := 10.0:
	set(v): sidewalk_width = v; queue_redraw()
@export var grass_color := Color(0.84, 0.886, 0.77):
	set(v): grass_color = v; queue_redraw()
@export var sidewalk_color := Color(0.925, 0.91, 0.87):
	set(v): sidewalk_color = v; queue_redraw()
@export var road_color := Color(0.59, 0.59, 0.61):
	set(v): road_color = v; queue_redraw()
@export var dash_color := Color(0.96, 0.94, 0.86):
	set(v): dash_color = v; queue_redraw()
@export var dash_length := 30.0:
	set(v): dash_length = v; queue_redraw()
@export var dash_gap := 30.0:
	set(v): dash_gap = v; queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-bleed, 0, size.x + bleed * 2, size.y), grass_color)
	var sw := sidewalk_width
	draw_rect(Rect2(-bleed, road_y.x - sw, size.x + bleed * 2, road_y.y - road_y.x + sw * 2), sidewalk_color)
	var v_end := size.y if road_below else road_y.y + sw
	var v_start := 0.0 if road_above else road_y.x - sw
	draw_rect(Rect2(road_x.x - sw, v_start, road_x.y - road_x.x + sw * 2, v_end - v_start), sidewalk_color)
	draw_rect(Rect2(-bleed, road_y.x, size.x + bleed * 2, road_y.y - road_y.x), road_color)
	var road_start := v_start + (0.0 if road_above else sw)
	draw_rect(Rect2(road_x.x, road_start, road_x.y - road_x.x, v_end - (0.0 if road_below else sw) - road_start), road_color)

	var mid_y := (road_y.x + road_y.y) / 2.0
	var mid_x := (road_x.x + road_x.y) / 2.0
	var step := dash_length + dash_gap
	var x := -ceilf(bleed / step) * step
	while x < size.x + bleed:
		if x + dash_length < road_x.x - sw or x > road_x.y + sw:
			draw_rect(Rect2(x, mid_y - 1.5, dash_length, 3), dash_color)
		x += step
	var y := 0.0
	while y < size.y:
		if (road_above and y + dash_length < road_y.x - sw) or (road_below and y > road_y.y + sw):
			draw_rect(Rect2(mid_x - 1.5, y, 3, dash_length), dash_color)
		y += step
