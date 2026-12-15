class_name SpriteNormalizer
## Puts a sprite on its NPC's standard canvas, at the right size: the Sprite
## Manager's NORMALIZE. The canvas is the size of the NPC's Neutral sprite of
## the same kind (a head on the Neutral head's, a body on the Neutral body's;
## a full sprite on the Neutral full sprite's if there is one, else the
## Neutral body's), so every sprite of a kind shares one canvas and a head
## offset means the same on every body.
##
## guess() is the first try: a head scaled so its height is the Neutral
## head's, centered where the Neutral head is; a standing body scaled to the
## Neutral body's height with its feet on the Neutral's feet (centered on the
## feet, not the whole figure, so an arm out to one side doesn't pull it
## over); a seated body (pose "Sit…") at the scale that makes SitFacing's
## shoulders as wide as the Neutral body's (seated art can be drawn with
## other proportions than its height suggests, and the three seated poses
## are drawn at one scale, so all three use SitFacing's; without a SitFacing,
## its own shoulders against Neutral's, or SideNeutral's for SitProfile); a full
## sprite measured against the Neutral body plus the Neutral head. The Sprite
## Manager lets you adjust it before render() writes it.
##
## The original is copied to ~/hear_it_bin/sprite_originals/<npc>/ before a
## sprite is first rewritten, and normalizing again starts from that copy, so
## resizing twice never loses quality. A sprite that isn't canvas-sized is new
## art: it's used as it is and replaces the old copy.

## A pixel counts as part of the figure from this alpha up.
const ALPHA := 0.5
## Shoulder width is measured over this band of the figure's height, from the top.
const SHOULDER_BAND := Vector2(0.10, 0.20)
## The analysis works on a copy no bigger than this (longest side).
const ANALYZE_SIZE := 320


## An image file (res:// or absolute) read straight from disk, as RGBA8, or
## null. Not the imported texture, so it's current even before Godot
## reimports a rewritten file.
static func load_image(path: String) -> Image:
	var abs_path := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(abs_path):
		return null
	var img := Image.load_from_file(abs_path)
	if img:
		img.convert(Image.FORMAT_RGBA8)
	return img


## Where a sprite's original is kept: ~/hear_it_bin/sprite_originals/<npc>/<file>
## (hear_it_bin beside the project folder).
static func backup_path(res_path: String, npc: String) -> String:
	var project := ProjectSettings.globalize_path("res://").rstrip("/")
	return project.get_base_dir() + "/hear_it_bin/sprite_originals/" + npc + "/" + res_path.get_file()


## The image to normalize from: the kept original if the sprite is already
## canvas-sized and an original exists, else the sprite itself. Returns
## {image, from_backup}.
static func source_for(res_path: String, npc: String, canvas: Vector2i) -> Dictionary:
	var cur := load_image(res_path)
	var bak := backup_path(res_path, npc)
	if cur and cur.get_size() == canvas and FileAccess.file_exists(bak):
		var orig := load_image(bak)
		if orig:
			return {"image": orig, "from_backup": true}
	return {"image": cur, "from_backup": false}


## Copies the sprite file as it is now to its backup_path (replacing an older copy).
static func backup(res_path: String, npc: String) -> Error:
	var bak := backup_path(res_path, npc)
	DirAccess.make_dir_recursive_absolute(bak.get_base_dir())
	return DirAccess.copy_absolute(ProjectSettings.globalize_path(res_path), bak)


## The figure's extent in the image: {rect: Rect2 of the opaque pixels,
## feet_x: the middle of the opaque pixels in the bottom 8% of the figure,
## shoulders: the average width of the opaque pixels in SHOULDER_BAND}, or
## {} for an empty image.
static func analyze(img: Image) -> Dictionary:
	var f := 1.0
	var a := img
	var longest := maxi(img.get_width(), img.get_height())
	if longest > ANALYZE_SIZE:
		f = float(longest) / ANALYZE_SIZE
		a = img.duplicate()
		a.resize(maxi(1, roundi(img.get_width() / f)), maxi(1, roundi(img.get_height() / f)), Image.INTERPOLATE_BILINEAR)
	var w := a.get_width()
	var h := a.get_height()
	var x0 := w
	var y0 := h
	var x1 := -1
	var y1 := -1
	for y in h:
		for x in w:
			if a.get_pixel(x, y).a >= ALPHA:
				x0 = mini(x0, x)
				x1 = maxi(x1, x)
				y0 = mini(y0, y)
				y1 = maxi(y1, y)
	if x1 < 0:
		return {}
	var band := maxi(1, roundi((y1 - y0 + 1) * 0.08))
	var sum := 0.0
	var n := 0
	for y in range(y1 - band + 1, y1 + 1):
		for x in range(x0, x1 + 1):
			if a.get_pixel(x, y).a >= ALPHA:
				sum += x
				n += 1
	var feet := (sum / n + 0.5) if n > 0 else (x0 + x1 + 1) / 2.0
	var hgt := y1 - y0 + 1
	var widths := 0.0
	var rows := 0
	for y in range(y0 + int(hgt * SHOULDER_BAND.x), y0 + int(hgt * SHOULDER_BAND.y) + 1):
		var l := -1
		var r := -1
		for x in range(x0, x1 + 1):
			if a.get_pixel(x, y).a >= ALPHA:
				if l < 0:
					l = x
				r = x
		if l >= 0:
			widths += r - l + 1
			rows += 1
	return {"rect": Rect2(x0 * f, y0 * f, (x1 - x0 + 1) * f, hgt * f), "feet_x": feet * f,
		"shoulders": (widths / rows if rows > 0 else float(x1 - x0 + 1)) * f}


## The point of the source that stays put when the size changes: a head's
## center, a body's feet.
static func anchor(kind: String, src: Dictionary) -> Vector2:
	var r: Rect2 = src["rect"]
	return r.get_center() if kind == "head" else Vector2(src["feet_x"], r.end.y)


## The first try: {scale, offset}, where a source pixel p lands on the canvas
## at offset + p * scale. `ref` is the analysis of the canvas's Neutral sprite;
## `extra_h` is added to its height (a full sprite measured on a body: the
## Neutral head's height). For a seated pose, `facing` is the analysis of
## the SitFacing original and `side` that of the SideNeutral body (either
## may be {}).
static func guess(kind: String, pose: String, src: Dictionary, ref: Dictionary, extra_h := 0.0, facing := {}, side := {}) -> Dictionary:
	var sr: Rect2 = src["rect"]
	var rr: Rect2 = ref["rect"]
	var s := (rr.size.y + extra_h) / sr.size.y
	if pose.begins_with("Sit"):
		if not facing.is_empty():
			s = ref["shoulders"] / facing["shoulders"]
		elif pose == "SitProfile" and not side.is_empty():
			s = side["shoulders"] / src["shoulders"]
		else:
			s = ref["shoulders"] / src["shoulders"]
	var at := rr.get_center() if kind == "head" else Vector2(ref["feet_x"], rr.end.y)
	return {"scale": s, "offset": at - anchor(kind, src) * s}


## The source drawn on a transparent canvas of `canvas` size at `scale`,
## `offset` (see guess). Halves in steps before the last resample so a big
## reduction stays smooth; the transparent pixels' colors are fixed first so
## no gray fringe bleeds in.
static func render(src: Image, scale: float, offset: Vector2, canvas: Vector2i) -> Image:
	var img := src.duplicate()
	img.fix_alpha_edges()
	var tw := maxi(1, roundi(img.get_width() * scale))
	var th := maxi(1, roundi(img.get_height() * scale))
	while img.get_width() >= tw * 2 and img.get_height() >= th * 2:
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	img.resize(tw, th, Image.INTERPOLATE_LANCZOS)
	var out := Image.create_empty(canvas.x, canvas.y, false, Image.FORMAT_RGBA8)
	out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(roundi(offset.x), roundi(offset.y)))
	return out
