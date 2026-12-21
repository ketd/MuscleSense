"""Map the two anatomy meshes to the bundled human-muscle-rig skeleton."""

import json
from functools import lru_cache

import numpy as np
from fitdata import ROOT, Body, glb
from head import make_head
from scipy import sparse
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation, Slerp

RIG = ROOT.parents[1] / "artwork/human-muscle-rig/human-muscle-rig.glb"
g, get = glb(RIG)
meta = json.loads(RIG.with_suffix(".json").read_text())
n = len(g["skins"][0]["joints"])


def sm(v, a, b):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def map_local(v):
    x, y, _ = v.T
    u = np.abs(x)
    sg = np.sign(x)
    hand = sm(u, 0.151, 0.188) * sm(y, 0.61, 0.69) * sm(y, 1.44, 1.33)

    offy = np.interp(
        y,
        [0, 0.08, 0.395, 0.46, 0.7, 0.91, 1.047, 1.22, 1.4, 1.71],
        [0.08, 0.08, 0.045, 0.046, 0.045, 0.051, 0.057, 0.062, 0.069, 0.07],
    )
    offx = np.interp(
        y, [0, 0.08, 0.42, 0.8, 0.95, 1.32, 1.49], [0.011, 0.01, 0.008, 0.001, 0.002, 0.002, 0]
    ) * sm(u, 0.0, 0.065)
    offz = np.interp(
        y,
        [0.05, 0.45, 0.8, 1.0, 1.27, 1.48, 1.7],
        [-0.114, -0.101, -0.098, -0.097, -0.095, -0.102, -0.103],
    )
    offx = offx * (1 - hand) + hand * np.interp(
        y, [0.68, 0.8, 0.9, 1.05, 1.28, 1.44], [0.012, 0.012, 0.011, 0.008, 0.005, 0.006]
    )
    offy = offy * (1 - hand) + hand * np.interp(
        y, [0.68, 0.85, 1.05, 1.24, 1.42], [0.051, 0.051, 0.057, 0.063, 0.068]
    )
    offz = offz * (1 - hand) + hand * np.interp(
        y, [0.68, 0.84, 1.06, 1.26, 1.42], [-0.105, -0.1, -0.102, -0.105, -0.104]
    )
    return v - np.stack([offx * sg, offy, offz], axis=1)


@lru_cache(maxsize=1)
def transfer_weights():
    b = Body("male")
    pos = map_local(b.v)
    pts = []
    weights = []
    reg = []
    ids = {e["cell"]: e["base"] for e in meta["structures"]}
    for p in g["meshes"][0]["primitives"]:
        a = p["attributes"]
        v = get(a["POSITION"])
        idx = get(a["JOINTS_0"])
        w = get(a["WEIGHTS_0"])
        region = np.array(
            [ids.get(x, "") for x in np.floor(get(a["TEXCOORD_0"])[:, 0] * 512).astype(int)]
        )
        pts.append(v)
        reg.append(region)
        weights.append(
            sparse.csr_matrix(
                (w.ravel(), (np.repeat(np.arange(len(v)), w.shape[1]), idx.ravel())), shape=(len(v), n)
            )
        )
    rigpos = np.concatenate(pts)
    reg = np.concatenate(reg)
    w = sparse.vstack(weights)
    dist, near = cKDTree(rigpos).query(pos, k=20)
    mass = np.exp(-((dist**2 - dist[:, :1] ** 2) / (2 * 0.008**2)))
    mass *= np.where((reg[near] == b.key[:, None]), 3, 1)
    mass /= mass.sum(1)[:, None]
    mix = sparse.csr_matrix(
        (mass.ravel(), (np.repeat(np.arange(len(pos)), near.shape[1]), near.ravel())),
        shape=(len(pos), len(rigpos)),
    )
    weight = (mix @ w).toarray()
    # smooth the field in a narrow neighbourhood of the transferred mesh
    d, idx = cKDTree(pos).query(pos, k=12)
    ww = np.exp(-(d**2) / (2 * 0.0065**2))
    ww /= ww.sum(1)[:, None]
    smooth = sparse.csr_matrix(
        (ww.ravel(), (np.repeat(np.arange(len(pos)), d.shape[1]), idx.ravel())),
        shape=(len(pos), len(pos)),
    )
    weight = 0.38 * weight + 0.62 * (smooth @ weight)
    weight[weight < 0.0015] = 0
    weight = weight / weight.sum(1)[:, None]
    return sparse.csr_matrix(weight.astype(np.float32)), pos


def make_animation(name, count):
    act = next(a for a in g["animations"] if a["name"] == name)
    times = np.linspace(0, next(c["duration"] for c in meta["clips"] if c["name"] == name), count + 1)[
        :-1
    ]
    local = np.tile(np.eye(4), (count, n, 1, 1))
    for i, node in enumerate(g["nodes"][:n]):
        local[:, i, :3, 3] = node.get("translation", [0, 0, 0])
    for chan in act["channels"]:
        a = act["samplers"][chan["sampler"]]
        frame = get(a["input"]).ravel().astype(float)
        v = get(a["output"])
        target = chan["target"]
        j = target["node"]
        if target["path"] == "translation":
            local[:, j, :3, 3] = np.stack([np.interp(times, frame, q) for q in v.T], 1)
        elif target["path"] == "rotation":
            rot = Rotation.from_quat(v.astype(float))
            local[:, j, :3, :3] = (
                Slerp(frame, rot)(times.clip(frame[0], frame[-1])).as_matrix()
                if len(frame) > 1
                else rot.as_matrix()
            )
    for i, node in enumerate(g["nodes"][:n]):
        for child in node.get("children", []):
            local[:, child] = local[:, i] @ local[:, child]
    inv = get(g["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).swapaxes(1, 2)
    return (local @ inv)[:, :, :3]


class Bound:
    def __init__(self, b):
        self.b = b
        self.w, rest = transfer_weights()
        self.rest = rest.copy()
        self.scale = b.v[:, 1].max() / 1.70769823
        self.head, self.hf, self.cut = make_head(b)
        self.headrest = map_local(self.head / self.scale)
        self.hf = self.hf + len(b.v)
        self.faces = np.concatenate([b.f[b.v[b.f, 1].mean(1) < self.cut], self.hf])
        # Supply each body with its own cross sections but keep the motion pivots local to its limbs.
        if b.sex == "female":
            m = Body("male")
            x, y, _ = m.v.T
            off = b.v / self.scale - m.v
            off[:, 0] -= (
                np.sign(x)
                * sm(abs(x), 0.147, 0.18)
                * sm(y, 0.618, 0.699)
                * np.interp(
                    y,
                    [0.73, 0.84, 0.98, 1.08, 1.27, 1.4, 1.46],
                    [0.036, 0.029, 0.011, -0.005, -0.014, -0.013, 0],
                )
            )
            self.rest = self.rest + off
        x, y, _ = b.v.T
        fascia = (b.part == 220) & (np.abs(x) < 0.189)
        self.rest[fascia, 0] += (
            np.sign(x[fascia])
            * (0.003 if b.sex == "male" else 0.005)
            * sm(np.abs(x[fascia]), 0.115, 0.151)
            * sm(y[fascia], 0.42, 0.555)
            * sm(y[fascia], 0.896, 0.808)
        )
        self.rest = np.c_[self.rest, np.ones(len(self.rest))]
        self.feet = b.v[:, 1] < 0.110 * self.scale
        self.hand = (
            (b.v[:, 1] < 0.86 * self.scale) & (b.v[:, 1] > 0.64 * self.scale) & (abs(b.v[:, 0]) > 0.20)
        )

    def eval(self, skin):
        tr = self.w @ skin.reshape(n, 12)
        pos = np.einsum("nij,nj->ni", tr.reshape(-1, 3, 4), self.rest)
        head = self.headrest @ skin[9, :, :3].T + skin[9, :, 3]
        return np.vstack([pos, head]) * self.scale
