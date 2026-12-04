#!/usr/bin/env python3
"""Generate MP3 clips with Amazon Polly. Called by the in-game dashboard.

Modeled on PlanetLingo's amazon2.py (tts_only mode): same boto3 client,
region and synthesize_speech call. AWS credentials come from the usual
boto3 sources (~/.aws/credentials or environment).

Usage:
    polly_tts.py --out-dir DIR --lang-code es-US --voice Pedro --engine generative \
                 --items "Plátano." l1.mp3 "La manzana." l2.mp3 ...

Prints one "wrote <file>" line per clip; errors go to stderr, exit code 1.
"""
import argparse
import os
import sys

import boto3


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--out-dir", required=True)
    p.add_argument("--lang-code", required=True)
    p.add_argument("--voice", required=True)
    p.add_argument("--engine", default="generative")
    p.add_argument("--items", nargs="+", required=True, help="text, filename, text, filename, ...")
    a = p.parse_args()

    if len(a.items) % 2:
        print("Expected text/filename pairs", file=sys.stderr)
        return 1

    os.makedirs(a.out_dir, exist_ok=True)
    polly = boto3.client(service_name="polly", region_name="us-east-1", use_ssl=True)
    failed = False
    for text, filename in zip(a.items[0::2], a.items[1::2]):
        try:
            r = polly.synthesize_speech(
                Text=text, Engine=a.engine, OutputFormat="mp3",
                VoiceId=a.voice, LanguageCode=a.lang_code,
            )
            with open(os.path.join(a.out_dir, filename), "wb") as f:
                f.write(r["AudioStream"].read())
            print(f"wrote {filename}")
        except Exception as e:  # keep going; report every failure
            failed = True
            print(f"FAILED {filename}: {e}", file=sys.stderr)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
