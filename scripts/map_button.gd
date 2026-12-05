extends CanvasLayer
## Back-to-the-map button, dropped into every place scene. M does the same.
## set_pulsing() (via Episode.pulse_map_button) draws attention to it, e.g.
## once a crate has been picked up.

const TOWN_SCENE := "res://scenes/town.tscn"

@onready var _button: TextureButton = $Button

var _tween: Tween


func _ready() -> void:
	add_to_group("map_button")
	_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_button.pivot_offset = _button.size / 2.0
	_button.pressed.connect(go_to_map)
	_button.mouse_entered.connect(_hover.bind(true))
	_button.mouse_exited.connect(_hover.bind(false))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		go_to_map()


func go_to_map() -> void:
	Episode.stop_voice()  # whoever was talking (a help line too): you know where you're going
	Episode.captions.clear()
	Episode.clear_last_lines()  # an NPC click replays only what was said in this place
	get_tree().change_scene_to_file(TOWN_SCENE)


func set_pulsing(on: bool) -> void:
	Fx.pulse_stop(_button)
	_button.scale = Vector2.ONE
	if on:
		Fx.pulse_start(_button, 0.2, 0.4)


func _hover(on: bool) -> void:
	if Fx.is_pulsing(_button):
		return
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_button, "scale", Vector2.ONE * (1.1 if on else 1.0), 0.15)
