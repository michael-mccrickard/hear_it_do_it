#!/usr/bin/env python3
"""Generate the game's voice clips with ElevenLabs, as the same files Polly makes:
audio/<lang>/<speaker>/<id>.mp3.

The script is tools/voice_script.txt, one clip per line, written by the dashboard
(TAB) from every episode's speaker_lines() and the Phrases text:

	[es/jorge/e2_c1] Dame una manzana verde.

Voices are in tools/elevenlabs_voices.json (speaker -> ElevenLabs voice id, one per
language or one for both). A speaker with no voice there (or a FILL placeholder) is
skipped, so the dashboard keeps using Polly for it (e.g. "you").

What gets generated:
	default            clips with no recording yet, and clips this script made earlier
	                   whose text, voice, model or settings have changed since
	--replace-polly    also every existing clip this script didn't make (the Polly
	                   ones); each old file is copied to ~/hear_it_bin/polly_audio first
	--force            regenerate everything selected (with --only / --speaker / --lang)

Optional tools/elevenlabs_performance.json overrides the text sent for a clip, e.g.
CAPS for emphasis or audio tags on a v3 model:
	{"es/jorge/e1_j9": "¡Uy, no! Hoy es el cumpleaños de Rosa... ¡y no tengo regalo!"}
An entry can also be an object, to switch just that clip to another model or
settings (e.g. eleven_v3 so its [audio tags] are performed, not read):
	{"es/baker/e4_j3": {"text": "[dreamy] Buenos amigos...", "model_id": "eleven_v3",
	                    "voice_settings": {"stability": 0.0}}}
An object entry can also give "previous_text" / "next_text": context the model hears
but doesn't voice (language, tone, where the line sits in a scene), e.g.
	{"es/jorge/e4_n16": {"text": "Dieciséis.", "previous_text": "Diez. Quince."}}

Usage:
	elevenlabs_tts.py --list-voices
	elevenlabs_tts.py --voice-test                     # one sample per speaker/language
	elevenlabs_tts.py --dry-run                        # plan + character count, no API calls
	elevenlabs_tts.py                                  # missing + changed clips
	elevenlabs_tts.py --replace-polly --dry-run        # what switching to ElevenLabs would take
	elevenlabs_tts.py --replace-polly --speaker jorge --lang es
	elevenlabs_tts.py --only e2_c1,e4_a1 --force       # retake those ids (every speaker/lang that has them)

API key: ELEVENLABS_API_KEY (the dashboard runs this through zsh with ~/.zshrc loaded,
so it sees the same key as Terminal), or the first line of ~/.elevenlabs_api_key.
Standard library only. Prints "wrote <file>" per clip; exit code 1 if any failed.
"""
import argparse, hashlib, json, os, re, shutil, sys, threading, time
import urllib.error, urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

API = "https://api.elevenlabs.io/v1"
TOOLS = Path(__file__).resolve().parent
PROJECT = TOOLS.parent
LINE_RE = re.compile(r"^\[(\w+)/(\w+)/([\w\-]+)\]\s+(.+)$")
EXTS = ("mp3", "ogg", "wav")
KEY_FILE = Path.home() / ".elevenlabs_api_key"
BACKUP_DIR = Path.home() / "hear_it_bin" / "polly_audio"
VOICETEST_DIR = Path.home() / "hear_it_bin" / "elevenlabs_voicetest"

_lock = threading.Lock()
_no_lang_code = set()		# models that refused language_code this run


# ---------- inputs ----------

def parse_script(path):
	clips = []
	for raw in Path(path).read_text(encoding="utf-8").splitlines():
		m = LINE_RE.match(raw.strip())
		if m:
			lang, speaker, cid, text = m.groups()
			clips.append({"lang": lang, "speaker": speaker, "id": cid, "text": text.strip(),
				"key": f"{lang}/{speaker}/{cid}"})
	return clips


def load_json(path, default):
	return json.loads(Path(path).read_text(encoding="utf-8")) if Path(path).exists() else default


def resolve_voice(cfg, speaker, lang):
	"""cfg[speaker] is {"voice_id": ...} for both languages, or {"es": {...}, "en": {...}}."""
	d = cfg.get("_defaults", {})
	entry = cfg.get(speaker) or {}
	per = entry.get(lang) if isinstance(entry.get(lang), dict) else entry
	vid = (per or {}).get("voice_id", "")
	if not vid or vid.upper().startswith("FILL"):
		return None
	return {
		"voice_id": vid,
		"voice_name": per.get("voice_name") or vid,
		"model_id": per.get("model_id", entry.get("model_id", d.get("model_id", "eleven_multilingual_v2"))),
		"settings": {**d.get("voice_settings", {}), **entry.get("voice_settings", {}), **per.get("voice_settings", {})},
		"language_code": lang if d.get("send_language_code", True) else None,
		"format": d.get("output_format", "mp3_44100_128"),
		"seed": d.get("seed"),
	}


def credit_rate(model_id):
	"""Credits per character: Flash / Turbo are half price, the rest one per character."""
	return 0.5 if ("flash" in model_id or "turbo" in model_id) else 1.0


def performance(perf, c, v):
	"""The text and voice to send for clip c: the script's, or its performance entry
	(a string = text only; an object = text and/or model_id / voice_settings)."""
	e = perf.get(c["key"])
	if isinstance(e, str):
		return e, v
	if isinstance(e, dict):
		v = {**v, "model_id": e.get("model_id", v["model_id"]),
			"settings": {**v["settings"], **e.get("voice_settings", {})}}
		for k in ("previous_text", "next_text"):
			if e.get(k):
				v[k] = e[k]
		return e.get("text", c["text"]), v
	return c["text"], v


def content_hash(text, v):
	parts = [text, v["voice_id"], v["model_id"], v["settings"], v["format"], v["language_code"], v["seed"]]
	ctx = [v.get("previous_text"), v.get("next_text")]
	if any(ctx):			# only when given, so clips without context keep their hashes
		parts.append(ctx)
	return hashlib.sha1(json.dumps(parts, sort_keys=True, ensure_ascii=False).encode()).hexdigest()[:12]


def existing_file(audio_dir, c):
	for ext in EXTS:
		p = audio_dir / c["lang"] / c["speaker"] / f'{c["id"]}.{ext}'
		if p.exists():
			return p
	return None


# ---------- API ----------

def api_key():
	k = os.environ.get("ELEVENLABS_API_KEY", "").strip()
	if not k and KEY_FILE.exists():
		k = KEY_FILE.read_text().strip().splitlines()[0].strip()
	if not k:
		sys.exit(f"No ElevenLabs key: set ELEVENLABS_API_KEY or put it in {KEY_FILE}")
	return k


def request(method, url, body=None, accept="application/json"):
	data = json.dumps(body).encode() if body is not None else None
	for attempt in range(6):
		req = urllib.request.Request(url, data=data, method=method, headers={
			"xi-api-key": api_key(), "Content-Type": "application/json", "Accept": accept})
		try:
			with urllib.request.urlopen(req, timeout=120) as r:
				return r.read(), r.headers.get("request-id")
		except urllib.error.HTTPError as e:
			msg = e.read().decode("utf-8", "replace")[:400]
			if e.code == 429 or e.code >= 500:
				time.sleep(2 ** attempt * 1.5)
				continue
			raise RuntimeError(f"EL API {e.code}: {msg}")
		except urllib.error.URLError as e:
			if attempt == 5:
				raise RuntimeError(f"network: {e.reason}")
			time.sleep(2 ** attempt)
	raise RuntimeError("EL API kept rate-limiting / failing; try again later")


def tts(text, v):
	body = {"text": text, "model_id": v["model_id"], "voice_settings": v["settings"]}
	if v["seed"] is not None:
		body["seed"] = v["seed"]
	for k in ("previous_text", "next_text"):
		if v.get(k):
			body[k] = v[k]
	if v["language_code"] and v["model_id"] not in _no_lang_code:
		body["language_code"] = v["language_code"]
	url = f'{API}/text-to-speech/{v["voice_id"]}?output_format={v["format"]}'
	try:
		return request("POST", url, body, "audio/mpeg")
	except RuntimeError as e:
		# Some models (e.g. multilingual v2) don't take language_code: drop it and retry.
		if "language_code" in body and str(e).startswith(("EL API 400", "EL API 422")):
			_no_lang_code.add(v["model_id"])
			print(f'note: {v["model_id"]} doesn\'t take language_code; sending without it', flush=True)
			del body["language_code"]
			return request("POST", url, body, "audio/mpeg")
		raise


def list_voices():
	raw, _ = request("GET", f"{API}/voices")
	for v in sorted(json.loads(raw)["voices"], key=lambda v: v["name"].lower()):
		print(f'{v["name"]:<32} {v["voice_id"]}   ({v.get("category", "")})')


# ---------- main ----------

def main():
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("script", nargs="?", default=str(TOOLS / "voice_script.txt"))
	ap.add_argument("--voices", default=str(TOOLS / "elevenlabs_voices.json"))
	ap.add_argument("--performance", default=str(TOOLS / "elevenlabs_performance.json"))
	ap.add_argument("--manifest", default=str(TOOLS / "elevenlabs_manifest.json"))
	ap.add_argument("--audio-dir", default=str(PROJECT / "audio"))
	ap.add_argument("--lang", help="comma-separated: es, en or es,en")
	ap.add_argument("--speaker", help="comma-separated speaker folders (jorge,rosa,...)")
	ap.add_argument("--only", help="comma-separated clip ids")
	ap.add_argument("--replace-polly", action="store_true", help="also replace clips this script didn't make")
	ap.add_argument("--no-backup", action="store_true", help="with --replace-polly: don't copy old files to ~/hear_it_bin")
	ap.add_argument("--force", action="store_true", help="regenerate every selected clip")
	ap.add_argument("--dry-run", action="store_true")
	ap.add_argument("--jobs", type=int, default=3, help="parallel requests (default 3; your plan's concurrency limit caps it)")
	ap.add_argument("--voice-test", action="store_true", help="one sample per speaker/language into ~/hear_it_bin/elevenlabs_voicetest")
	ap.add_argument("--list-voices", action="store_true")
	a = ap.parse_args()

	if a.list_voices:
		return list_voices()

	if not Path(a.script).exists():
		sys.exit(f"No script at {a.script}: open the game's dashboard (TAB) once to write it.")
	cfg = load_json(a.voices, None)
	if cfg is None:
		sys.exit(f"No voices file at {a.voices}")
	perf = load_json(a.performance, {})
	manifest = load_json(a.manifest, {})
	audio_dir = Path(a.audio_dir)

	clips = parse_script(a.script)
	speakers = set(a.speaker.split(",")) if a.speaker else None
	only = set(re.split(r"[,\s]+", a.only.strip())) if a.only else None
	langs = set(a.lang.split(",")) if a.lang else None
	clips = [c for c in clips if (langs is None or c["lang"] in langs)
		and (speakers is None or c["speaker"] in speakers) and (only is None or c["id"] in only)]

	no_voice = sorted({f'{c["lang"]}/{c["speaker"]}' for c in clips if not resolve_voice(cfg, c["speaker"], c["lang"])})
	if no_voice:
		print("No ElevenLabs voice (left to Polly): " + ", ".join(no_voice))

	if a.voice_test:
		VOICETEST_DIR.mkdir(parents=True, exist_ok=True)
		picked = {}
		for c in clips:			# a line of 25+ characters if there is one, for a fair listen
			k = (c["lang"], c["speaker"])
			if k not in picked or len(picked[k]["text"]) < 25 <= len(c["text"]):
				picked[k] = c
		for (lang, spk), c in sorted(picked.items()):
			v = resolve_voice(cfg, spk, lang)
			if not v:
				continue
			text, v = performance(perf, c, v)
			try:
				audio, _ = tts(text, v)
				f = VOICETEST_DIR / f'{lang}_{spk}__{re.sub(r"[^A-Za-z0-9]+", "", v["voice_name"])}.mp3'
				f.write_bytes(audio)
				print(f"ok    {lang}/{spk:<12} {text}  -> {f}")
			except Exception as e:
				print(f"FAIL  {lang}/{spk:<12} {e}")
		return

	todo, counts = [], {"missing": 0, "changed": 0, "polly": 0, "forced": 0, "up to date": 0, "polly kept": 0}
	for c in clips:
		v = resolve_voice(cfg, c["speaker"], c["lang"])
		if not v:
			continue
		c["send"], c["v"] = performance(perf, c, v)
		v = c["v"]
		c["hash"] = content_hash(c["send"], v)
		f = existing_file(audio_dir, c)
		made = manifest.get(c["key"])
		if made and f is not None and made.get("bytes") and f.stat().st_size != made["bytes"]:
			made = None		# overwritten since (e.g. a Polly take): not ours any more
		if f is None:
			why = "missing"
		elif a.force:
			why = "forced"
		elif made and made.get("hash") == c["hash"]:
			why = "up to date"
		elif made:
			why = "changed"
		elif a.replace_polly:
			why = "polly"
		else:
			why = "polly kept"
		counts[why] += 1
		if why not in ("up to date", "polly kept"):
			c["why"], c["old"] = why, f
			todo.append(c)

	chars = sum(len(c["send"]) for c in todo)
	credits = sum(len(c["send"]) * credit_rate(c["v"]["model_id"]) for c in todo)
	summary = ", ".join(f"{k}: {n}" for k, n in counts.items() if n)
	print(f"{len(todo)} to generate, {chars} characters, about {round(credits):,} credits | {summary or 'nothing selected'}")
	if a.dry_run and todo:
		per = {}
		for c in todo:
			k = f'{c["lang"]}/{c["speaker"]}'
			n, ch, cr = per.get(k, (0, 0, 0))
			per[k] = (n + 1, ch + len(c["send"]), cr + len(c["send"]) * credit_rate(c["v"]["model_id"]))
		for k, (n, ch, cr) in sorted(per.items()):
			print(f"  {k:<18} {n:>4} clips {ch:>7} chars  ~{round(cr):>7,} credits")
		print("  (credits: 1 per character on Multilingual v2 / v3, 0.5 on Flash / Turbo; voice tests and retakes are extra)")
	if counts["polly kept"] and not a.replace_polly:
		print(f'({counts["polly kept"]} existing clips weren\'t made with ElevenLabs; --replace-polly replaces them)')
	if a.dry_run:
		print()
		for c in todo[:40]:
			print(f'  {c["why"]:<8} {c["key"]:<28} {c["v"]["voice_name"]:<14} {c["send"]}')
		if len(todo) > 40:
			print(f"  ... +{len(todo) - 40} more")
		return
	if not todo:
		return
	api_key()

	def save():
		Path(a.manifest).write_text(json.dumps(manifest, indent=1, ensure_ascii=False, sort_keys=True), encoding="utf-8")

	failed = []

	def work(c):
		try:
			audio, rid = tts(c["send"], c["v"])
		except Exception as e:
			with _lock:
				failed.append(c["key"])
				print(f'FAILED {c["key"]}: {e}', file=sys.stderr, flush=True)
			return
		folder = audio_dir / c["lang"] / c["speaker"]
		folder.mkdir(parents=True, exist_ok=True)
		dst = folder / f'{c["id"]}.mp3'
		old = c["old"]
		if old is not None and c["why"] == "polly" and not a.no_backup:
			b = BACKUP_DIR / c["lang"] / c["speaker"] / old.name
			b.parent.mkdir(parents=True, exist_ok=True)
			if not b.exists():
				shutil.copy2(old, b)
		tmp = dst.with_suffix(".mp3.part")
		tmp.write_bytes(audio)
		os.replace(tmp, dst)
		if old is not None and old != dst:
			print(f"note: {old.name} is still there and the game plays {dst.name} first", flush=True)
		with _lock:
			manifest[c["key"]] = {"hash": c["hash"], "text": c["send"], "voice_id": c["v"]["voice_id"],
				"voice_name": c["v"]["voice_name"], "model_id": c["v"]["model_id"],
				"request_id": rid, "bytes": len(audio), "created": time.strftime("%Y-%m-%dT%H:%M:%S")}
			save()
			print(f'wrote {c["lang"]}/{c["speaker"]}/{dst.name}', flush=True)

	with ThreadPoolExecutor(max_workers=max(1, a.jobs)) as pool:
		list(pool.map(work, todo))
	print(f"done: {len(todo) - len(failed)} written, {len(failed)} failed")
	return 1 if failed else 0


if __name__ == "__main__":
	sys.exit(main() or 0)
