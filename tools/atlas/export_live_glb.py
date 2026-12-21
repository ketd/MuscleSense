"""Optional, editable glTF export of each native 3D lesson with morph animation."""

import argparse
import json
from pathlib import Path
import struct

import numpy as np

from motion_codec import HEADER, read_motion


def unpack_normals(encoded):
    uv = encoded.astype(np.float32) / 127
    z = 1 - abs(uv).sum(axis=-1, keepdims=True)
    folded = np.where(uv >= 0, 1, -1) * (1 - abs(uv[..., ::-1]))
    n = np.concatenate([np.where(z < 0, folded, uv), z], axis=-1)
    return n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)


def decode(path):
    with read_motion(path) as f:
        magic, n, i, k, duration, _, _, _, floor, *_ = HEADER.unpack(f.read(48))
        assert magic == b"MSA1"
        triangles = np.frombuffer(f.read(4 * i), dtype="<u4")
        colors = np.frombuffer(f.read(4 * n), dtype="u1").reshape(n, 4)[:, :3] / 255
        colors = np.where(colors <= 0.04045, colors / 12.92, ((colors + 0.055) / 1.055) ** 2.4)
        data = np.frombuffer(f.read(), dtype="<i2").reshape(k, n, 4)
        normals = unpack_normals(data.view("i1")[:, :, 6:])
        xyz = data[:, :, :3].astype(np.float32) / 16384
        xyz[:, :, 1] -= floor
    return xyz, normals, colors, triangles, duration


def export(path, out):
    xyz, normals, colors, indices, duration = decode(path)
    k, n, _ = xyz.shape
    credit = (path.parent / "CREDITS.txt").read_text()
    views = []
    accessors = []
    payload = bytearray()

    def add(data, format="VEC3", indices=False, bounds=False):
        data = np.ascontiguousarray(data, dtype="<u4" if indices else "<f4")
        entry = dict(
            bufferView=len(views), componentType=5125 if indices else 5126, count=len(data), type=format
        )
        if bounds:
            entry["min"] = data.min(0).reshape(-1).tolist()
            entry["max"] = data.max(0).reshape(-1).tolist()
        views.append(dict(buffer=0, byteOffset=len(payload), byteLength=data.nbytes))
        if indices or format == "VEC3":
            views[-1]["target"] = 34963 if indices else 34962
        payload.extend(data.tobytes())
        accessors.append(entry)
        return len(accessors) - 1

    primitive = dict(
        attributes=dict(POSITION=add(xyz[0], bounds=True), NORMAL=add(normals[0]), COLOR_0=add(colors)),
        indices=add(indices, "SCALAR", indices=True),
        material=0,
        mode=4,
        targets=[
            dict(POSITION=add(xyz[i] - xyz[0], bounds=True), NORMAL=add(normals[i] - normals[0]))
            for i in range(1, k)
        ],
    )
    # The native cosine clock is sampled at 60 Hz and at every exact key crossing.
    # Explicitly include peak and endpoints to preserve the hold and perfect looping.
    keys = np.arccos(1 - 2 * np.linspace(0.0, 1.0, k)) / (2 * np.pi)
    regular = np.linspace(0, 1, int(round(duration * 60)) + 1)
    times = np.unique(np.r_[keys, 1 - keys, regular].round(6))
    f = np.clip((k - 1) * (0.5 - 0.5 * np.cos(times * 2 * np.pi)), 0, k - 1)
    weights = np.maximum(1 - np.abs(f[:, None] - np.arange(1, k)), 0)
    animation = dict(
        name=path.stem,
        channels=[dict(sampler=0, target=dict(node=0, path="weights"))],
        samplers=[
            dict(
                input=add(times * duration, "SCALAR", bounds=True),
                output=add(weights.ravel(), "SCALAR"),
                interpolation="LINEAR",
            )
        ],
    )
    data = dict(
        asset=dict(version="2.0", generator="MuscleSense", copyright=credit),
        scene=0,
        scenes=[dict(nodes=[0])],
        nodes=[dict(mesh=0, name=path.stem)],
        meshes=[
            dict(
                name=path.stem,
                primitives=[primitive],
                weights=[0.0] * (k - 1),
                extras=dict(targetNames=[f"Pose_{i:02d}" for i in range(1, k)]),
            )
        ],
        materials=[
            dict(
                name="MuscleSense",
                pbrMetallicRoughness=dict(metallicFactor=0.0, roughnessFactor=0.54),
                doubleSided=True,
            )
        ],
        animations=[animation],
        buffers=[dict(byteLength=len(payload))],
        bufferViews=views,
        accessors=accessors,
    )
    doc = json.dumps(data, separators=(",", ":"), ensure_ascii=False).encode()
    doc += b" " * (-len(doc) % 4)
    with out.open("wb") as fp:
        fp.write(struct.pack("<4s4I", b"glTF", 2, 28 + len(doc) + len(payload), len(doc), 0x4E4F534A))
        fp.write(doc)
        fp.write(struct.pack("<II", len(payload), 0x004E4942))
        fp.write(payload)
    print(out.name, n, "vertices", k - 1, "morph targets", flush=True)


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("--output", type=Path, required=True)
    cli.add_argument("--content", type=Path, default=Path(__file__).resolve().parents[2] / "content")
    cli.add_argument("--exercise", default="*")
    opts = cli.parse_args()
    opts.output.mkdir(parents=True, exist_ok=True)
    for source in sorted(opts.content.glob(f"{opts.exercise}-*.msa")):
        if not source.name.startswith("gear-"):
            export(source, opts.output / (source.stem + ".glb"))
