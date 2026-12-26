class_name ClinicDay
extends Node2D
## Episode 7's act in the clinic (Episode7Story.place_component): the whole
## day at the front desk, phase by phase (Episode7Story.phase). Leaving the
## clinic partway comes back to the same patient: at the desk, being called, or
## in the exam room (Episode7Story.at_desk, called, in_exam).
##
## At the desk (_intake): a patient comes in and stands behind the desk,
## looking unwell. "Buenos días." / "Buenas tardes." (a returning patient:
## "¡Hola otra vez!"), then the player's reply button "¿Qué le pasa?" in the
## bar (clicking the patient does the same). They say what hurts; the player
## clicks that part on the chart (ClinicChart, _locate), whose board has shown
## their name and a lit outline since they got to the desk (_light_chart).
## Right: it fills red, the sign at the top says what's wrong ("Dolor de
## cabeza"), the outline goes back to normal, "Sí, ahí.", and the player asks about it with the next button (_ask_more:
## "Cuénteme más sobre su rodilla.", "¿Sabe por qué le duele la rodilla?" or
## "¿Qué pasó?") and they say where it came from. Isabella's quarrels with her
## pets get one more question ("¿Discutió con su gata?"). Then they go and sit
## in the waiting room, red lines pulsing now and then from whatever hurts
## (ClinicPain). Wrong: "No, no." and the complaint again. The first patient of
## the day is Juan's demonstration: he asks "¿Qué le pasa?" himself and points
## at the chart ("Mira.").
##
## Calling them in (_call): the exam-room door opens and Juan, beside it,
## calls by complaint ("Llama a la persona que tiene dolor de cabeza."); the
## player clicks that patient (anyone else: "¿Yo? No, no."). They come over,
## "Pase, por favor.", and go in, Juan after them; the door closes and the
## exam room fades in (ClinicExam), the patient on the table and Juan on the
## stool. He checks ("¿Le duele la rodilla?" / "Sí, doctor."), the patient shows a
## photo of what happened on the board ("Tengo una foto.", _show_photo; not if
## they don't know), which he turns to look at, he asks them something about it
## without turning around ("¿Cuándo se cayó?" / "Ayer.", _consult), and then he turns to the
## player as the supply cabinet opens in the bar, and lists the remedies in one
## go ("Por favor, dale el hielo y la venda."); each item clicked goes
## straight to the patient, in any order (the wrong item: "No, eso no."); they
## line up on the patient, the thermometer in their mouth. He turns back and
## prescribes something ("Tenga cuidado con los pisos resbalosos."). Then
## "¿Algún otro problema?": "No, doctor. Eso es todo.", or a second complaint,
## which goes the same way as at the desk, on the chart in the exam room, and
## gets its own remedies. Back in the waiting room the door opens, both come
## out, and the patient says goodbye. The last patient of a wave is called with
## "Haz pasar a la última persona."
##
## Clicking a patient when that isn't the answer to anything: they say their
## last complaint again (_said).
##
## Help ladder (Episode7Story.response_window_s): level 1 the last line again,
## level 2 the thing to click pulses once (on the chart, the patient also
## points at themselves), level 3 it keeps pulsing.
## Clicks are taken while someone is talking, without cutting them off: the
## click waits for the line to end. On the chart and in the cabinet a click's
## sounds (Sfx, on their own players) and its result are right away: choice,
## then item, or wrongChoice.

signal _picked(key: String)
signal _solved

## Heights (feet to the top of the head): standing at the desk, standing at
## the back of the room (in between, by how far back they are), seated.
## Patients are drawn patient_scale times bigger standing, except by the exam-
## room door, where they're the plain size, next to Juan.
@export var front_height := 400.0
@export var back_height := 262.0
@export var patient_scale := 1.25
@export var seated_height := 459.4
@export var juan_height := 272.0
@export var walk_speed := 520.0
## Walks across the room (_glide) start slowly, speed up, and slow to a stop:
## they take this much longer than walk_speed's time.
@export var glide_extra_s := 0.5
## The beats around those walks: how long a change of pose takes (_Patient.turn);
## the pause between a change of pose and a walk, either way round; the pause at the
## desk before a patient's first line, and after their last one.
@export var crossfade_s := 0.3
@export var walk_pause_s := 0.33
@export var desk_pause_s := 1.0
## The chart on the desk: its top left.
@export var chart_position := Vector2(928, 170)
## A patient's photo in the exam room: how long before Juan turns to look, and
## how long it stays after that if he has no questions.
@export var photo_turn_s := 0.5
@export var photo_hold_s := 1.4
## How long each of Carlos's photos stays after its line.
@export var carlos_photo_s := 2.0
## How loud the guitar under Carlos's story is, and its fade at the very end.
@export var guitar_db := -20.0
@export var guitar_fade_s := 3.0
## The pause between one line and the next, whoever says them, and around a
## change of pose (Juan turning, a patient sitting down): _settle.
@export var beat_s := 0.5
## Canela beside the desk, and her height.
@export var canela_position := Vector2(682, 720)
@export var canela_height := 135.0
## The broken heart over Carlos at the end.
@export var heart_color := Color(0.9, 0.15, 0.25)
@export var heart_size := 70.0

const CANELA_ART := "res://art/props/dog_brown_collar_red_sit.png"
## Where a patient stands with Juan, before going in and after coming out: on
## the other side of the door, where nobody in the chairs hides them, and only a
## little nearer than he is, so their heights compare.
const BESIDE_JUAN := ClinicRoom.JUAN_SPOT + Vector2(285, 22)
## How tall each patient is next to the others and Juan, standing and seated,
## in both rooms (1 if not listed: as tall as Juan).
const STATURE := {"jorge": 0.93, "rosa": 0.95}
## Their standing poses stay within these heights, times the standing-still one,
## and the walking profile is exactly as tall as that (NpcFigure.even).
const EVEN := [0.96, 1.0]
## Every patient's face until they've been seen (_Patient.set_mood).
const UNWELL := "sad"
## The scanner over Carlos's heart: idle_3 over the first half, idle_2 the second.
const SCAN_S := 2.8
## The music under Carlos's story.
const GUITAR := "res://audio/music/spanish_guitar.mp3"
## Supply tiles in the bar.
const TILE := Vector2(96, 84)

var place: ClinicPlace
var e7: Episode7Story
var room: ClinicRoom

var _people: Node2D        # y-sorted: Juan and the patients
var _juan: StandingNpc
var _chart: ClinicChart      # the one in use: the desk's, or the exam room's
var _desk_chart: ClinicChart
var _patients := {}        # who -> _Patient
var _said := {}            # who -> the line of their last complaint
var _wants := Callable()   # (who) -> whether a click on them is an answer in this step
var _seats: Array = []     # seat index -> who ("" = free)
var _canela: Sprite2D
var _exam: ClinicExam     # the exam room, while a patient is in it
var _guitar: AudioStreamPlayer
var _doorway: Node2D      # whoever is inside the exam-room door (ClinicRoom.DOORWAY)
var _now := 0.0           # this act's clock (s)
var _still_since := -10.0 # when the last line or change of pose ended (_mark)
var _juan_k := 1.0        # Juan's size, times what his spot on the floor gives him
var _desk: ClinicRoom.Desk

var _bar: CanvasLayer
var _bar_row: HBoxContainer
var _tiles := {}           # item -> _Tile
var _reply: Button

var _busy := true
var _accepting := false
var _open := false
var _early: Array = []
var _judge := Callable()   # (key) -> reacts to a click as it's made; true if the step should get it
var _solving := false      # _solve_chart is running
var _cue := Callable()
var _hint := Callable()    # (level) -> shows the level 2 / 3 cue
var _help := HelpLadder.new()
var _pulsing: Array = []
var _dialog: Dialog
## The right click(s) for the step waiting now (for tests and debugging):
## keys as _pick takes them, in order.
var debug_answer: Array = []


func _ready() -> void:
	e7 = Episode.story() as Episode7Story
	room = place.room
	_help.window_s = e7.response_window_s
	_people = Node2D.new()
	_people.y_sort_enabled = true
	_people.z_index = Layers.VENDOR
	add_child(_people)
	ClinicRoom.add_chairs(_people)
	# The doorway: cuts off whoever is inside at the door frame. In front of
	# the room, behind everyone in it.
	var frame := Control.new()
	frame.position = ClinicRoom.DOORWAY.position
	frame.size = ClinicRoom.DOORWAY.size
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_people.add_child(frame)
	_doorway = Node2D.new()
	_doorway.position = -frame.position
	frame.add_child(_doorway)
	var desk := ClinicRoom.Desk.new()
	desk.z_index = Layers.COUNTER
	add_child(desk)
	_desk = desk
	_chart = ClinicChart.new()
	_chart.position = chart_position
	_chart.z_index = Layers.ITEMS
	add_child(_chart)
	_desk_chart = _chart
	_juan = StandingNpc.new()
	_juan.speaker = e7.JUAN
	_juan.height = juan_height
	_juan.position = ClinicRoom.JUAN_SPOT
	_juan.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_people.add_child(_juan)
	_seats.resize(ClinicRoom.SEAT_XS.size())
	_seats.fill("")
	_build_bar()
	_dialog = Dialog.new()
	add_child(_dialog)
	_checkpoint()
	_run.call_deferred()


func _process(delta: float) -> void:
	_now += delta


## A line or a change of pose has just ended.
func _mark() -> void:
	_still_since = _now


## Waits until it's been beat_s since the last _mark. Every line does (_say),
## and so does a turn.
func _settle() -> bool:
	return await _wait(maxf(0.0, _still_since + beat_s - _now))


func _run() -> void:
	if e7.phase == "arrive":
		e7.phase = "morning"
		e7.changed.emit()
	while is_inside_tree() and e7.phase != "done":
		_checkpoint()
		var ok := false
		match e7.phase:
			"morning", "afternoon":
				ok = await _wave()
			"lunch":
				ok = await _lunch()
			"canela":
				ok = await _rosa_and_canela()
			"carlos":
				ok = await _carlos()
			_:
				return
		if not ok or not is_inside_tree():
			return
	if is_inside_tree() and e7.phase == "done":
		_stop_guitar()
		await Episode.end_episode(_dialog)


## A scene of the story starts here: each phase, each patient at the desk, each
## call, each patient in the exam room, and Carlos's story.
func _checkpoint() -> void:
	Episode.checkpoint("clinic", place.scene_file_path)


# --- a wave of patients --------------------------------------------------------------------

## The wave, from wherever it is: leaving the clinic (or rewinding) comes back
## to the patient who was at the desk, being called or in the exam room.

func _wave() -> bool:
	var afternoon := e7.phase == "afternoon"
	var wave := e7.wave()
	var calls := e7.wave_calls()
	room.clock_minutes = Episode7Story.clock_at(e7.phase, e7.at_desk + e7.called)
	_seat_again(wave, calls)
	await _wait(0.5)
	if not afternoon and not e7.welcomed:
		_juan.set_pose("waving")
		if not await _say(e7.JUAN, [[e7.J_HELLO]], "introducing"):
			return false
		_juan.set_pose("happy")
		if not await _say(e7.JUAN, [[e7.J_CLINIC], [e7.J_HELP]]):
			return false
		_juan.set_pose("waiting")
		e7.welcomed = true
		await _wait(0.4)
	while e7.at_desk < wave.size():
		var i := e7.at_desk
		_checkpoint()
		room.clock_minutes = Episode7Story.clock_at(e7.phase, i)
		if not await _intake(wave[i], i):
			return false
		e7.at_desk += 1
	if e7.in_exam == 0:
		await _wait(0.6)
	while e7.called < calls.size():
		var n := e7.called
		_checkpoint()
		room.clock_minutes = Episode7Story.clock_at(e7.phase, wave.size() + n)
		if not await _call(wave[calls[n]], n == calls.size() - 1):
			return false
	e7.at_desk = 0
	e7.called = 0
	e7.phase = "canela" if afternoon else "lunch"
	e7.changed.emit()
	return true


## Coming back to a wave: whoever has been to the desk and not been seen yet is
## in their chair, hurting where they said.
func _seat_again(wave: Array, calls: Array) -> void:
	for i in e7.at_desk:
		if calls.find(i) < e7.called:
			continue
		var p: Dictionary = wave[i]
		var pt := _add_patient(p["who"])
		pt.place_at(ClinicRoom.seat(i))
		pt.set_mood(UNWELL, true)
		pt.sit("sit_facing")
		pt.show_pain(p["first"]["hurts"])
		_seats[i] = p["who"]
		_said[p["who"]] = ClinicPhrases.hurt_id(p["first"]["c"])


## Coming back to the exam room: `pt` and Juan are through its door already.
func _put_inside(pt: _Patient) -> void:
	if _seats.has(pt.who):
		_seats[_seats.find(pt.who)] = ""
	pt.turn("waiting", false)
	pt.size = 0.8
	pt.place_at(ClinicRoom.INSIDE_SPOT)
	pt.visible = false
	_place_juan(ClinicRoom.INSIDE_SPOT, 0.8)
	_juan.visible = false


## One patient at the desk, then to a seat.
func _intake(p: Dictionary, seat: int) -> bool:
	var who: String = p["who"]
	var pt := _add_patient(who)
	pt.set_mood(UNWELL)
	if not await _come_in(pt):
		return false
	_light_chart(who)
	if not await _wait(desk_pause_s):
		return false
	var hello: String = e7.AGAIN if p["returning"] else (e7.AFTERNOON_HI if e7.phase == "afternoon" else e7.MORNING_HI)
	if not await _say(who, [[hello]]):
		return false
	var demo := not e7.shown
	if demo:
		if not await _say(e7.JUAN, [[e7.WHATS_WRONG]]):
			return false
	elif not await _ask(e7.WHATS_WRONG, who, [hello]):
		return false
	var turns := Episode7Story.complaint_turns(p)
	if demo:
		if not await _say(who, turns):
			return false
		turns = []
		_juan.set_pose("pointing")
		if not await _say(e7.JUAN, [[e7.J_LOOK]], "pointing"):
			return false
		_chart.pulse(Episode7Story.regions_for(p["first"]["c"]), true)
	if not await _locate(who, p["first"], turns):
		return false
	if demo:
		_juan.set_pose("waiting")
		if not await _say(e7.JUAN, [[e7.J_GOOD], [e7.J_YOU]]):
			return false
		e7.shown = true
	if not await _ask_more(who, p["first"]):
		return false
	if not await _wait(desk_pause_s):
		return false
	# To the waiting room.
	_seats[seat] = who
	if not await _set_off(pt, ClinicRoom.seat(seat)):
		return false
	if not await _wait(walk_pause_s):
		return false
	await pt.turn("sit_facing", false, crossfade_s)
	if not is_inside_tree():
		return false
	pt.show_pain(p["first"]["hurts"])
	_chart.clear()
	_mark()
	return await _settle()


## The player finds where complaint `r` hurts on the chart in use. The patient
## says `turns` first (the complaint); a click then counts already.
func _locate(who: String, r: Dictionary, turns: Array = []) -> bool:
	var pt: _Patient = _patients[who]
	var right := Episode7Story.regions_for(r["c"])
	var complaint: Array = [ClinicPhrases.hurt_id(r["c"])]
	var plural: bool = r["c"].get("plural", false)
	_open_chart(right, right if plural else [], _diagnosis(r["c"]))
	if not turns.is_empty() and not await _say(who, turns):
		return false
	var got := ""
	while is_inside_tree():
		_hint = func(level: int):
			if level >= 3:
				_chart.pulse(right, true)
			elif level >= 2:
				pt.set_pose("introducing")
				pt.set_mood(UNWELL)  # that pose's own face is a happy one
				_chart.pulse(right)
		debug_answer = ["chart:" + right[0]]
		var key := await _expect(func(_l): await _say(who, [complaint]))
		if not key.begins_with("chart:"):
			continue
		var region := key.trim_prefix("chart:")
		if region in right:
			got = region
			break
		_busy = true
		_help.raise()
		pt.set_pose("waiting")
		pt.set_mood(UNWELL)
		if not await _say(who, [[e7.NO_NO], complaint]):
			return false
	if not await _close_chart():
		return false
	# What hurts: both of a pair, else the side the player clicked.
	r["hurts"] = right if plural else [got]
	pt.set_pose("waiting")
	pt.set_mood(UNWELL)
	return await _say(who, [[e7.THERE]])


## The player asks about complaint `r`, and the patient says where it came from.
## `with_juan`: in the exam room, "Cuéntenos" instead of "Cuénteme".
func _ask_more(who: String, r: Dictionary, with_juan := false) -> bool:
	if not await _ask(ClinicPhrases.us_id(r["question"]) if with_juan else r["question"], who, [ClinicPhrases.hurt_id(r["c"])]):
		return false
	if not await _say(who, [[r["answer"]]]):
		return false
	if r["ask"] == "":
		return true
	if not await _ask(r["ask"], who, [r["answer"]]):
		return false
	return await _say(who, [[r["reply"]]])


## The player asks the patient something: the reply button in the bar (or, for
## "¿Qué le pasa?", a click on the patient), then the line in the player's voice. Help says the
## patient's last line (`cue`) again.
func _ask(question: String, who: String, cue: Array) -> bool:
	_show_reply(question)
	_help.reset()
	_open_step(func(w): return w == who and not _said.has(w))
	var pt: _Patient = _patients[who]
	while is_inside_tree():
		_hint = func(level: int):
			if level >= 3:
				_pulse_loop(_reply)
			elif level >= 2:
				Cafe6Art.pulse(_reply, 0.12)
		debug_answer = ["reply"]
		var key := await _expect(func(_l): await _say(who, [cue]))
		if key == "reply" or key == "patient:" + who:
			break
	_close_step()
	_clear_bar()
	pt.set_mood(pt.mood)
	if not await _settle():
		return false
	var ok: bool = await Episode.play_line(question, e7.YOU)
	_mark()
	return ok


## Juan calls a patient; they go in, and come back out when he's done.
func _call(p: Dictionary, last := false) -> bool:
	var who: String = p["who"]
	var pt: _Patient = _patients[who]
	if e7.in_exam > 0:
		_put_inside(pt)
	else:
		if not await _find(p, last):
			return false
		e7.in_exam = 1
		_checkpoint()
	if not await _examine(p):
		return false
	e7.in_exam = 0
	e7.called += 1  # from here on they've been seen, even if you leave before the goodbye
	return await _come_out(pt)


## Juan's call, the player finding who he means, and the two of them going in.
func _find(p: Dictionary, last: bool) -> bool:
	var who: String = p["who"]
	var pt: _Patient = _patients[who]
	var call := e7.J_LAST if last else Episode7Story.call_line(p)
	var again := func(_l):
		await _say(e7.JUAN, [[call]])
	await room.set_door(true)
	if not is_inside_tree():
		return false
	_juan.flip_h = true  # toward the waiting room
	_mark()
	if not await _say(e7.JUAN, [[call]]):
		return false
	_help.reset()
	_open_step(func(w): return _seats.has(w))
	while is_inside_tree():
		_hint = func(level: int):
			if level >= 3:
				_pulse_loop(pt)
			elif level >= 2:
				pt.hop(14.0)
		debug_answer = ["patient:" + who]
		var key := await _expect(again)
		if not key.begins_with("patient:"):
			continue
		var clicked := key.trim_prefix("patient:")
		if clicked == who:
			break
		if not _seats.has(clicked):
			continue
		_busy = true
		_help.raise()
		var other: _Patient = _patients[clicked]
		other.hop(8.0)
		if not await _say(clicked, [[e7.NOT_ME], [_said[clicked]]]):
			return false
	_close_step()
	_clear_hints()
	pt.hop(10.0)
	await _wait(0.3)
	# Over to Juan, and in through the door, the patient first.
	_juan.set_pose("waiting")
	_seats[_seats.find(who)] = ""
	_juan.flip_h = false
	await pt.turn("waiting", false, crossfade_s)
	if not await _wait(walk_pause_s):
		return false
	if not await _glide(pt, BESIDE_JUAN, 1.0):
		return false
	pt.flip(true)  # facing Juan
	_mark()
	if not await _say(e7.JUAN, [[e7.J_COME_IN]]):
		return false
	return await _go_in(pt)


## Out again: the door opens, the patient comes out, then Juan; the goodbye.
func _come_out(pt: _Patient) -> bool:
	var who := pt.who
	await _wait(0.4)
	await room.set_door(true)
	if not is_inside_tree():
		return false
	pt.set_mood("")
	pt.reparent(_doorway, false)
	pt.visible = true
	if not await _walk(pt, ClinicRoom.DOOR_SPOT, 0.88, 0.45):
		return false
	pt.reparent(_people, false)
	if not await _walk(pt, BESIDE_JUAN, 1.0, 0.5):
		return false
	_juan.reparent(_doorway, false)
	_juan.visible = true
	_juan.flip_h = true
	if not await _move_juan(ClinicRoom.DOOR_SPOT, 0.88, 0.45):
		return false
	_juan.reparent(_people, false)
	if not await _move_juan(ClinicRoom.JUAN_SPOT, 1.0):
		return false
	_juan.flip_h = false  # to the patient
	pt.flip(true)
	_mark()
	if not await _say(who, [[e7.BYE]]):
		return false
	if not await _settle():
		return false
	room.set_door(false)
	# A step forward, staying the size they are, then straight out to the left,
	# behind the chairs.
	var ahead := pt.position + Vector2(-10, 32)
	if not await _walk(pt, ahead, pt.size * height_at(pt.position.y) / height_at(ahead.y)):
		return false
	if not await _set_off(pt, Vector2(ClinicRoom.ENTRANCE.x - 60, ahead.y), true):
		return false
	_remove_patient(who)
	return true


## From beside Juan through the exam-room door and out of sight past its frame,
## Juan after them, and it closes.
func _go_in(pt: _Patient) -> bool:
	if not await _settle():
		return false
	if not await _walk(pt, ClinicRoom.DOOR_SPOT, 0.88, 0.5):
		return false
	pt.reparent(_doorway, false)
	if not await _walk(pt, ClinicRoom.INSIDE_SPOT, 0.8, 0.45):
		return false
	pt.visible = false
	pt.reparent(_people, false)
	if not await _move_juan(ClinicRoom.DOOR_SPOT, 0.88, 0.5):
		return false
	_juan.reparent(_doorway, false)
	if not await _move_juan(ClinicRoom.INSIDE_SPOT, 0.8, 0.45):
		return false
	_juan.visible = false
	_juan.reparent(_people, false)
	await _wait(0.1)
	await room.set_door(false)
	if not is_inside_tree():
		return false
	if not await _say(e7.JUAN, [[e7.J_SIT]]):  # through the door
		return false
	return true


## In the exam room: it fades in over the waiting room, Juan checks and asks
## for the supply, the patient gets it, and it fades out again.
func _examine(p: Dictionary) -> bool:
	var who: String = p["who"]
	var outside: _Patient = _patients[who]
	if not await _open_exam(who, p["first"]["hurts"], _diagnosis(p["first"]["c"])):
		return false
	var pt: _Patient = _patients[who]
	if not await _say(e7.JUAN, [[ClinicPhrases.question_id(p["first"]["c"])]]):
		return false
	if not await _say(who, [[e7.YES_DOC]]):
		return false
	if not await _consult(who, p["first"]):
		return false
	if not await _treat(p, p["first"]):
		return false
	if not await _say(e7.JUAN, [[p["more"]]]):
		return false
	var r: Dictionary = p["second"]
	if r.is_empty():
		if not await _say(who, [[e7.NO_MORE]]):
			return false
	else:
		if not await _say(who, [[e7.YES_DOC]]):
			return false
		_chart.clear()
		_light_chart(who)
		if not await _wait(0.4):
			return false
		if not await _locate(who, r, [[ClinicPhrases.hurt_id(r["c"])]]):
			return false
		if not await _ask_more(who, r, true):
			return false
		if not await _consult(who, r):
			return false
		if not await _treat(p, r):
			return false
	pt.set_mood("")
	if not await _wait(0.6):
		return false
	await _exam.fade_items()
	if not await _wait(0.2):
		return false
	_chart = _desk_chart
	_show_waiting_room(true)
	_patients[who] = outside
	await _exam.hide_room()
	if not is_inside_tree():
		return false
	_exam.queue_free()
	_exam = null
	return true


## What Juan wants to know about complaint `r` before he treats it: the photo,
## then his questions, facing the board all along (with no photo he stays facing
## the patient). _treat turns him straight to the player from there.
func _consult(who: String, r: Dictionary) -> bool:
	if not await _show_photo(who, r):
		return false
	for ask in r["asks"]:
		if not await _say(e7.JUAN, [[ask[0]]]):
			return false
		if not await _say(who, [[ask[1]]]):
			return false
	if r["photo"].is_empty():
		return true
	if not await _settle():
		return false
	var known := _diagnosis(r["c"])
	_chart.show_status(known[0], known[1])
	_chart.lit = false
	await _chart.hide_photo()
	return is_inside_tree()


## "Tengo una foto.": the board lights up with the patient's photo of where
## complaint `r` came from (nothing, if they don't know), and photo_turn_s
## later Juan turns to look at it. It stays up for his questions (_consult).
func _show_photo(who: String, r: Dictionary) -> bool:
	if r["photo"].is_empty():
		return true
	var quarrel: bool = r["answer"] in e7.FIGHTS.get(who, [])
	if not await _say(who, [[e7.ARGUMENT], [e7.PHOTO]] if quarrel else [[e7.PHOTO]]):
		return false
	_chart.show_status(UiText.t("e7_chart_photo", Episode.language), UiText.t("e7_chart_photo", Episode.l1()))
	_chart.lit = true
	Sfx.play(self, Sfx.ACTIVATE)
	await _chart.show_photo(r["photo"])
	# With nothing else to say about it, they say again where it came from.
	if Episode7Story.says_again(r) and not await _say(who, [[r["answer"]]]):
		return false
	if not await _wait(photo_turn_s):
		return false
	_exam.face_board(true)
	_mark()
	if not await _say(e7.JUAN, [[r["see"]]]):
		return false
	# With nothing to ask, a moment more to look.
	return not r["asks"].is_empty() or await _wait(photo_hold_s)


## The exam room with `who` on the table fades in over the waiting room; the
## chart there has their name, `hurts` filled in and `known` ([L2, L1]) on the sign.
func _open_exam(who: String, hurts: Array, known: Array) -> bool:
	_exam = ClinicExam.new()
	_exam.z_index = Layers.ITEMS + 2
	_exam.clock_minutes = room.clock_minutes
	add_child(_exam)
	var pt := _Patient.new(who, self)
	_exam.people.add_child(pt)
	pt.position = ClinicExam.PATIENT_FEET
	pt.set_mood(UNWELL)
	pt.sit("sit_isometric", ClinicExam.PATIENT_HEIGHT)
	_exam.stature = pt.stature
	_patients[who] = pt  # their lines, clicks and cues are here now
	_chart = _exam.chart
	_chart.patient = Cafe6Phrases.name_of(who, Episode.language)
	_chart.show_status(known[0], known[1])
	_chart.mark(hurts)
	await _exam.show_room()
	if not is_inside_tree():
		return false
	_show_waiting_room(false)
	_mark()
	return true


## The remedies for complaint `r`: Juan turns to the player and asks for them
## in one list ("Por favor, dale el hielo y la venda."), and turns back to the
## patient once they have them all. The thermometer, if there was one, comes out
## and he says whether they have a fever; then what he prescribes, by name
## ("OK, Jorge. Descanse mucho.").
func _treat(p: Dictionary, r: Dictionary) -> bool:
	if not await _settle():
		return false
	var items: Array = r["items"]
	_exam.face_player(true)
	_mark()
	var list := ClinicPhrases.give_list(p["gender"], items)
	if not await _give(items, [e7.J_PLEASE] + list, _exam.give.bind(Cast.npc_for(p["who"])), list):
		return false
	if not await _settle():
		return false
	_exam.face_player(false)
	_mark()
	if "termometro" in items:
		if not await _settle():
			return false
		await _exam.take_thermometer()
		_mark()
		if not is_inside_tree() or not await _say(e7.JUAN, [[r["fever"]]]):
			return false
	var rx: Array = r["rx"].duplicate()
	if not rx.is_empty():
		rx[0] = ClinicPhrases.rx_id(p["who"], rx[0])
	return await _say(e7.JUAN, rx.map(func(x): return [x]))


## Everything under the exam room: hidden while it covers it, so nothing there
## takes a click or a mouseover name.
func _show_waiting_room(on: bool) -> void:
	for n: CanvasItem in [room, _people, _desk, _desk_chart]:
		n.visible = on


## Juan asks for `items` (`line`: its pieces, said as one; `again`: how he says
## it after a wrong one, if not the same). The cabinet opens in the bar first,
## with its sound; he speaks when that's over, and clicks count from then on.
## Each one clicked goes straight to the patient, in any order: `given` is
## called with it as it gets there. A right item is taken at once, even while
## he's talking.
func _give(items: Array, line: Array, given: Callable, again: Array = []) -> bool:
	_show_supplies()
	Sfx.play(self, Sfx.REMEDIES)
	if not await _wait(Sfx.REMEDIES_S):
		return false
	_help.reset()
	var left: Array = items.duplicate()
	_open_step(Callable(), func(key: String) -> bool:
		if not key.begins_with("tile:"):
			return false
		var item := key.trim_prefix("tile:")
		if _tiles[item].used:
			return false
		Sfx.play(self, Sfx.CHOICE)
		if not item in left:
			_wrong(_tiles[item], 0.12)
			return true
		left.erase(item)
		_tiles[item].used = true
		_clear_hints()
		_hand_over(item, given)
		if left.is_empty():
			return true
		_help.reset()
		if _accepting and not _busy:
			debug_answer = ["tile:" + left[0]]
			_arm_help()
		return false)
	if not await _say(e7.JUAN, [line]):
		return false
	while is_inside_tree() and not left.is_empty():
		_hint = func(level: int):
			if left.is_empty():
				return
			var t: Control = _tiles.get(left[0])
			if level >= 3:
				_pulse_loop(t)
			elif level >= 2:
				Cafe6Art.pulse(t, 0.12)
		debug_answer = ["tile:" + left[0]]
		await _expect(func(_l): await _say(e7.JUAN, [line]))
		if left.is_empty():
			break
		_busy = true
		_help.raise()
		if not await _say(e7.JUAN, [[e7.J_NOT_THAT], again if not again.is_empty() else line]):
			return false
	if not is_inside_tree():
		return false
	_close_step()
	await _wait(Sfx.CHOICE_S + 0.6)
	_clear_bar()
	return is_inside_tree()


## The item gets there as its sound plays, after the click's.
func _hand_over(item: String, given: Callable) -> void:
	if await _wait(Sfx.CHOICE_S):
		given.call(item)
		Sfx.play(self, Sfx.ITEM)


## A wrong click, after the click's own sound: `n` shakes its head.
func _wrong(n: CanvasItem, angle: float) -> void:
	if await _wait(Sfx.CHOICE_S) and is_instance_valid(n):
		if n is Control:
			n.pivot_offset = n.size / 2.0
		Fx.shake(n, angle, 2)
		Sfx.play(self, Sfx.WRONG)


# --- the chart ---------------------------------------------------------------------------------

## A patient's turn at the chart: their name over the board, and its outline
## lights up.
func _light_chart(who: String) -> void:
	_chart.patient = Cafe6Phrases.name_of(who, Episode.language)
	_chart.lit = true
	Sfx.play(self, Sfx.ACTIVATE)


## The sign asks where it hurts, and the chart takes clicks: `right` are the
## regions that answer it, `mark` the ones to fill in then ([]: the one that
## was clicked), `found` what the sign says then: [L2, L1]. The click's
## reaction is right away, even while someone is talking; `_expect` returns
## the key once they're done.
func _open_chart(right: Array, mark: Array, found: Array) -> void:
	_chart.show_status(UiText.t("e7_chart_where", Episode.language), UiText.t("e7_chart_where", Episode.l1()))
	_chart.active = true
	_help.reset()
	_open_step(Callable(), func(key: String) -> bool:
		if not key.begins_with("chart:"):
			return false
		var region := key.trim_prefix("chart:")
		Sfx.play(self, Sfx.CHOICE)
		if region in right:
			_chart.active = false
			_solve_chart(mark if not mark.is_empty() else [region], found)
		else:
			_wrong(_chart, 0.03)
		return true)


## The right part: it fills red and the sign says what's wrong (item), then
## the board's outline goes back to normal (confirm).
func _solve_chart(regions: Array, found: Array) -> void:
	_solving = true
	_chart.stop_pulse()
	if await _wait(Sfx.CHOICE_S):
		_chart.mark(regions)
		_chart.show_status(found[0], found[1])
		Sfx.play(self, Sfx.ITEM)
		if await _wait(Sfx.ITEM_S):
			_chart.lit = false
			Sfx.play(self, Sfx.CONFIRM)
	_solving = false
	_solved.emit()


## The end of a chart step: waits for _solve_chart if it's still going.
func _close_chart() -> bool:
	if _solving:
		await _solved
	if not is_inside_tree():
		return false
	_close_step()
	_chart.stop_pulse()
	return true


## What the sign says about complaint `c`: [L2, L1].
func _diagnosis(c: Dictionary) -> Array:
	return [ClinicPhrases.diagnosis(Episode.language, c), ClinicPhrases.diagnosis(Episode.l1(), c)]


# --- between the waves -------------------------------------------------------------------------

func _lunch() -> bool:
	await _wait(0.4)
	_juan.set_pose("happy")
	if not await _say(e7.JUAN, [[e7.J_LUNCH]]):
		return false
	_juan.set_pose("waiting")
	var cover := CanvasLayer.new()
	cover.layer = 7
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, 0)
	r.size = Vector2(1280, 720)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.add_child(r)
	add_child(cover)
	var t := create_tween()
	t.tween_property(r, "color:a", 0.75, 0.8)
	await t.finished
	room.clock_minutes = Episode7Story.clock_at("lunch")
	await _wait(1.0)
	room.clock_minutes = Episode7Story.clock_at("afternoon")
	t = create_tween()
	t.tween_property(r, "color:a", 0.0, 0.8)
	await t.finished
	cover.queue_free()
	if not is_inside_tree():
		return false
	e7.phase = "afternoon"
	e7.changed.emit()
	return true


func _rosa_and_canela() -> bool:
	room.clock_minutes = Episode7Story.clock_at("canela")
	await _wait(0.5)
	var rosa := _add_patient("rosa")
	_canela = Sprite2D.new()
	_canela.texture = load(CANELA_ART)
	_canela.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_canela.centered = false
	var k := canela_height / _canela.texture.get_height()
	_canela.scale = Vector2.ONE * k
	_canela.offset = Vector2(-_canela.texture.get_width() / 2.0, -_canela.texture.get_height())
	_canela.position = ClinicRoom.ENTRANCE + Vector2(-60, 0)
	_people.add_child(_canela)
	if not await _come_in(rosa, _canela, canela_position):
		return false
	if not await _wait(desk_pause_s):
		return false
	if not await _say("rosa", [[e7.AFTERNOON_HI]]):
		return false
	if not await _ask(e7.WHATS_WRONG, "rosa", [e7.AFTERNOON_HI]):
		return false
	rosa.flip(true)  # to Canela (and Juan)
	rosa.set_pose("pointing_down")
	if not await _say("rosa", [[e7.ROSA_PAW]]):
		return false
	rosa.set_pose("waiting")
	Fx.hop(_canela, 10.0)
	await _wait(0.4)
	_juan.set_pose("oops")
	if not await _say(e7.JUAN, [[e7.J_VET]]):
		return false
	rosa.set_mood("laughing")
	_juan.set_pose("happy")
	if not await _say("rosa", [[e7.LAUGH]]):
		return false
	rosa.set_mood("happy")
	if not await _give(["venda"], [e7.J_ROSA], rosa.hold):
		return false
	_juan.set_pose("waiting")
	if not await _say("rosa", [[e7.THANKS_DOC]]):
		return false
	if not await _wait(desk_pause_s):
		return false
	_canela.flip_h = true  # the way they're going
	if not await _set_off(rosa, ClinicRoom.ENTRANCE, true, _canela, ClinicRoom.ENTRANCE + Vector2(-60, 0)):
		return false
	_remove_patient("rosa")
	_canela.queue_free()
	_canela = null
	e7.phase = "carlos"
	e7.changed.emit()
	return true


## Carlos comes in as Juan is closing, and says what hurts.
func _carlos_at_desk(right: Array, ache: Array) -> bool:
	# Tired at the end of the day, until Carlos gets to the desk.
	_juan.set_face("Tired", "TalkTired")
	await _wait(0.5)
	_juan.set_pose("waving")
	_juan.set_face("Tired", "TalkTired")
	if not await _say(e7.JUAN, [[e7.J_CLOSE]]):
		return false
	_juan.set_pose("waiting")
	_juan.set_face("Tired", "TalkTired")
	await _wait(1.2)
	var carlos := _add_patient("wine_seller")
	carlos.set_mood("sad")
	if not await _come_in(carlos):
		return false
	_juan.set_pose("waiting")
	_light_chart("wine_seller")
	if not await _wait(desk_pause_s):
		return false
	if not await _say("wine_seller", [[e7.AFTERNOON_HI]]):
		return false
	if not await _ask(e7.WHATS_WRONG, "wine_seller", [e7.AFTERNOON_HI]):
		return false
	_open_chart(right, right, ache)
	if not await _say("wine_seller", [[e7.CARLOS_HEART]]):
		return false
	while is_inside_tree():
		_hint = func(level: int):
			if level >= 3:
				_chart.pulse(right, true)
			elif level >= 2:
				carlos.set_pose("introducing")
				carlos.set_mood("sad")
				_chart.pulse(right)
		debug_answer = ["chart:pecho"]
		var key := await _expect(func(_l): await _say("wine_seller", [[e7.CARLOS_HEART]]))
		if key == "chart:pecho":
			break
		if key.begins_with("chart:"):
			_busy = true
			_help.raise()
			if not await _say("wine_seller", [[e7.NO_NO], [e7.CARLOS_HEART]]):
				return false
	if not await _close_chart():
		return false
	carlos.set_pose("waiting")
	carlos.set_mood("sad")
	# Into the exam room, like everyone else.
	await room.set_door(true)
	if not is_inside_tree():
		return false
	if not await _say(e7.JUAN, [[e7.J_COME_IN]]):
		return false
	if not await _glide(carlos, BESIDE_JUAN, 1.0):
		return false
	return await _go_in(carlos)


func _carlos() -> bool:
	room.clock_minutes = Episode7Story.clock_at("close")
	var right := ["pecho"]
	var ache := [UiText.t("e7_chart_heart", Episode.language), UiText.t("e7_chart_heart", Episode.l1())]
	if e7.in_exam > 0:
		_put_inside(_add_patient("wine_seller"))
	else:
		if not await _carlos_at_desk(right, ache):
			return false
		e7.in_exam = 1
		_checkpoint()
	_chart.clear()
	if not await _open_exam("wine_seller", right, ache):
		return false
	var carlos_exam: _Patient = _patients["wine_seller"]
	if e7.in_exam == 1:
		if not await _scan_heart():
			return false
		e7.in_exam = 2
		_checkpoint()
	else:
		_chart.show_status(UiText.t("e7_chart_heart_ok", Episode.language), UiText.t("e7_chart_heart_ok", Episode.l1()))
	if not await _carlos_photos(carlos_exam):
		return false
	# To the player, startled.
	if not await _settle():
		return false
	_exam.face_player(true)
	_exam.juan.set_face("Startled", "Startled", true)
	_mark()
	if not await _say(e7.JUAN, [[e7.J_AYAY]]):
		return false
	# Back to Carlos, as his heart breaks.
	if not await _settle():
		return false
	_exam.face_player(false)
	if not await _wait(beat_s):
		return false
	_broken_heart(ClinicExam.PATIENT_FEET + Vector2(10, -ClinicExam.PATIENT_HEIGHT - 85))
	if not await _wait(2.4):
		return false
	e7.phase = "done"
	e7.changed.emit()
	return true


## The board scans Carlos's heart; there's nothing wrong with it, and he tells
## Juan what it is.
func _scan_heart() -> bool:
	# Juan turns to the chart, and it scans his heart.
	if not await _settle():
		return false
	_exam.face_board(true)
	_mark()
	if not await _say(e7.JUAN, [[e7.J_HMM]]):
		return false
	Sfx.play(self, Sfx.IDLE_3)
	get_tree().create_timer(SCAN_S / 2.0, false).timeout.connect(func(): Sfx.play(self, Sfx.IDLE_2))
	await _chart.scan("pecho", SCAN_S)
	if not is_inside_tree():
		return false
	_chart.show_status(UiText.t("e7_chart_heart_ok", Episode.language), UiText.t("e7_chart_heart_ok", Episode.l1()))
	Sfx.play(self, Sfx.CONFIRM)
	if not await _wait(1.0):
		return false
	_exam.face_board(false)
	_mark()
	if not await _say(e7.JUAN, [[e7.J_HEART_OK]]):
		return false
	if not await _say("wine_seller", [[e7.CARLOS_LOVE]]):
		return false
	if not await _say(e7.JUAN, [[e7.J_LOVE]]):
		return false
	return true


## Carlos's story: "Tengo fotos.", and a photo on the board for each line of it,
## which stays up carlos_photo_s after the line. He's sad, and angry while it's
## about Gabriel. The last photo stays.
func _carlos_photos(carlos: _Patient) -> bool:
	if not await _settle():
		return false
	_play_guitar()
	if not await _say("wine_seller", [[e7.CARLOS_PHOTOS]]):
		return false
	_chart.show_status(UiText.t("e7_chart_photo", Episode.language), UiText.t("e7_chart_photo", Episode.l1()))
	_chart.lit = true
	Sfx.play(self, Sfx.ACTIVATE)
	for i in e7.CARLOS_STORY.size():
		var line: String = e7.CARLOS_STORY[i][0]
		var mood: String = "angry" if line in e7.CARLOS_ANGRY else "sad"
		if carlos.mood != mood:
			carlos.set_mood(mood)
		await _chart.show_photo({"whole": "carlos/" + e7.CARLOS_STORY[i][1]})
		if not is_inside_tree():
			return false
		if i == 0:
			if not await _wait(photo_turn_s):
				return false
			_exam.face_board(true)
			_mark()
		if not await _say("wine_seller", [[line]]):
			return false
		if not await _wait(carlos_photo_s):
			return false
	_chart.lit = false
	return true


## Plays until the episode's end (_run fades it out), or until the player leaves.
func _play_guitar() -> void:
	if not ResourceLoader.exists(GUITAR):
		push_warning("Missing music: " + GUITAR)
		return
	_guitar = AudioStreamPlayer.new()
	_guitar.stream = load(GUITAR)
	_guitar.volume_db = guitar_db
	_guitar.finished.connect(_guitar.play)  # again, if the story outlasts it
	add_child(_guitar)
	_guitar.play()


func _stop_guitar() -> void:
	if _guitar:
		var t := create_tween()
		t.tween_property(_guitar, "volume_db", -60.0, guitar_fade_s).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(_guitar.queue_free)
		_guitar = null


## A heart with its middle at `top` that cracks in two and falls apart.
func _broken_heart(top: Vector2) -> void:
	var heart := WineErrand._heart_points()
	var s := heart_size / 32.0
	# The crack: a zigzag down the middle.
	var zig := PackedVector2Array([Vector2(0, -40), Vector2(-3, -6), Vector2(3, 0), Vector2(-3, 6), Vector2(0, 40)])
	var left_cut := PackedVector2Array([Vector2(-60, -40)])
	left_cut.append_array(zig)
	left_cut.append(Vector2(-60, 40))
	var right_cut := PackedVector2Array([Vector2(60, -40)])
	var rz := zig.duplicate()
	right_cut.append_array(rz)
	right_cut.append(Vector2(60, 40))
	var halves := [Geometry2D.intersect_polygons(heart, left_cut), Geometry2D.intersect_polygons(heart, right_cut)]
	for i in 2:
		if halves[i].is_empty():
			continue
		var poly := Polygon2D.new()
		poly.polygon = halves[i][0]
		poly.color = heart_color
		poly.position = top
		poly.scale = Vector2.ZERO
		poly.z_index = Layers.ITEMS + 3  # over the exam room
		add_child(poly)
		var t := poly.create_tween()
		t.tween_property(poly, "scale", Vector2.ONE * s, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_interval(0.6)
		if i == 0:
			t.tween_callback(Sfx.play.bind(self, Sfx.BREAK))
		var dir := -1.0 if i == 0 else 1.0
		t.set_parallel()
		t.tween_property(poly, "position", top + Vector2(dir * 12, 10), 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(poly, "rotation", dir * 0.3, 1.0)


# --- people ---------------------------------------------------------------------------------

func _add_patient(who: String) -> _Patient:
	_remove_patient(who)
	_said.erase(who)
	var pt := _Patient.new(who, self)
	_people.add_child(pt)
	_patients[who] = pt
	return pt


func _remove_patient(who: String) -> void:
	var pt: _Patient = _patients.get(who)
	if pt and is_instance_valid(pt):
		pt.queue_free()
	_patients.erase(who)
	var i := _seats.find(who)
	if i >= 0:
		_seats[i] = ""


## How tall someone standing at floor height y is drawn.
func height_at(y: float) -> float:
	var t := clampf((y - ClinicRoom.WALL_BOTTOM) / (ClinicRoom.FRONT_Y - ClinicRoom.WALL_BOTTOM), 0.0, 1.0)
	return lerpf(back_height, front_height, t)


## Walks to `to` (place coordinates), changing to `size` on the way (times the
## height the floor there gives them; -1: no change), in `secs` if given, at
## an even speed unless `trans` / `ease_type` say otherwise (_glide).
func _walk(pt: _Patient, to: Vector2, size := -1.0, secs := 0.0,
		trans := Tween.TRANS_LINEAR, ease_type := Tween.EASE_IN_OUT) -> bool:
	if not is_instance_valid(pt):
		return false
	var from := pt.position
	if to.x < from.x - 4:
		pt.flip(true)
	elif to.x > from.x + 4:
		pt.flip(false)
	var t := create_tween()
	var size0 := pt.size
	var size1 := size if size > 0.0 else size0
	t.tween_method(func(f: float):
		if is_instance_valid(pt):
			pt.size = lerpf(size0, size1, f)
			pt.place_at(from.lerp(to, f)),
		0.0, 1.0, secs if secs > 0.0 else maxf(0.2, from.distance_to(to) / walk_speed)) \
		.set_trans(trans).set_ease(ease_type)
	await t.finished
	return is_inside_tree()


## A walk across the room: starts slowly, speeds up, and slows to a stop, or,
## `leaving`, is still speeding up as they go off the edge. `beside` (Canela)
## goes along, to `beside_to`.
func _glide(pt: _Patient, to: Vector2, size := -1.0, leaving := false,
		beside: Node2D = null, beside_to := Vector2.ZERO) -> bool:
	var secs := glide_extra_s + pt.position.distance_to(to) / walk_speed
	var e := Tween.EASE_IN if leaving else Tween.EASE_IN_OUT
	if beside:
		beside.create_tween().tween_property(beside, "position", beside_to, secs) \
			.set_trans(Tween.TRANS_SINE).set_ease(e)
	return await _walk(pt, to, size, secs, Tween.TRANS_SINE, e)


## In from the left edge to the desk, in profile; a moment there, and they
## turn to the front. (Then desk_pause_s before anyone talks.)
func _come_in(pt: _Patient, beside: Node2D = null, beside_to := Vector2.ZERO) -> bool:
	pt.place_at(ClinicRoom.ENTRANCE)
	pt.turn("reading", false)
	if not await _glide(pt, ClinicRoom.DESK_SPOT, -1.0, false, beside, beside_to):
		return false
	if not await _wait(walk_pause_s):
		return false
	await pt.turn("waiting", false, crossfade_s)
	return is_inside_tree()


## Turns to profile, the way they're going; a moment, and they walk to `to`.
func _set_off(pt: _Patient, to: Vector2, leaving := false,
		beside: Node2D = null, beside_to := Vector2.ZERO) -> bool:
	await pt.turn("reading", to.x < pt.position.x, crossfade_s)
	if not await _wait(walk_pause_s):
		return false
	return await _glide(pt, to, -1.0, leaving, beside, beside_to)


## Juan at `to` at once, `k` times his usual size there.
func _place_juan(to: Vector2, k: float) -> void:
	_juan_k = k
	_juan.position = to
	_juan.scale = Vector2.ONE * (k * height_at(to.y) / height_at(ClinicRoom.JUAN_SPOT.y))


## Juan walks to `to`, changing to `k` times his usual size there.
func _move_juan(to: Vector2, k := 1.0, secs := 0.0) -> bool:
	var from := _juan.position
	var k0 := _juan_k
	var t := create_tween()
	t.tween_method(func(f: float): _place_juan(from.lerp(to, f), lerpf(k0, k, f)),
		0.0, 1.0, secs if secs > 0.0 else maxf(0.2, from.distance_to(to) / walk_speed))
	await t.finished
	return is_inside_tree()


## Says `turns` in `sp`'s voice, with their talking face (Juan holds `pose`
## while he talks, if given), once it's been beat_s since the last line.
func _say(sp: String, turns: Array, pose := "") -> bool:
	if not await _settle():
		return false
	if _open and not _early.is_empty():
		return true  # the player already clicked: on to the step
	for turn in turns:
		var id: String = turn[0]
		if id.begins_with("e7p_hurt") or id.begins_with("e7p_itch") or id in [e7.ROSA_PAW, e7.CARLOS_HEART]:
			_said[sp] = id
	var talk := 0
	var exam_juan: NpcFigure = _exam.juan if _exam else null
	if sp == e7.JUAN:
		if exam_juan:
			exam_juan.set_talking(true)
		else:
			if pose != "":
				_juan.set_pose(pose)
			talk = _juan.start_talking()
	elif _patients.has(sp):
		_patients[sp].set_talking(true)
	var ok: bool = await e7.play_turns(turns, sp)
	_mark()
	if sp == e7.JUAN and exam_juan:
		if is_instance_valid(exam_juan):
			exam_juan.set_talking(false)
	elif sp == e7.JUAN and is_instance_valid(_juan):
		_juan.stop_talking(talk)
	elif _patients.has(sp) and is_instance_valid(_patients[sp]):
		_patients[sp].set_talking(false)
	return ok and is_inside_tree()


func _wait(s: float) -> bool:
	if not is_inside_tree():
		return false
	if s <= 0.0:
		return true
	await get_tree().create_timer(s, false).timeout
	return is_inside_tree()


# --- waiting for a click -------------------------------------------------------------------

func _expect(cue: Callable) -> String:
	_cue = cue
	if not _early.is_empty():
		_busy = false
		return _early.pop_front()
	_busy = false
	_accepting = true
	_arm_help()
	var key: String = await _picked
	_help.cancel()
	_accepting = false
	debug_answer = []
	_clear_hints()
	return key


func _pick(key: String) -> void:
	var now := _accepting and not _busy
	if not now and not (_open and _busy and _early.is_empty()):
		return
	if _judge.is_valid() and not _judge.call(key):
		return
	if now:
		_picked.emit(key)
	else:
		_early.append(key)


func _after_line() -> void:
	_busy = false
	if not _accepting:
		return
	if not _early.is_empty():
		_picked.emit(_early.pop_front())
	else:
		_arm_help()


## `wants`: whether a click on a patient is an answer now (else they say their
## complaint again). `judge`: see _judge. Clicks count from here on, even if
## someone is still to say something before _expect.
func _open_step(wants := Callable(), judge := Callable()) -> void:
	_wants = wants
	_judge = judge
	_open = true
	_busy = true
	_early.clear()


func _close_step() -> void:
	_wants = Callable()
	_judge = Callable()
	_open = false
	_early.clear()
	_clear_hints()


func _arm_help() -> void:
	_help.arm(self, func(): return _accepting and not _busy, func(level: int):
		_busy = true
		if _hint.is_valid():
			_hint.call(level)
		if _cue.is_valid():
			await _cue.call(level)
		_after_line())


func _pulse_loop(n: CanvasItem) -> void:
	if n == null or not is_instance_valid(n):
		return
	Cafe6Art.pulse(n, 0.08, true)
	_pulsing.append(n)


func _clear_hints() -> void:
	for n in _pulsing:
		if is_instance_valid(n):
			Fx.pulse_stop(n)
	_pulsing.clear()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if not _accepting and not _open:
		return
	var pos: Vector2 = event.position
	if _chart.active:
		var region := _chart.region_at(_chart.get_local_mouse_position())
		if region != "":
			get_viewport().set_input_as_handled()
			_pick("chart:" + region)
			return
	if _canela and is_instance_valid(_canela):
		var local := _canela.to_local(_canela.get_canvas_transform().affine_inverse() * pos)
		if _canela.get_rect().has_point(local):
			get_viewport().set_input_as_handled()
			_pick("patient:canela")
			return
	# The patient under the click; where two overlap, the one in front.
	var front: _Patient = null
	for who in _patients:
		var pt: _Patient = _patients[who]
		if is_instance_valid(pt) and pt.visible and pt.hit_screen(pos) \
				and (front == null or pt.position.y > front.position.y):
			front = pt
	if front:
		get_viewport().set_input_as_handled()
		if _wants.is_valid() and _wants.call(front.who):
			_pick("patient:" + front.who)
		elif _accepting and not _busy and _said.has(front.who):
			_help.cancel()
			_busy = true
			await _say(front.who, [[_said[front.who]]])
			_after_line()
		return
	var on_juan := _exam.hit_juan(pos) if _exam else _juan.hit_screen(pos)
	# Juan: his last line again (no help step).
	if _accepting and not _busy and on_juan and _cue.is_valid():
		get_viewport().set_input_as_handled()
		_help.cancel()
		_busy = true
		await _cue.call(1)
		_after_line()


# --- the bar ---------------------------------------------------------------------------------

func _build_bar() -> void:
	_bar = CanvasLayer.new()
	_bar.layer = 8
	_bar.visible = false
	add_child(_bar)
	_bar.add_child(Episode.make_bar_panel())
	_bar_row = HBoxContainer.new()
	_bar_row.position = Vector2(0, Episode.BAR_TOP + 8)
	_bar_row.size = Vector2(1280, Episode.BAR_HEIGHT - 16)
	_bar_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_bar_row.add_theme_constant_override("separation", 8)
	_bar.add_child(_bar_row)


func _clear_bar() -> void:
	for c in _bar_row.get_children():
		_bar_row.remove_child(c)
		c.queue_free()
	_tiles.clear()
	_reply = null
	_bar.visible = false


func _show_reply(line: String) -> void:
	_clear_bar()
	var b := Button.new()
	b.text = Phrases.text(Episode.language, line)
	b.set_meta(HoverNames.META_TRANSLATE, func(): return Phrases.translation(Episode.l1(), line))
	b.custom_minimum_size = Vector2(340, 72)
	_style_button(b, Color(0.32, 0.55, 0.36))
	b.pressed.connect(func(): _pick("reply"))
	_bar_row.add_child(b)
	_reply = b
	_bar.visible = true


func _show_supplies() -> void:
	_clear_bar()
	for item in ClinicPhrases.ITEMS:
		var t := _Tile.new()
		t.item = item
		t.custom_minimum_size = TILE
		t.set_meta(HoverNames.META_ID, "name_e7_" + item)
		t.clicked.connect(func(): _pick("tile:" + item))
		_bar_row.add_child(t)
		_tiles[item] = t
	_bar.visible = true


func _style_button(b: Button, color: Color) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 28)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color.lightened(0.15) if state == "hover" else (color.darkened(0.15) if state == "pressed" else color)
		sb.set_corner_radius_all(16)
		sb.border_color = Color(0.1, 0.1, 0.1)
		sb.set_border_width_all(3)
		sb.content_margin_left = 24.0
		sb.content_margin_right = 24.0
		b.add_theme_stylebox_override(state, sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color.WHITE)


## A patient (any head/body NPC): standing (feet at the node), walking,
## seated in the waiting room, with a mood face.
class _Patient:
	extends Node2D
	var who := ""
	var mood := ""
	var seated := false
	var size := 1.0  # times the height their spot on the floor gives them
	var stature := 1.0  # their own height, times that (ClinicDay.STATURE)
	var _sit_pose := "sit_facing"
	var _sit_height := 0.0
	var _day: ClinicDay
	var _figure: NpcFigure
	var _pain: ClinicPain
	var _holding: Node2D  # a remedy they carry off (hold)

	func _init(speaker: String, day: ClinicDay) -> void:
		who = speaker
		_day = day
		size = day.patient_scale
		stature = STATURE.get(speaker, 1.0)

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_figure = _new_figure()
		add_child(_figure)
		_pain = ClinicPain.new()
		add_child(_pain)
		_figure.set_pose("waiting", true)
		_size()

	func _new_figure() -> NpcFigure:
		var f := NpcFigure.new()
		f.npc = Cast.npc_for(who)
		f.tappable = false
		f.even = EVEN
		return f

	func place_at(v: Vector2) -> void:
		position = v
		_size()

	func _size() -> void:
		if _figure == null:
			return
		if seated:
			_figure.sit_at(Vector2.ZERO, _sit_height * stature, _sit_pose)
		else:
			var h := _day.height_at(position.y) * size * stature
			_figure.stand_at(Vector2.ZERO, h, "waiting", true)
			if _holding:
				_holding.position = Vector2(0, -h * 0.5)
				_holding.scale = Vector2.ONE * h * 0.18

	## Sits, `h` tall as it looks, times their stature (the waiting room's
	## seated_height if 0).
	func sit(pose := "sit_facing", h := 0.0) -> void:
		turn(pose, false, 0.0, h)

	## Changes to pose `p` ("reading" is the standing profile, for walking; a
	## "sit_..." one sits them down, see sit), facing left or right, with their
	## mood's face. In `secs` the whole picture crossfades (awaitable): the new
	## one fades in over the old, which goes as it gets solid, so the room never
	## shows through where they overlap. NpcFigure's own dissolve can't do it:
	## seated and standing are different sizes, and a change of face right after
	## a change of pose cuts it short.
	func turn(p: String, left: bool, secs := 0.0, h := 0.0) -> void:
		var old := _figure
		var at := old.get_index()
		if secs > 0.0:
			_figure = _new_figure()
		_pain.stop()
		seated = p.begins_with("sit")
		if seated:
			_sit_pose = p
			_sit_height = h if h > 0.0 else _day.seated_height
		if secs <= 0.0:
			_pose_figure(p, left)
			return
		var under := CanvasGroup.new()
		var over := CanvasGroup.new()
		add_child(under)
		move_child(under, at)
		add_child(over)
		move_child(over, at + 1)
		old.reparent(under, false)
		over.self_modulate.a = 0.0
		over.add_child(_figure)
		_pose_figure(p, left)
		var t := create_tween().set_parallel()
		t.tween_property(over, "self_modulate:a", 1.0, secs)
		t.tween_property(under, "self_modulate:a", 0.0, secs / 2.0).set_delay(secs / 2.0)
		await t.finished
		_figure.reparent(self, false)
		move_child(_figure, at)
		over.queue_free()
		under.queue_free()

	func _pose_figure(p: String, left: bool) -> void:
		_figure.even_face = "Sad" if mood == "sad" else ""
		_figure.set_flipped(left, true)
		_figure.set_pose(p, true)
		if p != "reading":  # the moods are front faces
			set_mood(mood, true)
		_size()

	## Carries `item` in front of them from now on.
	func hold(item: String) -> void:
		_holding = Node2D.new()
		_holding.draw.connect(func(): ClinicSupplies.draw_item(_holding, item, Vector2.ZERO, 1.0))
		add_child(_holding)
		_size()

	## Red lines from what hurts (chart regions), while they're seated.
	func show_pain(regions: Array) -> void:
		_pain.start(_figure, regions)

	func set_pose(p: String) -> void:
		if seated:
			return
		_figure.set_pose(p)

	## Their face, on whatever pose they're in: "sad" (UNWELL), "angry", "happy",
	## "laughing", or "" for the pose's own.
	func set_mood(m: String, instant := false) -> void:
		mood = m
		match m:
			"":
				_figure.clear_face(instant)
			"happy":
				_figure.set_face("Happy", "TalkHappy", instant)
			"laughing":
				_figure.set_face("Laughing", "Laughing", instant)
			"angry":
				_figure.set_face("Mad", "TalkMad", instant)
			"sad":
				_figure.set_face("Sad", "TalkSad", instant)

	func set_talking(on: bool) -> void:
		_figure.set_talking(on)

	## Faces left (true) or right.
	func flip(on: bool) -> void:
		_figure.set_flipped(on)

	func hop(h: float) -> void:
		Fx.hop(_figure, h)

	func hit_screen(pos: Vector2) -> bool:
		return is_visible_in_tree() and _figure.is_on(get_canvas_transform().affine_inverse() * pos)


## A supply tile in the bar. A click gives it to the patient.
class _Tile:
	extends Control
	signal clicked
	var item := ""
	## Handed over already: faint, and no clicks.
	var used := false:
		set(v):
			used = v
			modulate.a = 0.35 if v else 1.0
			mouse_filter = Control.MOUSE_FILTER_IGNORE if v else Control.MOUSE_FILTER_STOP

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			clicked.emit()

	func _draw() -> void:
		var sz := size
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.93, 0.89, 0.8)
		sb.set_corner_radius_all(12)
		sb.border_color = Color(0.25, 0.2, 0.15)
		sb.set_border_width_all(2)
		draw_style_box(sb, Rect2(Vector2.ZERO, sz))
		ClinicSupplies.draw_item(self, item, sz / 2.0, minf(sz.x, sz.y) * 0.86)
