"""Thickens a sprite's line art: dark strokes grow outward to a target width
(a fraction of the figure's height); big dark fills (hair, a black shirt) are
left alone, so the white details inside them (buttons) aren't eaten.
Usage: thicken_lines.py RATIO OUT_DIR IN.png...   (RATIO: stroke width / figure height)
       GROW=4 thicken.py 0 OUT_DIR IN.png...  (grow every file by the same px each
       side: one NPC's poses drawn at one scale, from its standing sprite's figure)"""
import sys, os
import numpy as np
import cv2
from PIL import Image


def disk(r):
	return cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))


def stroke_width(mask):
	"""The typical stroke width of a binary mask: twice the median distance
	to the background along the mask's medial line (ridge of the distance map)."""
	dist = cv2.distanceTransform(mask.astype(np.uint8), cv2.DIST_L2, 5)
	ridge = (dist >= cv2.dilate(dist, np.ones((3, 3), np.uint8))) & (dist > 0)
	v = dist[ridge]
	return 2 * float(np.median(v)) if v.size else 0.0


def thicken(path, ratio, out_dir):
	im = np.array(Image.open(path).convert("RGBA")).astype(np.float32) / 255.0
	rgb, a = im[..., :3], im[..., 3]
	dark = (1.0 - rgb.mean(-1)) * a  # 0..1 ink
	ink = dark > 0.5
	ys = np.where(a > 0.08)[0]
	h = ys.max() - ys.min() + 1
	# Fills: what survives an opening wider than a line.
	w0 = stroke_width(ink)
	k = max(3, int(round(w0 * 1.2)))
	fills = cv2.morphologyEx(ink.astype(np.uint8), cv2.MORPH_OPEN, disk(k)).astype(bool)
	fills = cv2.dilate(fills.astype(np.uint8), disk(1)).astype(bool)
	lines = ink & ~fills
	w_line = stroke_width(lines)
	target = ratio * h
	r = max(0, int(round((target - w_line) / 2)))
	if os.environ.get("GROW"):
		r = int(os.environ["GROW"])
	line_ink = np.where(fills, 0, dark).astype(np.float32)
	grown = cv2.dilate(line_ink, disk(r)) if r > 0 else line_ink
	# Small marks (wrinkles, eyes, a mouth) grow less, so faces don't clot:
	# separate strokes smaller than SMALL (a fraction of h^2) grow SMALL_GROW px.
	small_frac = float(os.environ.get("SMALL", "0"))
	if small_frac > 0 and r > 0:
		n, lab, stats, _ = cv2.connectedComponentsWithStats(lines.astype(np.uint8), connectivity=8)
		small_ids = np.where(stats[:, cv2.CC_STAT_AREA] < small_frac * h * h)[0]
		small_ids = small_ids[small_ids > 0]
		small_mask = np.isin(lab, small_ids)
		# the area each small mark claims once grown fully: it gets the light growth there
		claim = cv2.dilate(small_mask.astype(np.uint8), disk(r + 1)).astype(bool)
		big_ink = np.where(small_mask, 0, line_ink).astype(np.float32)
		g_big = cv2.dilate(big_ink, disk(r))
		sg = int(os.environ.get("SMALL_GROW", "1"))
		small_ink = np.where(small_mask, line_ink, 0).astype(np.float32)
		g_small = cv2.dilate(small_ink, disk(sg)) if sg > 0 else small_ink
		grown = np.maximum(g_big, g_small)
		print("  %d small marks kept light" % small_ids.size)
	# Black, with alpha `grown`, over the original.
	out_a = grown + a * (1 - grown)
	out_rgb = (rgb * (a * (1 - grown))[..., None]) / np.maximum(out_a, 1e-6)[..., None]
	out = np.dstack([out_rgb, out_a])
	out = (np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8)
	os.makedirs(out_dir, exist_ok=True)
	dst = os.path.join(out_dir, os.path.basename(path))
	Image.fromarray(out, "RGBA").save(dst)
	print("%s: h %d, lines %.1f px -> target %.1f px (grow %d px each side), fills opened at %d" % (
		os.path.basename(path), h, w_line, target, r, k))


if __name__ == "__main__":
	ratio = float(sys.argv[1])
	for p in sys.argv[3:]:
		thicken(p, ratio, sys.argv[2])
