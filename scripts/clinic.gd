class_name ClinicPlace
extends Node2D
## The clinic (scenes/clinic.tscn): Juan's new clinic, on the town map from
## Episode 7 on (Story.places()), in the left cell of the middle row. The
## room is drawn in code (ClinicRoom); the episode's act runs as a component
## (Story.place_component), Episode 7's being ClinicDay. In an episode with
## nothing here it's an empty room.

const SCENE := "res://scenes/clinic.tscn"

var room: ClinicRoom


func _ready() -> void:
	Episode.fit_place(self)
	room = ClinicRoom.new()
	room.z_index = Layers.BACKDROP
	add_child(room)
	move_child(room, 0)
	Episode.story().set_hud_mode("left")
	var act := Episode.story().place_component("clinic", self)
	if act:
		add_child(act)
		return
	ClinicRoom.add_chairs(room)
	Episode.unused_place()
