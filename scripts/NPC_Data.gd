# NPC_Data.gd
extends Resource
class_name NPC_Data
## One NPC's sprites and how they fit together: data/npc/<name>.tres, made and
## edited with the Sprite Manager (scenes/tools/sprite_manager.tscn). <name> is
## the NPC's folder in art/npc/.
##
## Three kinds of sprite, by the folder they're in (art/npc/<name>/...):
##   head/   heads (head_sprites), placed on a body by head_offsets
##   body/   headless bodies (body_sprites)
##   full/   complete figures, head included (full_sprites), drawn alone: a
##           head/body NPC's one-off poses (Jorge's and Rosa's Distressed), or
##           every sprite of an NPC drawn whole (Gabriel, Julia, Carlos, the
##           extras)
## Images directly in the NPC's folder are ignored.
## Files are named <name>_<Pose>.png, the NPC's folder name and a PascalCase
## pose ("man1_TalkHappy.png", "dress_store_owner_SitProfile.png"); the pose
## is what follows "<name>_". A pose name is a body pose or a full pose,
## never both.
##
## `poses` names what the game asks for ("waiting", "happy", "pointing") and
## says what draws it: [body or full sprite, closed-mouth head, talking head].
## A full sprite takes no head ("" ""). Callers only use these names, so an
## NPC drawn whole can move to head/body by changing its data file alone.
##
## Every sprite faces the viewer's right (heads, pointing arms, seated and
## profile poses; front-facing ones as they are), so a flipped NPC faces left.
##
## All positions are from the center of the body (or full) sprite, in its own
## pixels.

const DATA_DIR := "res://data/npc/"
const ART_DIR := "res://art/npc/"

## head pose -> texture path
@export var head_sprites: Dictionary = {}
## body pose -> texture path
@export var body_sprites: Dictionary = {}
## full pose -> texture path
@export var full_sprites: Dictionary = {}
## head pose -> {body pose -> Vector2}: where the head's center goes on that body
@export var head_offsets: Dictionary = {}
## head pose -> {body pose -> float}: the head's drawn size on that body, a
## scale of the head sprite (1 = its own size). See head_scale().
@export var head_scales: Dictionary = {}
## body or full pose -> Vector2: where a held prop's center goes in that pose
## (the default spot for a prop with no fit of its own; "Accept" is the Hand)
@export var prop_offsets: Dictionary = {}
## prop name (file name in art/props) -> {body or full pose -> [Vector2 center,
## float height, String layer]}: one prop's own fit in a pose (a hat on the
## head), its height a fraction of the pose sprite's height, its layer "front"
## (drawn over the NPC) or "behind" (under it). See prop_fit().
@export var prop_fits: Dictionary = {}
## worn prop (file name in art/props/worn: hats, glasses) -> {head pose ->
## [Vector2 center, float height, String layer]}: where it sits on that head,
## from the head's center in the head sprite's own pixels, its height a
## fraction of the head sprite's. It follows the head onto every body, and
## Neutral's serves the other front faces. See worn_place(). An NPC drawn whole has no heads: its worn props are prop_fits.
@export var worn_fits: Dictionary = {}
## Where this NPC's worn props start until they have a fit: "Neutral" (front
## faces) and "ProfileSilent" (profiles) -> [Vector2 center, float width], as
## in worn_fits but by width. See set_worn_default().
@export var worn_default: Dictionary = {}
## Props drawn mirrored left to right on this NPC, by name ("old_woman_hat_
## isometric"): ones drawn facing the other way from the NPC's heads. Not in
## the Sprite Manager (it draws and keeps them): edit the list here, with the
## game closed.
@export var flipped_props: Array[String] = []
## Where the clothes are, for coloring them (Outfit): "body/<Pose>" or
## "full/<Pose>" -> {"top": [Vector2...], "bottom": [Vector2...]}. Each Vector2
## is a seed, a point inside a piece of the garment (a sleeve, a pocket), from
## the sprite's center: the piece is flood-filled from there up to its lines.
## Optional "keep": [Vector2...], for clothes drawn black: their thin white
## fold lines are colored over, but not the small white pieces near these
## points (fingers, shoelaces).
## Edited in the Sprite Manager's CLOTHES view. See clothes_for().
@export var clothes: Dictionary = {}
## pose name -> [body or full pose, closed-mouth head, talking head] (see above)
@export var poses: Dictionary = {}

## The NPC's role, which sets the art and poses it should have (STANDARD):
##   extra     doesn't speak: whole sprites, standing and the three seated
##   speaking  speaks, drawn whole: an extra's plus Happy and Distressed
##   main      head/body: the full head and body sets
## Promoting an NPC is changing its tier: the Sprite Catalog then lists the
## art still missing, and the Sprite Manager adds the standard poses to the
## data file as their art arrives (fill_standard_poses, on every save).
@export_enum("extra", "speaking", "main") var tier: String = "extra"

## How NpcFigure.stand_at / sit_at size the figure: false (default) by the
## drawn figure (drawn_height, feet at feet_y), true by the body canvas, its
## bottom edge at the feet (Man1 and Wom1, whose scenes were laid out that way).
@export var size_by_canvas := false

## Names a caller may use for another pose: "neutral" is "waiting".
const ALIASES := {"neutral": "waiting"}

## The talking head that goes with each resting head, for NpcFigure.set_face
## (any head not listed talks with TalkNeutral).
const TALK_HEAD := {
	"Neutral": "TalkNeutral", "NeutralFacing": "TalkNeutral", "Happy": "TalkHappy", "Amused": "TalkHappy",
	"Mischief": "TalkHappy", "Laughing": "Laughing", "Mad": "TalkMad", "Angry": "TalkMad",
	"Asleep": "Asleep", "ProfileSilent": "ProfileTalk", "Sad": "TalkSad",
	"TalkNeutral": "TalkNeutral", "TalkHappy": "TalkHappy", "TalkMad": "TalkMad", "TalkSad": "TalkSad",
	"ProfileTalk": "ProfileTalk",
}

const _SITS := ["SitFacing", "SitIsometric", "SitProfile"]

## The art each tier should have: kind -> pose names.
const STANDARD_ART := {
	"extra": {"full": ["Neutral"] + _SITS},
	"speaking": {"full": ["Neutral", "Happy", "Distressed"] + _SITS},
	"main": {
		"head": ["Neutral", "Happy", "Sad", "Mad", "Angry", "Amused", "Laughing", "Mischief",
			"Sick", "Tired", "Worried", "Startled", "Asleep",
			"TalkNeutral", "TalkHappy", "TalkMad", "TalkSad", "ProfileSilent", "ProfileTalk", "NeutralFacing"],
		"body": ["Neutral", "SideNeutral", "Point", "SidePoint", "PointDown", "PointAtSelf",
			"Accept", "Give", "Joy", "Wave", "Shrug", "ArmsCrossed", "Handshake"] + _SITS,
		"full": ["Distressed"],
	},
}

const _WHOLE_POSES := {
	"waiting": ["Neutral", "", ""],
	"sit_facing": ["SitFacing", "", ""],
	"sit_isometric": ["SitIsometric", "", ""],
	"sit_profile": ["SitProfile", "", ""],
}

## The game poses each tier should have, and what draws them by default.
## Every tier has "waiting" and the three seated poses; every speaking
## character also "happy", "sad" and "distressed", the names callers use
## whatever the NPC. A data file can draw a pose its own way (Jorge's
## "pointing" is SidePoint); the standard only adds poses it doesn't have.
const STANDARD_POSES := {
	"extra": _WHOLE_POSES,
	"speaking": {
		"waiting": ["Neutral", "", ""],
		"happy": ["Happy", "", ""],
		"sad": ["Distressed", "", ""],
		"distressed": ["Distressed", "", ""],
		"sit_facing": ["SitFacing", "", ""],
		"sit_isometric": ["SitIsometric", "", ""],
		"sit_profile": ["SitProfile", "", ""],
	},
	"main": {
		"waiting": ["Neutral", "Neutral", "TalkNeutral"],
		"happy": ["Neutral", "Happy", "TalkHappy"],
		"sad": ["Neutral", "Sad", "TalkSad"],
		"distressed": ["Distressed", "", ""],
		"worried": ["Neutral", "Worried", "TalkNeutral"],
		"laughing": ["Neutral", "Laughing", "Laughing"],
		"asleep": ["Neutral", "Asleep", "Asleep"],
		"asking": ["Accept", "Neutral", "TalkNeutral"],
		"receiving": ["Accept", "Happy", "TalkHappy"],
		"giving": ["Give", "Neutral", "TalkNeutral"],
		"pointing": ["Point", "Neutral", "TalkNeutral"],
		"pointing_down": ["PointDown", "Neutral", "TalkNeutral"],
		"introducing": ["PointAtSelf", "Happy", "TalkHappy"],
		"pleased": ["Joy", "Happy", "TalkHappy"],
		"waving": ["Wave", "Happy", "TalkHappy"],
		"puzzled": ["Shrug", "Amused", "TalkNeutral"],
		"oops": ["Shrug", "Startled", "TalkNeutral"],
		"arms_crossed": ["ArmsCrossed", "Neutral", "TalkNeutral"],
		"annoyed": ["ArmsCrossed", "Mad", "TalkMad"],
		"outraged": ["Shrug", "Mad", "TalkMad"],
		"reading": ["SideNeutral", "ProfileSilent", "ProfileTalk"],
		"sit_facing": ["SitFacing", "Neutral", "TalkNeutral"],
		"sit_isometric": ["SitIsometric", "Neutral", "TalkNeutral"],
		"sit_profile": ["SitProfile", "ProfileSilent", "ProfileTalk"],
	},
}

static var _cache := {}


## The data for the NPC in art/npc/<npc_name>/, loaded once (null if none).
static func for_npc(npc_name: String) -> NPC_Data:
	if not _cache.has(npc_name):
		var path := DATA_DIR + npc_name + ".tres"
		_cache[npc_name] = load(path) if ResourceLoader.exists(path) else null
	return _cache[npc_name]


## The `poses` entry for `pose_id` (through ALIASES), or [] if there's none.
func pose_entry(pose_id: String) -> Array:
	if poses.has(pose_id):
		return poses[pose_id]
	var alias: String = ALIASES.get(pose_id, "")
	return poses[alias] if alias != "" and poses.has(alias) else []


## True if the NPC is drawn from heads and bodies (not whole sprites only).
func is_head_body() -> bool:
	return not body_sprites.is_empty()


## The tier's standard art this NPC doesn't have yet: kind -> [pose names]
## (only kinds with something missing). Read after refresh_sprites.
func missing_art() -> Dictionary:
	var out := {}
	var have := {"head": head_sprites, "body": body_sprites, "full": full_sprites}
	var std: Dictionary = STANDARD_ART.get(tier, {})
	for kind in std:
		var miss := []
		for pose in std[kind]:
			if not have[kind].has(pose):
				miss.append(pose)
		if not miss.is_empty():
			out[kind] = miss
	return out


## The tier's standard game poses the data file doesn't have yet. `drawable`:
## only those whose art exists (fill_standard_poses would add them), or,
## false, only those still waiting for art.
func missing_poses(drawable: bool) -> PackedStringArray:
	var out := PackedStringArray()
	var std: Dictionary = STANDARD_POSES.get(tier, {})
	for p in std:
		if not poses.has(p) and _can_draw(std[p]) == drawable:
			out.append(p)
	return out


## Adds the tier's standard poses the data file lacks, for those whose art
## exists. Never changes a pose already there. Returns how many it added.
func fill_standard_poses() -> int:
	var added := 0
	for p in missing_poses(true):
		poses[p] = STANDARD_POSES[tier][p].duplicate()
		added += 1
	return added


func _can_draw(entry: Array) -> bool:
	if not has_pose(entry[0]):
		return false
	if entry_is_full(entry):
		return true
	return head_sprites.has(entry[1]) and head_sprites.has(entry[2])


## Whether `pose` is drawn from a full sprite. A name can be both a body and
## a full sprite (a promoted NPC's Neutral: the whole figure and the headless
## body); then `prefer_full` decides. Callers with a pose entry use
## entry_is_full / entry_texture, which decide by whether it has heads.
func is_full(pose: String, prefer_full := true) -> bool:
	if full_sprites.has(pose) and body_sprites.has(pose):
		return prefer_full
	return full_sprites.has(pose)


## Whether a `poses` entry [body or full pose, head, talking head] draws a
## full sprite: an entry with heads takes the body when there's one of that
## name, an entry without heads the full sprite.
func entry_is_full(entry: Array) -> bool:
	return is_full(entry[0], entry.size() < 2 or entry[1] == "")


func entry_texture(entry: Array) -> Texture2D:
	return pose_texture(entry[0], entry.size() < 2 or entry[1] == "")


func has_pose(pose: String) -> bool:
	return body_sprites.has(pose) or full_sprites.has(pose)


## The path of a body or full pose's sprite ("" if there's none); a name
## that's both is the full sprite unless not `prefer_full` (see is_full).
func pose_path(pose: String, prefer_full := true) -> String:
	if is_full(pose, prefer_full):
		return full_sprites[pose]
	return body_sprites.get(pose, "")


## The texture for a body or full pose (null if there's none).
func pose_texture(pose: String, prefer_full := true) -> Texture2D:
	var path := pose_path(pose, prefer_full)
	return load(path) if path != "" else null


func head_texture(head: String) -> Texture2D:
	var path: String = head_sprites.get(head, "")
	return load(path) if path != "" else null


## The bottom of the Neutral body's drawn pixels, in body canvas px from its
## top: where the feet stand. Every standing and seated body of an NPC made
## with install_bodies.py shares it.
func feet_y() -> float:
	if _feet_y < 0.0:
		var tex := pose_texture("Neutral", false)
		_feet_y = float(_used(tex).end.y) if tex else 0.0
	return _feet_y


## How tall a pose is drawn, feet to the top of the head, in body canvas px.
func drawn_height(pose_id: String) -> float:
	if _heights.has(pose_id):
		return _heights[pose_id]
	var p := pose_entry(pose_id)
	var h := 0.0
	if not p.is_empty():
		var tex := entry_texture(p)
		if entry_is_full(p):
			h = float(_used(tex).size.y)
		elif tex:
			var head := head_texture(p[1])
			var top := tex.get_height() / 2.0 + head_offset(p[1], p[0]).y \
				+ (_used(head).position.y - head.get_height() / 2.0) * head_scale(p[1], p[0])
			h = feet_y() - top
	_heights[pose_id] = h
	return h


## How tall `head` on `body` is drawn, feet to the top of the head, in body
## canvas px (0 if the NPC doesn't have them).
func head_height(head: String, body := "Neutral") -> float:
	var tex := head_texture(head)
	var b := pose_texture(body, false)
	if tex == null or b == null:
		return 0.0
	return feet_y() - (b.get_height() / 2.0 + head_offset(head, body).y \
		+ (_used(tex).position.y - tex.get_height() / 2.0) * head_scale(head, body))


## How tall a pose looks, the top of the head to the bottom of the pose's
## own art, in body canvas px (drawn_height measures to the standing feet,
## which a seated pose doesn't reach on every NPC's canvas).
func visible_height(pose_id: String) -> float:
	if _visible.has(pose_id):
		return _visible[pose_id]
	var h := 0.0
	var p := pose_entry(pose_id)
	var tex: Texture2D = entry_texture(p) if not p.is_empty() else null
	if tex:
		var r := _used(tex)
		if entry_is_full(p):
			h = float(r.size.y)
		else:
			var head := head_texture(p[1])
			var top := tex.get_height() / 2.0 + head_offset(p[1], p[0]).y \
				+ (_used(head).position.y - head.get_height() / 2.0) * head_scale(p[1], p[0])
			h = r.end.y - top
	_visible[pose_id] = h
	return h


var _feet_y := -1.0
var _heights := {}
var _visible := {}


static func _used(tex: Texture2D) -> Rect2i:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	return img.get_used_rect()


func has_head_offset(head: String, body: String) -> bool:
	return head_offsets.has(head) and head_offsets[head].has(body)


## Where `head` goes on `body`. With none saved for the pair: the Neutral
## head's offset on that body, then `head` on the Neutral body, then zero.
func head_offset(head: String, body: String) -> Vector2:
	if has_head_offset(head, body):
		return head_offsets[head][body]
	if has_head_offset("Neutral", body):
		return head_offsets["Neutral"][body]
	if has_head_offset(head, "Neutral"):
		return head_offsets[head]["Neutral"]
	return Vector2.ZERO


func set_head_offset(head: String, body: String, at: Vector2) -> void:
	if not head_offsets.has(head):
		head_offsets[head] = {}
	head_offsets[head][body] = at


## Whether head_offset() finds a saved spot, the pair's or a fallback's,
## rather than its last resort (zero, the body's center).
func has_any_head_offset(head: String, body: String) -> bool:
	return has_head_offset(head, body) or has_head_offset("Neutral", body) or has_head_offset(head, "Neutral")


func has_head_scale(head: String, body: String) -> bool:
	return head_scales.has(head) and head_scales[head].has(body)


## The size `head` is drawn at on `body` (a scale of the head sprite). With
## none saved for the pair: the Neutral head's on that body, then `head`'s on
## the Neutral body, then the Neutral head's on the Neutral body, then 1. So
## one size on the Neutral pair serves every head and body until one differs.
func head_scale(head: String, body: String) -> float:
	for pair in [[head, body], ["Neutral", body], [head, "Neutral"], ["Neutral", "Neutral"]]:
		if has_head_scale(pair[0], pair[1]):
			return float(head_scales[pair[0]][pair[1]])
	return 1.0


func set_head_scale(head: String, body: String, s: float) -> void:
	if not head_scales.has(head):
		head_scales[head] = {}
	head_scales[head][body] = s


## Props are held, unless they're in art/props/worn/.
const PROPS_DIR := "res://art/props/"
const WORN_DIR := "res://art/props/worn/"

## The "<SitPose>" a whole sprite's seated variant belongs to ("SitFacing" for
## "SitFacingTalkSad"), or the pose itself.
static func base_pose(pose: String) -> String:
	for sit in _SITS:
		if pose.begins_with(sit):
			return sit
	return pose


func prop_offset(pose: String) -> Vector2:
	return prop_offsets.get(pose, Vector2.ZERO)


## A prop's drawn height when it has no fit of its own, as a fraction of the
## pose sprite's height.
const PROP_HEIGHT := 0.18

## [Vector2 center, float height, String layer] for `prop` in `pose`: its own
## fit if saved (a seated variant's falls back to the plain seated pose's),
## else the pose's held-prop spot at PROP_HEIGHT, in front.
## (A fit saved before layers existed is in front.)
func prop_fit(prop: String, pose: String) -> Array:
	var f: Dictionary = prop_fits.get(prop, {})
	for p in [pose, base_pose(pose)]:
		if f.has(p):
			var fit: Array = f[p]
			return [fit[0], fit[1], fit[2] if fit.size() > 2 else "front"]
	return [prop_offset(pose), PROP_HEIGHT, "front"]


func has_prop_fit(prop: String, pose: String) -> bool:
	return prop_fits.has(prop) and prop_fits[prop].has(pose)


func set_prop_fit(prop: String, pose: String, at: Vector2, height: float, layer := "front") -> void:
	if not prop_fits.has(prop):
		prop_fits[prop] = {}
	prop_fits[prop][pose] = [at, height, layer]


## Where a worn prop starts when neither it nor the NPC has anything saved: its
## height and how far its center is above the head's, as fractions of the head
## sprite's height.
const WORN_START := [0.45, -0.4]

static func _is_profile(head: String) -> bool:
	return head.begins_with("Profile")


## The head whose fit `head` uses for a worn `prop`: its own, else (a profile
## head) ProfileSilent's, else Neutral's; "" if none is saved.
func worn_source(prop: String, head: String) -> String:
	return _worn_head(worn_fits.get(prop, {}), head)


func _worn_head(saved: Dictionary, head: String) -> String:
	for h in ([head, "ProfileSilent", "Neutral"] if _is_profile(head) else [head, "Neutral"]):
		if saved.has(h):
			return h
	return ""


## Where a worn `prop` (drawn with `tex`) goes with `head` on `body`: [Vector2
## center, float height, String layer], the center from the body's center and
## both in the body sprite's pixels. A fit made on another head (worn_source)
## keeps the size it has on that one and its place against the top of the
## head, so a hat doesn't change or drift with the face. With no fit it's the
## NPC's default (worn_default), else WORN_START.
func worn_place(prop: String, tex: Texture2D, head: String, body: String) -> Array:
	var from := worn_source(prop, head)
	var fit: Array
	if from != "":
		fit = worn_fits[prop][from]
	else:
		from = _worn_head(worn_default, head)
		if from != "":
			var d: Array = worn_default[from]  # [center, width]
			fit = [d[0], d[1] * tex.get_height() / tex.get_width(), "front"]
		else:
			from = "ProfileSilent" if _is_profile(head) and head_sprites.has("ProfileSilent") else "Neutral"
			if not head_sprites.has(from):
				from = head
			fit = [Vector2(0, head_texture(from).get_height() * WORN_START[1]), WORN_START[0], "front"]
	var s := head_scale(from, body)
	var at: Vector2 = head_offset(head, body) + fit[0] * s
	if from != head:
		at += _crown(head) * head_scale(head, body) - _crown(from) * s
	return [at, fit[1] * head_texture(from).get_height() * s, fit[2] if fit.size() > 2 else "front"]


## A place in the body's pixels (as worn_place gives it) as `head`'s own fit.
func worn_fit_at(head: String, body: String, at: Vector2, height: float) -> Array:
	var s := head_scale(head, body)
	return [(at - head_offset(head, body)) / s, height / (head_texture(head).get_height() * s)]


## Makes the size and place a worn prop has here the start for the NPC's other
## worn props that have no fit: front faces from Neutral's, profiles from
## ProfileSilent's. `width` is the prop's drawn width; props are matched by it.
func set_worn_default(head: String, body: String, at: Vector2, width: float) -> void:
	var to := "ProfileSilent" if _is_profile(head) else "Neutral"
	if to != head:
		at += _crown(to) * head_scale(to, body) + head_offset(to, body) - _crown(head) * head_scale(head, body) - head_offset(head, body)
	worn_default[to] = worn_fit_at(to, body, at, width)


## The top of a head, where a hat sits, from the sprite's center in its pixels:
## the first row of solid pixels, and the middle of the head a little below.
func _crown(head: String) -> Vector2:
	var path: String = head_sprites.get(head, "")
	if _crowns.has(path):
		return _crowns[path]
	var img := head_texture(head).get_image()
	if img.is_compressed():
		img.decompress()
	var r := img.get_used_rect()
	var top := r.position.y
	while top < r.end.y - 1 and _solid_span(img, top, r).x < 0:
		top += 1  # faint specks above the hair
	var span := _solid_span(img, mini(top + int(r.size.x * 0.15), r.end.y - 1), r)
	var c := Vector2((span.x + span.y + 1) / 2.0, top) - Vector2(img.get_size()) / 2.0
	_crowns[path] = c
	return c

static var _crowns := {}


## The first and last solid pixel of a row within `r`, or (-1, -1).
static func _solid_span(img: Image, y: int, r: Rect2i) -> Vector2i:
	var out := Vector2i(-1, -1)
	for x in range(r.position.x, r.end.x):
		if img.get_pixel(x, y).a > 0.5:
			if out.x < 0:
				out.x = x
			out.y = x
	return out


func set_worn_fit(prop: String, head: String, at: Vector2, height: float, layer := "front") -> void:
	if not worn_fits.has(prop):
		worn_fits[prop] = {}
	worn_fits[prop][head] = [at, height, layer]


static func clothes_key(pose: String, full: bool) -> String:
	return ("full/" if full else "body/") + pose


## The clothes seeds for a body or full pose, or {} if it has none. A seated
## variant (SitFacingHappy) uses the plain seated pose's: only its face differs.
func clothes_for(pose: String, full: bool) -> Dictionary:
	for p in [pose, base_pose(pose)]:
		var c: Dictionary = clothes.get(clothes_key(p, full), {})
		if not c.is_empty():
			return c
	return {}


func is_flipped(prop: String) -> bool:
	return prop in flipped_props


## Rebuilds the three sprite lists from the NPC's art folder (editor only:
## an exported game can't list res:// images). Offsets and sizes are kept.
func refresh_sprites(npc_name: String) -> void:
	var root := ART_DIR + npc_name
	head_sprites = _scan(root + "/head", npc_name)
	body_sprites = _scan(root + "/body", npc_name)
	full_sprites = _scan(root + "/full", npc_name)


## NPC folder names in art/npc/, sorted (editor only).
static func npc_names() -> PackedStringArray:
	var dir := DirAccess.open(ART_DIR)
	if dir == null:
		return PackedStringArray()
	var names := dir.get_directories()
	names.sort()
	return names


## "man1_TalkHappy.png" -> "TalkHappy" for npc_name "man1". A file that
## doesn't start with "<npc_name>_" falls back to the part after the last "_".
static func pose_name(file: String, npc_name := "") -> String:
	var base := file.get_file().get_basename()
	if npc_name != "" and base.begins_with(npc_name + "_"):
		return base.substr(npc_name.length() + 1)
	var i := base.rfind("_")
	return base.substr(i + 1) if i >= 0 else base


static func _scan(dir_path: String, npc_name := "") -> Dictionary:
	var out := {}
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp"]:
			out[pose_name(f, npc_name)] = dir_path + "/" + f
	return out
