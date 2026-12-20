class_name CafeDiner
extends Node2D
## Someone sitting at a café table (CafeTables), in a hat and an outfit of
## any color. The node sits at its sort spot in the furniture layer; the
## drawing's feet are at `feet` from it. Head/body NPCs change their face for
## a mood and talk with their talking head; whole-sprite ones (Isabella, Juan)
## use their sit_facing_happy / _sad / _talk_happy / _talk_neutral / _talk_sad poses.

## The hat each one wears: [facing us, at an angle] (files in art/props/worn).
const HATS := {
	"jorge": ["Bowler_hat_facing", "Bowler_hat_isometric"],
	"wine_seller": ["Bowler_hat_facing", "Bowler_hat_isometric"],
	"juan": ["Bowler_hat_facing", "Bowler_hat_isometric"],
	"rosa": ["young_woman_hat_facing", "young_woman_hat_isometric"],
	"lucia": ["young_woman_hat_facing", "young_woman_hat_isometric"],
	"isabella": ["old_woman_hat_facing_top", "old_woman_hat_isometric_top"],
}

## Diners all come out the same size, how tall they look in the pose they sit
## in (sit_facing or sit_isometric), apart from these, a fraction of it: Jorge
## is on the short side.
const SIZE := {"jorge": 0.96}

var who := ""
var height := 150.0
var feet := Vector2.ZERO:
	set(v):
		feet = v
		_place()
var mood := "neutral"
var talking := false
## The sit pose ("sit_facing", "sit_isometric") and whether it's mirrored.
var base := "sit_facing"
var flipped := false
var clothes_color := Color.WHITE
var hat_color := Color.WHITE

var _figure: NpcFigure
var _body: Sprite2D
var _hat: Sprite2D  # a whole-sprite diner's (a figure draws its own)
var _ref_h := 0.0  # the base pose sprite's height: `height` is drawn at its scale


## `facing`: "" (us), or at an angle, toward the "left" or "right".
func _init(speaker: String, h: float, facing := "") -> void:
	who = speaker
	height = h
	if facing != "":
		base = "sit_isometric"
		flipped = facing == "left"  # all NPC art faces right


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if Cast.is_head_body(who):
		_figure = NpcFigure.new()
		_figure.npc = Cast.npc_for(who)
		_figure.tappable = false  # clicks go through hit()
		add_child(_figure)  # sized in _place
		_figure.set_flipped(flipped, true)
	else:
		_body = Sprite2D.new()
		if flipped:  # the hat is its child, so it turns too
			scale.x = -1.0
		add_child(_body)
		_hat = Sprite2D.new()
		_hat.texture = load(NPC_Data.WORN_DIR + _hat_name() + ".png")
		_body.add_child(_hat)
		var ref := Cast.texture(who, base)  # sized by the pose they sit in
		_ref_h = ref.get_height() if ref else 0.0
	for n: CanvasItem in _sprites():
		n.set_meta(HoverNames.META_ID, "")  # no name popups: they go by looks here
	_place()
	_show()
	_dress()


func _sprites() -> Array:
	return find_children("*", "Sprite2D", true, false)


func _place() -> void:
	if _figure:
		_figure.sit_at(feet, height * SIZE.get(who, 1.0), base)
	elif _body:
		_body.position = Vector2(-feet.x if flipped else feet.x, feet.y)


func _hat_name() -> String:
	return HATS[who][0 if base == "sit_facing" else 1]


func _dress() -> void:
	if _figure:
		_figure.set_clothes(clothes_color, clothes_color)
		_figure.set_hat(_hat_name(), hat_color)
	else:
		_hat.modulate = hat_color


func set_mood(m: String) -> void:
	mood = m
	_show()


func set_talking(on: bool) -> void:
	talking = on
	if _figure:
		_figure.set_talking(on)
	else:
		_show()


func _show() -> void:
	if _figure:
		_figure.set_pose(base)
		match mood:
			"happy":
				_figure.set_face("Happy")
			"sad":
				_figure.set_face("Sad", "TalkSad")
			_:
				# Facing us (sit_facing), a quiet neutral face looks straight out.
				if base == "sit_facing" and Cast.data(who).head_sprites.has("NeutralFacing"):
					_figure.set_face("NeutralFacing", "TalkNeutral")
				else:
					_figure.clear_face()
	elif _body:
		var want: Array = [base]
		if talking:
			var talk: String = {"sad": "_talk_sad", "happy": "_talk_happy"}.get(mood, "_talk_neutral")
			want = [base + talk, base]
		elif mood == "happy" or mood == "sad":
			want = [base + "_" + mood, base]
		var d := Cast.data(who)
		for p in want:
			var entry := d.pose_entry(p)
			if entry.is_empty():
				continue
			# Every pose at the base pose's scale (the poses' files differ in height).
			var h = height * SIZE.get(who, 1.0) * Cast.texture(who, p).get_height() / _ref_h
			Cast.dress(_body, who, p, h)
			Outfit.wear(_body, d, entry[0], true, clothes_color, clothes_color)
			_place_hat(d, entry[0])
			break


func _place_hat(d: NPC_Data, pose: String) -> void:
	var fit := d.prop_fit(_hat_name(), pose)
	_hat.position = _body.offset + fit[0]
	_hat.scale = Vector2.ONE * (fit[1] * _body.texture.get_height() / _hat.texture.get_height())
	_hat.flip_h = d.is_flipped(_hat_name())


## A little hop. Only the drawing moves, not the node: the node's y is its
## place in the room's y-sort (just after its chair).
func hop(h: float) -> void:
	Fx.hop(_figure if _figure else _body, h)


## How far `global` is from the diner's middle, as a fraction of their size
## (under 1 = on them; a little generous).
func hit_distance(global: Vector2) -> float:
	var p := to_local(global) - Vector2(-feet.x if scale.x < 0.0 else feet.x, feet.y) + Vector2(0, height * 0.6)
	return maxf(absf(p.x) / (height * 0.28), absf(p.y) / (height * 0.62))


## Fades the whole diner in or out, as one picture: fading the node itself
## would show the body through the head. Not awaited: `secs` is how long.
func fade(to: float, secs: float) -> void:
	var group := CanvasGroup.new()
	var what: Node2D = _figure if _figure else _body
	group.self_modulate.a = 1.0 - to
	add_child(group)
	what.reparent(group, false)
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(group, "self_modulate:a", to, secs)
	t.tween_callback(func():
		if to >= 1.0:
			what.reparent(self, false)
			group.queue_free())
