class_name ClinicPhrases
extends RefCounted
## Episode 7's generated lines (not typed into phrases.gd), the way
## Cafe6Phrases makes Episode 6's. Ids start "e7p_"; Phrases.text() comes
## here for them. Each is a whole sentence (no joins): the English word order
## differs too much from the Spanish to split them into pieces.
##
## Patients (every patient records all of these):
##   e7p_hurt_rodilla      "Me duele la rodilla."           a part, no side
##   e7p_hurt_rodilla_r    "Me duele la rodilla derecha."   the patient's own right
##   e7p_hurt_rodilla_l    "Me duele la rodilla izquierda."
##   e7p_hurts_rodilla     "Me duelen las rodillas."        both (PLURAL parts)
##   e7p_mood_tired_m      "Estoy cansado."                 a mood, by the speaker's gender
## Juan:
##   e7p_q_rodilla_r       "¿Le duele la rodilla derecha?"  checking with the patient (usted)
##   e7p_qs_rodilla        "¿Le duelen las rodillas?"
##   e7p_who_cabeza        "Llama a la persona que tiene dolor de cabeza."
##   e7p_who_rodilla_r     "Llama a la persona que tiene dolor en la rodilla derecha."
##   e7p_whos_pie          "Llama a la persona que tiene dolor en los pies."
##   e7p_give_m_hielo      "Dale el hielo."  (_m / _f: the same in Spanish, "Give
##                         him / her" in English, so there are two)

## Body parts: [Spanish with its article, English]. Sided parts also take
## derecho / izquierdo (agreeing with FEMININE).
const PARTS := {
	"cabeza": ["la cabeza", "head"],
	"cuello": ["el cuello", "neck"],
	"nariz": ["la nariz", "nose"],
	"boca": ["la boca", "mouth"],
	"diente": ["un diente", "tooth"],
	"pecho": ["el pecho", "chest"],
	"corazon": ["el corazón", "heart"],
	"estomago": ["el estómago", "stomach"],
	"espalda": ["la espalda", "back"],
	"ojo": ["el ojo", "eye"],
	"oreja": ["la oreja", "ear"],
	"hombro": ["el hombro", "shoulder"],
	"brazo": ["el brazo", "arm"],
	"mano": ["la mano", "hand"],
	"pierna": ["la pierna", "leg"],
	"rodilla": ["la rodilla", "knee"],
	"pie": ["el pie", "foot"],
}
## Parts with a left and a right.
const SIDED := ["ojo", "oreja", "hombro", "brazo", "mano", "pierna", "rodilla", "pie"]
const FEMININE := ["cabeza", "nariz", "boca", "espalda", "oreja", "mano", "pierna", "rodilla"]
## Parts said as a pair: "Me duelen los pies." [Spanish, English].
const PLURAL := {
	"pie": ["los pies", "feet"],
	"ojo": ["los ojos", "eyes"],
	"oreja": ["las orejas", "ears"],
	"rodilla": ["las rodillas", "knees"],
}
## The part the chart region stands for, when the complaint names something
## inside it: a tooth is clicked on the mouth, the heart on the chest.
const REGION_OF := {"diente": "boca", "corazon": "pecho"}

## Moods: [the head sprite, Spanish masculine, feminine, English].
const MOODS := {
	"tired": ["Tired", "cansado", "cansada", "tired"],
	"sick": ["Sick", "enfermo", "enferma", "sick"],
	"worried": ["Worried", "preocupado", "preocupada", "worried"],
	"sad": ["Sad", "triste", "triste", "sad"],
	"mad": ["Mad", "enojado", "enojada", "angry"],
}

## Parts with a "dolor de …" of their own for Juan's calls: [Spanish, English].
## The others are "dolor en la rodilla derecha" / "whose right knee hurts".
const DOLOR := {
	"cabeza": ["dolor de cabeza", "a headache"],
	"estomago": ["dolor de estómago", "a stomachache"],
	"espalda": ["dolor de espalda", "a backache"],
	"cuello": ["dolor de cuello", "a sore neck"],
	"diente": ["dolor de muelas", "a toothache"],
}

## The supply cabinet, in cabinet order: [Spanish with its article, English].
const ITEMS := {
	"hielo": ["el hielo", "the ice pack"],
	"venda": ["la venda", "the bandage"],
	"curita": ["la curita", "the small bandage"],
	"muleta": ["la muleta", "the crutch"],
	"agua": ["el agua", "the water"],
	"te": ["el té", "the tea"],
	"bolsa": ["la bolsa de agua caliente", "the hot water bottle"],
	"termometro": ["el termómetro", "the thermometer"],
}
## What Juan asks for, by part (one is drawn).
const ITEM_FOR := {
	"cabeza": ["agua", "te"], "cuello": ["bolsa"], "nariz": ["curita"],
	"boca": ["agua"], "diente": ["hielo"], "pecho": ["termometro"],
	"estomago": ["te"], "espalda": ["bolsa"], "ojo": ["agua"],
	"oreja": ["termometro"], "hombro": ["hielo"], "brazo": ["venda"],
	"mano": ["venda", "curita"], "pierna": ["venda"], "rodilla": ["hielo", "muleta"],
	"pie": ["hielo", "muleta"],
}


## Every id here, for the dashboard (speaker_lines): the patients' and Juan's.
static func patient_ids() -> Array:
	var out: Array = []
	for p in PARTS:
		if p == "corazon":
			continue  # Carlos's heart is a story line
		out.append("e7p_hurt_" + p)
		if p in SIDED:
			out.append("e7p_hurt_%s_r" % p)
			out.append("e7p_hurt_%s_l" % p)
	for p in PLURAL:
		out.append("e7p_hurts_" + p)
	for m in MOODS:
		for g in ["m", "f"]:
			out.append("e7p_mood_%s_%s" % [m, g])
	return out


static func juan_ids() -> Array:
	var out: Array = []
	for p in PARTS:
		if p == "corazon":
			continue
		out.append("e7p_q_" + p)
		if p in SIDED:
			out.append("e7p_q_%s_r" % p)
			out.append("e7p_q_%s_l" % p)
		out.append("e7p_who_" + p)
		if p in SIDED:
			out.append("e7p_who_%s_r" % p)
			out.append("e7p_who_%s_l" % p)
	for p in PLURAL:
		out.append("e7p_qs_" + p)
		out.append("e7p_whos_" + p)
	for g in ["m", "f"]:
		for it in ITEMS:
			out.append("e7p_give_%s_%s" % [g, it])
	return out


## A complaint's line id: {part, side ("", "r", "l"), plural}.
static func hurt_id(c: Dictionary) -> String:
	if c.get("plural", false):
		return "e7p_hurts_" + c["part"]
	return "e7p_hurt_" + c["part"] + ("_" + c["side"] if c.get("side", "") != "" else "")


## Juan checking it with the patient.
static func question_id(c: Dictionary) -> String:
	if c.get("plural", false):
		return "e7p_qs_" + c["part"]
	return "e7p_q_" + c["part"] + ("_" + c["side"] if c.get("side", "") != "" else "")


## Juan calling in whoever has it.
static func call_id(c: Dictionary) -> String:
	if c.get("plural", false):
		return "e7p_whos_" + c["part"]
	return "e7p_who_" + c["part"] + ("_" + c["side"] if c.get("side", "") != "" else "")


static func text(lang: String, id: String) -> String:
	if not id.begins_with("e7p_"):
		return ""
	var es := lang == "es"
	var bits := id.trim_prefix("e7p_").split("_")
	var kind := bits[0]
	match kind:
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
		"mood":
			var m: Array = MOODS.get(bits[1], [])
			if m.is_empty():
				return ""
			var adj: String = m[2] if bits[2] == "f" else m[1]
			return ("Estoy %s." % adj) if es else ("I'm %s." % m[3])
		"who":
			var part := bits[1]
			if not PARTS.has(part):
				return ""
			var side := bits[2] if bits.size() > 2 else ""
			if DOLOR.has(part):
				return ("Llama a la persona que tiene %s." % DOLOR[part][0]) if es else ("Call the person who has %s." % DOLOR[part][1])
			var what := _part(es, part, side)
			return ("Llama a la persona que tiene dolor en %s." % what) if es else ("Call the person whose %s hurts." % what)
		"whos":
			var pl: Array = PLURAL.get(bits[1], [])
			if pl.is_empty():
				return ""
			return ("Llama a la persona que tiene dolor en %s." % pl[0]) if es else ("Call the person whose %s hurt." % pl[1])
		"give":
			var it: Array = ITEMS.get(bits[2], [])
			if it.is_empty():
				return ""
			if es:
				return "Dale %s." % it[0]
			return "Give %s %s." % ["her" if bits[1] == "f" else "him", it[1]]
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
