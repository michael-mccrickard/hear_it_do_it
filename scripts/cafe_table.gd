class_name CafeTable
extends Node2D
## One table in the café (CafeSetup makes them, in its y-sorted furniture
## layer), standing at its cell's floor spot (its position) and scale. Its
## chairs and vase are part of it, but each piece is its own child node at
## its own floor spot, and the table is y-sorted too, so the pieces join the
## furniture layer's sort: whatever stands lower on the screen (nearer the
## viewer) is drawn in front, whichever table it belongs to. That lets the
## tables be big and the chairs pulled in close without the neighbors'
## chairs drawing over each other wrongly.
##
## Mouseover names (with captions on): "la mesa", "la silla", "las flores",
## on the pieces themselves (HoverNames follows the y-sort).

var color := "":
	set(v):
		color = v
		_redraw_pieces()
var chairs := 0:
	set(v):
		v = clampi(v, 0, 6)
		if v != chairs:
			chairs = v
			_rebuild()
var flowers := "":
	set(v):
		if v != flowers:
			flowers = v
			_rebuild()
var cell := Vector2i(-1, -1)
## Drawing scale (the row's). Changing it only moves and redraws the pieces.
var s := 1.0:
	set(v):
		s = v
		_layout()
## Drawn lighter, and raised, while it's picked up to be moved.
var lifted := false:
	set(v):
		lifted = v
		modulate = Color(1.15, 1.15, 1.15, 0.8) if v else Color.WHITE
		_redraw_pieces()

var _top: _Piece = null
var _chairs: Array = []  # of _Piece, in CafeArt.CHAIR_ORDER


func _init() -> void:
	y_sort_enabled = true


func _ready() -> void:
	_rebuild()


## The pieces: the tabletop (with the vase on it) and one node per chair.
func _rebuild() -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		remove_child(c)
		c.free()
	_chairs.clear()
	_top = _Piece.new(self, "top", 0.0)
	_top.set_meta(HoverNames.META_ID, "name_table")
	add_child(_top)
	if flowers != "":
		var v := _Piece.new(self, "vase", 0.0)  # drawn with the top (not y-sorted on its own)
		v.set_meta(HoverNames.META_ID, "name_flowers")
		_top.add_child(v)
	for k in chairs:
		var p := _Piece.new(self, "chair", CafeArt.CHAIR_ORDER[k])
		p.set_meta(HoverNames.META_ID, "name_chair")
		add_child(p)
		_chairs.append(p)
	_layout()


## Where each piece stands, and its hover area, for the current scale.
func _layout() -> void:
	if _top == null or not is_instance_valid(_top):
		return
	_top.position = Vector2.ZERO
	_top.set_meta(HoverNames.META_RECT, Rect2(-62 * s, -78 * s, 124 * s, 80 * s))
	for v in _top.get_children():
		v.set_meta(HoverNames.META_RECT, Rect2(-18 * s, -110 * s, 36 * s, 62 * s))
	for p in _chairs:  # the chairs nudged in (CafeArt.CHAIR_NUDGE)
		p.position = CafeArt.chair_offset(p.angle, s) + CafeArt.chair_nudge(p.angle)
		p.set_meta(HoverNames.META_RECT, Rect2(-17 * s, -62 * s, 34 * s, 64 * s))
	_redraw_pieces()


func _redraw_pieces() -> void:
	if _top == null or not is_instance_valid(_top):
		return
	_top.queue_redraw()
	for v in _top.get_children():
		v.queue_redraw()
	for p in _chairs:
		p.queue_redraw()


## True if `local` (this node's coordinates) is on the table or its chairs.
func hit(local: Vector2) -> bool:
	var c := Vector2(0, -30 * s)
	var rx := (CafeArt.CHAIR_RX + 16.0 if chairs > 0 else CafeArt.TOP_RX + 10) * s
	var ry := 58.0 * s
	return pow((local.x - c.x) / rx, 2) + pow((local.y - c.y) / ry, 2) <= 1.0


## One piece of the table, drawn at its own floor spot (its position).
class _Piece extends Node2D:
	var table: CafeTable
	var kind := ""
	var angle := 0.0

	func _init(t: CafeTable, k: String, a: float) -> void:
		table = t
		kind = k
		angle = a

	func _draw() -> void:
		var s := table.s
		var lift := Vector2(0, -14 * s) if table.lifted else Vector2.ZERO
		match kind:
			"top":
				CafeArt.draw_table_top(self, lift, s, CafeArt.TINT.get(table.color, Color.WHITE))
			"vase":
				CafeArt.draw_vase(self, lift + Vector2(0, -CafeArt.TOP_HEIGHT * s), s, table.flowers)
			"chair":
				CafeArt.draw_chair(self, lift, s, angle)
