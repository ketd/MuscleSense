import json
import struct
from functools import lru_cache
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent


def glb(filename):
    raw = Path(filename).read_bytes()
    n = struct.unpack_from("<I", raw, 12)[0]
    g = json.loads(raw[20 : 20 + n])
    data = memoryview(raw)[28 + n :]

    @lru_cache(None)
    def read(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        off = a.get("byteOffset", 0) + v.get("byteOffset", 0)
        typ = np.dtype(
            {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[
                a["componentType"]
            ]
        )
        d = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        ar = np.ndarray(
            (a["count"], d),
            typ,
            data,
            off,
            strides=(v.get("byteStride", typ.itemsize * d), typ.itemsize),
        )
        if a.get("normalized"):
            return np.maximum(ar.astype(float) / np.iinfo(typ).max, -1)
        return ar

    return g, read


class Body:
    def __init__(self, sex):
        self.sex = sex
        g, read = glb(ROOT.parents[1] / "artwork/fitmit" / ("full-body-" + sex + "-mobile.glb"))
        V = []
        F = []
        K = []
        I = []
        offset = 0
        for i, node in enumerate(g["nodes"]):
            e = node["extras"]
            key = e.get("key", e.get("supportId", "skeleton"))
            if key.startswith("breast"):
                continue
            assert not any(x in node for x in ["matrix", "translation", "rotation", "scale"])
            p = g["meshes"][node["mesh"]]["primitives"][0]
            pts = read(p["attributes"]["POSITION"]).astype(float)
            idx = read(p["indices"]).astype(np.int32).reshape(-1, 3)
            K.extend([key] * len(pts))
            I.extend([i] * len(pts))
            V.append(pts)
            F.append(idx + offset)
            offset += len(pts)
        self.v = np.concatenate(V)
        self.f = np.concatenate(F)
        self.key = np.array(K)
        self.part = np.array(I)
