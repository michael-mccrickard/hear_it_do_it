class_name HelpLadder
extends RefCounted
## One help ladder: the level (0 to max_level), the response window, and the
## timer that steps the level up when the player stalls.
##
## Every act's ladder works the same way: after a prompt the place arms the
## ladder; any action cancels it; if window_s passes and the player is still
## stuck, the level goes up and the place gives that level's cue (level 1 says
## it again, level 2 points, level 3 pulses), which usually ends by arming the
## ladder again. A wrong answer raises the level directly.
##
## Who owns it decides how long the level lasts:
##   - a place makes its own (HelpLadder.new(6.0)) for help that ends with
##     the scene (the stand, the contest);
##   - a Story keeps one (DeliveryStory.help) for help that carries across
##     scenes: a wrong shop raises it, and the map reads it on return.
## The place's cue and its "still stuck?" test are passed to arm() each time,
## not stored, so a ladder the Story keeps never holds on to a freed scene.

## Emitted by raise(), even at max_level (a Story re-emits it as `changed`).
## Setting `level` directly (resets) emits nothing.
signal raised(level: int)

## Seconds with no action before the level steps up.
var window_s := 8.0
var max_level := 3
var level := 0:
	set(v):
		level = clampi(v, 0, max_level)

## The level before the last raise() (at max_level the two are equal).
var previous_level := 0

var _token := 0


func _init(window := 8.0, max_lvl := 3) -> void:
	window_s = window
	max_level = max_lvl


## Back to level 0, and any pending timer is dropped.
func reset() -> void:
	cancel()
	level = 0


## One step up (a wrong answer, or a timeout). Returns the new level.
func raise() -> int:
	previous_level = level
	level += 1
	raised.emit(level)
	return level


## Drops the pending timer (the player acted).
func cancel() -> void:
	_token += 1


## Starts the window. If it runs out with no cancel() or arm() in between,
## `node` is still in the tree and still_stuck() is true (pass Callable() to
## skip the test), the level goes up and cue(level) is awaited. `node` is
## the place running the act: the timer is its tree's, and it stops counting
## once the node leaves. Awaitable, but places usually don't await it.
func arm(node: Node, still_stuck: Callable, cue: Callable) -> void:
	_token += 1
	if not node.is_inside_tree():
		return  # the place has already closed
	var my := _token
	await node.get_tree().create_timer(window_s).timeout
	if my != _token or not is_instance_valid(node) or not node.is_inside_tree():
		return
	if still_stuck.is_valid() and not still_stuck.call():
		return
	raise()
	await cue.call(level)
