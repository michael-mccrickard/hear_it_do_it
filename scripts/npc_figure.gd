class_name NpcFigure
extends Node2D
## A head/body NPC on screen: Jorge and Rosa at the stand, Jorge at the post
## office, Rosa at the contest, Rosa and Jorge as Episode 6 customers. The art,
## head offsets and prop offsets come from the NPC's data file,
## data/npc/<npc>.tres (NPC_Data, edited with the Sprite Manager).
##
##   set_pose(name)     a named pose (its data file's poses): body, head and
##                      talking head, cross-dissolved from the last one. A
##                      pose whose body is a full sprite (Distressed) shows no
##                      head. A pose on the Joy body settles back to "waiting"
##                      on its own (joy_hold_s, and once the line ends).
##   set_face(head)     just the face: the head (e.g. "Angry") on the current
##                      pose's body, with its talking head (NPC_Data.TALK_HEAD,
##                      or a second argument); a later set_pose, or
##                      clear_face(), goes back to the pose's own heads. A head
##                      with no saved spot on that body gets a warning (it's
##                      drawn at the Neutral head's spot).
##   set_clothes(top, bottom)  colors the shirt and pants (Outfit), in every
##                      pose that has clothes seeds; no arguments: as drawn
##   set_hat(prop, color)  a hat (art/props/worn, by file name without the
##                      extension) tinted `color`, placed by the data file
##                      (NPC_Data.worn_place); "" takes it off. It follows
##                      the head; a full-sprite pose shows none.
##   set_talking(on)    the talking head while a line plays (callers wrap
##                      their lines in it)
##   set_flipped(on)    faces left (all NPC art faces right)
##   hand_position()    where handed things land (the Hand marker)
##   stand_at(feet, h)  sizes and places the figure by its feet and height
##   appear()           fades in
##   tapped             a click on the figure (TapArea)
##
## Nodes: Figure (Body, Head), FigureOld (the same, for the dissolve), Hand and
## TapArea. A scene can author them (the produce store and post office do, to
## place the Hand and tap area by hand); any that are missing are built here.
## A built Hand sits at the NPC's Accept prop offset; a built TapArea covers
## most of the body canvas. The origin is the body canvas's top left; the
## canvas is the size of the NPC's Neutral body (256 x 256 for Man1 and Wom1).

signal tapped
signal _talking_stopped

## Poses come from the NPC's data file (NPC_Data.poses: pose name -> [body,
## closed-mouth head, talking head]). An NPC with none gets defaults
## (_default_poses): "waiting" on the Neutral body, and each full sprite as a
## pose of its own name in snake case ("SitProfile" -> "sit_profile").

## The NPC's folder in art/npc/ (and its data file's name).
@export var npc := "man1"
## Build a TapArea when the scene has none (off for figures whose clicks are
## handled by their owner, like Episode 6's customers).
@export var tappable := true
@export var dissolve_time := 0.15
## A pose on the Joy body ("pleased", "joy") holds at least this long, and
## until any line they're saying has finished; then the character goes back
## to "waiting" (neutral) on their own.
@export var joy_hold_s := 1.0
@export var fade_time := 0.4

## [low, high]: a standing pose drawn shorter or taller than this many times
## the "waiting" pose's height is scaled into the range, about the feet, so
## the character doesn't grow or shrink from pose to pose (Jorge's profile is
## 5% taller than his front). []: every pose as its art is. Set it before the
## figure is added to the tree.
var even: Array = []
## With `even`: the standing profile ("reading") is drawn exactly as tall as the
## front view with this head ("Sad"; "": the "waiting" pose's own), so turning to
## walk and back doesn't change their height. Set it before the pose.
var even_face := ""

var pose := ""
## True while facing left, mirrored from the art (see set_flipped).
var flipped := false
## The body canvas size, from the Neutral body.
var canvas := Vector2(256, 256)

var _figure: Node2D
var _body: Sprite2D
var _head: Sprite2D
var _old: Node2D
var _old_body: Sprite2D
var _old_head: Sprite2D
var _hand: Marker2D
var _poses: Dictionary
var _data: NPC_Data
var _pose_serial := 0
var _talking := false
## set_face's [resting head, talking head], or [] for the pose's own.
var _face: Array = []
## set_clothes' colors.
var _top := Outfit.AS_DRAWN
var _bottom := Outfit.AS_DRAWN
var _hat := ""
var _hat_sprite: Sprite2D
var _old_hat: Sprite2D


func _ready() -> void:
	_data = NPC_Data.for_npc(npc)
	if _data == null:
		push_error("NpcFigure: no data file for '%s' (data/npc/%s.tres)" % [npc, npc])
		return
	_poses = _data.poses if not _data.poses.is_empty() else _default_poses()
	var base := _data.pose_texture("Neutral", false)  # the Neutral body (the canvas heads are placed on)
	if base == null and not _poses.is_empty():
		base = _data.pose_texture(_poses.values()[0][0])
	if base:
		canvas = base.get_size()
	_build_nodes()
	_old.modulate.a = 0.0
	if has_pose("waiting"):
		set_pose("waiting", true)
	elif not _poses.is_empty():
		set_pose(_poses.keys()[0], true)


## The figure's nodes: the scene's where it has them, the rest built here.
func _build_nodes() -> void:
	_figure = _part("Figure")
	_body = _sprite(_figure, "Body")
	_head = _sprite(_figure, "Head")
	_hat_sprite = _sprite(_figure, "Hat")
	_hat_sprite.visible = false
	_old = _part("FigureOld")
	_old_body = _sprite(_old, "Body")
	_old_head = _sprite(_old, "Head")
	_old_hat = _sprite(_old, "Hat")
	_old_hat.visible = false
	_hand = get_node_or_null("Hand")
	if _hand == null:
		_hand = Marker2D.new()
		_hand.name = "Hand"
		_hand.position = canvas / 2.0 + _data.prop_offset("Accept")
		add_child(_hand)
	var tap: Area2D = get_node_or_null("TapArea")
	if tap == null and tappable:
		tap = Area2D.new()
		tap.name = "TapArea"
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = canvas * Vector2(0.43, 0.94)
		cs.shape = shape
		cs.position = canvas / 2.0 + Vector2(0, canvas.y * 0.03)
		tap.add_child(cs)
		add_child(tap)
	if tap:
		tap.input_event.connect(_on_tap_input)


func _part(part_name: String) -> Node2D:
	var n: Node2D = get_node_or_null(part_name)
	if n == null:
		n = Node2D.new()
		n.name = part_name
		add_child(n)
	return n


func _sprite(parent: Node2D, sprite_name: String) -> Sprite2D:
	var s: Sprite2D = parent.get_node_or_null(sprite_name)
	if s == null:
		s = Sprite2D.new()
		s.name = sprite_name
		parent.add_child(s)
	if sprite_name == "Body":
		s.centered = false  # the canvas's top left at the origin
	return s


## Poses for an NPC whose data file has none.
func _default_poses() -> Dictionary:
	var out := {}
	if _data.body_sprites.has("Neutral"):
		var talk := "TalkNeutral" if _data.head_sprites.has("TalkNeutral") else "Neutral"
		out["waiting"] = ["Neutral", "Neutral", talk]
	for p in _data.full_sprites:
		out[String(p).to_snake_case()] = [p, "", ""]
	return out


## Sizes and places the figure: feet at `feet` (in the parent's coordinates),
## `height` px from there to the top of the head in the pose `sized_by`. The
## other poses keep that scale. An NPC whose data has size_by_canvas (Man1,
## Wom1) is sized by the body canvas, its bottom edge at the feet, unless
## `drawn`: then `height` is the drawn height for them too.
func stand_at(feet: Vector2, height: float, sized_by := "waiting", drawn := false) -> void:
	var px := canvas.y
	var foot := canvas.y
	if drawn or not _data.size_by_canvas:
		px = _data.drawn_height(sized_by)
		foot = _data.feet_y()
		if px <= 0.0:
			px = canvas.y
	scale = Vector2.ONE * (height / px)
	position = feet - Vector2(canvas.x / 2.0, foot) * scale


## Like stand_at, but `height` is how tall the seated pose `pose` looks
## (NPC_Data.visible_height), so diners of every kind come out the same size.
## The feet stay where stand_at puts them.
func sit_at(feet: Vector2, height: float, pose := "sit_facing") -> void:
	var px := _data.visible_height(pose)
	if px <= 0.0:
		stand_at(feet, height, pose)
		return
	var foot := canvas.y if _data.size_by_canvas else _data.feet_y()
	scale = Vector2.ONE * (height / px)
	position = feet - Vector2(canvas.x / 2.0, foot) * scale


## True if a point (global coordinates) is on the figure's opaque pixels.
func is_on(global: Vector2) -> bool:
	for s: Sprite2D in [_body, _head, _hat_sprite]:
		if s.visible and s.texture:
			var p := s.to_local(global)
			if s.get_rect().has_point(p) and s.is_pixel_opaque(p):
				return true
	return false


func hand_position() -> Vector2:
	return _hand.global_position


func has_pose(p: String) -> bool:
	return _poses.has(_resolve(p))


## A pose name through NPC_Data.ALIASES ("neutral" is "waiting").
func _resolve(p: String) -> String:
	return p if _poses.has(p) else NPC_Data.ALIASES.get(p, p)


func set_pose(new_pose: String, instant := false) -> void:
	new_pose = _resolve(new_pose)
	if not has_pose(new_pose):
		return
	if new_pose == pose:
		if not _face.is_empty():
			clear_face(instant)
		return
	if not instant and pose != "" and visible:
		_snapshot()
		create_tween().tween_property(_old, "modulate:a", 0.0, dissolve_time)
	pose = new_pose
	_face = []
	_pose_serial += 1
	var p: Array = _poses[pose]
	var full := _data.entry_is_full(p)
	_body.texture = _data.entry_texture(p)
	# A full sprite is drawn on the body canvas too: if its size differs,
	# centered, with the bottom of the image on the line the feet stand on.
	_body.position = Vector2.ZERO
	if full and _body.texture and _body.texture.get_size() != canvas:
		var sz := _body.texture.get_size()
		_body.position = Vector2((canvas.x - sz.x) / 2.0, _data.feet_y() - sz.y)
	_orient(_figure, flipped)
	_dress()
	_update_head()
	if p[0] == "Joy":
		_settle_after_joy(_pose_serial)


## Colors the clothes, in this pose and the ones after it: the top (shirt,
## jacket), the bottom (pants). Outfit.AS_DRAWN leaves one the way it's drawn.
func set_clothes(top := Outfit.AS_DRAWN, bottom := Outfit.AS_DRAWN) -> void:
	_top = top
	_bottom = bottom
	if pose != "":
		_dress()


func set_hat(prop: String, color := Color.WHITE) -> void:
	_hat = prop
	_hat_sprite.texture = load(NPC_Data.WORN_DIR + prop + ".png") if prop != "" else null
	_hat_sprite.modulate = color
	if pose != "":
		_update_head()


func _dress() -> void:
	var p: Array = _poses[pose]
	Outfit.wear(_body, _data, p[0], _data.entry_is_full(p), _top, _bottom)


## Shows `head` (a head sprite's name: "Angry", "Sad"...) on the current pose's
## body, keeping the body. While talking it shows `talk`, or, if that's "",
## the head's talking head (NPC_Data.TALK_HEAD; the head itself if this NPC
## doesn't have that one). Lasts until the next set_pose or clear_face.
## Warns, and changes nothing, if the NPC has no such head or the pose is a
## full sprite; warns if the head has no saved spot on this body (it's drawn
## at the Neutral head's spot: set one in the Sprite Manager).
func set_face(head: String, talk := "", instant := false) -> void:
	if head == "":
		clear_face(instant)
		return
	if pose == "":
		return
	var body: String = _poses[pose][0]
	if not _data.head_sprites.has(head):
		push_warning("NpcFigure %s: no head '%s'" % [npc, head])
		return
	if _data.entry_is_full(_poses[pose]):
		push_warning("NpcFigure %s: pose '%s' is a full sprite, no face to change" % [npc, pose])
		return
	if talk == "":
		talk = NPC_Data.TALK_HEAD.get(head, "TalkNeutral")
	if not _data.head_sprites.has(talk):
		talk = head
	if _face == [head, talk]:
		return
	if not _data.has_head_offset(head, body):
		push_warning("NpcFigure %s: head '%s' has no saved spot on body '%s' (using the Neutral head's)" % [npc, head, body])
	_dissolve(instant)
	_face = [head, talk]
	_update_head()


## Back to the current pose's own heads.
func clear_face(instant := false) -> void:
	if _face.is_empty():
		return
	_dissolve(instant)
	_face = []
	_update_head()


func _dissolve(instant: bool) -> void:
	if not instant and pose != "" and visible:
		_snapshot()
		create_tween().tween_property(_old, "modulate:a", 0.0, dissolve_time)


## Copies the current picture into FigureOld, fully shown, to fade out.
func _snapshot() -> void:
	_old_body.texture = _body.texture
	_old_body.position = _body.position
	_old_body.material = _body.material
	_old_head.texture = _head.texture
	_old_head.position = _head.position
	_old_head.scale = _head.scale
	_old_head.visible = _head.visible
	_old_hat.texture = _hat_sprite.texture
	_old_hat.position = _hat_sprite.position
	_old_hat.scale = _hat_sprite.scale
	_old_hat.flip_h = _hat_sprite.flip_h
	_old_hat.visible = _hat_sprite.visible
	_old_hat.modulate = _hat_sprite.modulate
	_orient(_old, flipped)
	_old.modulate.a = 1.0


## After joy_hold_s and once any line has finished, back to neutral, unless
## the pose has changed since.
func _settle_after_joy(serial: int) -> void:
	await get_tree().create_timer(joy_hold_s, false).timeout
	while _talking and serial == _pose_serial:
		await _talking_stopped
	if serial == _pose_serial:
		set_pose("waiting")


## Faces the figure left (true) or right, the way the art is drawn (false).
func set_flipped(on: bool, instant := false) -> void:
	if on == flipped:
		return
	if not instant and pose != "" and visible:
		_snapshot()
		create_tween().tween_property(_old, "modulate:a", 0.0, dissolve_time)
	flipped = on
	_orient(_figure, flipped)
	# The Hand marker (where handed fruit lands) mirrors with the figure.
	_hand.position.x = canvas.x - _hand.position.x


## Draws a figure node facing right, as drawn (false), or mirrored to face left
## (true), at the current pose's size (see `even`).
func _orient(f: Node2D, mirror: bool) -> void:
	if even.is_empty():
		f.position.x = canvas.x if mirror else 0.0
		f.scale.x = -1.0 if mirror else 1.0
		return
	var k := _even_scale()
	f.scale = Vector2(-k if mirror else k, k)
	f.position = Vector2(canvas.x / 2.0 * (1.0 + k if mirror else 1.0 - k), _data.feet_y() * (1.0 - k))


## The current pose's scale that keeps its height within `even`.
func _even_scale() -> float:
	if pose == "" or pose.begins_with("sit"):
		return 1.0
	var h := _data.drawn_height(pose)
	var full := _data.drawn_height("waiting")
	if h <= 0.0 or full <= 0.0:
		return 1.0
	if pose == "reading":
		var front := _data.head_height(even_face) if even_face != "" else 0.0
		return (front if front > 0.0 else full) / h
	return clampf(h / full, even[0], even[1]) * full / h


func set_talking(on: bool) -> void:
	_talking = on
	_update_head()
	if not on:
		_talking_stopped.emit()


## Fades in from invisible (awaitable).
func appear() -> void:
	modulate.a = 0.0
	visible = true
	var t := create_tween()
	t.tween_property(self, "modulate:a", 1.0, fade_time)
	await t.finished


func _update_head() -> void:
	if pose == "":
		return
	var p: Array = _poses[pose]
	# A full sprite (head included, e.g. "distressed") has no head.
	_head.visible = p[1] != "" and not _data.entry_is_full(p)
	_hat_sprite.visible = _head.visible and _hat != ""
	if not _head.visible:
		return
	var heads: Array = _face if not _face.is_empty() else [p[1], p[2]]
	var head: String = heads[1] if _talking else heads[0]
	_head.texture = _data.head_texture(head)
	_head.position = canvas / 2.0 + _data.head_offset(head, p[0])
	_head.scale = Vector2.ONE * _data.head_scale(head, p[0])
	if _hat != "":
		var at: Array = _data.worn_place(_hat, _hat_sprite.texture, head, p[0])
		_hat_sprite.position = canvas / 2.0 + at[0]
		_hat_sprite.scale = Vector2.ONE * (at[1] / _hat_sprite.texture.get_height())
		_hat_sprite.flip_h = _data.is_flipped(_hat)


func _on_tap_input(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tapped.emit()
