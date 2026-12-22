class_name ClinicExam
extends CanvasGroup
## Episode 7's exam room, over the whole clinic while Juan sees a patient: the
## patient on the exam table (their seated isometric pose), Juan on the stool
## (seated profile, flipped to face them), the body chart, and the clock. ClinicDay makes one
## per visit, adds the patient's figure to `people`, and runs the lines. A
## CanvasGroup, so it crossfades as one picture (show_room / hide_room).

const ART := "res://art/Buildings/clinic_exam_room.jpeg"
## The room fills everything above the inventory bar (place coordinates: the
## place is drawn smaller to make room for the bar, Episode.fit_place).
const AREA := Rect2(-103.2, 0, 1486.4, 720)
## The black face of the clock in the picture.
const CLOCK := Rect2(227, 135, 137, 65)
## Where each one's feet are, and how tall they look seated.
const PATIENT_FEET := Vector2(574, 598)
const PATIENT_HEIGHT := 400.0
const JUAN_FEET := Vector2(866, 660)
const JUAN_HEIGHT := 410.0
## The chart, on the wall behind Juan.
const CHART_AT := Vector2(1000, 84)
## The remedies they've been given: a row centered on the patient.
const ROW_AT := Vector2(588, 436)
const ITEM_SIZE := 72.0
const ITEM_GAP := 62.0
## The temperature: both stand in front of the exam table, in profile.
const PATIENT_STANDS := Vector2(640, 700)
const JUAN_STANDS := Vector2(934, 704)
const STANDING_HEIGHT := 520.0
const THERMOMETER_SIZE := 84.0
## Where each patient's mouth is in the talking profile (SideNeutral body):
## from the feet, in fractions of their height.
const MOUTH := {
	"man1": Vector2(0.06, -0.70), "granny": Vector2(0.085, -0.78), "wom2": Vector2(0.105, -0.79),
	"baker": Vector2(0.135, -0.735), "dress_store_owner": Vector2(0.115, -0.77), "man3": Vector2(0.1, -0.755),
}

@export var fade_s := 0.7

var people: Node2D
var juan: NpcFigure  # the one showing: on the stool, or standing
var chart: ClinicChart
var clock_minutes := 0
var _seated_juan: NpcFigure
var _standing: Node2D
var _patient: NpcFigure    # standing
var _thermometer: Sprite2D
var _row: Node2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	self_modulate.a = 0.0
	var bg := Sprite2D.new()
	bg.texture = load(ART)
	bg.centered = false
	bg.position = AREA.position
	bg.scale = AREA.size / bg.texture.get_size()
	add_child(bg)
	var clock := Node2D.new()
	clock.draw.connect(func(): ClinicRoom.draw_time(clock, CLOCK, clock_minutes, 48))
	add_child(clock)
	chart = ClinicChart.new()
	chart.position = CHART_AT
	add_child(chart)
	people = Node2D.new()
	add_child(people)
	juan = NpcFigure.new()
	juan.npc = Cast.npc_for(Episode7Story.JUAN)
	juan.tappable = false
	people.add_child(juan)
	juan.set_flipped(true, true)
	juan.set_pose("sit_profile", true)
	juan.sit_at(JUAN_FEET, JUAN_HEIGHT, "sit_profile")
	_seated_juan = juan
	_row = Node2D.new()
	_row.position = ROW_AT
	add_child(_row)


func show_room() -> void:
	var t := create_tween()
	t.tween_property(self, "self_modulate:a", 1.0, fade_s)
	await t.finished


func hide_room() -> void:
	var t := create_tween()
	t.tween_property(self, "self_modulate:a", 0.0, fade_s)
	await t.finished


func hit_juan(pos: Vector2) -> bool:
	return juan.is_on(get_canvas_transform().affine_inverse() * pos)


## The patient has the remedy: it pops up in the row.
func give(item: String) -> void:
	var n := Node2D.new()
	n.scale = Vector2.ZERO
	n.draw.connect(func(): ClinicSupplies.draw_item(n, item, Vector2.ZERO, ITEM_SIZE))
	_row.add_child(n)
	var count := _row.get_child_count()
	for i in count:
		var c: Node2D = _row.get_child(i)
		var x := (i - (count - 1) / 2.0) * ITEM_GAP
		if c == n:
			c.position.x = x
		else:
			c.create_tween().tween_property(c, "position:x", x, 0.2).set_trans(Tween.TRANS_SINE)
	n.create_tween().tween_property(n, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func fade_items(secs := 0.5) -> void:
	if _row.get_child_count() == 0:
		return
	var t := create_tween()
	t.tween_property(_row, "modulate:a", 0.0, secs)
	await t.finished


## Both on their feet for the temperature, Juan holding out the thermometer
## (ClinicDay dissolves to it, and back with sit_down).
func stand_up(npc: String) -> void:
	people.visible = false
	_row.visible = false
	_standing = Node2D.new()
	add_child(_standing)
	_patient = _figure(npc)
	_patient.set_pose("reading", true)  # the standing profile
	_patient.stand_at(PATIENT_STANDS, STANDING_HEIGHT)
	juan = _figure(_seated_juan.npc)
	juan.set_flipped(true, true)
	juan.set_pose("giving", true)
	juan.set_face("ProfileSilent", "ProfileTalk", true)
	juan.stand_at(JUAN_STANDS, STANDING_HEIGHT)
	_thermometer = Sprite2D.new()
	_thermometer.texture = ClinicSupplies.texture("termometro")
	_thermometer.scale = Vector2.ONE * THERMOMETER_SIZE / _thermometer.texture.get_height()
	var hand := NPC_Data.for_npc(juan.npc).prop_offset("Give")
	hand.x = -hand.x  # he faces left
	_thermometer.position = juan.position + (juan.canvas / 2.0 + hand) * juan.scale + Vector2(-6, -24)
	_standing.add_child(_thermometer)


func _figure(npc: String) -> NpcFigure:
	var f := NpcFigure.new()
	f.npc = npc
	f.tappable = false
	_standing.add_child(f)
	return f


## The patient opens their mouth (the talking profile, saying nothing) and
## the thermometer goes to it, level, the bulb first.
func take_temperature() -> void:
	_patient.set_talking(true)
	var turn := 0.6
	var bulb := Vector2(-0.42, 0.42) * THERMOMETER_SIZE  # in the picture, from its middle
	var mouth: Vector2 = PATIENT_STANDS + MOUTH.get(_patient.npc, Vector2(0.1, -0.75)) * STANDING_HEIGHT
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	t.tween_property(_thermometer, "position", mouth - bulb.rotated(turn), 0.5)
	t.tween_property(_thermometer, "rotation", turn, 0.5)
	await t.finished


func sit_down() -> void:
	_standing.queue_free()
	_standing = null
	juan = _seated_juan
	people.visible = true
	_row.visible = true
