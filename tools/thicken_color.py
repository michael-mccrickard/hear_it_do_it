#!/usr/bin/env python3
"""Thickens the near-black outlines of colored prop art (peppers, the cherry bag, ...).

Only near-black pixels count as line (dark colored fills like a red pepper's shading
don't); big black areas are left alone; the grown line is drawn in the art's own line
color over the original. Small separate marks (under --small of h^2) grow only
--small-grow px, so details inside (a strawberry's seeds, a face) don't clot.

	python3 thicken_color.py --ratio 0.022 OUT_DIR IN.png ...   # target: line = ratio x canvas height
	python3 thicken_color.py --grow 3 OUT_DIR IN.png ...        # grow every file 3 px each side
"""
import argparse, os
import numpy as np
from PIL import Image
from scipy import ndimage


def disk(r):
	y, x = np.ogrid[-r:r + 1, -r:r + 1]
	return x * x + y * y <= r * r + r


def stroke_width(mask):
	dist = ndimage.distance_transform_edt(mask)
	ridge = (dist >= ndimage.grey_dilation(dist, size=(3, 3))) & (dist > 0)
	v = dist[ridge]
	return 2 * float(np.median(v)) if v.size else 0.0


def analyse(im, dark_lo, dark_hi):
	arr = np.asarray(im.convert("RGBA")).astype(np.float32) / 255.0
	rgb, a = arr[..., :3], arr[..., 3]
	# Line strength: how close to black (by the brightest channel), times alpha.
	ink_v = np.clip((1.0 - rgb.max(-1) - dark_lo) / (dark_hi - dark_lo), 0, 1) * a
	ink = ink_v > 0.5
	k = max(3, int(round(stroke_width(ink) * 1.2)))
	fills = ndimage.binary_dilation(ndimage.binary_opening(ink, structure=disk(k)), structure=disk(1))
	lines = ink & ~fills
	return rgb, a, ink_v, fills, lines


def thicken(im, r, small_frac=0.0, small_grow=1, dark_lo=0.55, dark_hi=0.8, protect=()):
	"""protect: (x0, y0, x1, y1) boxes whose lines aren't grown (lettering)."""
	rgb, a, ink_v, fills, lines = analyse(im, dark_lo, dark_hi)
	line_color = np.median(rgb[lines & (ink_v > 0.95)], axis=0) if (lines & (ink_v > 0.95)).any() else np.zeros(3)
	src = np.where(fills, 0, ink_v).astype(np.float32)
	for x0, y0, x1, y1 in protect:
		src[y0:y1, x0:x1] = 0
	grow = lambda m, rr: ndimage.grey_dilation(m, footprint=disk(rr)) if rr > 0 else m
	grown = grow(src, r)
	if small_frac > 0:
		h = a.shape[0]
		lab, _ = ndimage.label(lines, structure=np.ones((3, 3)))
		areas = np.bincount(lab.ravel())
		ids = np.where(areas < small_frac * h * h)[0]
		small = np.isin(lab, ids[ids > 0])
		grown = np.maximum(grow(np.where(small, 0, src).astype(np.float32), r),
			grow(np.where(small, src, 0).astype(np.float32), small_grow))
	grown = np.maximum(grown, 0)
	out_a = grown + a * (1 - grown)
	out_rgb = (line_color * grown[..., None] + rgb * (a * (1 - grown))[..., None]) / np.maximum(out_a, 1e-6)[..., None]
	out = (np.clip(np.dstack([out_rgb, out_a]), 0, 1) * 255 + 0.5).astype(np.uint8)
	return Image.fromarray(out, "RGBA")


def line_width(im, dark_lo=0.55, dark_hi=0.8):
	return stroke_width(analyse(im, dark_lo, dark_hi)[4])


if __name__ == "__main__":
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("out_dir")
	ap.add_argument("files", nargs="+")
	ap.add_argument("--ratio", type=float, default=None, help="target line width / canvas height")
	ap.add_argument("--grow", type=int, default=None, help="px to grow each side (instead of --ratio)")
	ap.add_argument("--small", type=float, default=0.0)
	ap.add_argument("--small-grow", type=int, default=1)
	ap.add_argument("--protect", action="append", default=[], help="x0,y0,x1,y1: a box whose lines aren't grown (lettering); repeatable")
	ap.add_argument("--dark", type=float, nargs=2, default=(0.55, 0.8), metavar=("LO", "HI"), help="line strength ramps from 1-max(rgb)=LO to HI")
	args = ap.parse_args()
	os.makedirs(args.out_dir, exist_ok=True)
	for f in args.files:
		im = Image.open(f)
		w = line_width(im, *args.dark)
		r = args.grow if args.grow is not None else max(0, int(round((args.ratio * im.height - w) / 2)))
		boxes = [tuple(int(v) for v in b.split(",")) for b in args.protect]
		out = thicken(im, r, args.small, args.small_grow, *args.dark, protect=boxes)
		dst = os.path.join(args.out_dir, os.path.basename(f))
		out.save(dst)
		print(f"{os.path.basename(f)}: lines {w:.1f} px -> grow {r} each side -> {line_width(out, *args.dark):.1f} px", flush=True)
