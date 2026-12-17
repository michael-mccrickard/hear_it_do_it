class_name Cafe6Phrases
extends RefCounted
## Episode 6's generated pieces (not typed into phrases.gd), the way
## CafePhrases makes Episode 5's commands. Ids start "e6p_"; Phrases.text()
## comes here for them. Every piece is joined to others when it's said
## (Episode6Story.play_joined), captioned as one line.
##
## Callers (all five record all of these):
##   e6p_i_cafe_mid        "un café,"            an item in the middle of a list
##   e6p_i_cafe_fin        "y un café."          the last item of a list
##   e6p_i_cafe_solo       "un café."            an item alone
##   e6p_i2_cafe_mid …     "dos cafés,"          two of an item (PLURAL items only)
##   e6p_t_1130            "A las once y media." a pickup time
## Julia:
##   e6p_for_rosa          "Es para Rosa."       whose order the tray is
##   e6p_esta              "Está"                + Episode 5's "en la mesa roja."
##   e6p_esta_mesa         "Está en la mesa"     + Episode 5's "a la derecha de la mesa verde."
## Julia in the dining room (CafeTables), each command two or three pieces:
##   e6p_take_cerveza_all  "Lleva las cervezas"  + e6p_to_red "a la mesa roja."
##   e6p_take_sopa         "Lleva la sopa"       + e6p_in_m_red "al hombre de rojo."
##   e6p_take_sopa + e6p_inl_m_red "al hombre de rojo" + e6p_hat_green "con el
##       sombrero verde."
## Gabriel (the kitchen). An order is a list of 2–4 items, drinks first:
## "Un té grande con limón, una tostada y un sándwich sin tomate."
##   e6p_k_te_big_lead     "Un té grande"        the first item, its modifiers or "y …" next
##   e6p_k_te_big_comma    "Un té grande,"       the first item, more items next
##   e6p_k_te_big_plain    "Un té grande."       the whole order (mouseover only)
##   e6p_k_tostada_mlead   "una tostada"         a middle item, its modifiers or "y …" next
##   e6p_k_tostada_mcomma  "una tostada,"        a middle item, more items next
##   e6p_k_tostada_ylead   "y una tostada"       the last item, its modifiers next
##   e6p_k_tostada_yplain  "y una tostada."      the last item, the end
##   e6p_m_con_limon_mid   "con limón,"          a modifier, more to come
##   e6p_m_con_limon_fin   "con limón."          the last modifier
##   e6p_m_sin_azucar_mid  "sin azúcar,"
##   e6p_m_hot_fin         "caliente."           (food heated)
## Gabriel's corrections at the bell: "No," (e6_no) + one of these + a modifier:
##   e6p_the_te            "El té"               + "con limón." → "No, el té con limón."
##   e6p_the_te_big        "El té grande."       → "No, el té grande."
##
## Lead pieces ("Quiero", "Un té grande", "Está en la mesa") are voiced with a
## trailing comma or none in tools/elevenlabs_performance.json so they don't
## fall in pitch; the captions show the plain text.

## The menu, in tablet order (4 x 3).
const ITEMS := ["cafe", "cerveza", "te", "chocolate", "jugo", "agua",
	"medialuna", "tostada", "sandwich", "sopa", "ensalada", "pastel"]
const DRINKS := ["cafe", "cerveza", "te", "chocolate", "jugo", "agua"]
const HOT := ["cafe", "te", "chocolate", "sopa", "medialuna", "tostada"]
## Items a caller can order two of ("dos medialunas").
const PLURAL := ["cafe", "te", "jugo", "medialuna", "tostada", "sandwich"]
const PRICES := {
	"cafe": 4, "cerveza": 5, "te": 4, "chocolate": 6, "jugo": 5, "agua": 4,
	"medialuna": 4, "tostada": 5, "sandwich": 8, "sopa": 7, "ensalada": 9, "pastel": 6,
}
## [singular with article, plural with "dos"] in Spanish, and [a/an …, two …]
## in English. Feminine nouns are marked for "frío / fría".
const ITEM_ES := {
	"cafe": ["un café", "dos cafés"], "cerveza": ["una cerveza", ""],
	"te": ["un té", "dos tés"], "chocolate": ["un chocolate caliente", ""],
	"jugo": ["un jugo de naranja", "dos jugos de naranja"], "agua": ["un agua", ""],
	"medialuna": ["una medialuna", "dos medialunas"], "tostada": ["una tostada", "dos tostadas"],
	"sandwich": ["un sándwich", "dos sándwiches"], "sopa": ["una sopa", ""],
	"ensalada": ["una ensalada", ""], "pastel": ["un pastel", ""],
}
const ITEM_EN := {
	"cafe": ["a coffee", "two coffees"], "cerveza": ["a beer", ""],
	"te": ["a tea", "two teas"], "chocolate": ["a hot chocolate", ""],
	"jugo": ["an orange juice", "two orange juices"], "agua": ["a water", ""],
	"medialuna": ["a croissant", "two croissants"], "tostada": ["a piece of toast", "two pieces of toast"],
	"sandwich": ["a sandwich", "two sandwiches"], "sopa": ["a soup", ""],
	"ensalada": ["a salad", ""], "pastel": ["a piece of cake", ""],
}
const FEMININE := ["cerveza", "medialuna", "tostada", "sopa", "ensalada"]

## Pickup times, minutes after midnight: 10:30 to 4:30 by half hours.
const START_TIME := 600  # the clock during the calls: 10:00
static func times() -> Array:
	var out: Array = []
	for m in range(630, 990 + 1, 30):
		out.append(m)
	return out

const HOURS_ES := {1: "la una", 2: "las dos", 3: "las tres", 4: "las cuatro", 10: "las diez",
	11: "las once", 12: "las doce"}
const HOURS_EN := {1: "one", 2: "two", 3: "three", 4: "four", 10: "ten", 11: "eleven", 12: "twelve"}

## Kitchen add-ons: Spanish, English.
## (Ids have no "_": piece ids are split on it. "crema" is whipped cream, no
## longer on any item; "cremacafe" is coffee creamer.)
const ADDONS := ["leche", "azucar", "hielo", "limon", "cremacafe", "mantequilla", "mermelada",
	"jamon", "tomate", "lechuga", "pollo", "cebolla", "aguacate", "malvaviscos"]
const ADDON_ES := {"leche": "leche", "azucar": "azúcar", "hielo": "hielo", "limon": "limón",
	"crema": "crema", "cremacafe": "crema para café", "mantequilla": "mantequilla", "mermelada": "mermelada", "jamon": "jamón",
	"queso": "queso", "tomate": "tomate", "lechuga": "lechuga", "pollo": "pollo", "cebolla": "cebolla",
	"aguacate": "aguacate", "malvaviscos": "malvaviscos", "hot": "caliente"}
const ADDON_EN := {"leche": "milk", "azucar": "sugar", "hielo": "ice", "limon": "lemon",
	"crema": "whipped cream", "cremacafe": "creamer", "mantequilla": "butter", "mermelada": "jam", "jamon": "ham",
	"queso": "cheese", "tomate": "tomato", "lechuga": "lettuce", "pollo": "chicken", "cebolla": "onions",
	"aguacate": "avocado", "malvaviscos": "marshmallows", "hot": "heated"}

## Composite items: the ones the kitchen configures (the configuration
## overlay, CafeConfig). "base" is the default configuration, "options" the
## configurable parts, shown round the item, checked when they're in the base.
## "hot" is the microwave. Every other menu item is fixed: clicking it puts it
## straight on the tray. (The salad will be configurable later.)
const COMPOSITE := {
	"agua": {"base": ["agua"], "options": ["hielo", "limon"]},
	"te": {"base": ["te"], "options": ["limon", "azucar", "leche"]},
	"cafe": {"base": ["cafe"], "options": ["azucar", "cremacafe", "leche"]},
	"tostada": {"base": ["tostada"], "options": ["mantequilla", "mermelada"]},
	"sandwich": {"base": ["pan", "lechuga", "tomate", "jamon"],
		"options": ["lechuga", "tomate", "jamon", "pollo", "cebolla", "aguacate", "hot"]},
	"chocolate": {"base": ["chocolate"], "options": ["malvaviscos"]},
}

## What the kitchen can do to an item, from COMPOSITE: "con" add-ons (options
## not in the base), "sin" add-ons (options in the base) and whether it can be
## heated ("hot"). A fixed item has none.
static func mods(id: String) -> Dictionary:
	if not COMPOSITE.has(id):
		return {"con": [], "sin": [], "hot": false}
	var c: Dictionary = COMPOSITE[id]
	var con: Array = []
	var sin: Array = []
	for o in c["options"]:
		if o == "hot":
			continue
		if o in c["base"]:
			sin.append(o)
		else:
			con.append(o)
	return {"con": con, "sin": sin, "hot": "hot" in c["options"]}

const SIZES := ["small", "big"]

## The five callers (speaker folders).
const CALLERS := ["rosa", "jorge", "wine_seller", "maria", "lucia"]

## A character's name in a language (Lucía is Lucy in English): UiText's.
static func name_of(speaker: String, lang: String) -> String:
	return UiText.t(Cast.name_id(speaker), lang)


# --- ids ----------------------------------------------------------------------------------

## A caller's item piece: `qty` 1 or 2, `form` "mid" / "fin" / "solo".
static func item(id: String, qty: int, form: String) -> String:
	return "e6p_i%s_%s_%s" % ["2" if qty == 2 else "", id, form]

static func time(m: int) -> String:
	return "e6p_t_%d%02d" % [hour12(m), m % 60]

## A diner's mix-up: "Pedí una tostada," + "no un pastel." (any item).
static func ordered(id: String) -> String:
	return "e6p_ordered_" + id

static func not_item(id: String) -> String:
	return "e6p_not_" + id

static func for_name(caller: String) -> String:
	return "e6p_for_" + caller

## Julia's dining room pieces (the three kinds of command).
const SERVE_DRINKS := ["cerveza", "cafe", "agua", "jugo"]
const SERVE_ES := {"cerveza": "las cervezas", "cafe": "los cafés", "agua": "las aguas", "jugo": "los jugos"}
const SERVE_EN := {"cerveza": "the beers", "cafe": "the coffees", "agua": "the waters", "jugo": "the juices"}
## Colors as nouns and for a hat ("de rojo", "el sombrero rojo").
const COLOR_ES := {"red": "rojo", "blue": "azul", "green": "verde", "yellow": "amarillo",
	"white": "blanco", "black": "negro", "purple": "morado", "orange": "anaranjado"}

static func take_all(drink: String) -> String:
	return "e6p_take_%s_all" % drink

static func take(id: String) -> String:
	return "e6p_take_" + id

static func to_table(color: String) -> String:
	return "e6p_to_" + color

## "al hombre de rojo": `last` if the sentence ends there. gender "m" / "f".
static func to_person(gender: String, color: String, last: bool) -> String:
	return "e6p_%s_%s_%s" % ["in" if last else "inl", gender, color]

static func with_hat(color: String) -> String:
	return "e6p_hat_" + color

## Every dining room piece: `foods`, outfit and hat `colors`, `tables`' colors.
static func serve_ids(foods: Array, colors: Array, table_colors: Array) -> Array:
	var out: Array = SERVE_DRINKS.map(take_all) + foods.map(take) + table_colors.map(to_table)
	for g in ["m", "f"]:
		for c in colors:
			out += [to_person(g, c, true), to_person(g, c, false)]
	return out + colors.map(with_hat)


static func _serve_text(es: bool, p: String) -> String:
	var w := p.split("_")
	match w[0]:
		"take":
			if w.size() == 3:
				return ("Lleva " + SERVE_ES[w[1]]) if es else ("Take " + SERVE_EN[w[1]])
			var the := _the_text(es, w[1])
			return ("Lleva " if es else "Take ") + the.substr(0, 1).to_lower() + the.substr(1)
		"to":
			return ("a la mesa %s." % CafePhrases.COLOR_ES[w[1]][0]) if es else ("to the %s table." % w[1])
		"in", "inl":
			var s: String
			if es:
				s = ("al hombre de " if w[1] == "m" else "a la mujer de ") + COLOR_ES[w[2]]
			else:
				s = ("to the man in " if w[1] == "m" else "to the woman in ") + w[2]
			return s + ("." if w[0] == "in" else "")
		"hat":
			return ("con el sombrero %s." % COLOR_ES[w[1]]) if es else ("with the %s hat." % w[1])
	return ""


const ESTA := "e6p_esta"
const ESTA_MESA := "e6p_esta_mesa"

## A kitchen item piece: `form` "lead" / "plain" / "ylead" / "yplain"; size
## "small" / "big" for drinks, "" for food.
static func k_item(id: String, size: String, form: String) -> String:
	if size == "":
		return "e6p_k_%s_%s" % [id, form]
	return "e6p_k_%s_%s_%s" % [id, size, form]

## A modifier piece: kind "con" / "sin" (+ an add-on) or "hot"; form "mid" / "fin".
static func mod(kind: String, addon: String, form: String) -> String:
	if kind == "hot":
		return "e6p_m_hot_" + form
	return "e6p_m_%s_%s_%s" % [kind, addon, form]

## Gabriel's correction pieces: "El té" (+ a modifier), or with a size, "El té grande."
static func the_item(id: String, size := "") -> String:
	if size == "":
		return "e6p_the_" + id
	return "e6p_the_%s_%s" % [id, size]

## The kitchen item forms (k_item), by where the item is in the order.
const K_FORMS := ["lead", "comma", "plain", "mlead", "mcomma", "ylead", "yplain"]


## An item's or add-on's name with no article ("café con leche", "azúcar"),
## for the labels under the tablet and kitchen pictures.
static func label(lang: String, kind: String) -> String:
	var es := lang == "es"
	if ITEM_ES.has(kind):
		var w: String = (ITEM_ES if es else ITEM_EN)[kind][0]
		for art in ["una ", "un ", "a piece of ", "an ", "a "]:
			if w.begins_with(art):
				return w.trim_prefix(art)
		return w
	if ADDON_ES.has(kind):
		return (ADDON_ES if es else ADDON_EN)[kind]
	return ""


## A drink's size word, agreeing with it: "pequeño" / "pequeña" / "grande",
## "small" / "big".
static func size_word(lang: String, id: String, size: String) -> String:
	if lang != "es":
		return "big" if size == "big" else "small"
	if size == "big":
		return "grande"
	return "pequeña" if id in ["agua", "cerveza"] else "pequeño"


static func hour12(m: int) -> int:
	var h := (m / 60) % 12
	return 12 if h == 0 else h

## "11:30"
static func clock_text(m: int) -> String:
	return "%d:%02d" % [hour12(m), m % 60]


# --- who records what -----------------------------------------------------------------------

static func caller_ids() -> Array:
	var out: Array = []
	for id in ITEMS:
		for f in ["mid", "fin", "solo"]:
			out.append(item(id, 1, f))
			if id in PLURAL:
				out.append(item(id, 2, f))
	for m in times():
		out.append(time(m))
	return out


static func julia_ids() -> Array:
	var out: Array = [ESTA, ESTA_MESA]
	for c in CALLERS:
		out.append(for_name(c))
	return out


## Gabriel's pieces. `forms` is {item: [k_item forms]}: which forms each item
## can be said in, worked out from the kitchen's ramp (Episode6Story.k_forms),
## so pieces no order can use aren't recorded.
static func gabe_ids(forms: Dictionary) -> Array:
	var out: Array = []
	for id in ITEMS:
		for f in forms.get(id, []):
			if id in DRINKS:
				for sz in SIZES:
					out.append(k_item(id, sz, f))
			else:
				out.append(k_item(id, "", f))
	# Modifiers: "con" the options that aren't in the default, "sin" the ones
	# that are, in both forms; the corrections can need either kind of any
	# option (an unasked addition gets "sin …"), so every "fin" too.
	var mod_ids := {}
	for id in COMPOSITE:
		var c: Dictionary = COMPOSITE[id]
		for o in c["options"]:
			if o == "hot":
				continue
			mod_ids[mod("sin" if o in c["base"] else "con", o, "mid")] = true
			mod_ids[mod("con", o, "fin")] = true
			mod_ids[mod("sin", o, "fin")] = true
		if forms.has(id):
			out.append(the_item(id))
	out += mod_ids.keys()
	out.append(mod("hot", "", "mid"))
	out.append(mod("hot", "", "fin"))
	for id in DRINKS:
		if forms.has(id):
			for sz in SIZES:
				out.append(the_item(id, sz))
	return out


## Pieces voiced with a trailing comma (lead pieces).
static func lead_ids() -> Array:
	var out: Array = [ESTA, ESTA_MESA]
	for id in ITEMS:
		for f in ["lead", "mlead", "ylead"]:
			if id in DRINKS:
				for sz in SIZES:
					out.append(k_item(id, sz, f))
			else:
				out.append(k_item(id, "", f))
		if COMPOSITE.has(id):
			out.append(the_item(id))
	return out


# --- text -------------------------------------------------------------------------------

static func _cap(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1)


## The text of a piece in a language ("" if `id` isn't one).
static func text(lang: String, id: String) -> String:
	if not id.begins_with("e6p_"):
		return ""
	var es := lang == "es"
	var p := id.trim_prefix("e6p_")
	if p.get_slice("_", 0) in ["take", "to", "in", "inl", "hat"]:
		return _serve_text(es, p)
	if p == "esta":
		return "Está" if es else "They're"
	if p == "esta_mesa":
		return "Está en la mesa" if es else "They're at the table"
	if p.begins_with("ordered_") and ITEM_ES.has(p.trim_prefix("ordered_")):
		var oid := p.trim_prefix("ordered_")
		return ("Pedí %s," % ITEM_ES[oid][0]) if es else ("I ordered %s," % ITEM_EN[oid][0])
	if p.begins_with("not_") and ITEM_ES.has(p.trim_prefix("not_")):
		var nid := p.trim_prefix("not_")
		return ("no %s." % ITEM_ES[nid][0]) if es else ("not %s." % ITEM_EN[nid][0])
	if p.begins_with("for_"):
		var c := p.trim_prefix("for_")
		if Cast.name_id(c) != "":
			return ("Es para %s." if es else "It's for %s.") % name_of(c, lang)
		return ""
	if p.begins_with("t_"):
		var hhmm := int(p.trim_prefix("t_"))
		var h := hhmm / 100
		var mm := hhmm % 100
		if not HOURS_ES.has(h):
			return ""
		if es:
			return "A %s%s." % [HOURS_ES[h], " y media" if mm == 30 else ""]
		return "At %s%s." % [HOURS_EN[h], " thirty" if mm == 30 else " o'clock"]
	if p.begins_with("i_") or p.begins_with("i2_"):
		var qty := 2 if p.begins_with("i2_") else 1
		var rest := p.substr(3 if qty == 2 else 2)
		for f in ["mid", "fin", "solo"]:
			if rest.ends_with("_" + f):
				var iid := rest.trim_suffix("_" + f)
				if not ITEM_ES.has(iid):
					return ""
				var w: String = (ITEM_ES if es else ITEM_EN)[iid][qty - 1]
				if w == "":
					return ""
				match f:
					"mid":
						return w + ","
					"fin":
						return ("y " if es else "and ") + w + "."
					"solo":
						return w + "."
		return ""
	if p.begins_with("k_"):
		return _k_text(es, p.trim_prefix("k_"))
	if p.begins_with("the_"):
		return _the_text(es, p.trim_prefix("the_"))
	if p.begins_with("m_"):
		return _m_text(es, p.trim_prefix("m_"))
	if p.begins_with("fb_"):
		var parts := p.trim_prefix("fb_").split("_")
		if parts.size() == 2 and ADDON_ES.has(parts[1]):
			if es:
				return "¡%s %s!" % ["Con" if parts[0] == "con" else "Sin", ADDON_ES[parts[1]]]
			return "%s %s!" % ["With" if parts[0] == "con" else "No", ADDON_EN[parts[1]]]
	return ""


## "te_big_lead" → "Un té grande"; "tostada_yplain" → "y una tostada.";
## "tostada_mcomma" → "una tostada,".
static func _k_text(es: bool, p: String) -> String:
	for f in ["mcomma", "mlead", "ylead", "yplain", "comma", "lead", "plain"]:
		if not p.ends_with("_" + f):
			continue
		var rest := p.trim_suffix("_" + f)
		var size := ""
		for sz in SIZES:
			if rest.ends_with("_" + sz):
				size = sz
				rest = rest.trim_suffix("_" + sz)
		if not ITEM_ES.has(rest):
			return ""
		var w := _sized(es, rest, size, (ITEM_ES if es else ITEM_EN)[rest][0])
		if f.begins_with("y"):
			w = ("y " if es else "and ") + w
		elif not f.begins_with("m"):
			w = _cap(w)
		if f.ends_with("plain"):
			w += "."
		elif f.ends_with("comma"):
			w += ","
		return w
	return ""


## An item phrase with its size: "un té" → "un té grande", "a tea" → "a big tea".
static func _sized(es: bool, id: String, size: String, w: String) -> String:
	if size == "":
		return w
	if es:
		var fem := id in ["agua", "cerveza"]
		return w + " " + ("grande" if size == "big" else ("pequeña" if fem else "pequeño"))
	var adj := "big " if size == "big" else "small "
	for art in ["an ", "a "]:
		if w.begins_with(art):
			return "a " + adj + w.trim_prefix(art)
	return adj + w


## "te" → "El té"; "te_big" → "El té grande."
static func _the_text(es: bool, p: String) -> String:
	var size := ""
	for sz in SIZES:
		if p.ends_with("_" + sz):
			size = sz
			p = p.trim_suffix("_" + sz)
	if not ITEM_ES.has(p):
		return ""
	var w: String = (ITEM_ES if es else ITEM_EN)[p][0]
	if es:
		w = ("la " + w.trim_prefix("una ")) if w.begins_with("una ") else ("el " + w.trim_prefix("un "))
		if size != "":
			w += " " + ("grande" if size == "big" else ("pequeña" if p in ["agua", "cerveza"] else "pequeño"))
	else:
		w = w.trim_prefix("a piece of ").trim_prefix("an ").trim_prefix("a ")
		if size != "":
			w = ("big " if size == "big" else "small ") + w
		w = "the " + w
	return _cap(w) + ("." if size != "" else "")


## "con_limon_mid" → "con limón,"; "hot_fin" → "caliente."
static func _m_text(es: bool, p: String) -> String:
	var end := "," if p.ends_with("_mid") else "."
	var rest := p.trim_suffix("_mid").trim_suffix("_fin")
	if rest == "hot":
		return ("caliente" if es else "heated") + end
	var parts := rest.split("_")
	if parts.size() != 2 or not ADDON_ES.has(parts[1]):
		return ""
	if es:
		return "%s %s%s" % [parts[0], ADDON_ES[parts[1]], end]
	return "%s %s%s" % ["with" if parts[0] == "con" else "no", ADDON_EN[parts[1]], end]
