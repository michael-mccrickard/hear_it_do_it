class_name Items
extends RefCounted
## Everything that can sit on the stand's counter and go in a crate, by item
## id: its art and how to draw it. Episode 1 uses banana / apple / orange;
## Episode 2 adds the colored ones; Episode 3 the cake toppings. An episode says which of these are on
## its counter (DeliveryStory.counter_items).

const TEXTURES := {
	# The Accept version: drawn to rest on an open palm (the Hand marker).
	"banana": preload("res://art/props/BananaAccept_prop.png"),
	"apple": preload("res://art/props/RedApple_prop.png"),
	"orange": preload("res://art/props/Orange_prop.png"),
	# Placeholder: the red apple recolored (art/props/GreenApple_prop.png).
	"apple_green": preload("res://art/props/GreenApple_prop.png"),
	"pepper_red": preload("res://art/props/pepper_red.png"),
	"pepper_green": preload("res://art/props/pepper_green.png"),
	"pepper_yellow": preload("res://art/props/pepper_yellow.png"),
	# Episode 3: the cake toppings.
	"strawberry": preload("res://art/props/Fruit_Sprites_0004_Strawberry.png"),
	"cherry": preload("res://art/props/Fruit_Sprites_0000_Cherry.png"),
	"lemon": preload("res://art/props/Fruit_Sprites_0002_Lemon.png"),
	"pear": preload("res://art/props/Fruit_Sprites_0003_GreenPear.png"),
}
## Items whose art may not exist yet: the first path that exists is used.
## Episode 3's stand sells strawberries by the box and cherries by the bag.
const LOOSE := {
	"strawberry_box": ["res://art/props/strawberry_box.png", "res://art/props/Fruit_Sprites_0004_Strawberry.png"],
	"cherry_bag": ["res://art/props/cherry_bag.png", "res://art/props/Fruit_Sprites_0000_Cherry.png"],
}
static var _loaded := {}
## Art that sits high in its frame, nudged down (in counter pixels) to rest
## on the surface.
const Y_NUDGE := {}
## How tall an item is drawn, in fruit-node units: the 35-px fruit sprites
## are drawn at their own size, larger art is scaled down to this.
const HEIGHT := 36.0


static func texture(id: String) -> Texture2D:
	if TEXTURES.has(id):
		return TEXTURES[id]
	if not _loaded.has(id):
		for p in LOOSE[id]:
			if ResourceLoader.exists(p):
				_loaded[id] = load(p)
				break
	return _loaded[id]


static func y_nudge(id: String) -> float:
	return Y_NUDGE.get(id, 0.0)


## Scale for the item's sprite inside a fruit node (1 for the small pixel art).
static func sprite_scale(id: String) -> float:
	var h: float = texture(id).get_height()
	return 1.0 if h <= 64.0 else HEIGHT / h


## Pixel art stays crisp; larger painted art is smoothed.
static func filter(id: String) -> CanvasItem.TextureFilter:
	return CanvasItem.TEXTURE_FILTER_NEAREST if texture(id).get_height() <= 64 \
		else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## Sets up a Sprite2D to show an item.
static func dress(s: Sprite2D, id: String) -> void:
	s.texture = texture(id)
	s.texture_filter = filter(id)
	s.scale = Vector2.ONE * sprite_scale(id)
