extends Node2D
## A character behind the stand, built from PlanetLingo NPC art: separate
## Body and Head sprites. Pose changes cross-dissolve, and the head shows an
## open-mouth face for as long as a clip is playing.
##
## `character` picks the art set: "man1" (George, playing Jorge) or "wom1"
## (Virginia, playing Rosa). Head offsets are the "front" values from
## PlanetLingo's NPC/Man1.tres and NPC/Wom1.tres for the combinations used here.
##
## Facing: `mirrored` is the figure's resting orientation (toward the fruit).
## set_flipped(true) turns them the other way (toward the crate on the left
## counter, or toward Jorge at the party) with a quick cross-dissolve;
## set_flipped(false) turns them back. `flipped` says which way they face now.

signal tapped
signal _talking_stopped

const CHARACTERS := {
	"man1": {
		"body_dir": "res://art/man1/body/George_Sprites_Headless_",
		"head_dir": "res://art/man1/head/George_Sprites_Head_",
		"body_files": {
			"Neutral": "0008_Neutral", "Accept": "0014_Accept", "SidePoint": "0001_SidePoint",
			"Joy": "0003_Joy", "Shrug": "0013_Shrug", "Distressed": "0006_Distressed",
		},
		"head_files": {
			"Neutral": "0008_Neutral", "TalkNeutral": "0003_TalkNeutral", "Happy": "0012_Happy",
			"TalkHappy": "0005_TalkHappy", "Amused": "0014_Amused", "Sad": "0002_Sad",
		},
		## pose name -> [body, closed-mouth head, talking head]
		"poses": {
			"waiting": ["Neutral", "Neutral", "TalkNeutral"],
			"asking": ["Accept", "Neutral", "TalkNeutral"],
			"pointing": ["SidePoint", "Neutral", "TalkNeutral"],
			"receiving": ["Accept", "Happy", "TalkHappy"],
			"pleased": ["Joy", "Happy", "TalkHappy"],
			"puzzled": ["Shrug", "Amused", "TalkNeutral"],
			"distressed": ["Distressed", "", ""],  # a complete sprite: no head
			"sad": ["Neutral", "Sad", "TalkNeutral"],
			# Episode 2's search: the sad face stays on even while he talks.
			"sad_pointing": ["SidePoint", "Sad", "Sad"],
			# Episode 2's reunion: the open happy face the whole time.
			"beaming": ["Neutral", "TalkHappy", "TalkHappy"],
		},
		"head_offsets": {
			# SidePoint from scripts/Man1.tres (head_offsets).
			"Sad": {"Neutral": Vector2(2, -56), "SidePoint": Vector2(-3, -66)},
			"Neutral": {"Neutral": Vector2(2, -56), "Accept": Vector2(-1, -61), "SidePoint": Vector2(-2, -58), "Joy": Vector2(-1, -54), "Shrug": Vector2(11, -55)},
			"TalkNeutral": {"Neutral": Vector2(2, -56), "Accept": Vector2(-3, -62), "SidePoint": Vector2(-3, -59), "Joy": Vector2(-3, -57), "Shrug": Vector2(9, -57)},
			"Happy": {"Neutral": Vector2(2, -56), "Accept": Vector2(-2, -62), "SidePoint": Vector2(-1, -60), "Joy": Vector2(0, -55), "Shrug": Vector2(11, -56)},
			"TalkHappy": {"Neutral": Vector2(2, -56), "Accept": Vector2(-2, -62), "SidePoint": Vector2(-1, -57), "Joy": Vector2(-1, -53), "Shrug": Vector2(10, -55)},
			"Amused": {"Neutral": Vector2(2, -56), "Accept": Vector2(-2, -62), "SidePoint": Vector2(-2, -60), "Joy": Vector2(-2, -56), "Shrug": Vector2(10, -57)},
		},
	},
	"wom1": {
		"body_dir": "res://art/wom1/body/Virgina_Sprites_Headless_",
		"head_dir": "res://art/wom1/head/Virgina_Sprites_Head_",
		"body_files": {
			"Neutral": "0010_Neutral", "Accept": "0016_Accept", "Point": "0009_Point",
			"Joy": "0011_Joy", "Shrug": "0007_Shrug", "Wave": "0004_Wave",
			"Distressed": "0014_Distressed",
		},
		"head_files": {
			"Neutral": "0005_Neutral", "TalkNeutral": "0001_TalkNeutral", "Happy": "0016_Happy",
			"TalkHappy": "0008_TalkHappy", "Amused": "0000_Amused", "Worried": "0004_Worried",
			"Sick": "0003_Sick",
		},
		"poses": {
			"waiting": ["Neutral", "Neutral", "TalkNeutral"],
			"asking": ["Accept", "Neutral", "TalkNeutral"],
			"pointing": ["Point", "Neutral", "TalkNeutral"],
			"receiving": ["Accept", "Happy", "TalkHappy"],
			"pleased": ["Joy", "Happy", "TalkHappy"],
			"puzzled": ["Shrug", "Amused", "TalkNeutral"],
			"waving": ["Wave", "Happy", "TalkHappy"],
			"joy": ["Joy", "Happy", "TalkHappy"],
			"distressed": ["Distressed", "", ""],  # a complete sprite: no head
			"worried": ["Neutral", "Worried", "TalkNeutral"],
			# Episode 2, handing over the poster: the Sick face while she speaks.
			"pleading": ["Neutral", "Worried", "Sick"],
			# Episode 2's search: worried whenever she isn't talking.
			"worried_puzzled": ["Shrug", "Worried", "TalkNeutral"],
			"worried_asking": ["Accept", "Worried", "TalkNeutral"],
			# Episode 2, after the reunion. Not on the Joy body, which settles
			# back to neutral on its own.
			"amused": ["Neutral", "Amused", "TalkHappy"],
		},
		"head_offsets": {
			# Shrug and Accept from scripts/Wom1.tres.
			"Worried": {"Neutral": Vector2(8, -81), "Shrug": Vector2(-1, -68), "Accept": Vector2(12, -87)},
			"Sick": {"Neutral": Vector2(8, -83)},  # from scripts/Wom1.tres
			"Neutral": {"Neutral": Vector2(8, -81), "Accept": Vector2(12, -87), "Point": Vector2(10, -84), "Joy": Vector2(4, -74), "Shrug": Vector2(0, -67), "Wave": Vector2(9, -76)},
			"TalkNeutral": {"Neutral": Vector2(8, -83), "Accept": Vector2(12, -87), "Point": Vector2(11, -84), "Joy": Vector2(5, -73), "Shrug": Vector2(-1, -68), "Wave": Vector2(9, -76)},
			"Happy": {"Neutral": Vector2(10, -81), "Accept": Vector2(12, -87), "Point": Vector2(11, -84), "Joy": Vector2(6, -71), "Shrug": Vector2(1, -65), "Wave": Vector2(9, -76)},
			"TalkHappy": {"Neutral": Vector2(8, -83), "Accept": Vector2(12, -87), "Point": Vector2(11, -84), "Joy": Vector2(5, -73), "Shrug": Vector2(0, -67), "Wave": Vector2(9, -76)},
			"Amused": {"Neutral": Vector2(9, -81), "Accept": Vector2(12, -87), "Point": Vector2(11, -84), "Joy": Vector2(5, -73), "Shrug": Vector2(0, -67), "Wave": Vector2(9, -76)},
		},
	},
}
const BODY_CENTER := Vector2(128, 128)  # body sprites are 256x256, drawn uncentered

@export_enum("man1", "wom1") var character := "man1"
## Flip the figure left-right (Wom1's reaching and pointing arms face screen
## left; the fruit is on the right). Place the Hand marker to match.
@export var mirrored := false
@export var dissolve_time := 0.15
## A pose on the Joy body ("pleased", "joy") holds at least this long, and
## until any line they're saying has finished; then the character goes back
## to "waiting" (neutral) on their own.
@export var joy_hold_s := 1.0
@export var fade_time := 0.4

@onready var _figure: Node2D = $Figure
@onready var _body: Sprite2D = $Figure/Body
@onready var _head: Sprite2D = $Figure/Head
@onready var _old: Node2D = $FigureOld
@onready var _old_body: Sprite2D = $FigureOld/Body
@onready var _old_head: Sprite2D = $FigureOld/Head
@onready var _hand: Marker2D = $Hand

var pose := ""
## True while turned away from the resting orientation (see set_flipped).
var flipped := false
var _pose_serial := 0
var _talking := false
var _textures := {}
var _data: Dictionary


func _ready() -> void:
	_data = CHARACTERS[character]
	_orient(_figure, mirrored)
	_orient(_old, mirrored)
	$TapArea.input_event.connect(_on_tap_input)
	_old.modulate.a = 0.0
	set_pose("waiting", true)


func hand_position() -> Vector2:
	return _hand.global_position


func has_pose(p: String) -> bool:
	return _data["poses"].has(p)


func set_pose(new_pose: String, instant := false) -> void:
	if new_pose == pose or not has_pose(new_pose):
		return
	if not instant and pose != "" and visible:
		_old_body.texture = _body.texture
		_old_head.texture = _head.texture
		_old_head.position = _head.position
		_old_head.visible = _head.visible
		_orient(_old, _facing_mirrored())
		_old.modulate.a = 1.0
		var t := create_tween()
		t.tween_property(_old, "modulate:a", 0.0, dissolve_time)
	pose = new_pose
	_pose_serial += 1
	var p: Array = _data["poses"][pose]
	_body.texture = _tex(_data["body_dir"] + _data["body_files"][p[0]] + ".png")
	_update_head()
	if p[0] == "Joy":
		_settle_after_joy(_pose_serial)


## After joy_hold_s and once any line has finished, back to neutral, unless
## the pose has changed since.
func _settle_after_joy(serial: int) -> void:
	await get_tree().create_timer(joy_hold_s).timeout
	while _talking and serial == _pose_serial:
		await _talking_stopped
	if serial == _pose_serial:
		set_pose("waiting")


## Turns the figure away from its resting orientation (true) or back (false).
func set_flipped(on: bool, instant := false) -> void:
	if on == flipped:
		return
	if not instant and pose != "" and visible:
		_old_body.texture = _body.texture
		_old_head.texture = _head.texture
		_old_head.position = _head.position
		_old_head.visible = _head.visible
		_orient(_old, _facing_mirrored())
		_old.modulate.a = 1.0
		create_tween().tween_property(_old, "modulate:a", 0.0, dissolve_time)
	flipped = on
	_orient(_figure, _facing_mirrored())
	# The Hand marker (where handed fruit lands) mirrors with the figure.
	_hand.position.x = BODY_CENTER.x * 2.0 - _hand.position.x


func _facing_mirrored() -> bool:
	return mirrored != flipped


## Draws a figure node facing its art's way (false) or left-right flipped (true).
func _orient(f: Node2D, mirror: bool) -> void:
	f.position.x = BODY_CENTER.x * 2.0 if mirror else 0.0
	f.scale.x = -1.0 if mirror else 1.0


func set_talking(on: bool) -> void:
	_talking = on
	_update_head()
	if not on:
		_talking_stopped.emit()


## Fades in from invisible (awaitable).
func appear() -> void:
	modulate.a = 0.0
	visible = true
	var t := create_tween()
	t.tween_property(self, "modulate:a", 1.0, fade_time)
	await t.finished


func _update_head() -> void:
	if pose == "":
		return
	var p: Array = _data["poses"][pose]
	# A pose with no head (a complete sprite, e.g. "distressed").
	_head.visible = p[1] != ""
	if not _head.visible:
		return
	var head: String = p[2] if _talking else p[1]
	_head.texture = _tex(_data["head_dir"] + _data["head_files"][head] + ".png")
	_head.position = BODY_CENTER + _data["head_offsets"][head][p[0]]


func _tex(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load(path)
	return _textures[path]


func _on_tap_input(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tapped.emit()
