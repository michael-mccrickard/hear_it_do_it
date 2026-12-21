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
const JUAN_FEET := Vector2(866, 642)
const JUAN_HEIGHT := 410.0
## The chart, on the wall behind Juan.
const CHART_AT := Vector2(1000, 84)
## The remedy, once it's given: on the patient's lap. The next one takes its place.
const ITEM_AT := Vector2(620, 440)
const ITEM_SIZE := 74.0

@export var fade_s := 0.7

var people: Node2D
var juan: NpcFigure
var chart: ClinicChart
var clock_minutes := 0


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


var _held: Node2D

## The patient has the remedy: it pops up on their lap, in place of the last.
func give(item: String) -> void:
	var n := Node2D.new()
	n.position = ITEM_AT
	n.scale = Vector2.ZERO
	n.draw.connect(func(): ClinicSupplies.draw_item(n, item, Vector2.ZERO, ITEM_SIZE))
	people.add_child(n)
	if _held:
		_held.queue_free()
	_held = n
	var t := n.create_tween()
	t.tween_property(n, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
