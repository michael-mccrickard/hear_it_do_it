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
##                the player's "¿Qué le pasa?", what hurts, a click on the
##                body chart, the player's question about it ("Cuénteme más
##                sobre su rodilla.") and where it came from, and a seat in
##                the waiting room. Then Juan calls them in one at a time by
##                complaint ("Llama a la persona que tiene dolor de cabeza.").
##                In the exam room he checks it with them ("¿Le duele la
##                cabeza?" / "Sí, doctor."), asks for two or three remedies
##                ("Dale el agua.") and whether there's anything else: three
##                of the four have a second complaint, handled the same way
##                there. They come back out and say goodbye.
##   "lunch"      "¡Qué día! Vamos a comer." The clock jumps to 1:00.
##   "afternoon"  Four more: Julia, Manuel and two of the
##                morning's patients back again (one man, one woman: "¡Hola
##                otra vez! Ahora me duele otra cosa."). Harder complaints:
##                left and right, and pairs.
##   "canela"     Rosa brings Canela: "A Canela le duele la pata."
##   "carlos"     After hours, Carlos: "Me duele... el corazón." In the exam
##                room Juan finds nothing wrong; Carlos is in love with Julia.
## Leaving the clinic partway comes back to the same patient (at_desk, called,
## in_exam); lunch and Canela's visit start over.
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

## What can hurt. Each wave draws two major bones, a major organ and a head
## part, for its four patients in any order (CATEGORIES), and no part twice.
const LIMBS := ["rodilla", "hombro", "codo", "mano", "brazo", "pie", "pierna"]
const BONES := LIMBS + ["espalda", "cuello"]
const ORGANS := ["cabeza", "estomago", "pulmones"]
const HEAD_PARTS := ["ojo", "oido", "nariz"]
const CATEGORIES := [BONES, BONES, ORGANS, HEAD_PARTS]
## Always said in the plural ("Me pican los ojos.").
const ALWAYS_PLURAL := ["ojo", "pulmones"]
## Said with a side in the afternoon ("la rodilla derecha"), and the ones that
## can also be both ("las rodillas").
const WITH_SIDE := LIMBS + ["oido"]
const PAIRS := ["rodilla", "pie"]

## Where it came from (_draw_answer): kind -> how likely, against the others in
## its list. "idk": they may not know (DONT_KNOW): never more than one in a
## wave, and only by DONT_KNOW_CHANCE, whatever its number here.
const DONT_KNOW_CHANCE := 0.15
const CAUSES_BONE_M := {"sport": 2, "fall": 1, "work": 1}
const CAUSES_BONE_F := {"fall": 1, "work": 1, "idk": 1}
## The head and the stomach. A woman always has a reason: FIGHTS, or stress.
const CAUSES_HEAD_M := {"stress": 1, "idk": 1}
const CAUSES_HEAD_F := {"fight": 1, "stress": 1}
const CAUSES_LUNGS_M := {"cold": 1, "allergy": 1, "idk": 1}
const CAUSES_LUNGS_F := {"cold": 1, "allergy": 1}
const CAUSES_OF := {
	"ojo": {"cold": 1, "allergy": 1},
	"oido": {"cold": 1, "idk": 1},
	"nariz": {"cold": 1, "allergy": 1, "idk": 1},
}
## Jorge and Gabriel play sports together (nobody else does): soccer for the
## legs, baseball for the arms, the back and the neck.
const SPORTS_BUDDY := {"jorge": "baker", "baker": "jorge"}
## Who only hurts these parts in a fall, to match their photo (Manuel is
## holding his leg).
const FALL_PARTS := {"manuel": ["rodilla", "pierna", "pie"]}
const SOCCER_PARTS := ["rodilla", "pierna", "pie"]
## Where each works (ClinicPhrases.PLACES), for overwork and falls. A fall is
## as likely there as in the park or in one of the town's other places.
## (Manuel is taking over the post office from Jorge; Episode 4 still has Jorge.)
const WORKPLACES := {
	"jorge": ["stand"], "baker": ["bakery", "cafe"], "dress_owner": ["clothing", "cafe"],
	"isabella": ["garden"], "lucia": ["office"], "manuel": ["post"],
}
const TOWN := ["stand", "post", "bakery", "cafe", "clothing", "drinks"]
## (Isabella has none: with her it's always the pets.)
const STRESS := {
	"jorge": "e7_stress_jorge", "baker": "e7_stress_cafe", "dress_owner": "e7_stress_cafe",
	"lucia": "e7_stress_lucia", "manuel": "e7_stress_manuel",
}
## Julia and Rosa are friends, but they argue. Isabella argues with her pets.
const FIGHTS := {
	"dress_owner": ["e7_fight_rosa"],
	"isabella": ["e7_fight_cat", "e7_fight_monkey", "e7_fight_squirrel"],
}
## Isabella's pets: the player checks they heard right ("¿Discutió con su
## gata?"), and she says what the animal is like. A running joke: it sounds
## like an insult, but it's the pet's name, which we only find out in a later
## episode, so each pet always gets its own. Line -> [the player's, hers].
const PETS := {
	"e7_fight_cat": ["e7_you_cat", "e7_pet_rascal_f"],          # Pícara / Rascal
	"e7_fight_monkey": ["e7_you_monkey", "e7_pet_devil_m"],     # Diablito / Devil
	"e7_fight_squirrel": ["e7_you_squirrel", "e7_pet_beast_f"], # Bestia / Beast
}
## The plot points every day has to have, whatever else is drawn: in each wave,
## [one of these people, the kind of cause]. Each comes up as their first or
## their second complaint.
const PLOT := {
	"morning": [[["jorge", "baker"], "sport"], [["isabella"], "fight"]],
	"afternoon": [[["dress_owner"], "fight"]],
}
## The patients' photos (art/patient_photos/): the places (the same keys as
## ClinicPhrases.PLACES), whose figures aren't named like their speaker id, and
## the figures too wide for the board's shape: how much of the picture's width shows.
const PHOTO_PLACES := ["stand", "post", "bakery", "cafe", "clothing", "drinks", "park", "garden", "office"]
const PHOTO_NAMES := {"baker": "gabriel", "dress_owner": "julia"}
const PHOTO_WIDE := {
	"isabella_cat_argument": 540.0,
	"isabella_monkey_argument": 510.0,
	"isabella_squirrel_argument": 670.0,
	"jorge_fallen": 520.0,
	"jorge_gabriel_baseball": 620.0,
	"jorge_gabriel_soccer": 660.0,
	"lucia_fallen": 550.0,
	"rosa_julia_argument": 520.0,
}
## The parts that go with those causes.
const PLOT_PARTS := {"sport": BONES, "fight": ["cabeza", "estomago"]}
## The remedies for a complaint: [always, then these, and only if those have
## all been given to this patient already, these]. Two or three are drawn
## (_draw_items), the least used in the wave first.
const REMEDIES_COLD := [["termometro", "agua"], ["medicina"], ["aspirina", "bolsa"]]  # a cold, allergies, the lungs
const REMEDIES_COLD_DROPS := [["termometro", "agua"], ["gotas"], ["medicina", "aspirina"]]  # the same in the eyes or ears
const REMEDIES := {
	"rodilla": [["aspirina"], ["hielo", "venda", "muleta"], ["medicina"]],
	"pierna": [["aspirina"], ["hielo", "venda", "muleta"], ["medicina"]],
	"pie": [["aspirina"], ["hielo", "venda", "muleta"], ["medicina"]],
	"codo": [["aspirina"], ["hielo", "venda"], ["medicina"]],
	"brazo": [["aspirina"], ["hielo", "venda"], ["medicina"]],
	"mano": [["aspirina"], ["hielo", "venda"], ["medicina"]],
	"hombro": [["aspirina"], ["hielo", "bolsa"], ["medicina"]],
	"espalda": [["aspirina"], ["hielo", "bolsa"], ["medicina"]],
	"cuello": [["aspirina"], ["hielo", "bolsa"], ["medicina"]],
	"cabeza": [[], ["aspirina", "agua", "hielo"], ["medicina"]],
	"estomago": [[], ["medicina", "agua", "bolsa"], ["aspirina"]],
	"oido": [[], ["gotas", "medicina", "bolsa"], ["aspirina"]],
	"nariz": [[], ["hielo", "medicina", "aspirina"], ["agua"]],
}
## How many of a wave's four have a second complaint in the exam room.
const SECONDS := 3
const COLD := "e7_cold"                # Tengo un resfriado.
const ALLERGY := "e7_allergy"          # Tengo alergias.
## The exchange in the exam room, by EXCHANGE_OF's kinds: Juan's questions, each
## with the answers it can get, and what he prescribes at the end ("Rx").
## Sports: the first Rx is SPORT_RX's. A fall gets one of its two questions,
## when or where; so does a quarrel with a pet (_asks_for). The rest of the
## causes (they don't know, stress, Julia and Rosa, overwork) get the "habits" ones.
const EXCHANGE := {
	"sport": {"asks": ["e7_q_often"], "rx": ["", "e7_rx_stretch"]},
	"fall": {"asks": ["e7_q_fall", "e7_q_where"], "rx": ["e7_rx_floors", "e7_rx_shoes"]},
	"cold": {"asks": ["e7_q_long"], "rx": ["e7_rx_fluids", "e7_rx_rest"]},
	"pet": {"asks": ["e7_q_had", "e7_q_pets"], "rx": ["e7_rx_yoga", "e7_rx_sleep"]},
	"habits": {"asks": ["e7_q_sleep", "e7_q_exercise"], "rx": ["e7_rx_yoga", "e7_rx_sleep", "e7_rx_exercise"]},
}
const ANSWERS := {
	"e7_q_often": ["e7_a_often1", "e7_a_often2", "e7_a_often3"],  # Dos o tres veces por semana. / ... / Todos los días.
	"e7_q_fall": ["e7_a_fall1", "e7_a_fall2", "e7_a_fall3"],      # Ayer. / Hace dos días. / La semana pasada.
	"e7_q_long": ["e7_a_long1", "e7_a_long2", "e7_a_long3", "e7_a_long4", "e7_a_long5", "e7_a_long6"],  # Desde hace dos días. / ... / Desde hace dos semanas.
	"e7_q_sleep": ["e7_a_yes", "e7_a_no", "e7_a_kind"],           # Sí. / No. / Más o menos.
	"e7_q_exercise": ["e7_a_yes", "e7_a_no", "e7_a_kind"],
}
## The questions whose words or answers go with the complaint:
const Q_WHERE := "e7_q_where"          # ¿Dónde se cayó? ("e7_a_where_" + place: En la panadería. Había harina en el piso.)
const Q_HAD := "e7_q_had_"             # + pet: ¿Desde hace cuánto tiene a su gata?
const HAD := ["e7_a_had1", "e7_a_had2", "e7_a_had5"]  # Desde hace un año. / dos / cinco años.
const Q_PETS := "e7_q_pets"            # ¿Tiene otras mascotas? ("e7_a_pets_" + pet: the other two, or PETS_MANY)
const PETS_MANY := "e7_a_pets_many"    # Sí. ¡Demasiadas!
## They exercise too much already, and that's why they keep getting hurt: asked
## whether they exercise, they always say yes, and they're never told to do more.
const EXERCISERS := ["jorge", "baker"]
const SPORT_RX := {"soccer": "e7_rx_soccer", "baseball": "e7_rx_baseball"}  # Menos fútbol. / Menos béisbol.
## What each habits question leads to, unless the answer was yes.
const HABIT_RX := {"e7_q_sleep": "e7_rx_sleep", "e7_q_exercise": "e7_rx_exercise"}  # Descanse más. / Haga más ejercicio.
## Isabella's, about the pet she argued with (+ pet): the first thing he
## prescribes for it is one of these.
const PET_RX := ["e7_rx_petrest_", "e7_rx_peteasy_", "e7_rx_petlove_"]
const RX_YOGA := "e7_rx_yoga"          # Pruebe el yoga.
## The last thing he says, whenever they've been given one of these.
const RX_MEDICINE := "e7_rx_medicine"  # Tome su medicina.
const MEDICINES := ["medicina", "aspirina"]
const RX_DROPS := "e7_rx_drops"        # Use sus gotas.
## How often he prescribes a second thing.
const SECOND_RX_CHANCE := 0.4
## After the thermometer: fever, a little, none. How likely each is, by where
## the complaint came from (allergies don't give one).
const FEVERS := ["e7_fever", "e7_fever_slight", "e7_fever_none"]  # Tiene fiebre. / Tiene un poco de fiebre. / No tiene fiebre.
const FEVER_CHANCES := {"cold": [2, 2, 1], "allergy": [0, 0, 1], "other": [1, 1, 2]}
## About a photo of somewhere the patient hasn't named (unnamed_place).
const Q_PHOTO := "e7_q_photo"          # ¿Dónde fue esto? ("e7p_at_" + place: En el parque.)
const DONT_KNOW := ["e7_idk1", "e7_idk2", "e7_idk3"]  # No sé. / No sé cómo pasó. / No me preguntes por qué.

# The story lines (Phrases).
const NOTE_LINE := "e7_note"           # Juan (the card): Hoy abro la clínica nueva...
const J_HELLO := "e7_j1"               # ¡Buenos días! Soy Juan. Soy el doctor.
const J_CLINIC := "e7_j2"              # Esta es la clínica nueva.
const J_HELP := "e7_j3"                # Necesito tu ayuda aquí.
const WHATS_WRONG := "e7_que"          # Juan, and the player's button: ¿Qué le pasa?
const WHAT_HAPPENED := "e7_que_paso"   # the player: ¿Qué pasó?
const J_LOOK := "e7_j_look"            # Mira.
const J_GOOD := "e5_r1"                # Muy bien.
const J_YOU := "e7_j_you"              # Ahora tú.
const J_COME_IN := "e7_j_pase"         # Pase, por favor.
const J_SIT := "e7_j_sit"              # Siéntese, por favor. (heard through the door)
const J_PLEASE := "e7_j_please"        # Por favor, (before a list of remedies, joined to it)
const J_LAST := "e7_j_last"            # Haz pasar a la última persona. (the call for the wave's last patient)
const J_MORE := ["e7_j_more1", "e7_j_more2", "e7_j_more3"]  # ¿Alguna otra molestia? / ¿Algún otro problema? / ¿Algún otro síntoma?
const J_NOT_THAT := "e7_j_no"          # No, eso no.
const J_LUNCH := "e7_j_lunch"          # ¡Qué día! Vamos a comer.
const J_VET := "e7_j_vet"              # ¡Pero soy doctor, no veterinario!
const J_ROSA := "e7_j_rosa"            # Dale la venda a Rosa.
const J_CLOSE := "e7_j_close"          # Ya está. ¡Hasta mañana!
const J_SEE := ["e7_j_see1", "e7_j_see2", "e7_j_see3"]  # Ah, sí. Ya veo. / Sí, sí. Entiendo. / Ajá. Eso lo explica todo. (a patient's photo)
const J_HMM := "e7_j_hmm"              # Hmmmm... (looking at the chart)
const J_HEART_OK := "e7_j_heart_ok"    # Su corazón está bien.
const J_LOVE := "e7_j_love"            # ¿Enamorado? ¿De quién?
const J_AYAY := "e7_j_ayay"            # ¡Ay, ay, ay!
const MORNING_HI := "e7_bd"            # Buenos días.
const AFTERNOON_HI := "e7_bt"          # Buenas tardes.
const THERE := "e7_there"              # Sí, ahí.
const NO_NO := "e6_nono"               # No, no.
const NOT_ME := "e7_me"                # ¿Yo? No, no.
const NO_MORE := "e7_no_more"          # No, doctor. Eso es todo.
const YES_DOC := "e7_yes_doc"          # Sí, doctor.
const PHOTO := "e7_photo"              # Tengo una foto. (the patient, in the exam room)
const ARGUMENT := "e7_argument"        # Tuve una discusión muy fuerte. (before the photo of a quarrel)
const BYE := "e7_bye"                  # Gracias, doctor. Adiós.
const THANKS_DOC := "e7_thanks_doc"    # ¡Gracias, doctor!
const AGAIN := "e7_again"              # ¡Hola otra vez! (a returning patient's greeting)
const SOMETHING_ELSE := "e7_other"     # Ahora me duele otra cosa.
const LAUGH := "e7_laugh"              # ¡Ja, ja, ja!
const ROSA_PAW := "e7_r_paw"           # A Canela le duele la pata.
const CARLOS_HEART := "e7_ca_heart"    # Me duele... el corazón.
const CARLOS_LOVE := "e7_ca_love"      # No, doctor. Estoy enamorado.
const CARLOS_PHOTOS := "e7_ca_photos"  # Tengo fotos.
## Then his story, a line and its photo (art/patient_photos/carlos/) at a time,
## and the lines about Gabriel, which he says angrily.
const CARLOS_STORY := [
	["e7_ca_s1", "carlos_1_julia"],        # Se llama Julia.
	["e7_ca_s2", "carlos_2_beautiful"],    # Es hermosa.
	["e7_ca_s3", "carlos_3_hair"],         # Tiene el pelo largo y oscuro.
	["e7_ca_s4", "carlos_4_store"],        # Es la dueña de la tienda de ropa.
	["e7_ca_s5", "carlos_5_met"],          # Conoció al panadero, Gabriel.
	["e7_ca_s6", "carlos_6_friends"],      # Se hicieron amigos.
	["e7_ca_s7", "carlos_7_love"],         # Se enamoraron.
	["e7_ca_s8", "carlos_8_cafe"],         # Abrieron un café juntos.
	["e7_ca_s9", "carlos_9_i_love_her"],   # La amo.
	["e7_ca_s10", "carlos_10_sad"],        # Estoy muy triste.
]
const CARLOS_ANGRY := ["e7_ca_s5", "e7_ca_s6", "e7_ca_s7", "e7_ca_s8"]

## Help ladder: seconds with no action before the next cue.
@export var response_window_s := 8.0
## Pause between one line and the next in a turn (s).
@export_range(0.0, 1.5, 0.05) var line_gap_s := 1.0

## "arrive", "morning", "lunch", "afternoon", "canela", "carlos", "done".
var phase := "arrive"
## Each wave's patients, in the order they come in: {who, gender, lead (a line
## said before the complaint, or ""), returning (bool), first (a complaint),
## second (another one, in the exam room, or {}), more (Juan's line asking if
## there's another)}. A complaint: {c ({part, side, plural}), question (the
## player's, about it), answer (where it came from), ask and reply (the player
## and the patient once more: PETS; or ""), photo (photo_for's, or {}), see
## (Juan's line about it), asks (Juan's questions in the exam room: [question,
## answer] each), items (the remedies, in order), fever (what he says after the
## thermometer), rx (what he prescribes: the first is said by name, ClinicPhrases.rx_id),
## hurts (the chart regions, once the player has clicked)}.
var morning: Array = []
var afternoon: Array = []
## The order Juan calls each wave's patients in (indexes into the wave).
var morning_calls: Array = []
var afternoon_calls: Array = []
## Who has answered what in the exam room today: {who: {question: answer}}, so
## they say the same if they're asked again (a fall is a new one each time).
var _habits := {}
## Juan has shown how the chart works (the first patient of the day).
var shown := false
## Where the wave is, for coming back to it: Juan has said hello, how many
## patients have been to the desk, how many have been seen by Juan.
var welcomed := false
var at_desk := 0
var called := 0
## 1 while the patient Juan has called is in the exam room (Carlos too), 2 from
## Carlos's photos on; 0 in the waiting room.
var in_exam := 0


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
	welcomed = false
	at_desk = 0
	called = 0
	in_exam = 0
	help.level = 0
	_draw_day()
	changed.emit()


## `morning` and `afternoon` too: what hurts is written into them (`hurts`).
func state_vars() -> Array:
	return ["phase", "morning", "afternoon", "shown", "welcomed", "at_desk", "called", "in_exam"]


## By the patient's name, the one Juan is calling too: it gives away who he
## means, but the list is for reviewing, so being easy to find matters more.
func scene_title(place_id: String) -> String:
	if place_id != "clinic":
		return ""
	match phase:
		"arrive", "morning", "afternoon":
			if phase != "afternoon" and not welcomed:
				return _title("ep7_scene_welcome")
			if at_desk < wave().size():
				return _patient_title("ep7_scene_desk", wave()[at_desk]["who"])
			return _patient_title("ep7_scene_exam" if in_exam > 0 else "ep7_scene_next", wave()[wave_calls()[called]]["who"])
		"lunch":
			return _title("ep7_scene_lunch")
		"canela":
			return _title("ep7_scene_canela")
		"carlos":
			if in_exam == 2:
				return _title("ep7_scene_story")
			return _patient_title("ep7_scene_exam", "wine_seller") if in_exam == 1 else _title("ep7_scene_last")
	return ""


func _patient_title(id: String, who: String) -> String:
	return _title(id).replace("{who}", Cafe6Phrases.name_of(who, Episode.language))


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
		J_COME_IN, J_NOT_THAT, J_LUNCH, J_VET, J_ROSA, J_CLOSE, J_HMM, J_HEART_OK, J_LOVE, J_AYAY,
		MORNING_HI, AFTERNOON_HI, J_SIT, J_PLEASE, J_LAST] + J_MORE + J_SEE
	juan.append_array(ANSWERS.keys() + [Q_WHERE, Q_PETS] + PETS.keys().map(func(x): return Q_HAD + pet_of(x)) + SPORT_RX.values() + [RX_MEDICINE, RX_DROPS])
	for kind in EXCHANGE:
		juan.append_array(EXCHANGE[kind]["rx"].filter(func(x): return x != ""))
	juan.append_array(ClinicPhrases.give_ids() + FEVERS + [Q_PHOTO])
	for line in PETS:
		juan.append_array(PET_RX.map(func(x): return x + pet_of(line)))
	for p in PATIENTS:
		juan.append_array(rx_for_anyone(p).map(func(x): return ClinicPhrases.rx_id(p, x)))
	var out := {JUAN: juan, YOU: [WHATS_WRONG, WHAT_HAPPENED] + PETS.values().map(func(x): return x[0])}
	for p in PATIENTS:
		var lines: Array = [THERE, NO_NO, NOT_ME, YES_DOC, NO_MORE, BYE, AFTERNOON_HI, PHOTO]
		if p in MORNING:
			lines.append_array([MORNING_HI, AGAIN, SOMETHING_ELSE])
		lines.append_array(complaints_for(p).map(func(c): return ClinicPhrases.hurt_id(c)))
		lines.append_array(cause_lines_for(p))
		for q in ANSWERS:
			if q != "e7_q_often" or SPORTS_BUDDY.has(p):
				lines.append_array(ANSWERS[q].filter(func(x): return not x in lines))
		lines.append_array(photo_places(p).map(func(x): return "e7p_at_" + x))
		lines.append_array(cause_lines_for(p).filter(func(x): return x.begins_with("e7p_fall_")).map(where_line))
		if FIGHTS.has(p):
			lines.append(ARGUMENT)
		if FIGHTS.get(p, []).any(func(x): return PETS.has(x)):
			lines.append_array(HAD + [PETS_MANY] + PETS.keys().map(func(x): return "e7_a_pets_" + pet_of(x)))
		out[p] = lines
	# Juan calls and checks only the complaints someone can have.
	var asked := {}
	var questions := {}  # the player's
	for p in PATIENTS:
		for c in complaints_for(p):
			asked[ClinicPhrases.question_id(c)] = true
			asked[ClinicPhrases.call_id(c)] = true
			questions[ClinicPhrases.more_id("more", c)] = true
			questions[ClinicPhrases.us_id(ClinicPhrases.more_id("more", c))] = true
			questions[ClinicPhrases.more_id("why", c)] = true
	juan.append_array(asked.keys())
	out[YOU] = out[YOU] + questions.keys()
	out["rosa"] = [AFTERNOON_HI, ROSA_PAW, THANKS_DOC, LAUGH]
	out["wine_seller"] = [AFTERNOON_HI, CARLOS_HEART, CARLOS_LOVE, CARLOS_PHOTOS] + CARLOS_STORY.map(func(x): return x[0])
	return out


## Every complaint a patient can draw (their recordings): the morning's four
## can come back in the afternoon; Julia and Manuel only come then.
static func complaints_for(who: String) -> Array:
	var out: Array = []
	for part in BONES + ORGANS + HEAD_PARTS:
		if who in MORNING:
			out.append_array(_complaints(part, false))
		for c in _complaints(part, true):
			if not out.has(c):
				out.append(c)
	return out


## The ways a part can be complained about, in the morning or the afternoon.
static func _complaints(part: String, afternoon_: bool) -> Array:
	if part in ALWAYS_PLURAL:
		return [{"part": part, "side": "", "plural": true}]
	if not afternoon_ or not part in WITH_SIDE:
		return [{"part": part, "side": "", "plural": false}]
	var out: Array = [{"part": part, "side": "r", "plural": false}, {"part": part, "side": "l", "plural": false}]
	if part in PAIRS:
		out.append({"part": part, "side": "", "plural": true})
	return out


## Every prescription patient `who` can get (Juan's recordings, by name)
## RX_MEDICINE and RX_DROPS always come after one of these, so never by name.
static func rx_for_anyone(who: String) -> Array:
	var out: Array = []
	for kind in ["fall", "cold"]:
		out.append_array(EXCHANGE[kind]["rx"])
	out.append_array(["e7_rx_sleep", RX_YOGA])
	if not who in EXERCISERS:
		out.append("e7_rx_exercise")
	if SPORTS_BUDDY.has(who):
		out.append_array(SPORT_RX.values() + ["e7_rx_stretch"])
	for line in FIGHTS.get(who, []):
		if PETS.has(line):
			out.append_array(PET_RX.map(func(x): return x + pet_of(line)))
	return out


## Where a photo of `who` with a cold or allergies can be: anywhere in town, and
## their own garden or office, not somebody else's.
static func photo_places(who: String) -> Array:
	return PHOTO_PLACES.filter(func(x): return not x in ["garden", "office"] or x in WORKPLACES[who])


## Every line a patient can say about where it came from.
static func cause_lines_for(who: String) -> Array:
	var out: Array = []
	for at in ["park"] + WORKPLACES[who] + TOWN:
		if not out.has("e7p_fall_" + at):
			out.append("e7p_fall_" + at)
	for at in WORKPLACES[who]:
		out.append("e7p_work_" + at)
	if SPORTS_BUDDY.has(who):
		out.append_array(["e7p_soccer_" + SPORTS_BUDDY[who], "e7p_baseball_" + SPORTS_BUDDY[who]])
	if STRESS.has(who):
		out.append(STRESS[who])
	out.append_array([COLD, ALLERGY])
	for line in FIGHTS.get(who, []):
		out.append(line)
		if PETS.has(line):
			out.append(PETS[line][1])
	out.append_array(DONT_KNOW)
	return out


# --- the day's draws ---------------------------------------------------------------------

func _draw_day() -> void:
	_habits = {}
	morning = _draw_wave(["jorge"] + shuffled(MORNING.slice(1)), false)
	morning_calls = shuffled(range(morning.size()))
	var back: Array = [pick(RETURNING_M), pick(RETURNING_F)]
	afternoon = _draw_wave(shuffled(AFTERNOON_NEW + back), true)
	afternoon_calls = shuffled(range(afternoon.size()))


func _draw_wave(order: Array, afternoon_: bool) -> Array:
	var out: Array = []
	var seen := {"parts": [], "lines": [], "items": {}, "questions": [], "sees": []}
	if afternoon_:  # Isabella, back again, has had it out with another pet
		for p in morning:
			for r in [p["first"], p["second"]]:
				if PETS.has(r.get("answer", "")):
					seen["lines"].append(r["answer"])
	# Everyone's category, and the second complaints' (one of each kind, each a
	# different one from that patient's first), drawn until the wave's plot
	# points (PLOT) have somewhere to go.
	var plot: Array = PLOT["afternoon" if afternoon_ else "morning"].map(func(x): return [order.find(pick(x[0])), x[1]])
	var firsts: Array = []
	var who_else: Array = []
	var cats: Array = []
	var drawn := false
	while not drawn:
		firsts = shuffled(CATEGORIES)
		who_else = shuffled(range(order.size())).slice(0, SECONDS)
		cats = shuffled([BONES, ORGANS, HEAD_PARTS])
		drawn = not range(SECONDS).any(func(i): return cats[i] == firsts[who_else[i]]) \
			and plot.all(func(x):
				var group: Array = BONES if x[1] == "sport" else ORGANS
				var i: int = who_else.find(x[0])
				return firsts[x[0]] == group or (i >= 0 and cats[i] == group))
	# "Which cause this complaint must have" ("": any).
	var must := func(i: int, group: Array) -> String:
		for x in plot:
			if x[0] == i and group == (BONES if x[1] == "sport" else ORGANS):
				return x[1]
		return ""
	for n in order.size():
		var who: String = order[n]
		var p := {"who": who, "gender": GENDER[who], "lead": "", "returning": afternoon_ and who in MORNING,
			"first": {}, "second": {}, "more": ""}
		p["first"] = _draw_complaint(who, firsts[n], afternoon_, seen, [], must.call(n, firsts[n]))
		if p["returning"] and not ClinicPhrases.ITCHY.has(p["first"]["c"]["part"]):
			p["lead"] = SOMETHING_ELSE
		out.append(p)
	for i in SECONDS:
		var p: Dictionary = out[who_else[i]]
		p["second"] = _draw_complaint(p["who"], cats[i], afternoon_, seen, p["first"]["items"], must.call(who_else[i], cats[i]))
	var more: Array = shuffled(J_MORE)
	for i in out.size():
		out[i]["more"] = more[i % more.size()]
		_draw_exchanges(out[i])
	return out


## One complaint. `seen` is what the wave has had so far (nothing comes up
## twice while there's something new left), `given` the remedies this patient
## has had already, `cause` the kind of cause it must have ("": any).
func _draw_complaint(who: String, parts: Array, afternoon_: bool, seen: Dictionary, given: Array, cause := "") -> Dictionary:
	if cause != "":
		parts = PLOT_PARTS[cause]
	var part: String = pick(parts.filter(func(x): return not x in seen["parts"]))
	seen["parts"].append(part)
	var c: Dictionary = pick(_complaints(part, afternoon_))
	if seen["questions"].is_empty():
		seen["questions"] = shuffled(["more", "why", "what"])
	var q: String = seen["questions"].pop_back()
	var out := {"c": c, "question": WHAT_HAPPENED if q == "what" else ClinicPhrases.more_id(q, c),
		"answer": _draw_answer(who, part, seen["lines"], cause), "ask": "", "reply": "", "photo": {}, "see": "", "asks": [], "rx": [], "fever": "", "items": [], "hurts": []}
	seen["lines"].append(out["answer"])
	if PETS.has(out["answer"]):
		out["ask"] = PETS[out["answer"]][0]
		out["reply"] = PETS[out["answer"]][1]
	out["items"] = _draw_items(part, out["answer"], given, seen["items"])
	if "termometro" in out["items"]:
		out["fever"] = _draw_fever(out["answer"])
	out["photo"] = photo_for(who, out["answer"], pick(photo_places(who)))
	if seen["sees"].is_empty():
		seen["sees"] = shuffled(J_SEE)
	out["see"] = seen["sees"].pop_back()
	return out


func _draw_fever(answer: String) -> String:
	var chances: Array = FEVER_CHANCES["cold" if answer == COLD else ("allergy" if answer == ALLERGY else "other")]
	var bag: Array = []
	for i in FEVERS.size():
		for n in chances[i]:
			bag.append(FEVERS[i])
	return pick(bag)


## Whether the patient says where complaint `r` came from again (its `answer`)
## when they show its photo: always, unless they have something else to say
## about it. That's a quarrel ("Tuve una discusión muy fuerte.", as they bring
## it out) and a fall Juan asks the place of ("Había harina en el piso.").
static func says_again(r: Dictionary) -> bool:
	return not r["photo"].is_empty() and not r["answer"].begins_with("e7_fight_") \
			and not r["asks"].any(func(ask): return ask[0] == Q_WHERE)


## The place in the photo of complaint `r`, if the patient hasn't said it: only
## a fall, overwork, and stress at the café or the office name theirs. "" if they
## have, or there's no photo.
static func unnamed_place(r: Dictionary) -> String:
	var a: String = r["answer"]
	if r["photo"].is_empty() or a.begins_with("e7p_fall_") or a.begins_with("e7p_work_") \
			or a in ["e7_stress_cafe", "e7_stress_lucia"]:
		return ""
	return r["photo"]["place"]


## Which EXCHANGE goes with where it came from (`answer`).
static func exchange_of(answer: String) -> String:
	if answer in [COLD, ALLERGY]:
		return "cold"
	if PETS.has(answer):
		return "pet"
	match answer.trim_prefix("e7p_").get_slice("_", 0):
		"soccer", "baseball":
			return "sport"
		"fall":
			return "fall"
	return "habits"


## "cat", "monkey" or "squirrel", from the line about the quarrel.
static func pet_of(answer: String) -> String:
	return answer.trim_prefix("e7_fight_")


## Where a fall was, in more detail, from the line about it.
static func where_line(answer: String) -> String:
	return "e7_a_where_" + answer.trim_prefix("e7p_fall_")


## What Juan asks patient `p` about each complaint, what they say, and what he
## prescribes for it. Two complaints of the same kind share the questions and
## the prescriptions between them, so he doesn't repeat himself.
func _draw_exchanges(p: Dictionary) -> void:
	var rs: Array = [p["first"], p["second"]].filter(func(r): return not r.is_empty())
	var kinds: Array = rs.map(func(r): return exchange_of(r["answer"]))
	var twice: bool = kinds.size() == 2 and kinds[0] == kinds[1]
	# These share their prescriptions, so one each.
	var share: bool = twice or kinds.size() == 2 and kinds.all(func(k): return k in ["habits", "pet"])
	var asked: Array = []
	var issued: Array = []
	for i in rs.size():
		var r: Dictionary = rs[i]
		var asks: Array = EXCHANGE[kinds[i]]["asks"]
		if kinds[i] in ["fall", "pet"]:
			# One of them: not the one from this visit's other fall, or that she
			# has answered already today.
			var fresh: Array = asks.filter(func(q): return not q in asked and not _habits.get(p["who"], {}).has(q))
			asks = [pick(fresh if not fresh.is_empty() else asks)]
		elif twice:
			asks = asks.slice(i, i + 1)  # (the second cold: nothing left to ask)
		asked.append_array(asks)
		r["asks"] = asks.map(func(q): return _draw_ask(p["who"], q, r["answer"]))
		var rx: Array = _rx_for(p["who"], kinds[i], r).filter(func(x): return not x in issued)
		var n := 2 if not share and rng.randf() < SECOND_RX_CHANCE else 1
		r["rx"] = rx.slice(0, n)
		issued.append_array(r["rx"])
		var place := unnamed_place(r)
		if place != "":
			r["asks"].push_front([Q_PHOTO, "e7p_at_" + place])
	var given: Array = []
	for r in rs:
		given.append_array(r["items"])
	if given.any(func(x): return x in MEDICINES):
		rs[-1]["rx"].append(RX_MEDICINE)
	if "gotas" in given:
		rs[-1]["rx"].append(RX_DROPS)


## [question, answer] for `question` about the complaint that came from `answer`.
func _draw_ask(who: String, question: String, answer: String) -> Array:
	match question:
		Q_WHERE:
			return [question, where_line(answer)]
		"e7_q_had":
			return [Q_HAD + pet_of(answer), pick(HAD)]
		Q_PETS:
			_habits[who] = _habits.get(who, {})
			_habits[who][question] = pick(["e7_a_pets_" + pet_of(answer), PETS_MANY])
			return [question, _habits[who][question]]
	return [question, _draw_reply(who, question)]


func _draw_reply(who: String, question: String) -> String:
	if question == "e7_q_fall":
		return pick(ANSWERS[question])
	# Jorge and Gabriel play together: the same for both.
	var key: String = "sports" if question == "e7_q_often" else who
	if not _habits.has(key):
		_habits[key] = {}
	if not _habits[key].has(question):
		_habits[key][question] = "e7_a_yes" if question == "e7_q_exercise" and who in EXERCISERS else pick(ANSWERS[question])
	return _habits[key][question]


## What he can prescribe for complaint `r`, the best first.
func _rx_for(who: String, kind: String, r: Dictionary) -> Array:
	if kind == "sport":
		return shuffled([SPORT_RX[r["answer"].trim_prefix("e7p_").get_slice("_", 0)], "e7_rx_stretch"])
	if kind == "pet":
		# One about the pet (not one she's had today, about another), then the rest.
		var had: Array = _habits.get(who, {}).get("pet_rx", [])
		var line: String = pick(PET_RX.filter(func(x): return not x in had))
		_habits[who] = _habits.get(who, {})
		_habits[who]["pet_rx"] = had + [line]
		return [line + pet_of(r["answer"])] + shuffled(EXCHANGE[kind]["rx"])
	if kind != "habits":
		return shuffled(EXCHANGE[kind]["rx"])
	var needs: Array = r["asks"].filter(func(a): return a[1] != "e7_a_yes").map(func(a): return HABIT_RX[a[0]])
	if who in EXERCISERS:
		return ["e7_rx_sleep", RX_YOGA]
	# Yoga does for anyone; what they said they do already is the last resort.
	return shuffled(needs) + [RX_YOGA] + HABIT_RX.values().filter(func(x): return not x in needs)


## The photo that goes with where it came from (`answer`): {place, figure, wide}
## for ClinicChart.show_photo, or {} if they don't know. `anywhere`: the place
## for a cold or allergies, which could be anywhere.
static func photo_for(who: String, answer: String, anywhere := "park") -> Dictionary:
	var person: String = PHOTO_NAMES.get(who, who)
	var kind := answer.trim_prefix("e7p_").get_slice("_", 0)
	if answer.begins_with("e7p_"):
		match kind:
			"fall":
				return _photo(answer.trim_prefix("e7p_fall_"), person + "_fallen")
			"work":
				return _photo(answer.trim_prefix("e7p_work_"), person + "_overworked")
			"soccer", "baseball":
				return _photo("park", "jorge_gabriel_" + kind)
	elif answer in [COLD, ALLERGY]:
		return _photo(anywhere, person + "_sneeze")
	elif answer == STRESS.get(who, ""):
		return _photo("cafe" if answer == "e7_stress_cafe" else WORKPLACES[who][0], person + "_distressed")
	elif PETS.has(answer):
		return _photo("garden", "isabella_%s_argument" % answer.trim_prefix("e7_fight_"))
	elif answer == "e7_fight_rosa":
		return _photo("clothing", "rosa_julia_argument")
	return {}


static func _photo(place: String, figure: String) -> Dictionary:
	return {"place": place, "figure": figure, "wide": PHOTO_WIDE.get(figure, 0.0)}


## Where it came from: a kind of cause by its chances (or `cause`), then one of
## its lines.
func _draw_answer(who: String, part: String, used: Array, cause := "") -> String:
	var chances := causes_for(who, part)
	if cause != "":
		chances = {cause: 1}
	elif chances.has("idk"):
		chances.erase("idk")
		if rng.randf() < DONT_KNOW_CHANCE and not used.any(func(x): return x in DONT_KNOW):
			return pick(DONT_KNOW)
	for fresh in [true, false]:
		var bag: Array = []
		for kind in chances:
			# The kind's lines, in groups that are as likely as each other.
			var groups: Array = _answer_groups(kind, who, part)
			if fresh:
				groups = groups.map(func(g): return g.filter(func(x): return not x in used))
			groups = groups.filter(func(g): return not g.is_empty())
			if not groups.is_empty():
				for n in chances[kind]:
					bag.append(groups)
		if not bag.is_empty():
			return pick(pick(pick(bag)))
	return DONT_KNOW[0]


func _answer_groups(kind: String, who: String, part: String) -> Array:
	match kind:
		"sport":
			return [[("e7p_soccer_" if part in SOCCER_PARTS else "e7p_baseball_") + SPORTS_BUDDY[who]]]
		"fall":
			var work: Array = WORKPLACES[who]
			var others: Array = TOWN.filter(func(x): return not x in work)
			return [work, others, ["park"]].map(func(g): return g.map(func(at): return "e7p_fall_" + at))
		"work":
			return [WORKPLACES[who].map(func(at): return "e7p_work_" + at)]
		"stress":
			return [[STRESS[who]]]
		"fight":
			return [FIGHTS[who]]
		"cold":
			return [[COLD]]
		"allergy":
			return [[ALLERGY]]
	return [DONT_KNOW]


## Two or three remedies, in any order. `count`: how often the wave
## has had each.
func _draw_items(part: String, answer: String, given: Array, count: Dictionary) -> Array:
	var lists: Array
	if answer in [COLD, ALLERGY] or part == "pulmones":
		lists = REMEDIES_COLD_DROPS if part in ["ojo", "oido"] else REMEDIES_COLD
	else:
		lists = REMEDIES[part]
		if part in ORGANS and answer in DONT_KNOW:
			lists = [["termometro"], lists[1], lists[2]]
	var out: Array = lists[0].filter(func(x): return not x in given)
	var n: int = pick([2, 3])
	for list in [lists[1], lists[2]]:
		if list == lists[2] and out.size() >= 2:
			break
		var rest: Array = shuffled(list.filter(func(x): return not x in given))
		while out.size() < n and not rest.is_empty():
			var least: String = rest[0]
			for x in rest:
				if count.get(x, 0) < count.get(least, 0):
					least = x
			rest.erase(least)
			out.append(least)
	out = shuffled(out)
	for x in out:
		count[x] = count.get(x, 0) + 1
	return out


## The kinds of cause for this patient and part, and how likely each is.
static func causes_for(who: String, part: String) -> Dictionary:
	var out := _causes(who, part)
	if not part in FALL_PARTS.get(who, [part]):
		out.erase("fall")
	return out


static func _causes(who: String, part: String) -> Dictionary:
	var man: bool = GENDER[who] == "m"
	if part in BONES:
		var bone: Dictionary = (CAUSES_BONE_M if man else CAUSES_BONE_F).duplicate()
		if not SPORTS_BUDDY.has(who):
			bone.erase("sport")
		return bone
	if part == "pulmones":
		return (CAUSES_LUNGS_M if man else CAUSES_LUNGS_F).duplicate()
	if part in ORGANS:
		var out: Dictionary = (CAUSES_HEAD_M if man else CAUSES_HEAD_F).duplicate()
		if not FIGHTS.has(who):
			out.erase("fight")
		if not STRESS.has(who):
			out.erase("stress")
		return out
	return CAUSES_OF[part].duplicate()


func wave() -> Array:
	return afternoon if phase == "afternoon" else morning


func wave_calls() -> Array:
	return afternoon_calls if phase == "afternoon" else morning_calls


# --- what Juan says --------------------------------------------------------------------

## The call for patient p: "Llama a la persona que tiene dolor de cabeza."
static func call_line(p: Dictionary) -> String:
	return ClinicPhrases.call_id(p["first"]["c"])


## What the patient says at the desk, after their greeting and the player's
## question: [lead line?, complaint], each its own turn.
static func complaint_turns(p: Dictionary) -> Array:
	var out: Array = []
	if p["lead"] != "":
		out.append([p["lead"]])
	out.append([ClinicPhrases.hurt_id(p["first"]["c"])])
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
			Episode.remember(pieces, sp)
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
			await Episode.get_tree().create_timer(line_gap_s, false).timeout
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
