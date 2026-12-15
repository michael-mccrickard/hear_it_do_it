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
## The spots the chairs go in (CafeArt.CHAIR_ORDER degrees); empty = the
## first `chairs` spots of CHAIR_ORDER. Setting it sets `chairs` to match.
var chair_angles: Array = []:
	set(v):
		chair_angles = v.duplicate()
		chairs = mini(v.size(), 6) if not v.is_empty() else chairs
		_rebuild()
## Food and drinks served on the table (Episode 6): [{item, size}, …],
## drawn on the top from the kitchen art, side by side.
var dishes: Array = []:
	set(v):
		dishes = v.duplicate()
		_redraw_pieces()
## A dish's height on the table at s = 1 (design px; a drink's is scaled by
## its size, DISH_SIZE), and how much of the table's width they spread over.
const DISH_HEIGHT := 26.0
const DISH_SIZE := {"small": 0.8, "big": 1.12}
const DISH_SPREAD := 0.62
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
		v.material = CafeArt.flower_material(flowers)
		_top.add_child(v)
	var angles: Array = chair_angles if not chair_angles.is_empty() else CafeArt.CHAIR_ORDER.slice(0, chairs)
	for a in angles:
		var p := _Piece.new(self, "chair", a)
		p.set_meta(HoverNames.META_ID, "name_chair")
		add_child(p)
		_chairs.append(p)
	_layout()


## Where each piece stands, and its hover area, for the current scale.
func _layout() -> void:
	if _top == null or not is_instance_valid(_top):
		return
	_top.position = Vector2.ZERO
	_top.set_meta(HoverNames.META_RECT, CafeArt.table_rect(s))
	for v in _top.get_children():
		var vr := CafeArt.vase_rect(s)
		vr.position.y -= CafeArt.TABLE_TOP_HEIGHT * s
		v.set_meta(HoverNames.META_RECT, vr)
	for p in _chairs:  # the chairs nudged in (CafeArt.CHAIR_NUDGE)
		var spot := CafeArt.chair_offset(p.angle, s) + CafeArt.chair_nudge(p.angle)
		# The node sits at its sort y (CafeArt.CHAIR_SORT_Y) and draws offset
		# back to its spot, so the y-sort draws the pieces in that order.
		p.position = Vector2(spot.x, CafeArt.CHAIR_SORT_Y.get(p.angle, spot.y))
		p.draw_offset = spot - p.position
		var r := CafeArt.chair_rect(p.angle, s)
		p.set_meta(HoverNames.META_RECT, Rect2(r.position + p.draw_offset, r.size))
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


## Dishes standing on a tabletop whose middle is `top`: side by side across
## DISH_SPREAD of its width, their feet a little in front of the middle.
static func draw_dishes(ci: CanvasItem, top: Vector2, s: float, list: Array) -> void:
	var n := list.size()
	var w := CafeArt.TABLE_WIDTH * s * DISH_SPREAD
	var slot := w / maxf(n, 1)
	for i in n:
		var d: Dictionary = list[i]
		var tex: Texture2D = Cafe6Art.item_texture(d.get("item", ""), "kitchen")
		if tex == null:
			continue
		var h: float = DISH_HEIGHT * s * DISH_SIZE.get(d.get("size", ""), 1.0)
		var foot := top + Vector2(-w / 2.0 + slot * (i + 0.5), 6.0 * s)
		var r := Cafe6Art.fit_rect(tex, Rect2(foot - Vector2(slot / 2.0, h), Vector2(slot, h)))
		r.position.y = foot.y - r.size.y  # standing on the table
		ci.draw_texture_rect(tex, r, false)


## One piece of the table, drawn at its own floor spot (its position).
class _Piece extends Node2D:
	var table: CafeTable
	var kind := ""
	var angle := 0.0
	var draw_offset := Vector2.ZERO  # from the node to where it's drawn (chairs)

	func _init(t: CafeTable, k: String, a: float) -> void:
		table = t
		kind = k
		angle = a
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # big art drawn small

	func _draw() -> void:
		var s := table.s
		var lift := Vector2(0, -14 * s) if table.lifted else Vector2.ZERO
		match kind:
			"top":
				CafeArt.draw_table_sprite(self, lift, s, CafeArt.TINT.get(table.color, Color.WHITE))
				if not table.dishes.is_empty():
					CafeTable.draw_dishes(self, lift + Vector2(0, -CafeArt.TABLE_TOP_HEIGHT * s), s, table.dishes)
			"vase":
				CafeArt.draw_vase_sprite(self, lift + Vector2(0, -CafeArt.TABLE_TOP_HEIGHT * s), s)
			"chair":
				CafeArt.draw_chair_sprite(self, lift + draw_offset, s, angle)
