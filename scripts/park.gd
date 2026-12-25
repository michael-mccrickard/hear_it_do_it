extends Node2D
## The park. Episode 2: the end of Canela's trail. Episode 3: the cake
## contest, run by the Contest child node (contest.gd). Placeholder grounds
## (sky, grass, a path, trees and a bench drawn in _draw) until the park
## interior art exists.
##
## Searching, once the trail has led here ("Se fue al parque."): four dogs
## sit on the grass (Episode2Story.lineup, drawn at each reset). Click one and it comes along on
## its leash, into the inventory spot beside the poster; click another to
## swap. Then back to Rosa at the stand. Tap the poster to hear Rosa's
## description again.
## Come here before the trail does and the park is empty: the map's help
## level goes up and the map button pulses.

## Bottom center of each dog in lineup order.
@export var dog_positions: Array[Vector2] = [
	Vector2(250, 610), Vector2(520, 610), Vector2(800, 610), Vector2(1060, 610),
]
@export var sky_color := Color(0.78, 0.9, 0.98)
@export var grass_color := Color(0.62, 0.8, 0.5)
@export var path_color := Color(0.88, 0.82, 0.68)
@export var tree_color := Color(0.38, 0.6, 0.35)
@export var trunk_color := Color(0.5, 0.36, 0.24)
@export var bench_color := Color(0.6, 0.42, 0.26)
@export var horizon_y := 330.0
## How far the sky and grass reach past 0 and 1280 (fills the sides of the
## screen once the park is shrunk above the inventory bar).
@export var side_bleed := 120.0
## With the dogs here: how long before the poster plays Rosa's description.
@export var description_delay_s := 3.0

@onready var e2 := Episode.story() as Episode2Story
var _dogs := {}  # dog id -> Sprite2D
var _busy := false


func _ready() -> void:
	Episode.fit_place(self)
	if e2 == null:
		if not Episode.story() is Episode3Story:
			Episode.unused_place()
		return  # Episode 3: the Contest node runs the park
	Episode.checkpoint("park", scene_file_path)
	e2.set_hud_mode("park")
	if not e2.is_searching():
		Episode.unused_place()  # nobody here until the search
		return
	if not e2.reached_park():
		if e2.poster_given and e2.search_target() == "park":
			e2.follow_trail("park")  # arrived by the trail: the dogs are here
		else:
			if e2.poster_given:
				e2.raise_help()
			Episode.pulse_map_button(true)
			return
	for i in e2.lineup.size():
		var dog: String = e2.lineup[i]
		var s := _dog_sprite(dog)
		s.position = dog_positions[i]
		s.visible = dog != e2.dog_carried
		_dogs[dog] = s
	if e2.dog_carried != "":
		Episode.pulse_map_button(true)
	# A moment to look, then Rosa's description from the poster.
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = description_delay_s
	t.timeout.connect(func():
		Fx.pulse_once(e2._poster, 0.12)
		e2.play_description())
	add_child(t)
	t.start()


func _dog_sprite(dog: String) -> Sprite2D:
	var info: Dictionary = e2.DOGS[dog]
	var tex: Texture2D = info["texture"]
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.offset = Vector2(0, -tex.get_height() / 2.0)
	s.scale = Vector2.ONE * (info["height"] * 1.3 / tex.get_height())
	add_child(s)
	return s


func _unhandled_input(event: InputEvent) -> void:
	if _busy or _dogs.is_empty():
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	for dog in _dogs:
		var s: Sprite2D = _dogs[dog]
		if not s.visible:
			continue
		var local: Vector2 = s.get_global_transform().affine_inverse() * event.position
		if s.get_rect().has_point(local) and s.is_pixel_opaque(local):
			get_viewport().set_input_as_handled()
			_take(dog)
			return


## The clicked dog hops, then goes on the leash (the one already on it
## comes back to its spot).
func _take(dog: String) -> void:
	_busy = true
	var s: Sprite2D = _dogs[dog]
	if e2.dog_carried != "":
		var old: Sprite2D = _dogs[e2.dog_carried]
		old.modulate.a = 0.0
		old.visible = true
		create_tween().tween_property(old, "modulate:a", 1.0, 0.3)
		e2.drop_dog()
	var home := s.position
	var home_scale := s.scale
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(s, "position:y", home.y - 24.0, 0.14).set_ease(Tween.EASE_OUT)
	t.tween_property(s, "position:y", home.y, 0.16).set_ease(Tween.EASE_IN)
	await t.finished
	var slot := e2.dog_slot_position(dog) + Vector2(0, e2.hud_dog_height / 2.0)
	# Into the inventory bar (screen space), above it on the way.
	Episode.lift_to_top(s, self)
	var fly := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	fly.tween_property(s, "global_position", slot, 0.5)
	fly.tween_property(s, "scale", Vector2.ONE * (e2.hud_dog_height / s.texture.get_height()), 0.5)
	await fly.finished
	s.visible = false
	Episode.set_down(s, self, 0)
	s.position = home
	s.scale = home_scale
	e2.carry_dog(dog)
	Episode.pulse_map_button(true)
	_busy = false


func _draw() -> void:
	# Wider than 1280: the park is scaled down, so this fills the screen's sides.
	draw_rect(Rect2(-side_bleed, 0, 1280 + side_bleed * 2, horizon_y), sky_color)
	draw_rect(Rect2(-side_bleed, horizon_y, 1280 + side_bleed * 2, 720 - horizon_y), grass_color)
	# A path winding toward the horizon.
	draw_colored_polygon(PackedVector2Array([
		Vector2(560, horizon_y), Vector2(640, horizon_y),
		Vector2(760, 720), Vector2(440, 720)]), path_color)
	for tree in [Vector2(120, horizon_y + 10), Vector2(330, horizon_y - 5), Vector2(950, horizon_y + 5), Vector2(1180, horizon_y - 10)]:
		draw_rect(Rect2(tree.x - 10, tree.y - 70, 20, 80), trunk_color)
		draw_circle(tree + Vector2(0, -110), 62.0, tree_color)
		draw_circle(tree + Vector2(-40, -80), 44.0, tree_color)
		draw_circle(tree + Vector2(40, -82), 46.0, tree_color)
	# A bench on the right.
	draw_rect(Rect2(1000, horizon_y + 40, 170, 16), bench_color)
	draw_rect(Rect2(1000, horizon_y + 70, 170, 14), bench_color)
	draw_rect(Rect2(1010, horizon_y + 84, 12, 40), bench_color)
	draw_rect(Rect2(1148, horizon_y + 84, 12, 40), bench_color)
