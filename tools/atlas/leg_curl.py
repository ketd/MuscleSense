"""Prone hamstring curl with the knees at the bearing axis; metres, Y up."""

import numpy as np
from actions import Action
from curl import _smooth
from fitdata import Body
from gear import transform
from motion import Bound
from strength import X, Y, Z, rot, arc, DEG
from leg_press import hands


class LegCurl(Action):
    exercise = "leg-curl"
    flip = np.array([-1.0, 1.0, -1.0])
    center = 0.076 * X
    pivot = np.array([0.471, 0.775, 0.339028])
    knee = np.array([0.0, 0.775, -0.339028])
    roller = np.array([0.0, 0.053, 0.399])

    def __init__(self, sex):
        self.sex = sex
        self.b = b = Body(sex)
        self.rig = Bound(b)
        self.faces = self.rig.faces
        self.colors = self.palette(self.exercise)
        h = self.rig.scale
        self.s = s = 1.025 if sex == "male" else 1.042
        self.retract = 0.093 if sex == "male" else 0.102
        v = b.v
        hip = h * np.array([0, 0.865, -0.019])
        kneer = h * np.array([0, 0.444, -0.028])
        thigh = rot(X, 76.0)
        trunk = rot(X, 101.0)
        rest = np.vstack([v, self.rig.head])
        root = self.knee + s * thigh @ (hip - kneer)
        base = root + s * (rest - hip) @ trunk.T
        w = self.rig.w.toarray()
        leg = w[:, 62:].sum(1)
        delta = (v[:, 1] - hip[1]) / h
        blend = 0.75 * _smooth(0.15, 0.02, abs(delta))
        leg = (1 - blend) * leg + blend * _smooth(0.13, -0.12, delta)
        base[: len(v)] = root + arc(s * (v - hip), X, DEG * (101 - 25 * leg))
        base[: len(v), 0] += 0.045 * np.sign(v[:, 0]) * _smooth(0.85, 0.43, v[:, 1] / h) * leg
        self.arm = hands(
            b,
            s,
            base,
            w,
            hip,
            root,
            trunk,
            np.array([0.267, 0.539, 0.773]),
            np.array([Y, Z, -X]) @ rot(X, 30).T,
            0.82 * X - Y,
        )
        self.shin = w[:, 68:].sum(1)
        self.active = np.flatnonzero((self.shin > 0.0001) & (v[:, 1] < 0.61 * h))
        self.tibia = np.flatnonzero((v[:, 1] > 0.125 * h) & (v[:, 1] < 0.32 * h))
        x, y, z = base.T
        # Cushion contact: top of the V is under the front of the hips.
        pad = np.minimum(
            0.712 + 0.046 / np.cos(13 * DEG) + np.tan(13 * DEG) * (z + 0.149),
            0.709 + 0.044 / np.cos(11 * DEG) - np.tan(11 * DEG) * (z - 0.226),
        )
        y += (
            np.maximum(pad - y - 0.002, 0)
            * _smooth(0.223, 0.198, abs(x))
            * _smooth(0.62, 0.59, z)
            * _smooth(-0.326, -0.308, z)
        )
        self.base = base * self.flip + self.center

    def pose(self, t):
        p = self.base.copy()
        idx = self.active
        theta = -DEG * (8.0 + 86.0 * t)
        p[idx] = self.pivot + arc(p[idx] - self.pivot, X, theta * self.shin[idx])
        # Pad compression stays bounded as the posterior calf turns.
        x, y, z = p.T
        foam = 0.712 + 0.046 / np.cos(13 * DEG) - np.tan(13 * DEG) * (z - 0.149)
        y += (
            np.maximum(foam - 0.003 - y, 0)
            * _smooth(0.21, 0.17, abs(x - 0.076))
            * _smooth(0.32, 0.30, z)
            * _smooth(0.06, 0.12, z)
        )
        return p

    def warp_part(self, key, vertices, t):
        x, y, z = vertices.T
        if key == "curl_arm":
            # Use the telescoping section without scaling the soft roller.
            return vertices - self.retract * _smooth(0.055, 0.305, z)[:, None] * Z
        p = vertices.copy()
        shift = _smooth(0.06, 0.176, z) * _smooth(0.18, 0.53, y) * _smooth(0.212, 0.265, abs(x - 0.076))
        p[:, 1] += 0.105 * shift
        grip = _smooth(0.17, 0.233, abs(x - 0.076)) * _smooth(-0.41, -0.481, z) * _smooth(0.29, 0.43, y)
        p[:, 1] -= 0.06 * grip
        if self.sex == "male":
            p[:, 1] += 0.008 * grip * _smooth(-0.714, -0.641, z) * _smooth(0.5, 0.57, y)
        # The selected six top plates and the take-up end of the cable move
        # with the lever. Keep the continuous guide rods and tower stationary.
        block = (x > -0.504) & (x < -0.291) & (abs(z + 0.134) < 0.163) & (y > 0.5575) & (y < 0.895)
        p[block, 1] += 0.124 * 86.0 * DEG * t
        return p

    def equipment(self, t):
        # Circular pad tangent against each sampled posterior calf vertex.
        shin = self.pose(t)[self.tibia, 1:] - self.pivot[1:]
        L = np.linalg.norm(self.roller - self.retract * Z)
        radius = np.linalg.norm(shin, axis=1)
        cosine = (L * L + radius**2 - 0.081**2) / (2 * L * radius)
        tangent = np.arctan2(shin[:, 0], shin[:, 1]) + np.arccos(np.clip(cosine, -1.0, 1.0))
        phase = tangent[cosine < 1].max() - np.arctan2(0.053, 0.399 - self.retract)
        return dict(base=np.eye(4), curl_arm=transform(rot(X, -phase / DEG), self.pivot))
