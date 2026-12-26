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
## Reference only, not used by the game: the debug jump keys (handled in
## Episode._unhandled_input), noted here so they're easy to look up in the
## Inspector. Keep in step with that function if the keys change.
@export_multiline var debug_commands := ""
## The help ladder that carries across scenes: the map's, and Episode 4's
## order desk and payment. A wrong shop raises it (raise_help); the map
## reads it on return. Each raise emits `changed`. Places whose help ends
## with the scene (the stand, the contest) keep their own HelpLadder.
var help := _make_help()


func _make_help() -> HelpLadder:
	var h := HelpLadder.new(8.0)
	h.raised.connect(func(_level: int): changed.emit())
	return h


## False while the episode is only its opening card (no START button).
func built() -> bool:
	return false

## The opening card's text is UiText "ep<n>_intro_title" / "ep<n>_intro_body".
## A note shown on the card under its body, in L2 (Episode 3's note from
## Jorge): its UiText id, or "" for none.
func intro_note() -> String:
	return ""

## The note read aloud when the card opens: [clip id, speaker], or [] for
## none. Its voice only (no caption); tap the note to hear it again.
func intro_note_line() -> Array:
	return []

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

## A scene to open instead of the map and its opening card when the episode
## is at its start ("" = the map, with the card). Episode 8's dance test.
func opening_scene() -> String:
	return ""


## False for a test scene that isn't part of the story (Episode 8): the
## previous episode's CONTINUE skips it.
func in_sequence() -> bool:
	return true


## START on the opening card.
func start() -> void:
	pass

## The buildings on the town map in this episode (place ids).
func places() -> Array:
	return MAP_PLACES

## Every place on the map from the start, in every episode. An episode that
## adds a new place (Episode 5's café) returns MAP_PLACES plus it from
## places() once it exists.
const MAP_PLACES := ["produce", "post_office", "bakery", "beverage", "park", "clothing"]

## The title of the scene that opens on arriving at a place now, in L1, for
## the pause menu's review list: Episode.checkpoint() asks it, and the scene
## can then be played again from there. `place_id` is the shop's shop_id, or
## "produce" for the stand. "" = no checkpoint (an episode without rewind).
## The player can read it mid-scene, so it must not give away what they're
## listening for (say "packing", not which shop the crate is for).
func scene_title(_place_id: String) -> String:
	return ""

## A title from UiText in L1, with the place's name.
func _title(id: String, place_id := "") -> String:
	return UiText.scene(id, Episode.l1(), place_id)

## The names of the vars that change as the episode is played, for rewinding.
## Not the ones drawn once at reset (the orders): those stay as they are.
func state_vars() -> Array:
	return []

## A copy of the episode's state, and putting one back (Episode.rewind).
func save_state() -> Dictionary:
	var out := {"help": help.level, "rng": rng.state, "vars": {}}
	for v in state_vars():
		var value: Variant = get(v)
		out["vars"][v] = value.duplicate(true) if value is Array or value is Dictionary else value
	return out

func load_state(s: Dictionary) -> void:
	for v in s["vars"]:
		var value: Variant = s["vars"][v]
		set(v, value.duplicate(true) if value is Array or value is Dictionary else value)
	help.level = s["help"]
	rng.state = s["rng"]
	settle_hud()
	changed.emit()

## Puts the episode's own HUD pieces where they belong, at once, if a rewind
## (or leaving the place) caught one on its way.
func settle_hud() -> void:
	pass

## The episode's own act at a place, as a component: a node the place adds
## as its child in place of running its default. `place_id` is the shop's
## shop_id, or "produce" for the stand; `place` is the shop (shop.gd) or the
## stand's director (director.gd), for the component to work with. null =
## the place runs as usual. New acts are always components, never sections
## in shop.gd or director.gd (Episode 4's are the model).
func place_component(_place_id: String, _place: Node) -> Node:
	return null

## The episode's debug jumps: the number keys, 1 first (Episode handles the
## keys; 0 always restarts). Each jump enters this episode itself
## (Episode.debug_enter). Keep the scene's debug_commands note in step.
func debug_jumps() -> Array[Callable]:
	return []

## The episode's state for the map's debug line (after "episode n · seed s · ").
func debug_text() -> String:
	return "card only"

## Where the episode's HUD goes on the current screen: each place sets it on
## _ready ("top_right" at the stand, "left" in a shop, "inventory" on the map,
## "park" in the park).
func set_hud_mode(_mode: String) -> void:
	pass

## One step up the help ladder (a wrong shop, a wrong answer).
func raise_help() -> void:
	help.raise()

## The town map's help ladder (see town.gd): whether it's running, the
## building it points at, and the [line, speaker] it replays.
func help_active() -> bool:
	return false

func help_target() -> String:
	return ""

func help_line() -> Array:
	return []
