"""Prepare native, single-pose, orbitable device models and their offline directory."""

import json
from pathlib import Path
import numpy as np
from PIL import Image
from motion_codec import compress, decompress, HEADER
from gear import load

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "artwork/equipment"
CONTENT = ROOT / "content"


def encode(slug, meta):
    item = load(slug)
    pos = []
    norm = []
    colors = []
    tri = []
    n = 0
    for surf, (p, normal) in zip(item.surfaces, item.pose(item.bind, 0), strict=True):
        pos.append(p)
        norm.append(normal)
        colors.append(surf.color)
        tri.append(surf.faces + n)
        n += len(p)
    p = np.vstack(pos)
    f = np.vstack(tri).astype("<u4")
    mid = (p.min(0) + p.max(0)) * 0.5
    p -= mid
    span = 2.08 * np.linalg.norm(p, axis=1).max()
    assert np.max(abs(p)) < 1.999
    c = np.vstack(colors)
    c[:, :3] = np.where(c[:, :3] < 0.0031308, 12.92 * c[:, :3], 1.055 * c[:, :3] ** (1 / 2.4) - 0.055)
    c = np.rint(c * 255).clip(0, 255).astype("u1")
    v = np.vstack(norm)
    v /= np.maximum(abs(v).sum(1, keepdims=True), 1e-8)
    xy = v[:, :2].copy()
    fold = v[:, 2] < 0
    xy[fold] = (1 - abs(xy[fold, ::-1])) * np.where(xy[fold] < 0, -1, 1)
    records = np.zeros(n, dtype=[("pos", "<i2", 3), ("oct", "i1", 2)])
    records["pos"] = np.rint(p * 16384)
    records["oct"] = np.rint(xy * 127)
    ground = p[p[:, 1] < -mid[1] + 0.06]
    radius = max(0.08, np.ptp(ground, axis=0)[[0, 2]].max() * 0.54)
    # Product photography is authored in Blender Z-up. Device space is Y-up.
    head = HEADER.pack(
        b"MSA1", n, f.size, 1, 1.0, span, meta["angle"], meta["elevation"], -mid[1], 0.0, 0.0, radius
    )
    raw = head + f.tobytes() + c.tobytes() + records.tobytes()
    stream = compress(raw)
    assert decompress(stream) == raw
    (CONTENT / ("gear-" + slug + ".msa")).write_bytes(stream)
    source = ART / "renders" / (slug + ".png")
    if not source.exists() and (CONTENT / ("gear-" + slug + ".png")).is_file():
        # Clean checkouts already include the app-sized preview.
        return
    with Image.open(source) as preview:
        preview.thumbnail((400, 400), Image.Resampling.LANCZOS)
        preview.save(CONTENT / ("gear-" + slug + ".png"))


def build():
    book = json.loads((ROOT / "tools/equipment/guide.json").read_text())
    by_id = {r["id"]: r for r in book}
    assert len(book) == len(by_id)
    exercises = json.loads((CONTENT / "exercises.json").read_text())
    cards = []
    for group, *ids in json.loads((ROOT / "tools/equipment/groups.json").read_text()):
        for slug in ids:
            info = json.loads((ART / "info" / (slug + ".json")).read_text())
            row = by_id[slug].copy()
            row.update(
                category=group,
                sizeMm=[round(d * 1000) for d in info["sizeXYZ"]],
                exercises=[m["id"] for m in exercises if slug in m["equipmentIds"]],
            )
            row.setdefault("source", info["refs"][0][1])
            assert row["source"].startswith("https://")
            cards.append(row)
            encode(slug, info)
    assert len(cards) == len(book)
    assert all(k in by_id for m in exercises for k in m["equipmentIds"])
    (CONTENT / "equipment.json").write_text(json.dumps(cards, ensure_ascii=False, indent=2) + "\n")
    print(len(cards), "equipment models,", sum(bool(c["exercises"]) for c in cards), "linked to lessons")


if __name__ == "__main__":
    build()
