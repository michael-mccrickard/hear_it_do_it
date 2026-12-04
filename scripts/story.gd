class_name Story
extends Node
## Base for one episode's content and state (episodes/episode_<n>.gd, each an
## autoload: Ep1, Ep2, ...). The Episode autoload asks the current episode's
## Story for its opening card, whether it's playable, and what START does;
## the dashboard asks every Story for its lines; the places (stand, shops,
## map) ask it what to do. Episodes share no game state: Episode.reset()
## resets every Story. Episodes built on the stand's packing and delivering
## rounds extend DeliveryStory.

## Emitted whenever the episode's state changes (HUDs listen to it).
signal changed

## Fixes this episode's random draws when not 0, so a play can be repeated
## (set it on the episode's autoload scene). With 0 every reset draws anew.
## The seed is printed at each reset, shown on the debug line and written
## to the playtest log.
@export var rng_seed := 0
## The episode's random numbers: use it (shuffled(), pick()) for every draw,
## never the global randi() / Array.shuffle(), so a seed replays a play.
var rng := RandomNumberGenerator.new()


## False while the episode is only its opening card (no START button).
func built() -> bool:
	return false

## The opening card's text is UiText "ep<n>_intro_title" / "ep<n>_intro_body".
## A note shown on the card under its body, in L2 (Episode 3's note from
## Jorge): its UiText id, or "" for none.
func intro_note() -> String:
	return ""

## Which speaker says which line: {speaker: [clip ids]} (ids from Phrases).
func speaker_lines() -> Dictionary:
	return {}

## True at the very start of the episode, when the opening card shows.
func at_start() -> bool:
	return true

## Back to the episode's starting state.
func reset() -> void:
	reseed()
	changed.emit()


## New random draws: rng_seed if set, otherwise a fresh seed. Called at the
## start of reset().
func reseed() -> void:
	if rng_seed != 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	# By name, not Episode.story(): at startup the later episodes' autoloads
	# aren't in the tree yet.
	if Episode.EPISODES.get(Episode.episode_num, {}).get("story", "") == String(name):
		print("%s seed: %d" % [name, rng.seed])


## A copy of `a` in a random order (from rng).
func shuffled(a: Array) -> Array:
	var out := a.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


## One element of `a` at random (from rng).
func pick(a: Array):
	return a[rng.randi_range(0, a.size() - 1)]

## START on the opening card.
func start() -> void:
	pass

## The buildings on the town map in this episode (place ids).
func places() -> Array:
	return ["produce", "bakery", "clothing", "beverage"]

## Where the episode's HUD goes on the current screen: each place sets it on
## _ready ("top_right" at the stand, "left" in a shop, "inventory" on the map,
## "park" in the park).
func set_hud_mode(_mode: String) -> void:
	pass

## The town map's help ladder (see town.gd): whether it's running, the
## building it points at, and the [line, speaker] it replays.
func help_active() -> bool:
	return false

func help_target() -> String:
	return ""

func help_line() -> Array:
	return []
