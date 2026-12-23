class_name Sfx
extends RefCounted
## Short sound effects, each on an audio player of its own: they never touch
## the voice player (Episode._player), so they can overlap whoever is talking,
## and each other. Files are in audio/effects_common/.
##
##   Sfx.play(node, Sfx.CHOICE)   plays it and forgets it (the player is a
##                                child of `node` and frees itself when done)

const DIR := "res://audio/effects_common/"
const ACTIVATE := "activate.mp3"
const CHOICE := "choice.mp3"
const WRONG := "wrongChoice.mp3"
const ITEM := "item.wav"
const CONFIRM := "confirm.mp3"
const REMEDIES := "activate_remedies.mp3"
const IDLE_2 := "idle_2.mp3"
const IDLE_3 := "idle_3.mp3"
const BREAK := "bottleBreak.wav"

## Levels in dB: the files are recorded at quite different volumes.
const GAIN_DB := {ACTIVATE: -8.0, CONFIRM: -4.0, ITEM: 4.0, REMEDIES: 6.0, IDLE_2: 14.0, IDLE_3: 18.0, BREAK: -3.0}
## How long until the next sound of a sequence starts (s). The files end in
## silence, so this is shorter than they are.
const CHOICE_S := 0.32
const ITEM_S := 0.4
const REMEDIES_S := 1.0


static func play(node: Node, sound: String) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	if not ResourceLoader.exists(DIR + sound):
		push_warning("Missing sound effect: " + DIR + sound)
		return
	var p := AudioStreamPlayer.new()
	p.stream = load(DIR + sound)
	p.volume_db = GAIN_DB.get(sound, 0.0)
	node.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
