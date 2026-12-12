"""Check the shipped compressed files, including full-gain stem sums. No instrument library required."""

from pathlib import Path
import numpy as np
import pyloudnorm as pyln
import soundfile as sf
from scipy import signal

from airs import book, chimes

SR = 48000
METER = pyln.Meter(SR)
OUT = Path("assets/score")


def check(name, pcm, target, loop):
    assert np.isfinite(pcm).all() and pcm.ndim == 2 and pcm.shape[1] == 2, name
    loudness = METER.integrated_loudness(pcm)
    peak = 0
    for frame in range(0, len(pcm), SR * 6):
        window = pcm[max(0, frame - 64) : frame + SR * 6 + 64]
        peak = max(peak, abs(signal.resample_poly(window, 4, 1, axis=0)).max())
    join = 0.0
    if loop:
        start = round(loop * SR)
        # Ratio of the boundary step to the strongest slope in the adjacent 200 ms.
        neighborhood = np.concatenate((pcm[-9600:], pcm[start : start + 9600]))
        jumps = abs(np.diff(neighborhood, axis=0)).max(axis=1)
        join = jumps[9599] / max(0.003, jumps[:9599].max(), jumps[9600:].max())
    print(
        "%-24s %7.3fs   %5.2f LUFS  %5.2f dBTP   join %.3f" % (name, len(pcm) / SR, loudness, 20 * np.log10(peak), join),
        flush=True,
    )
    return abs(loudness - target) < 1.3 and peak < 0.932 and join < 1.45


def validate():
    expected = set()
    errors = []
    for s in book() + chimes():
        once = s.once or s.id == "eclipse"
        loop = 0 if once else s.loop
        name = ("sfx_" if s.once else "bgm_") + s.id

        def load(stem):
            path = OUT / (stem + ".mp3")
            expected.add(path)
            data, sr = sf.read(path, dtype="float32", always_2d=True)
            assert sr == SR and len(data) == round(s.seconds * SR) + round(loop * SR), stem
            config = Path(str(path) + ".import").read_text().splitlines()
            assert ("loop=false" if once else "loop=true") in config
            assert f"loop_offset={float(loop)}" in config
            return data

        body = load(name)
        if not check(name, body, s.lufs, loop):
            errors.append(name)
        if s.overlay:
            stem = "bgm_" + s.overlay
            layer = load(stem)
            if not check(stem, layer, s.lufs - s.delta, loop):
                errors.append(stem)
            target = s.lufs + 10 * np.log10(1 + 10 ** (-s.delta / 10))
            if not check(name + " both", body + layer, target, loop):
                errors.append(name + " both")
    assert set(OUT.glob("*.mp3")) == expected
    assert not errors, errors
    print("Verified", len(expected), "files")


if __name__ == "__main__":
    validate()
