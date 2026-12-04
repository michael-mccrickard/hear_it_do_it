extends Area2D
## A piece of fruit. Clickable while it sits on the counter.

signal picked(fruit: Area2D)

@export var kind := ""
@export var fly_time := 0.35
@export var pulse_amount := 0.18
@export var hop_height := 18.0

var home_position: Vector2
var on_counter := true
var hover_highlight := false

var _sprite: Sprite2D
var _base_scale: Vector2
var _pulse_tween: Tween


func _ready() -> void:
	_sprite = $Sprite2D
	_base_scale = _sprite.scale
	input_pickable = true
	input_event.connect(_on_input_event)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))


func _on_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if not on_counter:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		picked.emit(self)


func _on_hover(inside: bool) -> void:
	if hover_highlight and on_counter:
		_sprite.modulate = Color(1.25, 1.25, 1.25) if inside else Color.WHITE


## Quick straight move to a global position (the vendor's hand). Awaitable.
func fly_to(target: Vector2) -> void:
	var t := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "global_position", target, fly_time)
	await t.finished


## Arcing jump to a global position (hand to crate). Awaitable.
func jump_to(target: Vector2, height := 170.0, time := 0.6) -> void:
	var start := global_position
	var arc := func(k: float) -> void:
		var p := start.lerp(target, k)
		p.y -= height * 4.0 * k * (1.0 - k)
		global_position = p
	var t := create_tween()
	t.tween_method(arc, 0.0, 1.0, time)
	await t.finished


## Back to its spot on the counter. Awaitable.
func return_home() -> void:
	var t := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(self, "position", home_position, fly_time)
	await t.finished


## One small hop: the "this one" cue at help level 2.
func hop() -> void:
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(_sprite, "position:y", -hop_height / scale.y, 0.15).set_ease(Tween.EASE_OUT)
	t.tween_property(_sprite, "position:y", 0.0, 0.2).set_ease(Tween.EASE_IN)


## Continuous pulse: the help level 3 cue.
func set_pulsing(on: bool) -> void:
	if _pulse_tween:
		_pulse_tween.kill()
		_pulse_tween = null
	_sprite.scale = _base_scale
	if on:
		_pulse_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		_pulse_tween.tween_property(_sprite, "scale", _base_scale * (1.0 + pulse_amount), 0.35)
		_pulse_tween.tween_property(_sprite, "scale", _base_scale, 0.35)
