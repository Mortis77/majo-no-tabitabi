"""Extract upright window panes from the project's GLB bake. Run from repository root.

Store local, millimetre-rounded centres, outward facing and aperture sizes.
Only paired triangle faces with a glass tint in an opaque paint batch qualify.
No mesh readback during play. A stale chunk hash suppresses the trim until rebaked.
"""
import json
import math
from pathlib import Path
import struct

WORLD = Path("assets/world")


def views(blob):
    size = struct.unpack_from("<I", blob, 12)[0]
    doc = json.loads(blob[20:20 + size])
    base = 28 + size

    def accessor(index):
        acc = doc["accessors"][index]
        view = doc["bufferViews"][acc["bufferView"]]
        start = base + view.get("byteOffset", 0) + acc.get("byteOffset", 0)
        code = {5126: "f", 5123: "H", 5125: "I", 5121: "B"}[acc["componentType"]]
        width = {"VEC3": 3, "VEC4": 4, "SCALAR": 1}[acc["type"]]
        item = struct.Struct(f"<{width}{code}")
        stride = view.get("byteStride", item.size)
        return lambda i: item.unpack_from(blob, start + i * stride), acc["count"]

    for node in doc["nodes"]:
        if node.get("name") not in {"wm16", "wm40"} or "mesh" not in node:
            continue
        batch = doc["meshes"][node["mesh"]]["primitives"][0]
        attrs = batch["attributes"]
        if "COLOR_0" not in attrs:
            continue
        position, _ = accessor(attrs["POSITION"])
        normal, _ = accessor(attrs["NORMAL"])
        color, _ = accessor(attrs["COLOR_0"])
        index, count = accessor(batch["indices"])
        for i in range(0, count - 5, 6):
            j = index(i)[0]
            r, g, b, _ = color(j)
            if b < 7450 or b < 1.32 * r or b < 1.06 * g:
                continue
            nx, ny, nz = normal(j)
            if abs(ny) > 0.015 or math.hypot(nx, nz) < 0.99:
                continue
            corners = {position(index(k)[0]) for k in range(i, i + 6)}
            if len(corners) != 4:
                continue
            xs, ys, zs = zip(*corners)
            dx, dy, dz = [max(col) - min(col) for col in (xs, ys, zs)]
            width = math.hypot(dx, dz)
            if not (0.78 < width < 1.82 and 0.85 < dy < 2.25):
                continue
            if len(set(ys)) != 2 or abs(dx * abs(nx) - dz * abs(nz)) > 0.012:
                continue
            yield [round(sum(col) / 4, 3) for col in (xs, ys, zs)] + [
                round(math.atan2(nx, nz), 5), round(width, 3), round(dy, 3)]


def bake():
    rows = {}
    chunks = json.loads((WORLD / "chunks.json").read_text())["chunks"]
    for row in chunks:
        path = WORLD / row["file"]
        panes = list(views(path.read_bytes()))
        if panes:
            rows[row["key"]] = {"hash": row["hash"], "panes": panes}
    out = Path("data/window_trim.json")
    out.write_text(json.dumps(rows, separators=(",", ":"), sort_keys=True) + "\n")
    print(f"{sum(len(x['panes']) for x in rows.values())} pane faces across {len(rows)} chunks")


if __name__ == "__main__":
    bake()
