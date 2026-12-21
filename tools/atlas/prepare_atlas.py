"""Build both offline atlases. All vertex offsets are in metres, with Y up and +Z forward."""

import hashlib
import json
import struct
from pathlib import Path

import numpy as np
from cover import shell
from fitdata import Body
from head import make_head
from scipy.sparse import csr_matrix

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "artwork" / "fitmit"
OUTPUT = ROOT / "content"
SUPPORT = {"skeleton": 240, "connective_tissue": 241, "head_hands_feet": 242}


def regions(body):
    names = json.loads((OUTPUT / "muscles.json").read_text())
    identifiers = {m["key"]: m["id"] for m in names} | SUPPORT
    return np.array([identifiers[key] for key in body.key], dtype=np.uint8)


def build(sex):
    manifest = "full-body-map.json" if sex == "male" else "female-muscle-map.json"
    digest = hashlib.sha256((SOURCE / f"full-body-{sex}-mobile.glb").read_bytes()).hexdigest()
    if digest not in (SOURCE / manifest).read_text():
        raise ValueError("Unexpected model revision")
    b = Body(sex)
    head, head_faces, cutoff = make_head(b)
    scale = b.v[:, 1].max() / 1.70769823
    height = b.v[:, 1] / scale
    x = b.v[:, 0]

    vertices = [b.v, head]
    remove = b.v[b.f, 1].mean(1) >= cutoff
    surfaces = [head_faces + len(b.v)]
    # Close the open hand & foot meshes, leaving the detailed muscle boundaries intact.
    for hand in (True, False):
        if hand:
            area = (abs(x) > 0.193) & (height > 0.64) & (height < 0.909)
            remove |= (area & (height < 0.88))[b.f].all(1)
        else:
            area = height < 0.129
            remove |= (height[b.f] < 0.112).all(1)
        for sign in (-1, 1):
            indices = np.flatnonzero(area & (x * sign > 0))
            remap = np.full(len(b.v), -1, dtype=np.int32)
            remap[indices] = np.arange(len(indices))
            local = remap[b.f]
            local = local[(local >= 0).all(1)]
            resolution = (0.0029, 0.0066, 0.0038) if hand else (0.0038, 0.0105, 0.0069)
            v, f = shell(b.v[indices], local, *resolution)
            if not hand:
                v[:, 1] = 0.5 * (v[:, 1] + np.sqrt(v[:, 1] ** 2 + 1.1e-5))
            surfaces.append(f + sum(map(len, vertices)))
            vertices.append(v)
    ids = np.concatenate([regions(b), np.full(sum(map(len, vertices[1:])), 242, dtype=np.uint8)])
    used, triangles = np.unique(np.vstack([b.f[~remove], *surfaces]), return_inverse=True)
    triangles = triangles.reshape(-1, 3).astype("<u4")
    v = np.vstack(vertices)[used]
    ids = ids[used]
    assert np.all(ids[triangles] == ids[triangles[:, 0], None])
    assert set(range(1, 110)) <= set(ids)
    # Area-weighted normals smoothed at adjacent vertices within each individual muscle.
    a, b, c = v[triangles].transpose(1, 0, 2)
    n = np.cross(b - a, c - a)
    n /= np.sqrt(np.linalg.norm(n, axis=1, keepdims=True) + 1e-16)
    normal = np.zeros_like(v)
    for index in triangles.T:
        np.add.at(normal, index, n)
    normal /= np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-12)
    src, dst = triangles.ravel(), np.roll(triangles, 1, axis=1).ravel()
    keep = np.einsum("ij,ij->i", normal[src], normal[dst]) > 0.65
    graph = csr_matrix((np.ones(keep.sum()), (src[keep], dst[keep])), shape=(len(v), len(v)))
    normal += (graph @ normal) / np.maximum(graph.sum(axis=1).A, 1)
    normal /= np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-12)

    # Little-endian counts and indexed triangles. Both native GPU shaders read this 16-byte layout.
    packed = np.empty(len(v), dtype=[("position", "<f4", 3), ("normal", "i1", 3), ("id", "u1")])
    packed["position"] = v
    packed["normal"] = np.rint(normal * 127)
    packed["id"] = ids
    with (OUTPUT / f"atlas-{sex}.bin").open("wb") as f:
        f.write(struct.pack("<II", len(v), triangles.size))
        packed.tofile(f)
        triangles.tofile(f)
    print(sex, len(v), "vertices,", len(triangles), "triangles,", len(set(ids)), "groups")


if __name__ == "__main__":
    for sex in ("male", "female"):
        build(sex)
