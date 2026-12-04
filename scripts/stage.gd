extends Node2D
## The produce store's counter fruit and crates.
## setup_counter() lays out the fruit, bring_crate() slides an empty crate
## onto the left counter, put_in_crate() drops a fruit in (it draws behind
## the crate art), restock() puts a fresh fruit where the picked one was,
## set_aside_crate() slides a full crate away, and clear_round() slides the
## counter fruit off when packing is done.

signal fruit_picked(fruit: Area2D)

const FruitScene := preload("res://scenes/fruit.tscn")
const CrateScene := preload("res://scenes/crate.tscn")
## Where counter items can sit (each item's center): the Marker2D children of
## the Slots node (the rack's four shelves, in reading order). Every slot is
## filled: each kind in the episode's counter_items gets an equal run of
## slots (the kinds in a new random order each visit), so there's always
## enough for any crate. Picked items aren't replaced during a visit; the
## rack is full again on the next one. COUNTER_SLOTS is the fallback when
## there's no Slots node.
const COUNTER_SLOTS := [
	Vector2(900, 404), Vector2(1050, 404), Vector2(1195, 404),
	Vector2(840, 430), Vector2(990, 430), Vector2(1140, 430),
]

@export var fruit_scale := 2.4
@export var slide_distance := 1400.0
@export var slide_time := 0.9
## Center of the crate image while it's being packed on the left counter.
@export var crate_position := Vector2(230, 417)
@export var crate_slide_time := 0.6

var hover_highlight := false

var _round: Node2D
var _counter: Node2D
var _crate: Node2D


## Lays out the counter items (item ids, see Items).
func setup_counter(items: Array) -> void:
	_round = Node2D.new()
	_round.name = "Round"
	add_child(_round)
	_counter = Node2D.new()
	_counter.name = "Counter"
	_counter.y_sort_enabled = true
	_round.add_child(_counter)
	var slots := _slot_positions()
	var kinds: Array = []
	for item in items:
		if not item in kinds:
			kinds.append(item)
	if kinds.is_empty():
		return
	kinds.shuffle()
	var per := slots.size() / kinds.size()
	var extra := slots.size() % kinds.size()
	var i := 0
	for k in kinds.size():
		for j in per + (1 if k < extra else 0):
			var kind: String = kinds[k]
			_spawn_fruit(kind, slots[i] + Vector2(0, Items.y_nudge(kind) * fruit_scale / 2.4))
			i += 1


func _slot_positions() -> Array:
	var markers := get_node_or_null("Slots")
	if markers == null or markers.get_child_count() == 0:
		return COUNTER_SLOTS.duplicate()
	return markers.get_children().map(func(m): return m.position)


## Slides the counter fruit off to the right and leaves the counter empty. Awaitable.
func clear_round() -> void:
	if _round == null:
		return
	var old := _round
	_round = null
	var t := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_property(old, "position:x", slide_distance, slide_time)
	await t.finished
	old.queue_free()


func _spawn_fruit(kind: String, pos: Vector2) -> Area2D:
	var f = FruitScene.instantiate()
	f.kind = kind
	Items.dress(f.get_node("Sprite2D"), kind)
	f.scale = Vector2.ONE * fruit_scale
	f.position = pos
	f.home_position = pos
	f.hover_highlight = hover_highlight
	f.picked.connect(func(fruit): fruit_picked.emit(fruit))
	_counter.add_child(f)
	return f


# --- crates ----------------------------------------------------------------------------

## A new empty crate slides in from the left. Awaitable.
func bring_crate() -> void:
	_crate = CrateScene.instantiate()
	_crate.position = Vector2(-250, crate_position.y)
	add_child(_crate)
	move_child(_crate, 0)  # behind the counter fruit flying past
	var t := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_crate, "position:x", crate_position.x, crate_slide_time)
	await t.finished


## Jumps a fruit (already in the vendor's hand) into the crate. Awaitable.
func put_in_crate(fruit: Area2D) -> void:
	fruit.on_counter = false
	var target: Vector2 = _crate.next_slot_global(fruit.kind)
	_crate.add_fruit(fruit)  # reparent first, so it flies in behind the crate art
	# Shelf fruit is drawn smaller than crate fruit: it grows on the way in.
	create_tween().tween_property(fruit, "scale", Vector2.ONE * _crate.fruit_scale, 0.6)
	await fruit.jump_to(target)


## A fresh fruit of the same kind appears where the picked one sat, so the
## counter always has two of each.
func restock(kind: String, pos: Vector2) -> void:
	var f := _spawn_fruit(kind, pos)
	f.modulate.a = 0.0
	create_tween().tween_property(f, "modulate:a", 1.0, 0.4)


## The full crate slides off to the left. Awaitable.
func set_aside_crate() -> void:
	if _crate == null:
		return
	var old := _crate
	_crate = null
	var t := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_property(old, "position:x", -250.0, crate_slide_time)
	await t.finished
	old.queue_free()


## True if a global point is on the crate on the counter.
func crate_contains(p: Vector2) -> bool:
	return _crate != null and _crate.contains_global(p)


## One pulse of the crate on the counter ("take this"). Awaitable.
func pulse_crate() -> void:
	if _crate:
		await Episode.pulse_once(_crate)


## Hands the crate on the counter over (it's no longer the stage's). 
func take_crate() -> Node2D:
	var c := _crate
	_crate = null
	return c


## A crate packed earlier (left behind at the stand), standing at
## crate_position as the counter's current crate.
func make_packed_crate(kinds: Array) -> Node2D:
	var c := CrateScene.instantiate()
	c.position = crate_position
	add_child(c)
	move_child(c, 0)
	c.fill(kinds)
	_crate = c
	return c


# --- counter queries ---------------------------------------------------------------------

func counter_fruit() -> Array:
	return _counter.get_children().filter(func(f): return f.on_counter)


## First fruit of this kind still on the counter, or null.
func find_on_counter(kind: String) -> Area2D:
	for f in counter_fruit():
		if f.kind == kind:
			return f
	return null
