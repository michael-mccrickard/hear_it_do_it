extends TextureButton
## A building on the town map. Hovering lifts it a little; clicking emits
## `chosen`, and the map (town.gd) decides what happens: go inside, or
## during a delivery, take the crate there.
## Delivery help cues: wiggle() at help level 2, set_pulsing() at level 3.
## The building art has a version per language (Bakery_es.png, Bakery_en.png):
## the scene can point at either, and _ready swaps in the one for L2
## (Episode.language).

signal chosen(building: TextureButton)

## "produce", "bakery", "clothing" or "beverage" (matches Episode's shop ids).
@export var place_id := ""
@export_file("*.tscn") var target_scene := ""
@export var hover_scale := 1.05
@export var pulse_scale := 1.08
@export var wiggle_degrees := 4.0
## Only the building's opaque pixels are clickable, not its transparent margins.
@export var use_alpha_mask := true

var _hover_tween: Tween
var _pulse_tween: Tween
var _wiggle_tween: Tween


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	resized.connect(func(): pivot_offset = size / 2.0)
	pivot_offset = size / 2.0
	_use_language_art()
	if use_alpha_mask and texture_normal:
		var mask := BitMap.new()
		mask.create_from_image_alpha(texture_normal.get_image(), 0.2)
		texture_click_mask = mask
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))
	pressed.connect(func(): chosen.emit(self))


## Swaps texture_normal for the L2 version of the same art:
## res://art/Buildings/Bakery_es.png -> res://art/Buildings/Bakery_en.png.
func _use_language_art() -> void:
	if texture_normal == null or texture_normal.resource_path == "":
		return
	var path := texture_normal.resource_path
	var base := path.get_basename()
	for suffix in ["_es", "_en"]:
		if base.ends_with(suffix):
			base = base.left(base.length() - suffix.length())
	var want := "%s_%s.png" % [base, Episode.language]
	if want == path or base == path.get_basename():
		return  # already the L2 version, or art with no language versions (the post office)
	if ResourceLoader.exists(want):
		texture_normal = load(want)
	elif FileAccess.file_exists(want):  # not imported by the editor yet
		texture_normal = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(want)))
	else:
		push_warning("map_building: no %s, keeping %s" % [want, path])


func _hover(on: bool) -> void:
	if _pulse_tween:
		return  # the pulse owns the scale while it runs
	if _hover_tween:
		_hover_tween.kill()
	_hover_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(self, "scale", Vector2.ONE * (hover_scale if on else 1.0), 0.18)


## Three quick side-to-side tilts: the help level 2 cue.
func wiggle() -> void:
	if _wiggle_tween:
		_wiggle_tween.kill()
	var a := deg_to_rad(wiggle_degrees)
	_wiggle_tween = create_tween().set_trans(Tween.TRANS_SINE)
	for i in 3:
		_wiggle_tween.tween_property(self, "rotation", a, 0.08)
		_wiggle_tween.tween_property(self, "rotation", -a, 0.16)
	_wiggle_tween.tween_property(self, "rotation", 0.0, 0.08)


## Continuous grow-and-shrink: the help level 3 cue.
func set_pulsing(on: bool) -> void:
	if _pulse_tween:
		_pulse_tween.kill()
		_pulse_tween = null
	if _hover_tween:
		_hover_tween.kill()
	scale = Vector2.ONE
	if on:
		_pulse_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		_pulse_tween.tween_property(self, "scale", Vector2.ONE * pulse_scale, 0.4)
		_pulse_tween.tween_property(self, "scale", Vector2.ONE, 0.4)
