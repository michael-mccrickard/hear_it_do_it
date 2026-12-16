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
## Only SAVE (or Ctrl/Cmd+S) writes anything: data/npc/<name>.tres, the head
## spots and sizes plus any sprites new in the folders, with the standard
## poses they make possible. Switching NPC or Esc asks first if head changes
## aren't saved.

const PROPS_DIR := "res://art/props"
const KINDS := ["head", "body", "full", "prop"]
const KIND_TEXT := {"head": "HEADS", "body": "BODIES", "full": "FULL", "prop": "PROPS"}
const LAYER := 9  # over the game's HUD and captions, under the dashboard (10)
const PREVIEW := Rect2(390, 16, 874, 640)
const MARGIN := 12.0
const FIT := "fit"  # the HEAD ON BODY view (_kind)
const NOT_PLACED := Color(1.0, 0.45, 0.4)
const ARROWS := {KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN}

var _npc := ""
var _kind := "head"
## What was last picked by hand, returned to after an NPC that lacks it.
var _want_kind := "head"
var _want_pose := "Neutral"
var _back_kind := "head"  # the view HEAD ON BODY goes back to when turned off
var _head := "Neutral"  # the head in HEAD ON BODY
## The NPC as shown: sprites from the folders, and a copy of the saved head
## spots and sizes, so unsaved changes never reach the game.
var _data: NPC_Data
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
var _ask: ConfirmationDialog


func _ready() -> void:
	_build_ui()
	_sprites["prop"] = {}
	for f in DirAccess.get_files_at(PROPS_DIR):
		if f.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp"]:
			_sprites["prop"][f] = PROPS_DIR + "/" + f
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
	var has_want: bool = can_fit if _want_kind == FIT else not _sprites[_want_kind].is_empty()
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
	_want_kind = kind
	_show_kind(kind)


func _on_fit_pressed() -> void:
	if _kind_buttons[FIT].button_pressed:
		_back_kind = _want_kind
		_on_kind_pressed(FIT)
	else:
		_on_kind_pressed(_back_kind)


func _on_sprite_picked(i: int) -> void:
	if _kind != "prop":
		_want_pose = _list.get_item_text(i)
	_show_sprite(i)


## Lists a kind's sprites, on the last picked pose if it has it (to compare
## one pose across NPCs), else on Neutral, else on the first.
func _show_kind(kind: String) -> void:
	_kind = kind
	for k in _kind_buttons:
		_kind_buttons[k].set_pressed_no_signal(k == kind)
	var fit := kind == FIT
	_fig.visible = fit
	_preview.visible = not fit
	_head_list.visible = fit
	_all_heads.disabled = not fit
	_list.size.x = 175 if fit else 358
	_fill(_list, "body" if fit else kind)
	var names: Array = _sprites["body" if fit else kind].keys()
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
	if fit:
		_fill(_head_list, "head")
		var heads: Array = _data.head_sprites.keys()
		heads.sort()
		var h := maxi(heads.find(_head if _head in heads else "Neutral"), 0)
		_head = heads[h]
		_head_list.select(h)
		_head_list.ensure_current_is_visible()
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
	var path: String = _sprites[_kind][_list.get_item_text(i)]
	var tex := _texture(path)
	_preview.texture = tex
	var px := "%d x %d px" % [tex.get_width(), tex.get_height()] if tex else "can't be read"
	_info.text = "%s     %s" % [path.trim_prefix("res://"), px]


# --- head on body ---------------------------------------------------------------

func _body() -> String:
	return _list.get_item_text(_list.get_selected_items()[0])


## Sizes the preview for this NPC so the Neutral head fits on every body (one
## size for all its poses, and it doesn't change while a head moves).
func _frame_fig() -> void:
	var half := Vector2.ZERO  # of the biggest body canvas
	var top := 0.0
	var head := _texture(_data.head_sprites.get("Neutral", _data.head_sprites[_head]))
	for b in _data.body_sprites:
		half = half.max(_texture(_data.body_sprites[b]).get_size() / 2.0)
		top = maxf(top, head.get_height() * _data.head_scale("Neutral", b) / 2.0 - _data.head_offset("Neutral", b).y)
	top = maxf(top, half.y)
	var room := PREVIEW.size - Vector2.ONE * MARGIN * 2.0
	var z := minf(room.x / (half.x * 2.0), room.y / (top + half.y))
	_fig.scale = Vector2.ONE * z
	_fig.position = PREVIEW.get_center() + Vector2(0, (top - half.y) / 2.0 * z)


func _show_fit() -> void:
	var body := _body()
	_fig_body.texture = _texture(_data.body_sprites[body])
	_fig_head.texture = _texture(_data.head_sprites[_head])
	_fig_head.position = _data.head_offset(_head, body)
	_fig_head.scale = Vector2.ONE * _data.head_scale(_head, body)
	for i in _list.item_count:
		var b := _list.get_item_text(i)
		var placed := _data.has_head_offset(_head, b) or _data.has_head_offset("Neutral", b)
		_list.set_item_custom_fg_color(i, _list.get_theme_color("font_selected_color" if _list.is_selected(i) else "font_color") if placed else NOT_PLACED)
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
	return true


## Does `next` now, or after asking if there are unsaved head changes.
func _leave_npc(next: Callable) -> void:
	if not _dirty:
		next.call()
		return
	_after_ask = next
	_ask.dialog_text = "Save the head changes for %s?" % _npc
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
	_add_rect(layer, PREVIEW, Color(0.93, 0.92, 0.88))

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
	var fit := Button.new()
	fit.text = "HEAD ON BODY"
	fit.toggle_mode = true
	fit.position = Vector2(16, 134)
	fit.size = Vector2(358, 0)
	fit.pressed.connect(_on_fit_pressed)
	layer.add_child(fit)
	_kind_buttons[FIT] = fit

	_list = ItemList.new()
	_list.position = Vector2(16, 176)
	_list.size = Vector2(358, 480)
	_list.fixed_icon_size = Vector2i(56, 56)
	_list.item_selected.connect(_on_sprite_picked)
	layer.add_child(_list)
	_head_list = ItemList.new()
	_head_list.position = Vector2(199, 176)
	_head_list.size = Vector2(175, 480)
	_head_list.fixed_icon_size = Vector2i(56, 56)
	_head_list.item_selected.connect(func(i):
		_head = _head_list.get_item_text(i)
		_show_fit())
	layer.add_child(_head_list)
	_all_heads = Button.new()
	_all_heads.text = "ALL HEADS"
	_all_heads.tooltip_text = "Give every head this one's spot and size on this body"
	_all_heads.position = Vector2(16, 670)
	_all_heads.size = Vector2(175, 34)
	_all_heads.pressed.connect(_same_for_all_heads)
	layer.add_child(_all_heads)
	var save := Button.new()
	save.text = "SAVE"
	save.position = Vector2(199, 670)
	save.size = Vector2(175, 34)
	save.pressed.connect(_save)
	layer.add_child(save)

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


func _add_rect(parent: Node, rect: Rect2, color: Color) -> void:
	var r := ColorRect.new()
	r.position = rect.position
	r.size = rect.size
	r.color = color
	parent.add_child(r)


func _input(event: InputEvent) -> void:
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
	elif _kind == FIT and ARROWS.has(k):
		get_viewport().set_input_as_handled()
		_change_head(ARROWS[k] * (10.0 if event.shift_pressed else 1.0), 1.0)
	elif _kind == FIT and k in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_MINUS, KEY_UNDERSCORE, KEY_KP_SUBTRACT]:
		get_viewport().set_input_as_handled()
		var f := 1.05 if event.shift_pressed else 1.01
		_change_head(Vector2.ZERO, f if k in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD] else 1.0 / f)
