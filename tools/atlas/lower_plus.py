"""Selectorized and plate-loaded lower body rigs in metric, Y-up coordinates."""

import numpy as np
from actions import Action
from fitdata import Body
from motion import Bound
from gear import Equipment, transform
from leg_extension import LegExtension
from leg_press import hands
from strength import X, Y, DEG, rot, arc, _smooth, _normalized


class Seated(LegExtension):
    """Retain the fitted chair's trunk, neutral gaze, pelvis and hand sockets."""

    plant_feet = False
    origin = np.zeros(3)

    def __init__(self, sex):
        self.sex = sex
        self.b = Body(sex)
        self.rig = Bound(self.b)
        self.size = 1.02 if sex == "female" else 1.03
        self.back_offset = 0.051 if sex == "female" else 0.018
        self._bind()
        self.machine = Equipment(self.slug, warp=self.warp_part)
        self.items = [self.machine]
        self.offset = self.machine.bind["back_slider"][:3, 3] - np.array([0, 0.409, -0.406])
        self.mask = (self.b.v[:, 1] / self.rig.scale < 0.33) & (self.b.v[:, 1] / self.rig.scale > 0.132)

    def bent(self, angle):
        v = self.base.copy()
        i = self.active
        v[i] = arc(v[i] - self.knee, X, self.shin[i] * angle) + self.knee
        return v

    def warp_part(self, key, p, t):
        # The terminal of the short vertical cable follows the selected plates.
        if key != "base":
            return p
        x, y, z = (p - self.offset).T
        v = p.copy()
        v[(abs(x + 0.534) < 0.006) & (abs(z + 0.322) < 0.006) & (abs(y - 0.862) < 0.006), 1] += 0.183 * t
        return v

    def equipment(self, t):
        m = {k: v.copy() for k, v in self.machine.bind.items()}
        m["selector"][1, 3] += 0.183 * t
        m["back_slider"][2, 3] += self.back_offset
        return m


class SeatedLegCurl(Seated):
    slug = exercise = "seated-leg-curl"
    arm = np.array([0.0, -0.139, 0.304])

    def __init__(self, sex):
        super().__init__(sex)
        # The thigh restraint hinged above the knee follows the user's femur size.
        leg = (
            (abs(self.b.v[:, 0]) < 0.184)
            & (self.b.v[:, 1] / self.rig.scale > 0.48)
            & (self.b.v[:, 1] / self.rig.scale < 0.75)
        )
        j = self.base[: len(leg)][leg, 1:] - [0.788, 0.079]
        self.lock_depth = 0.069 - np.linalg.norm(j, axis=1).min()

    def pose(self, t):
        return self.bent(DEG * (11 + 85 * t)) + self.offset

    def equipment(self, t):
        m = super().equipment(t)
        m["thigh_lock"][1, 3] += self.lock_depth
        # Roller circle tangent to the actual posterior shin, not a stick-bone proxy.
        r = self.bent(DEG * (11 + 85 * t))[: len(self.mask)][self.mask, 1:] - self.knee[1:]
        length = np.linalg.norm(self.arm)
        dist = np.linalg.norm(r, axis=1)
        cosines = (dist * dist + length * length - 0.081**2) / (2 * dist * length)
        phase = np.arctan2(-r[:, 0], r[:, 1]) + np.arccos(np.clip(cosines, -1.0, 1.0))
        turn = phase[cosines < 1].max() - np.arctan2(-self.arm[1], self.arm[2])
        m["roller_arm"][:3, :3] = rot(X, turn / DEG)
        return m


class Abduction(Seated):
    exercise = "hip-abduction"
    slug = "hip-combo"
    adduct = False

    def __init__(self, sex):
        super().__init__(sex)
        self.rest = self.bent(DEG * 83)
        v = self.b.v
        h = v[:, 1] / self.rig.scale
        self.swing_mask = _smooth(0.89, 0.635, h) * _smooth(0.19, 0.16, np.abs(v[:, 0]))
        self.swing_mask = np.maximum(self.swing_mask, _smooth(0.62, 0.53, h))
        self.sides = []
        for s, name in [(-1, "L"), (1, "R")]:
            idx = np.flatnonzero((v[:, 0] * s > 0) & (self.swing_mask > 0))
            thigh = self.rest[: len(v)][
                (v[:, 0] * s > 0) & (h < 0.59) & (h > 0.451) & (np.abs(v[:, 0]) < 0.18)
            ]
            knee = thigh[abs(thigh[:, 2] - 0.175) < 0.057]
            foot = self.rest[: len(v)][(v[:, 0] * s > 0) & (h < 0.115)]
            self.deck = foot[:, 1].min() - 0.009
            # Centre the reversible pad within a millimetre of the thigh envelope.
            if self.adduct:
                pos = min(s * knee[:, 0]) - 0.0285 + 0.001
            else:
                pos = max(s * knee[:, 0]) + 0.0285 - 0.001
            self.sides.append((s, name, idx, pos))

    def angle(self, t):
        return 10 + 25 * (1 - t) if self.adduct else 1 + 32 * t

    def pose(self, t):
        out = self.rest.copy()
        for s, name, idx, pos in self.sides:
            pivot = np.array([0.088 * s, 0.37, -0.2])
            out[idx] = pivot + arc(
                self.rest[idx] - pivot, Y, DEG * s * self.angle(t) * self.swing_mask[idx]
            )
        return out + self.offset

    def warp_part(self, key, p, t):
        if key.startswith("swing"):
            v = p.copy()
            v[:, 1] += (self.deck - 0.2055) * _smooth(-0.051, -0.144, p[:, 1])
            return v
        return super().warp_part(key, p, t)

    def equipment(self, t):
        m = super().equipment(t)
        for s, name, idx, pos in self.sides:
            pivot = m["swing_" + name][:3, 3]
            turn = rot(Y, self.angle(t) * s)
            m["swing_" + name][:3, :3] = turn
            point = self.offset + np.array([s * (pos + (0.076 if self.adduct else -0.076)), 0.391, 0.175])
            m["pad_" + name] = transform(
                turn @ rot(Y, 180 if self.adduct else 0), pivot + turn @ (point - pivot)
            )
        return m


class Adduction(Abduction):
    exercise = "hip-adduction"
    adduct = True


class CalfRaise(Action):
    exercise = "seated-calf-raise"
    plant_feet = False

    def __init__(self, sex):
        self.b = b = Body(sex)
        self.sex = sex
        self.rig = Bound(b)
        self.machine = Equipment(self.exercise)
        self.items = [self.machine]
        self.offset = self.machine.bind["lever"][:3, 3] - [0, 0.325, -0.478]
        self.lever = np.array([0.0, 0.325, -0.478])
        self.pad = np.array([0.129, 0.713, 0.139])
        self.grip = np.array([0.135, 0.896, 0.224])
        s = self.rig.scale
        self.scale = 1.023 if sex == "male" else 1.042
        self.hip = s * np.array([0.0, 0.865, -0.019])
        self.knee = s * np.array([0.0, 0.444, -0.028])
        self.ankle = s * np.array([0.0, 0.080, -0.018])
        self.root = np.array([0.0, 0.643, -0.208])
        self.ball = np.array([0.0, 0.191, 0.337])
        self.footref = np.array([0.0, 0.0, 0.084 * s])
        self.shank = self.scale * np.linalg.norm(self.knee - self.ankle)
        self.femur = self.scale * np.linalg.norm(self.hip - self.knee)
        self.trunk = rot(X, 8)
        self.source = np.vstack([b.v, self.rig.head])
        self.w = self.rig.w.toarray()
        self.lower = self.w[:, 62:].sum(1)
        self.shin = self.w[:, 68:].sum(1)
        self.toe = self.w[:, 72:].sum(1)
        wy = (b.v[:, 1] - self.hip[1]) / s
        blend = 0.76 * _smooth(0.155, 0.025, np.abs(wy))
        self.lower = (1 - blend) * self.lower + blend * _smooth(0.125, -0.120, wy)
        self.thigh = (b.v[:, 1] / s > 0.472) & (b.v[:, 1] / s < 0.655) & (abs(b.v[:, 0]) < 0.18)

    def lift(self, t):
        # Ground the slightly rounded forefoot shell throughout plantar flexion.
        return -0.004 + 0.002 * t + (0.019 if self.sex == "male" else 0.017) * t * t

    def joints(self, t):
        foot = rot(X, -3.0 + 35 * t)
        ankle = self.ball + self.scale * foot @ (self.ankle - self.footref) + self.lift(t) * Y
        delta = ankle - self.root
        dist = np.linalg.norm(delta)
        along = (self.femur**2 - self.shank**2 + dist**2) / (2.0 * dist)
        knee = (
            self.root
            + along * delta / dist
            + np.sqrt(self.femur**2 - along**2) * np.cross(delta / dist, X)
        )
        return foot, ankle, knee

    def lower_body(self, t):
        v = self.b.v
        foot, ankle, knee = self.joints(t)

        def pitch(a):
            return np.arctan2(-a[2], -a[1])

        f = pitch(knee - self.root) - pitch(self.knee - self.hip)
        g = pitch(ankle - knee) - pitch(self.ankle - self.knee)
        v0 = self.root + self.scale * arc(v - self.hip, X, 8 * DEG + (f - 8 * DEG) * self.lower)
        v1 = knee + self.scale * (v - self.knee) @ rot(X, g / DEG).T
        v2 = self.ball + self.lift(t) * Y + self.scale * (v - self.footref) @ foot.T
        v1 += (v2 - v1) * self.toe[:, None]
        v0 += (v1 - v0) * self.shin[:, None]
        v0[:, 0] += 0.042 * np.sign(v[:, 0]) * _smooth(0.89, 0.467, v[:, 1] / self.rig.scale) * self.lower
        # Sit on the horizontal cushion.
        v0[:, 1] = np.maximum(v0[:, 1], 0.554 * _smooth(-0.02, -0.08, v0[:, 2]))
        return v0

    def lever_angle(self, body):
        thigh = body[self.thigh] - self.lever
        theta = 0.0
        for _ in range(5):
            local = thigh @ rot(X, theta) + self.lever
            inside = (abs(local[:, 2] - 0.139) < 0.069) & (abs(local[:, 0]) < 0.19)
            theta += (0.7115 - local[inside, 1].max()) / (0.617 * DEG)
        return theta

    def pose(self, t):
        low = self.lower_body(t)
        theta = self.lever_angle(low)
        grip = self.lever + rot(X, theta) @ (self.grip - self.lever)
        body = self.root + self.scale * (self.source - self.hip) @ self.trunk.T
        body[: len(low)] = low
        tangent = -X
        fore = _normalized(np.array([0.0, -0.20, 1.0]))
        frame = np.array([tangent, fore, np.cross(fore, tangent)]) @ rot(X, theta).T
        hands(
            self.b, self.scale, body, self.w, self.hip, self.root, self.trunk, grip, frame, 0.35 * X - Y
        )
        return body + self.offset

    def equipment(self, t):
        m = {k: v.copy() for k, v in self.machine.bind.items()}
        m["lever"][:3, :3] = rot(X, self.lever_angle(self.lower_body(t)))
        m["stop"][:3, :3] = rot(X, 26)
        return m


LESSONS = {
    "hip-abduction": (Abduction, (4.0, 30, 22, 12)),
    "hip-adduction": (Adduction, (4.0, 36, 23, 12)),
    "seated-leg-curl": (SeatedLegCurl, (4.0, 48, 16, 13)),
    "seated-calf-raise": (CalfRaise, (3.7, 56, 18, 11)),
}
