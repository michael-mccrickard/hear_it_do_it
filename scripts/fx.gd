class_name Fx
## Shared tweens for cues and reactions: hop, shake, one pulse, a pulse that
## runs until stopped. Static, so any script calls Fx.hop(node, ...). Each
## tween is made on the node it moves, so it dies with that node.
##
## The defaults are the values most copies used; pass the others where a cue
## had its own feel (see each function).
##
## A hop or a pulse started while the last one is still running carries on
## from the node's resting place instead of the mid-bounce one, so the node
## never drifts.


## Bounces `node` up by `height` px and back, `times` times: `up` s rising
## (ease out), `down` s falling (ease in). Awaitable (await Fx.hop(...)).
## Owners and the stand's cues: Fx.hop(n, 18.0, 2). Grabbable (its sprite):
## up 0.15, down 0.2.
static func hop(node: CanvasItem, height: float, times := 1, up := 0.12, down := 0.14) -> void:
	var y: float
	if node.has_meta("fx_hop"):
		var old: Tween = node.get_meta("fx_hop")
		if old and old.is_valid():
			old.kill()
		y = node.get_meta("fx_hop_y")
	else:
		y = node.position.y
	var t := node.create_tween().set_trans(Tween.TRANS_SINE)
	for i in times:
		t.tween_property(node, "position:y", y - height, up).set_ease(Tween.EASE_OUT)
		t.tween_property(node, "position:y", y, down).set_ease(Tween.EASE_IN)
	node.set_meta("fx_hop", t)
	node.set_meta("fx_hop_y", y)
	await t.finished
	if is_instance_valid(node) and (node.get_meta("fx_hop") if node.has_meta("fx_hop") else null) == t:
		node.remove_meta("fx_hop")
		node.remove_meta("fx_hop_y")


## Side-to-side tilt, a "no": `times` swings to +angle (in `t` s) and to
## -angle (in 2t), then back to 0 (in t). `angle` in radians. A new shake
## replaces one still running. Awaitable.
## Owner "no": Fx.shake(n, 0.04, 3, 0.09). An item "no": Fx.shake(n, 0.12)
## (a fruit: 0.25). A building's wiggle: Fx.shake(b, deg_to_rad(d), 3, 0.08).
static func shake(node: CanvasItem, angle: float, times := 2, t := 0.07) -> void:
	var old: Tween = (node.get_meta("fx_shake") if node.has_meta("fx_shake") else null)
	if old and old.is_valid():
		old.kill()
	var tw := node.create_tween().set_trans(Tween.TRANS_SINE)
	node.set_meta("fx_shake", tw)
	for i in times:
		tw.tween_property(node, "rotation", angle, t)
		tw.tween_property(node, "rotation", -angle, t * 2.0)
	tw.tween_property(node, "rotation", 0.0, t)
	await tw.finished
	if is_instance_valid(node) and (node.get_meta("fx_shake") if node.has_meta("fx_shake") else null) == tw:
		node.remove_meta("fx_shake")


## One pulse: scale up by `amount` and back (0.18 s out, 0.22 s in). Awaitable.
static func pulse_once(node: CanvasItem, amount := 0.15) -> void:
	var base: Vector2 = node.get_meta("fx_pulse_base", node.scale)
	var t := node.create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(node, "scale", base * (1.0 + amount), 0.18).set_ease(Tween.EASE_OUT)
	t.tween_property(node, "scale", base, 0.22).set_ease(Tween.EASE_IN)
	await t.finished


## Grows by `amount` and back, every 2 × `half` s, until pulse_stop(node):
## the help ladder's level 3 cue. Starting it again on a pulsing node
## restarts it from the same resting scale.
## Map buildings, items, bills: amount 0.15, half 0.4. Grabbable: half 0.35.
static func pulse_start(node: CanvasItem, amount := 0.15, half := 0.4) -> void:
	var base: Vector2 = node.get_meta("fx_pulse_base", node.scale)
	_kill_pulse(node)
	node.scale = base
	var t := node.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	t.tween_property(node, "scale", base * (1.0 + amount), half)
	t.tween_property(node, "scale", base, half)
	node.set_meta("fx_pulse", t)
	node.set_meta("fx_pulse_base", base)


## Stops pulse_start and puts the node back at its resting scale. Safe on a
## node that isn't pulsing, or that has been freed.
static func pulse_stop(node: CanvasItem) -> void:
	if not is_instance_valid(node) or not node.has_meta("fx_pulse"):
		return
	_kill_pulse(node)
	node.scale = node.get_meta("fx_pulse_base")
	node.remove_meta("fx_pulse")
	node.remove_meta("fx_pulse_base")


static func is_pulsing(node: CanvasItem) -> bool:
	return is_instance_valid(node) and node.has_meta("fx_pulse")


static func _kill_pulse(node: CanvasItem) -> void:
	var t: Tween = (node.get_meta("fx_pulse") if node.has_meta("fx_pulse") else null)
	if t and t.is_valid():
		t.kill()
