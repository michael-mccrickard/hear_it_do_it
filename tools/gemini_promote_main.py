#!/usr/bin/env python3
"""Promote an extra to a main (head/body) NPC: Gemini draws the NPC's heads and bodies in
the poses another main NPC has (default: wom1, Rosa), starting from the NPC's own starter
art, head/<npc>_Neutral.png and body/<npc>_Neutral.png, with the NPC's own bold line weight.

Run from the Sprite Manager (RUN SCRIPT...) or Terminal, so ~/.zshrc's GEMINI_API_KEY is loaded:
	~/hear_it_do_it/tools/gemini_promote_main.py wom2 --dry-run          # the plan and prompts, no API call
	~/hear_it_do_it/tools/gemini_promote_main.py wom2                    # every standard head/body/full pose missing
	~/hear_it_do_it/tools/gemini_promote_main.py wom2 --kind head        # only heads (or body, full)
	~/hear_it_do_it/tools/gemini_promote_main.py wom2 Happy Sad          # these poses (in every kind that has them)
	~/hear_it_do_it/tools/gemini_promote_main.py wom2 --kind body Wave --force   # a reroll
	~/hear_it_do_it/tools/gemini_promote_main.py wom2 --kind head Happy --from-raw wom2_head_Happy_02.png
	~/hear_it_do_it/tools/gemini_promote_main.py wom2 --ref man1 --full-ref baker   # other pose sources
	~/hear_it_do_it/tools/gemini_promote_main.py man2 NeutralFacing   # Neutral turned to face the viewer (angle from wom2)

Per kind:
  head: image 1 = head/<npc>_Neutral.png, image 2 = the ref's head in that expression.
        Sized so head height / Neutral head height matches the ref's. -> head/<npc>_<Pose>.png
  body: image 1 = body/<npc>_Neutral.png (headless), image 2 = the ref's body in that pose.
        Sized by the ref's pose/Neutral body height ratio. -> body/<npc>_<Pose>.png
        A seated body (SitFacing ...) is an edit of the NPC's own full sit sprite with the head
        taken off, sized to keep its legs as wide as the full sprite's.
        A body pose whose name is already a full sprite (wom2's SitFacing ...) is made too;
        --skip-full-names skips those (a pose name should end up a body or a full sprite, not both).
  head and body poses: every pose in the ref's head/ and body/ folders (standard order first).
  full: Distressed, image 1 = full/<npc>_Neutral.png, image 2 = --full-ref's (default
        dress_store_owner) full sprite. Sized so the feet are as wide as the full Neutral's.
        -> full/<npc>_<Pose>.png (make it before deleting the NPC's full Neutral)

--keep-build (bodies only): keeps the NPC's own build instead of picking up the ref's.
	~/hear_it_do_it/tools/gemini_promote_main.py wine_store_owner Shrug --keep-build --trial
  Poses that only move the arms (ARM_EDITS) are asked as an EDIT of the NPC's Neutral body, and the
  ref's body is NOT sent: Gemini traces its outline whatever the prompt says. The arm goes to the viewer's
  right, as in all the NPC art (check each result: flip any that comes out facing left). Sized so the feet are as
  wide as the Neutral's (the legs haven't changed), not by the ref's height.
  SideNeutral, SidePoint, Handshake and Joy still need the ref for the pose, so it's sent squeezed or
  stretched to the NPC's leg width, and the prompt says which of the two is stockier, both measured on the
  Neutrals (--slim sets the factor by hand). Pick the --ref with the closest build and a visible neck:
  wine_store_owner or wom2 for lean characters. SideNeutral and SidePoint are sized to the
  Neutral's height, the others by the ref's ratio measured without stray specks.
  --starter FILE uses another Neutral body to draw from (e.g. one with a cleaned-up neck).
  --trial writes to gemini_promote/trial/ and leaves the project alone.

Then (as gemini_copy_poses.py, whose image code this uses): background keyed out (measured from
the border), specks cleared, cropped, sized, LINE WEIGHT checked against the starter at the same
scale and grown if Gemini drew them thinner (--no-thicken skips it, --line-px sets it), padded
30 px, saved as a transparent PNG. Raw images: ~/hear_it_bin/gemini_promote/<npc>_<kind>_<Pose>_NN.png
(and _thin before thickening). Replaced sprites are backed up to ~/hear_it_bin/_<npc>_promote_backup_<date>/.
Afterwards: NORMALIZE new art in the Sprite Manager if needed, place the heads, SAVE.
"""
import argparse, datetime, io, shutil, sys
from pathlib import Path
from PIL import Image
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gemini_copy_poses as g  # Gemini call, background key, crop, line weight

HOME = Path.home()
NPC_DIR = HOME / "hear_it_do_it" / "art" / "npc"
RAW_DIR = HOME / "hear_it_bin" / "gemini_promote"

# NPC_Data.STANDARD_ART["main"]
STANDARD = {
	"head": ["Neutral", "Happy", "Sad", "Mad", "Angry", "Amused", "Laughing", "Mischief",
		"Sick", "Tired", "Worried", "Startled", "Asleep",
		"TalkNeutral", "TalkHappy", "TalkMad", "TalkSad", "ProfileSilent", "ProfileTalk", "NeutralFacing"],
	"body": ["Neutral", "SideNeutral", "Point", "SidePoint", "PointDown", "PointAtSelf",
		"Accept", "Give", "Joy", "Wave", "Shrug", "ArmsCrossed", "Handshake",
		"SitFacing", "SitIsometric", "SitProfile"],
	"full": ["Distressed"],
}
SITS = {"SitFacing", "SitIsometric", "SitProfile"}

DESC = {
	"wom2": {
		"head": "a young woman's head: a black chin-length wavy bob with bangs swept to one side, round face, small ears",
		"body": "a young woman's body with no head: a black long-sleeved top, white trousers and black flat shoes",
		"full": "a young woman with a black chin-length wavy bob, a black long-sleeved top, white trousers and black flat shoes",
	},
	"man3": {
		"head": "a man's head: short curly black hair, black rectangular glasses, a round face, small ears, clean-shaven",
		"body": "a man's body with no head: a black V-neck sweater vest over a white long-sleeved collared shirt with a black tie, white trousers and black shoes",
		"full": "a man with short curly black hair and black rectangular glasses, a black V-neck sweater vest over a white shirt and black tie, white trousers and black shoes",
	},
	"granny": {
		"head": "an old woman's head: short curly white hair, a round face with wrinkles at the eyes, cheeks and mouth, small ears",
		"body": "an old woman's body with no head: a black long-sleeved cardigan buttoned down the front with a white rounded collar, white trousers and black flat shoes",
		"full": "an old woman with short curly white hair, a black cardigan with a white rounded collar, white trousers and black flat shoes",
	},
	"man2": {
		"head": "a man's head: completely bald with no hair at all, a round face, small ears, no beard or mustache",
		"body": "a man's body with no head: an open white long-sleeved button-up shirt with the sleeves rolled up to the elbows, over a white crew-neck T-shirt, black trousers and white sneakers with black outlines",
		"full": "a bald man in an open white shirt with rolled-up sleeves over a white T-shirt, black trousers and white sneakers",
	},
	"baker": {
		"body": "a man's body with no head: a black long-sleeved button-up shirt with small white buttons, worn untucked, white trousers and white sneakers with black outlines",
	},
	"dress_store_owner": {
		"body": "a woman's body with no head: a loose black long-sleeved sweater, white ankle-length trousers and black lace-up shoes with white soles",
	},
	"wine_store_owner": {
		"head": "a man's head: messy spiky black hair, a full thick black beard and mustache, small ears, round eyes",
		"body": "a man's body with no head: a white long-sleeved sweater covered in big black polka dots, white trousers and white sneakers with black outlines",
		"full": "a man with messy spiky black hair and a full black beard, a white sweater with big black polka dots, white trousers and white sneakers",
	},
}

HEAD_WORDS = {
	"Happy": "a warm closed-mouth smile",
	"Sad": "sad: eyebrows slanted up in the middle, mouth turned down",
	"Mad": "annoyed: eyebrows lowered and flat, mouth a short flat line",
	"Angry": "angry and shouting: eyebrows sharply lowered toward the middle, mouth wide open",
	"Amused": "amused: a sly half smile, eyes slightly narrowed",
	"Laughing": "laughing: eyes squeezed shut in happy curves, mouth wide open in a big smile",
	"Mischief": "mischievous: one eyebrow raised, a sly sideways smirk",
	"Sick": "sick: droopy half-closed eyes, a small queasy open mouth",
	"Tired": "tired: heavy half-closed eyelids, a flat mouth",
	"Worried": "worried: eyebrows raised and slanted up in the middle, a small frown",
	"Startled": "startled: eyes wide open, eyebrows raised high, a small round open mouth",
	"Asleep": "asleep: eyes closed as gentle curved lines, a relaxed calm mouth",
	"TalkNeutral": "talking with a neutral expression: mouth slightly open mid-word",
	"TalkHappy": "talking happily: a smile with the mouth open mid-word",
	"TalkMad": "talking angrily: eyebrows lowered, mouth open mid-word",
	"TalkSad": "talking sadly: eyebrows slanted up in the middle, mouth open mid-word and turned down at the corners",
	"ProfileSilent": "in exact side profile, facing the same way as image 2, mouth closed, the hair seen from the side",
	"ProfileTalk": "in exact side profile, facing the same way as image 2, mouth open talking, the hair seen from the side",
}

BODY_WORDS = {
	"SideNeutral": "standing in exact side view, facing the same way as image 2, arms down",
	"Point": "facing the viewer, one arm stretched straight out sideways, index finger pointing (to the same side as image 2)",
	"SidePoint": "in side view, facing the same way as image 2, the near arm stretched straight out pointing the way the body faces",
	"PointDown": "facing the viewer, one arm reaching down and out, index finger pointing at the floor",
	"PointAtSelf": "facing the viewer, one hand pointing at their own chest",
	"Accept": "facing the viewer, one arm held out to the side, palm UP, as if asking to be handed something",
	"Give": "facing the viewer, one arm held out to the side, palm down, handing something over",
	"Joy": "jumping for joy: both arms thrown up high, hands open, knees bent, feet off the ground",
	"Wave": "facing the viewer, one arm raised with the open hand up, waving hello",
	"Shrug": "facing the viewer, shrugging: both forearms out to the sides, palms up",
	"ArmsCrossed": "facing the viewer, arms folded across the chest",
	"Handshake": "facing the viewer, one arm extended forward and to the side, hand open to shake hands",
	"SitFacing": "seated facing the viewer, hands on the knees",
	"SitIsometric": "seated in three-quarter view, hands on the knees",
	"SitProfile": "seated in exact side view, hands on the knee",
}

# --keep-build: poses that only move the arms, as edits of the Neutral body. {side}/{other} are the
# viewer's right/left: all NPC art faces right (Dec 2026), so the arm always goes to the viewer's right.
ARM_EDITS = {
	"Point": "the arm on the viewer's {side} is stretched straight out sideways toward the {side} edge at shoulder height, index finger pointing {side}, other fingers curled. The other arm hangs as it does now",
	"PointDown": "the arm on the viewer's {side} reaches down and a little out to the {side}, index finger pointing at the floor, other fingers curled. The other arm hangs as it does now",
	"PointAtSelf": "the arm on the viewer's {side} is bent at the elbow so the hand is in front of the chest, index finger pointing {other} at their own chest. The other arm hangs as it does now",
	"Accept": "the arm on the viewer's {side} is held out to the {side}, elbow slightly bent, the open hand at waist-to-chest height with the palm UP, as if asking to be handed something. The other arm hangs as it does now",
	"Give": "the arm on the viewer's {side} is held out to the {side} a little below shoulder height, palm DOWN, fingers curved downward, as if handing something over. The other arm hangs as it does now",
	"Wave": "the arm on the viewer's {side} is raised, out to the {side} and up, with the open hand above shoulder height where the head would be beside it, palm to the viewer, fingers spread, waving hello. The other arm hangs as it does now",
	"Shrug": "both arms are bent with the elbows near the sides and the forearms out to left and right, both palms UP, shoulders slightly raised: a shrug",
	"ArmsCrossed": "both arms are folded across the chest",
}
ARM_SIDE = ("right", "left")  # every NPC: the art faces right
STANDING = {"SideNeutral", "SidePoint"}  # as tall as the Neutral, neck to feet

FULL_WORDS = {
	"Distressed": (
		"standing, facing the viewer, both hands clutching the top of the head with the elbows raised out to the "
		"sides, eyebrows raised and slanted up toward the middle, worried eyes, a frown: upset and distressed"
	),
}

LINES = (
	"THE MOST IMPORTANT RULE IS LINE WEIGHT. Image 1's outlines are heavy, bold, uniform black strokes, each about "
	"{line_frac} of the {what}'s height (about {line_1000} px on a {what} 1000 px tall). Every outline you draw must be "
	"EXACTLY that thick: thick, bold, solid, even black lines of constant width, like a heavy marker. "
	"Do NOT make any line thinner, finer, sketchier, hairline, tapered or broken. Image 2 may have thinner lines: "
	"IGNORE image 2's line weight completely and copy image 1's. Thin lines are wrong. "
)
LINES_IMAGE_2 = "Image 2 may have thinner lines: IGNORE image 2's line weight completely and copy image 1's. "
STYLE = (
	"Same art style as image 1: flat black and white fills only, no gray, no shading, no texture, no gradients, "
	"no color. Draw ONLY the {what}, the whole of it inside the frame: no floor, no ground line, no shadow, no "
	"furniture, no props, no text, nothing around it. Background: one flat solid pure green color (#00FF00) "
	"filling the whole image, nothing else."
)

# NeutralFacing: the NPC's own Neutral turned to look straight at the viewer. The angle always comes
# from wom2's Neutral (the one main head drawn straight on), whatever --ref is.
FACING_REF = ("wom2", "Neutral")
FACING_PROMPT = (
	"Image 1 is a game character's head{desc}. Image 2 is a different character's head, ONLY to show the head angle: "
	"facing the viewer exactly straight on. Draw the head from image 1 turned to face the viewer straight on like image 2: "
	"the face centered and symmetric, the nose in the middle of the face, both eyes the same size and looking straight "
	"out at the viewer, both ears showing equally on the left and the right (where image 1's hair covers the ears, "
	"cover both). Keep image 1's character completely: same face shape, same hair, same ears, same eyes and nose "
	"style, same facial hair, same size, and EXACTLY image 1's expression (eyebrows and mouth as in image 1). Ignore "
	"image 2's hair, face shape and expression: never copy them, never add a hat. Only a head: no neck below the jaw, "
	"no shoulders, no body. "
)
HEAD_PROMPT = (
	"Image 1 is a game character's head{desc}. Image 2 is a different character's head, only to show an expression "
	"and head angle: {words}. Draw the head from image 1 with image 2's expression and head angle. Keep image 1's "
	"character completely: same face shape, same hair and bangs, same ears, same eyes and nose style, same size. "
	"Ignore image 2's hair, face shape, facial hair and any hat: never add a hat. Only a head: no neck below the jaw, no shoulders, no body. "
)
BODY_PROMPT = (
	"Image 1 is a game character's body with NO HEAD{desc}: it stops at the neck. Image 2 is a different character's "
	"headless body, only to show a pose: {words}. Draw the body from image 1 in exactly image 2's pose: take the pose "
	"ONLY from image 2 (which way the body faces, arms, hands, legs and feet, the same side for each arm), never from "
	"image 1. Keep image 1's body completely: same clothes, same proportions, same build, same size. Ignore image 2's "
	"clothes. NO HEAD: leave the head off exactly as image 1 does, stopping at the neck; never draw a head, face or hair. "
)
NECK = (
	"THE NECK: image 1's neck is visible above the collar, a short white column with a bold black line down its left "
	"side and another down its right side, cut off flat at the top. Draw that neck, just as tall, as wide and with both "
	"side lines. Never sink the collar into the shoulders or leave the neck out. "
)
ARM_EDIT_PROMPT = (
	"Edit image 1, a game character's body with NO HEAD{desc}: it stops at the neck. Change ONLY the arms: {words}. "
	"Everything else stays exactly where and as it is in image 1: the neck, the shoulders' width, the chest and waist, "
	"the legs, the feet, the clothes. Keep the torso and the legs exactly as wide and as long as image 1's: no "
	"slimmer, no stockier, no shorter, no taller. Leave enough empty background around the figure for the whole arm and hand. "
) + NECK + "Never draw a head, face or hair. "
BUILD_PROMPT = (
	"Image 1 is a game character's body with NO HEAD{desc}: it stops at the neck. Image 2 is a rough pose guide, a "
	"different {person}: {words}. Draw image 1's person in that pose. From image 2 take only the direction the "
	"body faces and the angles of the arms and legs. DO NOT trace image 2's outline: {trace}, and its neck is missing "
	"or wrong. Use image 1's body: the same torso width, the same leg length and thickness, the same shoulder width, "
	"the same size of hands, the same clothes. "
) + NECK + "Never draw a head, face or hair. "
# BUILD_PROMPT's words for the ref, by how its legs compare with the NPC's (build_factor).
REF_STOCKIER = ("and stockier person", "its torso is too wide and its legs are too thick")
REF_SLIMMER = ("and slimmer person", "its torso is too narrow and its legs are too thin")
REF_SIMILAR = ("person", "its body is not image 1's body")


def ref_build_words(factor):
	return REF_STOCKIER if factor < 0.93 else REF_SLIMMER if factor > 1.07 else REF_SIMILAR


SIT_BODY_PROMPT = (
	"Image 1 is a game character{desc}, {words}. Edit image 1: remove the head and hair completely, leaving the body "
	"ending at the neck, like image 2, which shows the same character standing with no head. Keep the seated body, its "
	"pose, clothes and the drawing exactly as in image 1. Never draw a head, face or hair. "
)
FULL_PROMPT = (
	"Image 1 is a game character{desc}. Image 2 is a different character, only to show a pose and expression: {words}. "
	"Draw the character from image 1 in exactly the pose and with the expression of image 2. Take the pose ONLY from "
	"image 2, never from image 1. Keep image 1's character completely: same face, hair, body, proportions and clothes, "
	"at the same size. Ignore image 2's clothes, hair and line thickness. "
)


def bbox_h(img):
	return g.figure_height(img)


def lower_width(img, frac=0.4):
	"""Width of the bottom `frac` of the figure (the legs of a seated figure)."""
	a = np.asarray(img.convert("RGBA"))[:, :, 3] > g.ALPHA_MIN
	ys = np.where(a.any(axis=1))[0]
	top = ys[-1] - int((ys[-1] - ys[0]) * frac)
	xs = np.where(a[top:ys[-1] + 1].any(axis=0))[0]
	return int(xs[-1] - xs[0] + 1)


def solid_figure(img):
	"""The alpha mask of the biggest connected piece (wom1's sprites have specks above the neck)."""
	a = np.asarray(img.convert("RGBA"))[:, :, 3] > g.ALPHA_MIN
	lab, n = g.ndimage.label(a, structure=np.ones((3, 3)))
	if n > 1:
		a = lab == int(np.argmax(g.ndimage.sum(a, lab, range(1, n + 1)))) + 1
	ys, xs = np.where(a.any(axis=1))[0], np.where(a.any(axis=0))[0]
	return a[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1]


def span(rows):
	xs = np.where(rows.any(axis=0))[0]
	return int(xs[-1] - xs[0] + 1)


def feet_width(img):
	m = solid_figure(img)
	return span(m[int(m.shape[0] * 0.88):])


def build_factor(starter, ref_neutral):
	"""The NPC's leg width over the ref's, each for its height (measured below the hands): under 1, the
	NPC is the slimmer one and the ref is squeezed; over 1, the stockier one and the ref is stretched."""
	def legs(img):
		m = solid_figure(img)
		y = m.shape[0] - 1 - int(m.shape[0] * 0.28)
		return span(m[y:y + 1]) / m.shape[0]
	return min(1.4, max(0.7, legs(starter) / legs(ref_neutral)))


def slim_reference(job, factor):
	"""The ref's pose squeezed or stretched sideways, on white, as a file Gemini can be sent."""
	src = g.crop_to_figure(Image.open(job["src"]).convert("RGBA"))
	k = max(1.0, 1000 / src.height)
	src = src.resize((max(1, round(src.width * k * factor)), round(src.height * k)), Image.LANCZOS)
	src = g.pad(src, 60)
	out = Image.new("RGBA", src.size, (255, 255, 255, 255))
	out.alpha_composite(src)
	path = RAW_DIR / "refs" / f"{job['src'].stem}_width{round(factor * 100)}.png"
	path.parent.mkdir(parents=True, exist_ok=True)
	out.convert("RGB").save(path)
	return path


def ref_poses(ref, kind):
	"""The poses to make for a kind: head/body = every pose in the ref's folder of that kind
	(standard ones first, in the standard order); full = the standard full poses."""
	if kind == "full":
		return STANDARD["full"]
	have = sorted(p.stem[len(ref) + 1:] for p in (NPC_DIR / ref / kind).glob(f"{ref}_*.png"))
	if kind == "head" and "NeutralFacing" not in have:
		have.append("NeutralFacing")  # its angle comes from FACING_REF, not the ref
	return [p for p in STANDARD[kind] if p in have] + [p for p in have if p not in STANDARD[kind]]


def plan_jobs(args):
	"""-> list of dicts: kind, pose, out, images, prompt, sizing."""
	npc, ref, fref = args.npc, args.ref, args.full_ref
	nd = NPC_DIR / npc
	starters = {k: nd / k / f"{npc}_Neutral.png" for k in ("head", "body", "full")}
	kinds = [args.kind] if args.kind else ["body"] if args.keep_build else ["head", "body", "full"]
	for k in kinds:  # only the kinds being made need their starter
		if not starters[k].exists():
			sys.exit(f"Missing starter {starters[k]}")
	if args.starter:
		starters["body"] = Path(args.starter).expanduser()
		if not starters["body"].exists():
			sys.exit(f"Missing starter {starters['body']}")
	out_dir = RAW_DIR / "trial" / npc if args.trial else nd
	desc = DESC.get(npc, {})
	jobs, skipped = [], []
	for kind in kinds:
		for pose in ref_poses(ref, kind):
			if pose == "Neutral" or (args.poses and pose not in args.poses):
				continue
			out = out_dir / kind / f"{npc}_{pose}.png"
			if out.exists() and not args.force and not args.trial:
				skipped.append(f"{kind}/{out.name} exists (--force to redo)")
				continue
			if kind == "body" and (nd / "full" / f"{npc}_{pose}.png").exists() and args.skip_full_names:
				skipped.append(f"body/{pose}: full/{npc}_{pose}.png already uses that name (--skip-full-names)")
				continue
			d = f" ({desc[kind]})" if kind in desc else ""
			starter = starters[kind]
			size, factor = "", 1.0
			if kind == "head" and pose == "NeutralFacing":
				fr, fp = FACING_REF
				src = src_n = NPC_DIR / fr / "head" / f"{fr}_{fp}.png"  # sized as tall as the NPC's Neutral
				prompt = FACING_PROMPT.format(desc=d)
				images, what, aspect = [starter, src], "head", "1:1"
			elif kind == "head":
				src, src_n = NPC_DIR / ref / "head" / f"{ref}_{pose}.png", NPC_DIR / ref / "head" / f"{ref}_Neutral.png"
				prompt = HEAD_PROMPT.format(desc=d, words=HEAD_WORDS.get(pose, pose))
				images, what, aspect = [starter, src], "head", "1:1"
			elif kind == "body" and pose in SITS and (nd / "full" / f"{npc}_{pose}.png").exists():
				src = nd / "full" / f"{npc}_{pose}.png"
				src_n = None
				prompt = SIT_BODY_PROMPT.format(desc=f" ({desc['full']})" if "full" in desc else "", words=BODY_WORDS[pose])
				images, what, aspect = [src, starter], "body", "9:16" if pose == "SitFacing" else "3:4"
			elif kind == "body":
				src, src_n = NPC_DIR / ref / "body" / f"{ref}_{pose}.png", NPC_DIR / ref / "body" / f"{ref}_Neutral.png"
				prompt = BODY_PROMPT.format(desc=d, words=BODY_WORDS.get(pose, pose))
				images, what = [starter, src], "body"
				aspect = "1:1" if pose in ("Joy", "Shrug", "Point", "SidePoint", "Handshake", "Accept", "Give") else "9:16"
				if args.keep_build and pose in ARM_EDITS:
					side, other = ARM_SIDE
					prompt = ARM_EDIT_PROMPT.format(desc=d, words=ARM_EDITS[pose].format(side=side, other=other))
					images, size = [starter], "feet"
					aspect = "3:4" if pose in ("Wave", "PointDown") else aspect
				elif args.keep_build:
					factor = args.slim or build_factor(Image.open(starter), Image.open(src_n))
					person, trace = ref_build_words(factor)
					prompt = BUILD_PROMPT.format(desc=d, words=BODY_WORDS.get(pose, pose), person=person, trace=trace)
					size = "standing" if pose in STANDING else "ratio"
			else:
				# Sized by the feet, as wide as the NPC's full Neutral's (Distressed only moves the arms and head),
				# so the ref needs no full Neutral (main NPCs keep only Distressed).
				src, src_n = NPC_DIR / fref / "full" / f"{fref}_{pose}.png", None
				prompt = FULL_PROMPT.format(desc=d, words=FULL_WORDS.get(pose, pose))
				images, what, aspect, size = [starter, src], "figure", "9:16", "feet"
			for p in [src] + ([src_n] if src_n else []):
				if not p.exists():
					sys.exit(f"Missing pose reference {p}")
			jobs.append(dict(kind=kind, pose=pose, out=out, starter=starter, src=src, src_n=src_n,
				images=images, prompt=prompt, what=what, aspect=aspect, size=size, factor=factor))
	return jobs, skipped


def target_size(job):
	"""('height', px) or ('lower_width', px): how the result is scaled."""
	starter = Image.open(job["starter"])
	if job["size"] == "feet":
		return "feet_width", feet_width(starter)
	if job["size"]:  # --keep-build, whole-body poses
		ratio = 1.0
		if job["size"] == "ratio":
			ratio = solid_figure(Image.open(job["src"])).shape[0] / solid_figure(Image.open(job["src_n"])).shape[0]
		return "height", round(solid_figure(starter).shape[0] * ratio)
	if job["src_n"] is None:  # a seated body edited from the NPC's own full sprite
		return "lower_width", lower_width(Image.open(job["src"]))
	ratio = bbox_h(Image.open(job["src"])) / bbox_h(Image.open(job["src_n"]))
	return "height", round(bbox_h(starter) * ratio)


def process(raw, job, line_px, args, raw_path):
	fig = g.crop_to_figure(g.key_background(Image.open(io.BytesIO(raw))))
	how, n = target_size(job)
	s = n / {"lower_width": lower_width, "feet_width": feet_width}.get(how, lambda f: f.height)(fig)
	fig = fig.resize((max(1, round(fig.width * s)), max(1, round(fig.height * s))), Image.LANCZOS)
	w = g.line_width(fig)
	if args.no_thicken:
		print(f"  lines {w:.1f} px (target {line_px:.1f}), left as drawn", flush=True)
	else:
		g.pad(fig).save(raw_path.with_name(raw_path.stem + "_thin.png"))
		fig, r = g.thicken(fig, line_px, args.small, args.small_grow)
		if r:
			print(f"  lines {w:.1f} px -> grown {r} px each side -> {g.line_width(fig):.1f} px (target {line_px:.1f})", flush=True)
		else:
			print(f"  lines {w:.1f} px: thick enough (target {line_px:.1f})", flush=True)
	return g.pad(fig)


def main():
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("npc", help="NPC folder in art/npc (e.g. wom2)")
	ap.add_argument("poses", nargs="*", help="poses to make (default: every standard main pose missing)")
	ap.add_argument("--kind", choices=["head", "body", "full"], help="only this kind")
	ap.add_argument("--ref", default="wom1", help="main NPC whose heads and bodies show the poses (default wom1)")
	ap.add_argument("--full-ref", default="dress_store_owner", help="NPC whose full sprites show the full poses (default dress_store_owner)")
	ap.add_argument("--model", default="gemini-nano-banana-3")
	ap.add_argument("--no-aspect", action="store_true", help="don't ask for an aspect ratio")
	ap.add_argument("--line-px", type=float, default=None, help="outline width to match (default: measured on the starter of that kind)")
	ap.add_argument("--no-thicken", action="store_true", help="leave the lines as Gemini drew them")
	ap.add_argument("--small", type=float, default=0.0, help="marks under this fraction of h^2 grow only --small-grow px (try 0.0004 for faces)")
	ap.add_argument("--small-grow", type=int, default=1)
	ap.add_argument("--skip-full-names", action="store_true", help="skip body poses whose name is already a full sprite")
	ap.add_argument("--keep-build", action="store_true", help="bodies: keep the NPC's own proportions and neck (see above)")
	ap.add_argument("--starter", metavar="FILE", help="Neutral body to draw from instead of the project's")
	ap.add_argument("--slim", type=float, default=None, help="with --keep-build: the ref's width factor, under 1 squeezes, over 1 stretches (default: measured)")
	ap.add_argument("--trial", action="store_true", help="write to gemini_promote/trial/<npc>/, not into the project")
	ap.add_argument("--force", action="store_true", help="replace existing sprites (backed up first)")
	ap.add_argument("--dry-run", action="store_true", help="say what would be sent, call nothing")
	ap.add_argument("--from-raw", metavar="FILE", help="redo one sprite from a raw image in gemini_promote/ (no API call)")
	args = ap.parse_intermixed_args()  # poses may come after the options

	for name in ("starter", "slim"):
		if getattr(args, name) and not args.keep_build:
			sys.exit(f"--{name} only works with --keep-build")
	if args.keep_build and args.kind not in (None, "body"):
		sys.exit("--keep-build is for bodies only")
	jobs, skipped = plan_jobs(args)
	for s in skipped:
		print(f"skip {s}", flush=True)
	if args.from_raw and len(jobs) != 1:
		sys.exit(f"--from-raw needs exactly one sprite (got {len(jobs)}): give --kind and one pose (and --force if it exists)")
	if not jobs:
		print("Nothing to make.", flush=True)
		return
	line = {}
	for k in sorted({j["kind"] for j in jobs}):
		st = Image.open(args.starter and k == "body" and Path(args.starter).expanduser() or NPC_DIR / args.npc / k / f"{args.npc}_Neutral.png")
		px = args.line_px or g.line_width(st)
		line[k] = (px, px / bbox_h(st))
		print(f"{k} starter: {bbox_h(st)} px tall, outlines {px:.1f} px ({px / bbox_h(st) * 1000:.1f} per 1000 px)", flush=True)
	print(f"{len(jobs)} sprite(s) to make with {args.model}: " + ", ".join(f"{j['kind']}/{j['pose']}" for j in jobs), flush=True)

	key = None if args.dry_run or args.from_raw else g.api_key()
	RAW_DIR.mkdir(parents=True, exist_ok=True)
	backup = HOME / "hear_it_bin" / f"_{args.npc}_promote_backup_{datetime.date.today():%Y%m%d}"
	for job in jobs:
		if job["size"] in ("standing", "ratio"):
			print(f"{job['pose']}: {args.ref}'s pose sent at {job['factor']:.2f} of its width ({ref_build_words(job['factor'])[1]})", flush=True)
			job["images"] = [job["starter"], slim_reference(job, job["factor"])]
	made, failed = 0, []
	for job in jobs:
		kind, pose, out = job["kind"], job["pose"], job["out"]
		px, frac = line[kind]
		prompt = job["prompt"] + LINES.format(line_frac=f"1/{round(1 / frac)}", line_1000=round(frac * 1000), what=job["what"]) + STYLE.format(what=job["what"])
		if len(job["images"]) == 1:  # no image 2 to warn about
			prompt = prompt.replace(LINES_IMAGE_2, "")
		how, n = target_size(job)
		tag = f"{kind}/{pose}"
		if args.dry_run:
			print(f"{tag}: {' + '.join(p.name for p in job['images'])} ({job['aspect']}) -> {out}, {how} {n} px, lines {px:.0f} px", flush=True)
			print(f"  prompt: {prompt}", flush=True)
			continue
		try:
			if args.from_raw:
				raw_path = Path(args.from_raw).expanduser()
				if not raw_path.is_absolute():
					raw_path = RAW_DIR / raw_path
				print(f"{tag}: from {raw_path.name}", flush=True)
				raw = raw_path.read_bytes()
			else:
				print(f"{tag}: asking {args.model} ...", flush=True)
				raw = g.generate(args.model, key, prompt, job["images"], None if args.no_aspect else job["aspect"])
				stem = f"{args.npc}_{kind}_{pose}_"
				nn = len([p for p in RAW_DIR.glob(stem + "*.png") if not p.stem.endswith("_thin")]) + 1
				raw_path = RAW_DIR / f"{stem}{nn:02d}.png"
				raw_path.write_bytes(raw)
			sprite = process(raw, job, px, args, raw_path)
		except SystemExit as e:  # g.generate / key_background exit on errors: go on with the rest
			print(f"  FAILED: {e}", flush=True)
			failed.append(tag)
			continue
		if out.exists() and not args.trial:
			(backup / kind).mkdir(parents=True, exist_ok=True)
			shutil.copy2(out, backup / kind / out.name)
			print(f"  old sprite backed up to {backup / kind / out.name}", flush=True)
		out.parent.mkdir(parents=True, exist_ok=True)
		sprite.save(out)
		made += 1
		print(f"  raw: {raw_path}\n  sprite: {out} ({sprite.width} x {sprite.height})", flush=True)
	if args.dry_run:
		return
	print(f"Made {made} sprite(s)." + (f" Failed: {', '.join(failed)}" if failed else ""), flush=True)
	if args.trial:
		print(f"Trial only: look in {RAW_DIR / 'trial' / args.npc / 'body'}", flush=True)
	else:
		print(f"Next: Sprite Manager -> {args.npc}: NORMALIZE where needed, place the heads, SAVE.", flush=True)
	if failed:
		sys.exit(1)


if __name__ == "__main__":
	main()
