class_name Outfit
## Colors an NPC's clothes: a top and a bottom (shirt and pants), each in any
## color, over the same art.
##
## The data file says where the clothes are: NPC_Data.clothes, a few seed
## points per garment, placed in the Sprite Manager's CLOTHES view. From them
## the sprite is flood-filled once into a small mask (kept for as long as the
## game runs), and shaders/outfit.gdshader colors through it. Nothing is saved to
## disk, so new art needs no rebuilding, only a look at its seeds.
##
## Callers use NpcFigure.set_clothes(top, bottom) or, for a whole sprite on a
## Sprite2D, Outfit.wear().

const SHADER: Shader = preload("res://shaders/outfit.gdshader")
const PARTS := ["top", "bottom"]
## A garment left the way it's drawn.
const AS_DRAWN := Color(0, 0, 0, 0)

## The mask's longest side, px.
const WORK := 384
## Brighter than this (green, 0-255) is white. High, so faint gray lines
## still stop the fill.
const WHITE := 160
## Black clothes: the outline left black around them, as a fraction of the
## sprite's height.
const OUTLINE := 0.011

## Black clothes: a separate white piece no more than twice this thick (a
## fraction of the height) is a fold line or a button, part of the garment.
## Fingers are thin too, but they're one piece with the hand.
const FOLD := 0.0055
## How far a "keep" point reaches (a fraction of the height): the white
## pieces within it aren't folds.
const KEEP := 0.04

## Seeds + sprite size -> {mask, dark}. Not by file: a seated pose's variants
## (SitFacingHappy) share its seeds and its clothes, so they share its mask.
static var _masks := {}


## Dresses a Sprite2D showing the NPC's `pose` (a body or full pose; `full`
## says which): sets or clears its material. AS_DRAWN leaves a garment alone.
## A pose with no seeds stays as drawn, with a warning.
static func wear(s: Sprite2D, data: NPC_Data, pose: String, full: bool, top: Color, bottom: Color) -> void:
	s.material = null
	if (top.a == 0.0 and bottom.a == 0.0) or s.texture == null:
		return
	var seeds := data.clothes_for(pose, full)
	if seeds.is_empty():
		push_warning("Outfit: no clothes seeds on %s (add them in the Sprite Manager, CLOTHES)" % s.texture.resource_path.get_file())
		return
	var key := str(s.texture.get_size()) + str(seeds)
	if not _masks.has(key):
		_masks[key] = build(s.texture.get_image(), seeds)
	s.material = make_material(_masks[key], top, bottom)


static func make_material(made: Dictionary, top: Color, bottom: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("mask", made["mask"])
	m.set_shader_parameter("top_color", top)
	m.set_shader_parameter("bottom_color", bottom)
	m.set_shader_parameter("top_dark", made["dark"][0])
	m.set_shader_parameter("bottom_dark", made["dark"][1])
	return m


## Floods `src` from `seeds` (an NPC_Data.clothes entry) into a mask:
## {mask: ImageTexture (red top, green bottom), dark: [top, bottom] drawn black}.
static func build(src: Image, seeds: Dictionary) -> Dictionary:
	var full := Vector2(src.get_size())
	var img := _small(src)
	var size := img.get_size()
	var px := img.get_data()
	var out := PackedByteArray()
	out.resize(size.x * size.y * 2)
	var dark := [false, false]
	var keep: Array = seeds.get("keep", []).map(func(at): return _to_small(at, full, size))
	for ch in PARTS.size():
		var spots: Array = seeds.get(PARTS[ch], [])
		if spots.is_empty():
			continue
		dark[ch] = is_dark(src, spots[0])
		var walk := _walkable(px, size, dark[ch], keep)
		for at: Vector2 in spots:
			_fill(walk, size, _to_small(at, full, size), out, ch)
		if dark[ch]:
			_soften(out, size, ch)
		else:
			_spread(out, size, ch)
	var mask := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RG8, out)
	return {"mask": ImageTexture.create_from_image(mask), "dark": dark}


## A point from the sprite's center as a pixel of the small copy.
static func _to_small(at: Vector2, full: Vector2, size: Vector2i) -> Vector2i:
	return Vector2i((at + full / 2.0) * Vector2(size) / full).clamp(Vector2i.ZERO, size - Vector2i.ONE)


## Whether the sprite is black at `at` (from its center).
static func is_dark(src: Image, at: Vector2) -> bool:
	var p := Vector2i(at + Vector2(src.get_size()) / 2.0).clamp(Vector2i.ZERO, src.get_size() - Vector2i.ONE)
	if src.is_compressed():
		src.decompress()
	return src.get_pixelv(p).g8 <= WHITE


static func _small(src: Image) -> Image:
	var img: Image = src.duplicate()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	var k := float(WORK) / maxi(img.get_width(), img.get_height())
	if k < 1.0:
		img.resize(roundi(img.get_width() * k), roundi(img.get_height() * k), Image.INTERPOLATE_TRILINEAR)
	return img


## 1 where a fill may go. Black clothes run into the outlines, so for them
## the fold lines are counted in, then the black is shrunk by the outline's
## width: that leaves the outline out and cuts the thin lines loose.
static func _walkable(px: PackedByteArray, size: Vector2i, dark: bool, keep: Array) -> PackedByteArray:
	var walk := PackedByteArray()
	walk.resize(size.x * size.y)
	for i in walk.size():
		if px[i * 4 + 3] > 127 and (px[i * 4 + 1] > WHITE) != dark:
			walk[i] = 1
	if not dark:
		return walk
	_add_folds(walk, px, size, keep)
	var depth := _distance(walk, size, 0)
	var edge := maxf(1.0, OUTLINE * size.y)
	for i in walk.size():
		walk[i] = 1 if depth[i] > edge else 0
	return walk


## Adds the thin white pieces (FOLD) to the black in `walk`, but not those
## near a `keep` point.
static func _add_folds(walk: PackedByteArray, px: PackedByteArray, size: Vector2i, keep: Array) -> void:
	var white := PackedByteArray()
	white.resize(walk.size())
	for i in white.size():
		white[i] = 1 if walk[i] == 0 and px[i * 4 + 3] > 127 else 0
	var depth := _distance(white, size, 0)
	var thin := maxf(1.5, FOLD * size.y)
	var reach := KEEP * size.y
	for start in white.size():
		if white[start] == 0:
			continue
		var piece := PackedInt32Array([start])
		white[start] = 0
		var deepest := 0.0
		var kept := false
		var n := 0
		while n < piece.size():
			var i := piece[n]
			n += 1
			deepest = maxf(deepest, depth[i])
			for k: Vector2i in keep:
				kept = kept or Vector2(k).distance_to(Vector2(i % size.x, i / size.x)) <= reach
			for j: int in [i - 1, i + 1, i - size.x, i + size.x]:
				if j >= 0 and j < white.size() and white[j]:
					white[j] = 0
					piece.push_back(j)
		if deepest <= thin and not kept:
			for i in piece:
				walk[i] = 1


## Each pixel's distance to the nearest one whose value is `to` (two passes,
## close enough to round).
static func _distance(walk: PackedByteArray, size: Vector2i, to: int) -> PackedFloat32Array:
	var w := size.x
	var d := PackedFloat32Array()
	d.resize(walk.size())
	for i in d.size():
		# Off the image is empty.
		var rim := i < w or i >= d.size() - w or i % w == 0 or i % w == w - 1
		d[i] = 0.0 if walk[i] == to or (rim and to == 0) else 1e6
	for y in range(1, size.y - 1):
		for i in range(y * w + 1, y * w + w - 1):
			if d[i] > 0.0:
				d[i] = minf(d[i], minf(minf(d[i - 1], d[i - w]) + 1.0, minf(d[i - w - 1], d[i - w + 1]) + 1.414))
	for y in range(size.y - 2, 0, -1):
		for i in range(y * w + w - 2, y * w, -1):
			if d[i] > 0.0:
				d[i] = minf(d[i], minf(minf(d[i + 1], d[i + w]) + 1.0, minf(d[i + w - 1], d[i + w + 1]) + 1.414))
	return d


static func _fill(walk: PackedByteArray, size: Vector2i, from: Vector2i, out: PackedByteArray, ch: int) -> void:
	var stack := PackedInt32Array([from.y * size.x + from.x])
	while not stack.is_empty():
		var i := stack[-1]
		stack.resize(stack.size() - 1)
		if walk[i] == 0 or out[i * 2 + ch] != 0:
			continue
		out[i * 2 + ch] = 255
		var x := i % size.x
		if x > 0:
			stack.push_back(i - 1)
		if x < size.x - 1:
			stack.push_back(i + 1)
		if i >= size.x:
			stack.push_back(i - size.x)
		if i < walk.size() - size.x:
			stack.push_back(i + size.x)


## White clothes: one pixel out, under the outline (black times a color is
## still black), so no white rim shows.
static func _spread(out: PackedByteArray, size: Vector2i, ch: int) -> void:
	var was := out.duplicate()
	var row := size.x * 2
	for i in range(row + ch, out.size() - row, 2):
		if was[i] == 0 and (was[i - 2] or was[i + 2] or was[i - row] or was[i + row]):
			out[i] = 255


## Black clothes: averages the edge over a few pixels, for a smooth outline.
static func _soften(out: PackedByteArray, size: Vector2i, ch: int) -> void:
	for step in [2, size.x * 2]:
		for n in 2:
			var was := out.duplicate()
			for i in range(step + ch, out.size() - step, 2):
				out[i] = (was[i - step] + was[i] + was[i + step]) / 3
