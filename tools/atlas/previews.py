"""Render per-exercise thumbnails from the actual in-app mesh and its camera."""

from pathlib import Path
import json, os, struct, zlib, subprocess, tempfile
import numpy as np
from export_live_glb import decode
from verify_live import read_motion, HEADER

HERE = Path(__file__).resolve().parent
CONTENT = HERE.parents[1] / "content"
# Select a distinctive point along the outward motion for each small preview.
STAGES = {
    "rear-fly": 0.94,
    "db-front-raise": 0.92,
    "hip-thrust": 0.89,
    "chin-up": 0.81,
    "pull-up": 0.73,
    "ab-rollout": 0.86,
    "assisted-dip": 0.87,
    "dip": 0.75,
    "skullcrusher": 0.75,
    "band-bridge": 1.0,
    "box-squat": 1.0,
    "decline-push-up": 0.35,
    "crunch": 1.0,
    "back-extension": 0.47,
    "hip-abduction": 1.0,
    "hip-adduction": 0.24,
    "plank": 0,
    "push-up": 0.43,
    "squat": 1,
    "bent-over-row": 0.87,
    "lateral-raise": 0.88,
    "biceps-curl": 0.6,
    "barbell-curl": 0.4,
    "hammer-curl": 0.65,
    "incline-press": 0.8,
    "leg-extension": 0.9,
    "lat-pulldown": 0.88,
    "leg-curl": 1,
    "leg-press": 0.92,
    "flat-press": 0.35,
    "dumbbell-fly": 0.96,
    "incline-push-up": 0.32,
    "glute-bridge": 1,
    "kettlebell-deadlift": 0.28,
    "trap-bar-deadlift": 0.22,
    "calf-raise": 1,
    "cable-fly": 0.52,
    "chest-press": 0.52,
}


def still(src, folder):
    with read_motion(src) as f:
        _, _, _, _, _, _, yaw, elev, *_ = HEADER.unpack(f.read(HEADER.size))
    vertices, _, colors, faces, _ = decode(src)
    slug = src.stem.rsplit("-", 1)[0]
    if slug == "leg-press":
        yaw = 109
    angle, pitch = np.deg2rad([yaw, elev])
    view = np.array([np.sin(angle) * np.cos(pitch), np.sin(pitch), np.cos(angle) * np.cos(pitch)])
    right = np.array([np.cos(angle), 0, -np.sin(angle)])
    up = np.cross(view, right)
    R = np.array([right, up, view])
    p = vertices[round((len(vertices) - 1) * STAGES.get(slug, 0.60))]
    bounds = p @ R.T
    center = (bounds.min(0) + bounds.max(0)) * 0.5 @ R
    span = np.ptp(bounds, axis=0)[:2].max() * 1.085
    folder.mkdir(parents=True, exist_ok=True)
    with (folder / "base.bin").open("wb") as f:
        f.write(struct.pack("<II", len(p), len(faces) // 3))
        faces.astype("<u4").tofile(f)
        colors.astype("<f4").tofile(f)
    p.astype("<f4").tofile(folder / "000.bin")
    return " ".join(map(str, [float(yaw), float(elev), float(span), *map(float, center)]))


def write_png(out, rgb):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

    h, w, _ = rgb.shape
    with out.open("wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)))
        f.write(chunk(b"IDAT", zlib.compress(b"".join(b"\0" + r.tobytes() for r in rgb), 4)))
        f.write(chunk(b"IEND", b""))


def render(content, output, size=288, only_missing=False):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        exe = root / "draw"
        subprocess.run(
            [
                os.environ.get("CXX", "c++"),
                "-std=c++17",
                "-O3",
                "-pthread",
                str(HERE / "render.cpp"),
                "-o",
                str(exe),
            ],
            check=True,
        )
        for row in json.loads((content / "exercises.json").read_text()):
            slug = row["id"]
            names = [slug + "-" + s for s in ["male", "female"]]
            if only_missing and all((output / ("preview-" + name + ".png")).exists() for name in names):
                continue
            cams = [still(content / (key + ".msa"), root / "mesh" / key) for key in names]
            raw = subprocess.run(
                [str(exe), slug, str(size), str(size), "1"],
                cwd=root,
                input=("0 " + " ".join(cams) + "\n").encode(),
                stdout=subprocess.PIPE,
                check=True,
            ).stdout
            for name, img in zip(
                names, np.split(np.frombuffer(raw, dtype=np.uint8).reshape(size, 2 * size, 3), 2, axis=1)
            ):
                write_png(output / ("preview-" + name + ".png"), img)
            print("PREVIEW", slug, flush=True)


if __name__ == "__main__":
    render(CONTENT, CONTENT)
