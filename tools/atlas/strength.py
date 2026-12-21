"""Offline Fit Mit With anatomy motion, Y up and Z forward.

Run from the source directory. Uses the same head and hand envelopes,
rig-weight transfer, palette, and rasterizer as the other exercise clips.
"""

import numpy as np
from actions import Action
from curl import Curl, _normalized, _smooth
from fitdata import Body
from motion import Bound
from scipy.spatial.transform import Rotation

DEG = np.pi / 180
X, Y, Z = np.eye(3)


def rot(axis, degrees):
    return Rotation.from_rotvec(axis * degrees * DEG).as_matrix()


def aim(d, e):
    d = _normalized(d)
    e = _normalized(e)
    c = np.cross(d, e)
    return Rotation.from_rotvec(_normalized(c) * np.arctan2(np.linalg.norm(c), d @ e)).as_matrix()


def arc(v, axis, angle):
    """Apply possibly different angles about a common axis to a point cloud."""
    c = np.cos(angle)[:, None]
    s = np.sin(angle)[:, None]
    return c * v + s * np.cross(axis, v) + (1 - c) * (v @ axis)[:, None] * axis


def profile():
    """Revolve a symmetric section around the bar axis.

    Diameter and length of the grip are in millimetres. The plates have
    rounded shoulders, annular recesses and a visible inset hub.
    """
    chrome = (0.47, 0.513, 0.575)
    steel = (0.183, 0.217, 0.261)
    black = (0.012, 0.016, 0.022)
    rubber = (0.023, 0.029, 0.038)
    edge = (0.055, 0.066, 0.078)
    orange = (0.96, 0.13, 0.011)
    inner = (0.196, 0.047, 0.009)
    section = [
        (0, 13.2, chrome),
        (105, 13.2, chrome),
        (105.8, 13.3, steel),
        (107, 13.3, steel),
        (108, 13.2, chrome),
        (138, 13.2, chrome),
        (140, 13.3, steel),
        (346, 13.3, steel),
        (348, 13.2, chrome),
        (390, 13.2, chrome),
        (391, 13.4, black),
        (394, 13.4, black),
        (395, 13.2, chrome),
        (444, 13.2, chrome),
        (446, 13.4, steel),
        (448, 26, steel),
        (451, 30, chrome),
        (457, 30, steel),
        (459, 29, steel),
        (459.5, 27, black),
        (461, 26, black),
        (462, 28, steel),
        (463, 57, edge),
        (464, 58, black),
        (464, 126, rubber),
        (463, 132, rubber),
        (458, 134, rubber),
        (456, 138, rubber),
        (456, 144, edge),
        (456.4, 145.4, inner),
        (456.4, 149, orange),
        (456, 150, edge),
        (456, 158, rubber),
        (457, 161, rubber),
        (459, 164, edge),
        (462, 166, edge),
        (465, 167, rubber),
        (473, 167, rubber),
        (475, 166, black),
        (478, 166, black),
        (480, 167, rubber),
        (501, 167, rubber),
        (503, 166, black),
        (506, 166, black),
        (508, 167, rubber),
        (516, 167, rubber),
        (519, 166, edge),
        (522, 164, edge),
        (524, 161, rubber),
        (525, 158, rubber),
        (525, 150, rubber),
        (525, 149, inner),
        (525.3, 148.3, orange),
        (525.3, 145, orange),
        (525, 144, inner),
        (525, 142, rubber),
        (524, 138, rubber),
        (522, 135, rubber),
        (518, 132, rubber),
        (516, 128, black),
        (516, 125, black),
        (516, 121, rubber),
        (516, 85, rubber),
        (517, 82, rubber),
        (518, 80, edge),
        (518, 76, black),
        (518, 64, edge),
        (519, 59, rubber),
        (522, 56, edge),
        (524, 53, edge),
        (524, 49, black),
        (523, 47, steel),
        (523, 44, chrome),
        (525, 41, steel),
        (525, 37, black),
        (526, 34, black),
        (530, 33, steel),
        (541, 33, steel),
        (544, 30, black),
        (544, 26, steel),
        (546, 24, chrome),
        (560, 24, chrome),
        (561, 24, steel),
        (562, 24, steel),
        (563, 24, chrome),
        (582, 24, chrome),
        (585, 22, steel),
        (585, 20, steel),
        (584, 19, black),
        (584, 13, edge),
        (584, 11, orange),
        (584, 9, orange),
        (584, 7, black),
        (584, 0, black),
    ]
    section = [(-x, r, c) for x, r, c in section[1:][::-1]] + section
    # The short bar keeps the end of the weight plates in view in the rear detail shot.
    n = 72
    a = np.arange(n) * (2 * np.pi / n)
    rings = (
        np.concatenate(
            [np.stack([np.full_like(a, x), r * np.cos(a), r * np.sin(a)], 1) for x, r, c in section]
        )
        * 0.001
    )
    cols = np.repeat([c for x, r, c in section], n, 0)
    j = np.arange(len(rings) - n)
    k = j + 1 - n * (j % n == n - 1)
    faces = np.vstack((np.column_stack([j, k, j + n]), np.column_stack([k, k + n, j + n])))
    faces[faces < n] = 0
    faces[faces >= len(rings) - n] = len(rings) - 1
    faces = faces[
        (faces[:, 0] != faces[:, 1]) & (faces[:, 1] != faces[:, 2]) & (faces[:, 2] != faces[:, 0])
    ]
    keep = np.r_[0, n : len(rings) - n, len(rings) - 1]
    return rings[keep], np.searchsorted(keep, faces).astype(np.int32), cols[keep]


class Strength(Action):
    def __init__(self, sex, exercise):
        self.exercise = exercise
        self.sex = sex
        self.count = 96
        b = self.b = Body(sex)
        self.rig = Bound(b)
        self.c = Curl(b)
        self.row = exercise == "bent-over-row"
        assert exercise in ["lateral-raise", "bent-over-row"]
        if self.row:
            self.gear, F, C = profile()
        else:
            self.gear, F, C = self.c.bell, self.c.faces, self.c.colors
        self.faces = np.vstack((self.rig.faces, F + len(b.v) + len(self.rig.head)))
        self.colors = np.vstack((self.palette(exercise), C))
        self.bind()

    def bind(self):
        b = self.b
        s = self.rig.scale
        fem = b.sex == "female"
        v = b.v
        rests = np.vstack([v, self.rig.head])
        # The thigh and shin rotate around the anatomical hip and knee.
        # The heels and balls of the feet stay planted throughout.
        hip = s * np.array([0, 0.864, 0.012])
        knee = s * np.array([0, 0.444, -0.003])
        ankle = s * np.array([0, 0.080, -0.018])
        w = self.rig.w.toarray()
        wthigh = w[:, 62:68].sum(1)
        wshin = w[:, 68:72].sum(1)
        wfeet = w[:, 72:76].sum(1)
        self.trunk = rot(X, 59 if self.row else 0.0)
        thigh = rot(X, -27 if self.row else 0.0)
        shin = rot(X, 8 if self.row else 0.0)
        kneef = knee + shin @ (knee - ankle) - (knee - ankle)
        hipf = kneef + thigh @ (hip - knee)
        self.hip = hip
        self.hipf = hipf
        r = (rests - hip) @ self.trunk.T + hipf
        leg = wthigh + wshin + wfeet
        # Broad gluteal transition follows the direction of the hip crease.
        wy = (v[:, 1] - hip[1]) / s
        mid = _smooth(0.13, -0.12, wy)
        lower = np.clip(0.75 * _smooth(0.145, 0.029, np.abs(wy)), 0, 1)
        leg = leg * (1 - lower) + mid * lower
        # Use angular skinning at the hip to avoid pinching the proximal thigh.
        if self.row:
            ang = DEG * (59.0 - 86 * leg)
            thigh_pose = arc(v - hip, X, ang) + hipf
            shank_pose = (v - ankle) @ shin.T + ankle
            combined = thigh_pose + (shank_pose - thigh_pose) * (wshin + wfeet)[:, None]
            r[: len(v)] = combined + (v - combined) * wfeet[:, None]
        spread = (0.057 if fem else 0.074) * s
        r[: len(v), 0] += spread * np.sign(v[:, 0]) * _smooth(hip[1], ankle[1], v[:, 1]) * leg
        neck = s * np.array([0, 1.465, -0.023])
        ndir = (neck - hip) @ self.trunk.T + hipf
        headrot = rot(X, -3.5 if self.row else 2.0)
        hwt = _smooth(1.405, 1.525, rests[:, 1] / s) * _smooth(0.14, 0.085, np.abs(rests[:, 0]))
        r += ((r - ndir) @ headrot.T - (r - ndir)) * hwt[:, None]
        self.base = r
        self.shoulder = np.array([0.155, 1.326, -0.029] if fem else [0.176, 1.377, -0.033])
        self.S = (self.shoulder - hip) @ self.trunk.T + hipf
        self.L = np.linalg.norm(self.c.elbow - self.shoulder)
        self.part = []
        for idx, mir, points, local, weights, p, dy in self.c.parts:
            side = v[:, 0] * mir[0] > 0
            # Imported skinning weights attach the shoulder girdle, chest,
            # scapula, clavicle and lat insertions to the rotating humerus.
            arm = w[:, 14:62].sum(1)
            scap = w[:, 10:14].sum(1)
            arm[idx] = 1
            active = np.where(side & ((arm + scap) > 0.0002))[0]
            shoulder_weight = np.clip(arm[active], 0, 1)
            scap_weight = np.clip(arm[active] + scap[active], 0, 1)
            self.part.append(
                (idx, mir, points, local, weights, p, dy, active, shoulder_weight, scap_weight)
            )

    def drives(self, t):
        if self.row:
            # Pull from below the shoulder to the upper abdomen. Preserve
            # the grip width exactly; flex the elbow without torso recoil.
            shift = self.trunk @ np.array([-0.006 * t, 0.002 * t, 0.011 - 0.027 * t])
            pitch = (2.0 + (89.0 if self.c.female else 84.25) * t) * DEG
            up = _normalized(np.array([0.185 + 0.124 * t, -np.cos(pitch), -np.sin(pitch)]))
            E = self.S + shift + self.L * up
            hx = 0.252 if self.c.female else 0.271
            d = (hx - E[0] + self.c.center[0]) / self.c.center[1]
            tilt = DEG * (2 + 33 * t + 4 * np.sin(np.pi * t))
            arm = np.array([d, -np.sqrt(1 - d * d) * np.cos(tilt), np.sqrt(1 - d * d) * np.sin(tilt)])
            width = -X
        else:
            # ACE lateral raise: maintain a soft elbow, then gently turn
            # the front edge up only as the upper arm crosses 60–70 degrees.
            shift = np.array([-0.003, 0.006, 0.003]) * t
            start = 14.5 if self.c.female else 13.0
            degrees = start + (89.5 - start) * t
            spread = degrees * DEG
            forward = (4.0 + 8.0 * t) * DEG
            up = np.array(
                [np.sin(spread) * np.cos(forward), -np.cos(spread), np.sin(spread) * np.sin(forward)]
            )
            E = self.S + shift + self.L * up
            # Keep the elbow above the hand. Build a level neutral handle
            # from the forearm frame before applying the late upward roll.
            fore = spread - (4 - 2.5 * t) * DEG
            yaw = forward + (5 + 3 * t) * DEG
            arm = np.array([np.sin(fore) * np.cos(yaw), -np.cos(fore), np.sin(fore) * np.sin(yaw)])
            width = rot(arm, -5 * _smooth(63.0, 89.5, degrees)) @ _normalized(np.cross(arm, Y))
        width = _normalized(width - arm * (arm @ width))
        frame = np.array([width, arm, np.cross(arm, width)])
        return shift, up, E, frame

    def pose(self, k):
        u = (1 - np.cos(2 * np.pi * k / self.count)) * 0.5
        t = 0.45 * u * u * (3 - 2 * u) + 0.55 * u
        shift, up, E, frame = self.drives(t)
        body = self.base.copy()
        # Rotate the upper arm from its source A pose, weighting the humeral
        # head and the clavicle from the transferred human-muscle-rig skin.
        rise = aim(self.trunk @ (self.c.elbow - self.shoulder), up)
        rise = rot(up, 27 if self.row else 12) @ rise
        a = Rotation.from_matrix(rise).as_rotvec()
        axis = _normalized(a)
        angle = np.linalg.norm(a)
        upper = rise @ self.trunk
        distal = frame[1]
        locframe = self.c.rest @ upper.T
        bend = aim(locframe[1], distal)
        baseline = bend @ locframe[0]
        twist = np.arctan2(distal @ np.cross(baseline, frame[0]), baseline @ frame[0])
        if twist < 0 and self.row:
            twist += 2 * np.pi
        phi = Rotation.from_matrix(bend).as_rotvec()
        jointaxis = _normalized(phi)
        self.contacts = []
        gears = []
        for idx, mir, orig, local, w, p, dy, sel, hum, scap in self.part:
            # A smaller shoulder rotation follows the upward movement of
            # the scapula. The section facing the neck stays in place.
            a0 = body[sel] * mir - self.S
            ar = hum + 0.205 * t * (scap - hum) if not self.row else hum
            shoulder_blend = arc(a0, axis, angle * ar) + self.S + shift * scap[:, None]
            body[sel] = shoulder_blend * mir
            arm = (orig - self.c.elbow) @ upper.T
            if self.row:
                belly = (
                    np.exp(-(((dy - 0.14) / 0.085) ** 2))
                    * _smooth(0.028, 0.08, dy)
                    * ((p >= 104) & (p <= 107))
                    * t
                )
                arm += belly[:, None] * (
                    0.005 * upper[:, 2] + (0.130 * (0.151 - dy))[:, None] * upper[:, 1]
                )
            bent = arc(arm, jointaxis, w * np.linalg.norm(phi))
            # Pronation builds progressively between the proximal radius
            # and the wrist instead of spinning the elbow through 180°.
            strength = np.clip((local[:, 1] + 0.036) / (0.036 + self.c.length * 0.925), 0, 1)
            bent = arc(bent, distal, twist * strength)
            hand = local[:, 1] > self.c.length * 0.925
            bent[hand] = local[hand] @ frame
            body[idx] = (E + bent) * mir
            center = E + self.c.center @ frame
            self.contacts.append(center * mir)
            if not self.row:
                gears.append((center + self.gear @ frame) * mir)
        if self.row:
            gears.append(self.gear + np.mean(self.contacts, axis=0))
        out = np.vstack([body, *gears])
        out[:, 1] -= body[: len(self.b.v)][self.rig.feet, 1].min()
        return out
