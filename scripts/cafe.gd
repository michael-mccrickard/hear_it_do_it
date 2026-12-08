extends Node2D
## The café (scenes/cafe.tscn): Julia and Gabriel's new place, on the town
## map from Episode 5 on (Story.places()). Its dining room is drawn in code
## (CafeRoom); the episode's act runs as a component (Story.place_component),
## Episode 5's being CafeSetup. In an episode with nothing here it's an empty
## room.
##
var room: CafeRoom


func _ready() -> void:
	Episode.fit_place(self)
	room = CafeRoom.new()
	room.z_index = Layers.BACKDROP
	add_child(room)
	move_child(room, 0)
	Episode.story().set_hud_mode("left")
	var act := Episode.story().place_component("cafe", self)
	if act:
		add_child(act)
		return
	Episode.unused_place()

