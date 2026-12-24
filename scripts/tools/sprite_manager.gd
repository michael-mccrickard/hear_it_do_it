extends Node
## Sprite Manager (scenes/tools/sprite_manager.tscn; the dashboard's Tools
## row, or open it and press F6).
##   HEADS, BODIES, FULL, PROPS: a viewer. Click a sprite (or use the
##       up/down arrows) to see it big. Read straight from the folders.
##   HEAD ON BODY: pick a body and a head; the arrow keys move the head
##       (Shift: 10 px) and +/- size it (Shift: 5%), for that head on that
##       body. A head with no spot of its own on a body uses the Neutral
##       head's there (NPC_Data.head_offset), so placing Neutral places them
##       all; bodies with neither are red. ALL HEADS gives every head this
##       one's spot and size on this body. The button is a toggle: press it
##       again to go back to the view it was turned on from.
##   PROP ON BODY (also a toggle): pick a body, a prop and a face; the arrow
##       keys and +/- work as for heads.
##       Held props (art/props) go in the hand. HAND SPOT moves the body's
##       hand spot, shared by every prop (prop_offsets); THIS PROP ONLY gives
##       the prop its own fit there (prop_fits), and sizes it. Give and
##       Accept are red until their hand spot is set.
##       Worn props (art/props/worn) sit on the head and follow it onto every
##       body (worn_fits): place one on Neutral and the other front faces use
##       it, at the same size and against the top of each head; profile heads
##       use ProfileSilent's. SET DEFAULT makes the shown one's width and place
##       the start for the NPC's others (worn_default). Faces with none of
##       these are red.
##       On an NPC drawn whole they're fitted pose by pose.
##       BEHIND draws it under the NPC; CLEAR FIT drops the prop's own fit.
##   CLOTHES (also a toggle): says where the clothes are, for coloring them in
##       the game (Outfit; NPC_Data.clothes). Pick TOP or BOTTOM and click
##       each piece of it on the figure: it fills up to the lines, red for the
##       top, blue for the bottom. Click a filled piece to take it off.
##       On clothes drawn black the thin white fold lines are colored over;
##       if fingers or shoelaces get taken for folds, right-click them
##       (right-click the ring to undo). Bodies with no clothes yet are red.
## In the head and prop views the arrows go by where the mouse is: over a list, up and
## down pick the next or previous item (left and right do nothing); anywhere
## else they move the head or prop.
## Only SAVE (or Ctrl/Cmd+S) writes anything: data/npc/<name>.tres, the head
## and prop spots and sizes and the clothes, plus any sprites new in the folders, with the standard
## poses they make possible. Switching NPC or Esc asks first if changes aren't
## saved.

const KINDS := ["head", "body", "full", "prop"]
const KIND_TEXT := {"head": "HEADS", "body": "BODIES", "full": "FULL", "prop": "PROPS"}
const LAYER := 9  # over the game's HUD and captions, under the dashboard (11)
const PREVIEW := Rect2(390, 16, 874, 640)
const MARGIN := 12.0
const FIT := "fit"  # the HEAD ON BODY view (_kind)
const PROP_FIT := "propfit"  # the PROP ON BODY view
const CLOTHES := "clothes"  # the CLOTHES view
const TOGGLES := [FIT, PROP_FIT, CLOTHES]
const CLOTHES_COLORS := {"top": Color("e2463c"), "bottom": Color("3f74d8")}
const HAND_POSES := ["Give", "Accept"]  # the bodies that need a hand spot
const FACES_X := 1084.0  # PROP ON BODY's face list, over the preview's right side
const NOT_PLACED := Color(1.0, 0.45, 0.4)
const ARROWS := {KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN}

var _npc := ""
var _kind := "head"
## What was last picked by hand, returned to after an NPC that lacks it.
var _want_kind := "head"
var _want_pose := "Neutral"
var _back_kind := "head"  # the view a toggle goes back to when turned off
var _head := "Neutral"  # the head in HEAD ON BODY and PROP ON BODY
var _prop := ""  # the prop in PROP ON BODY, as listed: "x.png" or "worn/x.png"
var _hand_mode := false  # moving the hand spot (true) or the prop's own fit
## The body's hand spot before this prop started moving it (null: not set).
var _hand_before: Variant = null
## The NPC as shown: sprites from the folders, and a copy of the saved head
## and prop spots and sizes, so unsaved changes never reach the game.
var _data: NPC_Data
var _part := "top"  # the garment CLOTHES clicks go to
var _clothes_made := {}  # Outfit.build's result for the shown pose ({}: none)
var _dirty := false
var _after_ask: Callable  # what the unsaved-changes question was holding up
var _sprites := {}  # kind -> {pose or prop name -> path}

var _npc_menu: OptionButton
var _kind_buttons := {}
var _list: ItemList
var _preview: TextureRect
var _info: Label
var _message: Label
var _head_list: ItemList
var _all_heads: Button
var _fig: Node2D
var _fig_body: Sprite2D
var _fig_head: Sprite2D
var _fig_prop: Sprite2D
var _prop_list: ItemList
var _prop_buttons: Control  # HAND SPOT ... CLEAR FIT
var _hand_btn: Button
var _own_btn: Button
var _default_btn: Button
var _behind_btn: Button
var _clear_btn: Button
var _ask: ConfirmationDialog
var _preview_bg: ColorRect
var _clothes_buttons: Control  # TOP, BOTTOM, CLEAR
var _part_buttons := {}
var _clear_clothes_btn: Button
var _marks: Node2D  # the seeds and keep points, drawn on the figure


func _ready() -> void:
	_build_ui()
	_sprites["prop"] = {}
	for dir in ["", "worn/"]:
		for f in DirAccess.get_files_at(NPC_Data.PROPS_DIR + dir):
			if f.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp"]:
				_sprites["prop"][dir + f] = NPC_Data.PROPS_DIR + dir + f
	var names := NPC_Data.npc_names()
	for n in names:
		_npc_menu.add_item(n)
	var first := maxi(names.find("man1"), 0)
	_npc_menu.select(first)
	_show_npc(names[first])


func _show_npc(npc: String) -> void:
	_npc = npc
	_dirty = false
	_data = NPC_Data.new()
	_data.refresh_sprites(npc)
	var saved := NPC_Data.for_npc(npc)
	if saved:
		_data.head_offsets = saved.head_offsets.duplicate(true)
		_data.head_scales = saved.head_scales.duplicate(true)
		_data.prop_offsets = saved.prop_offsets.duplicate(true)
		_data.prop_fits = saved.prop_fits.duplicate(true)
		_data.worn_fits = saved.worn_fits.duplicate(true)
		_data.worn_default = saved.worn_default.duplicate(true)
		_data.flipped_props = saved.flipped_props
		_data.clothes = saved.clothes.duplicate(true)
	_sprites["head"] = _data.head_sprites
	_sprites["body"] = _data.body_sprites
	_sprites["full"] = _data.full_sprites
	for k in KINDS:
		_kind_buttons[k].text = "%s (%d)" % [KIND_TEXT[k], _sprites[k].size()]
		_kind_buttons[k].disabled = _sprites[k].is_empty()
	var can_fit := not (_data.head_sprites.is_empty() or _data.body_sprites.is_empty())
	_kind_buttons[FIT].disabled = not can_fit
	var new_art := _new_art(saved)
	_message.text = "" if new_art.is_empty() else "New art the game doesn't have yet (SAVE adds it): " + ", ".join(new_art)
	var has_want := true
	if _want_kind == FIT:
		has_want = can_fit
	elif not _want_kind in TOGGLES:
		has_want = not _sprites[_want_kind].is_empty()
	_show_kind(_want_kind if has_want else "full")


## Sprites in the folders that the saved data file doesn't list.
func _new_art(saved: NPC_Data) -> PackedStringArray:
	var out := PackedStringArray()
	var lists := {} if saved == null else {"head": saved.head_sprites, "body": saved.body_sprites, "full": saved.full_sprites}
	for k in ["head", "body", "full"]:
		for pose in _sprites[k]:
			if not lists.get(k, {}).has(pose):
				out.append("%s %s" % [k, pose])
	return out


func _on_kind_pressed(kind: String) -> void:
	if _kind == PROP_FIT:
		_drop_hand_changes()
	_want_kind = kind
	_show_kind(kind)


func _on_toggle_pressed(kind: String) -> void:
	if _kind_buttons[kind].button_pressed:
		if not _want_kind in TOGGLES:
			_back_kind = _want_kind
		_on_kind_pressed(kind)
	else:
		_on_kind_pressed(_back_kind)


func _on_sprite_picked(i: int) -> void:
	if _kind == PROP_FIT and _list.get_item_text(i) != _want_pose:
		_drop_hand_changes()
	if _kind != "prop":
		_want_pose = _list.get_item_text(i)
	if _kind == PROP_FIT:
		_pick_hand_mode()
	_show_sprite(i)


## Lists a kind's sprites, on the last picked pose if it has it (to compare
## one pose across NPCs), else on Neutral, else on the first.
func _show_kind(kind: String) -> void:
	_kind = kind
	for k in _kind_buttons:
		_kind_buttons[k].set_pressed_no_signal(k == kind)
	var fit := kind in TOGGLES
	var props := kind == PROP_FIT
	var clothes := kind == CLOTHES
	_fig.visible = fit
	_preview.visible = not fit
	_fig_prop.visible = props
	_prop_list.visible = props
	_prop_buttons.visible = props
	_clothes_buttons.visible = clothes
	_marks.visible = clothes
	_head_list.visible = fit and not clothes and not _data.head_sprites.is_empty()
	_head_list.position = Vector2(FACES_X, 24) if props else Vector2(199, 176)
	_head_list.size = Vector2(172, 624) if props else Vector2(175, 480)
	_all_heads.visible = not props and not clothes
	_all_heads.disabled = not fit
	_list.size = Vector2(358, 480)
	if clothes:
		_list.size = Vector2(358, 440)
	elif fit:
		_list.size = Vector2(130, 440) if props else Vector2(175, 480)
	_list.fixed_icon_size = Vector2i(32, 32) if props else Vector2i(56, 56)
	_list.add_theme_font_size_override("font_size", 12 if props else 16)
	var listed := _figure_kind() if fit else kind
	_fill(_list, listed)
	var names: Array = _sprites[listed].keys()
	names.sort()
	if names.is_empty():
		_preview.texture = null
		_info.text = "No %s sprites for %s" % [kind, _npc]
		return
	var i := names.find(_want_pose)
	if i < 0:
		i = maxi(names.find("Neutral"), 0)
	_list.select(i)
	_list.ensure_current_is_visible()
	_list.grab_focus()
	if fit and not _data.head_sprites.is_empty():
		_fill(_head_list, "head")
		var heads: Array = _data.head_sprites.keys()
		heads.sort()
		var h := maxi(heads.find(_head if _head in heads else "Neutral"), 0)
		_head = heads[h]
		_head_list.select(h)
		_head_list.ensure_current_is_visible()
	if props:
		_show_props()
		_pick_hand_mode()
	if fit:
		_frame_fig()
	_show_sprite(i)


func _fill(list: ItemList, kind: String) -> void:
	list.clear()
	var names: Array = _sprites[kind].keys()
	names.sort()
	for n in names:
		list.add_item(n, _texture(_sprites[kind][n]))


func _show_sprite(i: int) -> void:
	if _kind == FIT:
		_show_fit()
		return
	if _kind == PROP_FIT:
		_show_prop_fit()
		return
	if _kind == CLOTHES:
		_message.text = ""
		_show_clothes()
		return
	var path: String = _sprites[_kind][_list.get_item_text(i)]
	var tex := _texture(path)
	_preview.texture = tex
	var px := "%d x %d px" % [tex.get_width(), tex.get_height()] if tex else "can't be read"
	_info.text = "%s     %s" % [path.trim_prefix("res://"), px]


# --- head on body ---------------------------------------------------------------

func _body() -> String:
	return _list.get_item_text(_list.get_selected_items()[0])


## What a figure is drawn from: "body" (with a head), or "full" for an NPC
## drawn whole.
func _figure_kind() -> String:
	return "full" if _data.body_sprites.is_empty() or _data.head_sprites.is_empty() else "body"


## Sizes the preview for this NPC so the Neutral head fits on every body (one
## size for all its poses, and it doesn't change while a head moves).
func _frame_fig() -> void:
	var half := Vector2.ZERO  # of the biggest body canvas
	var top := 0.0
	var figures: Dictionary = _sprites[_figure_kind()]
	var head: Texture2D = null
	if _figure_kind() == "body":
		head = _texture(_data.head_sprites.get("Neutral", _data.head_sprites[_head]))
	for b in figures:
		half = half.max(_texture(figures[b]).get_size() / 2.0)
		if head:
			top = maxf(top, head.get_height() * _data.head_scale("Neutral", b) / 2.0 - _data.head_offset("Neutral", b).y)
	top = maxf(top, half.y)
	var area := PREVIEW
	if _kind == PROP_FIT:
		top *= 1.15  # room for a hat
		if head:
			area.size.x = FACES_X - PREVIEW.position.x
	var room := area.size - Vector2.ONE * MARGIN * 2.0
	var z := minf(room.x / (half.x * 2.0), room.y / (top + half.y))
	_fig.scale = Vector2.ONE * z
	_fig.position = area.get_center() + Vector2(0, (top - half.y) / 2.0 * z)


func _draw_figure() -> void:
	var body := _body()
	_fig_body.material = null
	_fig_body.texture = _texture(_sprites[_figure_kind()][body])
	_fig_head.visible = _figure_kind() == "body"
	if _fig_head.visible:
		_fig_head.texture = _texture(_data.head_sprites[_head])
		_fig_head.position = _data.head_offset(_head, body)
		_fig_head.scale = Vector2.ONE * _data.head_scale(_head, body)


## Colors a list's items red where `placed` (item text -> bool) is false.
func _mark(list: ItemList, placed: Callable) -> void:
	for i in list.item_count:
		list.set_item_custom_fg_color(i, list.get_theme_color("font_selected_color" if list.is_selected(i) else "font_color")
			if placed.call(list.get_item_text(i)) else NOT_PLACED)


func _show_fit() -> void:
	var body := _body()
	_draw_figure()
	_mark(_list, func(b): return _data.has_head_offset(_head, b) or _data.has_head_offset("Neutral", b))
	_mark(_head_list, func(_h): return true)
	var note := ""
	if not _data.has_head_offset(_head, body):
		note = "     using the Neutral head's spot" if _data.has_head_offset("Neutral", body) else "     NOT PLACED on this body yet"
	_info.text = "%s on %s     at (%d, %d), size %.3f%s%s" % [_head, body, roundi(_fig_head.position.x),
		roundi(_fig_head.position.y), _fig_head.scale.x, note, "     UNSAVED" if _dirty else ""]


func _change_head(move: Vector2, factor: float) -> void:
	var body := _body()
	_data.set_head_offset(_head, body, _fig_head.position + move)
	if factor != 1.0:
		_data.set_head_scale(_head, body, _fig_head.scale.x * factor)
	_dirty = true
	_message.text = ""
	_show_fit()


func _same_for_all_heads() -> void:
	var body := _body()
	for h in _data.head_sprites:
		_data.set_head_offset(h, body, _fig_head.position)
		_data.set_head_scale(h, body, _fig_head.scale.x)
	_dirty = true
	_message.text = "Every head now has this spot and size on %s." % body
	_show_fit()


# --- prop on body ---------------------------------------------------------------

func _show_props() -> void:
	if _prop_list.item_count == 0:
		# The worn ones first, being few.
		var names: Array = _sprites["prop"].keys()
		names.sort_custom(func(a, b): return a < b if _is_worn(a) == _is_worn(b) else _is_worn(a))
		for n in names:
			var i := _prop_list.add_item(n.get_file().get_basename(), _texture(_sprites["prop"][n]))
			_prop_list.set_item_metadata(i, n)
		_prop = names[0]
	for i in _prop_list.item_count:
		if _prop_list.get_item_metadata(i) == _prop:
			_prop_list.select(i)


func _is_worn(prop: String) -> bool:
	return prop.begins_with("worn/")


func _prop_key() -> String:
	return _prop.get_file().get_basename()


## Whether the prop sits on the head (worn, and the NPC has heads).
func _on_head() -> bool:
	return _is_worn(_prop) and _figure_kind() == "body"


func _prop_tex() -> Texture2D:
	return _texture(_sprites["prop"][_prop])


func _has_own_fit() -> bool:
	if _on_head():
		return _data.worn_fits.get(_prop_key(), {}).has(_head)
	return _data.has_prop_fit(_prop_key(), _body())


## After picking a body or prop: HAND SPOT for a held prop on Give or Accept
## with no fit of its own there, else THIS PROP ONLY.
func _pick_hand_mode() -> void:
	_hand_before = _data.prop_offsets.get(_body())
	_hand_mode = not _is_worn(_prop) and _body() in HAND_POSES and not _has_own_fit()


## Another prop, body or view was picked: a hand spot moved but not saved goes
## back to the saved one, so it can't slip into a later SAVE. Heads and props'
## own fits are kept.
func _drop_hand_changes() -> void:
	_message.text = ""
	var saved := NPC_Data.for_npc(_npc)
	if saved == null:
		saved = NPC_Data.new()
	if _data.prop_offsets == saved.prop_offsets:
		return
	_data.prop_offsets = saved.prop_offsets.duplicate(true)
	_message.text = "Hand spot put back: the move wasn't saved."
	_dirty = false
	for part in ["head_offsets", "head_scales", "prop_fits", "worn_fits", "worn_default", "clothes"]:
		if _data.get(part) != saved.get(part):
			_dirty = true


## HAND SPOT / THIS PROP ONLY clicked. If the hand spot was just moved with
## this prop, THIS PROP ONLY means the move was for the prop: the prop keeps
## it as its own fit and the hand spot goes back. (Not if the spot had never
## been set, or the prop already has its own fit.)
func _set_hand_mode(on: bool) -> void:
	_message.text = ""
	var body := _body()
	if not on and _hand_mode and _hand_before != null and _data.prop_offsets[body] != _hand_before and not _has_own_fit():
		var fit := _shown_fit()
		_data.set_prop_fit(_prop_key(), body, fit[0], fit[1], fit[2])
		_data.prop_offsets[body] = _hand_before
		_message.text = "Moved %s only. The hand spot is back at (%d, %d)." % [_prop_key(), roundi(_hand_before.x), roundi(_hand_before.y)]
	_hand_mode = on
	_hand_before = _data.prop_offsets.get(body)
	_show_prop_fit()


## The body's hand spot. Give and Accept each start from the other's while
## they have none (still red: it's only a head start, not saved).
func _hand_spot() -> Vector2:
	var body := _body()
	if body in HAND_POSES and not _data.prop_offsets.has(body):
		return _data.prop_offset(HAND_POSES[1 - HAND_POSES.find(body)])
	return _data.prop_offset(body)


## The shown prop's [center, height, layer] in the body's pixels, the height as
## a fraction of the body sprite's.
func _shown_fit() -> Array:
	if _on_head():
		var worn := _data.worn_place(_prop_key(), _prop_tex(), _head, _body())
		worn[1] /= _fig_body.texture.get_height()
		return worn
	var fit := _data.prop_fit(_prop_key(), _body())
	if _hand_mode or not (_is_worn(_prop) or _has_own_fit()):
		fit[0] = _hand_spot()
	elif _is_worn(_prop) and not _data.prop_fits.get(_prop_key(), {}).has(NPC_Data.base_pose(_body())) and not _has_own_fit():
		fit[0] = Vector2(0, _fig_body.texture.get_height() * -0.45)  # starts near the top of the head
	return fit


func _show_prop_fit() -> void:
	var body := _body()
	_draw_figure()
	var fit := _shown_fit()
	_fig_prop.texture = _prop_tex()
	_fig_prop.flip_h = _data.is_flipped(_prop_key())
	_fig_prop.position = fit[0]
	_fig_prop.scale = Vector2.ONE * (fit[1] * _fig_body.texture.get_height() / _fig_prop.texture.get_height())
	_fig.move_child(_fig_prop, 0 if fit[2] == "behind" else -1)

	_hand_btn.visible = not _on_head()
	_default_btn.visible = _on_head()
	_hand_btn.disabled = _is_worn(_prop)
	_hand_btn.set_pressed_no_signal(_hand_mode)
	_own_btn.set_pressed_no_signal(not _hand_mode)
	_behind_btn.disabled = _hand_mode
	_behind_btn.set_pressed_no_signal(fit[2] == "behind")
	_clear_btn.disabled = not _has_own_fit()
	var whole := _figure_kind() == "full"
	_mark(_list, func(b): return whole or _is_worn(_prop) or not b in HAND_POSES or _data.prop_offsets.has(b))
	_mark(_head_list, func(h): return not _on_head() or _worn_placed(h))

	var what := "%s on %s" % [_prop_key(), _head if _on_head() else body]
	var note := ""
	if _hand_mode:
		what = "HAND SPOT on %s (every prop)" % body
		if not _data.prop_offsets.has(body):
			var other: String = HAND_POSES[1 - HAND_POSES.find(body)] if body in HAND_POSES else ""
			note = "     NOT SET yet" + (": starting from %s's" % other if _data.prop_offsets.has(other) else "")
	elif _on_head():
		var from := _data.worn_source(_prop_key(), _head)
		if not _worn_placed(_head):
			note = "     NOT PLACED on this head yet"
		elif from == "":
			note = "     using the default"
		elif from != _head:
			note = "     using the %s head's fit" % from
	elif not _has_own_fit():
		if _data.prop_fits.get(_prop_key(), {}).has(NPC_Data.base_pose(body)):
			note = "     using %s's fit" % NPC_Data.base_pose(body)
		elif not _is_worn(_prop) and _data.prop_offsets.has(body):
			note = "     using the hand spot"
		else:
			note = "     NOT PLACED here yet"
	var size := "" if _hand_mode else ", size %.3f, %s" % [fit[1], fit[2]]
	if _fig_prop.flip_h:
		size += ", flipped"
	_info.text = "%s     at (%d, %d)%s%s%s" % [what, roundi(fit[0].x), roundi(fit[0].y), size, note, "     UNSAVED" if _dirty else ""]


## Whether the worn prop has a fit, or the NPC a default, made for this kind of
## head: a profile head isn't placed by the Neutral one's.
func _worn_placed(head: String) -> bool:
	var from := _data.worn_source(_prop_key(), head)
	if from == "":
		from = _data._worn_head(_data.worn_default, head)
	return from != "" and head.begins_with("Profile") == from.begins_with("Profile")


## Moves or sizes the shown prop, or puts it in another layer ("" keeps it).
func _change_prop(move: Vector2, factor := 1.0, to_layer := "") -> void:
	_message.text = ""
	if _hand_mode:
		if factor != 1.0:
			_message.text = "The hand spot has no size. THIS PROP ONLY sizes this prop here."
			return
		_data.prop_offsets[_body()] = _hand_spot() + move
	else:
		var fit := _shown_fit()
		var layer: String = fit[2] if to_layer == "" else to_layer
		if _on_head():
			var own := _data.worn_fit_at(_head, _body(), fit[0] + move, fit[1] * factor * _fig_body.texture.get_height())
			_data.set_worn_fit(_prop_key(), _head, own[0], own[1], layer)
		else:
			_data.set_prop_fit(_prop_key(), _body(), fit[0] + move, fit[1] * factor, layer)
	_dirty = true
	_show_prop_fit()


func _set_default() -> void:
	var tex := _prop_tex()
	_data.set_worn_default(_head, _body(), _fig_prop.position, _fig_prop.scale.x * tex.get_width())
	_dirty = true
	_message.text = "%s's other worn props now start at this size and place on %s." % [_npc, "the profile heads" if _head.begins_with("Profile") else "the front faces"]
	_show_prop_fit()


func _clear_fit() -> void:
	var fits := _data.worn_fits if _on_head() else _data.prop_fits
	fits[_prop_key()].erase(_head if _on_head() else _body())
	if fits[_prop_key()].is_empty():
		fits.erase(_prop_key())
	_dirty = true
	_message.text = ""
	_pick_hand_mode()
	_show_prop_fit()


# --- clothes --------------------------------------------------------------------

func _clothes_key() -> String:
	return NPC_Data.clothes_key(_body(), _figure_kind() == "full")


func _clothes_here() -> Dictionary:
	return _data.clothes_for(_body(), _figure_kind() == "full")


func _show_clothes() -> void:
	_draw_figure()
	var here := _clothes_here()
	_clothes_made = {}
	if not here.is_empty():
		_clothes_made = Outfit.build(_fig_body.texture.get_image(), here)
		_fig_body.material = Outfit.make_material(_clothes_made, CLOTHES_COLORS["top"], CLOTHES_COLORS["bottom"])
	_marks.queue_redraw()
	for p in _part_buttons:
		_part_buttons[p].set_pressed_no_signal(p == _part)
	_clear_clothes_btn.disabled = here.get(_part, []).is_empty()
	var full := _figure_kind() == "full"
	_mark(_list, func(b): return not _data.clothes_for(b, full).is_empty())
	var note := "     no clothes yet: click them on the figure"
	if not here.is_empty():
		note = "     top: %d seeds, bottom: %d" % [here.get("top", []).size(), here.get("bottom", []).size()]
		if not _data.clothes.has(_clothes_key()):
			note += "     using %s's" % NPC_Data.base_pose(_body())
	_info.text = "Clothes on %s%s%s" % [_body(), note, "     UNSAVED" if _dirty else ""]


func _draw_marks() -> void:
	var here := _clothes_here()
	var px := 1.0 / _fig.scale.x  # a screen pixel
	for p in Outfit.PARTS:
		for at: Vector2 in here.get(p, []):
			_marks.draw_circle(at, 5.0 * px, Color.BLACK)
			_marks.draw_circle(at, 3.5 * px, Color.WHITE)
	for at: Vector2 in here.get("keep", []):
		_marks.draw_arc(at, Outfit.KEEP * _fig_body.texture.get_height(), 0.0, TAU, 32, Color(1.0, 0.55, 0.1), 2.5 * px)


## Which garment of `made` (Outfit.build) is at `at`, or "".
func _part_at(made: Dictionary, at: Vector2) -> String:
	if made.is_empty():
		return ""
	var mask: Image = made["mask"].get_image()
	var size := _fig_body.texture.get_size()
	var c := mask.get_pixelv(Vector2i((at + size / 2.0) / size * Vector2(mask.get_size())))
	return "top" if c.r > 0.5 else ("bottom" if c.g > 0.5 else "")


## A click on the figure, `at` from its center: fills the piece there as part
## of TOP or BOTTOM, or takes it off if it's already in it. `keep`: adds or
## takes off a keep point instead.
func _click_clothes(at: Vector2, keep: bool) -> void:
	var tex := _fig_body.texture
	if not Rect2(-tex.get_size() / 2.0, tex.get_size()).has_point(at):
		return
	_message.text = ""
	var img := tex.get_image()
	if img.get_pixelv(Vector2i(at + tex.get_size() / 2.0)).a < 0.5:
		return
	at = at.round()
	var next := _clothes_here().duplicate(true)
	if keep:
		var points: Array = next.get("keep", [])
		var near := points.filter(func(k): return k.distance_to(at) <= Outfit.KEEP * tex.get_height())
		if near.is_empty():
			points.append(at)
		else:
			points.erase(near[0])
		next["keep"] = points
	else:
		var was := _part_at(_clothes_made, at)
		if was != "":  # off whichever garment has it
			next[was] = next[was].filter(func(s): return _part_at(Outfit.build(img, {was: [s], "keep": next.get("keep", [])}), at) == "")
		if was != _part:
			var spots: Array = next.get(_part, [])
			if not spots.is_empty() and Outfit.is_dark(img, spots[0]) != Outfit.is_dark(img, at):
				_message.text = "The rest of the %s is drawn %s: a garment has to be all one or the other." % [_part, "black" if Outfit.is_dark(img, spots[0]) else "white"]
				return
			spots.append(at)
			next[_part] = spots
			if _part_at(Outfit.build(img, next), at) != _part:
				_message.text = "That's on a line, or right at an edge. Click inside the piece."
				return
	_set_clothes(next)


func _set_clothes(next: Dictionary) -> void:
	for k in next.keys():
		if next[k].is_empty():
			next.erase(k)
	if next.is_empty():
		_data.clothes.erase(_clothes_key())
	else:
		_data.clothes[_clothes_key()] = next
	_dirty = true
	_show_clothes()


func _clear_clothes() -> void:
	var next := _clothes_here().duplicate(true)
	next.erase(_part)
	if not (next.has("top") or next.has("bottom")):
		next = {}
	_message.text = ""
	_set_clothes(next)


# --- saving ---------------------------------------------------------------------

## Writes the NPC's data file. False (and nothing lost on screen) if it fails.
func _save() -> bool:
	var saved := NPC_Data.for_npc(_npc)
	var new_art := _new_art(saved)
	if saved == null:
		saved = NPC_Data.new()
		saved.tier = "main" if not _data.body_sprites.is_empty() else "extra"
		NPC_Data._cache[_npc] = saved
	saved.refresh_sprites(_npc)
	saved.head_offsets = _data.head_offsets.duplicate(true)
	saved.head_scales = _data.head_scales.duplicate(true)
	saved.prop_offsets = _data.prop_offsets.duplicate(true)
	saved.prop_fits = _data.prop_fits.duplicate(true)
	saved.worn_fits = _data.worn_fits.duplicate(true)
	saved.worn_default = _data.worn_default.duplicate(true)
	saved.clothes = _data.clothes.duplicate(true)
	var new_poses := saved.missing_poses(true)
	saved.fill_standard_poses()
	var path := NPC_Data.DATA_DIR + _npc + ".tres"
	var err := ResourceSaver.save(saved, path)
	if err != OK:
		_message.text = "Couldn't save %s (error %d)" % [path, err]
		return false
	_dirty = false
	_message.text = "Saved " + path.trim_prefix("res://")
	if not new_art.is_empty():
		_message.text += "     new art: " + ", ".join(new_art)
	if not new_poses.is_empty():
		var made := PackedStringArray()
		for p in new_poses:
			made.append("%s (%s)" % [p, " + ".join(saved.poses[p].slice(0, 2).filter(func(x): return x != ""))])
		_message.text += "     new poses: " + ", ".join(made)
	if _kind == FIT:
		_show_fit()
	elif _kind == PROP_FIT:
		_hand_before = _data.prop_offsets.get(_body())  # a saved spot is meant
		_show_prop_fit()
	elif _kind == CLOTHES:
		_show_clothes()
	return true


## Does `next` now, or after asking if there are unsaved changes.
func _leave_npc(next: Callable) -> void:
	if not _dirty:
		next.call()
		return
	_after_ask = next
	_ask.dialog_text = "Save the changes for %s?" % _npc
	_ask.popup_centered()


func _on_npc_picked(i: int) -> void:
	var npc := _npc_menu.get_item_text(i)
	# The menu stays on the current NPC unless the switch goes ahead.
	for n in _npc_menu.item_count:
		if _npc_menu.get_item_text(n) == _npc:
			_npc_menu.select(n)
	_leave_npc(func():
		_npc_menu.select(i)
		_show_npc(npc))


# --- the rest -------------------------------------------------------------------

## The sprite, straight from the file if Godot hasn't imported it yet.
func _texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	return ImageTexture.create_from_image(img) if img else null


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = LAYER
	add_child(layer)
	_add_rect(layer, Rect2(0, 0, 1280, 720), Color(0.16, 0.17, 0.19))
	_preview_bg = _add_rect(layer, PREVIEW, Color(0.93, 0.92, 0.88))

	_npc_menu = OptionButton.new()
	_npc_menu.position = Vector2(16, 16)
	_npc_menu.size = Vector2(358, 34)
	_npc_menu.item_selected.connect(_on_npc_picked)
	layer.add_child(_npc_menu)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.position = Vector2(16, 60)
	grid.size = Vector2(358, 0)
	layer.add_child(grid)
	var group := ButtonGroup.new()
	for k in KINDS:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_kind_pressed.bind(k))
		grid.add_child(b)
		_kind_buttons[k] = b
	for spec in [[FIT, "HEAD ON BODY", 16], [PROP_FIT, "PROP ON BODY", 142], [CLOTHES, "CLOTHES", 268]]:
		var t := _button(layer, spec[1], Rect2(spec[2], 134, 120 if spec[0] != CLOTHES else 106, 31), _on_toggle_pressed.bind(spec[0]))
		t.add_theme_font_size_override("font_size", 14)
		t.toggle_mode = true
		_kind_buttons[spec[0]] = t

	_list = ItemList.new()
	_list.position = Vector2(16, 176)
	_list.size = Vector2(358, 480)
	_list.fixed_icon_size = Vector2i(56, 56)
	_list.item_selected.connect(_on_sprite_picked)
	layer.add_child(_list)
	_head_list = ItemList.new()
	var panel := StyleBoxFlat.new()  # solid: PROP ON BODY puts it over the preview
	panel.bg_color = Color(0.11, 0.12, 0.13)
	panel.set_content_margin_all(4)
	_head_list.add_theme_stylebox_override("panel", panel)
	_head_list.fixed_icon_size = Vector2i(56, 56)
	_head_list.item_selected.connect(func(i):
		_head = _head_list.get_item_text(i)
		_show_sprite(0))
	_prop_list = ItemList.new()
	_prop_list.position = Vector2(152, 176)
	_prop_list.size = Vector2(222, 440)
	_prop_list.fixed_icon_size = Vector2i(40, 40)
	_prop_list.add_theme_font_size_override("font_size", 12)
	_prop_list.item_selected.connect(func(i):
		if _prop != _prop_list.get_item_metadata(i):
			_prop = _prop_list.get_item_metadata(i)
			_drop_hand_changes()
		_pick_hand_mode()
		_show_prop_fit())
	layer.add_child(_prop_list)
	_all_heads = _button(layer, "ALL HEADS", Rect2(16, 670, 175, 34), _same_for_all_heads)
	_all_heads.tooltip_text = "Give every head this one's spot and size on this body"
	_button(layer, "SAVE", Rect2(199, 670, 175, 34), _save)

	_prop_buttons = Control.new()
	_prop_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_prop_buttons)
	_hand_btn = _button(_prop_buttons, "HAND SPOT", Rect2(16, 626, 175, 34), _set_hand_mode.bind(true))
	_hand_btn.tooltip_text = "Move this body's hand spot, for every held prop"
	_default_btn = _button(_prop_buttons, "SET DEFAULT", Rect2(16, 626, 175, 34), _set_default)
	_default_btn.tooltip_text = "Start this NPC's other worn props at this size and place"
	_own_btn = _button(_prop_buttons, "THIS PROP ONLY", Rect2(199, 626, 175, 34), _set_hand_mode.bind(false))
	_behind_btn = _button(_prop_buttons, "BEHIND", Rect2(16, 670, 80, 34),
		func(): _change_prop(Vector2.ZERO, 1.0, "behind" if _behind_btn.button_pressed else "front"))
	_behind_btn.tooltip_text = "Draw the prop under the NPC"
	_clear_btn = _button(_prop_buttons, "CLEAR FIT", Rect2(102, 670, 89, 34), _clear_fit)
	_clear_btn.tooltip_text = "Drop this prop's own fit here"
	for b in [_hand_btn, _own_btn, _behind_btn]:
		b.toggle_mode = true
	for b in [_hand_btn, _own_btn]:  # yellow text on the one that's on
		b.add_theme_color_override("font_pressed_color", Color.YELLOW)
		b.add_theme_color_override("font_hover_pressed_color", Color.YELLOW)

	_clothes_buttons = Control.new()
	_clothes_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_clothes_buttons)
	for spec in [["top", "TOP", 16], ["bottom", "BOTTOM", 199]]:
		var b := _button(_clothes_buttons, spec[1], Rect2(spec[2], 626, 175, 34), func():
			_part = spec[0]
			_message.text = ""
			_show_clothes())
		b.toggle_mode = true
		b.tooltip_text = "Clicks on the figure go to the %s" % spec[0]
		for c in ["font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(c, CLOTHES_COLORS[spec[0]].lightened(0.35))
		_part_buttons[spec[0]] = b
	_clear_clothes_btn = _button(_clothes_buttons, "CLEAR", Rect2(16, 670, 175, 34), _clear_clothes)
	_clear_clothes_btn.tooltip_text = "Take off the whole garment (TOP or BOTTOM) on this body"

	_preview = TextureRect.new()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.position = PREVIEW.position + Vector2.ONE * MARGIN
	_preview.size = PREVIEW.size - Vector2.ONE * MARGIN * 2.0
	layer.add_child(_preview)
	_fig = Node2D.new()
	layer.add_child(_fig)
	_fig_body = Sprite2D.new()
	_fig.add_child(_fig_body)
	_fig_head = Sprite2D.new()
	_fig.add_child(_fig_head)
	_fig_prop = Sprite2D.new()
	_fig.add_child(_fig_prop)
	_marks = Node2D.new()
	_marks.draw.connect(_draw_marks)
	_fig.add_child(_marks)
	layer.add_child(_head_list)  # over the figure, where PROP ON BODY puts it

	_info = Label.new()
	_info.position = Vector2(PREVIEW.position.x, 662)
	layer.add_child(_info)
	_message = Label.new()
	_message.position = Vector2(PREVIEW.position.x, 688)
	_message.size = Vector2(PREVIEW.size.x, 0)
	_message.clip_text = true  # a long list of new art is cut off, not spilled
	layer.add_child(_message)

	_ask = ConfirmationDialog.new()
	_ask.title = "Unsaved changes"
	_ask.ok_button_text = "Save"
	_ask.add_button("Don't save", true, "discard")
	_ask.confirmed.connect(func():
		if _save():
			_after_ask.call())
	_ask.custom_action.connect(func(_a):
		_ask.hide()
		_dirty = false
		_after_ask.call())
	add_child(_ask)


func _button(parent: Node, text: String, rect: Rect2, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.pressed.connect(on_pressed)
	parent.add_child(b)
	return b


func _add_rect(parent: Node, rect: Rect2, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = rect.position
	r.size = rect.size
	r.color = color
	parent.add_child(r)
	return r


func _input(event: InputEvent) -> void:
	if _kind == CLOTHES and event is InputEventMouseButton and event.pressed and not _ask.visible \
			and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] \
			and get_viewport().gui_get_hovered_control() == _preview_bg:
		get_viewport().set_input_as_handled()
		_click_clothes(_fig.transform.affine_inverse() * event.position, event.button_index == MOUSE_BUTTON_RIGHT)
		return
	if not (event is InputEventKey and event.pressed) or _ask.visible or _npc_menu.get_popup().visible:
		return
	var k: int = event.keycode
	if (k >= KEY_0 and k <= KEY_9) or (k >= KEY_KP_0 and k <= KEY_KP_9):
		get_viewport().set_input_as_handled()  # not the game's debug jumps
	elif k == KEY_ESCAPE and not event.echo:
		get_viewport().set_input_as_handled()
		_leave_npc(Dashboard.close_tool)
	elif k == KEY_S and (event.ctrl_pressed or event.meta_pressed):
		get_viewport().set_input_as_handled()
		if not event.echo:
			_save()
	elif _kind in TOGGLES and ARROWS.has(k):
		get_viewport().set_input_as_handled()
		var list := _list_under_mouse()
		if list == null:
			_change(ARROWS[k] * (10.0 if event.shift_pressed else 1.0), 1.0)
		elif k in [KEY_UP, KEY_DOWN]:
			_step_list(list, int(ARROWS[k].y))
	elif _kind in TOGGLES and k in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_MINUS, KEY_UNDERSCORE, KEY_KP_SUBTRACT]:
		get_viewport().set_input_as_handled()
		var f := 1.05 if event.shift_pressed else 1.01
		_change(Vector2.ZERO, f if k in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD] else 1.0 / f)


## The list the mouse is over, or null.
func _list_under_mouse() -> ItemList:
	for l in [_list, _prop_list, _head_list]:
		if l.is_visible_in_tree() and l.get_global_rect().has_point(l.get_global_mouse_position()):
			return l
	return null


## Picks the next (1) or previous (-1) item, as clicking it would.
func _step_list(list: ItemList, by: int) -> void:
	var picked := list.get_selected_items()
	var i := clampi((picked[0] if not picked.is_empty() else -1) + by, 0, list.item_count - 1)
	if not picked.is_empty() and i == picked[0]:
		return
	list.grab_focus()
	list.select(i)
	list.ensure_current_is_visible()
	list.item_selected.emit(i)


func _change(move: Vector2, factor: float) -> void:
	if _kind == CLOTHES:
		if move.y != 0.0:
			_step_list(_list, int(signf(move.y)))
	elif _kind == FIT:
		_change_head(move, factor)
	else:
		_change_prop(move, factor)
