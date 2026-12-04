class_name Layers
## Draw layers for the places (shops, the stand), back to front. Each value
## is a z_index, set on a place's top-level nodes (children inherit it):
##
##   BACKDROP  the interior art (Background)
##   WALL      wall fixtures: Jorge's order board
##   VENDOR    where the shopkeepers stand (Jorge, Rosa, the shop owners)
##   COUNTER   the counter and rack art (the Front sprites)
##   FRONT     in front of the counters: the dogs, Rosa at the party
##   ITEMS     item sprites: shelf items, crates, gifts, Canela's mess
##
## Above the place comes the inventory bar (CanvasLayer 4, episode.gd).
## Anything moving into or out of the inventory bar flies on Episode's
## flight layer (FLIGHT_CANVAS), above the bar and the HUDs:
## Episode.lift_to_top() / Episode.set_down().
##
## Most things stay in one layer. To move one (an NPC stepping in front of
## the counter): node.z_index = Layers.FRONT.

const BACKDROP := 0
const WALL := 1
const VENDOR := 2
const COUNTER := 3
const FRONT := 4
const ITEMS := 5

const FLIGHT_CANVAS := 9
