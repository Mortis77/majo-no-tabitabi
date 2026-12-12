"""Select individual CC0 instrument notes at pinned revisions. Verify Git blob IDs before reading WAVs."""

from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
from urllib.parse import quote
import hashlib
import json
import os
import re
import subprocess

TEMP = Path(os.environ.get("SCORE_WORK", ".tmp/score"))
BANK = TEMP / "bank"
LIBRARIES = [
    ("vsco", "VSCO-2-CE", "440300901dfe9275fd84e0b7763af1f8443ae62e"),
    ("vcsl", "VCSL", "c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e"),
]
# Most instruments label concert middle C as C3. Piano and harp use C4.
NOTES = (
    ("piano", r"JHPiano_Sus_Close_((?:C|E|G#)[1-5])_vl2_rr1"),
    ("key", r"JHPiano_Sus_Close_((?:C|E|G#)[1-5])_vl3_rr1"),
    ("harp", r"KSHarp_([A-G][1-5])_"),
    ("vln", r"VlnEns_susVib_(\w#?\d)_v1\."),
    ("vc", r"Cello Section/susvib/susvib_(\w\d)_v1_1"),
    ("pizz", r"VlnEns_Pizz_(\w#?\d)_v1_rr1"),
    ("bass", r"Cello Section/pizzT/pizzT_(\w\d)_v2_RR1"),
    ("bow", r"VlnEns_Spic_(\w#?\d)_v2_rr[12]"),
    ("low", r"Cello Section/spic/spic_(\w\d)_v2_RR[12]"),
    ("flute", r"LDFlute_susvib_(\w[3-5])_v1_1"),
    ("reed", r"DCClar_susLong_(\w#?[2-5])_v1_rr1"),
    ("oboe", r"Oboe_Vib_(\w#?[2-5])_v1_"),
    ("horn", r"MOHorn_sus_(\w#?\d)_v2_"),
    ("bell", r"glock_medium_(\w[4-6])\.wav"),
    ("vibe", r"Vibes_soft_(\w#?\d)_v1_"),
    ("whistle", r"AltRecorder_Sus_(\w#?\d)_rr1"),
    ("drum", r"BDrumNewhit_v5_rr[12]_"),
    ("snare", r"snare1_p_[12]\.wav"),
    ("skin", r"Conga-HitN_v2_rr[12]_"),
    ("leaf", r"Mid_ShakerLowFaster_(?:Down|Up)_rr1"),
    ("tamb", r"Tamb1_Hit_v1_rr[12]"),
    ("wash", r"susCymb1-hit_pp_rr1"),
    ("swell", r"susCymb1-cresc-Short_v1"),
)


def sources():
    for name, repo, rev in LIBRARIES:
        tree = TEMP / (name + ".json")
        if not tree.exists():
            url = f"https://api.github.com/repos/sgossner/{repo}/git/trees/{rev}?recursive=1"
            tree.write_bytes(subprocess.check_output(["curl", "-fsSL", "--retry", "3", url]))
        data = json.loads(tree.read_text())
        assert data["sha"] == rev
        for item in data["tree"]:
            p = item["path"]
            if not p.endswith(".wav"):
                continue
            for part, regex in NOTES:
                hit = re.search(regex, p)
                if not hit:
                    continue
                if part == "harp" and name != "vsco":
                    continue
                note = hit[1] if hit.groups() else "C3"
                file = BANK / f"{part}-{note}-{item['sha'][:10]}.wav"
                url = f"https://raw.githubusercontent.com/sgossner/{repo}/{rev}/{quote(p)}"
                yield file, url, item
                break


def get(args):
    path, url, it = args

    def ok(b):
        return hashlib.sha1(b"blob %d\0" % len(b) + b).hexdigest() == it["sha"]

    if path.exists() and ok(path.read_bytes()):
        return True
    wav = subprocess.run(["curl", "-fsSL", "--retry", "2", "--max-time", "60", url], stdout=subprocess.PIPE).stdout
    if not ok(wav):
        print("failed:", path.name, url, flush=True)
        return False
    path.write_bytes(wav)
    return True


if __name__ == "__main__":
    BANK.mkdir(exist_ok=True, parents=True)
    queue = list(sources())
    print("Samples", len(queue), round(sum(q[-1]["size"] for q in queue) / 1e6, 1), "MB", flush=True)
    with ThreadPoolExecutor(6) as pool:
        assert all(list(pool.map(get, queue)))
