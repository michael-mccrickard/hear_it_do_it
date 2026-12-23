class_name ClinicPhrases
extends RefCounted
## Episode 7's generated lines (not typed into phrases.gd), the way
## Cafe6Phrases makes Episode 6's. Ids start "e7p_"; Phrases.text() comes
## here for them. Each is a whole sentence (no joins): the English word order
## differs too much from the Spanish to split them into pieces.
##
## Patients, the complaint:
##   e7p_hurt_rodilla      "Me duele la rodilla."           a part, no side
##   e7p_hurt_rodilla_r    "Me duele la rodilla derecha."   the patient's own right
##   e7p_hurt_rodilla_l    "Me duele la rodilla izquierda."
##   e7p_hurts_rodilla     "Me duelen las rodillas."        PLURAL parts
##   e7p_itch_ojo          "Me pican los ojos."             ITCHY parts
## and where it came from (Episode7Story draws which):
##   e7p_fall_park         "Me caí en el parque."           PLACES
##   e7p_work_garden       "Trabajé demasiado en mi jardín."
##   e7p_soccer_baker      "Jugué al fútbol con Gabriel."
##   e7p_baseball_manuel   "Jugué al béisbol con Manuel."
## The player, asking for more (no sides):
##   e7p_more_rodilla      "Cuénteme más sobre su rodilla."       (_mores_, _moreitch_)
##   e7p_usmore_rodilla    "Cuéntenos más sobre su rodilla."     in the exam room, with Juan (us_id)
##   e7p_why_rodilla       "¿Sabe por qué le duele la rodilla?"   (_whys_, _whyitch_)
## Juan:
##   e7p_q_rodilla_r       "¿Le duele la rodilla derecha?"  checking with the patient (usted)
##   e7p_qs_rodilla        "¿Le duelen las rodillas?"
##   e7p_qitch_ojo         "¿Le pican los ojos?"
##   e7p_who_cabeza        "Llama a la persona que tiene dolor de cabeza."
##   e7p_who_rodilla_r     "Llama a la persona que tiene dolor en la rodilla derecha."
##   e7p_whos_pie          "Llama a la persona que tiene dolor en los pies."
##   e7p_whoitch_ojo       "Llama a la persona que tiene picazón en los ojos."
##   e7p_give_m_hielo      "Dale el hielo."  (_m / _f: the same in Spanish, "Give
##                         him / her" in English, so there are two)
## and a list of remedies, in pieces said as one line (give_list):
##   e7p_givelead_m_hielo  "Dale el hielo"    the first of two
##   e7p_givecomma_m_hielo "Dale el hielo,"   the first of three
##   e7p_item_venda        "la venda"         the middle one
##   e7p_itemfin_aspirina  "y la aspirina."   the last one
##   e7p_rx_jorge_sleep    "OK, Jorge. Descanse más."  what he prescribes (the
##                         line e7_rx_sleep), to a patient by name (rx_id)
## Patients, about a photo that doesn't say where it is ("¿Dónde fue esto?"):
##   e7p_at_park           "En el parque."          PLACES

## Body parts: [Spanish with its article, English]. Sided parts also take
## derecho / izquierdo (agreeing with FEMININE).
const PARTS := {
	"cabeza": ["la cabeza", "head"],
	"estomago": ["el estómago", "stomach"],
	"nariz": ["la nariz", "nose"],
	"oido": ["el oído", "ear"],
	"hombro": ["el hombro", "shoulder"],
	"codo": ["el codo", "elbow"],
	"brazo": ["el brazo", "arm"],
	"mano": ["la mano", "hand"],
	"pierna": ["la pierna", "leg"],
	"rodilla": ["la rodilla", "knee"],
	"pie": ["el pie", "foot"],
	"espalda": ["la espalda", "back"],
	"cuello": ["el cuello", "neck"],
}
## Chart regions with a left and a right.
const SIDED := ["ojo", "oreja", "hombro", "codo", "brazo", "mano", "pierna", "rodilla", "pie"]
const FEMININE := ["cabeza", "nariz", "mano", "pierna", "rodilla"]
## Parts said in the plural: "Me duelen los pies." [Spanish, English].
const PLURAL := {
	"pie": ["los pies", "feet"],
	"rodilla": ["las rodillas", "knees"],
	"pulmones": ["los pulmones", "lungs"],
}
## Parts that itch instead: "Me pican los ojos."
const ITCHY := {"ojo": ["los ojos", "eyes"]}
## The chart region to click, when it isn't named like the part: the ear for
## an earache, the chest for the lungs.
const REGION_OF := {"oido": "oreja", "pulmones": "pecho"}

## Parts with a "dolor de …" of their own for Juan's calls: [Spanish, English].
## The others are "dolor en la rodilla derecha" / "whose right knee hurts".
const DOLOR := {
	"cabeza": ["dolor de cabeza", "a headache"],
	"estomago": ["dolor de estómago", "a stomachache"],
	"oido": ["dolor de oído", "an earache"],
	"espalda": ["dolor de espalda", "a backache"],
	"cuello": ["dolor de cuello", "a sore neck"],
}

## Where people fall and overwork: [Spanish, English].
const PLACES := {
	"park": ["en el parque", "at the park"],
	"stand": ["en el puesto de frutas", "at the produce stand"],
	"post": ["en la oficina de correos", "at the post office"],
	"bakery": ["en la panadería", "at the bakery"],
	"cafe": ["en el café", "at the café"],
	"clothing": ["en la tienda de ropa", "at the clothing store"],
	"drinks": ["en la tienda de bebidas", "at the beverage store"],
	"garden": ["en mi jardín", "in my garden"],
	"office": ["en la oficina", "at the office"],
}
## Who the men play sports with, by speaker: [Spanish, English].
const PLAYERS := {"jorge": ["Jorge", "Jorge"], "baker": ["Gabriel", "Gabriel"], "manuel": ["Manuel", "Manny"]}

## The remedies in the supply cabinet (the bar), in order: [Spanish with its
## article, English].
const ITEMS := {
	"hielo": ["el hielo", "the ice pack"],
	"venda": ["la venda", "the bandage"],
	"muleta": ["la muleta", "the crutch"],
	"agua": ["el agua", "the water"],
	"bolsa": ["la bolsa de agua caliente", "the hot water bottle"],
	"termometro": ["el termómetro", "the thermometer"],
	"medicina": ["la medicina", "the medicine"],
	"aspirina": ["la aspirina", "the aspirin"],
	"gotas": ["las gotas", "the drops"],
}
## Not used for now (its art and hover name are there): "curita", the small
## bandage.


## Juan's requests for the patients' remedies.
static func give_ids() -> Array:
	var out: Array = []
	for it in ITEMS:
		for g in ["m", "f"]:
			for form in ["give", "givelead", "givecomma"]:
				out.append("e7p_%s_%s_%s" % [form, g, it])
		out.append("e7p_item_" + it)
		out.append("e7p_itemfin_" + it)
	return out


## The pieces of "Dale el hielo, la venda y la aspirina."
static func give_list(gender: String, items: Array) -> Array:
	if items.size() == 1:
		return ["e7p_give_%s_%s" % [gender, items[0]]]
	var out: Array = ["e7p_%s_%s_%s" % ["givelead" if items.size() == 2 else "givecomma", gender, items[0]]]
	for it in items.slice(1, -1):
		out.append("e7p_item_" + it)
	out.append("e7p_itemfin_" + items[-1])
	return out


## A complaint's line id: {part, side ("", "r", "l"), plural}.
static func hurt_id(c: Dictionary) -> String:
	return _complaint_id(c, "hurt", "hurts", "itch")


## Juan checking it with the patient.
static func question_id(c: Dictionary) -> String:
	return _complaint_id(c, "q", "qs", "qitch")


## Juan calling in whoever has it.
static func call_id(c: Dictionary) -> String:
	return _complaint_id(c, "who", "whos", "whoitch")


## The player asking for more about it (`kind`: "more" or "why").
static func more_id(kind: String, c: Dictionary) -> String:
	var plain := {"part": c["part"], "side": "", "plural": c.get("plural", false)}
	return _complaint_id(plain, kind, kind + "s", kind + "itch")


## The diagnosis on the chart's sign, as short as it goes: "Dolor de cabeza",
## "Duele la pierna", "Pican los ojos" / "Headache", "Leg hurts", "Eyes itch".
static func diagnosis(lang: String, c: Dictionary) -> String:
	var es := lang == "es"
	var part: String = c["part"]
	var out := ""
	if ITCHY.has(part):
		out = ("pican %s" % ITCHY[part][0]) if es else ("%s itch" % ITCHY[part][1])
	elif c.get("plural", false):
		out = ("duelen %s" % PLURAL[part][0]) if es else ("%s hurt" % PLURAL[part][1])
	elif DOLOR.has(part) and c.get("side", "") == "":
		out = DOLOR[part][0] if es else DOLOR[part][1].trim_prefix("a ").trim_prefix("an ")
	else:
		var what := _part(es, part, c.get("side", ""))
		out = ("duele %s" % what) if es else ("%s hurts" % what)
	return out[0].to_upper() + out.substr(1)


## The prescription `rx` ("e7_rx_sleep") said to `who` by name.
static func rx_id(who: String, rx: String) -> String:
	return "e7p_rx_%s_%s" % [who, rx.trim_prefix("e7_rx_")]


static func _complaint_id(c: Dictionary, one: String, many: String, itch: String) -> String:
	if ITCHY.has(c["part"]):
		return "e7p_%s_%s" % [itch, c["part"]]
	if c.get("plural", false):
		return "e7p_%s_%s" % [many, c["part"]]
	return "e7p_%s_%s" % [one, c["part"]] + ("_" + c["side"] if c.get("side", "") != "" else "")


## A question of the player's as asked in the exam room, for Juan too:
## "Cuéntenos más..." for "Cuénteme más...". The others don't change.
static func us_id(question: String) -> String:
	return question.replace("e7p_more", "e7p_usmore")


static func text(lang: String, id: String) -> String:
	if not id.begins_with("e7p_"):
		return ""
	var es := lang == "es"
	var bits := id.trim_prefix("e7p_").split("_")
	var kind := bits[0]
	match kind:
		"rx":
			for who: String in Episode7Story.PATIENTS:
				if id.begins_with("e7p_rx_%s_" % who):
					var rx := Phrases.text(lang, "e7_rx_" + id.trim_prefix("e7p_rx_%s_" % who))
					return "OK, %s. %s" % [Cafe6Phrases.name_of(who, lang), rx] if rx != "" else ""
			return ""
		"at":
			var at: Array = PLACES.get(bits[1], [])
			if at.is_empty():
				return ""
			var where: String = at[0] if es else at[1]
			return where[0].to_upper() + where.substr(1) + "."
		"hurt", "q":
			var part := bits[1]
			if not PARTS.has(part):
				return ""
			var side := bits[2] if bits.size() > 2 else ""
			var what := _part(es, part, side)
			if kind == "hurt":
				return ("Me duele %s." % what) if es else ("My %s hurts." % what)
			return ("¿Le duele %s?" % what) if es else ("Does your %s hurt?" % what)
		"hurts", "qs":
			var part := bits[1]
			if not PLURAL.has(part):
				return ""
			var pl: Array = PLURAL[part]
			if kind == "hurts":
				return ("Me duelen %s." % pl[0]) if es else ("My %s hurt." % pl[1])
			return ("¿Le duelen %s?" % pl[0]) if es else ("Do your %s hurt?" % pl[1])
		"itch", "qitch", "whoitch":
			var it: Array = ITCHY.get(bits[1], [])
			if it.is_empty():
				return ""
			match kind:
				"itch":
					return ("Me pican %s." % it[0]) if es else ("My %s itch." % it[1])
				"qitch":
					return ("¿Le pican %s?" % it[0]) if es else ("Do your %s itch?" % it[1])
			return ("Llama a la persona que tiene picazón en %s." % it[0]) if es else ("Call the person whose %s itch." % it[1])
		"more", "mores", "moreitch", "usmore", "usmores", "usmoreitch":
			var us := kind.begins_with("us")
			kind = kind.trim_prefix("us")
			var table: Dictionary = {"more": PARTS, "mores": PLURAL, "moreitch": ITCHY}[kind]
			if not table.has(bits[1]):
				return ""
			if not es:
				return "Tell %s more about your %s." % ["us" if us else "me", table[bits[1]][1]]
			var noun: String = table[bits[1]][0].get_slice(" ", 1)
			return "%s más sobre %s %s." % ["Cuéntenos" if us else "Cuénteme", "su" if kind == "more" else "sus", noun]
		"why":
			if not PARTS.has(bits[1]):
				return ""
			return ("¿Sabe por qué le duele %s?" % PARTS[bits[1]][0]) if es else ("Do you know why your %s hurts?" % PARTS[bits[1]][1])
		"whys":
			if not PLURAL.has(bits[1]):
				return ""
			return ("¿Sabe por qué le duelen %s?" % PLURAL[bits[1]][0]) if es else ("Do you know why your %s hurt?" % PLURAL[bits[1]][1])
		"whyitch":
			if not ITCHY.has(bits[1]):
				return ""
			return ("¿Sabe por qué le pican %s?" % ITCHY[bits[1]][0]) if es else ("Do you know why your %s itch?" % ITCHY[bits[1]][1])
		"fall", "work":
			var at: Array = PLACES.get(bits[1], [])
			if at.is_empty():
				return ""
			if kind == "fall":
				return ("Me caí %s." % at[0]) if es else ("I fell %s." % at[1])
			return ("Trabajé demasiado %s." % at[0]) if es else ("I worked too much %s." % at[1])
		"soccer", "baseball":
			var pal: Array = PLAYERS.get(bits[1], [])
			if pal.is_empty():
				return ""
			if es:
				return "Jugué al %s con %s." % ["fútbol" if kind == "soccer" else "béisbol", pal[0]]
			return "I played %s with %s." % [kind, pal[1]]
		"who":
			var part := bits[1]
			if not PARTS.has(part):
				return ""
			var side := bits[2] if bits.size() > 2 else ""
			if DOLOR.has(part) and side == "":
				return ("Llama a la persona que tiene %s." % DOLOR[part][0]) if es else ("Call the person who has %s." % DOLOR[part][1])
			var what := _part(es, part, side)
			return ("Llama a la persona que tiene dolor en %s." % what) if es else ("Call the person whose %s hurts." % what)
		"whos":
			var pl: Array = PLURAL.get(bits[1], [])
			if pl.is_empty():
				return ""
			return ("Llama a la persona que tiene dolor en %s." % pl[0]) if es else ("Call the person whose %s hurt." % pl[1])
		"give", "givelead", "givecomma":
			var it: Array = ITEMS.get(bits[2], [])
			if it.is_empty():
				return ""
			var end: String = {"give": ".", "givelead": "", "givecomma": ","}[kind]
			if es:
				return "Dale %s%s" % [it[0], end]
			return "Give %s %s%s" % ["her" if bits[1] == "f" else "him", it[1], end]
		"item", "itemfin":
			var it: Array = ITEMS.get(bits[1], [])
			if it.is_empty():
				return ""
			var word: String = it[0] if es else it[1]
			return word if kind == "item" else "%s %s." % ["y" if es else "and", word]
	return ""


## "la rodilla derecha" / "right knee".
static func _part(es: bool, part: String, side: String) -> String:
	var p: Array = PARTS[part]
	if side == "":
		return p[0] if es else p[1]
	var fem := part in FEMININE
	if es:
		var adj := ("derecha" if fem else "derecho") if side == "r" else ("izquierda" if fem else "izquierdo")
		return "%s %s" % [p[0], adj]
	return "%s %s" % ["right" if side == "r" else "left", p[1]]


## The word under an item tile on mouseover (L2) and its translation.
static func item_name(lang: String, item: String) -> String:
	var it: Array = ITEMS.get(item, [])
	if it.is_empty():
		return item
	return it[0] if lang == "es" else it[1]
