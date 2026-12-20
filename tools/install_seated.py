#!/usr/bin/env python3
"""Install an NPC's seated bodies (gemini_promote/trial/<npc>/body/<npc>_Sit*.png) on its standing body
canvas, with the heads, clothes and worn hats carried over from its full seated sprites.

	install_seated.py man2            # what it would do; writes only a preview picture
	install_seated.py man2 --apply    # back up, then install
	install_seated.py man2 --clean-full   # later, once the game looks right: delete the full sprites but Distressed

Run it after install_bodies.py (the standing bodies, the Neutral body's canvas and the standing head
spots must be in place) and before deleting the full seated sprites, which it reads:
full/<npc>_SitFacing.png, _SitIsometric.png, _SitProfile.png.

For each seated pose:
  1. The head's size in the full sprite: the Neutral head (ProfileSilent for SitProfile) is matched in it
     by ink correlation over a range of scales. A fully frontal head (SitFacing) matches a three-quarter
     Neutral poorly; when its score is under --min-score, SitIsometric's scale is used (the seated
     sprites are drawn at one scale). --k SitFacing=0.82 sets one by hand.
  2. Where the trial body sits in the full sprite (matched the same way).
  3. The body is scaled so the head draws at 1.0. If the figure would then reach higher than --margin px
     from the top of the canvas, body and head are both scaled down by g (saved in head_scales).
  4. On the canvas: feet on the Neutral body's feet line, the top of the neck centered.
  5. Head spots from the canvas center: Neutral on all three, ProfileSilent and ProfileTalk on SitProfile
     (ProfileTalk keeps its shift from ProfileSilent on SideNeutral). Other heads fall back to Neutral's.
  6. Clothes seeds (full/Sit*) are mapped onto body/Sit*, moved off lines onto the same color if needed.
  7. Worn props fitted on a full seated pose (prop_fits[prop][Sit*], props in art/props/worn/) become
     worn_fits[prop][Neutral] (ProfileSilent for SitProfile), and those prop_fits entries are dropped.
  8. poses: sit_facing / sit_isometric = [Sit*, Neutral, TalkNeutral], sit_profile = [SitProfile,
     ProfileSilent, ProfileTalk]; the extra's sit_*_<mood> full poses are removed.

Preview: gemini_promote/trial/<npc>/seated.png (full sprite | rebuilt figure with hat and seeds).
Backup: ~/hear_it_bin/_<npc>_seated_backup_<date>[_n]/ (seated bodies already there and the data file).
It leaves the full sprites alone. Once the game looks right, --clean-full deletes them (all but Distressed)
and any images loose in the NPC's folder, after copying them to ~/hear_it_bin/_<npc>_full_backup_<date>[_n]/,
and drops the data file's entries that used them (full_sprites, poses, prop_fits, clothes).
Close the Sprite Manager first: it would save over the data file.
"""
import argparse, datetime, re, shutil, sys
from pathlib import Path
from PIL import Image, ImageDraw
import numpy as np
from scipy import ndimage
from scipy.signal import fftconvolve

sys.path.insert(0, str(Path(__file__).resolve().parent))
import install_bodies as ib  # head_offsets / head_scales reading and writing

BIN = Path.home() / "hear_it_bin"
PROJECT = Path.home() / "hear_it_do_it"
SITS = ["SitFacing", "SitIsometric", "SitProfile"]
HEAD_FOR = {"SitFacing": "Neutral", "SitIsometric": "Neutral", "SitProfile": "ProfileSilent"}
POSES = {
	"sit_facing": ["SitFacing", "Neutral", "TalkNeutral"],
	"sit_isometric": ["SitIsometric", "Neutral", "TalkNeutral"],
	"sit_profile": ["SitProfile", "ProfileSilent", "ProfileTalk"],
}
SEED_COLORS = {"top": (255, 0, 0, 255), "bottom": (0, 0, 255, 255), "keep": (255, 140, 0, 255)}


def rgba(path):
	return np.array(Image.open(path).convert("RGBA"))


def bbox(a):
	m = a[..., 3] > 40
	ys, xs = np.where(m.any(axis=1))[0], np.where(m.any(axis=0))[0]
	return xs[0], ys[0], xs[-1] + 1, ys[-1] + 1


def crop(a):
	x0, y0, x1, y1 = bbox(a)
	return a[y0:y1, x0:x1], (x0, y0)


def ink(a):
	return np.where(a[..., 3] > 127, np.where(a[..., :3].mean(axis=2) < 128, 1.0, -1.0), 0.0)


def resize(a, k):
	im = Image.fromarray(a)
	return np.array(im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS))


def match(big, small, scales):
	"""Best place for `small` scaled by one of `scales` in `big`: (score, scale, x, y, (h, w))."""
	bi = ink(big)
	best = None
	for k in scales:
		t = ink(resize(small, k))
		py, px = 60 + max(0, t.shape[0] - bi.shape[0]), 60 + max(0, t.shape[1] - bi.shape[1])
		r = fftconvolve(np.pad(bi, ((py, py), (px, px))), t[::-1, ::-1], mode="valid")
		score = r.max() / max(1.0, np.abs(t).sum())
		if best is None or score > best[0]:
			y, x = np.unravel_index(r.argmax(), r.shape)
			best = (score, k, x - px, y - py, t.shape)
	return best


def match_refined(big, small, lo, hi, step):
	b = match(big, small, np.arange(lo, hi + 1e-9, step))
	return match(big, small, np.arange(b[1] - step, b[1] + step + 1e-9, step / 4))


def color(a, x, y):
	h, w = a.shape[:2]
	x, y = int(round(x)), int(round(y))
	if not (0 <= x < w and 0 <= y < h) or a[y, x, 3] < 128:
		return "clear"
	return "black" if a[y, x, :3].mean() < 128 else "white"


# ---- data file text

def block(text, name):
	"""(start, end, body) of a top-level `name = {...}` block, or None."""
	m = re.search(r"^%s = \{\n(.*?)\n?\}\n(?=\w|\Z)" % name, text, re.S | re.M)
	return (m.start(), m.end(), m.group(1)) if m else None


def set_block(text, name, body, before="poses = {"):
	new = f"{name} = {{\n{body}\n}}\n" if body else ""
	b = block(text, name)
	if b:
		return text[:b[0]] + new + text[b[1]:]
	if not new:
		return text
	i = text.find("\n" + before)
	return text[:i + 1] + new + text[i + 1:] if i >= 0 else text.rstrip("\n") + "\n" + new


def entries(body):
	"""'"key": {\\n...\\n}' items of a two-level dictionary -> {key: inner text}."""
	return dict(re.findall(r'^"([^"]+)": \{\n(.*?)\n\}', body or "", re.S | re.M))


def vec_lists(inner):
	"""'"top": [Vector2(1, 2), ...]' lines -> {"top": [(1, 2), ...]}."""
	out = {}
	for k, v in re.findall(r'^"(\w+)": \[(.*?)\],?$', inner, re.M):
		out[k] = [(float(a), float(b)) for a, b in re.findall(r"Vector2\((-?[\d.e]+), (-?[\d.e]+)\)", v)]
	return out


def fit_items(inner):
	"""'"Pose": [Vector2(x, y), h, "front"]' lines -> {pose: ((x, y), h, side)}."""
	out = {}
	for p, x, y, h, rest in re.findall(r'^"(\w+)": \[Vector2\((-?[\d.e]+), (-?[\d.e]+)\), (-?[\d.e]+)(.*?)\],?$', inner, re.M):
		side = re.search(r'"(\w+)"', rest)
		out[p] = ((float(x), float(y)), float(h), side.group(1) if side else "front")
	return out


def fmt_vec(v):
	return f"Vector2({round(v[0], 1):g}, {round(v[1], 1):g})"


def fmt_fits(fits):
	return ",\n".join(f'"{p}": [{fmt_vec(c)}, {round(h, 4):g}, "{s}"]' for p, (c, h, s) in fits.items())


def fmt_two_level(d, inner_fmt):
	return ",\n".join(f'"{k}": {{\n{inner_fmt(v)}\n}}' for k, v in d.items())


# ---- the work

def plan(args):
	npc = args.npc
	nd = PROJECT / "art" / "npc" / npc
	trial = BIN / "gemini_promote" / "trial" / npc / "body"
	data = PROJECT / "data" / "npc" / f"{npc}.tres"
	neutral_body = nd / "body" / f"{npc}_Neutral.png"
	for p in [neutral_body, data] + [nd / "head" / f"{npc}_{h}.png" for h in ("Neutral", "ProfileSilent")]:
		if not p.exists():
			sys.exit(f"Missing {p}")
	nb = rgba(neutral_body)
	H, W = nb.shape[:2]
	feet = bbox(nb)[3]
	text = data.read_text()
	k_set = dict((s.split("=")[0], float(s.split("=")[1])) for s in args.k)
	poses = [p for p in SITS if (trial / f"{npc}_{p}.png").exists() and (nd / "full" / f"{npc}_{p}.png").exists()]
	missing = [p for p in SITS if p not in poses]
	if missing:
		print(f"skip {', '.join(missing)}: needs both {trial}/{npc}_<pose>.png and full/{npc}_<pose>.png")
	if not poses:
		sys.exit("Nothing to install.")
	print(f"canvas {W} x {H}, feet at {feet} (from {neutral_body.name})")

	found = {}
	for pose in poses:
		full_raw = rgba(nd / "full" / f"{npc}_{pose}.png")
		full, (fx0, fy0) = crop(full_raw)
		head = rgba(nd / "head" / f"{npc}_{HEAD_FOR[pose]}.png")
		body, _ = crop(rgba(trial / f"{npc}_{pose}.png"))
		h = match(full, head, [k_set[pose]]) if pose in k_set else match_refined(full, head, 0.6, 1.1, 0.02)
		b = match_refined(full, body, 0.84, 1.12, 0.02)
		found[pose] = dict(full_raw=full_raw, full=full, origin=(fx0, fy0), head=head, body=body, h=h, b=b)
		print(f"{pose:13s} head {HEAD_FOR[pose]} at {h[1]:.3f} (match {h[0]:.2f}), body at {b[1]:.3f} (match {b[0]:.2f})")
	f = found.get("SitFacing")
	if f and "SitFacing" not in k_set and f["h"][0] < args.min_score and "SitIsometric" in found:
		k = found["SitIsometric"]["h"][1]
		f["h"] = match(f["full"], f["head"], [k])
		print(f"SitFacing     head match under {args.min_score}: using SitIsometric's scale {k:.3f}")

	out = {}
	for pose, d in found.items():
		_, kh, hx, hy, (hh, hw) = d["h"]
		_, kb, bx, by, _ = d["b"]
		s = 1.0 / kh  # the body's scale so the head draws at 1.0
		hcx, hcy = hx + hw / 2, hy + hh / 2  # head center, in the cropped full sprite
		head_px = d["head"].shape[0]
		body_h = round(d["body"].shape[0] * kb * s)
		top = feet - body_h + (hcy - by) * s - head_px / 2
		g = min(1.0, (feet - args.margin) / (feet - top))
		s *= g
		bs = resize(d["body"], kb * s)
		tops = np.where((bs[:20, :, 3] > 40).any(axis=0))[0]
		px, py = round(W / 2 - (tops[0] + tops[-1]) / 2), feet - bs.shape[0]
		to_canvas = lambda x, y, px=px, py=py, s=s, bx=bx, by=by: (px + (x - bx) * s, py + (y - by) * s)
		cx, cy = to_canvas(hcx, hcy)
		canvas = Image.new("RGBA", (W, H), (255, 255, 255, 0))
		canvas.paste(Image.fromarray(bs), (px, py))
		out[pose] = dict(d, g=g, s=s, canvas=canvas, offset=(round(cx - W / 2), round(cy - H / 2)), to_canvas=to_canvas, kh=kh, hx=hx, hy=hy)
		print(f"  {pose}: body {bs.shape[1]} x {bs.shape[0]}, head spot {out[pose]['offset']}" + (f", scaled {g:.3f} to fit" if g < 1 else ""))
	return dict(npc=npc, nd=nd, data=data, text=text, W=W, H=H, poses=out)


def carry_clothes(P):
	"""{"body/<pose>": {kind: [points from the canvas center]}} from the full poses' seeds."""
	cl = entries((block(P["text"], "clothes") or (0, 0, ""))[2])
	out = {}
	for pose, d in P["poses"].items():
		seeds = vec_lists(cl.get(f"full/{pose}", ""))
		if not seeds:
			print(f"  clothes: no full/{pose} seeds")
			continue
		raw, (fx0, fy0) = d["full_raw"], d["origin"]
		body = np.array(d["canvas"])
		opq = body[..., 3] > 127
		dark = opq & (body[..., :3].mean(axis=2) < 128)
		core = {"black": ndimage.binary_erosion(dark, iterations=4), "white": ndimage.binary_erosion(opq & ~dark, iterations=4)}
		new = {}
		for kind, pts in seeds.items():
			new[kind] = []
			for sx, sy in pts:
				ax, ay = sx + raw.shape[1] / 2, sy + raw.shape[0] / 2  # in the full sprite
				want = color(raw, ax, ay)
				x, y = d["to_canvas"](ax - fx0, ay - fy0)
				moved = 0.0
				if want in core and not core[want][int(round(y)), int(round(x))]:
					ys, xs = np.where(core[want])
					dd = (xs - x) ** 2 + (ys - y) ** 2
					i = dd.argmin()
					moved, x, y = dd[i] ** 0.5, float(xs[i]), float(ys[i])
				if moved > 30:
					print(f"  clothes: {pose} {kind} seed ({sx:g}, {sy:g}) moved {moved:.0f} px: check it in CLOTHES")
				new[kind].append((x - P["W"] / 2, y - P["H"] / 2))
		out[f"body/{pose}"] = new
	return out


def carry_hats(P):
	"""(worn_fits {prop: {head: fit}}, prop_fits left over) from prop_fits on the full seated poses."""
	worn_dir = PROJECT / "art" / "props" / "worn"
	pf = {p: fit_items(v) for p, v in entries((block(P["text"], "prop_fits") or (0, 0, ""))[2]).items()}
	wf = {p: fit_items(v) for p, v in entries((block(P["text"], "worn_fits") or (0, 0, ""))[2]).items()}
	for prop, fits in pf.items():
		if not (worn_dir / f"{prop}.png").exists():
			continue
		for pose in [p for p in fits if p in P["poses"]]:
			d, (c, hf, side) = P["poses"][pose], fits.pop(pose)
			head = HEAD_FOR[pose]
			raw, (fx0, fy0) = d["full_raw"], d["origin"]
			hh, hw = d["head"].shape[:2]
			ax, ay = c[0] + raw.shape[1] / 2 - fx0, c[1] + raw.shape[0] / 2 - fy0  # in the cropped full sprite
			fit = (((ax - d["hx"]) / d["kh"] - hw / 2, (ay - d["hy"]) / d["kh"] - hh / 2), hf * raw.shape[0] / d["kh"] / hh, side)
			if head in wf.get(prop, {}):
				print(f"  hats: {prop} already fitted on {head}, {pose}'s fit not used")
				continue
			wf.setdefault(prop, {})[head] = fit
			print(f"  hats: {prop} on {head} from {pose}")
	return wf, {p: f for p, f in pf.items() if f}


def preview(P, clothes, wf, out):
	worn_dir = PROJECT / "art" / "props" / "worn"
	panels = []
	for pose, d in P["poses"].items():
		full = Image.fromarray(d["full_raw"])
		c = d["canvas"].copy()
		dr = ImageDraw.Draw(c)
		for kind, pts in clothes.get(f"body/{pose}", {}).items():
			for x, y in pts:
				x, y = x + P["W"] / 2, y + P["H"] / 2
				dr.ellipse((x - 12, y - 12, x + 12, y + 12), fill=SEED_COLORS.get(kind, (0, 200, 0, 255)))
		head = Image.fromarray(d["head"])
		head = head.resize((round(head.width * d["g"]), round(head.height * d["g"])), Image.LANCZOS)
		hc = (P["W"] / 2 + d["offset"][0], P["H"] / 2 + d["offset"][1])
		big = Image.new("RGBA", (P["W"], P["H"] + 400), (0, 0, 0, 0))
		big.alpha_composite(c, (0, 400))
		big.alpha_composite(head, (round(hc[0] - head.width / 2), round(400 + hc[1] - head.height / 2)))
		for prop, fits in wf.items():
			if HEAD_FOR[pose] in fits and (worn_dir / f"{prop}.png").exists() and pose[3:].lower() in prop.lower():
				(fx, fy), hf, _ = fits[HEAD_FOR[pose]]
				hat = Image.open(worn_dir / f"{prop}.png").convert("RGBA")
				th = hf * d["head"].shape[0] * d["g"]
				hat = hat.resize((max(1, round(hat.width * th / hat.height)), max(1, round(th))), Image.LANCZOS)
				big.alpha_composite(hat, (round(hc[0] + fx * d["g"] - hat.width / 2), round(400 + hc[1] + fy * d["g"] - hat.height / 2)))
		for im in (full, big.crop(big.getbbox())):
			im = im.crop(im.getbbox())
			panels.append((pose, im.resize((max(1, round(im.width * 600 / im.height)), 600), Image.LANCZOS)))
	sheet = Image.new("RGB", (sum(p.width + 20 for _, p in panels) + 20, 640), (120, 170, 220))
	dr, x = ImageDraw.Draw(sheet), 20
	for i, (pose, p) in enumerate(panels):
		sheet.paste(p, (x, 10), p)
		dr.text((x, 615), f"{pose} {'full' if i % 2 == 0 else 'head + body'}", fill=(0, 0, 0))
		x += p.width + 20
	out.parent.mkdir(parents=True, exist_ok=True)
	sheet.save(out)
	print(f"Preview: {out}")


def write_data(P, clothes, wf, pf_left):
	npc, text = P["npc"], P["text"]
	# head spots and sizes
	off, sc = ib.read_offsets(text), ib.read_scales(text)
	side = off.get("ProfileTalk", {}).get("SideNeutral"), off.get("ProfileSilent", {}).get("SideNeutral")
	talk_shift = (side[0][0] - side[1][0], side[0][1] - side[1][1]) if all(side) else (0.0, 0.0)
	for pose, d in P["poses"].items():
		heads = ["Neutral"] + (["ProfileSilent", "ProfileTalk"] if pose == "SitProfile" else [])
		for h in heads:
			o = d["offset"]
			if h == "ProfileTalk":
				o = (o[0] + round(talk_shift[0] * d["g"]), o[1] + round(talk_shift[1] * d["g"]))
			off.setdefault(h, {})[pose] = o
			sc.setdefault(h, {})[pose] = round(d["g"], 4)
	text = ib.put_block(text, "head_offsets", ib.OFFSETS, off, lambda v: f"Vector2({v[0]:g}, {v[1]:g})")
	text = ib.put_block(text, "head_scales", ib.SCALES, sc, lambda v: repr(float(v)))
	# body list
	# every body in the folder (install_bodies.py doesn't list them), plus the seated ones being installed
	names = {f.stem[len(npc) + 1:] for f in (P["nd"] / "body").glob(f"{npc}_*.png")} | set(P["poses"])
	text = set_block(text, "body_sprites", ",\n".join(f'"{n}": "res://art/npc/{npc}/body/{npc}_{n}.png"' for n in sorted(names)), "full_sprites = {")
	# clothes: body/Sit* replace full/Sit*
	cl = entries((block(text, "clothes") or (0, 0, ""))[2])
	for pose in P["poses"]:
		if f"body/{pose}" in clothes:
			cl.pop(f"full/{pose}", None)
	cl.update({k: ",\n".join(f'"{kind}": [{", ".join(fmt_vec(p) for p in pts)}]' for kind, pts in sorted(v.items())) for k, v in clothes.items()})
	text = set_block(text, "clothes", fmt_two_level(cl, lambda v: v))
	# hats
	text = set_block(text, "prop_fits", fmt_two_level(pf_left, fmt_fits))
	text = set_block(text, "worn_fits", fmt_two_level(wf, fmt_fits))
	# poses
	b = block(text, "poses")
	items = dict(re.findall(r'^"(\w+)": (\[.*?\])', b[2], re.M)) if b else {}
	for k in [k for k in items if re.fullmatch(r"sit_(facing|isometric|profile)_\w+", k)]:
		del items[k]
	for k, v in POSES.items():
		if v[0] in P["poses"]:
			items[k] = "[" + ", ".join(f'"{x}"' for x in v) + "]"
	text = set_block(text, "poses", ",\n".join(f'"{k}": {items[k]}' for k in sorted(items)), "tier = ")
	if text.count("{") != text.count("}"):
		sys.exit("The data file came out unbalanced: nothing written.")
	return text


def backup_dir(name):
	stem = BIN / f"_{name}_{datetime.date.today():%Y%m%d}"
	bk, n = stem, 2
	while bk.exists():
		bk, n = Path(f"{stem}_{n}"), n + 1
	bk.mkdir(parents=True)
	return bk


def clean_full(npc):
	"""Deletes the NPC's full sprites but Distressed (and loose images in its folder), backed up first,
	and drops the data file's entries that used them."""
	nd = PROJECT / "art" / "npc" / npc
	data = PROJECT / "data" / "npc" / f"{npc}.tres"
	gone = [p for p in sorted((nd / "full").glob(f"{npc}_*.png")) if p.stem != f"{npc}_Distressed"]
	gone += sorted(p for p in nd.iterdir() if p.is_file() and p.suffix.lower() == ".png")
	if not gone:
		print("No full sprites to delete.")
		return
	if not (nd / "body" / f"{npc}_Neutral.png").exists():
		sys.exit(f"{npc} has no body/{npc}_Neutral.png: not a head/body NPC yet, nothing deleted.")
	bk = backup_dir(f"{npc}_full_backup")
	shutil.copy2(data, bk / data.name)
	for p in gone:
		shutil.copy2(p, bk / p.name)
		for f in (p, p.with_name(p.name + ".import")):
			if f.exists():
				f.unlink()
	poses = {p.stem[len(npc) + 1:] for p in gone if p.parent.name == "full"}
	text = data.read_text()
	b = block(text, "full_sprites")
	keep = [l.rstrip(",") for l in (b[2].split("\n") if b else []) if l.split('"')[1] not in poses] if b else []
	text = set_block(text, "full_sprites", ",\n".join(keep), "poses = {")
	bodies = set(re.findall(r'^"(\w+)":', (block(text, "body_sprites") or (0, 0, ""))[2], re.M))
	fulls = set(re.findall(r'^"(\w+)":', (block(text, "full_sprites") or (0, 0, ""))[2], re.M))
	pf = {p: {q: f for q, f in fit_items(v).items() if q in bodies or q in fulls} for p, v in entries((block(text, "prop_fits") or (0, 0, ""))[2]).items()}
	text = set_block(text, "prop_fits", fmt_two_level({p: f for p, f in pf.items() if f}, fmt_fits))
	cl = {k: v for k, v in entries((block(text, "clothes") or (0, 0, ""))[2]).items() if not (k.startswith("full/") and k[5:] in poses)}
	text = set_block(text, "clothes", fmt_two_level(cl, lambda v: v))
	b = block(text, "poses")
	items = dict(re.findall(r'^"(\w+)": (\[.*?\])', b[2], re.M)) if b else {}
	def gone_pose(v):  # a whole-sprite entry whose sprite is gone, or art that exists nowhere now
		parts = re.findall(r'"(\w*)"', v)
		return parts[0] not in fulls and (parts[0] not in bodies or len(parts) < 2 or parts[1] == "")
	dropped = [k for k, v in items.items() if gone_pose(v)]
	for k in dropped:
		del items[k]
	text = set_block(text, "poses", ",\n".join(f'"{k}": {items[k]}' for k in sorted(items)), "tier = ")
	if text.count("{") != text.count("}"):
		sys.exit("The data file came out unbalanced: files deleted (backed up), data file NOT changed.")
	data.write_text(text)
	print(f"Deleted {len(gone)} sprite(s): {', '.join(p.name for p in gone)}")
	if dropped:
		print(f"Poses removed: {', '.join(dropped)}")
	print(f"Backed up (with the data file) to {bk}")


def main():
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("npc")
	ap.add_argument("--apply", action="store_true", help="write to the project (backs up first)")
	ap.add_argument("--k", action="append", default=[], metavar="POSE=SCALE", help="the head's scale in a full seated sprite, by hand")
	ap.add_argument("--min-score", type=float, default=0.8, help="SitFacing head matches under this use SitIsometric's scale")
	ap.add_argument("--margin", type=int, default=40, help="px kept free above the head")
	ap.add_argument("--clean-full", action="store_true", help="delete the full sprites but Distressed (backed up) and their data entries")
	args = ap.parse_args()
	if args.clean_full and not args.apply:
		clean_full(args.npc)
		return

	P = plan(args)
	clothes = carry_clothes(P)
	wf, pf_left = carry_hats(P)
	preview(P, clothes, wf, BIN / "gemini_promote" / "trial" / P["npc"] / "seated.png")
	text = write_data(P, clothes, wf, pf_left)
	if not args.apply:
		print("Nothing installed (add --apply).")
		return
	bk = backup_dir(f"{P['npc']}_seated_backup")
	body_dir = P["nd"] / "body"
	for pose in P["poses"]:
		f = body_dir / f"{P['npc']}_{pose}.png"
		if f.exists():
			shutil.copy2(f, bk / f.name)
		P["poses"][pose]["canvas"].save(f)
	shutil.copy2(P["data"], bk / P["data"].name)
	P["data"].write_text(text)
	print(f"Installed {', '.join(P['poses'])} in {body_dir}\nData file updated: {P['data']}\nOld ones: {bk}")
	if args.clean_full:
		clean_full(P["npc"])
	else:
		print(f"Next: check them in the game, then: install_seated.py {P['npc']} --clean-full")


if __name__ == "__main__":
	main()
