class_name ClinicSupplies
extends RefCounted
## Episode 7's remedies: the pictures for the supply tiles in the bar and for
## what a patient holds in the exam room (ClinicPhrases.ITEMS). Cut from
## art/ui/clinic_remedies.jpeg.

const ART := {
	"hielo": "ice_pack", "venda": "bandage", "curita": "adhesive_bandage", "muleta": "crutch",
	"agua": "water", "bolsa": "hot_water_bottle", "termometro": "thermometer",
	"medicina": "medicine", "aspirina": "aspirin", "gotas": "drops",
}


## Kept loaded: a texture let go right after a draw call shows as a white box.
static var _textures := {}


static func texture(item: String) -> Texture2D:
	if not _textures.has(item):
		_textures[item] = load("res://art/props/clinic_%s.png" % ART[item])
	return _textures[item]


## Draws `item` centered on `c`, `s` px tall, on `ci`.
static func draw_item(ci: CanvasItem, item: String, c: Vector2, s: float) -> void:
	ci.draw_texture_rect(texture(item), Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s)), false)
