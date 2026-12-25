extends Node2D
## Runs the produce store for the current episode (Episode.story(), a
## DeliveryStory), following its phase.
##
## Each visit while packing handles one crate (story.crate_idx). The first
## time you meet the runner they introduce themselves (Jorge in round 1,
## Rosa in round 2). The board shows "Welcome to Jorge's!", then the order;
## the crate slides onto the left counter; the runner names its shop (J2-J4)
## and asks for its fruit (J5-J7; a pair as one request, J16-J18). A wrong pick or a
## timeout raises the help level and replays the request (level 2 points,
## level 3 pulses the fruit); a right pick goes to the runner's hand, then
## into the crate. Packed: "Lleva esto a ..." and the crate pulses once.
## Clicking it moves it to the bottom of the screen (it's carried now) and
## the map button starts pulsing. After the deliveries, the episode's own
## act: Episode 1's shopping check and party, Episode 2's search (Canela's
## section below).

enum State { STARTING, SPEAKING, WAITING, REACTING, PICKUP, DONE }

@export var response_window_s := 6.0
@export var reaction_delay_s := 0.4
@export var line_gap_s := 1.0
@export var max_help_level := 3
@export var point_delay_s := 0.3
@export var allow_early_click := true
@export var hover_highlight := false
@export var replay_escalates := false
@export var start_delay_s := 1.0
## Pause between the runner's thanks and tossing the fruit into the crate.
@export var crate_pause_s := 0.35
## After "Lleva esto a ...": the pause before the crate moves into the inventory spot.
@export var auto_carry_delay_s := 0.3
## Where Rosa stands beside Jorge, behind the right rack (Episode 2 while
## orders are being packed; round 2 she takes Jorge's spot instead).
@export var rosa_beside_position := Vector2(760, 150)
## Where she stands in front of the counter (Layers.FRONT): the party, and
## Episode 2 after the orders (the search, the end).
@export var rosa_front_position := Vector2(760, 210)
## Shopping act: where checked presents stand on the left counter (bottom
## center of each) and how tall they're drawn.
@export var gift_positions := {
	"bakery": Vector2(120, 462), "clothing": Vector2(250, 462), "beverage": Vector2(380, 462),
}
@export var gift_heights := {"bakery": 80.0, "clothing": 240.0, "beverage": 173.0}

signal _attempt_resolved(result: String)

## The episode being played. Episode-specific parts use e1 / e2 (null in
## the other episode).
## The episode being played, as a DeliveryStory for the stand's rounds
## (null in an episode that isn't one, like Episode 4, whose component
## closes the stand).
@onready var story := Episode.story() as DeliveryStory
@onready var e1 := story as Episode1Story
@onready var e2 := story as Episode2Story
@onready var e3 := story as Episode3Story

@onready var _jorge = %Vendor  # npc_figure.gd (George)
@onready var _rosa = %Rosa    # rosa.gd (npc_figure.gd with Wom1 art)
var vendor  # whoever is running the stand right now
@onready var stage = %Stage  # stage.gd
@onready var logger = %Logger  # logger.gd
@onready var debug_label: Label = %DebugLabel
@onready var order_sign = %OrderSign  # order_sign.gd

var state := State.STARTING
var pass_num := 1
var line_id := ""
var target_kind := ""  # the fruit the current line asks for
## Picked fruit still on its way to the crate (the first of a pair, or
## Episode 3's picks): the crate isn't finished until they've landed.
var _in_flight := 0
## The packing ladder (window and max set from the exports in _ready).
var _pack_help := HelpLadder.new()
## Its level (logged on every row).
var help_level: int:
	get: return _pack_help.level
	set(v): _pack_help.level = v

var _token := 0            # bumps to cancel pending timeouts and point gestures
var _audio_end_ms := -1    # ticks when the current line's audio finished; -1 while playing
var _last_ok := ""
var _remaining := 1        # fruit still to come for the current request


## Nobody at the stand, just the welcome sign (an episode whose story
## happens elsewhere, as Episode 4's does).
func close_stand() -> void:
	_jorge.visible = false
	_rosa.visible = false
	order_sign.show_welcome()


func _ready() -> void:
	_pack_help.window_s = response_window_s
	_pack_help.max_level = max_help_level
	_self_help.window_s = response_window_s
	_self_help.max_level = max_help_level
	Episode.checkpoint("produce", get_parent().scene_file_path)
	Episode.fit_place(get_parent())
	Episode.captions.logged.connect(_log_caption)
	Episode.hover.logged.connect(_log_caption)
	Episode.story().set_hud_mode("top_right")
	get_viewport().physics_object_picking = true
	get_viewport().physics_object_picking_sort = true
	get_viewport().physics_object_picking_first_only = true
	stage.hover_highlight = hover_highlight
	stage.fruit_picked.connect(_on_picked)
	_jorge.tapped.connect(_on_vendor_tapped.bind("jorge"))
	_rosa.tapped.connect(_on_vendor_tapped.bind("rosa"))
	vendor = _jorge
	_rosa.visible = false  # until she's needed (round 2, the party; Episode 2's cast below)
	var act := Episode.story().place_component("produce", self)
	if act:
		# The episode's own act runs the stand (Story.place_component).
		add_child(act)
		return
	if story.runner() == "rosa" and (story.is_packing() or story.is_delivering()):
		# Round 2: Jorge is out and Rosa runs the stand.
		_jorge.visible = false
		_rosa.position = _jorge.position
		_rosa.visible = true
		vendor = _rosa
	if e2:
		_setup_canela_cast()
	if e3:
		# Episode 3's stand is self-service: nobody's here.
		_jorge.visible = false
		_rosa.visible = false
	order_sign.show_welcome()
	if e3:
		_run_e3_stand()
		return
	if story.is_delivering():
		_run_carrying_at_stand()
		return
	if story.is_shopping():
		_run_shopping_stand()
		return
	if story.is_searching():
		_run_search_stand()
		return
	if story.is_done():
		if e1:
			_show_party_end()
		else:
			_show_canela_end()
		return
	logger.open(Episode.language)
	_log_seed()
	stage.setup_counter(story.counter_items)
	if story.crate_packed:
		# Left behind last time: it's on the counter from the moment you walk in.
		stage.make_packed_crate(story.current_crate()["fruit"])
		order_sign.show_order(story.order_number(story.round_idx, story.crate_idx), story.delivery_target(), story.total_orders())
	_update_debug()
	await get_tree().create_timer(start_delay_s, false).timeout
	_run_packing()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_QUOTELEFT, KEY_F1:
				debug_label.visible = not debug_label.visible
			KEY_R:
				get_tree().reload_current_scene()
			KEY_ESCAPE:
				get_tree().quit()


# --- packing ----------------------------------------------------------------

## One request: speak, wait, react, with the help ladder, until `count`
## fruit of the right kind are handed over ("Dame dos plátanos." asks for
## two at once). Between the two there's no new line and no thanks, and the
## second click is taken at once, while the first fruit is still on its way
## (as with the bills); if the player stalls or picks wrong after the first,
## the help replays the single-fruit line ("Dame un plátano."). Awaitable.
func _ask_until_correct(lid: String, kind: String, count := 1) -> void:
	line_id = lid
	target_kind = kind
	help_level = 0
	_remaining = count
	var speak := true
	while true:
		if speak:
			_speak_line()
		else:
			_wait_again()
		var result: String = await _attempt_resolved
		if result == "correct":
			return  # the last fruit of the request (_on_picked counts them)
		if result == "wrong":
			_pack_help.raise()  # a timeout has already raised it
		speak = true


## Back to waiting for the next fruit without saying anything.
func _wait_again() -> void:
	state = State.WAITING
	_token += 1
	_audio_end_ms = Time.get_ticks_msec()
	_update_debug()
	_arm_timeout(_token)


## A crate's fruit as requests: [kind, count] in order of first appearance,
## with a kind that's needed twice asked for in one line when there's a
## "Dame dos ..." line for it (story.item_pair_lines).
func _requests(fruit: Array) -> Array:
	var counts := {}
	var order: Array = []
	for kind in fruit:
		if not counts.has(kind):
			counts[kind] = 0
			order.append(kind)
		counts[kind] += 1
	var out: Array = []
	for kind in order:
		var n: int = counts[kind]
		if n == 2 and story.item_pair_lines.has(kind):
			out.append([kind, 2])
		else:
			for i in n:
				out.append([kind, 1])
	return out


## Packing for the current crate (story.crate_idx), then handing it over.
## A crate already packed but left behind is waiting on the counter: the
## runner just says "Lleva esto a ..." again.
func _run_packing() -> void:
	pass_num = story.round_idx + 1
	if story.crate_packed:
		_run_left_behind()
		return
	var who := story.runner()
	if not story.has_met(who):
		var episode_start := story.at_start()
		story.meet(who)
		var hello: String = story.hello_lines.get(who, "")
		if story is Episode1Story and hello != "":
			vendor.set_pose("introducing")  # "Me llamo Jorge." / "Me llamo Rosa."
		else:
			vendor.set_pose("waving" if who == "rosa" else "pleased")
		if hello != "":
			await _say_line(hello)
		else:
			await get_tree().create_timer(1.2, false).timeout  # a wave, no line
		if episode_start:
			# The hello ends "¿Todo listo?": Sí starts the work, No goes to the
			# map (and the hello comes again next time).
			vendor.set_pose("waiting")
			if not await _dialog().ask_yes_no():
				story.met.erase(who)
				await get_tree().create_timer(0.4, false).timeout
				Episode.go_to(Episode.TOWN_SCENE)
				return
		if e2 and who == "jorge":
			await _introduce_canela()
		await get_tree().create_timer(line_gap_s, false).timeout
	vendor.set_pose("waiting")

	var c := story.crate_idx
	var crate: Dictionary = story.current_crate()
	var order := story.order_number(story.round_idx, c)
	order_sign.show_order(order, crate["shop"], story.total_orders())
	await stage.bring_crate()
	state = State.REACTING
	# Neutral while announcing the order and where it goes.
	vendor.set_pose("waiting")
	line_id = story.order_line(order)
	_update_debug()
	await _say_line(line_id)
	await get_tree().create_timer(0.3, false).timeout
	line_id = story.handoff_lines[crate["shop"]]
	await _say_line(line_id)
	await get_tree().create_timer(0.5, false).timeout
	var requests := _requests(crate["fruit"])  # each request switches to the Accept pose (_speak_line)
	for i in requests.size():
		var kind: String = requests[i][0]
		var n: int = requests[i][1]
		var lid: String = story.item_pair_lines[kind] if n == 2 else story.item_lines[kind]
		await _ask_until_correct(lid, kind, n)
		if e2 and i == 0 and e2.is_slip_crate() and not e2.canela_gone:
			_canela_slips()  # while the runner asks for the next one
		await get_tree().create_timer(line_gap_s * 0.5, false).timeout
	logger.log_event(pass_num, "", 0, "packed")
	story.crate_packed = true

	_offer_crate()


## Back at the stand without the crate you packed: it's on the counter
## where you left it (placed in _ready), and the runner repeats where it goes.
func _run_left_behind() -> void:
	logger.log_event(pass_num, "", 0, "left_behind")
	_offer_crate()


## "Lleva esto a ...", and while it's being said the crate moves into the
## inventory bar on its own (there's only one thing to carry, so the player
## doesn't pick it).
func _offer_crate() -> void:
	state = State.REACTING
	_token += 1
	line_id = story.take_lines[story.current_crate()["shop"]]
	_update_debug()
	vendor.set_flipped(true)  # turn toward the crate on the left counter
	vendor.set_pose("asking")
	_start_pick_up()
	await _say_line(line_id)
	while _carry_in_flight and is_inside_tree():
		await get_tree().process_frame
	if not is_inside_tree():
		return  # left the stand mid-line (the crate went with you)
	vendor.set_pose("waiting")
	state = State.DONE
	_update_debug()


## True while the picked-up crate is flying to the inventory bar.
var _carry_in_flight := false
var _carry_serial := 0

## The crate moves from the counter to the inventory bar (after
## auto_carry_delay_s, alongside the runner's line); from then on Episode
## draws it there on every screen and the map button pulses. Leaving the
## stand before it lands still leaves it carried (_exit_tree).
func _start_pick_up() -> void:
	logger.log_event(pass_num, line_id, 0, "pickup")
	var crate: Node2D = stage.take_crate()
	_carry_in_flight = true
	_carry_serial = Episode.reset_serial
	if crate == null:
		_finish_pick_up()
		return
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	# Above the inventory bar once it starts moving.
	t.tween_callback(func(): Episode.lift_to_top(crate, self)).set_delay(auto_carry_delay_s)
	t.tween_property(crate, "global_position", Episode.carry_position, 0.5).set_delay(auto_carry_delay_s)
	t.tween_property(crate, "global_scale", Vector2.ONE * Episode.carry_scale, 0.5).set_delay(auto_carry_delay_s)
	t.finished.connect(func():
		crate.queue_free()
		_finish_pick_up()
		Episode.pulse_map_button(true))


## The crate is now carried. Also called if the player leaves the stand (map
## button, M) while it's still flying to the inventory bar, so it's there
## when the map opens.
func _finish_pick_up() -> void:
	if not _carry_in_flight:
		return
	_carry_in_flight = false
	if _carry_serial == Episode.reset_serial:  # not if the episode was reset meanwhile
		story.start_delivery()


func _exit_tree() -> void:
	_finish_pick_up()
	if e1:
		e1._hud.modulate.a = 1.0  # left while the list was still flying in


## The runner says a line in their own voice, mouth moving. Awaitable.
func _say_line(clip_id: String) -> void:
	vendor.set_talking(true)
	await Episode.play_line(clip_id, story.runner())
	vendor.set_talking(false)


func _speak_line() -> void:
	state = State.SPEAKING
	_token += 1
	var my_token := _token
	_audio_end_ms = -1
	_update_debug()
	vendor.set_pose("asking")
	var target = stage.find_on_counter(target_kind)
	if target:
		target.set_pulsing(help_level >= 3)
	logger.log_event(pass_num, line_id, help_level, "line_start")

	if help_level >= 2 and target:
		_point_at(target, my_token)

	await _say_line(line_id)
	if my_token != _token or state != State.SPEAKING:
		return  # an early click interrupted the line
	_audio_end_ms = Time.get_ticks_msec()
	logger.log_event(pass_num, line_id, help_level, "line_end")
	state = State.WAITING
	_update_debug()
	_arm_timeout(my_token)


func _point_at(target: Node, my_token: int) -> void:
	await get_tree().create_timer(point_delay_s, false).timeout
	if my_token != _token:
		return
	vendor.set_pose("pointing")
	target.hop()


## The packing window: any _token bump (a pick, a new line) cancels it. On a
## timeout the ladder steps up and the request loop says the line again.
func _arm_timeout(my_token: int) -> void:
	_pack_help.arm(self, func(): return my_token == _token and state == State.WAITING, _pack_timeout)


func _pack_timeout(_level: int) -> void:
	state = State.REACTING
	logger.log_event(pass_num, line_id, _pack_help.previous_level, "timeout")
	_attempt_resolved.emit("timeout")


# --- player input ---------------------------------------------------------------

func _on_picked(picked_fruit: Area2D) -> void:
	if e3:
		_on_self_picked(picked_fruit)
		return
	var early := state == State.SPEAKING
	if not (state == State.WAITING or (early and allow_early_click)):
		return
	_token += 1  # cancels the timeout and any pending point gesture
	state = State.REACTING
	var after := ""
	if early:
		var left := Episode.remaining_ms()
		after = str(-left) if left >= 0 else "-1"
		Episode.stop_voice()
		vendor.set_talking(false)

	var kind: String = picked_fruit.kind
	var correct: bool = kind == target_kind
	if not early:
		after = str(Time.get_ticks_msec() - _audio_end_ms)
	logger.log_event(pass_num, line_id, help_level, "pick", kind, str(correct).to_lower(), after)
	_update_debug()

	for f in stage.counter_fruit():
		f.set_pulsing(false)

	if correct and _remaining > 1:
		# First of a pair: it counts at once and the next click is taken
		# right away; this fruit finishes its trip (hand, then crate) on its
		# own. The hand stays out (palm up), ready for the second.
		_remaining -= 1
		picked_fruit.on_counter = false  # not clickable again on its way
		line_id = story.item_lines[kind]
		vendor.set_pose("asking")
		_wait_again()
		_in_flight += 1
		await picked_fruit.fly_to(vendor.hand_position())
		await stage.put_in_crate(picked_fruit)
		_in_flight -= 1
		return

	vendor.set_pose("receiving")
	await picked_fruit.fly_to(vendor.hand_position())
	await get_tree().create_timer(reaction_delay_s, false).timeout

	if correct:
		_remaining -= 1
		_last_ok = _pick_other(story.pack_ok, _last_ok)  # thanks once the whole request is in
		await _say_line(_last_ok)
		await get_tree().create_timer(crate_pause_s, false).timeout
		await stage.put_in_crate(picked_fruit)
		await _landed()
		vendor.set_pose("waiting")
		_attempt_resolved.emit("correct")
	else:
		vendor.set_pose("puzzled")
		picked_fruit.return_home()
		await _say_line(story.pack_no.pick_random())
		_attempt_resolved.emit("wrong")


## Waits until every picked fruit still in the air has landed in the crate.
func _landed() -> void:
	while _in_flight > 0 and is_inside_tree():
		await get_tree().process_frame


func _on_vendor_tapped(who: String) -> void:
	if e2 and story.is_searching() and e2.poster_given and state == State.DONE:
		if who == "rosa":
			e2.play_description()  # tap Rosa to hear what Canela looks like
		elif e2.trail_idx == 0 and not Episode.is_speaking():
			# Jorge: where she went, if you haven't followed it yet.
			_jorge.set_pose("sad_pointing")
			var clue: Array = e2.clue_from("produce")
			await _say_as(_jorge, clue[1], clue[0])
			_jorge.set_pose("sad")
		else:
			Episode.replay_last("jorge")
		return
	if state != State.WAITING:
		Episode.replay_last(who)  # nothing else to do: what they last said here
		return
	logger.log_event(pass_num, line_id, help_level, "replay")
	_token += 1
	if replay_escalates:
		_pack_help.raise()
	_speak_line()


func _pick_other(options: Array, last: String) -> String:
	var pool := options.filter(func(o): return o != last)
	return pool.pick_random()


# --- handoff, shopping and the party ---------------------------------------------

## Back at the stand still carrying the crate: the runner says where it
## goes again, and the map button pulses.
func _run_carrying_at_stand() -> void:
	state = State.DONE
	_update_debug()
	order_sign.show_order(story.order_number(story.round_idx, story.crate_idx), story.delivery_target(), story.total_orders())
	await get_tree().create_timer(start_delay_s, false).timeout
	vendor.set_flipped(true)
	vendor.set_pose("asking")
	await _say_line(story.delivery_line())
	vendor.set_pose("waiting")
	Episode.pulse_map_button(true)


## The shopping act at the stand.
## First visit: Jorge panics (J9), hands over the money and the list (J10) and
## reads the list (J11-J13), then it's off to the map.
## Later visits: he checks each new purchase. Right: "¡Perfecto!" and it stays
## on the counter. Wrong: "¡Uy, no! Eso no está en la lista." and it goes back
## (money refunded). Nothing new: he reads what's still missing. When all three
## are right, the party.
func _run_shopping_stand() -> void:
	state = State.DONE
	_update_debug()
	for shop in Ep1.LIST_ORDER:
		if Ep1.confirmed.get(shop, false):
			_place_gift(shop)
	await get_tree().create_timer(start_delay_s, false).timeout

	if not Ep1.errand_given:
		await _give_errand()
		Episode.pulse_map_button(true)  # off to the map when the player's ready
		return

	var reviewed := false
	for shop in Ep1.LIST_ORDER:
		var item: String = Ep1.bag.get(shop, "")
		if item == "" or Ep1.confirmed.get(shop, false):
			continue
		reviewed = true
		var gift := _place_gift(shop, true)
		vendor.set_talking(true)
		if item == Ep1.shopping_list[shop]:
			# It unloads onto the counter while Jorge names it ("Un vestido azul.").
			Ep1.hop_sketch(shop)
			vendor.set_pose("asking")
			await Episode.play_line(Ep1.list_line(shop), "jorge")
			vendor.set_talking(false)
			await get_tree().create_timer(0.4, false).timeout
			vendor.set_pose("pleased")
			vendor.set_talking(true)
			await Episode.play_line("r2", "jorge")
			Ep1.confirm(shop)
		else:
			vendor.set_pose("oops")
			await Episode.play_line("j14", "jorge")
			Ep1.return_item(shop)
			var t := create_tween().set_parallel()
			t.tween_property(gift, "position:x", gift.position.x - 400.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			t.tween_property(gift, "modulate:a", 0.0, 0.5)
		vendor.set_talking(false)
		await get_tree().create_timer(line_gap_s, false).timeout
		vendor.set_pose("waiting")

	if Ep1.all_confirmed():
		await _run_party()
		return
	if not reviewed:
		await _read_missing()
	Episode.pulse_map_button(true)  # off to the map when the player's ready


func _give_errand() -> void:
	vendor.set_pose("distressed")  # his plight (J9): the full distressed sprite
	vendor.set_talking(true)
	await Episode.play_line("j9", "jorge")
	vendor.set_talking(false)
	await get_tree().create_timer(line_gap_s, false).timeout

	var bills := _counter_sprite(preload("res://art/props/money.png"), Vector2(250, 462), 60.0)
	var paper := _counter_sprite(preload("res://art/props/shopping_list.png"), Vector2(390, 470), 150.0)
	# "Toma.", turned toward the money and list on the counter, holding them out.
	vendor.set_flipped(true)
	vendor.set_pose("giving")
	vendor.set_talking(true)
	await Episode.play_line("j10", "jorge")
	vendor.set_talking(false)

	Ep1.give_errand()
	Ep1._hud.modulate.a = 0.0
	Episode.lift_to_top(bills, self)
	Episode.lift_to_top(paper, self)
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(bills, "global_position", Ep1.money_position() + Vector2(0, 27), 0.7)
	t.tween_property(bills, "scale", bills.scale * 0.5, 0.7)
	t.tween_property(paper, "global_position", Ep1.list_position() + Vector2(0, 110), 0.7)
	t.tween_property(paper, "scale", paper.scale * 1.4, 0.7)
	t.chain().tween_property(Ep1._hud, "modulate:a", 1.0, 0.25)
	t.parallel().tween_property(bills, "modulate:a", 0.0, 0.25)
	t.parallel().tween_property(paper, "modulate:a", 0.0, 0.25)
	await t.finished
	bills.queue_free()
	paper.queue_free()
	# Back to face you: "Compra estas cosas para el cumpleaños.", then the list.
	vendor.set_flipped(false)
	vendor.set_pose("asking")
	await get_tree().create_timer(0.3, false).timeout
	vendor.set_talking(true)
	await Episode.play_line("j10b", "jorge")
	vendor.set_talking(false)

	await get_tree().create_timer(0.4, false).timeout
	for shop in Ep1.LIST_ORDER:
		Ep1.hop_sketch(shop)
		vendor.set_talking(true)
		await Episode.play_line(Ep1.list_line(shop), "jorge")
		vendor.set_talking(false)
		await get_tree().create_timer(0.4, false).timeout
	vendor.set_pose("sad")  # he's told you what he needs


## Back with nothing new: Jorge reads the items still missing.
func _read_missing() -> void:
	vendor.set_pose("asking")
	for shop in Ep1.LIST_ORDER:
		if Ep1.confirmed.get(shop, false) or Ep1.bag.has(shop):
			continue
		Ep1.hop_sketch(shop)
		vendor.set_talking(true)
		await Episode.play_line(Ep1.list_line(shop), "jorge")
		vendor.set_talking(false)
		await get_tree().create_timer(0.4, false).timeout
	vendor.set_pose("waiting")


## A sprite standing on the counter, bottom center at `pos`, `height` px tall.
func _counter_sprite(tex: Texture2D, pos: Vector2, height: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.scale = Vector2.ONE * (height / tex.get_height())
	s.offset = Vector2(0, -tex.get_height() / 2.0)
	s.position = pos
	stage.add_child(s)
	return s


## A purchase on the counter. from_list: it flies down out of Jorge's list.
func _place_gift(shop: String, from_list := false) -> Sprite2D:
	var item: String = Ep1.bag.get(shop, Ep1.shopping_list[shop])
	var s := _counter_sprite(Episode.item_texture(item), gift_positions[shop], gift_heights[shop])
	if from_list:
		# Down out of the list, above the bar on the way, then onto the counter.
		var rest := s.global_position
		var full := s.global_scale
		Episode.lift_to_top(s, self)
		s.global_position = Ep1.list_slot_position(shop)
		s.scale = full * 0.25
		var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(s, "position", rest, 0.6)
		t.tween_property(s, "scale", full, 0.6)
		t.finished.connect(func(): Episode.set_down(s, stage, 0))
	return s


## All three presents are right: Rosa arrives, Jorge wishes her happy
## birthday, she thanks him, and the episode ends on his joy pose.
func _run_party() -> void:
	Episode.checkpoint("produce", get_parent().scene_file_path)  # the party can be played again by itself
	Ep1.finish_episode()
	await get_tree().create_timer(0.6, false).timeout
	var rosa = _rosa
	rosa.position = rosa_front_position
	rosa.z_index = Layers.FRONT  # in front of the counter for the party
	rosa.set_flipped(true, true)  # facing Jorge
	rosa.set_pose("waving", true)
	await rosa.appear()
	await get_tree().create_timer(0.4, false).timeout
	vendor.set_pose("waving")
	vendor.set_talking(true)
	await Episode.play_line("j15", "jorge")
	vendor.set_talking(false)
	vendor.set_pose("pleased")
	await get_tree().create_timer(0.3, false).timeout
	rosa.set_pose("laughing")
	rosa.set_talking(true)
	await Episode.play_line("r1", "rosa")
	rosa.set_talking(false)
	rosa.set_pose("joy")
	await get_tree().create_timer(0.6, false).timeout
	_offer_continue()


## The end of the episode: CONTINUE or RESTART (Episode.end_episode).
func _offer_continue() -> void:
	await Episode.end_episode(_dialog())


var _dialog_node: Dialog

## The stand's answer buttons (made on first use).
func _dialog() -> Dialog:
	if _dialog_node == null:
		_dialog_node = Dialog.new()
		add_child(_dialog_node)
	return _dialog_node


## Coming back to the stand after the episode ended.
func _show_party_end() -> void:
	state = State.DONE
	for shop in Ep1.LIST_ORDER:
		_place_gift(shop)
	var rosa = _rosa
	rosa.position = rosa_front_position
	rosa.z_index = Layers.FRONT
	rosa.set_flipped(true, true)  # facing Jorge
	rosa.set_pose("joy", true)
	rosa.visible = true
	vendor.set_pose("pleased")
	_offer_continue()


# --- Episode 2: Canela ---------------------------------------------------------------
# Canela sits in front of the counter, beside Rosa. In round 1 Rosa stands
# beside Jorge and introduces her; in round 2 Rosa runs the stand and Canela
# trots off during the last crate. Back at the stand after that, the search
# starts (K1, Jorge's first clue, Rosa's description, the poster). Later
# visits: Rosa checks the dog you bring back, or repeats what Canela looks like.

## Where Canela sits (bottom center of her sprite) and how tall she's drawn.
@export var canela_position := Vector2(660, 690)
@export var canela_height := 130.0
## How long her walk off the left edge takes.
@export var canela_walk_time := 3.0
## When the search begins: the pause after Rosa's last line before Jorge points.
@export var jorge_clue_pause_s := 1.0

var _canela: Sprite2D

## Canela's bark (her introduction, and as she slips away).
const DOG_BARK := "res://audio/effects_common/dogBark.mp3"


## A sound effect on its own player, over any line that's playing.
func _play_effect(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_warning("Missing sound effect: " + path)
		return
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	add_child(p)
	p.play()
	await p.finished
	p.queue_free()


## Rosa beside Jorge (round 1, the search, the end) and Canela in front.
func _setup_canela_cast() -> void:
	var rosa_beside := story.is_searching() or story.is_done() \
		or (story.round_idx == 0 and (story.is_packing() or story.is_delivering()))
	if rosa_beside:
		# Behind the rack while orders are packed; in front of the counter after.
		var front: bool = story.is_searching() or story.is_done()
		_rosa.position = rosa_front_position if front else rosa_beside_position
		_rosa.z_index = Layers.FRONT if front else Layers.VENDOR
		_rosa.set_flipped(true, true)  # facing Jorge
		# Worried through the search whenever she isn't talking.
		_rosa.set_pose("worried" if story.is_searching() else "waiting", true)
		_rosa.visible = true
	_canela = _dog_sprite("canela", canela_height)
	_canela.position = canela_position
	_canela.visible = not (e2 and e2.canela_gone)


## A dog sprite standing on its bottom center, `height` px tall, drawn in
## front of the counters.
func _dog_sprite(dog: String, height: float) -> Sprite2D:
	var tex: Texture2D = Episode2Story.DOGS[dog]["texture"]
	var d := Sprite2D.new()
	d.texture = tex
	d.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	d.offset = Vector2(0, -tex.get_height() / 2.0)
	d.scale = Vector2.ONE * (height / tex.get_height())
	d.z_index = Layers.FRONT
	add_child(d)
	return d


func _say_as(who: Node, speaker: String, clip_id: String) -> void:
	who.set_talking(true)
	await Episode.play_line(clip_id, speaker)
	who.set_talking(false)


## First visit, after Jorge's hello: "Hola. Esta es Canela." (Episode 3:
## "¡Hoy es el concurso de pasteles!") and Canela's happy hop.
func _introduce_canela() -> void:
	await get_tree().create_timer(0.3, false).timeout
	_rosa.set_pose("presenting")  # pointing down at Canela
	await _say_as(_rosa, "rosa", e2.CANELA_LINE)
	_play_effect(DOG_BARK)
	Fx.hop(_canela, 18.0, 2)
	await get_tree().create_timer(0.5, false).timeout
	_rosa.set_pose("waiting")


## Canela gets up and trots off the left edge. Nobody says anything.
func _canela_slips() -> void:
	e2.slip()
	_play_effect(DOG_BARK)  # a bark as she gets up
	var tex: Texture2D = e2.CANELA_WALK
	_canela.texture = tex
	_canela.offset = Vector2(0, -tex.get_height() / 2.0)
	_canela.scale = Vector2.ONE * (canela_height * 0.95 / tex.get_height())
	_canela.flip_h = true  # the walking art faces right
	var t := create_tween().set_parallel()
	t.tween_property(_canela, "position:x", -150.0, canela_walk_time)
	var bob := create_tween().set_loops(int(canela_walk_time / 0.3)).set_trans(Tween.TRANS_SINE)
	bob.tween_property(_canela, "rotation", 0.05, 0.15)
	bob.tween_property(_canela, "rotation", -0.05, 0.15)
	await t.finished
	bob.kill()
	_canela.visible = false


## The search at the stand: first visit (it starts), with a dog (Rosa
## checks it), or neither (Rosa repeats what Canela looks like).
func _run_search_stand() -> void:
	state = State.DONE
	_update_debug()
	_jorge.set_pose("sad", true)  # sad the whole time Canela's missing
	await get_tree().create_timer(start_delay_s, false).timeout
	if not e2.poster_given:
		await _search_begins()
	elif e2.dog_carried != "":
		if await _check_dog():
			return  # found her: the episode ends here
	else:
		await _remind_search()
	Episode.pulse_map_button(true)  # off to the map when the player's ready


## "¿Canela? ¿Dónde está Canela?", Jorge's "Se fue a la tienda de bebidas.",
## Rosa's three clues, and "Toma. ¡Busca a Canela, por favor!" with the poster.
func _search_begins() -> void:
	# Rosa says all her lines first: K1 distressed, then (neutral again)
	# her description and the poster, then worried.
	_rosa.set_pose("distressed")  # her plight (K1): the full distressed sprite
	await _say_as(_rosa, "rosa", e2.LOST_LINE)
	_rosa.set_pose("pleading")  # the Sick face while she describes Canela
	await get_tree().create_timer(line_gap_s * 0.6, false).timeout
	await _say_description()
	await get_tree().create_timer(line_gap_s * 0.5, false).timeout
	# "Toma.", the poster flies from her hand to the inventory bar, then
	# "¡Busca a Canela, por favor!", with the Sick face as she speaks.
	_rosa.set_pose("giving_worried")
	await _say_as(_rosa, "rosa", e2.POSTER_LINE_A)
	await get_tree().create_timer(0.2, false).timeout
	await e2.fly_poster_in(get_viewport().get_canvas_transform() * _rosa.hand_position())
	await get_tree().create_timer(0.2, false).timeout
	_rosa.set_pose("pleading")
	await _say_as(_rosa, "rosa", e2.POSTER_LINE_B)
	_rosa.set_pose("worried")  # she's told you what she needs
	# A second's pause, then Jorge points: "Se fue a la tienda de bebidas."
	await get_tree().create_timer(jorge_clue_pause_s, false).timeout
	_jorge.set_flipped(false)
	_jorge.set_pose("sad_pointing")
	var clue: Array = e2.clue_from("produce")
	await _say_as(_jorge, clue[1], clue[0])
	_jorge.set_pose("sad")


## Rosa's three clues (D1-D3), her mouth moving.
func _say_description() -> void:
	_rosa.set_talking(true)
	await e2.play_description()
	_rosa.set_talking(false)


## Back with nothing: Jorge's first clue again if you haven't followed it,
## then Rosa's description.
func _remind_search() -> void:
	if e2.trail_idx == 0:
		_jorge.set_pose("sad_pointing")
		var clue: Array = e2.clue_from("produce")
		await _say_as(_jorge, clue[1], clue[0])
		_jorge.set_pose("sad")
		await get_tree().create_timer(line_gap_s * 0.5, false).timeout
	_rosa.set_pose("pleading")  # the Sick face while she describes Canela
	await _say_description()
	_rosa.set_pose("worried")


## The dog on the leash comes over to Rosa. Canela: "¡Canela!", thanks, and
## the episode ends (returns true). Another dog: "No, no es Canela.", the
## one clue it fails, and it goes back to the park.
func _check_dog() -> bool:
	var dog: String = e2.dog_carried
	var height: float = e2.DOGS[dog]["height"] * canela_height / 120.0
	var d := _dog_sprite(dog, height)
	d.position = canela_position
	var rest := d.global_position
	var full := d.global_scale
	# Out of the inventory spot (screen space), above the bar on the way.
	Episode.lift_to_top(d, self)
	d.global_position = e2.dog_slot_position(dog) + Vector2(0, e2.hud_dog_height / 2.0)
	d.scale = Vector2.ONE * (e2.hud_dog_height / d.texture.get_height())
	e2.drop_dog()
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(d, "position", rest, 0.7)
	t.tween_property(d, "scale", full, 0.7)
	await t.finished
	Episode.set_down(d, self, Layers.FRONT)
	await get_tree().create_timer(0.5, false).timeout
	if dog == "canela":
		_canela.queue_free()
		_canela = d
		_jorge.set_pose("laughing")
		_rosa.set_pose("found")  # pointing down at her, laughing
		await _say_as(_rosa, "rosa", e2.FOUND_LINE)
		Fx.hop(_canela, 18.0, 2)
		await get_tree().create_timer(0.3, false).timeout
		await _say_as(_rosa, "rosa", "r1")
		_rosa.set_pose("amused")
		await get_tree().create_timer(0.3, false).timeout
		_jorge.set_pose("pleased")
		await _say_as(_jorge, "jorge", "r2")
		_jorge.set_pose("beaming")
		e2.find_canela()
		await get_tree().create_timer(0.6, false).timeout
		_offer_continue()
		return true
	_rosa.set_pose("worried_pointing_down")  # at the dog
	await _say_as(_rosa, "rosa", e2.WRONG_DOG_LINE)
	await get_tree().create_timer(0.4, false).timeout
	await _say_as(_rosa, "rosa", e2.fails_line(dog))
	_rosa.set_pose("worried")
	var back := create_tween().set_parallel()
	back.tween_property(d, "position:x", -200.0, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	back.tween_property(d, "modulate:a", 0.0, 1.2)
	await back.finished
	d.queue_free()
	return false


## Coming back after the episode ended: Canela at Rosa's feet.
func _show_canela_end() -> void:
	state = State.DONE
	_rosa.set_pose("amused", true)
	_jorge.set_pose("beaming", true)
	_offer_continue()


# --- Episode 3: self-service --------------------------------------------------------------
# Nobody's at the stand (Jorge left a note). With an owner's list in hand,
# the rack is full and an empty crate is on the left counter: click items
# to put them in the crate. One the list still needs jumps in and its line
# on the list gets a check mark; anything else shakes and goes back. A wrong
# pick or no pick for response_window_s raises the help level: level 1 the
# order again (in the owner's voice), level 2 the right items hop, level 3
# they pulse. Tap the list's speaker button to hear it again.
# When the crate matches the list it moves into the inventory bar and the
# map button pulses. Leave halfway and the crate waits, as packed so far.
# Any other time the stand is just empty: the map button pulses.

var _self_help := HelpLadder.new()  # window and max set in _ready


func _run_e3_stand() -> void:
	state = State.DONE
	_update_debug()
	if not (e3.is_packing() and e3.list_given):
		Episode.pulse_map_button(true)
		if e3.is_done():
			_offer_continue()
		return
	logger.open(Episode.language)
	_log_seed()
	stage.setup_counter(story.counter_items)
	order_sign.show_order(story.order_number(story.round_idx, story.crate_idx), story.delivery_target(), story.total_orders())
	if e3.packed.is_empty():
		await stage.bring_crate()
	else:
		stage.make_packed_crate(e3.packed_list())
	_self_help.level = 0
	state = State.WAITING
	_update_debug()
	_arm_self_timeout()


func _on_self_picked(fruit: Area2D) -> void:
	if state != State.WAITING:
		return
	_token += 1
	state = State.REACTING
	var kind: String = fruit.kind
	var right := e3.still_needed(kind) > 0
	logger.log_event(1, "", _self_help.level, "pick", kind, str(right).to_lower(), "")
	for f in stage.counter_fruit():
		f.set_pulsing(false)
	if not right:
		await _shake_back(fruit)
		_self_help.raise()
		await _give_self_help(_self_help.level)
		return
	e3.pack(kind)
	if not e3.order_complete():
		# It counts at once and the next click is taken right away, while
		# this one is still flying into the crate (as with the bills).
		fruit.on_counter = false
		state = State.WAITING
		_arm_self_timeout()
		_in_flight += 1
		await stage.put_in_crate(fruit)
		_in_flight -= 1
		return
	await stage.put_in_crate(fruit)
	await _landed()
	if e3.order_complete():
		story.crate_packed = true
		state = State.PICKUP
		await get_tree().create_timer(0.4, false).timeout
		_start_pick_up()
		while _carry_in_flight and is_inside_tree():
			await get_tree().process_frame
		state = State.DONE
		return
	state = State.WAITING
	_arm_self_timeout()


## A "no" wiggle where it was picked, then back to its spot on the rack.
func _shake_back(fruit: Area2D) -> void:
	await Fx.shake(fruit, 0.25)
	await fruit.return_home()


## The cue for `level`: level 1 the order again, level 2 the items still
## needed hop, level 3 they pulse. Then the window again.
func _give_self_help(level: int) -> void:
	_update_debug()
	var needed: Array = []
	for it in e3.current_order()["items"]:
		if e3.still_needed(it[0]) > 0:
			needed.append(it[0])
	if level >= 2:
		for kind in needed:
			var f = stage.find_on_counter(kind)
			if f:
				f.hop()
	if level >= 3:
		for f in stage.counter_fruit():
			f.set_pulsing(f.kind in needed)
	await e3.play_list()
	if state == State.REACTING and is_inside_tree():
		state = State.WAITING
		_arm_self_timeout()


func _arm_self_timeout() -> void:
	_token += 1
	var my := _token
	_self_help.arm(self, func(): return my == _token and state == State.WAITING, _self_timeout)


func _self_timeout(level: int) -> void:
	state = State.REACTING
	await _give_self_help(level)


## The playtest log's first row: which episode and its seed (the draws can
## be replayed with that seed on the episode's autoload scene).
func _log_seed() -> void:
	logger.log_event(story.round_idx + 1, "", 0, "seed", "episode %d" % Episode.episode_num, "", str(story.rng.seed))


func _update_debug() -> void:
	debug_label.text = "%s · pass %d · %s · help %d · %s · episode %s round %d" % [
		Episode.language, pass_num, line_id, help_level, State.keys()[state],
		story.phase_name(), story.round_idx + 1] + " · seed %d" % story.rng.seed


## Caption toggles and translations (Episode.captions) go in the playtest log.
## Mouseover popups too ("hover"; a translation's text has its commas swapped
## for semicolons, for the CSV).
func _log_caption(event: String, what: String) -> void:
	logger.log_event(pass_num, what.replace(",", ";"), 0, event)
