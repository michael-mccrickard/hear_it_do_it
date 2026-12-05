@tool
extends Node2D
## Draws the town map's ground: one plain color (no streets), so the map
## looks the same in every episode and new places can go anywhere.

@export var size := Vector2(1280, 720):
	set(v): size = v; queue_redraw()
## How far the ground reaches past 0 and size.x (fills the sides of the
## screen once the map is shrunk above the inventory bar).
@export var bleed := 120.0:
	set(v): bleed = v; queue_redraw()
@export var color := Color(0.84, 0.886, 0.77):
	set(v): color = v; queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-bleed, 0, size.x + bleed * 2, size.y), color)
