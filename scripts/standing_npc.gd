class_name StandingNpc
extends Node2D
## A speaking character drawn from heads and bodies (an NpcFigure), in the
## place of a whole-figure Sprite2D: origin at the feet, `height` px tall.
## The owners in their shops, Julia and Gabriel in the café. It takes the things shop.gd and the
## episodes' acts do to an owner's sprite: poses by name, flip_h, hops and
## shakes (Fx, on this node), clicks (hit) and get_rect().

## Who: a Cast speaker id (their NPC folder comes from Cast).
@export var speaker := ""
## Feet to the top of the head, standing.
@export var height := 400.0

## Facing left: mirrored, since all NPC art faces right (Sprite2D's name for it).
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


## Colors the shirt and pants (NpcFigure.set_clothes).
func set_clothes(top := Outfit.AS_DRAWN, bottom := Outfit.AS_DRAWN) -> void:
	_figure.set_clothes(top, bottom)


func set_talking(on: bool) -> void:
	_figure.set_talking(on)


var _talk_serial := 0

## For a line that the next one may cut off: starts talking and returns the
## number to stop it with.
func start_talking() -> int:
	_talk_serial += 1
	set_talking(true)
	return _talk_serial


## Stops talking, unless another line has started since (then false: leave
## their face alone too).
func stop_talking(serial: int) -> bool:
	if serial != _talk_serial:
		return false
	set_talking(false)
	return true


## Fades the whole figure out (awaitable), as one picture: fading the node
## itself would show the body through the head where they overlap.
func fade_out(secs: float) -> void:
	var group := CanvasGroup.new()
	add_child(group)
	_figure.reparent(group, false)
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_property(group, "self_modulate:a", 0.0, secs)
	await t.finished
	visible = false
	_figure.reparent(self, false)
	group.queue_free()


## True if a point on the screen (an event's position) is on the figure,
## while it's showing.
func hit_screen(pos: Vector2) -> bool:
	return is_visible_in_tree() and hit(get_canvas_transform().affine_inverse() * pos)


## True if a global point is on the figure's opaque pixels.
func hit(global: Vector2) -> bool:
	return _figure.is_on(global)


## The figure's box in this node's coordinates, about as wide as its body.
func get_rect() -> Rect2:
	return Rect2(-height * 0.2, -height, height * 0.4, height)
