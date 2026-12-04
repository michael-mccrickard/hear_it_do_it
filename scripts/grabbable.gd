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
	Fx.hop(_sprite, hop_height / scale.y, 1, 0.15, 0.2)


## Continuous pulse: the help level 3 cue.
func set_pulsing(on: bool) -> void:
	Fx.pulse_stop(_sprite)
	_sprite.scale = _base_scale
	if on:
		Fx.pulse_start(_sprite, pulse_amount, 0.35)
