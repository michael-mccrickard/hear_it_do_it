class_name Episode7Story
extends Story
## Episode 7, "La clínica": a day at the front desk of Juan's new clinic.
## Content and state; the clinic itself is clinic.gd (the place, with its
## ClinicRoom) and ClinicDay (this episode's act there).
##
## The opening card has Juan's note ("Hoy abro la clínica nueva..."). START
## goes to the map, where the clinic now stands in the middle row, left of
## the café.
##
## The day (`phase`):
##   "morning"    Juan introduces himself and shows the first patient (Jorge)
##                how the chart works; three more come in. Each: a greeting,
##                the player's "¿Qué le pasa?", what hurts (sometimes what
##                happened first), a click on the body chart, and a seat in
##                the waiting room with a mood. Then Juan calls them in one at
##                a time by gender and mood ("Llama al hombre que está
##                cansado."), checks the complaint with them ("¿Le duele la
##                rodilla?" / "Sí, doctor."), asks for a supply ("Dale el
##                hielo."), and they go in and come back out feeling better.
##   "lunch"      "¡Qué día! Vamos a comer." The clock jumps to 1:00.
##   "afternoon"  Four more: Julia (worried about the café), Manuel (new in
##                town) and two of the morning's patients back again (one man,
##                one woman: "¡Hola otra vez! Ahora me duele otra cosa."). Harder complaints (left
##                and right, pairs, the face). Some calls name the complaint
##                ("…que tiene dolor de espalda."). Whoever is angry waits for
##                last and complains when someone else goes first.
##   "canela"     Rosa brings Canela: "A Canela le duele la pata."
##   "carlos"     After hours, Carlos: "Me duele... el corazón." Juan finds
##                nothing wrong; Carlos is in love with Julia.
## Leaving the clinic partway starts the current phase over on the way back.
##
## Left and right are the patient's own: on the chart (which faces the
## player) the patient's right is on the viewer's left.

const JUAN := "juan"
const YOU := "you"

## The cast: speaker -> gender ("m" / "f").
const GENDER := {
	"jorge": "m", "baker": "m", "manuel": "m", "wine_seller": "m",
	"isabella": "f", "lucia": "f", "dress_owner": "f", "rosa": "f",
}
## Who comes in: the morning (Jorge always first, the demonstration), the
## afternoon's new patients, and who can come back in the afternoon.
const MORNING := ["jorge", "isabella", "lucia", "baker"]
const AFTERNOON_NEW := ["dress_owner", "manuel"]
const RETURNING_M := ["jorge", "baker"]
const RETURNING_F := ["isabella", "lucia"]
## Everyone who sits in the waiting room (records the complaints).
const PATIENTS := ["jorge", "isabella", "lucia", "baker", "dress_owner", "manuel"]

## Morning complaints: the big parts, no sides ("Me duele la rodilla.": either
## knee on the chart).
const MORNING_PARTS := ["cabeza", "estomago", "espalda", "cuello", "hombro", "brazo", "pierna", "rodilla", "pie"]
## Afternoon complaints, as {part, side, plural} (drawn without repeating a part).
const AFTERNOON_POOL := [
	{"part": "mano", "side": "r"}, {"part": "mano", "side": "l"},
	{"part": "brazo", "side": "r"}, {"part": "brazo", "side": "l"},
	{"part": "pierna", "side": "r"}, {"part": "pierna", "side": "l"},
	{"part": "rodilla", "side": "r"}, {"part": "rodilla", "side": "l"},
	{"part": "pie", "side": "r"}, {"part": "pie", "side": "l"},
	{"part": "hombro", "side": "r"}, {"part": "hombro", "side": "l"},
	{"part": "ojo", "side": "r"}, {"part": "oreja", "side": "l"},
	{"part": "pie", "plural": true}, {"part": "ojo", "plural": true},
	{"part": "rodilla", "plural": true}, {"part": "oreja", "plural": true},
	{"part": "nariz"}, {"part": "boca"}, {"part": "diente"},
]
## Complaints a returning patient can be called by ("…que tiene dolor de muelas.").
const CALLABLE_POOL := [
	{"part": "diente"}, {"part": "rodilla", "side": "r"}, {"part": "rodilla", "side": "l"},
	{"part": "pie", "plural": true}, {"part": "cabeza"}, {"part": "estomago"},
]
## What happened, said before the complaint: line -> the parts it fits.
const CAUSES := {
	"e7_c_fell": ["rodilla", "pierna", "brazo", "mano", "pie", "hombro"],
	"e7_c_cake": ["estomago"],
	"e7_c_work": ["espalda", "cuello", "cabeza", "hombro"],
	"e7_c_ran": ["pie", "pierna", "rodilla"],
	"e7_c_read": ["ojo", "cabeza"],
}
@export_range(0.0, 1.0, 0.05) var cause_chance := 0.5

# The story lines (Phrases).
const NOTE_LINE := "e7_note"           # Juan (the card): Hoy abro la clínica nueva...
const J_HELLO := "e7_j1"               # ¡Buenos días! Soy Juan. Soy el doctor.
const J_CLINIC := "e7_j2"              # Esta es la clínica nueva.
const J_HELP := "e7_j3"                # Necesito tu ayuda aquí.
const WHATS_WRONG := "e7_que"          # Juan, and the player's button: ¿Qué le pasa?
const J_LOOK := "e7_j_look"            # Mira.
const J_GOOD := "e5_r1"                # Muy bien.
const J_YOU := "e7_j_you"              # Ahora tú.
const J_COME_IN := "e7_j_pase"         # Pase, por favor.
const J_INSIDE := ["e7_j_sit", "e7_j_mouth", "e7_j_breathe"]  # heard through the door
const J_NOT_THAT := "e7_j_no"          # No, eso no.
const J_LUNCH := "e7_j_lunch"          # ¡Qué día! Vamos a comer.
const J_VET := "e7_j_vet"              # ¡Pero soy doctor, no veterinario!
const J_ROSA := "e7_j_rosa"            # Dale la venda a Rosa.
const J_CLOSE := "e7_j_close"          # Ya está. ¡Hasta mañana!
const J_HEART_OK := "e7_j_heart_ok"    # Su corazón está bien.
const J_LOVE := "e7_j_love"            # ¿Enamorado? ¿De quién?
const J_AYAY := "e7_j_ayay"            # ¡Ay, ay, ay!
const MORNING_HI := "e7_bd"            # Buenos días.
const AFTERNOON_HI := "e7_bt"          # Buenas tardes.
const THERE := "e7_there"              # Sí, ahí.
const NO_NO := "e6_nono"               # No, no.
const NOT_ME := "e7_me"                # ¿Yo? No, no.
const YES_DOC := "e7_yes_doc"          # Sí, doctor.
const BETTER := "e7_better"            # Me siento mejor. ¡Gracias, doctor!
const THANKS_DOC := "e7_thanks_doc"    # ¡Gracias, doctor!
const AGAIN := "e7_again"              # ¡Hola otra vez! (a returning patient's greeting)
const SOMETHING_ELSE := "e7_other"     # Ahora me duele otra cosa.
const WAITING := "e7_wait"             # ¡Estoy esperando mucho!
const LAUGH := "e7_laugh"              # ¡Ja, ja, ja!
const GABE_TIRED := "e7_g_tired"       # Estoy muy cansado. Trabajo mucho en el café.
const JULIA_WORRIED := "e7_ju_worried" # Estoy muy preocupada por el café.
const MANUEL_NEW := "e7_m_new"         # Me llamo Manuel. Soy nuevo aquí.
const ROSA_PAW := "e7_r_paw"           # A Canela le duele la pata.
const CARLOS_HEART := "e7_ca_heart"    # Me duele... el corazón.
const CARLOS_LOVE := "e7_ca_love"      # No, doctor. Estoy enamorado.
const CARLOS_JULIA := "e7_ca_julia"    # De Julia.

## Help ladder: seconds with no action before the next cue.
@export var response_window_s := 8.0
## Pause between one line and the next in a turn (s).
@export_range(0.0, 1.5, 0.05) var line_gap_s := 0.35

## "arrive", "morning", "lunch", "afternoon", "canela", "carlos", "done".
var phase := "arrive"
## Each wave's patients, in the order they come in: {who, gender, c (the
## complaint: {part, side, plural}), cause (a line or ""), mood, item, call
## ("mood" or "part"), lead (a line said before the complaint, or ""),
## returning (bool)}.
var morning: Array = []
var afternoon: Array = []
## The order Juan calls each wave's patients in (indexes into the wave).
var morning_calls: Array = []
var afternoon_calls: Array = []
## Juan has shown how the chart works (the first patient of the day).
var shown := false


func built() -> bool:
	return true

func intro_note() -> String:
	return "ep7_intro_note"

func intro_note_line() -> Array:
	return [NOTE_LINE, JUAN]

func at_start() -> bool:
	return phase == "arrive"

func start() -> void:
	Episode.go_to(Episode.TOWN_SCENE)

func reset() -> void:
	reseed()
	phase = "arrive"
	shown = false
	help.level = 0
	_draw_day()
	changed.emit()


func places() -> Array:
	return MAP_PLACES + ["cafe", "clinic"]


func place_component(place_id: String, place: Node) -> Node:
	match place_id:
		"clinic":
			var act := ClinicDay.new()
			act.place = place
			return act
		"produce":
			return Episode4Story.ClosedStand.new()
		"bakery", "clothing", "beverage":
			var empty := Episode5Story.EmptyShop.new()
			empty.shop = place
			return empty
	return null


func speaker_lines() -> Dictionary:
	var juan: Array = [NOTE_LINE, J_HELLO, J_CLINIC, J_HELP, WHATS_WRONG, J_LOOK, J_GOOD, J_YOU,
		J_COME_IN, J_NOT_THAT, J_LUNCH, J_VET, J_ROSA, J_CLOSE, J_HEART_OK, J_LOVE, J_AYAY,
		MORNING_HI, AFTERNOON_HI, LAUGH] + J_INSIDE
	juan.append_array(ClinicPhrases.juan_ids().filter(func(id): return not id.begins_with("e7p_q")))
	var out := {JUAN: juan, YOU: [WHATS_WRONG]}
	var common: Array = [MORNING_HI, AFTERNOON_HI, THERE, NO_NO, NOT_ME, YES_DOC, BETTER, AGAIN,
		SOMETHING_ELSE, WAITING]
	for p in PATIENTS:
		var g: String = GENDER[p]
		var moods: Array = ClinicPhrases.MOODS.keys().map(func(m): return "e7p_mood_%s_%s" % [m, g])
		var hurts: Array = complaints_for(p).map(func(c): return ClinicPhrases.hurt_id(c))
		match p:
			"baker":
				out[p] = common + CAUSES.keys() + hurts + [GABE_TIRED]  # his line says how he feels
			"dress_owner":
				out[p] = [AFTERNOON_HI, THERE, NO_NO, NOT_ME, YES_DOC, BETTER, JULIA_WORRIED] + hurts
			"manuel":
				out[p] = common + hurts + moods + [MANUEL_NEW]
			_:
				out[p] = common + CAUSES.keys() + hurts + moods
	# Juan checks only the complaints someone can have.
	var asked := {}
	for p in PATIENTS:
		for c in complaints_for(p):
			asked[ClinicPhrases.question_id(c)] = true
	juan.append_array(asked.keys())
	out["rosa"] = [AFTERNOON_HI, ROSA_PAW, THANKS_DOC, LAUGH]
	out["wine_seller"] = [AFTERNOON_HI, CARLOS_HEART, CARLOS_LOVE, CARLOS_JULIA]
	return out


## Every complaint a patient can draw (their recordings): Julia's is always
## her back; Manuel only comes in the afternoon; the morning's four can come
## back in the afternoon.
static func complaints_for(who: String) -> Array:
	if who == "dress_owner":
		return [{"part": "espalda", "side": "", "plural": false}]
	var out: Array = []
	var pools: Array = AFTERNOON_POOL + CALLABLE_POOL
	if who != "manuel":
		for part in MORNING_PARTS:
			out.append({"part": part, "side": "", "plural": false})
	for c in pools:
		var x := {"part": c["part"], "side": c.get("side", ""), "plural": c.get("plural", false)}
		if not out.has(x):
			out.append(x)
	return out


# --- the day's draws ---------------------------------------------------------------------

func _draw_day() -> void:
	morning = []
	var order: Array = ["jorge"] + shuffled(MORNING.slice(1))
	var parts: Array = shuffled(MORNING_PARTS)
	var moods: Array = shuffled(["sick", "worried", "sad", "mad"])
	for who in order:
		var p := _patient(who)
		p["c"] = {"part": parts.pop_back(), "side": "", "plural": false}
		if who == "baker":
			p["mood"] = "tired"
			p["lead"] = GABE_TIRED
			var his: Array = ["espalda", "cuello", "cabeza"].filter(func(x): return _unused(x, morning))
			p["c"]["part"] = pick(his) if not his.is_empty() else "espalda"
		else:
			p["mood"] = moods.pop_back()
			p["cause"] = _cause(p["c"])
		morning.append(p)
	# Gabriel's part may have been drawn for someone after him: draw again then.
	_fix_repeats(morning)
	for p in morning:
		p["item"] = pick(ClinicPhrases.ITEM_FOR[p["c"]["part"]])
		p["call"] = "mood"
	morning_calls = _call_order(morning)

	afternoon = []
	var back_m: String = pick(RETURNING_M)
	var back_f: String = pick(RETURNING_F)
	var who_list: Array = shuffled(AFTERNOON_NEW + [back_m, back_f])
	var pm_moods: Array = shuffled(["tired", "sick", "sad", "mad"])
	# One of the returning patients is called by their complaint.
	var by_part: String = pick([back_m, back_f])
	var used: Array = ["espalda"]  # Julia's
	for who in who_list:
		var p := _patient(who)
		p["returning"] = who == back_m or who == back_f
		if who == "dress_owner":
			p["c"] = {"part": "espalda", "side": "", "plural": false}
			p["mood"] = "worried"
			p["lead"] = JULIA_WORRIED
			p["call"] = "part"
		else:
			var pool: Array = CALLABLE_POOL if who == by_part else AFTERNOON_POOL
			var c: Dictionary = pick(pool.filter(func(x): return not x["part"] in used))
			used.append(c["part"])
			p["c"] = {"part": c["part"], "side": c.get("side", ""), "plural": c.get("plural", false)}
			p["mood"] = pm_moods.pop_back()
			p["call"] = "part" if who == by_part else "mood"
			if who == "manuel":
				p["lead"] = MANUEL_NEW
			elif p["returning"]:
				p["lead"] = SOMETHING_ELSE
			if who != "manuel":
				p["cause"] = _cause(p["c"]) if not p["returning"] else ""
		p["item"] = pick(ClinicPhrases.ITEM_FOR[p["c"]["part"]])
		afternoon.append(p)
	afternoon_calls = _call_order(afternoon)


func _patient(who: String) -> Dictionary:
	return {"who": who, "gender": GENDER[who], "c": {}, "cause": "", "mood": "", "item": "",
		"call": "mood", "lead": "", "returning": false}


func _unused(part: String, wave: Array) -> bool:
	for p in wave:
		if p["c"].get("part", "") == part:
			return false
	return true


## No two patients in a wave with the same part: re-draws the later one.
func _fix_repeats(wave: Array) -> void:
	var seen := {}
	for p in wave:
		var part: String = p["c"]["part"]
		if seen.has(part):
			var free: Array = MORNING_PARTS.filter(func(x): return _unused(x, wave))
			p["c"]["part"] = pick(free)
			p["cause"] = _cause(p["c"])
		seen[p["c"]["part"]] = true


## Sometimes what happened, for a part it fits.
func _cause(c: Dictionary) -> String:
	if rng.randf() >= cause_chance:
		return ""
	var fits: Array = CAUSES.keys().filter(func(k): return c["part"] in CAUSES[k])
	return pick(fits) if not fits.is_empty() else ""


## The order Juan calls them in: shuffled, with the angry one last.
func _call_order(wave: Array) -> Array:
	var idx: Array = shuffled(range(wave.size()))
	var mad := -1
	for i in idx:
		if wave[i]["mood"] == "mad":
			mad = i
	if mad >= 0:
		idx.erase(mad)
		idx.append(mad)
	return idx


func wave() -> Array:
	return afternoon if phase == "afternoon" else morning


func wave_calls() -> Array:
	return afternoon_calls if phase == "afternoon" else morning_calls


# --- what Juan says --------------------------------------------------------------------

## The call for patient p: "Llama al hombre que está cansado." or, by their
## complaint, "…que tiene dolor de cabeza."
static func call_line(p: Dictionary) -> String:
	var d := ClinicPhrases.dolor_key(p["c"])
	if p["call"] == "part" and d != "":
		return "e7p_callp_%s_%s" % [p["gender"], d]
	return "e7p_call_%s_%s" % [p["gender"], p["mood"]]


static func give_line(p: Dictionary) -> String:
	return "e7p_give_%s_%s" % [p["gender"], p["item"]]


static func mood_line(p: Dictionary) -> String:
	return "e7p_mood_%s_%s" % [p["mood"], p["gender"]]


## What the patient says at the desk, after their greeting and the player's
## question: [lead line?, cause?, complaint], each its own turn.
static func complaint_turns(p: Dictionary) -> Array:
	var out: Array = []
	if p["lead"] != "":
		out.append([p["lead"]])
	if p["cause"] != "":
		out.append([p["cause"]])
	out.append([ClinicPhrases.hurt_id(p["c"])])
	return out


## The chart regions that answer a complaint ("rodilla_r", "rodilla_l", ...):
## any side when none is said, both for a pair.
static func regions_for(c: Dictionary) -> Array:
	var part: String = ClinicPhrases.REGION_OF.get(c["part"], c["part"])
	if not part in ClinicPhrases.SIDED:
		return [part]
	if c.get("side", "") != "":
		return [part + "_" + c["side"]]
	return [part + "_r", part + "_l"]


## The clock on the wall at each point of the day (minutes after midnight).
static func clock_at(beat: String, i := 0) -> int:
	match beat:
		"morning":
			return 9 * 60 + 15 * i
		"lunch":
			return 13 * 60
		"afternoon":
			return 14 * 60 + 15 * i
		"canela":
			return 16 * 60 + 15
		"close":
			return 17 * 60
	return 9 * 60


## Plays lines one after another: each turn is a list of clip ids said as
## one line (Episode 6's play_joined; here a turn is usually one clip).
func play_turns(turns: Array, sp: String) -> bool:
	for n in turns.size():
		var pieces: Array = turns[n]
		var ok := true
		if pieces.size() == 1:
			ok = await Episode.play_line(pieces[0], sp)
		else:
			Episode.captions.show_joined(pieces)
			for id in pieces:
				if not await Episode.play_line(id, sp, false):
					ok = false
					break
			Episode.captions.line_done()
		if not ok:
			return false
		if n < turns.size() - 1:
			var serial: int = Episode._serial
			await Episode.get_tree().create_timer(line_gap_s).timeout
			if Episode._serial != serial:
				return false
	return true


# --- map help ---------------------------------------------------------------------------------

func help_active() -> bool:
	return Episode.intro_shown and phase != "done"

func help_target() -> String:
	return "clinic"

func help_line() -> Array:
	return []


# --- debug ---------------------------------------------------------------------------------

func debug_text() -> String:
	return "%s" % phase


func debug_jumps() -> Array[Callable]:
	return [debug_morning, debug_afternoon, debug_canela, debug_carlos]


func _debug_go(p: String) -> void:
	Episode.reset()
	Episode.debug_enter(7)
	phase = p
	shown = p != "morning"
	Episode.go_to(ClinicPlace.SCENE)

## 1: the clinic's morning, from Juan's hello.
func debug_morning() -> void:
	_debug_go("morning")

## 2: the afternoon wave.
func debug_afternoon() -> void:
	_debug_go("afternoon")

## 3: Rosa and Canela.
func debug_canela() -> void:
	_debug_go("canela")

## 4: Carlos, after hours.
func debug_carlos() -> void:
	_debug_go("carlos")
