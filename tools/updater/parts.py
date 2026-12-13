#!/usr/bin/env python3
"""Derive the desktop delta plan from the final signed-release inputs.

Only raw hashes enter the signed plan for generated engine blocks. CI's gzip
implementation can differ from the signing Mac. The browser pieces are already
published verbatim and use their encoded hash as the URL.
"""
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import re
import sys
import zipfile

BLOCK = 4 << 20


def digest(b):
    return hashlib.sha256(b).hexdigest()


def generate(directory, out=None):
    if out:
        out.mkdir(exist_ok=True)
    table = {}
    with zipfile.ZipFile(directory / "majo-web.zip") as web:
        html = web.read("index.html").decode()
        spec = json.loads(re.search(r'<script id="build" type="application/json">([^<]+)', html)[1])["pck"]
        parts = []
        check = hashlib.sha256()
        for key, n, size in spec["parts"]:
            packed = web.read("pieces/" + key + ".bin")
            if digest(packed) != key or len(packed) != n:
                raise ValueError("Invalid browser piece")
            raw = packed if n == size else gzip.decompress(packed)
            if len(raw) != size or size > BLOCK:
                raise ValueError("Invalid browser piece size")
            check.update(raw)
            parts.append(dict(hash=digest(raw), size=size, web=key, plain=n == size))
        if check.hexdigest() != spec["sha256"]:
            raise ValueError("Web PCK mismatch")
        table[spec["sha256"]] = parts
    for target, prefix in [("windows", "game/"), ("macos", "Majo.app/Contents/Helpers/")]:
        with zipfile.ZipFile(directory / ("majo-" + target + ".zip")) as z:
            for name in z.namelist():
                if not name.partition("/")[2].startswith(prefix):
                    continue
                with z.open(name) as f:
                    if name.endswith(".pck"):
                        if hashlib.file_digest(f, "sha256").hexdigest() != spec["sha256"]:
                            raise ValueError("Native game pack diverged from Web")
                        continue
                    check = hashlib.sha256()
                    chunks = []
                    while raw := f.read(BLOCK):
                        key = digest(raw)
                        chunks.append(dict(hash=key, size=len(raw)))
                        check.update(raw)
                        if out:
                            (out / (key + ".bin")).write_bytes(gzip.compress(raw, 5, mtime=0))
                    table[check.hexdigest()] = chunks
    return json.dumps(table, sort_keys=True, separators=(",", ":")).encode()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("directory", type=Path)
    parser.add_argument("--site", type=Path)
    args = parser.parse_args()
    folder = args.site / "updates" if args.site else None
    data = generate(args.directory, folder)
    if folder:
        signed = json.loads((Path(__file__).resolve().parents[2] / "site/release.json").read_text())
        if digest(data) != signed["route"] or len(data) > (1 << 20):
            sys.exit("Desktop plan is not the signed plan")
        (folder / (signed["route"] + ".json")).write_bytes(data)
        size = sum(f.stat().st_size for f in args.site.rglob("*") if f.is_file())
        if size > 970_000_000:
            sys.exit(f"Site too large for Pages: {size}")
        print(f"Verified online update plan, staged {size} bytes")
    else:
        print(digest(data))
