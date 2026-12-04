extends Node2D
## A crate for packing. Draw order: Back (crate_back.png, the far walls),
## Contents (the fruit), Front (crate_open.png, the near walls), so the fruit
## sits inside the crate. The node's origin is the center of
## the crate image.

## Where each fruit's center goes, relative to the crate's origin.
## Round 1 crates use the first two, Rosa's three-fruit crates three (the
## third sits behind and above, on top of the pile); Episode 3's orders, 1 or
## 2 of each of three items, up to six. The last two (far left, far right)
## are first guesses: tune them against the crate art if they look off.
@export var slots: Array[Vector2] = [Vector2(-41, -66), Vector2(22, -80), Vector2(-8, -42), Vector2(34, -50), Vector2(-80, -48), Vector2(72, -62)]
@export var fruit_scale := 2.4

var count := 0


## Global position for the next fruit going in.
func next_slot_global(kind := "") -> Vector2:
	var slot: Vector2 = slots[mini(count, slots.size() - 1)]
	return $Contents.to_global(slot + Vector2(0, Items.y_nudge(kind) if kind != "" else 0.0))


## Takes a fruit node that has just landed in the next slot.
func add_fruit(fruit: Node2D) -> void:
	fruit.reparent($Contents)
	count += 1


## Fills the crate with plain fruit sprites (a crate packed earlier).
func fill(kinds: Array) -> void:
	for kind in kinds:
		var s := Sprite2D.new()
		Items.dress(s, kind)
		s.scale *= fruit_scale
		s.position = $Contents.to_local(next_slot_global(kind))
		s.set_meta("kind", kind)
		$Contents.add_child(s)
		count += 1


## True if a global point is inside the crate art's rectangle.
func contains_global(p: Vector2) -> bool:
	return $Front.get_rect().has_point($Front.to_local(p))
