"""Content tests for the MSA1 files that ship with both native apps."""

import json
import argparse
from pathlib import Path

import numpy as np

from motion_codec import HEADER, read_motion


def check(path, uses_secondary, static=False):
    with read_motion(path) as f:
        magic, n, i, k, duration, span, yaw, tilt, floor, x, z, r = HEADER.unpack(f.read(HEADER.size))
        assert magic == b"MSA1" and (k == 1 if static else k in range(2, 33))
        assert 0 < n <= 250000 and 0 < i <= 1500000 and not i % 3
        assert np.isfinite([duration, span, yaw, tilt, floor, x, z, r]).all()
        assert 1 <= duration < 10 and (0.10 if static else 0.5) < span < 5 and -80 <= tilt <= 80 and r > 0
        assert f.getbuffer().nbytes == HEADER.size + i * 4 + n * (4 + 8 * k)
        indices = np.frombuffer(f.read(i * 4), dtype="<u4").reshape(-1, 3)
        assert indices.max() < n
        colors = np.frombuffer(f.read(4 * n), dtype="u1").reshape(n, 4)
        # Orange and gold vertex palettes, independently of camera-facing occlusion.
        if not static:
            assert np.any((colors[:, 0] == 255) & (colors[:, 1] == 80) & (colors[:, 2] == 34))
        if uses_secondary:
            assert np.any((colors[:, 0] == 254) & (colors[:, 1] == 168) & (colors[:, 2] == 63))
        frames = np.frombuffer(f.read(), dtype="<i2").reshape(k, n, 4)
        normals = frames.view("i1")[:, :, 6:]
        assert normals.min() >= -127
        xyz = frames[:, :, :3].astype(np.float32) / 16384
        assert np.linalg.norm(xyz, axis=2).max() < span * 0.5
        assert np.abs(xyz[:, :, 1].min(axis=1) - floor).max() < 0.004
        if static:
            return
        delta = np.linalg.norm(np.diff(xyz, axis=0), axis=2)
        assert delta.max(axis=1).min() > 0.0009
        # Capture accidental IK flips near apparatus end stops.
        assert delta.max() < 0.23
        return np.round(delta.max(), 4), k, duration


def main(folder):
    moves = json.loads((folder / "exercises.json").read_text())
    ids = [m["id"] for m in moves]
    assert len(ids) == len(set(ids))
    expected = {f"{i}-{sex}.msa" for i in ids for sex in ("male", "female")}
    cards = json.loads((folder / "equipment.json").read_text())
    devices = {c["id"]: c for c in cards}
    assert len(devices) == len(cards)
    for m in moves:
        assert all(e in devices for e in m["equipmentIds"])
    for c in cards:
        slug = c["id"]
        assert c["exercises"] == [m["id"] for m in moves if slug in m["equipmentIds"]]
        assert c["setup"] and c["muscles"] and c["tip"] and c["source"].startswith("https://")
        check(folder / f"gear-{slug}.msa", False, True)
        assert (folder / f"gear-{slug}.png").is_file()
    expected.update(f"gear-{slug}.msa" for slug in devices)
    actual = {p.name for p in folder.glob("*.msa")}
    assert expected == actual, expected ^ actual
    assert not list(folder.glob("*.mp4"))
    mus = {e["id"] for e in json.loads((folder / "muscles.json").read_text())}
    for m in moves:
        assert m["primaryIds"] and not (set(m["primaryIds"] + m["secondaryIds"]) - mus)
        assert all((folder / f"preview-{m['id']}-{sex}.png").is_file() for sex in ("male", "female"))
        assert len(m["steps"]) == 3 and m["source"].startswith("https://")
        result = [check(folder / f"{m['id']}-{sex}.msa", m["secondaryIds"]) for sex in ("male", "female")]
        assert result[0][1:] == result[1][1:]
        print(m["id"], *result)
    print(len(moves), "tutorials,", len(actual) - len(cards), "animated scenes,", len(cards), "devices")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--content", type=Path, default=Path(__file__).resolve().parents[2] / "content")
    main(parser.parse_args().content)
