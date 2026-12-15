extends Node2D
## Episode 7's dance test (scenes/dance_floor.tscn): Jorge (man1), Rosa (wom1)
## and Lucía (wom2) dance a two-minute routine at 120 BPM, trying out the head
## and body poses on several NPCs at once. Music and dancing start as soon as
## the scene loads and loop (the music from its start each time) until Esc,
## which stops them and brings up RESTART.
##
## Music: audio/music/dance_test.ogg (or .mp3 / .wav). With no file there it
## dances in silence, on the clock. The dance follows the music's playback
## position, so it stays on the beat; if the song's first beat isn't at 0:00,
## set first_beat_s.
##
## The routine is built in _build_routine(), one line per move: _at(beat, who,
## body, head, facing, fx). Beats count from 0 and can be halves (12.5 is the
## "and" after beat 12). who is J, R, L or ALL. body "" changes just the
## face. facing is "R", "L", "in" (toward the middle), "out", or "" (keep).
## fx (several, space-separated): "pop" (appears), "hop", "bighop", "shake",
## "flash", "groove" (starts bouncing on the beat), "still" (stops), "dip"
## (one strong squash: use sparingly), "crouch" / "rise" (ducks and holds,
## for a leap over), "dim" / "lit" (steps out of the light and back),
## "tint:<color>" (a color from TINTS; "tint:white" also stops "cycle"),
## "cycle" (colors running round the wheel), "size:<n>" (grows or shrinks,
## feet on the floor), "vanish" (grows huge and fades out over 4 beats) and
## "return" (shrinks back in from huge, fading in, over 4 beats), "flip" (a
## high hop with a full turn in the air, 2 beats), "spin:<turns>" (turns on
## the spot, 2 beats), "headstand" (turns upside down and stays) and
## "upright" (back on its feet). "crouch" makes a dancer 40% smaller.
## Dancers stand still unless grooving. _slide() moves a dancer to another
## spot; _leap() jumps one across (over another dancer).
##
## ` (backquote) shows the beat counter. Esc stops; the map button (or M) leaves.

@export var bpm := 120.0
## Length of the routine in beats (240 beats = 2 minutes at 120 BPM).
@export var beats := 240
## How big a dancer gets as it vanishes (and comes back from).
@export var vanish_size := 5.0
## The music file, without its extension (.ogg, .mp3 or .wav is looked for).
@export var music_base := "res://audio/music/dance_test"
## Where beat 0 falls in the music file (s).
@export var first_beat_s := 0.0
@export var music_db := 0.0
## The dancers' spots (feet) and the floor line. The inventory bar starts at 620.
@export var spots: Array[float] = [330.0, 640.0, 950.0]
@export var floor_y := 590.0
## Pause between the scene appearing and the music starting (s).
@export var start_delay_s := 0.4

const J := 0
const R := 1
const L := 2
const ALL := -1

## The dancers: [npc, art_dir, spotlight color].
const CAST := [
	["man1", 1, Color(1.0, 0.72, 0.25)],    # Jorge, amber
	["wom1", -1, Color(1.0, 0.35, 0.7)],    # Rosa, magenta
	["wom2", -1, Color(0.3, 0.85, 1.0)],    # Lucía, cyan
]
## Backdrop color by section: [first beat, color].
const SECTIONS := [
	[0.0, Color(0.10, 0.08, 0.22)],
	[12.0, Color(0.16, 0.08, 0.24)],
	[24.0, Color(0.05, 0.17, 0.22)],
	[36.0, Color(0.22, 0.07, 0.18)],
	[48.0, Color(0.24, 0.13, 0.06)],
	[60.0, Color(0.06, 0.08, 0.20)],
	[80.0, Color(0.04, 0.18, 0.14)],
	[96.0, Color(0.18, 0.06, 0.22)],
	[108.0, Color(0.24, 0.13, 0.06)],
	[120.0, Color(0.04, 0.14, 0.18)],
	[132.0, Color(0.10, 0.06, 0.22)],
	[144.0, Color(0.04, 0.03, 0.08)],
	[160.0, Color(0.20, 0.07, 0.20)],
	[180.0, Color(0.05, 0.05, 0.12)],
	[200.0, Color(0.12, 0.04, 0.12)],
	[220.0, Color(0.03, 0.10, 0.14)],
	[236.0, Color(0.10, 0.08, 0.22)],
]
## Colors for "tint:<name>".
const TINTS := {
	"white": Color.WHITE,
	"amber": Color(1.0, 0.78, 0.35),
	"pink": Color(1.0, 0.55, 0.8),
	"cyan": Color(0.5, 0.9, 1.0),
	"lime": Color(0.72, 1.0, 0.45),
	"violet": Color(0.76, 0.6, 1.0),
}

var _dancers: Array[DanceFigure] = []
var _slot_x: Array[float] = []  # where each dancer is (or is going)
var _light: Array[float] = [0.0, 0.0, 0.0]
## How much each dancer is grooving (0 still, 1 bouncing on the beat).
var _groove: Array[float] = [0.0, 0.0, 0.0]
var _base_z: Array[int] = [0, 0, 0]
var _events: Array[Dictionary] = []
var _next := 0
var _beat := -1.0
var _player: AudioStreamPlayer
var _music_name := ""
var _started := false
## Seconds since the pass started, by frame time (the clock with no music).
var _clock := 0.0
var _ending := false
var _loops := 0
var _flash := 0.0
var _flash_color := Color.WHITE
var _hops := {}
var _debug: Label
var _dialog: Dialog


func _ready() -> void:
	var story := Episode.story() as Episode7Story
	if story:
		story.entered = true
	for i in CAST.size():
		var f := DanceFigure.new()
		f.npc = CAST[i][0]
		f.art_dir = CAST[i][1]
		f.home = Vector2(spots[i], floor_y)
		f.phase = i * 0.7
		f.pop = 0.0
		add_child(f)
		_dancers.append(f)
		_slot_x.append(spots[i])
	# Jorge and Lucía cross behind Rosa, Jorge in front of Lucía.
	_dancers[R].z_index = 2
	_dancers[J].z_index = 1
	for d in _dancers.size():
		_base_z[d] = _dancers[d].z_index
	_build_routine()
	_dialog = Dialog.new()
	add_child(_dialog)
	_build_debug()
	_player = AudioStreamPlayer.new()
	_player.stream = _load_music()
	_player.volume_db = music_db
	add_child(_player)
	await get_tree().create_timer(start_delay_s).timeout
	if _player.stream:
		_player.play()
	_clock = 0.0
	_started = true


# --- the routine -------------------------------------------------------------

func _build_routine() -> void:
	# Arrivals (0-11): one at a time, with long holds.
	_at(0, R, "SideNeutral", "Neutral", "R", "pop")
	_at(4, J, "ArmsCrossed", "Neutral", "in", "pop")
	_at(6, R, "", "ProfileSilent")
	_at(8, L, "Wave", "Happy", "out", "pop")
	_at(10, R, "Neutral", "Amused", "L")
	_at(11, L, "SideNeutral", "Neutral", "in")

	# Conversation (12-23): one moves, the others watch.
	_at(12, J, "Point", "Mischief", "in", "groove")
	_at(14, R, "", "Startled")
	_at(16, J, "", "", "", "still")
	_at(16, R, "PointAtSelf", "Worried")
	_at(18, L, "Shrug", "Laughing", "", "hop")
	_at(20, J, "", "Laughing")
	_at(21, R, "", "Mad")
	_at(22, R, "ArmsCrossed", "Angry", "L")

	# Lucía's solo (24-35): the other two stand and watch.
	_at(24, L, "Give", "Happy", "out", "groove")
	_at(26, J, "Neutral", "Amused", "in")
	_at(27, L, "Accept", "Amused")
	_at(29, R, "", "Mischief")
	_at(30, L, "Joy", "Laughing", "", "hop")
	_at(32, L, "SidePoint", "Happy", "in", "still")
	_at(33, J, "", "Startled")

	# Jorge and Rosa (36-47): a mirror dance while Lucía nods off.
	_at(36, J, "Wave", "Happy", "R", "groove")
	_at(37, R, "Wave", "Happy", "L", "groove")
	_at(38, L, "ArmsCrossed", "Tired", "L")
	_slide(39, J, spots[0] + 120.0, 2.0)
	_at(40, J, "Accept", "Amused", "R")
	_at(41, R, "Give", "Amused", "L")
	_at(42, L, "", "Asleep")
	_at(44, J, "Handshake", "Laughing", "R")
	_at(44, R, "Handshake", "Laughing", "L")
	_at(46, J, "", "", "", "still")
	_at(46, R, "", "", "", "still")

	# All three (48-59): Lucía wakes up, and they end together, a beat apart.
	_at(48, L, "", "Startled", "", "shake")
	_at(49, J, "SideNeutral", "ProfileSilent", "R")
	_at(49, R, "SideNeutral", "ProfileSilent", "R")
	_slide(49, J, spots[0], 2.0)
	_at(51, L, "Point", "Mad", "in")
	_at(52, J, "Shrug", "Sad", "R")
	_at(53, R, "Shrug", "Worried", "R")
	_at(54, L, "Joy", "Laughing", "", "hop groove")
	_at(55, J, "Joy", "Laughing", "", "hop groove")
	_at(56, R, "Joy", "Laughing", "", "hop groove")
	_at(58, ALL, "Wave", "Happy", "out", "still")

	# Jorge steps out (60-63): he walks to the edge and stands in the dark.
	_at(60, J, "SideNeutral", "ProfileSilent", "L")
	_slide(60, J, 130.0, 3.0)
	_at(63, J, "ArmsCrossed", "Tired", "R", "dim")

	# Rosa and Lucía (64-79): apart, together, apart.
	_at(64, R, "SideNeutral", "ProfileSilent", "L")
	_at(64, L, "SideNeutral", "ProfileSilent", "R")
	_slide(64, R, 420.0, 4.0)
	_slide(64, L, 1100.0, 4.0)
	_at(68, R, "", "", "R")
	_at(69, L, "", "", "L")
	_slide(70, R, 590.0, 4.0)
	_slide(70, L, 770.0, 4.0)
	_at(74, R, "Handshake", "Laughing", "R")
	_at(74, L, "Handshake", "Laughing", "L", "dip")
	_at(76, R, "Point", "Mischief", "R")
	_at(76, L, "Point", "Mischief", "L")
	_slide(76, R, 330.0, 2.0)
	_slide(76, L, 1000.0, 2.0)
	_at(78, L, "SideNeutral", "ProfileSilent", "L")
	_slide(78, L, 560.0, 2.0)

	# Leapfrog (80-95): over each other, across the stage and back.
	_at(80, L, "ArmsCrossed", "Worried", "R", "crouch")
	_at(80, R, "Joy", "Laughing", "R")
	_leap(80, R, 790.0, 2.0)
	_at(82, R, "ArmsCrossed", "Startled", "R", "crouch")
	_at(82, L, "", "Happy", "", "rise")
	_at(83, L, "Joy", "Laughing", "R")
	_leap(84, L, 1020.0, 2.0)
	_at(84, R, "", "Worried")
	_at(86, L, "SideNeutral", "ProfileSilent", "L")
	_at(86, R, "", "Neutral", "", "rise")
	_at(87, R, "ArmsCrossed", "Worried", "L", "crouch")
	_at(87, L, "Joy", "Laughing", "L")
	_leap(88, L, 560.0, 2.0)
	_at(90, L, "ArmsCrossed", "Startled", "L", "crouch")
	_at(90, R, "", "Happy", "", "rise")
	_at(91, R, "Joy", "Laughing", "L")
	_leap(92, R, 330.0, 2.0)
	_at(94, R, "Wave", "Laughing", "R")
	_at(94, L, "Shrug", "Laughing", "L", "rise")

	# Across (96-103): they walk past each other, face off, laugh. Jorge
	# wakes up.
	_at(96, R, "SideNeutral", "ProfileSilent", "R")
	_at(96, L, "SideNeutral", "ProfileSilent", "L")
	_slide(96, R, 950.0, 4.0)
	_slide(96, L, 330.0, 4.0)
	_at(100, R, "Point", "Mad", "L")
	_at(100, L, "Point", "Mad", "R")
	_at(102, R, "PointAtSelf", "Amused")
	_at(102, L, "PointAtSelf", "Amused")
	_at(103, J, "", "Startled", "", "lit")

	# Home (104-107): everyone back to their spots, Lucía behind Rosa.
	_at(104, J, "SideNeutral", "ProfileSilent", "R")
	_at(104, R, "SideNeutral", "ProfileSilent", "L")
	_at(104, L, "SideNeutral", "ProfileSilent", "R")
	_slide(104, J, spots[0], 3.0)
	_slide(104, R, spots[1], 3.0)
	_slide(104, L, spots[2], 4.0)

	# All three (108-119), ending in the pose the loop starts from.
	_at(108, J, "Wave", "Happy", "out", "groove")
	_at(109, R, "Wave", "Happy", "R", "groove")
	_at(110, L, "Wave", "Happy", "out", "groove")
	_at(112, J, "Joy", "Laughing", "", "hop still")
	_at(113, R, "Joy", "Laughing", "", "hop still")
	_at(114, L, "Joy", "Laughing", "", "hop still")
	_at(116, ALL, "Shrug", "Laughing", "", "dip")
	_at(118, J, "ArmsCrossed", "Neutral", "in")
	_at(118, R, "SideNeutral", "Neutral", "R")
	_at(118, L, "SideNeutral", "Neutral", "in")

	# Colors (120-131): each takes a color in turn, then the colors start to run.
	_at(120, J, "Wave", "Happy", "out", "tint:amber groove")
	_at(122, R, "Wave", "Happy", "R", "tint:pink groove")
	_at(124, L, "Wave", "Happy", "out", "tint:cyan groove")
	_at(126, ALL, "", "", "", "still")
	_at(127, J, "Point", "Mischief", "R")
	_at(128, R, "Joy", "Laughing", "", "cycle hop")
	_at(130, L, "Joy", "Laughing", "", "cycle hop")
	_at(131, J, "", "Amused", "", "cycle")

	# Sizes (132-143): small, big, back again.
	_at(132, J, "ArmsCrossed", "Startled", "in", "size:0.6")
	_at(133, R, "PointAtSelf", "Amused", "R", "size:1.3")
	_at(134, L, "Shrug", "Amused", "in", "size:0.75")
	_at(136, J, "Joy", "Laughing", "", "size:1.3 hop")
	_at(137, R, "", "Worried", "", "size:0.6")
	_at(138, L, "Accept", "Happy", "", "size:1.15")
	_at(140, ALL, "SideNeutral", "Neutral", "", "size:1")
	_at(141, R, "", "ProfileSilent", "L")
	_at(142, J, "", "ProfileSilent", "R")

	# Vanishing (144-163): they grow huge and fade away one by one, and come
	# back the same way.
	_at(144, L, "Joy", "Laughing", "", "vanish")
	_at(146, R, "Neutral", "Startled", "R")
	_at(147, J, "", "Startled")
	_at(148, R, "Wave", "Happy", "", "vanish")
	_at(150, J, "ArmsCrossed", "Worried", "L")
	_at(151, J, "", "Sad", "R")
	_at(152, L, "Wave", "Happy", "out", "return")
	_at(154, J, "Joy", "Laughing", "", "vanish")
	_at(156, R, "Accept", "Amused", "R", "return")
	_at(157, L, "", "Mischief")
	_at(160, J, "Give", "Happy", "in", "return")

	# Keep dancing (164-179), in color, then back to white and the loop's
	# opening pose.
	_at(164, J, "Wave", "Happy", "out", "groove")
	_at(165, R, "Wave", "Happy", "L", "groove")
	_at(166, L, "Wave", "Happy", "out", "groove")
	_at(168, J, "Joy", "Laughing", "", "size:1.2 hop")
	_at(169, R, "Joy", "Laughing", "", "size:1.2 hop")
	_at(170, L, "Joy", "Laughing", "", "size:1.2 hop")
	_at(172, ALL, "Shrug", "Laughing", "", "size:1 tint:white still dip")
	_at(175, J, "ArmsCrossed", "Neutral", "in")
	_at(176, R, "SideNeutral", "Neutral", "R")
	_at(177, L, "SideNeutral", "Neutral", "in")

	# Solos (180-235): the other two step back into the dark.
	_at(180, R, "ArmsCrossed", "Neutral", "in", "dim")
	_at(180, L, "ArmsCrossed", "Neutral", "in", "dim")

	# Jorge (182-199): flips, and dancing on his head.
	_at(182, J, "Wave", "Happy", "out", "tint:amber groove")
	_at(184, J, "Joy", "Laughing", "", "still flip")
	_at(186, J, "Shrug", "Amused", "R")
	_at(187, J, "", "Mischief")
	_at(188, J, "Joy", "Laughing", "", "headstand")
	_at(189, J, "Wave", "Happy")
	_at(190, J, "Shrug", "Startled")
	_at(191, J, "Joy", "Laughing", "", "groove")
	_at(193, J, "PointAtSelf", "Amused")
	_at(194, J, "ArmsCrossed", "Amused", "", "still upright")
	_at(196, J, "Joy", "Laughing", "L", "flip")
	_at(198, J, "Wave", "Happy", "out")
	_at(199, J, "", "", "", "tint:white dim")

	# Rosa (200-219): spins, then bouncing smaller and smaller.
	_at(200, R, "Wave", "Happy", "R", "lit tint:pink")
	_at(202, R, "Joy", "Laughing", "", "spin:1")
	_at(204, R, "Accept", "Amused", "R")
	_at(205, R, "Give", "Mischief", "L", "spin:-1")
	_at(207, R, "", "Happy")
	var shrink := [0.85, 0.7, 0.55, 0.42, 0.32, 0.25]
	for i in shrink.size():
		_at(208 + i, R, "Joy" if i % 2 == 0 else "Shrug", "Laughing" if i % 2 == 0 else "Startled",
			"", "hop dip size:%s" % shrink[i])
	_at(214, R, "ArmsCrossed", "Worried")
	_at(215, R, "", "Startled", "", "size:1 shake")
	_at(216, R, "Wave", "Happy", "R")
	_at(218, R, "", "", "", "tint:white dim")

	# Lucía (220-235): a double spin, a headstand, bouncing bigger, a flip.
	_at(220, L, "Point", "Mischief", "out", "lit tint:cyan")
	_at(222, L, "Joy", "Laughing", "", "spin:2")
	_at(224, L, "Shrug", "Amused", "", "headstand")
	_at(225, L, "Wave", "Happy")
	_at(226, L, "Joy", "Laughing")
	_at(227, L, "Shrug", "Startled")
	_at(228, L, "ArmsCrossed", "Amused", "in", "upright")
	var grow := [1.1, 1.2, 1.3, 1.4]
	for i in grow.size():
		_at(229 + i, L, "Joy" if i % 2 == 0 else "Shrug", "Laughing",
			"", "hop dip size:%s" % grow[i])
	_at(233, L, "Joy", "Laughing", "", "size:1 flip")
	_at(235, L, "Wave", "Happy", "out", "tint:white")

	# Back together (236-239), in the loop's opening pose.
	_at(236, J, "ArmsCrossed", "Happy", "in", "lit")
	_at(236, R, "SideNeutral", "Happy", "R", "lit")
	_at(237, J, "", "Neutral")
	_at(238, R, "", "Neutral")
	_at(238, L, "SideNeutral", "Neutral", "in")
	_events.sort_custom(func(a, b): return a.t < b.t or (a.t == b.t and a.n < b.n))


## One move: at `beat`, `who` (J, R, L or ALL) takes `body` (or keeps it, "")
## with `head` (or keeps it, ""), facing "R" / "L" / "in" / "out" / "", plus fx.
func _at(beat: float, who: int, body: String, head := "", facing := "", fx := "") -> void:
	_events.append({"t": beat, "n": _events.size(), "who": who, "body": body,
		"head": head, "facing": facing, "fx": fx})


## Jumps `who` across to x over `beats_long` beats, `height` px at the top
## of the arc, in front of everyone (over a crouching dancer).
func _leap(beat: float, who: int, x: float, beats_long: float, height := 238.0) -> void:
	_events.append({"t": beat, "n": _events.size(), "who": who, "leap": x,
		"dur": beats_long, "height": height})


## Moves `who` to x over `beats_long` beats, starting at `beat`.
func _slide(beat: float, who: int, x: float, beats_long: float) -> void:
	_events.append({"t": beat, "n": _events.size(), "who": who, "slide": x,
		"dur": beats_long})


func _apply(e: Dictionary) -> void:
	var who: int = e.who
	var targets: Array = range(_dancers.size()) if who == ALL else [who]
	for d in targets:
		if e.has("leap"):
			_do_leap(d, e.leap, e.dur * 60.0 / bpm, e.height)
			continue
		if e.has("slide"):
			_slot_x[d] = e.slide
			var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			t.tween_property(_dancers[d], "home:x", e.slide, e.dur * 60.0 / bpm)
			continue
		var f := _dancers[d]
		if e.body == "":
			f.set_head(e.head)
		else:
			f.show_pose(e.body, e.head, _facing(d, e.facing))
		for fx in String(e.fx).split(" ", false):
			_fx(d, fx)


func _facing(d: int, word: String) -> int:
	var toward_middle := signf(640.0 - _slot_x[d])
	match word:
		"R":
			return 1
		"L":
			return -1
		"in":
			return int(toward_middle)  # 0 (keep) in the middle
		"out":
			return -int(toward_middle)
	return 0


func _fx(d: int, fx: String) -> void:
	var f := _dancers[d]
	var beat_s := 60.0 / bpm
	if fx.begins_with("tint:"):
		var c: Color = TINTS.get(fx.substr(5), Color.WHITE)
		create_tween().tween_property(f, "tint", c, beat_s * 0.5)
		if c == Color.WHITE:
			create_tween().tween_property(f, "hue_cycle", 0.0, beat_s * 0.5)
		return
	if fx.begins_with("spin:"):
		var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		t.tween_property(f, "spin", f.spin + TAU * float(fx.substr(5)), beat_s * 2.0)
		t.tween_callback(func(): f.spin = fposmod(f.spin, TAU))
		return
	if fx.begins_with("size:"):
		f.size_pivot = 0.0
		var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(f, "size", float(fx.substr(5)), beat_s * 0.6)
		return
	match fx:
		"pop" when f.pop >= 1.0:
			pass  # already on (later passes)
		"pop":
			var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			t.tween_property(f, "pop", 1.0, beat_s * 0.5)
			_light_up(d)
		"hop":
			_hop(d, 28.0, beat_s * 0.5)
		"bighop":
			_hop(d, 60.0, beat_s * 0.9)
		"dip":
			f.dip_beat = _beat
		"crouch":
			f.size_pivot = 0.0
			create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
				.tween_property(f, "size", 0.6, beat_s * 0.5)
		"rise":
			f.size_pivot = 0.0
			create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
				.tween_property(f, "size", 1.0, beat_s * 0.5)
		"flip":
			_hop(d, 115.0, beat_s * 2.0)
			var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			t.tween_property(f, "spin", f.spin - TAU * f.facing, beat_s * 2.0)
			t.tween_callback(func(): f.spin = fposmod(f.spin, TAU))
		"headstand":
			create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT) \
				.tween_property(f, "spin", PI, beat_s)
		"upright":
			create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT) \
				.tween_property(f, "spin", 0.0, beat_s)
		"dim":
			var t := create_tween().set_parallel()
			t.tween_method(func(v: float): _light[d] = v, _light[d], 0.15, beat_s)
			t.tween_property(f, "modulate", Color(0.45, 0.45, 0.55), beat_s)
		"lit":
			var t := create_tween().set_parallel()
			t.tween_method(func(v: float): _light[d] = v, _light[d], 1.0, beat_s * 0.5)
			t.tween_property(f, "modulate", Color.WHITE, beat_s * 0.5)
		"cycle":
			create_tween().tween_property(f, "hue_cycle", 1.0, beat_s)
		"vanish":
			f.size_pivot = 1.0
			f.z_index = 6
			var t := create_tween().set_parallel()
			t.tween_property(f, "size", vanish_size, beat_s * 4.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			t.tween_property(f, "fade", 0.0, beat_s * 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		"return":
			f.size_pivot = 1.0
			f.size = vanish_size
			f.fade = 0.0
			f.z_index = 6
			var t := create_tween().set_parallel()
			t.tween_property(f, "size", 1.0, beat_s * 4.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			t.tween_property(f, "fade", 1.0, beat_s * 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			t.chain().tween_callback(func():
				f.size_pivot = 0.0
				f.z_index = _base_z[d])
		"groove":
			_set_groove(d, 1.0)
		"still":
			_set_groove(d, 0.0)
		"shake":
			f.shake = 10.0
			_flash = 0.5
			_flash_color = Color(1, 0.2, 0.15)
		"flash":
			_flash = 0.8
			_flash_color = Color.WHITE


func _do_leap(d: int, x: float, dur: float, height: float) -> void:
	var f := _dancers[d]
	_slot_x[d] = x
	if _hops.has(d) and _hops[d].is_valid():
		_hops[d].kill()
	f.z_index = 5
	var across := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	across.tween_property(f, "home:x", x, dur)
	var arc := create_tween()
	arc.tween_property(f, "lift", height, dur / 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	arc.tween_property(f, "lift", 0.0, dur / 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	arc.tween_callback(func(): f.z_index = _base_z[d])
	_hops[d] = arc


func _set_groove(d: int, to: float) -> void:
	var t := create_tween()
	t.tween_method(func(v: float): _groove[d] = v, _groove[d], to, 0.3)


func _light_up(d: int) -> void:
	var t := create_tween()
	t.tween_method(func(v: float): _light[d] = v, 0.0, 1.0, 0.25)


func _hop(d: int, height: float, dur: float) -> void:
	if _hops.has(d) and _hops[d].is_valid():
		_hops[d].kill()
	var f := _dancers[d]
	var t := create_tween()
	t.tween_property(f, "lift", height, dur / 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(f, "lift", 0.0, dur / 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_hops[d] = t


# --- the clock -----------------------------------------------------------------

## Song time (s): the music's playback position, corrected for the audio
## mix; frame time with no music (or once a shorter song has ended).
func _song_time() -> float:
	if not _started:
		return -1.0
	if _player.playing:
		return _player.get_playback_position() + AudioServer.get_time_since_last_mix() \
			- AudioServer.get_output_latency()
	return _clock


func _process(delta: float) -> void:
	if _started:
		_clock += delta
	var t := _song_time()
	if _started:
		_beat = (t - first_beat_s) * bpm / 60.0
	while _next < _events.size() and _events[_next].t <= _beat:
		_apply(_events[_next])
		_next += 1
	var groove_beat := maxf(_beat, 0.0)
	var still := _beat >= beats  # the last pose holds still
	for d in _dancers.size():
		_dancers[d].groove(groove_beat, 0.0 if still else _groove[d])
	_flash = maxf(0.0, _flash - delta * 2.5)
	if _debug.visible:
		_debug.text = "loop %d   beat %.2f   bar %d   t %.2f s   %s" % [_loops + 1, _beat, int(floorf(maxf(_beat, 0) / 4.0)) + 1, t, _music_name]
	queue_redraw()
	if _beat >= beats and not _ending:
		_loop()


## Back to beat 0: the music from its start. The dancers stay on (their
## "pop" only sets their pose from the second pass on).
func _loop() -> void:
	_loops += 1
	_next = 0
	for d in _dancers.size():
		_dancers[d].home.x = spots[d]
		_slot_x[d] = spots[d]
		_groove[d] = 0.0
		_dancers[d].crouch = 0.0
		_dancers[d].modulate = Color.WHITE
		_dancers[d].tint = Color.WHITE
		_dancers[d].hue_cycle = 0.0
		_dancers[d].size = 1.0
		_dancers[d].size_pivot = 0.0
		_dancers[d].fade = 1.0
		_dancers[d].spin = 0.0
		_dancers[d].z_index = _base_z[d]
		if _dancers[d].pop >= 1.0:
			_light[d] = 1.0
	if _player.stream:
		_player.play(0.0)
	_clock = 0.0
	_beat = -1.0


## Esc: the music and dancing stop where they are, then RESTART.
func _finish() -> void:
	if _ending:
		return
	_ending = true
	_started = false
	_beat = beats  # holds still
	var t := create_tween()
	t.tween_property(_player, "volume_db", -40.0, 0.6)
	await t.finished
	_player.stop()
	await Episode.end_episode(_dialog)


# --- music -----------------------------------------------------------------------

func _load_music() -> AudioStream:
	for ext in [".ogg", ".mp3", ".wav"]:
		var path: String = music_base + ext
		if ResourceLoader.exists(path):
			var s: AudioStream = load(path)
			if s and "loop" in s:
				s.loop = false
			_music_name = path.get_file()
			return s
	push_warning("Dance test: no %s.ogg / .mp3 / .wav, dancing without music" % music_base)
	_music_name = "no music file"
	return null


# --- drawing ----------------------------------------------------------------------

func _section_color(beat: float) -> Color:
	var c: Color = SECTIONS[0][1]
	for s in SECTIONS:
		if beat >= s[0]:
			c = s[1]
	return c


func _draw() -> void:
	var b := maxf(_beat, 0.0)
	var pulse := exp(-(b - floorf(b)) * 6.0) if _beat >= 0 and _beat < beats else 0.0
	var bg := _section_color(b)
	# Wall, darker at the top.
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(1280, 0), Vector2(1280, 470), Vector2(0, 470)]),
		PackedColorArray([bg.darkened(0.6), bg.darkened(0.6), bg, bg]))
	# Floor.
	var fl := bg.lightened(0.12)
	draw_polygon(PackedVector2Array([Vector2(0, 470), Vector2(1280, 470), Vector2(1280, 720), Vector2(0, 720)]),
		PackedColorArray([fl.darkened(0.3), fl.darkened(0.3), fl, fl]))
	draw_line(Vector2(0, 470), Vector2(1280, 470), bg.lightened(0.3), 3.0)
	# Spotlights: a cone from above and a pool on the floor, brighter on the beat.
	for i in _dancers.size():
		if _light[i] <= 0.0:
			continue
		var c: Color = CAST[i][2]
		var x := _dancers[i].home.x
		var p := pulse * _groove[i]  # only the grooving dancers' lights pulse
		var a := _light[i] * (0.12 + 0.14 * p)
		var cone := PackedVector2Array([Vector2(x - 30, -10), Vector2(x + 30, -10),
			Vector2(x + 150, floor_y), Vector2(x - 150, floor_y)])
		draw_colored_polygon(cone, Color(c, a))
		_ellipse(Vector2(x, floor_y), Vector2(150, 30), Color(c, _light[i] * (0.28 + 0.25 * p)))
	# Shadows, smaller as a dancer leaves the floor.
	for f in _dancers:
		if f.pop <= 0.01:
			continue
		var k := clampf(1.0 - f.lift / 160.0, 0.4, 1.0) * f.pop * minf(f.size, 1.5)
		_ellipse(Vector2(f.home.x, floor_y + 4), Vector2(70 * k, 12 * k), Color(0, 0, 0, 0.35 * f.fade * f.fade))
	# Four beat lamps along the top: which beat of the bar it is.
	var in_bar := int(floorf(b)) % 4 if _beat >= 0 and _beat < beats else -1
	for i in 4:
		var on := i == in_bar
		draw_circle(Vector2(580 + i * 40, 30), 9.0, Color(1, 0.9, 0.5, 0.25 + 0.75 * pulse) if on else Color(1, 1, 1, 0.12))
	if _flash > 0.0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(_flash_color, _flash * 0.45))


func _ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		pts.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	draw_colored_polygon(pts, color)


# --- debug -----------------------------------------------------------------------

func _build_debug() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 7
	add_child(layer)
	_debug = Label.new()
	_debug.position = Vector2(860, 12)
	_debug.add_theme_font_size_override("font_size", 18)
	_debug.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	_debug.visible = false
	layer.add_child(_debug)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_QUOTELEFT or event.keycode == KEY_F1:
		_debug.visible = not _debug.visible
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE:
		_finish()
		get_viewport().set_input_as_handled()
