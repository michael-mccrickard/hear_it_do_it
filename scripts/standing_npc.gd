class_name StandingNpc
extends Node2D
## A speaking character drawn from heads and bodies (an NpcFigure), in the
## place of a whole-figure Sprite2D: origin at the feet, `height` px tall.
## Carlos in the beverage store. It takes the things shop.gd and the
## episodes' acts do to an owner's sprite: poses by name, flip_h, hops and
## shakes (Fx, on this node), clicks (hit) and get_rect().

## Who: a Cast speaker id (their NPC folder comes from Cast).
@export var speaker := ""
## Feet to the top of the head, standing.
@export var height := 400.0

## Turned the other way from the art (Sprite2D's name for it).
var flip_h := false:
	set(v):
		flip_h = v
		if _figure:
			_figure.set_flipped(v)

var _figure: NpcFigure


func _ready() -> void:
	_figure = NpcFigure.new()
	_figure.npc = Cast.npc_for(speaker)
	_figure.tappable = false  # clicks go through hit()
	add_child(_figure)
	_figure.stand_at(Vector2.ZERO, height)
	if flip_h:
		_figure.set_flipped(true, true)


## A pose by name ("neutral", "happy", "distressed", "introducing"...).
func set_pose(pose: String) -> void:
	_figure.set_pose(pose)


## Just the face, on the pose's body (NpcFigure.set_face).
func set_face(head: String, talk := "") -> void:
	_figure.set_face(head, talk)


func set_talking(on: bool) -> void:
	_figure.set_talking(on)


## True if a global point is on the figure's opaque pixels.
func hit(global: Vector2) -> bool:
	return _figure.is_on(global)


## The figure's box in this node's coordinates, about as wide as its body.
func get_rect() -> Rect2:
	return Rect2(-height * 0.2, -height, height * 0.4, height)
