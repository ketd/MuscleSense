"""Bind the model library to hand sockets and machine pivots in Y-up metres."""

from dataclasses import dataclass
from functools import lru_cache

import numpy as np
from fitdata import ROOT, glb

GLB = ROOT.parents[1] / "artwork/equipment/glb"


def transform(rotation=np.eye(3), position=(0, 0, 0)):
    m = np.eye(4)
    m[:3, :3] = rotation
    m[:3, 3] = position
    return m


def grip(ref, target):
    """Recover the rigid hand frame defined by the original handle on a posed mesh."""
    center = target.mean(0)
    u, _, vt = np.linalg.svd((ref - ref.mean(0)).T @ (target - center))
    rot = (u @ vt).T
    if np.linalg.det(rot) < 0:
        rot[:, 0] *= -1
    # The library dumbbell origin is at the floor directly under the grip.
    return transform(rot, center - rot[:, 1] * 0.07139)


@dataclass
class Surface:
    key: str
    position: np.ndarray
    normal: np.ndarray
    faces: np.ndarray
    color: np.ndarray


class Equipment:
    def __init__(self, name, adjust=None, *, omit=(), warp=None):
        self.warp = warp
        gltf, get = glb(GLB / (name + ".glb"))
        self.surfaces = []
        self.bind = {}
        for node in gltf["nodes"]:
            assert not {"matrix", "rotation", "scale"}.intersection(node)
            key = node["extras"]["assembly"]
            if key in omit:
                continue
            self.bind[key] = transform(position=node.get("translation", (0, 0, 0)))
            for p in gltf["meshes"][node["mesh"]]["primitives"]:
                xyz = get(p["attributes"]["POSITION"]).astype(float)
                if key == "extension_arm" and adjust is not None:
                    xyz = adjust(xyz)
                normals = get(p["attributes"]["NORMAL"]).astype(float)
                faces = get(p["indices"]).astype(np.int32).reshape(-1, 3)
                mat = gltf["materials"][p["material"]]["pbrMetallicRoughness"]
                rgb = np.array(mat["baseColorFactor"][:3])
                color = np.r_[rgb, mat.get("metallicFactor", 1)]
                self.surfaces.append(Surface(key, xyz, normals, faces, np.tile(color, (len(xyz), 1))))

    def place(self, m):
        return {k: m @ v for k, v in self.bind.items()}

    def pose(self, matrices, t):
        for s in self.surfaces:
            m = matrices[s.key]
            points = self.warp(s.key, s.position, t) if self.warp is not None else s.position
            yield points @ m[:3, :3].T + m[:3, 3], s.normal @ m[:3, :3].T


@lru_cache(maxsize=None)
def load(name):
    return Equipment(name)
