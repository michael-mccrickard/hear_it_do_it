class_name DanceFigure
extends Node2D
## One dancer in Episode 7's dance test (dance_floor.gd): a head/body NPC drawn
## from its data file (data/npc/<npc>.tres) like NpcFigure, but made for cuts
## on the beat: no dissolves, any head on any body, the origin at the feet,
## and a flip so it can face either way.
##
##   show_pose(body, head, facing)  body or full pose, head ("" keeps the
##                                  current one), facing 1 right / -1 left
##                                  (0 keeps it)
##   set_head(head)                 just the face
##   groove(beat, amount)           the per-frame bounce, sway and nod (0: still),
##                                  plus color (tint, hue_cycle) and size
##
## Feet: bodies on the NPC's standard canvas (the Neutral body's size, as
## Man1's and Wom1's are) are placed by the canvas, so Joy's jump stays in the
## air. A body on a canvas of its own (wom2's art before NORMALIZE) is placed
## by its own feet: the middle of the lowest opaque pixels. Head spots are the
## data file's (from the body sprite's center), as in the Sprite Manager.

## The NPC's folder in art/npc/ (and its data file).
@export var npc := "man1"
## Which way the art's pointing, giving and handshake arm goes: 1 right, -1 left.
## Man1's goes right; Wom1's and Wom2's go left.
@export var art_dir := 1
## On-screen height of the SideNeutral body (neck to feet). Sets the scale, so
## the three NPCs come out the same size whatever their art's resolution.
@export var body_height := 255.0
## How much the beat squashes a grooving figure (fraction of its height).
## Kept small: a strong squash is a "dip", used sparingly.
@export var squash := 0.012
## How deep a dip goes (the floor's "dip" fx: one strong squash on a beat).
@export var dip_depth := 0.05
## How far the head nods down on the beat (screen px), while grooving. Off:
## with the sway it read as a jerk. The head's smooth side-to-side tilt stays.
@export var nod_px := 0.0

## Bodies with no saved head spot on this NPC (wom2 has none on Neutral and
## SidePoint yet) are drawn as these instead.
const STAND_INS := {"SidePoint": "Point", "Neutral": "SideNeutral"}

var body := ""
var head := "Neutral"
## The way the pointing arm goes on screen: 1 right, -1 left.
var facing := 1
## Where the feet stand (the floor moves this for slides), and how high a hop
## has lifted them.
var home := Vector2.ZERO
var lift := 0.0
## Grows from 0 when the dancer pops on (the floor tweens it).
var pop := 1.0
## Sway phase offset, so the three don't lean in lockstep.
var phase := 0.0
## Extra shake (screen px), decays on its own.
var shake := 0.0
## A held crouch (fraction of height; the floor's "crouch" / "rise").
var crouch := 0.0
## The beat of the last dip (the floor sets it).
var dip_beat := -1000.0
## Color: the art is multiplied by `tint` (white stays as drawn; the white
## clothes take the color, the black lines stay black). `hue_cycle` (0..1)
## blends in a color that runs round the color wheel, two bars a turn.
var tint := Color.WHITE
var hue_cycle := 0.0
## Size (1 = normal), scaled about the feet (size_pivot 0) or about the
## figure's middle (1, for growing huge and fading out).
var size := 1.0
var size_pivot := 0.0
## Opacity of the whole figure, drawn as one picture (a CanvasGroup), so the
## head and body don't show through each other as it fades.
var fade := 1.0
## Turning (radians) about the figure's middle: flips, spins, and PI for
## standing on its head.
var spin := 0.0

var _data: NPC_Data
var _scale := 1.0
var _ref_size := Vector2.ZERO
var _ref_feet := Vector2.ZERO
var _feet_cache := {}
var _full := false
var _group: CanvasGroup  # the figure drawn as one picture, for fading
var _flip: Node2D   # left/right about the feet
var _rig: Node2D    # the art, scaled; origin at the feet
var _body: Sprite2D
var _bob: Node2D    # the head's pivot (its center), for the nod and tilt
var _head: Sprite2D
var _head_spot := Vector2.ZERO


func _ready() -> void:
	_data = NPC_Data.for_npc(npc)
	if _data == null:
		push_error("DanceFigure: no data file for '%s'" % npc)
		return
	_group = CanvasGroup.new()
	add_child(_group)
	_flip = Node2D.new()
	_group.add_child(_flip)
	_rig = Node2D.new()
	_flip.add_child(_rig)
	_body = Sprite2D.new()
	_rig.add_child(_body)
	_bob = Node2D.new()
	_rig.add_child(_bob)
	_head = Sprite2D.new()
	_bob.add_child(_head)
	var neutral := _body_texture("Neutral")
	if neutral:
		_ref_size = neutral.get_size()
		_ref_feet = _feet(neutral)
	var side := _body_texture("SideNeutral")
	if side == null:
		side = neutral
	if side:
		var img := _image(side)
		_scale = body_height / maxf(1.0, float(img.get_used_rect().size.y))
	_rig.scale = Vector2(_scale, _scale)
	show_pose("SideNeutral" if body == "" else body, head, facing)


## A body (or full) pose with a head, facing 1 (right) or -1 (left).
func show_pose(new_body: String, new_head := "", new_facing := 0) -> void:
	if _data == null:
		return
	if new_facing != 0:
		facing = new_facing
	if new_head != "" and _data.head_sprites.has(new_head):
		head = new_head
	var b := new_body
	if _data.body_sprites.has(b) and not _data.has_head_offset("Neutral", b) and STAND_INS.has(b):
		b = STAND_INS[b]
	var tex := _body_texture(b)
	_full = false
	if tex == null:
		var path: String = _data.full_sprites.get(b, "")
		if path == "":
			push_warning("DanceFigure %s: no body or full pose '%s'" % [npc, new_body])
			return
		tex = load(path)
		_full = true
	body = b
	_body.texture = tex
	var feet := _ref_feet if tex.get_size() == _ref_size else _feet(tex)
	_body.position = tex.get_size() / 2.0 - feet
	_flip.scale.x = 1.0 if facing == art_dir else -1.0
	_update_head()


func set_head(new_head: String) -> void:
	if _data and _data.head_sprites.has(new_head):
		head = new_head
		_update_head()


func is_full() -> bool:
	return _full


func _update_head() -> void:
	_head.visible = not _full
	if _full:
		return
	_head.texture = _data.head_texture(head)
	_head.scale = Vector2.ONE * _data.head_scale(head, body)
	_head_spot = _body.position + _data.head_offset(head, body)
	_bob.position = _head_spot


## Called every frame by the floor. `beat` is the song position in beats.
## The bounce, sway and nod scale with `amount` (0..1, the floor's
## "groove" / "still"); at 0 the dancer stands still.
func groove(beat: float, amount: float, sway := 0.035, tilt := 0.07) -> void:
	var frac := beat - floorf(beat)
	var pulse := exp(-frac * 7.0) * amount  # a kick on the beat that dies away
	var dip := exp(-(beat - dip_beat) * 6.0) * dip_depth if beat >= dip_beat else 0.0
	var sq := squash * pulse + dip + crouch
	var jitter := Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	shake = maxf(0.0, shake - 0.6)
	var middle := Vector2(0, -body_height * 0.8 * size_pivot)
	# Turning about the middle: keep that point where it is as the figure turns.
	var center := Vector2(0, -body_height * 0.65 * size * maxf(pop, 0.001))
	position = home + Vector2(0, -lift) + jitter + middle * (1.0 - size) \
		+ (center - center.rotated(spin))
	rotation = sway * amount * sin(PI * beat + phase) + spin
	scale = Vector2.ONE * maxf(pop * size, 0.001)
	var c := tint
	if hue_cycle > 0.0:
		var wheel := Color.from_hsv(fposmod(beat / 8.0 + phase * 0.15, 1.0), 0.55, 1.0)
		c = c.lerp(wheel, hue_cycle)
	_flip.modulate = c
	_group.self_modulate.a = fade
	_rig.scale = Vector2(_scale * (1.0 + 0.6 * sq), _scale * (1.0 - sq))
	_bob.position = _head_spot + Vector2(0, nod_px / _scale * pulse)
	_bob.rotation = tilt * amount * sin(PI * beat + phase + 0.6)


func _body_texture(pose: String) -> Texture2D:
	var path: String = _data.body_sprites.get(pose, "")
	return load(path) if path != "" else null


func _image(tex: Texture2D) -> Image:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	return img


## The middle of the lowest opaque pixels (the shoes), in the texture's pixels.
func _feet(tex: Texture2D) -> Vector2:
	var key := tex.resource_path
	if _feet_cache.has(key):
		return _feet_cache[key]
	var img := _image(tex)
	var used := img.get_used_rect()
	var strip_h := maxi(2, int(used.size.y * 0.05))
	var strip := img.get_region(Rect2i(used.position.x, used.end.y - strip_h, used.size.x, strip_h))
	var r := strip.get_used_rect()
	var at := Vector2(used.position.x + r.position.x + r.size.x / 2.0, used.end.y)
	_feet_cache[key] = at
	return at
