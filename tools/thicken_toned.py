#!/usr/bin/env python3
"""Thickens the outlines of colored sprite art whose lines aren't black (brown,
blue-gray), so it reads when drawn small: the café's food and drinks on the
tables, Dec 2026, radius 2.0. (thicken_color.py counts only near-black pixels
as line; thicken_lines.py is for the NPCs' black line art.)

Each sprite's ink is its darkest pixels (its own dark tone, so brown, blue-gray
and black outlines all work); the ink is grown by --radius source pixels on
each side, in the color of the ink around it, with soft edges. The canvas size
stays the same (check nothing touches the edge: it's reported).

	thicken_toned.py art/props/cafe_kitchen_beer.png [more files] [--radius 2.0]

Writes over the files, after copying them to
~/hear_it_bin/_thicken_backup_<yyyymmdd>/ (--out DIR writes there instead and
backs up nothing). Needs numpy, Pillow and OpenCV (pip install opencv-python).
"""
import argparse, os, shutil, sys, time
from pathlib import Path
import numpy as np
from PIL import Image
try:
	import cv2
except ImportError:
	sys.exit("Needs OpenCV: pip install opencv-python")

UP = 4  # worked on at 4x, for smooth edges


def thicken(im: Image.Image, radius: float) -> Image.Image:
	im = im.convert("RGBA")
	w, h = im.size
	pad = int(np.ceil(radius)) + 2
	big = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
	big.paste(im, (pad, pad))
	a = np.array(big.resize((big.width * UP, big.height * UP), Image.BICUBIC)).astype(np.float32)
	rgb, al = a[..., :3], np.clip(a[..., 3] / 255.0, 0, 1)
	lum = rgb @ np.array([0.299, 0.587, 0.114], np.float32)
	dark = np.percentile(lum[al > 0.6], 4)  # this sprite's ink tone
	hi, lo = min(dark + 55.0, 125.0), max(dark - 5.0, 0.0)
	ink = np.clip((hi - lum) / (hi - lo), 0, 1) * al
	r = int(round(radius * UP))
	k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))
	m = (ink > 0.5).astype(np.float32)
	d = cv2.GaussianBlur(cv2.dilate(m, k), (0, 0), 1.2)  # soft edge
	wsum = cv2.GaussianBlur(m, (0, 0), r)
	col = np.dstack([cv2.GaussianBlur(rgb[..., c] * m, (0, 0), r) for c in range(3)]) / np.maximum(wsum, 1e-4)[..., None]
	d = np.clip(d - ink, 0, 1)  # only where it adds ink
	out_rgb = np.where((al > 0.01)[..., None], rgb * (1 - d[..., None]) + col * d[..., None], col)
	out_a = np.maximum(al, d)
	out = np.dstack([np.clip(out_rgb, 0, 255), np.clip(out_a * 255, 0, 255)]).astype(np.uint8)
	o = Image.fromarray(out, "RGBA").resize((big.width, big.height), Image.BOX)
	return o.crop((pad, pad, pad + w, pad + h))


def main():
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("files", nargs="+")
	ap.add_argument("--radius", type=float, default=2.0, help="how much each line grows on each side, in source px")
	ap.add_argument("--out", help="write here instead of over the files")
	a = ap.parse_args()
	backup = None
	if not a.out:
		backup = Path.home() / "hear_it_bin" / time.strftime("_thicken_backup_%Y%m%d")
		backup.mkdir(parents=True, exist_ok=True)
	for f in a.files:
		p = Path(f).expanduser()
		res = thicken(Image.open(p), a.radius)
		if backup:
			shutil.copy2(p, backup / p.name)
		dst = Path(a.out).expanduser() / p.name if a.out else p
		dst.parent.mkdir(parents=True, exist_ok=True)
		res.save(dst)
		e = np.array(res)[..., 3]
		note = "  (touches the canvas edge: check it)" if max(e[0].max(), e[-1].max(), e[:, 0].max(), e[:, -1].max()) > 40 else ""
		print(f"{p.name} -> {dst}{note}", flush=True)
	if backup:
		print(f"Originals in {backup}", flush=True)


if __name__ == "__main__":
	main()
