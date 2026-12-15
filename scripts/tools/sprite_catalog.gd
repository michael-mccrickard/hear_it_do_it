extends Node
## Sprite Catalog (scenes/tools/sprite_catalog.tscn; open it and press F6).
## Every NPC in art/npc with all its sprites, by kind (head, body, full), each
## with its pose name. Read straight from the folders, so new art shows up
## before it's in a data file. Under each NPC's name: its tier (from its data
## file; "extra" without one), the standard art still missing for that tier
## (NPC_Data.STANDARD_ART), and standard poses whose art is there but that
## aren't in the data file yet (open the NPC in the Sprite Manager and save). Esc goes back to the screen it was opened from (or quits).

const THUMB := Vector2(96, 96)
const LAYER := 9  # over the game's HUD and captions, under the dashboard (10)
const MISSING := Color(0.75, 0.12, 0.1)


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = LAYER
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.93, 0.92, 0.88)
	bg.size = Vector2(1280, 720)
	layer.add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(1280, 720)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layer.add_child(scroll)
	var main := VBoxContainer.new()
	main.custom_minimum_size = Vector2(1250, 0)
	main.add_theme_constant_override("separation", 6)
	scroll.add_child(main)

	var names := NPC_Data.npc_names()
	if names.is_empty():
		main.add_child(_label("No NPC folders in " + NPC_Data.ART_DIR, 24))
	for npc in names:
		var data := NPC_Data.new()
		var saved := NPC_Data.for_npc(npc)
		if saved:
			data.tier = saved.tier
			data.poses = saved.poses
		data.refresh_sprites(npc)
		main.add_child(_label("%s   (%s)" % [npc, data.tier], 26))
		var missing := data.missing_art()
		for kind in ["head", "body", "full"]:
			if missing.has(kind):
				main.add_child(_label("    missing %s: %s" % [kind, ", ".join(missing[kind])], 18, MISSING))
		var unsaved := data.missing_poses(true)
		if saved and not unsaved.is_empty():
			main.add_child(_label("    poses to add (save in the Sprite Manager): " + ", ".join(unsaved), 18, MISSING))
		for kind in [["head", data.head_sprites], ["body", data.body_sprites], ["full", data.full_sprites]]:
			var sprites: Dictionary = kind[1]
			if sprites.is_empty():
				continue
			main.add_child(_label("    %s (%d)" % [kind[0], sprites.size()], 18))
			var row := HFlowContainer.new()
			row.add_theme_constant_override("h_separation", 10)
			main.add_child(row)
			var poses := sprites.keys()
			poses.sort()
			for pose in poses:
				row.add_child(_thumb(load(sprites[pose]), pose))
		main.add_child(HSeparator.new())


func _label(text: String, font_size: int, color := Color(0.15, 0.15, 0.15)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _thumb(tex: Texture2D, pose: String) -> Control:
	var vb := VBoxContainer.new()
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = THUMB
	vb.add_child(tr)
	var l := _label(pose, 14)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(THUMB.x, 0)
	vb.add_child(l)
	return vb


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	var k: int = event.keycode
	if (k >= KEY_0 and k <= KEY_9) or (k >= KEY_KP_0 and k <= KEY_KP_9):
		get_viewport().set_input_as_handled()  # not the game's debug jumps
	elif k == KEY_ESCAPE:
		Dashboard.close_tool()
