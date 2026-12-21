"""45 degree leg press, measured carriage, flat soles and two-link knee solve."""

import numpy as np
from actions import Action
from curl import Curl, _smooth, _normalized
from fitdata import Body
from gear import transform
from motion import Bound
from strength import X, Y, Z, rot, arc, aim, DEG


def hands(b, scale, posed, weights, hip, root, trunk, grip, hand, flare):
    """Align both arms to a symmetric pair of handles with fixed wrist positions."""
    c = Curl(b)
    shoulder = np.array([0.155, 1.326, -0.029] if c.female else [0.176, 1.377, -0.033])
    start = root + scale * trunk @ (shoulder - hip)
    wrist = grip - scale * (c.center - c.length * Y) @ hand
    fore_len = c.length * scale
    hum_len = np.linalg.norm(shoulder - c.elbow) * scale
    dist = np.linalg.norm(wrist - start)
    line = (wrist - start) / dist
    pole = _normalized(flare - (flare @ line) * line)
    reach = start + max(0.0, dist - hum_len - fore_len + 0.006) * line
    dist = np.linalg.norm(wrist - reach)
    along = (hum_len**2 - fore_len**2 + dist**2) / (2 * dist)
    elbow = reach + along * line + np.sqrt(max(0, hum_len**2 - along**2)) * pole
    rise = aim(trunk @ (c.elbow - shoulder), elbow - reach)
    fore = hand @ aim(hand[1], wrist - elbow).T
    turn = rise @ trunk
    for idx, mir, orig, local, blend, _, _ in c.parts:
        sel = np.flatnonzero((b.v[:, 0] * mir[0] > 0) & (weights[:, 10:62].sum(1) > 0.0002))
        arm = weights[sel, 14:62].sum(1)
        girdle = weights[sel, 10:62].sum(1)
        p = posed[sel] * mir
        p += ((p - start) @ rise.T - (p - start)) * arm[:, None]
        p += (reach - start) * girdle[:, None]
        posed[sel] = p * mir
        upper = reach + scale * (orig - shoulder) @ turn.T
        lower = elbow + scale * local @ fore
        fingers = grip + scale * (local - c.center) @ hand
        lower += (fingers - lower) * _smooth(c.length * 0.81, c.length + 0.02, local[:, 1])[:, None]
        posed[idx] = (upper + (lower - upper) * blend[:, None]) * mir
    return reach, elbow, wrist


class LegPress(Action):
    exercise = "leg-press"
    flip = np.array([-1.0, 1.0, -1.0])
    track = (Y + Z) / np.sqrt(2)
    cross = (Y - Z) / np.sqrt(2)
    sled = np.array([0.0, 1.069, 0.392039])
    pivot = np.array([0.0, 0.255, -0.772961])
    plate = np.array([0.0, 0.884, 0.207039])
    incline = 23.0
    panel = rot(X, -135 + incline)
    platform = plate + 0.185 * cross
    hip = np.array([0.0, 0.397, -0.584])

    def __init__(self, sex):
        self.sex = sex
        self.b = b = Body(sex)
        self.rig = Bound(b)
        self.faces = self.rig.faces
        self.colors = self.palette(self.exercise)
        self.h = h = self.rig.scale
        self.s = s = 1.015 if sex == "male" else 1.035
        self.H = h * np.array([0, 0.865, -0.019])
        self.K = h * np.array([0, 0.444, -0.028])
        self.A = h * np.array([0, 0.080, -0.018])
        self.femur = s * np.linalg.norm(self.H - self.K)
        self.tibia = s * np.linalg.norm(self.A - self.K)
        rest = np.vstack([b.v, self.rig.head])
        trunk = rot(X, -30)
        base = self.hip + s * (rest - self.H) @ trunk.T
        w = self.rig.w.toarray()
        self.arm = hands(
            b,
            s,
            base,
            w,
            self.H,
            self.hip,
            trunk,
            np.array([0.251, 0.362, -0.569]),
            np.array([Z, -Y, -X]) @ rot(X, -6.17).T,
            X - 0.7 * Z,
        )
        n = trunk @ Z
        # Fit the shoulder blades and occiput to their respective cushions.
        u = rest[:, 1] / h
        for low, high, depth in [(1.20, 1.40, 0.137), (1.53, 1.73, 0.129)]:
            selected = (u > low) & (u < high) & (abs(rest[:, 0]) < 0.128)
            gap = ((base[selected] - self.pivot) @ n).min() - depth
            base -= (gap * _smooth(low - 0.1, low, u) * _smooth(high + 0.125, high, u))[:, None] * n
        self.base = base
        self.v = b.v
        # Fit the sole envelope to tread ridges from heel through the ball.
        self.flat_foot = self.v.copy()
        self.flat_foot[:, 1] -= (
            0.004 * _smooth(0.08, 0.0, self.v[:, 2]) * _smooth(0.068, 0.018, self.v[:, 1])
        )
        self.lower = w[:, 62:].sum(1)
        delta = (self.v[:, 1] - self.H[1]) / h
        blend = 0.75 * _smooth(0.155, 0.026, abs(delta))
        self.lower = (1 - blend) * self.lower + blend * _smooth(0.125, -0.12, delta)
        self.shin = w[:, 68:].sum(1)
        self.foot = np.maximum(w[:, 72:].sum(1), _smooth(0.15, 0.108, u[: len(self.v)]))
        self.ankle_home = (
            self.platform + (0.039 + 0.08 * h * s + 0.0044) * self.panel[:, 1] + 0.026 * self.panel[:, 2]
        )
        self.stance = 0.067 * np.sign(self.v[:, 0]) * _smooth(0.875, 0.46, self.v[:, 1] / h) * self.lower

    def joints(self, t):
        alpha = np.deg2rad(167.0 - 66.0 * t)
        length = np.sqrt(self.femur**2 + self.tibia**2 - 2 * self.femur * self.tibia * np.cos(alpha))
        q = self.ankle_home - self.hip
        excursion = np.sqrt(length**2 - (q @ self.cross) ** 2) - q @ self.track
        ankle = self.ankle_home + self.track * excursion
        axis = (ankle - self.hip) / length
        pole = np.array([0.0, axis[2], -axis[1]])
        along = (self.femur**2 - self.tibia**2 + length**2) / (2 * length)
        knee = self.hip + axis * along + pole * np.sqrt(self.femur**2 - along**2)
        return self.hip, knee, ankle, excursion

    def pose(self, t):
        hip, knee, ankle, _ = self.joints(t)

        def angle(a, b):
            r = np.arctan2(a[1] * b[2] - a[2] * b[1], a @ b)
            return r - 2 * np.pi if r > np.pi * 0.86 else r

        fem = angle(self.K - self.H, knee - hip)
        tib = angle(self.A - self.K, ankle - knee)
        leg = arc(self.s * (self.v - self.H), X, -30 * DEG + (fem + 30 * DEG) * self.lower) + hip
        shin = arc(self.s * (self.v - self.K), X, fem + (tib - fem) * self.shin) + knee
        leg += (shin - leg) * _smooth(0.66, 0.53, self.v[:, 1] / self.h)[:, None]
        feet = (
            arc(
                self.s * (self.flat_foot - self.A),
                X,
                tib + ((-135 + self.incline) * DEG - tib) * self.foot,
            )
            + ankle
        )
        leg += (feet - leg) * _smooth(0.25, 0.17, self.v[:, 1] / self.h)[:, None]
        leg[:, 0] += self.stance
        base = self.base.copy()
        sel = self.lower > 0
        base[: len(self.v)][sel] = leg[sel]
        x, y, z = base.T
        bottom = 0.264 + 0.044 / np.cos(12 * DEG) + np.tan(12 * DEG) * (z + 0.541)
        y += (
            np.maximum(bottom - 0.002 - y, 0)
            * _smooth(0.24, 0.19, abs(x))
            * _smooth(-0.83, -0.75, z)
            * _smooth(-0.30, -0.35, z)
        )
        return base * self.flip

    def warp_part(self, key, vertices, t):
        if key != "sled":
            return vertices
        # Adjust the tread rake and support channels, leaving rail bushings unchanged.
        p = vertices * self.flip
        gap = p @ self.track
        attach = _smooth(-0.067, -0.177, gap) * _smooth(0.39, 0.35, abs(p[:, 0]))
        diff = (
            (p + self.sled - self.plate) @ (rot(X, self.incline) - np.eye(3)).T
            + self.platform
            - self.plate
        )
        return vertices + (attach[:, None] * diff) * self.flip

    def equipment(self, t):
        return dict(
            base=np.eye(4),
            backrest=transform(position=self.pivot * self.flip),
            sled=transform(position=(self.sled + self.joints(t)[3] * self.track) * self.flip),
        )
