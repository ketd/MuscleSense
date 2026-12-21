"""Symmetric dumbbell curl for the Fit Mit With mobile ecorche meshes (Y up)."""

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial.transform import Rotation


def _smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def _normalized(v):
    return v / np.linalg.norm(v)


def _frame(d):
    d = _normalized(d)
    q = _normalized(np.cross(d, [1.0, 0.0, 0.0]))
    return np.array([np.cross(q, d), d, q])


def _bell():
    # Axial section in millimetres. Paired rings at changes of finish
    # keep the highlights and the lettering inset sharp when interpolated.
    metal = (0.455, 0.485, 0.532)
    darkmetal = (0.122, 0.15, 0.181)
    rim = (0.055, 0.067, 0.08)
    rubber = (0.023, 0.028, 0.037)
    inset = (0.009, 0.013, 0.019)
    accent = (0.96, 0.132, 0.012)
    orange = (0.55, 0.065, 0.004)
    rings = [
        (0, 13.3, metal),
        (43, 13.3, metal),
        (48, 13, metal),
        (49, 13, darkmetal),
        (49.1, 13.2, darkmetal),
        (50, 13.3, metal),
        (55, 13.3, metal),
        (56, 13.3, darkmetal),
        (56.3, 16, darkmetal),
        (57, 18, metal),
        (60, 18, metal),
        (60.4, 19, darkmetal),
        (60.5, 23, inset),
        (61, 57, rubber),
        (61.4, 60, rubber),
        (63, 62.8, rim),
        (65, 64, rim),
        (68, 64.6, rubber),
        (72, 64.6, rubber),
        (72.5, 64.1, inset),
        (74, 64.1, inset),
        (74.5, 64.6, rubber),
        (93.5, 64.6, rubber),
        (94, 64.1, inset),
        (95.4, 64.1, inset),
        (96, 64.6, rubber),
        (100, 64.6, rubber),
        (103, 63.9, rim),
        (105, 62.8, rim),
        (106.5, 60, rim),
        (107, 56.5, rubber),
        (107, 54, rubber),
        (106.4, 53, inset),
        (106.4, 52, orange),
        (106.6, 51.6, accent),
        (106.6, 49.4, accent),
        (106.4, 49, orange),
        (106.4, 48, inset),
        (107, 47, rubber),
        (107, 44, rim),
        (106.5, 42, rim),
        (105, 41, rubber),
        (104.2, 39, inset),
        (104.2, 37, inset),
        (104.4, 36, rubber),
        (104.4, 22, rubber),
        (104.7, 20, inset),
        (105, 18, rim),
        (105.3, 17, darkmetal),
        (105.3, 15, metal),
        (105, 14, darkmetal),
        (105, 13.6, inset),
        (105.4, 12.3, rim),
        (105.4, 5, rim),
        (105, 4, inset),
        (105, 0, inset),
    ]
    rings = [(-x, r, c) for x, r, c in reversed(rings[1:])] + rings
    m = 56
    phi = np.arange(m) * 2 * np.pi / m
    v = (
        np.concatenate(
            [np.stack([np.full(m, x), r * np.cos(phi), r * np.sin(phi)], 1) for x, r, c in rings]
        )
        * 0.001
    )
    C = np.repeat([c for x, r, c in rings], m, axis=0)
    i = np.arange(len(v) - m, dtype="i")
    j = i + 1 - m * (i % m == m - 1)
    F = np.concatenate([np.stack([i, j, i + m], 1), np.stack([j, j + m, i + m], 1)])
    # A single vertex closes the centre of each flat end cap.
    F[F < m] = 0
    F[F >= len(v) - m] = len(v) - 1
    F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 2] != F[:, 0])]
    keep = np.r_[0, m : len(v) - m, len(v) - 1]
    return v[keep], np.searchsorted(keep, F), C[keep]


def _grip(pos, dist):
    # s, z: distal and palmar distances from the wrist. Unroll the
    # naturally cupped fingers and wrap the phalanges around the handle.
    x, d, z = pos.T
    s = d - dist
    thumb = (
        _smooth(0.022, 0.042, x)
        * _smooth(0.015, 0.05, s)
        * _smooth(0.115, 0.086, s)
        * _smooth(0.003, 0.023, z)
    )
    q0 = 0.004 + 0.011 * _smooth(0.067, 0.111, s) + 0.022 * _smooth(0.112, 0.159, s)
    blend = _smooth(0.031, 0.069, s)
    a = np.clip((s - 0.065) / 0.025, -1.0, 4.04)
    R = np.clip(0.024 - z + q0, 0.014, 0.039)
    dn = 0.065 + R * np.sin(a)
    qn = 0.027 - R * np.cos(a)
    xn = (x + 0.004) * (0.925 - 0.184 * _smooth(0.07, 0.155, s)) - 0.004
    # Thumb crosses the front of the grip in opposition to the fingers.
    w = _smooth(0.029, 0.096, s)
    xn += (x - 0.037 * w - xn) * thumb
    dn += (0.038 + 0.38 * (s - 0.035) - dn) * thumb
    qn += (z + 0.019 * w - qn) * thumb
    g = np.array([x + (xn - x) * blend, s + (dn - s) * blend, z + (qn - z) * blend]).T
    # Constant clearance on the cylindrical grip.
    yz = g[:, 1:] - [0.065, 0.027]
    radius = np.linalg.norm(yz, axis=1)
    g[:, 1:] += yz * np.maximum(0.0136 / np.maximum(radius, 0.0001) - 1, 0)[:, None]
    g[:, 1] += dist
    return g


class Curl:
    def __init__(self, b, *, straight_bar=False):
        self.straight_bar = straight_bar
        self.v = b.v.copy()
        self.parts = []
        female = b.sex == "female"
        e = np.array([0.202, 1.057, -0.032] if female else [0.227, 1.097, -0.035])
        wr = np.array([0.273, 0.820, 0.018] if female else [0.264, 0.850, 0.018])
        self.length = np.linalg.norm(wr - e)
        self.rest = _frame(wr - e)
        self.elbow = e
        self.female = female
        arm = (b.part >= 104) & (b.part < 166)
        u = b.v[:, 1]
        supports = (
            (b.part >= 218)
            & (u < e[1] + 0.1)
            & (u > 0.61)
            & (np.abs(b.v[:, 0]) > np.where(u > e[1] - 0.105, e[0] - 0.049, 0.183))
        )
        # Bind forearm bones rigidly rather than blending the ends with the
        # humerus. Both source meshes keep all bones within one mesh node.
        e0, e1, e2 = b.f.T
        graph = coo_matrix(
            (np.ones(2 * len(e0)), (np.r_[e0, e1], np.r_[e1, e2])), shape=(len(b.v), len(b.v))
        )
        n, comp = connected_components(graph, directed=False)
        high = np.full(n, -np.inf)
        low = np.full(n, np.inf)
        np.minimum.at(low, comp, u)
        np.maximum.at(high, comp, u)
        forearm_bone = (b.part == 218) & (high[comp] < e[1] + 0.025) & (low[comp] < e[1] - 0.11)
        for sign in [1, -1]:
            side = b.v[:, 0] * sign > 0
            idx = np.where(side & (arm | supports))[0]
            mirror = np.array([sign, 1, 1])
            points = b.v[idx] * mirror
            local = (points - e) @ self.rest.T
            local = _grip(local, self.length)
            p = b.part[idx]
            dy = points[:, 1] - e[1]
            weights = _smooth(0.030, -0.056, dy)
            weights = np.where((p >= 118) & (p < 166), _smooth(0.046, -0.020, dy), weights)
            weights = np.where((p >= 104) & (p < 118), _smooth(0.005, -0.058, dy), weights)
            weights = np.where(p == 218, forearm_bone[idx].astype(float), weights)
            self.parts.append((idx, mirror, points, local, weights, p, dy))
        self.bell, self.faces, self.colors = _bell()
        self.faces = np.vstack((self.faces[:, ::-1], self.faces + len(self.bell))).astype(np.int32)
        self.colors = np.vstack((self.colors, self.colors))
        self.center = np.array([-0.004, self.length + 0.065, 0.027])

    def drive(self, t):
        """Keep one elbow station throughout the rep, with room in front of the thigh."""
        shoulder = np.array([0.155, 1.326, -0.029] if self.female else [0.176, 1.377, -0.033])
        # Preserve humeral length when bringing the upper arm just in front of the trunk.
        dy, dz = (self.elbow - shoulder)[1:]
        reach = 0.035 if self.straight_bar else (0.049 if self.female else 0.043)
        offset = np.array([0.0, -np.sqrt(dy**2 + dz**2 - (dz + reach) ** 2) - dy, reach])
        vertical = np.arctan2(dz + reach, -dy - offset[1])
        pitch = vertical + np.deg2rad(6.0 + 116.0 * t)
        spread = 0.0 if self.straight_bar else (0.314 if self.female else 0.234) * (1 - t) + 0.026 * t
        return _frame([spread, -np.cos(pitch), np.sin(pitch)]), offset

    def pose(self, t):
        t = float(np.clip(t, 0.0, 1.0))
        pts = self.v.copy()
        bells = []
        frame, offset = self.drive(t)
        rotation = Rotation.from_matrix(frame.T @ self.rest).as_rotvec()
        for idx, mirror, points, local, weights, p, dy in self.parts:
            out = points.copy()
            full = weights == 1
            out[full] = local[full] @ frame + self.elbow
            mid = (weights > 0) & ~full
            rotations = Rotation.from_rotvec(weights[mid, None] * rotation)
            out[mid] = rotations.apply(points[mid] - self.elbow) + self.elbow
            out += offset * _smooth(0.255, 0.02, dy)[:, None]
            # Shortening of the biceps belly, leaving its attachment points.
            bic = (p >= 104) & (p <= 107)
            h = dy[bic]
            bulge = t * np.exp(-(((h - 0.145) / 0.080) ** 2)) * _smooth(0.018, 0.067, h)
            xmid = self.elbow[0] - 0.17 * h
            out[bic, 0] += bulge * 0.105 * (out[bic, 0] - xmid)
            out[bic, 1] += bulge * (0.005 - (0.300 if self.female else 0.282) * (h - 0.145))
            out[bic, 2] += bulge * (0.009 + 0.055 * (out[bic, 2] + 0.017))
            pts[idx] = out * mirror
            bells.append(((self.bell + self.center) @ frame + self.elbow + offset) * mirror)
        return pts, np.vstack(bells), self.faces, self.colors
