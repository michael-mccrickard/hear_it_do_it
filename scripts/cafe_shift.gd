class_name CafeShift
extends Node2D
## Episode 6's act in the café (Episode6Story.place_component makes it;
## cafe.gd adds it). It runs the day's three phases one after another, each
## its own node, from wherever the story is (leaving the café and coming
## back picks up at the call, kitchen order or pickup that was waiting):
##   CafePhone     the phone orders, at the counter (drawn over the room)
##   CafeKitchen   the kitchen shift (drawn over the room)
##   CafeService   the pickups, in the dining room (parked with the phone orders)
##   CafeTables    the dining room after the kitchen (Episode6Story.DINING;
##                 CafeDining is its older, parked version)
## Then RESTART / CONTINUE.

var place: Node2D
var e6: Episode6Story
var _dialog: Dialog


func _ready() -> void:
	e6 = Episode.story() as Episode6Story
	_dialog = Dialog.new()
	add_child(_dialog)
	checkpoint()
	await get_tree().create_timer(0.3, false).timeout
	_run()


## A scene of the story starts here (the kitchen's orders and the dining room's
## parts call it too).
func checkpoint() -> void:
	Episode.checkpoint("cafe", place.scene_file_path)


func _dining_act() -> CafeDining:
	return CafeDining.new() if Episode6Story.DINING_ORDERS else CafeTables.new()


func _run() -> void:
	while is_inside_tree():
		checkpoint()
		var ok := true
		match e6.phase:
			"arrive", "calls", "to_kitchen":
				var phone := CafePhone.new()
				add_child(phone)
				ok = await phone.run()
				if is_instance_valid(phone):
					phone.queue_free()
			"kitchen", "to_service":
				var kitchen := CafeKitchen.new()
				add_child(kitchen)
				ok = await kitchen.run()
				if is_instance_valid(kitchen):
					kitchen.queue_free()
			"service", "finale":
				var service := CafeService.new()
				service.place = place
				add_child(service)
				ok = await service.run()
				if ok:
					await Episode.end_episode(_dialog)
				return
			"dining":
				var dining := _dining_act()
				dining.place = place
				add_child(dining)
				ok = await dining.run()
				if ok:
					await Episode.end_episode(_dialog)
				return
			"done":
				if Episode6Story.DINING:  # the room stays up behind the buttons
					var room_only := _dining_act()
					room_only.place = place
					add_child(room_only)
				await Episode.end_episode(_dialog)
				return
			_:
				return
		if not ok or not is_inside_tree():
			return
