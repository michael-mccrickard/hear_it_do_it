#!/usr/bin/env python3
"""Give an NPC the full-sprite poses another NPC has (e.g. the baker's Happy and Distressed
for man2), drawn by Gemini, with the NPC's own line weight.

Run from the Sprite Manager (RUN SCRIPT...) or Terminal, so ~/.zshrc's GEMINI_API_KEY is loaded:
	~/hear_it_do_it/tools/gemini_copy_poses.py man2                  # every baker pose man2 lacks
	~/hear_it_do_it/tools/gemini_copy_poses.py man2 Distressed       # one pose (a reroll: add --force)
	~/hear_it_do_it/tools/gemini_copy_poses.py man2 --ref wine_store_owner   # copy another NPC's poses
	~/hear_it_do_it/tools/gemini_copy_poses.py man2 --dry-run        # what it would send, no API call
	~/hear_it_do_it/tools/gemini_copy_poses.py man2 Happy --from-raw man2_Happy_02.png   # redo from a saved try
	~/hear_it_do_it/tools/gemini_copy_poses.py man2 --model gemini-3-pro-image-preview

For each pose it sends two images: the NPC's full Neutral sprite (who to draw, and how
thick the lines are) and the reference NPC's sprite in that pose (the pose and expression
to copy), asking for a flat background. Happy is asked as an edit of the NPC's Neutral
(the stance is the same, only the face changes); the others as a redraw in the pose.

Then:
  - the background is keyed out (measured from the image border: Gemini doesn't always use
    the color asked for), specks apart from the figure are cleared, and the figure is cropped;
  - it's scaled so its height over the NPC's Neutral height matches the reference's
    pose/Neutral ratio (the baker's Distressed is shorter than his Neutral, and so on);
  - LINE WEIGHT: Gemini tends to slim the lines, so the outlines' width is measured (the
    typical stroke, leaving big black fills like trousers or hair out of it) and, if they
    came out thinner than the NPC's Neutral at the same scale, they're grown to match
    (thicken_lines.py's method). --line-px sets the target by hand, --no-thicken skips it;
  - padded 30 px, like the Neutral, and saved as
    ~/hear_it_do_it/art/npc/<npc>/full/<npc>_<Pose>.png (a transparent PNG).
Every raw Gemini image is kept in ~/hear_it_bin/gemini_poses/ (<npc>_<Pose>_NN.png), and the
sprite before thickening as <npc>_<Pose>_NN_thin.png. With --force, a sprite being replaced is
backed up to ~/hear_it_bin/_<npc>_poses_backup_<date>/ first.
Afterwards: SAVE in the Sprite Manager adds the new sprites to data/npc/<npc>.tres.
"""
import argparse, base64, datetime, io, json, os, shutil, sys, urllib.error, urllib.request
from pathlib import Path
from PIL import Image
import numpy as np
from scipy import ndimage

HOME = Path.home()
PROJECT = HOME / "hear_it_do_it"
NPC_DIR = PROJECT / "art" / "npc"
RAW_DIR = HOME / "hear_it_bin" / "gemini_poses"
ALPHA_MIN = 40  # alpha counted as part of the figure when measuring
PAD = 30

DESC = {
	"man2": "a bald man with an open white button-up shirt with rolled sleeves over a white T-shirt, black trousers and white sneakers",
	"granny": "an elderly woman with curly white hair, a black cardigan with a white collar, white trousers and black flat shoes",
	"wom2": "a young woman with a black chin-length bob, a black long-sleeved top, white trousers and black flat shoes",
}

POSE_WORDS = {
	"Neutral": "standing relaxed, facing the viewer, arms hanging at the sides, a calm neutral expression",
	"Happy": (
		"standing relaxed, facing the viewer, arms hanging at the sides, with a big happy smile: "
		"an open, wide smile and cheerful eyes"
	),
	"Distressed": (
		"standing, facing the viewer, both hands clutching the top of the head with the elbows raised out to the "
		"sides, eyebrows raised and slanted up toward the middle, worried eyes, and a frown with the mouth "
		"turned down: upset and distressed"
	),
	"SitFacing": (
		"seated, facing the viewer straight on: the knees point toward the viewer, the lower legs go straight down, "
		"the feet are flat and side by side, both hands rest on the knees, and the head looks straight at the viewer"
	),
	"SitIsometric": (
		"seated in a three-quarter view, the body turned toward the viewer's right: the thighs angle toward the "
		"right, the lower legs go down, the feet are flat, both hands rest on the knees, and the head is turned "
		"the same three-quarter way"
	),
	"SitProfile": (
		"seated in exact side view, facing right: the whole figure is in profile, the head included, the thighs "
		"are horizontal and point right, the lower legs go straight down, the feet are flat, and the hands rest on the knee"
	),
}

# Poses asked as an edit of the NPC's own Neutral (same stance, a new face).
EDIT_POSES = {"Happy"}

STYLE = (
	"Same art style as image 1: flat black and white fills, no gray, no shading, no texture, no gradients. "
	"LINE WEIGHT: the outlines must be exactly as thick as image 1's: heavy, bold, uniform black lines, each about "
	"{line_frac} of the figure's height (about {line_1000} px on a figure 1000 px tall), the same thickness all the "
	"way along. Do NOT make the lines thinner, finer, sketchier or tapered than image 1's: thin lines are wrong. "
	"Draw ONLY the figure, head to feet, the whole figure in the frame: no floor, no ground line, no shadow, "
	"no furniture, no props, no text, nothing behind or around the person. "
	"Background: one flat solid pure green color (#00FF00) filling the whole image, nothing else."
)

PROMPT = (
	"Image 1 shows a game character{desc}. Image 2 shows a different character, only to show a pose and expression: "
	"{pose_words}. Draw the character from image 1 in exactly the pose and with the expression of image 2. Take the pose "
	"ONLY from image 2 (body position, the direction the body and head face, arms, hands, legs and feet, the facial "
	"expression), never from image 1's pose. Keep the character from image 1 completely: same face, head, body shape, "
	"proportions and clothes, and draw him at the same size as image 1. Ignore image 2's clothes, hair and line thickness. "
)

EDIT_PROMPT = (
	"Image 1 shows a game character{desc}. Image 2 shows a different character, only to show an expression: {pose_words}. "
	"Edit image 1: keep the character, his clothes, his proportions, his stance and the drawing exactly as they are, and "
	"change only his face to image 2's expression. Ignore image 2's clothes, hair and line thickness. "
)


# --- Gemini ---------------------------------------------------------------------------------

def api_key():
	for k in ("GEMINI_API_KEY", "GOOGLE_API_KEY"):
		if os.environ.get(k):
			return os.environ[k]
	sys.exit("No GEMINI_API_KEY (or GOOGLE_API_KEY) in the environment. Run this from the Sprite Manager or Terminal.")


def png_part(path):
	return {"inline_data": {"mime_type": "image/png", "data": base64.b64encode(path.read_bytes()).decode()}}


def generate(model, key, prompt, images, aspect):
	config = {"responseModalities": ["IMAGE", "TEXT"]}
	if aspect:
		config["imageConfig"] = {"aspectRatio": aspect}
	body = {"contents": [{"parts": [{"text": prompt}] + [png_part(p) for p in images]}], "generationConfig": config}
	req = urllib.request.Request(
		f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent",
		data=json.dumps(body).encode(),
		headers={"Content-Type": "application/json", "x-goog-api-key": key},
	)
	try:
		with urllib.request.urlopen(req, timeout=300) as r:
			resp = json.load(r)
	except urllib.error.HTTPError as e:
		msg = e.read().decode(errors="replace")
		if aspect and e.code == 400 and ("imageConfig" in msg or "aspect" in msg.lower()):
			print(f"  {model} won't take an aspect ratio: asking again without one", flush=True)
			return generate(model, key, prompt, images, None)
		sys.exit(f"Gemini error {e.code}: {msg[:1500]}")
	image = None
	for cand in resp.get("candidates", []):
		for part in cand.get("content", {}).get("parts", []):
			if part.get("thought"):
				continue  # a thinking model's draft
			data = part.get("inlineData") or part.get("inline_data")
			if data:
				image = data["data"]  # the last image is the answer
	if image:
		return base64.b64decode(image)
	sys.exit("Gemini returned no image:\n" + json.dumps(resp, indent=1)[:2000])


# --- the image ------------------------------------------------------------------------------

def key_background(img):
	"""Black/white art on a flat colored background -> transparent background.
	The background color is the median of the image border. Each pixel is taken as a
	gray art value over that color: its chroma gives the alpha, its brightness the gray."""
	a = np.asarray(img.convert("RGB")).astype(np.float32)
	border = np.concatenate([a[:4].reshape(-1, 3), a[-4:].reshape(-1, 3), a[:, :4].reshape(-1, 3), a[:, -4:].reshape(-1, 3)])
	bg = np.median(border, axis=0)
	axis = bg - bg.mean()
	if (axis * axis).sum() < 100:
		sys.exit(f"Background {bg.round()} is gray, so it can't be told from the art: try again.")
	chroma = ((a - a.mean(axis=2, keepdims=True)) * axis).sum(axis=2) / (axis * axis).sum()
	alpha = np.clip((1 - chroma - 0.12) / 0.76, 0, 1)
	lum, lum_bg = a.mean(axis=2), bg.mean()
	v = np.clip(np.where(alpha > 0.01, (lum - (1 - alpha) * lum_bg) / np.maximum(alpha, 0.01), 0), 0, 255)
	return Image.fromarray(np.dstack([v, v, v, alpha * 255]).astype(np.uint8), "RGBA")


def figure_height(img):
	a = np.asarray(img.convert("RGBA"))[:, :, 3]
	ys = np.where((a > ALPHA_MIN).any(axis=1))[0]
	return int(ys[-1] - ys[0] + 1)


def crop_to_figure(img):
	"""Clears specks apart from the figure, then crops to it. Kept: the biggest piece and any
	piece at least 2% of its size that doesn't touch the image's edge."""
	from scipy import ndimage
	arr = np.array(img)
	solid = arr[:, :, 3] > ALPHA_MIN
	lab, n = ndimage.label(solid, structure=np.ones((3, 3)))
	if n > 1:
		sizes = ndimage.sum(solid, lab, range(1, n + 1))
		big = int(np.argmax(sizes)) + 1
		edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
		keep = np.zeros(n + 1, bool)
		keep[big] = True
		for i in range(1, n + 1):
			if sizes[i - 1] >= 0.02 * sizes[big - 1] and i not in edge:
				keep[i] = True
		dropped = ~keep[lab] & solid
		if dropped.any():
			arr[ndimage.binary_dilation(dropped, iterations=4) & ~ndimage.binary_dilation(keep[lab] & solid, iterations=2), 3] = 0
			print(f"  cleared {int(n - keep[1:].sum())} speck(s) apart from the figure", flush=True)
	img = Image.fromarray(arr, "RGBA")
	a = img.getchannel("A").point(lambda v: 255 if v > ALPHA_MIN else 0)
	return img.crop(a.getbbox())


def pad(img, p=PAD):
	out = Image.new("RGBA", (img.width + 2 * p, img.height + 2 * p), (0, 0, 0, 0))
	out.paste(img, (p, p))
	return out


# --- line weight (thicken_lines.py's method) ---------------------------------------------------

def disk(r):
	y, x = np.ogrid[-r:r + 1, -r:r + 1]
	return x * x + y * y <= r * r + r  # a round footprint


def dilate(arr, r):
	"""Grows a 0..1 map (or a mask) by a round footprint of radius r."""
	return ndimage.grey_dilation(arr.astype(np.float32), footprint=disk(r))


def stroke_width(mask):
	"""The typical stroke width of a binary mask: twice the median distance to the
	background along the mask's medial line (the ridge of the distance map)."""
	dist = ndimage.distance_transform_edt(mask)
	ridge = (dist >= ndimage.grey_dilation(dist, size=(3, 3))) & (dist > 0)
	v = dist[ridge]
	return 2 * float(np.median(v)) if v.size else 0.0


def _ink(img):
	im = np.array(img.convert("RGBA")).astype(np.float32) / 255.0
	rgb, a = im[..., :3], im[..., 3]
	dark = (1.0 - rgb.mean(-1)) * a  # 0..1 ink
	ink = dark > 0.5
	# Big dark fills (trousers, hair, a black shirt): what survives an opening wider than a line.
	k = max(3, int(round(stroke_width(ink) * 1.2)))
	fills = ndimage.binary_opening(ink, structure=disk(k))
	fills = ndimage.binary_dilation(fills, structure=disk(1))
	return rgb, a, dark, fills, ink & ~fills


def line_width(img):
	"""The outlines' typical width in px, big black fills left out."""
	return stroke_width(_ink(img)[4])


def thicken(img, target_px, small_frac=0.0, small_grow=1):
	"""Grows the dark strokes outward so they're target_px wide; big black fills are left
	alone (so white details inside them aren't eaten). Small separate marks (eyes, a mouth,
	wrinkles: under small_frac of h^2) grow only small_grow px, so faces don't clot.
	Returns (image, px grown each side)."""
	rgb, a, dark, fills, lines = _ink(img)
	r = max(0, int(round((target_px - stroke_width(lines)) / 2)))
	if r == 0:
		return img, 0
	line_ink = np.where(fills, 0, dark).astype(np.float32)
	grown = dilate(line_ink, r)
	if small_frac > 0:
		ys = np.where(a > 0.08)[0]
		h = ys.max() - ys.min() + 1
		lab, n = ndimage.label(lines, structure=np.ones((3, 3)))
		areas = np.bincount(lab.ravel())
		small_ids = np.where(areas < small_frac * h * h)[0]
		small_ids = small_ids[small_ids > 0]
		small = np.isin(lab, small_ids)
		g_big = dilate(np.where(small, 0, line_ink), r)
		s_ink = np.where(small, line_ink, 0).astype(np.float32)
		g_small = dilate(s_ink, small_grow) if small_grow > 0 else s_ink
		grown = np.maximum(g_big, g_small)
		print(f"  {small_ids.size} small marks kept light", flush=True)
	# Black, with alpha `grown`, over the original.
	out_a = grown + a * (1 - grown)
	out_rgb = (rgb * (a * (1 - grown))[..., None]) / np.maximum(out_a, 1e-6)[..., None]
	out = (np.clip(np.dstack([out_rgb, out_a]), 0, 1) * 255 + 0.5).astype(np.uint8)
	return Image.fromarray(out, "RGBA"), r


# --- main -----------------------------------------------------------------------------------

def main():
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("npc", help="NPC folder name in art/npc (e.g. man2)")
	ap.add_argument("poses", nargs="*", help="poses to make (default: the reference's poses the NPC lacks)")
	ap.add_argument("--ref", default="baker", help="NPC whose full sprites show the poses (default baker)")
	ap.add_argument("--desc", default=None, help="short description of the NPC for the prompt")
	ap.add_argument("--model", default="gemini-nano-banana-3")
	ap.add_argument("--aspect", default="9:16", help="image aspect ratio to ask for ('' for none)")
	ap.add_argument("--line-px", type=float, default=None, help="outline width to match (default: measured on the NPC's Neutral)")
	ap.add_argument("--no-thicken", action="store_true", help="leave the lines as Gemini drew them")
	ap.add_argument("--small", type=float, default=0.0, help="marks under this fraction of h^2 grow only --small-grow px (try 0.0004)")
	ap.add_argument("--small-grow", type=int, default=1)
	ap.add_argument("--force", action="store_true", help="replace existing sprites (backed up first)")
	ap.add_argument("--dry-run", action="store_true", help="say what would be sent, call nothing")
	ap.add_argument("--from-raw", metavar="FILE", help="redo the sprite from a raw image in gemini_poses/ (no API call; one pose)")
	args = ap.parse_args()

	full = NPC_DIR / args.npc / "full"
	ref_full = NPC_DIR / args.ref / "full"
	neutral = full / f"{args.npc}_Neutral.png"
	ref_neutral = ref_full / f"{args.ref}_Neutral.png"
	for f in (neutral, ref_neutral):
		if not f.exists():
			sys.exit(f"Missing {f}")
	ref_poses = sorted(p.stem[len(args.ref) + 1:] for p in ref_full.glob(f"{args.ref}_*.png"))
	poses = args.poses or [p for p in ref_poses if not (full / f"{args.npc}_{p}.png").exists()]
	if not poses:
		print(f"{args.npc} already has every pose {args.ref} has ({', '.join(ref_poses)}). Name poses (and --force) to redo some.", flush=True)
		return
	for p in poses:
		if p not in ref_poses:
			sys.exit(f"{args.ref} has no {p} sprite: use one of {', '.join(ref_poses)}")
	if args.from_raw and len(poses) != 1:
		sys.exit("--from-raw needs exactly one pose")

	desc = args.desc or DESC.get(args.npc, "")
	desc = f" ({desc})" if desc else ""
	neutral_img = Image.open(neutral)
	npc_h = figure_height(neutral_img)
	ref_h = figure_height(Image.open(ref_neutral))
	target_px = args.line_px or line_width(neutral_img)
	line_frac = target_px / npc_h
	print(f"{args.npc}: Neutral figure {npc_h} px tall, outlines {target_px:.1f} px ({line_frac * 1000:.1f} per 1000 px). Poses: {', '.join(poses)}", flush=True)
	key = None if args.dry_run or args.from_raw else api_key()
	RAW_DIR.mkdir(parents=True, exist_ok=True)
	backup = HOME / "hear_it_bin" / f"_{args.npc}_poses_backup_{datetime.date.today():%Y%m%d}"
	made = 0
	for pose in poses:
		out = full / f"{args.npc}_{pose}.png"
		if out.exists() and not args.force:
			print(f"{pose}: {out.name} exists (--force to replace it)", flush=True)
			continue
		ref_pose = ref_full / f"{args.ref}_{pose}.png"
		# An edit keeps the Neutral's stance, so its height too.
		target_h = npc_h if pose in EDIT_POSES else round(figure_height(Image.open(ref_pose)) / ref_h * npc_h)
		words = POSE_WORDS.get(pose, f"the pose and expression shown in image 2 ({pose})")
		prompt = (EDIT_PROMPT if pose in EDIT_POSES else PROMPT).format(desc=desc, pose_words=words)
		prompt += STYLE.format(line_frac=f"1/{round(1 / line_frac)}", line_1000=round(line_frac * 1000))
		if args.dry_run:
			print(f"{pose}: would send {neutral.name} + {ref_pose.name} to {args.model} ({'edit' if pose in EDIT_POSES else 'redraw'}), "
				f"figure {target_h} px tall, lines {target_px:.0f} px -> {out}", flush=True)
			print(f"  prompt: {prompt}", flush=True)
			continue
		if args.from_raw:
			raw_path = Path(args.from_raw).expanduser()
			if not raw_path.is_absolute():
				raw_path = RAW_DIR / raw_path
			print(f"{pose}: from {raw_path.name}", flush=True)
			raw = raw_path.read_bytes()
		else:
			print(f"{pose}: asking {args.model} ...", flush=True)
			raw = generate(args.model, key, prompt, [neutral, ref_pose], args.aspect or None)
			n = len([p for p in RAW_DIR.glob(f"{args.npc}_{pose}_*.png") if not p.stem.endswith("_thin")]) + 1
			raw_path = RAW_DIR / f"{args.npc}_{pose}_{n:02d}.png"
			raw_path.write_bytes(raw)
		fig = crop_to_figure(key_background(Image.open(io.BytesIO(raw))))
		fig = fig.resize((round(fig.width * target_h / fig.height), target_h), Image.LANCZOS)
		w = line_width(fig)
		if args.no_thicken:
			print(f"  lines {w:.1f} px (target {target_px:.1f}), left as drawn", flush=True)
		else:
			pad(fig).save(raw_path.with_name(raw_path.stem + "_thin.png"))
			fig, r = thicken(fig, target_px, args.small, args.small_grow)
			if r:
				print(f"  lines {w:.1f} px -> grown {r} px each side -> {line_width(fig):.1f} px (target {target_px:.1f})", flush=True)
			else:
				print(f"  lines {w:.1f} px: thick enough (target {target_px:.1f})", flush=True)
		fig = pad(fig)
		if out.exists():
			backup.mkdir(parents=True, exist_ok=True)
			shutil.copy2(out, backup / out.name)
			print(f"  old sprite backed up to {backup / out.name}", flush=True)
		fig.save(out)
		made += 1
		print(f"  raw: {raw_path}\n  sprite: {out} ({fig.width} x {fig.height})", flush=True)
	if not args.dry_run:
		print(f"Made {made} sprite(s). In the Sprite Manager, SAVE adds them to data/npc/{args.npc}.tres.", flush=True)


if __name__ == "__main__":
	main()
