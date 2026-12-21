"""Common palette, ground contact, per-frame smoothing and renderer input."""

import json

import numpy as np
from bodyweight import calibrate
from cover import Cover
from curl import Curl
from fitdata import ROOT, Body
from motion import Bound, make_animation
from scipy import sparse
from scipy.spatial.transform import Rotation

CONTENT = ROOT.parents[1] / "content"
EXERCISES = {item["id"]: item for item in json.loads((CONTENT / "exercises.json").read_text())}
MUSCLES = {item["id"]: item["key"] for item in json.loads((CONTENT / "muscles.json").read_text())}


class Action:
    def __init__(self, sex, exercise, count):
        self.b = b = Body(sex)
        self.exercise = {"biceps-curl": "curl", "push-up": "push_up"}.get(exercise, exercise)
        self.sex = sex
        self.count = count
        self.rig = rig = Bound(b)
        self.faces = rig.faces
        self.colors = self.palette(exercise)
        if self.exercise == "curl":
            self.curl = Curl(b)
            _, _, f, c = self.curl.pose(0)
            self.faces = np.concatenate([self.faces, f + len(b.v) + len(rig.head)])
            self.colors = np.vstack([self.colors, c])
        else:
            self.motion = calibrate(self.exercise, make_animation(self.exercise, count))

    def palette(self, kind):
        b = self.b
        info = EXERCISES[kind]
        primary = {MUSCLES[i] for i in info["primaryIds"]}
        secondary = {MUSCLES[i] for i in info["secondaryIds"]}

        def color(k):
            if k in primary:
                return (1.0, 0.081, 0.016)
            if k in secondary:
                return (0.995, 0.389, 0.049)
            if k == "skeleton":
                return (0.673, 0.634, 0.572)
            if k == "connective_tissue":
                return (0.464, 0.5, 0.539)
            return (0.351, 0.397, 0.454)

        keys, indices = np.unique(b.key, return_inverse=True)
        pal = np.array([color(k) for k in keys])
        return np.vstack([pal[indices], np.tile([0.302, 0.353, 0.406], (len(self.rig.head), 1))])

    def pose(self, k):
        b = self.b
        r = self.rig
        v = b.v
        if self.exercise == "curl":
            w = (1.0 - np.cos(k * 2 * np.pi / self.count)) * 0.5
            t = w * w * (3 - 2 * w) * 0.45 + w * 0.55
            v, e, _, _ = self.curl.pose(t)
            verts = np.vstack((v, r.head, e))
            verts[:, 1] -= v[:, 1].min()
            return verts
        else:
            m = self.motion[k]
            verts = r.eval(m)
            v = verts[: len(self.b.v)]
            low = v[r.feet]
            if self.exercise == "push_up":
                palms = v[r.hand]
                a = low[low[:, 1].argmin()]
                p = palms[palms[:, 1].argmin()]
                pitch = np.arctan((p[1] - a[1]) / (p[2] - a[2]))
                verts = verts @ Rotation.from_rotvec([pitch, 0, 0]).as_matrix().T
                v = verts[: len(self.b.v)]
                shift = v[r.hand, 2].mean() - 1.364 * r.scale
                verts[:, 2] -= shift
            verts[:, 1] -= v[r.feet, 1].min()
            return verts

    def output(self, folder, keys):
        folder.mkdir(exist_ok=True, parents=True)
        cover = Cover(self)
        lut, faces = np.unique(cover.faces, return_inverse=True)
        faces = faces.reshape(-1, 3)
        with (folder / "base.bin").open("wb") as f:
            f.write(np.array([len(lut), len(faces)], np.int32).tobytes())
            f.write(faces.astype(np.int32).tobytes())
            f.write(cover.colors[lut].astype(np.float32).tobytes())
        # Constrain surface smoothing to anatomical sheets, keep the new equipment and joint endpoints.
        edges = sparse.csr_matrix(
            (np.ones(len(faces) * 3), (faces.ravel(), faces[:, [1, 2, 0]].ravel())),
            shape=(len(lut), len(lut)),
        )
        edges += edges.T
        lap = sparse.diags(1.0 / np.maximum(1.0, np.asarray(edges.sum(1)).ravel())) @ edges
        cl = np.minimum(lut, len(self.b.v) - 1)
        maxdelta = np.where(lut < len(self.b.v), np.where(self.b.part[cl] < 218, 0.0019, 0.00095), 0.0)
        for k in keys:
            x = cover.pose(self.pose(k))[lut]
            mv = (lap @ x - x) * 0.56
            x += mv * np.minimum(1, maxdelta / (np.linalg.norm(mv, axis=1) + 1.0e-10))[:, None]
            x.astype(np.float32).tofile(folder / f"{k:03d}.bin")
