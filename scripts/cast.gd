class_name Cast
## Who's who: each speaking character's art (an NPC folder in art/npc/ and
## its data file, data/npc/<npc>.tres) and the UiText id of their name. The
## speaker id is the character's voice folder (audio/<lang>/<speaker>/) and is
## what the game's scripts pass around.
##
## The art is an actor, the speaker a role: man1 plays Jorge. An NPC can play
## more than one character; HoverNames names a sprite by its folder, so it
## shows the first character listed for that NPC (set a "name_id" meta on the
## figure to override).
##
## Faces and poses are asked for by name ("neutral", "happy", "distressed",
## "sad", "sit_profile"...), never by file: the NPC's data file says which
## sprite draws each one (NPC_Data.poses).

## speaker -> {npc: art folder ("" = no art yet, drawn as a stand-in), name: UiText id}
const CAST := {
	"jorge": {"npc": "man1", "name": "person_jorge"},
	"rosa": {"npc": "wom1", "name": "person_rosa"},
	"baker": {"npc": "baker", "name": "person_gabriel"},
	"dress_owner": {"npc": "dress_store_owner", "name": "person_julia"},
	"wine_seller": {"npc": "wine_store_owner", "name": "person_carlos"},
	"maria": {"npc": "", "name": "person_maria"},
	"lucia": {"npc": "wom2", "name": "person_lucia"},
	"isabella": {"npc": "granny", "name": "person_isabella"},
	"juan": {"npc": "man2", "name": "person_juan"},
	"manuel": {"npc": "man3", "name": "person_manuel"},
}


## The speaker's NPC folder ("" if they have no art).
static func npc_for(speaker: String) -> String:
	return CAST.get(speaker, {}).get("npc", "")


## The UiText id of the speaker's name ("" if unknown).
static func name_id(speaker: String) -> String:
	return CAST.get(speaker, {}).get("name", "")


## The UiText id of the name of the first character an NPC folder plays.
static func name_id_for_npc(npc: String) -> String:
	for sp in CAST:
		if CAST[sp]["npc"] == npc:
			return CAST[sp]["name"]
	return ""


## The speaker's NPC_Data (null if they have no art).
static func data(speaker: String) -> NPC_Data:
	var npc := npc_for(speaker)
	return NPC_Data.for_npc(npc) if npc != "" else null


## True if the speaker is drawn from heads and bodies (an NpcFigure).
static func is_head_body(speaker: String) -> bool:
	var d := data(speaker)
	return d != null and d.is_head_body()


## The whole-figure sprite for a pose ("happy" -> baker_Happy.png), for the
## places that draw a speaker whole. A pose now drawn from a head and a body
## falls back to the whole sprite of the same mood (NPC_Data.STANDARD_POSES
## "speaking"), so a promoted NPC still works where they're a plain Sprite2D.
## Falls back to "waiting"; null if there's neither.
static func texture(speaker: String, pose: String) -> Texture2D:
	var d := data(speaker)
	if d == null:
		return null
	var p := d.pose_entry(pose)
	if p.is_empty():
		push_warning("Cast: %s has no pose '%s'" % [speaker, pose])
		p = d.pose_entry("waiting")
	if not p.is_empty() and not d.entry_is_full(p):
		var id: String = NPC_Data.ALIASES.get(pose, pose)
		p = NPC_Data.STANDARD_POSES["speaking"].get(id, [])
		if p.is_empty() or not d.full_sprites.has(p[0]):
			return null
	if p.is_empty() or not d.entry_is_full(p):
		return null
	return d.entry_texture(p)


## Shows a pose on a whole-figure Sprite2D: its feet (the bottom of the
## image) at the node's origin and `height` px tall, whatever the sprite's
## resolution. Returns the texture (null, and the sprite unchanged, if none).
static func dress(s: Sprite2D, speaker: String, pose: String, height: float) -> Texture2D:
	var tex := texture(speaker, pose)
	if tex == null:
		return null
	s.texture = tex
	s.offset = Vector2(0, -tex.get_height() / 2.0)
	s.scale = Vector2.ONE * (height / tex.get_height())
	return tex
