#!/usr/bin/env python3
"""Generate standing Neutral sprites for the extras (granny, wom2) with Gemini.

Run from Terminal (so ~/.zshrc's GEMINI_API_KEY is loaded):
	python3 ~/hear_it_do_it/tools/gemini_extras_neutral.py            # both extras
	python3 ~/hear_it_do_it/tools/gemini_extras_neutral.py wom2       # one
	python3 ~/hear_it_do_it/tools/gemini_extras_neutral.py --force    # replace an existing Neutral
	python3 ~/hear_it_do_it/tools/gemini_extras_neutral.py --model gemini-3-pro-image-preview

Sends the extra's SitFacing sprite as the style/character reference and asks for
the same character standing, on a pure green background. The green is keyed out
(the art is black and white only, so a global key is safe), the figure is cropped
and scaled to the seated sprite's scale, and saved as
~/hear_it_do_it/art/npc/<npc>/full/<npc>_Neutral.png.
Raw Gemini output is kept in ~/hear_it_bin/gemini_neutral/ (one numbered file per try).
"""
import argparse, base64, io, json, os, sys, urllib.request
from pathlib import Path
from PIL import Image

HOME = Path.home()
PROJECT = HOME / "hear_it_do_it"
RAW_DIR = HOME / "hear_it_bin" / "gemini_neutral"
# standing figure height / seated figure height, measured on the baker's sprites
STAND_OVER_SIT = 1338 / 1210
PAD = 30

DESC = {
	"granny": "an elderly woman with curly white hair, a black cardigan with a white collar, white trousers and black flat shoes",
	"wom2": "a young woman with a black chin-length bob, a black long-sleeved top, white trousers and black flat shoes",
}

PROMPT = (
	"This is a sprite of {desc}, sitting on a stool, from a game. "
	"Draw the SAME character, in exactly the same art style (bold black outlines, flat black and white fills, "
	"no gray, no shading, no texture), standing up straight facing the viewer, full body from head to feet, "
	"arms relaxed at the sides, feet slightly apart, with a calm neutral expression (small closed mouth, "
	"no smile). No stool, no props, no text, no shadow. Same face, hair and clothes. "
	"Background: one flat solid pure green color (#00FF00) filling the whole image, nothing else."
)


def api_key():
	for k in ("GEMINI_API_KEY", "GOOGLE_API_KEY"):
		if os.environ.get(k):
			return os.environ[k]
	sys.exit("No GEMINI_API_KEY (or GOOGLE_API_KEY) in the environment. Run this from Terminal.")


def generate(model, key, ref_png, prompt):
	body = {
		"contents": [{"parts": [
			{"text": prompt},
			{"inline_data": {"mime_type": "image/png", "data": base64.b64encode(ref_png).decode()}},
		]}],
		"generationConfig": {"responseModalities": ["IMAGE", "TEXT"]},
	}
	req = urllib.request.Request(
		f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent",
		data=json.dumps(body).encode(),
		headers={"Content-Type": "application/json", "x-goog-api-key": key},
	)
	with urllib.request.urlopen(req, timeout=180) as r:
		resp = json.load(r)
	for cand in resp.get("candidates", []):
		for part in cand.get("content", {}).get("parts", []):
			data = part.get("inlineData") or part.get("inline_data")
			if data:
				return base64.b64decode(data["data"])
	sys.exit("Gemini returned no image:\n" + json.dumps(resp, indent=1)[:2000])


def key_green(img):
	"""Black/white art on a flat colored background -> transparent background.

	The background color is measured from the image border (Gemini doesn't always
	use the pure green it's asked for). Each pixel is taken as a gray art value
	over that color: its chroma gives the alpha, its brightness the gray.
	"""
	import numpy as np
	a = np.asarray(img.convert("RGB")).astype(np.float32)
	border = np.concatenate([a[:4].reshape(-1, 3), a[-4:].reshape(-1, 3), a[:, :4].reshape(-1, 3), a[:, -4:].reshape(-1, 3)])
	bg = np.median(border, axis=0)
	axis = bg - bg.mean()  # the background's color direction, away from gray
	chroma = ((a - a.mean(axis=2, keepdims=True)) * axis).sum(axis=2) / (axis * axis).sum()
	alpha = np.clip((1 - chroma - 0.12) / 0.76, 0, 1)  # bg noise -> 0, gray art -> 1
	lum, lum_bg = a.mean(axis=2), bg.mean()
	v = np.where(alpha > 0.01, (lum - (1 - alpha) * lum_bg) / np.maximum(alpha, 0.01), 0)
	v = np.clip(v, 0, 255)
	out = np.dstack([v, v, v, alpha * 255]).astype(np.uint8)
	return Image.fromarray(out, "RGBA")


def process(raw, sit_path):
	fig = key_green(Image.open(io.BytesIO(raw)))
	bbox = fig.getchannel("A").point(lambda a: 255 if a > 40 else 0).getbbox()
	fig = fig.crop(bbox)
	sit = Image.open(sit_path)
	sit_h = sit.getchannel("A").point(lambda a: 255 if a > 40 else 0).getbbox()
	target_h = round((sit_h[3] - sit_h[1]) * STAND_OVER_SIT)
	scale = target_h / fig.height
	fig = fig.resize((round(fig.width * scale), target_h), Image.LANCZOS)
	canvas = Image.new("RGBA", (fig.width + 2 * PAD, fig.height + 2 * PAD), (0, 0, 0, 0))
	canvas.alpha_composite(fig, (PAD, PAD))
	return canvas


def main():
	ap = argparse.ArgumentParser()
	ap.add_argument("npcs", nargs="*", default=list(DESC))
	ap.add_argument("--model", default="gemini-2.5-flash-image")
	ap.add_argument("--desc", help="describe a new NPC (not in DESC): 'a young man with ..., a ... shirt, ... trousers and ... shoes'")
	ap.add_argument("--force", action="store_true", help="replace an existing <npc>_Neutral.png")
	args = ap.parse_args()
	key = api_key()
	RAW_DIR.mkdir(parents=True, exist_ok=True)
	for npc in args.npcs:
		full = PROJECT / "art" / "npc" / npc / "full"
		out = full / f"{npc}_Neutral.png"
		if out.exists() and not args.force:
			print(f"{out} exists; --force to replace it")
			continue
		sit = full / f"{npc}_SitFacing.png"
		print(f"{npc}: asking {args.model} ...", flush=True)
		raw = generate(args.model, key, sit.read_bytes(), PROMPT.format(desc=args.desc or DESC[npc]))
		n = len(list(RAW_DIR.glob(f"{npc}_*.png"))) + 1
		raw_path = RAW_DIR / f"{npc}_{n:02d}.png"
		raw_path.write_bytes(raw)
		process(raw, sit).save(out)
		print(f"  raw: {raw_path}\n  sprite: {out}")


if __name__ == "__main__":
	main()
