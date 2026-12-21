#!/usr/bin/env python3
"""Install an NPC's trial bodies (gemini_promote/trial/<npc>/body) in the project, all on ONE canvas
size with the neck centered left to right and the feet on one line, and place the heads.

	install_bodies.py baker            # what it would do; writes only a preview picture
	install_bodies.py baker --apply    # back up, then install
	install_bodies.py baker --apply --no-heads   # leave data/npc/<npc>.tres alone

Seated trial bodies (Sit*) are left for install_seated.py, unless --with-seated: for an NPC with no full seated
sprites (drawn new from a ref's seated bodies at the standing scale), they go on the same canvas, heads on their necks.
The Neutral body is gemini_promote/starters/<npc>_Neutral_neck.png if there is one, else the project's.
Heads: the Neutral head is found in full/<npc>_Neutral.png (it was cut from it), which gives its spot over
the neck; every standing body gets that spot, lowered where the neck is lower (Joy). A head's usual shift
from the Neutral head, if the old data has one, is kept. This REPLACES the saved head_offsets of the
standing bodies; the seated bodies' are kept. Head sizes set by hand on any body are used on all of them. Close the Sprite Manager first: it would save over them.
Preview: gemini_promote/trial/<npc>/heads.png.
Backup: ~/hear_it_bin/_<npc>_bodies_backup_<date>[_n]/ (the bodies and the data file).
"""
import argparse, datetime, re, shutil, statistics, sys
from pathlib import Path
from PIL import Image, ImageDraw
import numpy as np
from scipy.signal import fftconvolve

PAD = 30
BIN = Path.home() / "hear_it_bin"  # trial bodies, starters, backups
PROJECT = Path.home() / "hear_it_do_it"


def mask(a):
	return a[..., 3] > 40


def neck(a):
	"""(center x, width, top y) of the neck: a flat-topped solid run 75..185 px wide going down 25 rows,
	or for a tilted neck (a leaning Handshake) the middle of what's at the very top."""
	m = mask(a)
	for y in range(2, m.shape[0] // 2):
		xs = np.where(m[y + 3] & m[y + 25])[0]
		if not xs.size:
			continue
		for r in np.split(xs, np.where(np.diff(xs) > 1)[0] + 1):
			lo, hi = r[0], r[-1] + 1
			if 75 <= r.size <= 185 and m[y + 3:y + 25, lo:hi].mean() > 0.97 and not m[max(0, y - 3):y, lo + 6:hi - 6].any() \
					and m[y + 3, lo + 6:hi - 6].all() and m[y + 1, lo + 6:hi - 6].mean() > 0.6:
				return (lo + hi) / 2, r.size, y
	xs = np.where(m[:40].any(axis=0))[0]
	if xs.size and xs[-1] - xs[0] < 220:
		return (xs[0] + xs[-1] + 1) / 2, xs[-1] - xs[0] + 1, 6
	return None


def neck_like(a, ref, n):
	"""The neck found by matching the Neutral's neck and collar (for an uneven neck beside a raised hand)."""
	x, w, y = n
	lo, hi = max(0, int(x - w)), int(x + w)
	t = ink(ref[y:y + int(ref.shape[0] * 0.14), lo:hi])
	r = fftconvolve(np.pad(ink(a), 40), t[::-1, ::-1], mode="valid")
	r = r[:a.shape[0] // 2]
	ty, tx = np.unravel_index(r.argmax(), r.shape)
	score = r.max() / max(1.0, np.abs(t).sum())
	print(f"  (neck matched to the Neutral's: {score:.2f})")
	return (tx - 40 + x - lo, w, ty - 40) if score > 0.75 else None


def crop(path):
	"""The figure as an array, 6 empty rows above it."""
	a = np.array(Image.open(path).convert("RGBA"))
	m = mask(a)
	ys, xs = np.where(m.any(axis=1))[0], np.where(m.any(axis=0))[0]
	return np.pad(a[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1], ((6, 0), (0, 0), (0, 0)))


def feet(a):
	xs = np.where(mask(a)[int(a.shape[0] * 0.95):].any(axis=0))[0]
	return xs[0], xs[-1] + 1


def ink(a):
	return np.where(a[..., 3] > 127, np.where(a[..., 0] < 128, 1.0, -1.0), 0.0)


def head_spot(npc_dir, npc, neutral, nx):
	"""(right of the neck, above the feet) of the Neutral head's center, from the full Neutral."""
	full = crop(npc_dir / "full" / f"{npc}_Neutral.png")
	head = np.array(Image.open(npc_dir / "head" / f"{npc}_Neutral.png").convert("RGBA"))
	r = fftconvolve(np.pad(ink(full), 80), ink(head)[::-1, ::-1], mode="valid")
	y, x = np.unravel_index(r.argmax(), r.shape)
	score = r.max() / np.abs(ink(head)).sum()
	(fl, fr), (bl, br) = feet(full), feet(neutral)
	print(f"head found in the full Neutral: match {score:.3f}, feet {fr - fl} px there, {br - bl} px on the body")
	if score < 0.9 or abs((fr - fl) / (br - bl) - 1) > 0.03:
		return None
	return x - 80 + head.shape[1] / 2 - (fl + fr) / 2 - (nx - (bl + br) / 2), full.shape[0] - (y - 80 + head.shape[0] / 2)


OFFSETS = re.compile(r"^head_offsets = \{\n(.*?)\n\}\n(?=\w|\Z)", re.S | re.M)


def read_offsets(text):
	m = OFFSETS.search(text)
	out = {}
	for h, b in re.findall(r'"(\w+)": \{\n(.*?)\n\}', m.group(1) + "\n}" if m else "", re.S):
		out[h] = {p: (float(x), float(y)) for p, x, y in re.findall(r'"(\w+)": Vector2\((-?[\d.]+), (-?[\d.]+)\)', b)}
	return out


SCALES = re.compile(r"^head_scales = \{\n(.*?)\n\}\n(?=\w|\Z)", re.S | re.M)


def read_scales(text):
	m = SCALES.search(text)
	out = {}
	for h, b in re.findall(r'"(\w+)": \{\n(.*?)\n\}', m.group(1) + "\n}" if m else "", re.S):
		out[h] = {p: float(v) for p, v in re.findall(r'"(\w+)": (-?[\d.]+)', b)}
	return out


def put_block(text, name, pattern, values, fmt):
	"""Writes a {head: {body: value}} dictionary into the data file's text."""
	block = name + " = {\n" + ",\n".join(
		'"%s": {\n%s\n}' % (hd, ",\n".join(f'"{p}": {fmt(v)}' for p, v in sorted(vs.items())))
		for hd, vs in values.items()) + "\n}\n"
	if pattern.search(text):
		return pattern.sub(lambda m: block, text, count=1)
	if "\nposes = {" in text:
		return text.replace("\nposes = {", "\n" + block + "poses = {", 1)
	return text.rstrip("\n") + "\n" + block


def main():
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("npc")
	ap.add_argument("--apply", action="store_true", help="write to the project (backs up first)")
	ap.add_argument("--no-heads", action="store_true", help="don't place the heads")
	ap.add_argument("--with-seated", action="store_true", help="install the Sit* trial bodies too, heads placed on their necks "
		"(for an NPC with no full seated sprites; otherwise use install_seated.py)")
	args = ap.parse_args()
	npc, npc_dir = args.npc, PROJECT / "art" / "npc" / args.npc
	body_dir, data = npc_dir / "body", PROJECT / "data" / "npc" / f"{args.npc}.tres"
	trial = BIN / "gemini_promote" / "trial" / npc

	neutral = BIN / "gemini_promote" / "starters" / f"{npc}_Neutral_neck.png"
	items = {"Neutral": neutral if neutral.exists() else body_dir / f"{npc}_Neutral.png"}
	seated = []
	for p in sorted((trial / "body").glob(f"{npc}_*.png")):
		pose = p.stem[len(npc) + 1:]
		if pose.startswith("Sit") and not args.with_seated:  # seated bodies are install_seated.py's
			seated.append(pose)
			continue
		items[pose] = p
	if seated:
		print(f"skipping {', '.join(seated)}: install them with install_seated.py after this")
	if len(items) == 1:
		sys.exit(f"No trial bodies in {trial / 'body'}")
	figs, half, h = {}, 0, 0
	for pose, f in items.items():
		a = crop(f)
		n = neck(a)
		if n is None and "Neutral" in figs:
			n = neck_like(a, figs["Neutral"][0], neck(figs["Neutral"][0]))
		if n is None:
			sys.exit(f"{pose}: no neck found in {f}")
		x, w, y = n
		print(f"{pose:12s} {a.shape[1]}x{a.shape[0] - 6}  neck at {x:.0f}, {w} px wide, top {a.shape[0] - y} px above the feet")
		figs[pose] = (a, x, a.shape[0] - y)
		half, h = max(half, x, a.shape[1] - x), max(h, a.shape[0])
	W, H = 2 * (int(half) + 1 + PAD), h + 2 * PAD
	print(f"canvas {W} x {H}")

	offsets, scales = None, {}
	if not args.no_heads:
		spot = head_spot(npc_dir, npc, figs["Neutral"][0], figs["Neutral"][1])
		if spot is None:
			print("Can't place the heads from the full Neutral: place them in the Sprite Manager.")
		else:
			dx, above = spot
			text = data.read_text() if data.exists() else ""
			old, old_s = read_offsets(text), read_scales(text)
			nh, nx, nt = neck(figs["Neutral"][0]), figs["Neutral"][1], figs["Neutral"][2]
			drops = {}
			for pose, (a, x, top) in figs.items():
				drops[pose] = 0
				if pose == "Neutral" or pose.startswith("Side"):
					continue
				hit = neck_like(a, figs["Neutral"][0], nh)
				d = nt - (a.shape[0] - hit[2]) if hit and abs(hit[0] - x) < 25 else nt - top if pose in ("Joy", "Handshake") else 0
				drops[pose] = d if abs(d) > 8 else 0
			print("shoulders lower (+) or higher (-) than the Neutral's: " + (", ".join(f"{p} {v}" for p, v in drops.items() if v) or "none"))
			base = old.get("Neutral", {})
			offsets = {}
			for head in sorted(p.stem[len(npc) + 1:] for p in (npc_dir / "head").glob(f"{npc}_*.png")):
				# Sizes and shifts already set by hand, relative to the Neutral head's on the same body.
				ns = lambda p: old_s.get("Neutral", {}).get(p, 1.0)
				rel = [v / ns(p) for p, v in old_s.get(head, {}).items()]
				sc = round(statistics.median(rel), 4) if rel else 1.0
				scales[head] = {p: v for p, v in old_s.get(head, {}).items() if p not in figs}
				d = [((x - base[p][0]) / ns(p), (y - base[p][1]) / ns(p)) for p, (x, y) in old.get(head, {}).items() if p in base]
				tx, ty = (statistics.median(v[0] for v in d), statistics.median(v[1] for v in d)) if d else (0, 0)
				offsets[head] = {p: v for p, v in old.get(head, {}).items() if p not in figs}
				for pose, (a, x, top) in figs.items():
					scales[head][pose] = sc
					offsets[head][pose] = (round(dx + tx), round(H / 2 - PAD - above + drops[pose] + ty))

	canvases = {}
	for pose, (a, x, top) in figs.items():
		c = Image.new("RGBA", (W, H), (255, 255, 255, 0))
		c.paste(Image.fromarray(a), (round(W / 2 - x), H - PAD - a.shape[0]))
		canvases[pose] = c
	if offsets:
		preview(npc_dir, npc, canvases, offsets, scales, trial / "heads.png")
	if not args.apply:
		print("Nothing installed (add --apply).")
		return

	stem = BIN / f"_{npc}_bodies_backup_{datetime.date.today():%Y%m%d}"
	bk, n = stem, 2
	while bk.exists():
		bk, n = Path(f"{stem}_{n}"), n + 1
	bk.mkdir()
	for p in body_dir.glob("*.png"):
		shutil.copy2(p, bk / p.name)
	if data.exists():
		shutil.copy2(data, bk / data.name)
	for pose, c in canvases.items():
		c.save(body_dir / f"{npc}_{pose}.png")
	print(f"Installed {len(canvases)} bodies in {body_dir}\nOld ones: {bk}")
	if offsets and data.exists():
		text = put_block(data.read_text(), "head_offsets", OFFSETS, offsets, lambda v: f"Vector2({v[0]:g}, {v[1]:g})")
		text = put_block(text, "head_scales", SCALES, scales, lambda v: repr(float(v)))
		data.write_text(text)
		print(f"Heads placed in {data}. Reopen the Sprite Manager to see them.")


def preview(npc_dir, npc, canvases, offsets, scales, out):
	s, show = 0.33, {"SideNeutral": "ProfileSilent", "Wave": "Happy", "Joy": "Laughing", "Shrug": "Worried"}
	sheet = Image.new("RGB", (2500, 1500), (120, 170, 220))
	d, x, y = ImageDraw.Draw(sheet), 0, 0
	for pose, b in canvases.items():
		head = show.get(pose, "Neutral")
		head = head if head in offsets else "Neutral"
		k = Image.open(npc_dir / "head" / f"{npc}_{head}.png").convert("RGBA")
		ks = scales[head][pose]
		k = k.resize((round(k.width * ks), round(k.height * ks)), Image.LANCZOS)
		c = Image.new("RGBA", (b.width, b.height + 500), (0, 0, 0, 0))
		c.alpha_composite(b, (0, 500))
		ox, oy = offsets[head][pose]
		c.alpha_composite(k, (max(0, int(b.width / 2 + ox - k.width / 2)), max(0, int(500 + b.height / 2 + oy - k.height / 2))))
		bb = c.getchannel("A").getbbox()
		c = c.crop((bb[0], 0, bb[2], c.height)).resize((int((bb[2] - bb[0]) * s), int(c.height * s)), Image.LANCZOS)
		if x + c.width > sheet.width:
			x, y = 0, y + 740
		sheet.paste(c, (x, y), c)
		d.text((x + 5, y + c.height + 4), f"{pose}", fill=(0, 0, 0))
		x += c.width + 15
	out.parent.mkdir(parents=True, exist_ok=True)
	sheet.save(out)
	print(f"Preview: {out}")


if __name__ == "__main__":
	main()
