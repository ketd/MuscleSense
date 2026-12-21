"""Compile skeletal and equipment motion into GPU-interpolated tutorial meshes."""

import argparse
from importlib import import_module
import struct
from pathlib import Path

import numpy as np
from scipy.sparse import csr_matrix
from actions import Action, CONTENT, EXERCISES
from cover import Cover
from curl import Curl
from gear import Equipment, grip, load, transform
from plank import Plank
from strength import Strength, X, Y, rot, _normalized

# Samples are stored only from the starting position to peak contraction.
# duration (full loop), starting camera yaw and elevation, number of keys
VIEWS = {
    "push-up": (3.8, 63, 20, 9),
    "squat": (4.0, 42, 9, 12),
    "plank": (4.5, 61, 12, 2),
    "bent-over-row": (3.8, 133, 20, 11),
    "lateral-raise": (3.6, 23, 9, 11),
    "biceps-curl": (3.6, 32, 8, 13),
    "hammer-curl": (3.6, 37, 8, 12),
    "leg-extension": (4.0, 36, 12, 11),
    "incline-press": (4.0, 55, 18, 12),
    "barbell-curl": (3.8, 30, 11, 12),
    "lat-pulldown": (4.0, 32, 13, 12),
    "leg-press": (4.2, 114, 19, 14),
    "leg-curl": (4.0, 118, 24, 13),
    "chest-press": (3.8, 35, 15, 12),
    "cable-fly": (4.4, 30, 12, 15),
    "trap-bar-deadlift": (4.2, 41, 12, 13),
    "kettlebell-deadlift": (4.2, 39, 9, 13),
    "flat-press": (4.0, 50, 27, 12),
    "dumbbell-fly": (4.4, 26, 26, 13),
    "glute-bridge": (4.0, 62, 15, 11),
    "incline-push-up": (3.8, 56, 19, 10),
    "calf-raise": (3.6, 136, 7, 8),
}


class Hammer(Strength):
    def __init__(self, sex):
        super().__init__(sex, "lateral-raise")

    def drives(self, t):
        # The upper arm holds its starting orientation. Only the elbow bends.
        up = _normalized(self.c.elbow - self.S + np.array([0.013, 0.0, 0.0]))
        elbow = self.S + self.L * up
        d = np.deg2rad(6 + 119 * t)
        lean = (0.282 if self.c.female else 0.221) * (1 - t) + 0.065 * t
        arm = _normalized(np.array([lean, -np.cos(d), np.sin(d)]))
        width = np.array([0, np.sin(d), np.cos(d)])
        return np.zeros(3), up, elbow, np.array([width, arm, np.cross(arm, width)])


# Module, motion class, apparatus GLB. None means the rig owns its item list.
RIGS = {
    "leg-press": ("leg_press", "LegPress", "leg-press"),
    "leg-curl": ("leg_curl", "LegCurl", "leg-curl"),
    "chest-press": ("chest_press", "ChestPress", "chest-press"),
    "cable-fly": ("cable_fly", "CableFly", "functional-trainer"),
    "trap-bar-deadlift": ("deadlift", "TrapBarDeadlift", None),
    "kettlebell-deadlift": ("deadlift", "KettlebellDeadlift", None),
    "flat-press": ("floorwork", "FlatPress", None),
    "dumbbell-fly": ("floorwork", "DumbbellFly", None),
    "glute-bridge": ("floorwork", "Bridge", "training-mat"),
    "incline-push-up": ("floorwork", "ElevatedPushup", "step-platform"),
    "calf-raise": ("floorwork", "CalfRaise", "step-platform"),
}


def register_suites():
    # All suite classes own their equipment placements and share the same pose API.
    for module in ("upper_plus", "lower_plus", "cable_plus", "studio_plus"):
        for key, (cls, camera) in import_module(module).LESSONS.items():
            if key in VIEWS:
                raise ValueError(f"Duplicate motion {key}")
            RIGS[key] = (module, cls.__name__, None)
            VIEWS[key] = camera


register_suites()


class Tutorial:
    def __init__(self, name, sex):
        self.id = name
        self.items = []
        if name in RIGS:
            module, classname, machine = RIGS[name]
            a = getattr(import_module(module), classname)(sex)
            self.items = (
                a.items if machine is None else [Equipment(machine, warp=getattr(a, "warp_part", None))]
            )
        elif name == "incline-press":
            from pressing import InclinePress

            a = InclinePress(sex)
            self.items = [load("hex-dumbbell")] * 2 + [load("adjustable-bench")]
        elif name == "barbell-curl":
            a = Action(sex, "biceps-curl", 120)
            a.curl = Curl(a.b, straight_bar=True)
            self.items = [Equipment("olympic-bar", omit=("plate_L", "plate_R"))]
        elif name == "lat-pulldown":
            from pulldown import Pulldown

            a = Pulldown(sex)
            self.items = [Equipment(name, warp=a.warp_part)]
        elif name in ("push-up", "squat", "biceps-curl"):
            a = Action(sex, name, 120)
        elif name == "plank":
            a = Plank(sex)
        elif name == "leg-extension":
            from leg_extension import LegExtension

            a = LegExtension(sex)
            self.items = [
                Equipment(
                    "leg-extension", getattr(a, "adjust_arm", None), warp=getattr(a, "warp_part", None)
                )
            ]
        elif name == "hammer-curl":
            a = Hammer(sex)
        else:
            a = Strength(sex, name)
        if name == "bent-over-row":
            self.items = [load("olympic-bar")]
        elif name in ("biceps-curl", "lateral-raise", "hammer-curl"):
            self.items = [load("hex-dumbbell")] * 2
        self.action = a
        self.b = a.b
        self.rig = a.rig
        self.faces = a.rig.faces
        self.colors = a.palette(name)
        self.exercise = a.exercise
        self.body_count = len(self.colors)

    def pose(self, t):
        a = self.action
        self.placements = []
        if self.id in RIGS:
            v = a.pose(t)
            matrices = a.equipment(t)
            self.placements = [matrices] if isinstance(matrices, dict) else matrices
            return v
        if self.id in ("leg-extension", "lat-pulldown"):
            self.placements = [a.equipment(t)]
            return a.pose(t)
        if self.id == "plank":
            # Isometric hold with a small breathing excursion. Keep support points fixed.
            v = a.pose(0)
            u = self.b.v / self.rig.scale
            window = np.exp(-(((u[:, 1] - 1.21) / 0.142) ** 2 + (u[:, 0] / 0.164) ** 4))
            v[: len(u), 1] += t * 0.004 * window
            return v
        if self.id in ("squat", "push-up"):
            # Resample the lowering phase of each skeletal clip by travel, removing source holds.
            end = 61 if self.id == "squat" else 75
            if not hasattr(self, "path"):
                self.path = [a.pose(i) for i in range(end + 1)]
                d = np.linalg.norm(np.diff(np.asarray(self.path)[:, ::64], axis=0), axis=(1, 2))
                self.distance = np.r_[0, d.cumsum()] / d.sum()
            k = float(np.interp(t, self.distance, np.arange(end + 1)))
            i = min(int(k), end - 1)
            return self.path[i] * (1 - (k - i)) + self.path[i + 1] * (k - i)
        # Invert the legacy cosine timing; runtime playback applies its own easing.
        k = np.arccos(1 - 2 * t) * a.count / (2 * np.pi)
        x = a.pose(k)
        v, attached = x[: self.body_count], x[self.body_count :]
        if self.id == "bent-over-row":
            center = (attached - a.gear).mean(0)
            self.placements = [self.items[0].place(transform(position=center - Y * 0.225))]
        elif self.id == "barbell-curl":
            p = attached.mean(0)
            self.placements = [self.items[0].place(transform(position=p - Y * 0.225))]
        else:
            ref = a.curl.bell if self.id == "biceps-curl" else a.gear
            for item, hand in zip(self.items[:2], np.split(attached, 2), strict=True):
                self.placements.append(item.place(grip(ref, hand)))
            if self.id == "incline-press":
                m = dict(self.items[2].bind)
                m["seat"] = m["seat"] @ transform(rot(X, 15))
                self.placements.append(m)
        return v


def adjacency(f, n):
    i = f.ravel()
    j = np.roll(f, -1, axis=1).ravel()
    adj = csr_matrix((np.ones(len(i)), (i, j)), shape=(n, n))
    adj += adj.T
    return adj.multiply(1 / np.maximum(adj.sum(axis=1).A, 1)).tocsr()


def normals(v, f, adj):
    a, b, c = v[f].transpose(1, 0, 2)
    n = np.cross(b - a, c - a)
    n /= np.sqrt(np.linalg.norm(n, axis=1, keepdims=True) + 1e-16)
    out = np.zeros_like(v)
    for idx in f.T:
        np.add.at(out, idx, n)
    out /= np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)
    return out + 0.58 * (adj @ out)


def oct_encode(n):
    v = n / np.maximum(np.abs(n).sum(1, keepdims=True), 1.0e-10)
    xy = v[:, :2].copy()
    fold = v[:, 2] < 0
    xy[fold] = (1 - np.abs(xy[fold, ::-1])) * np.where(xy[fold] < 0, -1, 1)
    return np.rint(127 * xy).astype("i1")


def pack(tutorial, path):
    name = tutorial.id
    duration, yaw, pitch, count = VIEWS[name]
    wrap = Cover(
        tutorial,
        compact=True,
        plant_feet=getattr(
            tutorial.action,
            "plant_feet",
            name not in ("leg-extension", "leg-press", "leg-curl", "calf-raise"),
        ),
    )
    indices, faces = np.unique(wrap.faces, return_inverse=True)
    faces = faces.reshape(-1, 3)
    adj = adjacency(faces, len(indices))
    b = tutorial.b
    lim = np.where(
        indices < len(b.v), np.where(b.part[np.minimum(indices, len(b.v) - 1)] < 218, 0.0019, 0.00095), 0
    )
    colors = [np.c_[wrap.colors[indices], np.full(len(indices), 0.11)]]
    all_faces = [faces]
    nv = len(indices)
    for item in tutorial.items:
        for s in item.surfaces:
            all_faces.append(s.faces + nv)
            colors.append(s.color)
            nv += len(s.color)
    triangles = np.vstack(all_faces).astype("<u4")
    rgba = np.vstack(colors)
    rgba[:, :3] = np.where(
        rgba[:, :3] <= 0.0031308, 12.92 * rgba[:, :3], 1.055 * rgba[:, :3] ** (1 / 2.4) - 0.055
    )
    rgb8 = np.rint(np.clip(rgba, 0, 1) * 255).astype("u1")
    assert len(rgb8) == nv and triangles.max() < nv and nv <= 250000
    xyz = []
    octets = []
    for t in np.linspace(0.0, 1.0, count):
        body = wrap.pose(tutorial.pose(t))[indices]
        delta = (adj @ body - body) * 0.56
        body += delta * np.minimum(1, lim / (np.linalg.norm(delta, axis=1) + 1.0e-10))[:, None]
        frame = [body]
        norm = [normals(body, faces, adj)]
        for item, m in zip(tutorial.items, tutorial.placements, strict=True):
            for p, n in item.pose(m, t):
                frame.append(p)
                norm.append(n)
        xyz.append(np.vstack(frame))
        octets.append(oct_encode(np.vstack(norm)))
    xyz = np.array(xyz)
    lo = xyz.min(axis=(0, 1))
    hi = xyz.max(axis=(0, 1))
    origin = (hi + lo) / 2
    if name in RIGS or name in ("incline-press", "leg-extension", "lat-pulldown", "plank", "push-up"):
        from scipy.spatial import ConvexHull
        from scipy.optimize import minimize

        vertices = xyz.reshape(-1, 3)
        hull = vertices[ConvexHull(vertices).vertices]
        origin = minimize(
            lambda c: np.linalg.norm(hull - c, axis=1).max(),
            origin,
            method="Powell",
            options={"xtol": 1.0e-5},
        ).x
    if name == "squat":
        origin[2] = 0.135
    xyz -= origin
    assert np.isfinite(xyz).all() and np.abs(xyz).max() < 1.9999
    # A bounding sphere prevents clipping when the user rotates to a steep tilt.
    span = 2.10 * np.linalg.norm(xyz, axis=2).max()
    ground = xyz[0][xyz[0, :, 1] < (-origin[1] + 0.07)]
    cx, cz = (ground.min(0) + ground.max(0))[[0, 2]] * 0.5
    radius = max(0.23, np.ptp(ground, axis=0)[[0, 2]].max() * 0.56)
    packed = np.empty(nv, dtype=[("pos", "<i2", 3), ("normal", "i1", 2)])
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix(".tmp")
    with temp.open("wb") as f:
        f.write(
            struct.pack(
                "<4s3I8f",
                b"MSA1",
                nv,
                triangles.size,
                count,
                duration,
                span,
                yaw,
                pitch,
                -origin[1],
                cx,
                cz,
                radius,
            )
        )
        triangles.tofile(f)
        rgb8.tofile(f)
        for points, directions in zip(xyz, octets, strict=True):
            packed["pos"] = np.rint(points * 16384)
            packed["normal"] = directions
            packed.tofile(f)
    from motion_codec import encode_file

    encode_file(temp)
    temp.replace(path)
    print(
        path.name,
        nv,
        "vertices",
        len(triangles),
        "triangles",
        count,
        "samples",
        round(span, 3),
        "m",
        round(path.stat().st_size / 1e6, 2),
        "MB",
        flush=True,
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=CONTENT)
    parser.add_argument("--exercise", action="append", choices=list(EXERCISES))
    parser.add_argument("--model", choices=["male", "female"])
    args = parser.parse_args()
    for name in args.exercise or EXERCISES:
        for sex in [args.model] if args.model else ["male", "female"]:
            pack(Tutorial(name, sex), args.output / f"{name}-{sex}.msa")
