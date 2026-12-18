#!/usr/bin/env python3
"""Generate an NPC's seated sprites (SitFacing, SitIsometric, SitProfile) with Gemini.

Run from the Sprite Manager (RUN SCRIPT...) or Terminal, so ~/.zshrc's GEMINI_API_KEY is loaded:
	~/hear_it_do_it/tools/gemini_sit_poses.py man2                      # all three seated poses
	~/hear_it_do_it/tools/gemini_sit_poses.py man2 SitProfile           # one pose (reroll)
	~/hear_it_do_it/tools/gemini_sit_poses.py man2 --force              # replace existing sprites
	~/hear_it_do_it/tools/gemini_sit_poses.py man2 --ref granny         # copy granny's poses instead of wom2's
	~/hear_it_do_it/tools/gemini_sit_poses.py man2 --dry-run            # show what it would send, no API call
	~/hear_it_do_it/tools/gemini_sit_poses.py man2 --model gemini-2.5-flash-image   # the older model

For each pose it sends two images: the NPC's full Neutral sprite (who to draw) and the
reference NPC's sprite in that pose (the pose to copy; the seated sprites have no seat,
and the prompt asks for the figure alone, no furniture), asking for a flat background. The background is keyed out (measured from the image border: Gemini doesn't
always use the color asked for), and the figure is cropped and scaled so that its height
over the NPC's Neutral height matches the reference NPC's seated/Neutral ratio for that
pose. Specks apart from the figure (a mark in a corner of Gemini's image) are cleared.
Saved as ~/hear_it_do_it/art/npc/<npc>/full/<npc>_<Pose>.png; every raw Gemini
image is kept in ~/hear_it_bin/gemini_sit/ (<npc>_<Pose>_NN.png).
Fine-tune the size afterwards with the Sprite Manager's NORMALIZE if needed.
"""
import argparse, base64, io, json, os, sys, urllib.error, urllib.request
from pathlib import Path
from PIL import Image
import numpy as np

HOME = Path.home()
PROJECT = HOME / "hear_it_do_it"
NPC_DIR = PROJECT / "art" / "npc"
RAW_DIR = HOME / "hear_it_bin" / "gemini_sit"
POSES = ["SitFacing", "SitIsometric", "SitProfile"]
ALPHA_MIN = 40  # alpha counted as part of the figure when measuring

POSE_WORDS = {
	"SitFacing": (
		"seated, facing the viewer straight on: the knees point toward the viewer (thighs foreshortened, "
		"coming toward us), the lower legs go straight down, the feet are flat and side by side, both hands "
		"rest on the knees, and the head and face look straight at the viewer"
	),
	"SitIsometric": (
		"seated in a three-quarter view, the body turned toward the viewer's right: the thighs angle toward the "
		"right, the lower legs go down, the feet are flat, both hands rest on the knees, and the head is turned "
		"the same three-quarter way"
	),
	"SitProfile": (
		"seated in exact side view, facing right: the WHOLE figure is in profile, the head included (only one eye "
		"visible, the nose pointing right, the ear in the middle of the side of the head), the thighs are horizontal "
		"and point right, the lower legs go straight down, the feet are flat, and the hands rest on the knee"
	),
}

DESC = {
	"man2": "a bald man with an open white button-up shirt with rolled sleeves over a white T-shirt, black trousers and white sneakers",
}

PROMPT = (
	"Image 1 shows a game character{desc}, standing. Image 2 shows a different character, only to show a pose: {pose_words}. "
	"Image 2 has NO chair, NO stool and NO seat of any kind: the person is drawn sitting on nothing, and so must yours be. "
	"Draw the character from image 1 in exactly the pose of image 2. Take the pose ONLY from image 2 (the body position, "
	"the direction the body and head face, the placement of arms, hands, legs and feet), never from image 1's standing pose. "
	"Keep the character from image 1 completely: same face, head, body shape, proportions and clothes, with a calm neutral "
	"expression (small closed-mouth smile). Same art style as both images: bold black outlines, flat black and white fills, "
	"no gray, no shading, no texture. "
	"Draw ONLY the figure, head to feet: no stool, no chair, no bench, no seat, no furniture, no floor, no ground line, "
	"no shadow, no props, no text, nothing under, behind or around the person. "
	"Background: one flat solid pure green color (#00FF00) filling the whole image, nothing else."
)


# SitFacing came back standing with the redraw prompt, so it's asked as an edit of the
# reference sprite instead (image models keep a pose far better when editing).
EDIT_POSES = {"SitFacing"}

EDIT_PROMPT = (
	"Image 1 shows a game character{desc}, standing. Image 2 shows a different person {pose_words}. "
	"Edit image 2: replace the person in image 2 with the character from image 1, keeping image 2's pose EXACTLY. "
	"He is NOT standing: he is sitting, so his hips are low, at knee height, his thighs come straight toward the viewer "
	"(foreshortened, so his lap shows as a short shape under his torso), his knees are in front of his hips, his lower legs "
	"go straight down from the knees and his hands rest on his knees, just as in image 2. The figure must be about as tall "
	"as image 2's, much shorter than image 1's standing figure. "
	"Keep the character from image 1 completely: same face, head, body shape, proportions and clothes (his open shirt, T-shirt, "
	"trousers and shoes, drawn as if seated), with a calm neutral expression (small closed-mouth smile). Same art style: bold "
	"black outlines, flat black and white fills, no gray, no shading, no texture. "
	"Image 2 has NO chair, NO stool and NO seat of any kind: he sits on nothing. Draw ONLY the figure, head to feet: no stool, "
	"no chair, no bench, no seat, no furniture, no floor, no ground line, no shadow, no props, no text. "
	"Background: one flat solid pure green color (#00FF00) filling the whole image, nothing else."
)


def api_key():
	for k in ("GEMINI_API_KEY", "GOOGLE_API_KEY"):
		if os.environ.get(k):
			return os.environ[k]
	sys.exit("No GEMINI_API_KEY (or GOOGLE_API_KEY) in the environment. Run this from the Sprite Manager or Terminal.")


def png_part(path):
	return {"inline_data": {"mime_type": "image/png", "data": base64.b64encode(path.read_bytes()).decode()}}


def generate(model, key, prompt, images):
	body = {
		"contents": [{"parts": [{"text": prompt}] + [png_part(p) for p in images]}],
		"generationConfig": {"responseModalities": ["IMAGE", "TEXT"]},
	}
	req = urllib.request.Request(
		f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent",
		data=json.dumps(body).encode(),
		headers={"Content-Type": "application/json", "x-goog-api-key": key},
	)
	try:
		with urllib.request.urlopen(req, timeout=240) as r:
			resp = json.load(r)
	except urllib.error.HTTPError as e:
		sys.exit(f"Gemini error {e.code}: {e.read().decode(errors='replace')[:1500]}")
	for cand in resp.get("candidates", []):
		for part in cand.get("content", {}).get("parts", []):
			data = part.get("inlineData") or part.get("inline_data")
			if data:
				return base64.b64decode(data["data"])
	sys.exit("Gemini returned no image:\n" + json.dumps(resp, indent=1)[:2000])


def key_background(img):
	"""Black/white art on a flat colored background -> transparent background.

	The background color is the median of the image border. Each pixel is taken as a
	gray art value over that color: its chroma gives the alpha, its brightness the gray.
	"""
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
	"""Clears specks apart from the figure (e.g. a mark in a corner of Gemini's image),
	then crops to the figure. Kept: the biggest piece and any piece at least 2% of its size
	that doesn't touch the image's edge."""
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
			# the specks' soft edges too
			arr[ndimage.binary_dilation(dropped, iterations=4) & ~ndimage.binary_dilation(keep[lab] & solid, iterations=2), 3] = 0
			print(f"  cleared {int((n - keep[1:].sum()))} speck(s) apart from the figure", flush=True)
	img = Image.fromarray(arr, "RGBA")
	a = img.getchannel("A").point(lambda v: 255 if v > ALPHA_MIN else 0)
	return img.crop(a.getbbox())


def main():
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("npc", help="NPC folder name in art/npc (e.g. man2)")
	ap.add_argument("poses", nargs="*", default=POSES, help="poses to make (default: all three)")
	ap.add_argument("--ref", default="wom2", help="NPC whose seated sprites show the poses (default wom2)")
	ap.add_argument("--desc", default=None, help="short description of the NPC for the prompt")
	ap.add_argument("--model", default="gemini-nano-banana-3")
	ap.add_argument("--force", action="store_true", help="replace existing sprites")
	ap.add_argument("--dry-run", action="store_true", help="say what would be sent, call nothing")
	ap.add_argument("--from-raw", metavar="FILE", help="redo the sprite from a raw image already in gemini_sit/ (no API call; one pose)")
	args = ap.parse_args()

	for p in args.poses:
		if p not in POSES:
			sys.exit(f"Unknown pose {p}: use {', '.join(POSES)}")
	full = NPC_DIR / args.npc / "full"
	ref_full = NPC_DIR / args.ref / "full"
	neutral = full / f"{args.npc}_Neutral.png"
	ref_neutral = ref_full / f"{args.ref}_Neutral.png"
	for f in [neutral, ref_neutral] + [ref_full / f"{args.ref}_{p}.png" for p in args.poses]:
		if not f.exists():
			sys.exit(f"Missing {f}")
	desc = args.desc or DESC.get(args.npc, "")
	desc = f" ({desc})" if desc else ""
	npc_h = figure_height(Image.open(neutral))
	ref_h = figure_height(Image.open(ref_neutral))
	if args.from_raw and len(args.poses) != 1:
		sys.exit("--from-raw needs exactly one pose")
	key = None if args.dry_run or args.from_raw else api_key()
	RAW_DIR.mkdir(parents=True, exist_ok=True)
	made = 0
	for pose in args.poses:
		out = full / f"{args.npc}_{pose}.png"
		if out.exists() and not args.force:
			print(f"{pose}: {out.name} exists (--force to replace it)", flush=True)
			continue
		ref_pose = ref_full / f"{args.ref}_{pose}.png"
		target_h = round(figure_height(Image.open(ref_pose)) / ref_h * npc_h)
		prompt = (EDIT_PROMPT if pose in EDIT_POSES else PROMPT).format(desc=desc, pose_words=POSE_WORDS[pose])
		if args.dry_run:
			print(f"{pose}: would send {neutral.name} + {ref_pose.name} to {args.model}, figure {target_h} px tall -> {out}", flush=True)
			continue
		if args.from_raw:
			raw_path = Path(args.from_raw).expanduser()
			if not raw_path.is_absolute():
				raw_path = RAW_DIR / raw_path
			print(f"{pose}: from {raw_path.name}", flush=True)
			raw = raw_path.read_bytes()
		else:
			print(f"{pose}: asking {args.model} ...", flush=True)
			raw = generate(args.model, key, prompt, [neutral, ref_pose])
			n = len(list(RAW_DIR.glob(f"{args.npc}_{pose}_*.png"))) + 1
			raw_path = RAW_DIR / f"{args.npc}_{pose}_{n:02d}.png"
			raw_path.write_bytes(raw)
		fig = crop_to_figure(key_background(Image.open(io.BytesIO(raw))))
		fig = fig.resize((round(fig.width * target_h / fig.height), target_h), Image.LANCZOS)
		fig.save(out)
		made += 1
		print(f"  raw: {raw_path}\n  sprite: {out} ({fig.width} x {fig.height})", flush=True)
	if not args.dry_run:
		print(f"Made {made} sprite(s). In the Sprite Manager, SAVE adds them to data/npc/{args.npc}.tres.", flush=True)


if __name__ == "__main__":
	main()
