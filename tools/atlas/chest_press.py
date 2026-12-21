"""Seated horizontal press constrained to a pair of low-pivot levers, in metres."""

import numpy as np
from scipy.optimize import brentq

from curl import _normalized, _smooth
from gear import transform
from pulldown import Pulldown
from strength import X, Y, Z, DEG, rot, arc


class PressRig(Pulldown):
    """Reuse the symmetric arm skinner with a front-facing thorax and independent hand IK."""

    face_tower = np.ones(3)

    def bind_arms(self, weights, shoulder_world):
        b, c, h = self.b, self.c, self.rig.scale
        self.shoulder = np.array([0.155, 1.326, -0.029] if c.female else [0.176, 1.377, -0.033])
        self.socket = shoulder_world(self.shoulder)
        self.arm_length = self.s * np.linalg.norm(c.elbow - self.shoulder)
        self.grip_length = self.s * np.linalg.norm(c.center)
        self.parts = []
        for idx, mir, orig, local, flex, _, _ in c.parts:
            sel = np.flatnonzero((b.v[:, 0] * mir[0] > 0) & (weights[:, 10:62].sum(1) > 0.0002))
            hum = weights[sel, 14:62].sum(1)
            girdle = weights[sel, 10:62].sum(1)
            # Stabilize the rib-side ends of muscle fibres as the shoulder rotates.
            costal = np.char.startswith(b.key[sel], "pectoralis") | (b.key[sel] == "latissimus_dorsi")
            hum[costal] *= _smooth(0.075, 0.152, np.abs(b.v[sel[costal], 0]) / h)
            girdle[costal] = np.minimum(girdle[costal], hum[costal] + 0.08)
            self.parts.append((idx, mir, orig, local, flex, sel, hum, girdle))

    def solve(self, shoulder, goal, pole, width):
        d = goal - shoulder
        u = _normalized(d)
        bend_dir = _normalized(pole - u * (pole @ u))
        along = (self.arm_length**2 - self.grip_length**2 + d @ d) / (2 * np.linalg.norm(d))
        assert 0 < along < self.arm_length
        elbow = shoulder + along * u + np.sqrt(self.arm_length**2 - along**2) * bend_dir
        distal = _normalized(goal - elbow)
        side = _normalized(np.cross(distal, width))
        hand = np.array([width, np.cross(width, side), side])
        wrist = goal - self.s * (self.c.center - Y * self.c.length) @ hand
        return shoulder, elbow, wrist, goal, hand


class ChestPress(PressRig):
    exercise = "chest-press"
    origin = np.array([0.235318, 0.0, -0.0795])
    pivot = np.array([0.421, 0.224, 0.356])
    grip = np.array([0.325, 1.004, 0.247])

    def _bind(self):
        b, h = self.b, self.rig.scale
        self.s = s = 1.04 if self.c.female else 1.025
        self.seat_drop = 0.064 if self.c.female else 0.070
        top = 0.534 - self.seat_drop
        v = b.v
        weights = self.rig.w.toarray()
        hip = h * np.array([0.0, 0.865, -0.019])
        knee = h * np.array([0.0, 0.444, -0.028])
        self.trunk = rot(X, -12)
        self.hip = np.array([0.0, top + 0.092, 0.112])
        rest = np.vstack([v, self.rig.head])
        posed = s * (rest - hip) @ self.trunk.T + self.hip
        # Adjust the backrest contact along the normal of the inclined pad.
        normal = self.trunk @ Z
        thorax = (v[:, 1] > 1.21 * h) & (v[:, 1] < 1.33 * h) & (abs(v[:, 0]) < 0.135)
        rear = ((posed[: len(v)][thorax] - [0, 0.46, -0.034]) @ normal).min()
        offset = normal * (0.049 - rear)
        self.hip += offset
        posed += offset
        neck = self.hip + s * self.trunk @ ([0, 1.465 * h, -0.023 * h] - hip)
        head = _smooth(1.39, 1.525, rest[:, 1] / h) * _smooth(0.14, 0.085, abs(rest[:, 0]))
        posed = arc(posed - neck, X, DEG * 5 * head) + neck
        face = ((posed[len(v) :] - [0, 0.46, -0.034]) @ normal).min()
        posed += (0.049 - face) * head[:, None] * normal
        # Pelvic tilt fades across the gluteal fold, then bend both knees so feet
        # are planted ahead of the seat without touching the transverse frame.
        pitch = -78.0
        final_knee = self.hip + s * rot(X, pitch) @ (knee - hip)
        lower = weights[:, 62:].sum(1)
        dy = (v[:, 1] - hip[1]) / h
        blend = 0.75 * _smooth(0.155, 0.025, abs(dy))
        lower = (1 - blend) * lower + blend * _smooth(0.125, -0.120, dy)
        legs = s * arc(v - hip, X, DEG * (-12 + (pitch + 12) * lower)) + self.hip
        shin = weights[:, 68:].sum(1)
        legs = arc(legs - final_knee, X, -DEG * pitch * shin) + final_knee
        legs[:, 0] += 0.066 * np.sign(v[:, 0]) * _smooth(0.88 * h, 0.443 * h, v[:, 1]) * lower
        legs[:, 1] -= (legs[:, 1].min() - 0.007) * _smooth(0.44 * h, 0.09 * h, v[:, 1])
        legs[:, 2] += 0.035 * _smooth(0.44 * h, 0.09 * h, v[:, 1])
        seat = _smooth(0.21, 0.15, abs(legs[:, 0])) * _smooth(0.463, 0.387, legs[:, 2])
        legs[:, 1] += np.maximum(0, top - 0.003 - legs[:, 1]) * seat
        # Gently compress the lowest part of the back cushion.
        gap = (legs - [0, 0.46, -0.034]) @ normal
        legs += np.maximum(0, 0.048 - gap)[:, None] * normal * _smooth(0.48, 0.59, legs[:, 1])[:, None]
        posed[: len(v)] = legs
        self.base = posed
        self.bind_arms(weights, lambda p: self.hip + s * self.trunk @ (p - hip))
        self.start = 5.5
        # Solve the hard stop separately for each physique. Leave a soft elbow.
        reach = np.sqrt(
            self.arm_length**2
            + self.grip_length**2
            + 2 * self.arm_length * self.grip_length * np.cos(16 * DEG)
        )
        self.end = brentq(
            lambda a: np.linalg.norm(self._goal(a) - self._shoulder(1)) - reach, self.start, 50
        )

    def _goal(self, degrees):
        return self.pivot + rot(X, degrees) @ (self.grip - self.pivot)

    def _shoulder(self, k):
        return self.socket + np.array([-0.006, 0, 0.012]) * k

    def joints(self, k):
        goal = self._goal(self.start + (self.end - self.start) * k)
        return self.solve(self._shoulder(k), goal, (0.68 + 0.36 * k**2) * X - Y - 0.12 * Z, -X)

    def pose(self, k):
        return super().pose(k) + self.origin

    def _lift(self, k):
        return 0.105 * DEG * (self.end - self.start) * k

    def equipment(self, k):
        turn = rot(X, self.start + (self.end - self.start) * k)
        return dict(
            base=np.eye(4),
            seat_carriage=transform(position=self.origin + [0, 0.337 - self.seat_drop, 0.232]),
            weights=transform(position=self.origin + [-0.744, 0.639 + self._lift(k), -0.164]),
            press_arm_R=transform(turn, self.origin + self.pivot),
            press_arm_L=transform(turn, self.origin + self.pivot * [-1, 1, 1]),
        )

    def warp_part(self, key, vertices, k):
        if key != "base":
            return vertices
        v = vertices.copy()
        x, y, z = (vertices - self.origin).T
        cable = (abs(x + 0.744) < 0.005) & (abs(y - 0.905) < 0.005) & (abs(z + 0.164) < 0.005)
        v[cable, 1] += self._lift(k)
        return v
