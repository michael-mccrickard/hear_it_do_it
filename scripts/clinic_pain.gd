class_name ClinicPain
extends CanvasGroup
## Red "pain lines" on a patient sitting in Episode 7's waiting room: short
## strokes radiating from whatever hurts. They fade in, pulse, fade out, rest
## for a couple of seconds, and start again, until stop().
##
##   start(figure, regions)  the seated figure, and the chart regions that hurt
##                           ("rodilla_r", ["ojo_r", "ojo_l"]...: ClinicChart's
##                           ids; the patient's right is on the viewer's left)
##   stop()                  takes them away
##
## Where each part is comes from SPOTS, measured on each NPC's SitFacing body.
## Units: hundredths of the body canvas's height; x from the canvas's middle,
## y from its top. For pain in the back the lines come out from behind the
## body, on both sides. A CanvasGroup, so each line fades as one picture
## (its edge and round ends don't show through each other).

## The cycle, in seconds.
@export var fade_in_s := 0.35
@export var pulse_s := 0.55
@export var pulses := 3
@export var fade_out_s := 0.45
@export var rest_s := 2.0
## How far the lines move outward on each pulse (a fraction of their length).
@export var pulse_reach := 0.45
## How solid the lines are at their strongest (1 = not see-through).
@export_range(0.0, 1.0, 0.05) var opacity := 0.5
## The small parts of the head (SMALL_PARTS): their lines are drawn this much
## the size of the others, and this solid.
@export_range(0.1, 1.0, 0.05) var small_scale := 0.5
@export_range(0.0, 1.0, 0.05) var small_opacity := 0.35
## Line thickness, in the units above.
@export var thickness := 1.3
@export var line_color := Color(0.92, 0.1, 0.1)
## A light edge, so the red shows on black clothes.
@export var edge_color := Color(1, 1, 1, 0.9)

const SMALL_PARTS := ["ojo", "oreja", "nariz", "boca"]
## Each patient's spots. Sided parts are [the patient's right, their left].
const SPOTS := {
	"man1": {
		"cabeza": Vector2(1.2, 24.2), "ojo": [Vector2(0.5, 24.5), Vector2(6.2, 24.5)],
		"oreja": [Vector2(-7.5, 26.7), Vector2(10, 25)], "nariz": Vector2(5.5, 27), "boca": Vector2(2.5, 32),
		"cuello": Vector2(1, 36), "hombro": [Vector2(-12.5, 38), Vector2(15.5, 38)],
		"pecho": Vector2(1.2, 45), "estomago": Vector2(1.5, 54), "espalda": Vector2(1.2, 47),
		"brazo": [Vector2(-16.2, 50), Vector2(18.2, 50)], "codo": [Vector2(-16.2, 50), Vector2(18.2, 50)], "mano": [Vector2(-10, 63), Vector2(11.7, 63)],
		"rodilla": [Vector2(-7.7, 73), Vector2(10, 73)], "pierna": [Vector2(-7.7, 82), Vector2(10.5, 82)],
		"pie": [Vector2(-8.2, 95), Vector2(12, 95)],
	},
	"granny": {
		"cabeza": Vector2(0, 16.5), "ojo": [Vector2(-0.7, 19), Vector2(6.7, 19)],
		"oreja": [Vector2(-8.2, 20.5), Vector2(10.5, 20.5)], "nariz": Vector2(3.7, 21), "boca": Vector2(3, 25.5),
		"cuello": Vector2(0.2, 31), "hombro": [Vector2(-12.7, 37), Vector2(12.7, 37)],
		"pecho": Vector2(0.2, 42), "estomago": Vector2(0.2, 52), "espalda": Vector2(0.2, 45),
		"brazo": [Vector2(-16, 47.5), Vector2(16, 47.5)], "codo": [Vector2(-16, 47.5), Vector2(16, 47.5)], "mano": [Vector2(-9, 60), Vector2(8.7, 60)],
		"rodilla": [Vector2(-6.5, 70), Vector2(6.7, 70)], "pierna": [Vector2(-6.5, 81), Vector2(6.7, 81)],
		"pie": [Vector2(-6, 93.5), Vector2(6, 93.5)],
	},
	"wom2": {
		"cabeza": Vector2(-0.5, 13), "ojo": [Vector2(-2.5, 15.5), Vector2(3.5, 15.5)],
		"oreja": [Vector2(-10.2, 16.2), Vector2(10.2, 16.2)], "nariz": Vector2(4.5, 17.7), "boca": Vector2(2.5, 22.2),
		"cuello": Vector2(0, 27), "hombro": [Vector2(-13.2, 33), Vector2(13.7, 33)],
		"pecho": Vector2(0, 39), "estomago": Vector2(0, 50), "espalda": Vector2(0, 42),
		"brazo": [Vector2(-16.2, 46), Vector2(16.2, 46)], "codo": [Vector2(-16.2, 46), Vector2(16.2, 46)], "mano": [Vector2(-8.2, 61), Vector2(8.5, 61)],
		"rodilla": [Vector2(-6.5, 72), Vector2(6.7, 72)], "pierna": [Vector2(-6.3, 82), Vector2(6.5, 82)],
		"pie": [Vector2(-6.3, 95), Vector2(6.2, 95)],
	},
	"baker": {
		"cabeza": Vector2(0.5, 12.5), "ojo": [Vector2(0.5, 15.5), Vector2(8.5, 15.5)],
		"oreja": [Vector2(-10.2, 19.2), Vector2(12.2, 18)], "nariz": Vector2(6.2, 19), "boca": Vector2(5, 23.7),
		"cuello": Vector2(0.5, 30.5), "hombro": [Vector2(-13.2, 37), Vector2(13.2, 37)],
		"pecho": Vector2(0, 42.5), "estomago": Vector2(0, 54), "espalda": Vector2(0, 46),
		"brazo": [Vector2(-15.7, 50), Vector2(15.7, 50)], "codo": [Vector2(-15.7, 50), Vector2(15.7, 50)], "mano": [Vector2(-9.5, 63), Vector2(9.7, 63)],
		"rodilla": [Vector2(-8.7, 73), Vector2(8.7, 73)], "pierna": [Vector2(-8.7, 82), Vector2(8.7, 82)],
		"pie": [Vector2(-10.5, 94.5), Vector2(10.7, 94.5)],
	},
	"dress_store_owner": {
		"cabeza": Vector2(-1.2, 9), "ojo": [Vector2(-0.7, 10.5), Vector2(7.2, 10.5)],
		"oreja": [Vector2(-9.2, 12), Vector2(12.2, 12)], "nariz": Vector2(4.7, 13.7), "boca": Vector2(3, 19),
		"cuello": Vector2(1, 25), "hombro": [Vector2(-14, 34), Vector2(14.7, 34)],
		"pecho": Vector2(0.2, 38), "estomago": Vector2(0.2, 51), "espalda": Vector2(0.2, 42),
		"brazo": [Vector2(-17.2, 47), Vector2(17.7, 47)], "codo": [Vector2(-17.2, 47), Vector2(17.7, 47)], "mano": [Vector2(-7.2, 59), Vector2(7.5, 59)],
		"rodilla": [Vector2(-7.2, 69), Vector2(8.2, 69)], "pierna": [Vector2(-6.5, 80), Vector2(7.7, 80)],
		"pie": [Vector2(-7.7, 95), Vector2(8.5, 95)],
	},
	"man3": {
		"cabeza": Vector2(-1.2, 4.5), "ojo": [Vector2(-0.7, 5.5), Vector2(7.7, 5.5)],
		"oreja": [Vector2(-11, 8), Vector2(13, 6.2)], "nariz": Vector2(5.7, 8.7), "boca": Vector2(4, 14.5),
		"cuello": Vector2(-0.2, 22), "hombro": [Vector2(-16.5, 29), Vector2(17, 29)],
		"pecho": Vector2(0, 40), "estomago": Vector2(0, 50), "espalda": Vector2(0, 39),
		"brazo": [Vector2(-19.7, 44), Vector2(19.7, 44)], "codo": [Vector2(-19.7, 44), Vector2(19.7, 44)], "mano": [Vector2(-11, 57.5), Vector2(11, 57.5)],
		"rodilla": [Vector2(-9.7, 67), Vector2(9.5, 67)], "pierna": [Vector2(-10.5, 78), Vector2(10.2, 78)],
		"pie": [Vector2(-10.5, 93), Vector2(12.2, 93)],
	},
}

## How the lines sit around each part: [the oval they start from, their
## length, how many, the first and last angle in degrees (0 is right, 90 down)].
## A full turn is 0 to 360.
const SHAPES := {
	"cabeza": [Vector2(15, 17), 6.0, 9, -200.0, 20.0],
	"ojo": [Vector2(3.6, 3.4), 2.8, 8, 0.0, 360.0],
	"oreja_r": [Vector2(4, 4.5), 5.0, 5, 110.0, 250.0],
	"oreja_l": [Vector2(4, 4.5), 5.0, 5, -70.0, 70.0],
	"nariz": [Vector2(3.6, 3.6), 3.2, 8, 0.0, 360.0],
	"boca": [Vector2(5.5, 3.8), 3.4, 10, 0.0, 360.0],
	"cuello": [Vector2(6.5, 3.2), 4.2, 10, 0.0, 360.0],
	"hombro": [Vector2(4.6, 4.6), 4.6, 9, 0.0, 360.0],
	"pecho": [Vector2(6, 5), 4.6, 10, 0.0, 360.0],
	"estomago": [Vector2(6.5, 5), 4.8, 10, 0.0, 360.0],
	"brazo": [Vector2(4.8, 9.5), 4.6, 12, 0.0, 360.0],
	"codo": [Vector2(4.4, 4.4), 4.4, 9, 0.0, 360.0],
	"mano": [Vector2(5, 4.6), 4.4, 9, 0.0, 360.0],
	"rodilla": [Vector2(4.8, 4.2), 4.4, 9, 0.0, 360.0],
	"pierna": [Vector2(4.8, 5.4), 4.4, 9, 0.0, 360.0],
	"pie": [Vector2(6.2, 4.2), 4.4, 10, 0.0, 360.0],
	"espalda_r": [Vector2(18.5, 17), 7.5, 6, 135.0, 225.0],
	"espalda_l": [Vector2(18.5, 17), 7.5, 6, -45.0, 45.0],
}

var _figure: NpcFigure
var _strokes: Node2D
var _lines: Array = []  # [start, end] in canvas units (hundredths of its height)
var _t := 0.0
var _reach := 0.0
var _size := 1.0     # small_scale for the small parts
var _solid := 0.5    # their opacity


func _ready() -> void:
	visible = false
	_strokes = Node2D.new()
	_strokes.draw.connect(_draw_strokes)
	add_child(_strokes)


func start(figure: NpcFigure, regions: Array) -> void:
	stop()
	_figure = figure
	var spots: Dictionary = SPOTS.get(figure.npc, {})
	var behind := false
	var small: bool = not regions.is_empty() and regions.all(func(x): return x.trim_suffix("_r").trim_suffix("_l") in SMALL_PARTS)
	_size = small_scale if small else 1.0
	_solid = small_opacity if small else opacity
	for region: String in regions:
		var part := region.trim_suffix("_r").trim_suffix("_l")
		if not spots.has(part):
			push_warning("ClinicPain: no spot for '%s' on %s" % [region, figure.npc])
			continue
		var at: Vector2 = spots[part][1 if region.ends_with("_l") else 0] if spots[part] is Array else spots[part]
		if part == "espalda":
			behind = true
			_add_lines(at, SHAPES["espalda_r"])
			_add_lines(at, SHAPES["espalda_l"])
		else:
			_add_lines(at, SHAPES.get(region, SHAPES.get(part)))
	if _lines.is_empty():
		return
	# In front of the patient, or behind for the back.
	get_parent().move_child(self, 0 if behind else -1)
	_t = 0.0
	visible = true
	_process(0.0)


func stop() -> void:
	_lines.clear()
	visible = false


func _add_lines(at: Vector2, shape: Array) -> void:
	var oval: Vector2 = shape[0] * _size
	var n: int = shape[2]
	var full: bool = shape[4] - shape[3] >= 360.0
	for i in n:
		var a := deg_to_rad(lerpf(shape[3], shape[4], float(i) / (n if full else n - 1)))
		var dir := Vector2(cos(a), sin(a))
		var length: float = shape[1] * _size * (1.0 if i % 2 == 0 else 0.7)
		_lines.append([at + dir * oval, dir * length])


func _process(delta: float) -> void:
	if not visible or not is_instance_valid(_figure):
		return
	# With the figure (it hops), in hundredths of its canvas's height.
	var unit := _figure.canvas.y / 100.0
	scale = _figure.scale * unit
	position = _figure.position + Vector2(_figure.canvas.x / 2.0, 0) * _figure.scale
	var beat := pulse_s * pulses
	_t = fmod(_t + delta, fade_in_s + beat + fade_out_s + rest_s)
	var t := _t
	if t < fade_in_s:
		self_modulate.a = _solid * t / fade_in_s
		_reach = 0.0
	elif t < fade_in_s + beat:
		self_modulate.a = _solid
		_reach = 0.5 - 0.5 * cos(TAU * (t - fade_in_s) / pulse_s)
	else:
		self_modulate.a = _solid * maxf(0.0, 1.0 - (t - fade_in_s - beat) / fade_out_s)
		_reach = 0.0
	_strokes.queue_redraw()


func _draw_strokes() -> void:
	var w := thickness * _size * (1.0 + 0.25 * _reach)
	for edge: bool in [true, false]:
		var color := edge_color if edge else line_color
		var r := w / 2.0 + (0.45 * _size if edge else 0.0)
		for l in _lines:
			var from: Vector2 = l[0] + l[1] * pulse_reach * _reach * 0.5
			var to: Vector2 = from + l[1] * (1.0 + pulse_reach * _reach * 0.5)
			_strokes.draw_line(from, to, color, r * 2.0)
			_strokes.draw_circle(from, r, color)
			_strokes.draw_circle(to, r, color)
