class_name OrderPhrases
extends RefCounted
## Episode 4's order phrases: every combination of quantity, item, color and
## (for shirts) size, each in a plain form ("Dos camisas rojas medianas.") and
## a final form for the end of an order ("y dos camisas rojas medianas.").
## Generated here instead of typed out in Phrases.TEXT: 96 phrases, 192 clips
## per language, all in Julia's voice (audio/<lang>/dress_owner/<id>.mp3).
##
## Ids: e4_op_<item>_<qty>_<color>[_<size>][_y]
##   e4_op_shirt_2_red_m      "Dos camisas rojas medianas."
##   e4_op_dress_1_black_y    "y un vestido negro."

const ITEMS := ["shirt", "dress"]
const COLORS := ["orange", "purple", "black", "white", "gray", "blue", "red", "yellow"]
const SIZES := ["s", "m", "l"]
const MAX_QTY := 3

## Spanish color adjectives: [feminine singular, feminine plural, masculine
## singular, masculine plural] (camisa is feminine, vestido masculine).
const COLOR_ES := {
	"orange": ["anaranjada", "anaranjadas", "anaranjado", "anaranjados"],
	"purple": ["morada", "moradas", "morado", "morados"],
	"black": ["negra", "negras", "negro", "negros"],
	"white": ["blanca", "blancas", "blanco", "blancos"],
	"gray": ["gris", "grises", "gris", "grises"],
	"blue": ["azul", "azules", "azul", "azules"],
	"red": ["roja", "rojas", "rojo", "rojos"],
	"yellow": ["amarilla", "amarillas", "amarillo", "amarillos"],
}
## Shirt sizes, feminine (camisa): [singular, plural].
const SIZE_ES := {"s": ["pequeña", "pequeñas"], "m": ["mediana", "medianas"], "l": ["grande", "grandes"]}
const QTY_ES := {
	"shirt": ["una", "dos", "tres"],
	"dress": ["un", "dos", "tres"],
}
const NOUN_ES := {"shirt": ["camisa", "camisas"], "dress": ["vestido", "vestidos"]}

const COLOR_EN := {
	"orange": "orange", "purple": "purple", "black": "black", "white": "white",
	"gray": "gray", "blue": "blue", "red": "red", "yellow": "yellow",
}
const SIZE_EN := {"s": "small", "m": "medium", "l": "large"}
const QTY_EN := ["one", "two", "three"]
const NOUN_EN := {"shirt": ["shirt", "shirts"], "dress": ["dress", "dresses"]}


## The clip id for one phrase. `size` is "" for a dress.
static func id_for(item: String, qty: int, color: String, size: String, final := false) -> String:
	var id := "e4_op_%s_%d_%s" % [item, qty, color]
	if item == "shirt":
		id += "_" + size
	if final:
		id += "_y"
	return id


## Every order phrase clip id (plain and final).
static func all_ids() -> Array:
	var out: Array = []
	for item in ITEMS:
		for q in range(1, MAX_QTY + 1):
			for c in COLORS:
				var sizes: Array = SIZES if item == "shirt" else [""]
				for s in sizes:
					out.append(id_for(item, q, c, s, false))
					out.append(id_for(item, q, c, s, true))
	return out


static func is_order_id(id: String) -> bool:
	return id.begins_with("e4_op_")


## The text of an order phrase clip in a language ("" if `id` isn't one).
static func text(lang: String, id: String) -> String:
	if not is_order_id(id):
		return ""
	var final := id.ends_with("_y")
	var parts := id.trim_prefix("e4_op_").trim_suffix("_y").split("_")
	if parts.size() < 3:
		return ""
	var item: String = parts[0]
	var qty := int(parts[1])
	var color: String = parts[2]
	var size: String = parts[3] if parts.size() > 3 else ""
	var plural := qty > 1
	var body := ""
	if lang == "es":
		var c: Array = COLOR_ES[color]
		var adj: String = c[(1 if plural else 0) + (2 if item == "dress" else 0)]
		body = "%s %s %s" % [QTY_ES[item][qty - 1], NOUN_ES[item][1 if plural else 0], adj]
		if item == "shirt":
			body += " " + SIZE_ES[size][1 if plural else 0]
		return ("y " + body + ".") if final else (body.substr(0, 1).to_upper() + body.substr(1) + ".")
	var words: Array = [QTY_EN[qty - 1]]
	if item == "shirt":
		words.append(SIZE_EN[size])
	words.append(COLOR_EN[color])
	words.append(NOUN_EN[item][1 if plural else 0])
	body = " ".join(PackedStringArray(words))
	return ("and " + body + ".") if final else (body.substr(0, 1).to_upper() + body.substr(1) + ".")
