extends Node2D
## The post office (Episode 4). Jorge is behind the counter.
##
## Tap a box in the inventory bar: it lands on the scale on the counter, its
## paper flies up to the display spot, and Jorge reads the label ("Está bien.
## Una caja para Ana en Guatemala.") and names the price ("Siete pesos, por
## favor."). Then you pay with bills, and Jorge counts (payment.gd, shared
## with the beverage store). Paid: "¡Gracias!" and the box and the bills go
## behind the counter (mailed). Tap Jorge for the price again, the display
## paper for the label.
##
## Leave with a box on the counter and it goes back into the bar, unpaid.

@onready var e4: Episode4Story = Episode.story() as Episode4Story
@onready var jorge: Node2D = $Jorge
@onready var _box_spot: Marker2D = $BoxSpot
@onready var _bill_spot: Marker2D = $BillSpot
@onready var _counter: Sprite2D = $Counter

## Centers of the three piles of bills when the money is opened (screen).
@export var pile_centers: Array[Vector2] = [Vector2(500, 548), Vector2(640, 548), Vector2(780, 548)]
@export var bill_size := Vector2(104, 56)
## Where the scale's display (BÁSCULA / SCALE) is in the counter art, in its
## pixels: its translation shows on mouseover (with captions on).
@export var scale_display_rect := Rect2(1190, 118, 295, 108)

var _busy := true:
	set(v):
		_busy = v
		if _pay:
			_pay.blocked = v
## The order whose box is on the counter (-1 for none).
var _order := -1
var _box: Parcel
var _pay: Payment


func _ready() -> void:
	Episode.fit_place(self)
	_use_language_counter()
	var display := Node2D.new()
	display.set_meta(HoverNames.META_RECT, scale_display_rect)
	display.set_meta(HoverNames.META_TRANSLATE, func(): return UiText.t("art_scale", Episode.l1()))
	_counter.add_child(display)
	get_viewport().physics_object_picking = true
	get_viewport().physics_object_picking_first_only = true
	Episode.story().set_hud_mode("left")
	if e4 == null:
		jorge.visible = false  # only Episode 4 uses the post office
		Episode.unused_place()
		return
	Episode.checkpoint("post_office", scene_file_path)
	var again := e4.next_box  # rewound to a box's scene: straight onto the counter
	e4.next_box = -1
	_pay = Payment.new()
	_pay.speaker = "jorge"
	_pay.say = _say
	_pay.on_paid = _mailed
	_pay.pile_centers = pile_centers
	_pay.bill_size = bill_size
	_pay.blocked = true
	add_child(_pay)
	_pay.bill_spot = _bill_spot.global_position
	e4.box_tapped.connect(_on_box_tapped)
	e4.paper_speaker_pressed.connect(_on_paper)
	jorge.tapped.connect(_on_jorge)
	await get_tree().create_timer(0.5, false).timeout
	if again >= 0:
		_busy = false
		_on_box_tapped(again)
		return
	await _say(["g1"])
	_busy = false
	if not e4.boxes_in_bar().is_empty():
		var icon := e4.box_icon(e4.boxes_in_bar()[0])
		if icon:
			Fx.pulse_once(icon, 0.15)


func _exit_tree() -> void:
	if e4 == null:
		return
	if _order >= 0 and e4.status(_order) != "mailed":
		e4.set_on_counter(-1)  # back into the bar, unpaid
	e4.hide_paper()


## Jorge says clips back to back (his count: B then N), talking while he does,
## in the pose for what he's saying (_pose_for).
func _say(clips: Array, gap := 0.0) -> bool:
	var p := _pose_for(clips)
	if p != "":
		jorge.set_pose(p)
	jorge.set_talking(true)
	var ok := await e4.play_seq(clips, "jorge", gap if gap > 0.0 else e4.count_gap_s)
	jorge.set_talking(false)
	if p == "oops":
		jorge.set_pose("asking")  # the bills come back; still waiting to be paid
	return ok


## Side on reading a label, palm up for the price and the count, a shrug for
## "Uy, es mucho.", happy for "¡Gracias!" ("" keeps the pose he's in).
func _pose_for(clips: Array) -> String:
	if clips.is_empty():
		return ""
	var id: String = clips[0]
	for c in e4.CUSTOMERS:
		if c["label"] == id:
			return "reading"
	if id == e4.TOO_MUCH_LINE:
		return "oops"
	if id == "r1":
		return "happy"
	if id.begins_with("e4_p") or id.begins_with("e4_n") or id.begins_with("e4_b"):
		return "asking"
	return ""


## The counter art has a version per language (the scale's display reads
## BÁSCULA or SCALE): the scene points at the _es file; this swaps in L2's.
func _use_language_counter() -> void:
	var want := "res://art/Buildings/post_office_counter_%s.png" % Episode.language
	if ResourceLoader.exists(want) and _counter.texture.resource_path != want:
		_counter.texture = load(want)


# --- a box on the counter -----------------------------------------------------------

func _on_box_tapped(i: int) -> void:
	if _busy or _order >= 0 or not is_inside_tree():
		return
	_busy = true
	e4.next_box = i  # each box is a scene of its own
	Episode.checkpoint("post_office", scene_file_path)
	e4.next_box = -1
	var icon := e4.box_icon(i)
	var from: Vector2 = icon.position + icon.size / 2.0 if icon else Vector2(640, Episode.bar_center_y())
	e4.set_on_counter(i)
	_order = i
	_box = Parcel.new()
	_box.customer = e4.customer(i)
	_box.close()
	add_child(_box)
	Episode.lift_to_top(_box, self)
	_box.global_position = from + Vector2(0, 30)
	_box.scale = Vector2.ONE * 0.6
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(_box, "global_position", _box_spot.global_position, 0.5)
	t.tween_property(_box, "scale", Vector2.ONE * Episode.WORLD_SCALE, 0.5)
	await t.finished
	Episode.set_down(_box, self, Layers.ITEMS)
	await e4.show_paper(i)
	await get_tree().create_timer(0.3, false).timeout
	jorge.set_flipped(true)  # turns to the box on the scale to read its label
	await _say([e4.label_line(i)])
	await get_tree().create_timer(0.25, false).timeout
	_pay.start(e4.price(i), e4.price_line(i))
	await _say([e4.price_line(i)])
	jorge.set_flipped(false)  # back to you once he's named the price
	_busy = false
	_pay.arm_help()


func _on_jorge() -> void:
	if _busy or _pay.counting:
		return
	if _order < 0:
		Episode.replay_last("jorge")  # no box on the counter: what he last said
		return
	_busy = true
	await _say([e4.price_line(_order)])
	_busy = false
	_pay.arm_help()


func _on_paper() -> void:
	if _busy or _pay.counting or _order < 0 or not is_inside_tree():
		return
	_busy = true
	await _say([e4.label_line(_order)])
	_busy = false
	_pay.arm_help()


## Paid: the box goes behind the counter (the bills fade with it).
func _mailed() -> void:
	var i := _order
	var box := _box  # the next one may be on its way before this one has gone
	_box = null
	e4.mail(i)
	_order = -1
	e4.hide_paper()
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(box, "position:y", box.position.y - 40, 0.45)
	t.tween_property(box, "modulate:a", 0.0, 0.45)
	await t.finished
	box.queue_free()
	if _order >= 0:
		return  # another box is on the counter already
	jorge.set_pose("waiting")
	if e4.boxes_in_bar().is_empty():
		Episode.pulse_map_button(true)  # back to Julia's
	else:
		var icon := e4.box_icon(e4.boxes_in_bar()[0])
		if icon:
			Fx.pulse_once(icon, 0.15)
