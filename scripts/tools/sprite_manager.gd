extends Node
## Sprite Manager (scenes/tools/sprite_manager.tscn; open it and press F6).
## Fits the pieces of an NPC's sprites together and saves them in
## data/npc/<name>.tres (NPC_Data):
##   HEAD  pick a head, and a body (BODY); the arrow keys move the head on
##         that body (Shift: 10 px) and +/- size it (Shift: 5%), saved for
##         that head and body (NPC_Data.head_offsets, head_scales; a head is
##         a special kind of prop). SAME FOR ALL HEADS copies this head's
##         spot and size on this body to every head. A head with no saved
##         spot on this body and no fallback (NPC_Data.has_any_head_offset)
##         isn't moved: it stays where it was, inside a red frame, with
##         OFFSET NOT SAVED! below it, until the arrows place it or SAVE
##         (button or Ctrl/Cmd+S) keeps it where it is.
##   BODY  pick a body or full pose ("(full)": a complete sprite, no head).
##   PROP  pick a prop from art/props; the arrow keys move it in the current
##         pose and +/- size it (Shift: 5%), saved for that prop and pose
##         (NPC_Data.prop_fits). SHOW PROP shows or hides it.
##         BEHIND (or B) draws it under the NPC in this pose, off: over it
##         (saved with the fit).
##         COPY FIT (or Ctrl/Cmd+C) takes the shown prop's fit in this pose;
##         PASTE FIT (Ctrl/Cmd+V) gives it to the shown prop in the current
##         pose (switch poses in BODY, the prop stays shown); PASTE TO
##         VARIANTS gives it to every pose whose name starts with the copied
##         one's (SitFacing -> SitFacingHappy, SitFacingTalkNeutral...).
## Positions are in the sprite's own pixels, from its center. Changes are kept
## in memory and saved by SAVE (or Ctrl/Cmd+S), and also on switching NPC and
## on Esc (back to the screen it was opened from, or quits). Saving rebuilds the sprite lists from the NPC's
## folders (art/npc/<name>/head, body and full; files <name>_<Pose>.png).
## The poses the game asks for (NPC_Data.poses) are kept as they are, and
## the NPC's tier's standard poses are added as their art arrives
## (NPC_Data.fill_standard_poses).
## A head with no saved spot on a body is drawn at a fallback
## (NPC_Data.head_offset) and the status line says so.
##   NORMALIZE  puts the current head (HEAD) or body (BODY) on the NPC's
##         standard canvas at the right size (SpriteNormalizer): it starts
##         from a guess, drawn over the Neutral sprite in faint gray; +/-
##         resize it (Shift: 5%), the arrows move it (Shift: 10 px), R goes
##         back to the guess, Enter or APPLY writes the file (keeping the
##         original in ~/hear_it_bin/sprite_originals/<npc>/), Esc cancels.
##   RUN SCRIPT...  runs a Python script on the Mac (ScriptRunner: zsh with
##         ~/.zshrc loaded, so it has the API keys, e.g. a Gemini sprite
##         generator). The box above it holds the script's path and any
##         arguments, as typed after `python3` in Terminal; it's saved in
##         user://settings.cfg. With the box empty the button asks for the
##         file; either way a confirmation asks to run it or pick another.
##         Output goes to the log at the bottom; STOP ends the run. When it
##         ends, the NPC's sprites are reloaded from disk (new and changed
##         files show at once; Godot reimports them when you click back
##         into the editor).

const PREVIEW_RECT := Rect2(720, 16, 544, 600)
const PREVIEW_HEIGHT := 520.0  # the figure's drawn height
const PROPS_DIR := "res://art/props"
const LAYER := 9  # over the game's HUD and captions, under the dashboard (10)
const TEXT_SIZE := 11  # the status, saved and help lines
const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_SECTION := "sprite_manager"

var _npc := ""
var _data: NPC_Data
var _mode := "Body"
var _body_pose := ""
## Which sprite _body_pose is: "body" or "full" (a name can be both, as a
## promoted NPC's Neutral is: the headless body and the whole figure).
var _body_kind := "body"
var _head_pose := ""
var _prop := ""
var _show_prop := false
var _props := {}  # prop name (file name) -> path
var _dirty := false
var _fit_clip: Array = []  # a copied prop fit: [Vector2 center, float height]
var _fit_clip_from := ""  # what it was copied from: "<prop> in <pose>"
var _fit_clip_pose := ""

var _npc_menu: OptionButton
var _mode_buttons := {}
var _prop_toggle: Button
var _all_heads: Button
var _behind_btn: Button
var _list: ItemList
var _list_keys: Array = []
var _status: Label
var _saved: Label
var _fig: Node2D
var _body: Sprite2D
var _head: Sprite2D
var _prop_sprite: Sprite2D
## A head with no saved spot (and no fallback): a red frame around it and a
## note below it.
var _unset_frame: Line2D
var _unset_note: Label
var _head_unset := false

var _norm_btn: Button
var _apply_btn: Button
## The sprite being normalized: kind ("head", "body", "full"), pose, path,
## src (Image), from_backup, canvas (Vector2i), info (SpriteNormalizer.analyze
## of src), ref_info, extra_h, facing and side (the SitFacing original's and
## the SideNeutral body's analyses, for a seated pose), scale, offset.
var _norm := {}
var _norm_root: Node2D
var _ghost: Sprite2D
var _cand: Sprite2D
var _frame: Line2D
var _fig_scale_before := Vector2.ONE
var _status_panel: StyleBoxFlat
## Sprites rewritten by NORMALIZE this session: path -> ImageTexture (the
## imported texture stays the old one until Godot reimports the file).
var _fresh := {}

var _script_box: LineEdit
var _run_btn: Button
var _stop_btn: Button
var _help: Label
var _log: RichTextLabel
var _runner: ScriptRunner
var _file_dialog: FileDialog
var _confirm: ConfirmationDialog
var _confirm_cmd: TextEdit  # the command in the confirmation: wraps and scrolls
var _run_started := 0  # unix time the last script started


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = LAYER
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.16, 0.17, 0.19)
	bg.size = Vector2(1280, 720)
	layer.add_child(bg)
	var pv := ColorRect.new()
	pv.color = Color(0.93, 0.92, 0.88)
	pv.position = PREVIEW_RECT.position
	pv.size = PREVIEW_RECT.size
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(pv)

	_fig = Node2D.new()
	_fig.position = PREVIEW_RECT.get_center()
	layer.add_child(_fig)
	_body = Sprite2D.new()
	_fig.add_child(_body)
	_head = Sprite2D.new()
	_fig.add_child(_head)
	_prop_sprite = Sprite2D.new()
	_fig.add_child(_prop_sprite)
	_unset_frame = Line2D.new()
	_unset_frame.default_color = Color(0.9, 0.05, 0.05)
	_unset_frame.joint_mode = Line2D.LINE_JOINT_SHARP
	_unset_frame.visible = false
	_fig.add_child(_unset_frame)
	_norm_root = Node2D.new()
	_norm_root.visible = false
	_fig.add_child(_norm_root)
	_ghost = Sprite2D.new()
	_ghost.centered = false
	_ghost.modulate = Color(0.45, 0.45, 0.45, 0.4)
	_norm_root.add_child(_ghost)
	_cand = Sprite2D.new()
	_cand.centered = false
	_cand.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_norm_root.add_child(_cand)
	_frame = Line2D.new()
	_frame.default_color = Color(0.2, 0.45, 0.9, 0.8)
	_norm_root.add_child(_frame)
	for line in [[Vector2(-12, 0), Vector2(12, 0)], [Vector2(0, -12), Vector2(0, 12)]]:
		var l := Line2D.new()
		l.points = PackedVector2Array(line)
		l.width = 1.0
		l.default_color = Color(0.9, 0.2, 0.2, 0.6)
		l.position = PREVIEW_RECT.get_center()
		layer.add_child(l)

	var col := VBoxContainer.new()
	col.position = Vector2(10, 10)
	col.custom_minimum_size = Vector2(200, 0)
	col.add_theme_constant_override("separation", 10)
	layer.add_child(col)
	_npc_menu = OptionButton.new()
	col.add_child(_npc_menu)
	for m in ["Head", "Body", "Prop"]:
		var b := Button.new()
		b.text = m.to_upper()
		b.toggle_mode = true
		b.pressed.connect(_on_mode_pressed.bind(m))
		col.add_child(b)
		_mode_buttons[m] = b
	col.add_child(HSeparator.new())
	_prop_toggle = Button.new()
	_prop_toggle.text = "SHOW PROP"
	_prop_toggle.toggle_mode = true
	_prop_toggle.toggled.connect(_on_prop_toggled)
	col.add_child(_prop_toggle)
	_all_heads = Button.new()
	_all_heads.text = "SAME FOR ALL HEADS"
	_all_heads.pressed.connect(_same_for_all_heads)
	col.add_child(_all_heads)
	_behind_btn = Button.new()
	_behind_btn.text = "PROP BEHIND"
	_behind_btn.toggle_mode = true
	_behind_btn.toggled.connect(_on_behind_toggled)
	col.add_child(_behind_btn)
	var fit_row := HBoxContainer.new()
	col.add_child(fit_row)
	for spec in [["COPY FIT", _copy_fit], ["PASTE FIT", _paste_fit]]:
		var fb := Button.new()
		fb.text = spec[0]
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.pressed.connect(spec[1])
		fit_row.add_child(fb)
	var variants := Button.new()
	variants.text = "PASTE TO VARIANTS"
	variants.pressed.connect(_paste_fit_to_variants)
	col.add_child(variants)
	var save := Button.new()
	save.text = "SAVE"
	save.pressed.connect(_save_pressed)
	col.add_child(save)
	col.add_child(HSeparator.new())
	_norm_btn = Button.new()
	_norm_btn.text = "NORMALIZE"
	_norm_btn.toggle_mode = true
	_norm_btn.toggled.connect(_on_normalize_toggled)
	col.add_child(_norm_btn)
	_apply_btn = Button.new()
	_apply_btn.text = "APPLY"
	_apply_btn.disabled = true
	_apply_btn.pressed.connect(_apply_normalize)
	col.add_child(_apply_btn)
	_build_script_controls(col)

	_list = ItemList.new()
	_list.position = Vector2(230, 16)
	_list.size = Vector2(470, 520)
	_list.fixed_icon_size = Vector2i(56, 56)
	_list.item_selected.connect(_on_item_selected)
	layer.add_child(_list)

	_status = _label(layer, Vector2(230, 546), Vector2(1030, 0))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_panel = StyleBoxFlat.new()  # while normalizing: readable over the preview
	_status_panel.bg_color = Color(0.1, 0.11, 0.13, 0.88)
	_status_panel.set_content_margin_all(5)
	_status_panel.set_corner_radius_all(3)
	_saved = _label(layer, Vector2(230, 590), Vector2(1030, 0))
	_unset_note = Label.new()
	_unset_note.text = "OFFSET NOT SAVED!"
	_unset_note.size = Vector2(300, 0)
	_unset_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_unset_note.add_theme_font_size_override("font_size", 20)
	_unset_note.add_theme_color_override("font_color", Color(0.9, 0.05, 0.05))
	_unset_note.add_theme_color_override("font_outline_color", Color.WHITE)
	_unset_note.add_theme_constant_override("outline_size", 6)
	_unset_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unset_note.visible = false
	layer.add_child(_unset_note)
	_saved.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var help := _label(layer, Vector2(230, 628), Vector2(1030, 84))
	_help = help
	help.text = "HEAD / BODY / PROP: what the list shows and the arrow keys move.  Arrows: 1 px, Shift+arrows: 10 px (HEAD and PROP).  HEAD and PROP: +/- size (Shift: 5%).  B or PROP BEHIND: under the NPC.  COPY FIT / PASTE FIT (Ctrl/Cmd+C / V), PASTE TO VARIANTS.\n" \
		+ "SAVE or Ctrl/Cmd+S writes data/npc/<name>.tres (also on switching NPC and on Esc, which goes back).\n" \
		+ "Sprites come from art/npc/<name>/head, body and full, named <name>_<Pose>.png. Props from art/props.\n" \
		+ "NORMALIZE: the current head or body onto the Neutral's canvas.  +/- size, arrows move, R guess, Enter applies (original kept in hear_it_bin), Esc cancels."
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log = RichTextLabel.new()  # replaces the help text once a script runs
	_log.position = help.position
	_log.size = help.size
	_log.scroll_following = true
	_log.selection_enabled = true
	_log.add_theme_font_size_override("normal_font_size", TEXT_SIZE)
	_log.visible = false
	layer.add_child(_log)

	for f in DirAccess.get_files_at(PROPS_DIR):
		if f.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp"]:
			_props[f.get_basename()] = PROPS_DIR + "/" + f
	var names := NPC_Data.npc_names()
	for n in names:
		_npc_menu.add_item(n)
	_npc_menu.item_selected.connect(func(i): _load_npc(_npc_menu.get_item_text(i)))
	if names.is_empty():
		_status.text = "No NPC folders in " + NPC_Data.ART_DIR
		return
	var first := names.find("man1")
	_npc_menu.select(maxi(first, 0))
	_load_npc(names[maxi(first, 0)])


func _on_prop_toggled(on: bool) -> void:
	_show_prop = on
	_refresh()


func _label(parent: Node, at: Vector2, sz: Vector2) -> Label:
	var l := Label.new()
	l.position = at
	l.size = sz
	l.add_theme_font_size_override("font_size", TEXT_SIZE)
	parent.add_child(l)
	return l


func _load_npc(npc_name: String) -> void:
	_end_normalize()
	_set_panels(false)
	if _dirty:
		_save()
	_npc = npc_name
	var path := _data_path()
	var existed := ResourceLoader.exists(path)
	if existed:
		_data = load(path) as NPC_Data
	else:
		_data = NPC_Data.new()
	_data.refresh_sprites(npc_name)
	_dirty = not existed
	var bodies := _pose_keys()
	_body_pose = _first_of(["Neutral", "neutral"], bodies)
	_body_kind = "body" if _data.body_sprites.has(_body_pose) else "full"
	_head_pose = _first_of(["Neutral", "neutral"], _sorted(_data.head_sprites))
	_prop = _prop if _props.has(_prop) else _first_of([], _sorted(_props))
	var tex := _pose_tex(_body_pose, _body_kind)
	_fig.scale = Vector2.ONE * (PREVIEW_HEIGHT / tex.get_height() if tex else 1.0)
	_saved.text = "" if existed else "New: " + path + " (not saved yet)"
	_set_mode("Head" if not _data.head_sprites.is_empty() else "Body")


func _data_path() -> String:
	return NPC_Data.DATA_DIR + _npc + ".tres"


## Body poses, then full poses.
func _pose_keys() -> Array:
	return _sorted(_data.body_sprites) + _sorted(_data.full_sprites)


func _sorted(d: Dictionary) -> Array:
	var k := d.keys()
	k.sort()
	return k


func _first_of(wanted: Array, keys: Array) -> String:
	for w in wanted:
		if w in keys:
			return w
	return keys[0] if not keys.is_empty() else ""


## A body or full pose's texture (the rewritten one if NORMALIZE or a
## script changed it, or straight from disk if Godot hasn't imported it yet).
## `kind` "body" or "full" picks one when the name is both.
func _pose_tex(pose: String, kind := "") -> Texture2D:
	var path := _data.pose_path(pose, kind != "body")
	return _disk_tex(path) if _fresh.has(path) or _unimported(path) else _data.pose_texture(pose, kind != "body")


func _head_tex(head: String) -> Texture2D:
	var path: String = _data.head_sprites.get(head, "")
	return _disk_tex(path) if _fresh.has(path) or _unimported(path) else _data.head_texture(head)


func _unimported(path: String) -> bool:
	return path != "" and not ResourceLoader.exists(path) and FileAccess.file_exists(path)


## The file's image as read from disk now (kept in _fresh).
func _disk_tex(path: String) -> Texture2D:
	if not _fresh.has(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img == null:
			return null
		_fresh[path] = ImageTexture.create_from_image(img)
	return _fresh[path]


func _set_mode(m: String) -> void:
	_end_normalize()
	_mode = m
	for k in _mode_buttons:
		_mode_buttons[k].button_pressed = k == m
	_all_heads.disabled = m != "Head"
	_list.clear()
	_list_keys = []
	var current := ""
	match m:
		"Head":
			current = _head_pose
			for k in _sorted(_data.head_sprites):
				_add_item(k, k, _head_tex(k))
		"Body":
			# Keys "body/<pose>" and "full/<pose>": a name can be both.
			current = _body_kind + "/" + _body_pose
			for k in _sorted(_data.body_sprites):
				_add_item("body/" + k, k, _pose_tex(k, "body"))
			for k in _sorted(_data.full_sprites):
				_add_item("full/" + k, k + "  (full)", _pose_tex(k, "full"))
		"Prop":
			current = _prop
			for k in _sorted(_props):
				_add_item(k, k, load(_props[k]))
			if not _show_prop:
				_prop_toggle.button_pressed = true  # picking a prop shows it
	var i := _list_keys.find(current)
	if i >= 0:
		_list.select(i)
		_list.ensure_current_is_visible()
	_refresh()


func _add_item(key: String, text: String, icon: Texture2D) -> void:
	_list.add_item(text, icon)
	_list_keys.append(key)


func _on_mode_pressed(m: String) -> void:
	_set_panels(false)
	_set_mode(m)


func _on_item_selected(i: int) -> void:
	_end_normalize()
	_set_panels(false)
	var key: String = _list_keys[i]
	match _mode:
		"Head":
			_head_pose = key
		"Body":
			_body_kind = key.get_slice("/", 0)
			_body_pose = key.substr(_body_kind.length() + 1)
		"Prop":
			_prop = key
	_refresh()


func _refresh() -> void:
	if _data == null:
		return
	if not _norm.is_empty():
		_norm_status()
		return
	var tex := _pose_tex(_body_pose, _body_kind)
	_body.texture = tex
	var full := _body_kind == "full"
	_head.visible = not full and _head_pose != "" and _data.head_sprites.has(_head_pose)
	_head_unset = false
	if _head.visible:
		_head.texture = _head_tex(_head_pose)
		# No saved spot and no fallback: leave it where it is (flagged below).
		_head_unset = not _data.has_any_head_offset(_head_pose, _body_pose)
		if not _head_unset:
			_head.position = _data.head_offset(_head_pose, _body_pose)
		_head.scale = Vector2.ONE * _data.head_scale(_head_pose, _body_pose)
	_update_unset_marker()
	_prop_sprite.visible = _show_prop and _props.has(_prop)
	if _prop_sprite.visible and tex:
		var pt: Texture2D = load(_props[_prop])
		_prop_sprite.texture = pt
		var fit := _data.prop_fit(_prop, _body_pose)
		_prop_sprite.scale = Vector2.ONE * (float(fit[1]) * tex.get_height() / pt.get_height())
		_prop_sprite.position = fit[0]
		var behind: bool = fit[2] == "behind"
		_fig.move_child(_prop_sprite, 0 if behind else _head.get_index() + 1)
		_behind_btn.set_pressed_no_signal(behind)
	var parts := ["%s   %s" % [_npc, _body_pose + (" (full)" if full else "")]]
	if full:
		parts.append("full sprite: no head")
	elif _head.visible:
		var note := ""
		if _head_unset:
			note = "  [OFFSET NOT SAVED: left where it was; the arrows place it]"
		elif not _data.has_head_offset(_head_pose, _body_pose):
			note = "  [not set: fallback]"
		var snote := "" if _data.has_head_scale(_head_pose, _body_pose) else " [fallback]"
		parts.append("head %s at %s, size %.3f%s%s" % [_head_pose, _fmt(_head.position), _head.scale.x, snote, note])
	if _prop_sprite.visible:
		var pnote := "" if _data.has_prop_fit(_prop, _body_pose) else "  [not set: default]"
		var pfit := _data.prop_fit(_prop, _body_pose)
		parts.append("prop %s at %s, height %.3f, %s%s" % [_prop, _fmt(_prop_sprite.position), float(pfit[1]), pfit[2], pnote])
	if _dirty:
		parts.append("UNSAVED")
	_status.text = "    ".join(parts)


## The red frame and OFFSET NOT SAVED! around and below a head with no saved spot.
func _update_unset_marker() -> void:
	var on := _head_unset and _head.visible and _head.texture != null and _norm.is_empty()
	_unset_frame.visible = on
	_unset_note.visible = on
	if not on:
		return
	var half := _head.texture.get_size() * _head.scale / 2.0
	var c := _head.position
	_unset_frame.points = PackedVector2Array([c - half, c + Vector2(half.x, -half.y), c + half, c + Vector2(-half.x, half.y), c - half])
	_unset_frame.width = 6.0 / _fig.scale.x
	var below := _fig.position + (c + Vector2(0, half.y)) * _fig.scale.x
	_unset_note.position = below + Vector2(-_unset_note.size.x / 2.0, 6)


func _fmt(v: Vector2) -> String:
	return "(%d, %d)" % [roundi(v.x), roundi(v.y)]


func _nudge(d: Vector2) -> void:
	if _mode == "Head" and _head.visible:
		# From where it's drawn (an unsaved head stays put until placed).
		_data.set_head_offset(_head_pose, _body_pose, _head.position + d)
	elif _mode == "Prop" and _prop_sprite.visible:
		var fit := _data.prop_fit(_prop, _body_pose)
		_data.set_prop_fit(_prop, _body_pose, fit[0] + d, fit[1], fit[2])
	else:
		return
	_dirty = true
	_refresh()


## PROP BEHIND: the shown prop under (on) or over (off) the NPC in this pose.
func _on_behind_toggled(on: bool) -> void:
	if not _prop_sprite.visible:
		_behind_btn.set_pressed_no_signal(false)
		_saved.text = "PROP BEHIND: show a prop first (PROP)."
		return
	var fit := _data.prop_fit(_prop, _body_pose)
	_data.set_prop_fit(_prop, _body_pose, fit[0], fit[1], "behind" if on else "front")
	_dirty = true
	_refresh()


## Copies the shown prop's fit in the current pose (its default if not set).
func _copy_fit() -> void:
	if not _prop_sprite.visible:
		_saved.text = "COPY FIT: show a prop first (PROP)."
		return
	_fit_clip = _data.prop_fit(_prop, _body_pose).duplicate()
	_fit_clip_pose = _body_pose
	_fit_clip_from = "%s in %s" % [_prop, _body_pose]
	_saved.text = "Copied the fit of %s: %s, height %.3f, %s." % [_fit_clip_from, _fmt(_fit_clip[0]), float(_fit_clip[1]), _fit_clip[2]]


## Gives the copied fit to the shown prop in the current pose.
func _paste_fit() -> void:
	if not _paste_check("PASTE FIT"):
		return
	_data.set_prop_fit(_prop, _body_pose, _fit_clip[0], _fit_clip[1], _fit_clip[2])
	_dirty = true
	_saved.text = "Pasted the fit of %s onto %s in %s." % [_fit_clip_from, _prop, _body_pose]
	_refresh()


## Gives the copied fit to the shown prop in every pose whose name starts with
## the copied pose's name (its variants: SitFacing -> SitFacingHappy...).
func _paste_fit_to_variants() -> void:
	if not _paste_check("PASTE TO VARIANTS"):
		return
	var all_poses := _data.body_sprites.merged(_data.full_sprites)
	var done: Array = []
	for pose in _sorted(all_poses):
		if pose.begins_with(_fit_clip_pose):
			_data.set_prop_fit(_prop, pose, _fit_clip[0], _fit_clip[1], _fit_clip[2])
			done.append(pose)
	_dirty = true
	_saved.text = "Pasted the fit of %s onto %s in %s." % [_fit_clip_from, _prop, ", ".join(done)]
	_refresh()


func _paste_check(what: String) -> bool:
	if _fit_clip.is_empty():
		_saved.text = what + ": nothing copied yet (COPY FIT)."
		return false
	if not _prop_sprite.visible:
		_saved.text = what + ": show a prop first (PROP)."
		return false
	return true


## Resizes the current head on the current body about its center.
func _resize_head(factor: float) -> void:
	if not (_mode == "Head" and _head.visible):
		return
	_data.set_head_scale(_head_pose, _body_pose, _data.head_scale(_head_pose, _body_pose) * factor)
	_dirty = true
	_refresh()


## Resizes the current prop in the current pose about its center.
func _resize_prop(factor: float) -> void:
	if not (_mode == "Prop" and _prop_sprite.visible):
		return
	var fit := _data.prop_fit(_prop, _body_pose)
	_data.set_prop_fit(_prop, _body_pose, fit[0], float(fit[1]) * factor, fit[2])
	_dirty = true
	_refresh()


func _same_for_all_heads() -> void:
	if not _head.visible:
		return
	var at := _head.position
	var s := _data.head_scale(_head_pose, _body_pose)
	for h in _data.head_sprites:
		_data.set_head_offset(h, _body_pose, at)
		_data.set_head_scale(h, _body_pose, s)
	_dirty = true
	_refresh()


## SAVE (button or Ctrl/Cmd+S): a shown head with no saved spot (OFFSET NOT
## SAVED!) gets the spot it's drawn at, then the data file is written.
func _save_pressed() -> void:
	if _head_unset and _head.visible and _norm.is_empty():
		_data.set_head_offset(_head_pose, _body_pose, _head.position)
		_dirty = true
	_save()


func _save() -> void:
	if _data == null:
		return
	_data.refresh_sprites(_npc)
	var added := _data.fill_standard_poses()
	DirAccess.make_dir_recursive_absolute(NPC_Data.DATA_DIR)
	var err := ResourceSaver.save(_data, _data_path())
	if err == OK:
		_dirty = false
		_saved.text = "Saved " + _data_path()
		if added > 0:
			_saved.text += " (+%d standard poses)" % added
		var missing := 0
		for kind in _data.missing_art():
			missing += _data.missing_art()[kind].size()
		if missing > 0:
			_saved.text += ", %d %s sprites missing" % [missing, _data.tier]
	else:
		_saved.text = "Couldn't save %s (error %d)" % [_data_path(), err]
	_refresh()


# --- normalize ------------------------------------------------------------------------------

func _on_normalize_toggled(on: bool) -> void:
	if on:
		if not _begin_normalize():
			_norm_btn.set_pressed_no_signal(false)
	else:
		_end_normalize(true)


## Starts normalizing the current head (HEAD) or body / full pose (BODY).
## False (with the reason on the status line) if it can't.
func _begin_normalize() -> bool:
	var kind := ""
	var pose := ""
	var path := ""
	var ref_path := ""
	var extra_h := 0.0
	if _mode == "Head":
		kind = "head"
		pose = _head_pose
		path = _data.head_sprites.get(pose, "")
		ref_path = _data.head_sprites.get("Neutral", "")
	elif _mode == "Body":
		pose = _body_pose
		kind = _body_kind
		path = _data.body_sprites.get(pose, "") if kind == "body" else _data.full_sprites.get(pose, "")
		ref_path = _data.body_sprites.get("Neutral", "")
		if kind == "full" and _data.full_sprites.has("Neutral"):
			ref_path = _data.full_sprites["Neutral"]
	elif _mode == "Prop":
		_saved.text = "NORMALIZE is for the NPC's own head and body art. To size a prop, use +/- in PROP mode."
		return false
	else:
		_saved.text = "NORMALIZE: pick a head (HEAD) or a body (BODY) first."
		return false
	if path == "":
		_saved.text = "NORMALIZE: nothing selected."
		return false
	if ref_path == "":
		_saved.text = "NORMALIZE: %s has no Neutral %s to set the canvas." % [_npc, "head" if kind == "head" else "body"]
		return false
	if path == ref_path:
		_saved.text = "NORMALIZE: the Neutral sprite sets the canvas; pick another one."
		return false
	var ref_img := SpriteNormalizer.load_image(ref_path)
	var canvas := ref_img.get_size()
	var source := SpriteNormalizer.source_for(path, _npc, canvas)
	var src: Image = source["image"]
	var info := SpriteNormalizer.analyze(src) if src else {}
	var ref_info := SpriteNormalizer.analyze(ref_img)
	if info.is_empty() or ref_info.is_empty():
		_saved.text = "NORMALIZE: couldn't read %s." % path.get_file()
		return false
	if kind == "full" and ref_path == _data.body_sprites.get("Neutral", ""):
		var head_img := SpriteNormalizer.load_image(_data.head_sprites.get("Neutral", ""))
		if head_img:
			extra_h = SpriteNormalizer.analyze(head_img)["rect"].size.y
	var side := {}
	var facing := {}
	if kind == "body" and pose.begins_with("Sit"):
		if _data.body_sprites.has("SideNeutral"):
			var side_img := SpriteNormalizer.load_image(_data.body_sprites["SideNeutral"])
			if side_img:
				side = SpriteNormalizer.analyze(side_img)
		if pose == "SitFacing":
			facing = info
		elif _data.body_sprites.has("SitFacing"):
			var f_img: Image = SpriteNormalizer.source_for(_data.body_sprites["SitFacing"], _npc, canvas)["image"]
			if f_img:
				facing = SpriteNormalizer.analyze(f_img)
	_norm = {"kind": kind, "pose": pose, "path": path, "src": src, "from_backup": source["from_backup"],
		"canvas": canvas, "info": info, "ref_info": ref_info, "extra_h": extra_h, "facing": facing, "side": side}
	_norm_reset()
	_ghost.texture = ImageTexture.create_from_image(ref_img)
	var preview := src.duplicate()
	preview.generate_mipmaps()
	_cand.texture = ImageTexture.create_from_image(preview)
	_fig_scale_before = _fig.scale
	_fig.scale = Vector2.ONE * (PREVIEW_HEIGHT * 0.9 / canvas.y)
	_norm_root.position = -Vector2(canvas) / 2.0
	var c := Vector2(canvas)
	_frame.points = PackedVector2Array([Vector2.ZERO, Vector2(c.x, 0), c, Vector2(0, c.y), Vector2.ZERO])
	_frame.width = 2.0 / _fig.scale.x
	_norm_root.visible = true
	_body.visible = false
	_head.visible = false
	_prop_sprite.visible = false
	_update_unset_marker()
	_apply_btn.disabled = false
	_norm_btn.set_pressed_no_signal(true)
	_set_panels(true)
	_saved.text = ""
	_norm_update()
	return true


## Ends normalizing. The status lines keep their dark panel (so the result
## stays readable over the preview) until another pose, mode or NPC is
## picked, unless `clear_panels`.
func _end_normalize(clear_panels := false) -> void:
	if _norm.is_empty():
		return
	_norm = {}
	_norm_root.visible = false
	_body.visible = true
	_fig.scale = _fig_scale_before
	_apply_btn.disabled = true
	_norm_btn.set_pressed_no_signal(false)
	if clear_panels:
		_set_panels(false)
	_refresh()


## The dark panel behind the status and saved lines (while normalizing and
## after, until another pose is picked).
func _set_panels(on: bool) -> void:
	for l in [_status, _saved]:
		if on:
			l.add_theme_stylebox_override("normal", _status_panel)
		else:
			l.remove_theme_stylebox_override("normal")


## Back to the guess.
func _norm_reset() -> void:
	var g := SpriteNormalizer.guess(_norm["kind"], _norm["pose"], _norm["info"], _norm["ref_info"], _norm["extra_h"], _norm["facing"], _norm["side"])
	_norm["scale"] = g["scale"]
	_norm["offset"] = g["offset"]


## Resizes by `factor`, keeping the anchor (a head's center, a body's feet) in place.
func _norm_resize(factor: float) -> void:
	var a := SpriteNormalizer.anchor(_norm["kind"], _norm["info"])
	var at: Vector2 = _norm["offset"] + a * _norm["scale"]
	_norm["scale"] *= factor
	_norm["offset"] = at - a * _norm["scale"]
	_norm_update()


func _norm_update() -> void:
	_cand.scale = Vector2.ONE * _norm["scale"]
	_cand.position = _norm["offset"]
	_norm_status()


func _norm_status() -> void:
	var src: Image = _norm["src"]
	var s: float = _norm["scale"]
	var c: Vector2i = _norm["canvas"]
	_status.text = "NORMALIZE %s %s   scale %.3f: %d x %d px on the %d x %d canvas (from %d x %d%s)   +/- size, arrows move, R guess, Enter applies, Esc cancels" % [
		_norm["kind"], _norm["pose"], s, roundi(src.get_width() * s), roundi(src.get_height() * s),
		c.x, c.y, src.get_width(), src.get_height(), ", the kept original" if _norm["from_backup"] else ""]


func _apply_normalize() -> void:
	if _norm.is_empty():
		return
	var path: String = _norm["path"]
	var out := SpriteNormalizer.render(_norm["src"], _norm["scale"], _norm["offset"], _norm["canvas"])
	if not _norm["from_backup"]:
		var berr := SpriteNormalizer.backup(path, _npc)
		if berr != OK:
			_saved.text = "Couldn't keep the original (error %d); nothing written." % berr
			return
	var err := out.save_png(ProjectSettings.globalize_path(path))
	if err != OK:
		_saved.text = "Couldn't write %s (error %d)" % [path.get_file(), err]
		return
	_fresh[path] = ImageTexture.create_from_image(out)
	var kept := SpriteNormalizer.backup_path(path, _npc)
	_end_normalize()
	_set_mode(_mode)  # the list's icon too
	_saved.text = "Normalized %s (original: %s). Godot reimports it when you click back into the editor." % [
		path.get_file(), kept.replace(OS.get_environment("HOME"), "~")]


func _normalize_key(event: InputEventKey) -> bool:
	var k: int = event.keycode
	var big := event.shift_pressed
	match k:
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			_norm_resize(1.05 if big else 1.01)
		KEY_MINUS, KEY_KP_SUBTRACT:
			_norm_resize(1.0 / (1.05 if big else 1.01))
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
			var d := {KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN}[k] as Vector2
			_norm["offset"] += d * (10.0 if big else 1.0)
			_norm_update()
		KEY_R:
			if not event.echo:
				_norm_reset()
				_norm_update()
		KEY_ENTER, KEY_KP_ENTER:
			if not event.echo:
				_apply_normalize()
		KEY_ESCAPE:
			if not event.echo:
				_end_normalize(true)
		_:
			return false
	return true


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	# Typing in the script box, or a dialog open: leave the keys to them.
	if _script_box and _script_box.has_focus():
		if event.keycode == KEY_ESCAPE:
			_script_box.release_focus()
			get_viewport().set_input_as_handled()
		return
	if (_file_dialog and _file_dialog.visible) or (_confirm and _confirm.visible):
		return
	var k: int = event.keycode
	# The game's own keys (debug jumps on the number keys) don't apply here.
	if (k >= KEY_0 and k <= KEY_9) or (k >= KEY_KP_0 and k <= KEY_KP_9):
		get_viewport().set_input_as_handled()
		return
	if not _norm.is_empty() and _normalize_key(event):
		get_viewport().set_input_as_handled()
		return
	if _mode == "Prop" and k == KEY_B and not event.echo and not (event.ctrl_pressed or event.meta_pressed):
		if _prop_sprite.visible:
			_behind_btn.button_pressed = not _behind_btn.button_pressed  # runs _on_behind_toggled
		get_viewport().set_input_as_handled()
		return
	if _mode in ["Prop", "Head"] and k in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]:
		var f := 1.05 if event.shift_pressed else 1.01
		f = f if k in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD] else 1.0 / f
		if _mode == "Head":
			_resize_head(f)
		else:
			_resize_prop(f)
		get_viewport().set_input_as_handled()
		return
	if event.echo and k not in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		return
	if k == KEY_ESCAPE:
		if _dirty:
			_save()
		Dashboard.close_tool()
	elif k == KEY_S and (event.ctrl_pressed or event.meta_pressed):
		_save_pressed()
		get_viewport().set_input_as_handled()
	elif k == KEY_C and (event.ctrl_pressed or event.meta_pressed):
		_copy_fit()
		get_viewport().set_input_as_handled()
	elif k == KEY_V and (event.ctrl_pressed or event.meta_pressed):
		_paste_fit()
		get_viewport().set_input_as_handled()
	elif _mode != "Body" and k in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		var step := 10.0 if event.shift_pressed else 1.0
		var d := Vector2.ZERO
		match k:
			KEY_LEFT: d = Vector2.LEFT
			KEY_RIGHT: d = Vector2.RIGHT
			KEY_UP: d = Vector2.UP
			KEY_DOWN: d = Vector2.DOWN
		_nudge(d * step)
		get_viewport().set_input_as_handled()  # not the list's up/down


# --- scripts ---------------------------------------------------------------------------------

func _build_script_controls(col: VBoxContainer) -> void:
	col.add_child(HSeparator.new())
	_script_box = LineEdit.new()
	_script_box.placeholder_text = "script path and arguments"
	_script_box.custom_minimum_size = Vector2(200, 0)
	_script_box.add_theme_font_size_override("font_size", TEXT_SIZE)
	_script_box.text_submitted.connect(func(_t): _script_box.release_focus(); _on_run_pressed())
	_script_box.text_changed.connect(func(t): _script_box.tooltip_text = t)
	_script_box.focus_exited.connect(_save_script_setting)
	col.add_child(_script_box)
	var row := HBoxContainer.new()
	col.add_child(row)
	_run_btn = Button.new()
	_run_btn.text = "RUN SCRIPT..."
	_run_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_run_btn.pressed.connect(_on_run_pressed)
	row.add_child(_run_btn)
	_stop_btn = Button.new()
	_stop_btn.text = "STOP"
	_stop_btn.disabled = true
	_stop_btn.pressed.connect(func(): _runner.stop(); _log_line("Stopping..."))
	row.add_child(_stop_btn)

	_runner = ScriptRunner.new()
	add_child(_runner)
	_runner.line.connect(_log_line)
	_runner.finished.connect(_on_script_finished)

	_file_dialog = FileDialog.new()
	_file_dialog.title = "Pick a Python script"
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.filters = PackedStringArray(["*.py ; Python scripts"])
	_file_dialog.use_native_dialog = true
	_file_dialog.file_selected.connect(_on_script_picked)
	add_child(_file_dialog)

	_confirm = ConfirmationDialog.new()
	_confirm.title = "Run script"
	_confirm.ok_button_text = "Run"
	_confirm.add_button("Pick another...", true, "pick")
	_confirm.confirmed.connect(_start_script)
	_confirm.custom_action.connect(func(action):
		if action == "pick":
			_confirm.hide()
			_pick_script())
	# A fixed-size box for the command, so a long one can't push the buttons off screen.
	var confirm_col := VBoxContainer.new()
	var ask := Label.new()
	ask.text = "Run this script?"
	confirm_col.add_child(ask)
	_confirm_cmd = TextEdit.new()
	_confirm_cmd.editable = false
	_confirm_cmd.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_confirm_cmd.custom_minimum_size = Vector2(640, 200)
	_confirm_cmd.size_flags_vertical = Control.SIZE_EXPAND_FILL
	confirm_col.add_child(_confirm_cmd)
	var how := Label.new()
	how.text = "(python3 through zsh with ~/.zshrc, from the project folder)"
	confirm_col.add_child(how)
	_confirm.add_child(confirm_col)
	add_child(_confirm)

	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		_script_box.text = cfg.get_value(SETTINGS_SECTION, "script", "")
		_script_box.tooltip_text = _script_box.text


func _save_script_setting() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)  # keeps the dashboard's and the game's settings
	cfg.set_value(SETTINGS_SECTION, "script", _script_box.text.strip_edges())
	cfg.save(SETTINGS_PATH)


func _on_run_pressed() -> void:
	if _runner.is_running():
		return
	if _script_box.text.strip_edges() == "":
		_pick_script()
	else:
		_ask_run()


func _pick_script() -> void:
	var home := OS.get_environment("HOME")
	var dir := home + "/hear_it_bin"
	var current := _script_path()
	if current != "" and DirAccess.dir_exists_absolute(current.get_base_dir()):
		dir = current.get_base_dir()
	_file_dialog.current_dir = dir
	_file_dialog.popup_centered_ratio(0.6)


## The script path at the start of the box (quoted or not), ~ expanded.
func _script_path() -> String:
	var t := _script_box.text.strip_edges()
	var path := ""
	if t.begins_with("'") or t.begins_with('"'):
		var end := t.find(t[0], 1)
		path = t.substr(1, end - 1) if end > 0 else t.substr(1)
	else:
		path = t.get_slice(" ", 0)
	if path.begins_with("~/"):
		path = OS.get_environment("HOME") + path.substr(1)
	return path


func _on_script_picked(path: String) -> void:
	_script_box.text = ScriptRunner.quote(path) if " " in path else path
	_script_box.tooltip_text = _script_box.text
	_save_script_setting()
	_ask_run()


func _ask_run() -> void:
	_confirm_cmd.text = _script_box.text.strip_edges()
	_confirm.popup_centered()
	_confirm.get_ok_button().grab_focus()


func _start_script() -> void:
	var text := _script_box.text.strip_edges()
	if text == "" or _runner.is_running():
		return
	_save_script_setting()
	if _dirty:
		_save()  # the script sees the data file as it is on screen
	_help.visible = false
	_log.visible = true
	_log.clear()
	_log_line("> python3 " + text)
	_run_started = int(Time.get_unix_time_from_system())
	if not _runner.run(text):
		_log_line("Couldn't start zsh.")
		return
	_run_btn.disabled = true
	_stop_btn.disabled = false


func _log_line(text: String) -> void:
	_log.add_text(text + "\n")


func _on_script_finished(code: int) -> void:
	_run_btn.disabled = false
	_stop_btn.disabled = true
	_log_line("Finished." if code == 0 else "Stopped with exit code %d." % code)
	_reload_from_disk()


## After a script: new NPC folders join the menu, and the current NPC's
## sprite lists and any files the script wrote are read again from disk.
func _reload_from_disk() -> void:
	var names := NPC_Data.npc_names()
	if names.size() != _npc_menu.item_count:
		_npc_menu.clear()
		for n in names:
			_npc_menu.add_item(n)
		_npc_menu.select(maxi(names.find(_npc), 0))
	if _data == null:
		return
	var before := _data.head_sprites.size() + _data.body_sprites.size() + _data.full_sprites.size()
	_data.refresh_sprites(_npc)
	for d in [_data.head_sprites, _data.body_sprites, _data.full_sprites]:
		for pose in d:
			var path: String = d[pose]
			if FileAccess.get_modified_time(path) >= _run_started:
				_fresh.erase(path)
				_disk_tex(path)
	var after := _data.head_sprites.size() + _data.body_sprites.size() + _data.full_sprites.size()
	if after != before:
		_dirty = true  # saved (with any new standard poses) by SAVE, switching NPC or Esc
	_set_mode(_mode)
	_saved.text = "Reloaded art/npc/%s from disk after the script." % _npc
	if after != before:
		_saved.text += " %d new sprite(s), not saved yet." % (after - before)
