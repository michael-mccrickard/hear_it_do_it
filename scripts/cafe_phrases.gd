class_name CafePhrases
extends RefCounted
## Episode 5's command pieces, generated (not typed into phrases.gd), the way
## OrderPhrases makes Episode 4's order phrases. Each command is two pieces
## played back to back (Episode5Story.play_joined): what to do with which
## thing, then where.
##
##   e5_put_t_red          "Pon la mesa roja"              (+ a where piece)
##   e5_mov_t_red          "Mueve la mesa roja"            (+ a where piece)
##   e5_put_f_yellow       "Pon las flores amarillas"      (+ e5_on_…)
##   e5_put_c4             "Pon cuatro sillas"             (+ e5_on_…)
##   e5_rel2_right_green   "a la derecha de la mesa verde."
##   e5_center             "en el centro."
##   e5_on_red             "en la mesa roja."
##   e5_no                 "No..."  (the overrule's lead-in, before a move)
##
## The first pieces are voiced with a trailing comma (each speaker's entries
## in tools/elevenlabs_performance.json) so they don't fall in pitch as if
## the sentence had ended; the captions show the plain text.
##
## Left and right are the viewer's; "behind" is toward the back wall and "in
## front of" toward the camera (CafeRoom's grid).

const TABLE_COLORS := ["red", "blue", "green", "yellow", "white", "black", "purple", "orange"]
const FLOWER_COLORS := ["red", "yellow", "white", "purple"]
const DIRS := ["right", "left", "behind", "front"]
const CHAIR_COUNTS := [4, 5, 6]

## Feminine forms (mesa, flores): [singular, plural]. Episode 4's words.
const COLOR_ES := {
	"red": ["roja", "rojas"], "blue": ["azul", "azules"], "green": ["verde", "verdes"],
	"yellow": ["amarilla", "amarillas"], "white": ["blanca", "blancas"],
	"black": ["negra", "negras"], "purple": ["morada", "moradas"],
	"orange": ["anaranjada", "anaranjadas"],
	"pink": ["rosada", "rosadas"],  # Episode 6's ninth table only (not in TABLE_COLORS)
}
const DIR_ES := {"right": "a la derecha de", "left": "a la izquierda de", "behind": "detrás de", "front": "delante de"}
const DIR_EN := {"right": "to the right of", "left": "to the left of", "behind": "behind", "front": "in front of"}
const COUNT_ES := {4: "cuatro", 5: "cinco", 6: "seis"}
const COUNT_EN := {4: "four", 5: "five", 6: "six"}


## The first piece of a command: an action and its object.
static func put_table(color: String) -> String:
	return "e5_put_t_" + color

static func move_table(color: String) -> String:
	return "e5_mov_t_" + color

static func put_flowers(color: String) -> String:
	return "e5_put_f_" + color

static func put_chairs(n: int) -> String:
	return "e5_put_c%d" % n


## The second piece: where.
static func next_to(dir: String, color: String) -> String:
	return "e5_rel2_%s_%s" % [dir, color]

static func at_table(color: String) -> String:
	return "e5_on_" + color

const CENTER := "e5_center"
const NO := "e5_no"


## The first pieces (voiced with a trailing comma).
static func first_piece_ids() -> Array:
	var out: Array = []
	for c in TABLE_COLORS:
		out.append(put_table(c))
		out.append(move_table(c))
	for f in FLOWER_COLORS:
		out.append(put_flowers(f))
	for n in CHAIR_COUNTS:
		out.append(put_chairs(n))
	return out


## Every command piece (each of Julia and Gabriel records them all).
static func all_ids() -> Array:
	var out := first_piece_ids()
	for d in DIRS:
		for c in TABLE_COLORS:
			out.append(next_to(d, c))
	for c in TABLE_COLORS:
		out.append(at_table(c))
	out.append(CENTER)
	out.append(NO)
	return out


static func is_cafe_id(id: String) -> bool:
	return id.begins_with("e5_") and id in all_ids()


## The text of a piece in a language ("" if `id` isn't one).
static func text(lang: String, id: String) -> String:
	if not id.begins_with("e5_"):
		return ""
	var es := lang == "es"
	var p := id.trim_prefix("e5_")
	if p == "center":
		return "en el centro." if es else "in the center."
	if p == "no":
		return "No..."
	if p.begins_with("put_t_") and COLOR_ES.has(p.trim_prefix("put_t_")):
		var c := p.trim_prefix("put_t_")
		return ("Pon la mesa %s" % COLOR_ES[c][0]) if es else ("Put the %s table" % c)
	if p.begins_with("mov_t_") and COLOR_ES.has(p.trim_prefix("mov_t_")):
		var c := p.trim_prefix("mov_t_")
		return ("Mueve la mesa %s" % COLOR_ES[c][0]) if es else ("Move the %s table" % c)
	if p.begins_with("put_f_") and COLOR_ES.has(p.trim_prefix("put_f_")):
		var c := p.trim_prefix("put_f_")
		return ("Pon las flores %s" % COLOR_ES[c][1]) if es else ("Put the %s flowers" % c)
	if p.begins_with("put_c"):
		var n := int(p.trim_prefix("put_c"))
		if COUNT_ES.has(n):
			return ("Pon %s sillas" % COUNT_ES[n]) if es else ("Put %s chairs" % COUNT_EN[n])
	if p.begins_with("on_") and COLOR_ES.has(p.trim_prefix("on_")):
		var c := p.trim_prefix("on_")
		return ("en la mesa %s." % COLOR_ES[c][0]) if es else ("at the %s table." % c)
	if p.begins_with("rel2_"):
		var parts := p.trim_prefix("rel2_").split("_")
		if parts.size() == 2 and DIR_ES.has(parts[0]) and COLOR_ES.has(parts[1]):
			if es:
				return "%s la mesa %s." % [DIR_ES[parts[0]], COLOR_ES[parts[1]][0]]
			return "%s the %s table." % [DIR_EN[parts[0]], parts[1]]
	return ""
