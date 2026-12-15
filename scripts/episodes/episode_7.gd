class_name Episode7Story
extends Story
## Episode 7, "Dance Test": not a lesson, a test scene for trying out the
## head/body poses on several NPCs together. Jorge, Rosa and Lucía dance a
## 15-second routine at 120 BPM (dance_floor.gd). No opening card: picking the
## episode (or 0) goes straight to the dance floor, and the music and dancing
## start at once. It isn't in the story's sequence, so Episode 6's CONTINUE
## doesn't lead here (in_sequence).

const DANCE_SCENE := "res://scenes/dance_floor.tscn"

## Set by the dance floor when it opens; until then the episode is at its start.
var entered := false


func built() -> bool:
	return true


func in_sequence() -> bool:
	return false


func at_start() -> bool:
	return not entered


func opening_scene() -> String:
	return DANCE_SCENE


func start() -> void:
	Episode.go_to(DANCE_SCENE)


func reset() -> void:
	entered = false
	super.reset()


## Nothing on the map: the map is only a way out.
func places() -> Array:
	return []


func debug_jumps() -> Array[Callable]:
	return [debug_dance]


## Key 1: the dance from the top.
func debug_dance() -> void:
	Episode.reset()
	Episode.debug_enter(7)
	Episode.go_to(DANCE_SCENE)


func debug_text() -> String:
	return "dance test"
