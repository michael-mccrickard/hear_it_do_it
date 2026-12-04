class_name Clothes
extends RefCounted
## Episode 4's shirts and dresses. Each is one white sprite (art/props/shirt.png,
## art/props/dress_white.png) tinted with `modulate`; a shirt's size is only
## how big it's drawn. An item is named by a key: "shirt:red:m", "dress:blue".

const SHIRT := preload("res://art/props/shirt.png")
const DRESS := preload("res://art/props/dress_white.png")

## The modulate tint for each color (black stays a little light so the
## outline still reads).
const TINT := {
	"orange": Color(1.0, 0.55, 0.12),
	"purple": Color(0.58, 0.32, 0.8),
	"black": Color(0.24, 0.24, 0.27),
	"white": Color(1.0, 1.0, 1.0),
	"gray": Color(0.62, 0.62, 0.64),
	"blue": Color(0.22, 0.42, 0.92),
	"red": Color(0.9, 0.16, 0.18),
	"yellow": Color(1.0, 0.86, 0.15),
}
## How tall each shirt size is drawn on the rack, as a share of a large one.
const SIZE_SCALE := {"s": 0.62, "m": 0.8, "l": 1.0}


static func key(item: String, color: String, size := "") -> String:
	return "%s:%s" % [item, color] if item == "dress" else "%s:%s:%s" % [item, color, size]


## {item, color, size} from a key.
static func parse(k: String) -> Dictionary:
	var p := k.split(":")
	return {"item": p[0], "color": p[1], "size": p[2] if p.size() > 2 else ""}


static func texture(k: String) -> Texture2D:
	return DRESS if k.begins_with("dress") else SHIRT


static func tint(k: String) -> Color:
	return TINT[parse(k)["color"]]


## A sprite of the item, hanging from its origin (top center), `height`
## design pixels tall for a large shirt or a dress (smaller shirt sizes are
## scaled down from that).
static func make_sprite(k: String, height: float, hanging := true) -> Sprite2D:
	var info := parse(k)
	var tex := texture(k)
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.modulate = TINT[info["color"]]
	var h := height
	if info["item"] == "shirt":
		h *= SIZE_SCALE[info["size"]]
	s.offset = Vector2(0, (1.0 if hanging else -1.0) * tex.get_height() / 2.0)
	s.scale = Vector2.ONE * (h / tex.get_height())
	s.set_meta("item_key", k)
	return s
