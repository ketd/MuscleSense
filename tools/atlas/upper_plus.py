"""Upper-body stations. Bind each hand to the same lever frame used by its GLB.
All transforms use metres in the camera-independent Y-up coordinates.
"""

import numpy as np
from scipy.optimize import brentq
from chest_press import PressRig
from fitdata import Body
from motion import Bound
from curl import Curl, _normalized, _smooth
from strength import X, Y, Z, rot, arc, DEG
from gear import Equipment, transform


class Station(PressRig):
    back = False
    incline = 0.0
    centre = 0.108
    lift = 0.115

    def __init__(self, sex):
        self.sex = sex
        self.b = Body(sex)
        self.rig = Bound(self.b)
        self.c = Curl(self.b)
        self.s = 1.069 if self.c.female else 1.05
        self.items = [item] = [Equipment(getattr(self, "machine", self.exercise), warp=self.warp_part)]
        self.origin = item.bind["weights"][:3, 3] - np.array([-0.813, 0.639, -0.363])
        self._bind()
        self.fit()

    def fit(self):
        pass

    def _bind(self):
        # Solve a single seated stance. Posterior or anterior support contact
        # sets the depth; the seat post then adjusts to match the user's stature.
        b, h, s = self.b, self.rig.scale, self.s
        self.seat_delta = 0.024 if self.c.female else 0.0
        top = 0.465 + self.seat_delta
        hip0 = np.array([0.0, 0.865, -0.019]) * h
        knee = np.array([0.0, 0.444, -0.028]) * h
        rest = np.vstack((b.v, self.rig.head))
        trunk = self.trunk = rot(X, self.incline)
        self.hip = np.array([0.0, top + 0.093, self.centre])
        upper = s * (rest - hip0) @ trunk.T + self.hip
        v = b.v
        thorax = (v[:, 1] > 1.21 * h) & (v[:, 1] < 1.33 * h) & (abs(v[:, 0]) < 0.12)
        normal = trunk @ Z
        if self.back:
            reference = np.array([0, 0.46, -0.034])
            gap = ((upper[: len(v)][thorax] - reference) @ normal).min()
            self.hip += normal * (0.049 - gap)
            upper += normal * (0.049 - gap)
        w = self.rig.w.toarray()
        # Thigh pitch holds the hip on the seat and feet on the floor.
        pitch = -78.0
        lower = w[:, 62:].sum(1)
        dy = (v[:, 1] - hip0[1]) / h
        blend = 0.75 * _smooth(0.155, 0.025, abs(dy))
        lower = lower * (1 - blend) + blend * _smooth(0.125, -0.12, dy)
        leg = s * arc(v - hip0, X, DEG * (self.incline + (pitch - self.incline) * lower)) + self.hip
        self.knee = self.hip + s * rot(X, pitch) @ (knee - hip0)
        shin = w[:, 68:].sum(1)
        leg = arc(leg - self.knee, X, -pitch * DEG * shin) + self.knee
        leg[:, 0] += 0.073 * np.sign(v[:, 0]) * _smooth(0.876, 0.45, v[:, 1] / h) * lower
        leg[:, 1] -= (leg[:, 1].min() - 0.007) * _smooth(0.44, 0.09, v[:, 1] / h)
        seat = _smooth(0.19, 0.15, abs(leg[:, 0])) * _smooth(0.471, 0.370, leg[:, 2])
        leg[:, 1] += np.maximum(top - 0.002 - leg[:, 1], 0.0) * seat
        if self.back:
            distance = (leg - reference) @ normal
            leg += (
                np.maximum(0.048 - distance, 0.0)[:, None]
                * normal
                * _smooth(0.48, 0.593, leg[:, 1])[:, None]
            )
            if self.exercise == "shoulder-press":
                head = _smooth(1.40, 1.535, rest[:, 1] / h) * _smooth(0.142, 0.09, abs(rest[:, 0]))
                gap = ((upper[len(v) :] - reference) @ normal).min()
                upper += (0.049 - gap) * head[:, None] * normal
        upper[: len(v)] = leg
        self.base = upper
        self.bind_arms(w, lambda p: self.hip + s * trunk @ (p - hip0))

    def pose(self, k):
        return super().pose(k) + self.origin

    def axis(self, k, sign):
        return np.eye(3)

    def _lift(self, k):
        return self.lift * k

    def equipment(self, k):
        m = {key: mat.copy() for key, mat in self.items[0].bind.items()}
        m["weights"][1, 3] += self._lift(k)
        if "seat" in m:
            m["seat"][1, 3] += self.seat_delta
        for sign, key in [(1, "arm_R"), (-1, "arm_L")]:
            if key in m:
                m[key][:3, :3] = self.axis(k, sign)
        return m

    def warp_part(self, key, v, k):
        if key != "base":
            return v
        # Follow the eyelet at the top of the selected plates.
        q = v.copy()
        x, y, z = (q - self.origin).T
        wire = (abs(x + 0.813) < 0.005) & (abs(y - 0.905) < 0.005) & (abs(z + 0.363) < 0.005)
        q[wire, 1] += self._lift(k)
        return q

    def limit(self, bend=18.0):
        return np.sqrt(
            self.arm_length**2
            + self.grip_length**2
            + 2 * self.arm_length * self.grip_length * np.cos(bend * DEG)
        )


class Shoulder(Station):
    exercise = "shoulder-press"
    back = True
    incline = -12
    pivot = np.array([0.461, 1.249, -0.697])
    grip = np.array([0.371, 1.164, 0.209])

    def fit(self):
        self.end = brentq(
            lambda a: (
                np.linalg.norm(
                    self.pivot + rot(X, -a) @ (self.grip - self.pivot) - self.socket - 0.018 * Y
                )
                - self.limit()
            ),
            4,
            45,
        )

    def axis(self, k, sign):
        return rot(X, -self.end * k)

    def joints(self, k):
        goal = self.pivot + self.axis(k, 1) @ (self.grip - self.pivot)
        return self.solve(self.socket + 0.018 * k * Y, goal, -Y + 0.29 * X - 0.15 * Z, -X)


class Fly(Station):
    exercise = "pec-deck"
    back = True
    reverse = False
    pivot = np.array([0.180, 1.799, 0.103])
    grip = np.array([0.748, 1.061, 0.214])

    def fit(self):
        # A small radial carriage setting keeps elbows soft on both frames.
        self.radius = self.limit(24)
        self.width = self.socket[0]
        self.height = self.socket[1] - 0.012

    def axis(self, k, sign):
        angle = -(8.0 + 93 * k) if not self.reverse else 101 - 93 * k
        return rot(Y, (angle + 11.057) * sign)

    def joints(self, k):
        angle = DEG * (8 + 93 * (1 - k if self.reverse else k))
        goal = self.socket + self.radius * np.array([np.cos(angle), 0.0, np.sin(angle)]) - 0.012 * Y
        return self.solve(self.socket, goal, 0.25 * X - 0.47 * Y - Z, Y)

    def warp_part(self, key, v, k):
        if key not in ("arm_L", "arm_R"):
            return super().warp_part(key, v, k)
        sign = 1 if key == "arm_R" else -1
        target = self.joints(k)[3] * self.face_tower
        target[0] = abs(target[0]) * sign
        # The reach adjuster extends radially; sector pivots remain fixed.
        delta = self.axis(k, sign).T @ (target - self.pivot * [sign, 1, 1]) - (self.grip - self.pivot) * [
            sign,
            1,
            1,
        ]
        return v + delta * _smooth(0.138, 0.46, abs(v[:, 0]))[:, None]


class ReverseFly(Fly):
    exercise = "reverse-pec-deck"
    machine = "pec-deck"
    face_tower = np.array([-1.0, 1.0, -1.0])
    reverse = True
    back = False
    centre = -0.177

    def fit(self):
        # Sternum touches the same upright pad, now from the other side.
        v = self.b.v
        chest = (
            (v[:, 1] > 1.19 * self.rig.scale)
            & (v[:, 1] < 1.319 * self.rig.scale)
            & (abs(v[:, 0]) < 0.125)
        )
        dz = -0.015 - self.base[: len(v)][chest, 2].max()
        self.base[:, 2] += dz
        self.socket[2] += dz
        super().fit()


class SeatedRow(Station):
    exercise = "seated-row"
    centre = 0.0
    pivot = np.array([0.423, 0.219, 0.438])
    grip = np.array([0.235, 0.955, 0.620])

    def fit(self):
        self.start = brentq(
            lambda a: (
                np.linalg.norm(
                    self.pivot + rot(X, a) @ (self.grip - self.pivot) - self.socket - 0.015 * Z
                )
                - self.limit()
            ),
            -14,
            11,
        )
        self.end = -30.0
        chest = (
            (abs(self.b.v[:, 0]) < 0.106)
            & (self.b.v[:, 1] > 1.08 * self.rig.scale)
            & (self.b.v[:, 1] < 1.32 * self.rig.scale)
        )
        self.pad = self.base[: len(self.b.v)][chest, 2].max() - 0.179

    def axis(self, k, sign):
        return rot(X, self.start + (self.end - self.start) * k)

    def joints(self, k):
        goal = self.pivot + self.axis(k, 1) @ (self.grip - self.pivot)
        # Neutral grip stays near vertical at both ends.
        return self.solve(
            self.socket + (0.015 - 0.03 * k) * Z,
            goal,
            (0.26 + 0.28 * np.sin(np.pi * k)) * X - 0.26 * Y - Z,
            self.axis(k, 1) @ rot(X, 12 * k**3) @ Y,
        )

    def warp_part(self, key, v, k):
        if key not in ("arm_R", "arm_L"):
            return super().warp_part(key, v, k)
        sign = 1 if key == "arm_R" else -1
        center = (self.grip - self.pivot) * [sign, 1, 1]
        # A pivoting handle lets the wrist stay near neutral at the end.
        blend = _smooth(0.33, 0.254, abs(v[:, 0] + self.pivot[0] * sign))
        return v + ((v - center) @ (rot(X, 12 * k**3) - np.eye(3)).T) * blend[:, None]

    def equipment(self, k):
        m = super().equipment(k)
        m["chest"][2, 3] += self.pad
        return m


class Raise(Station):
    exercise = "lateral-machine"
    back = True
    fixed = np.array([0.17, 1.071, 0.088])
    grip = np.array([0.266, 0.825, 0.454])

    def fit(self):
        # Align shoulder and shoulder-height pivot. Mount height is adjusted
        # by translating the complete seat assembly, not by lengthening an arm.
        delta = self.fixed[1] - self.socket[1]
        w = _smooth(0.05, 0.463, self.base[:, 1])
        self.base[:, 1] += delta * w
        self.socket[1] += delta
        self.seat_delta += delta

    def axis(self, k, sign):
        return rot(Z, 70 * k * sign)

    def joints(self, k):
        R = self.axis(k, 1)
        goal = self.fixed + R @ (self.grip - self.fixed)
        return self.solve(self.socket, goal, R @ (-Y - 0.2 * Z + 0.225 * X), R @ Y)

    def warp_part(self, key, v, k):
        if key not in ("arm_R", "arm_L"):
            return super().warp_part(key, v, k)
        sign = 1 if key == "arm_R" else -1
        p = v + self.items[0].bind[key][:3, 3] - self.origin
        x, y, z = p.T
        # Individual roller adjustment leaves the welded handle unchanged.
        center = 0.025 - 0.004 * k if self.c.female else 0.012 + 0.015 * k
        shift = _smooth(-0.128, -0.044, z) * _smooth(0.258, 0.229, z) * _smooth(0.255, 0.289, abs(x))
        return v - np.outer(shift, X * sign * center)


class Preacher(Station):
    exercise = "preacher-machine"
    centre = 0.016
    incline = 10
    pivot = np.array([0.208, 0.847, 0.335])
    grip = np.array([0.208, 0.663, 0.600])

    def fit(self):
        self.radius = self.grip_length
        dz = (
            self.pivot[2]
            - np.sqrt(self.arm_length**2 - (self.socket[1] - 0.847) ** 2 - (self.socket[0] - 0.208) ** 2)
            - self.socket[2]
        )
        self.base[:, 2] += dz
        self.socket[2] += dz

    def warp_part(self, key, v, k):
        out = super().warp_part(key, v, k)
        if key != "base" or self.c.female:
            return out
        local = out - self.origin - [0, 0.879, 0.212]
        normal = np.array([0, np.cos(0.8), np.sin(0.8)])
        tangent = np.array([0, -np.sin(0.8), np.cos(0.8)])
        cushion = (
            (abs(local[:, 0]) < 0.313) & (abs(local @ tangent) < 0.159) & (abs(local @ normal) < 0.13)
        )
        out[cushion] -= 0.007 * normal
        return out

    def axis(self, k, sign):
        return rot(X, -103 * k)

    def joints(self, k):
        goal = self.pivot + self.axis(k, 1) @ (self.grip - self.pivot)
        direction = _normalized(goal - self.pivot)
        width = X
        side = np.cross(direction, width)
        hand = np.array([width, direction, side])
        wrist = goal - self.s * (self.c.center - Y * self.c.length) @ hand
        return self.socket, self.pivot, wrist, goal, hand


LESSONS = {
    "shoulder-press": (Shoulder, (4.0, 37, 12, 13)),
    "pec-deck": (Fly, (4.0, 31, 14, 15)),
    "seated-row": (SeatedRow, (4.0, 49, 15, 12)),
    "lateral-machine": (Raise, (4.0, 34, 12, 12)),
    "preacher-machine": (Preacher, (4.0, 50, 15, 13)),
    "reverse-pec-deck": (ReverseFly, (4.0, 34, 15, 15)),
}


class Assisted(Station):
    machine = "assisted-chin-dip"
    exercise = "assisted-pull-up"
    plant_feet = False
    pull = True

    def _bind(self):
        # Kneeling user and pad share exactly one vertical displacement.
        b, h = self.b, self.rig.scale
        self.s = s = 1.015 if self.c.female else 1.005
        self.trunk = rot(X, 0.0)
        v = b.v
        rest = np.vstack((v, self.rig.head))
        w = self.rig.w.toarray()
        knee = h * np.array([0.0, 0.444, -0.028])
        hip = h * np.array([0.0, 0.865, -0.019])
        self.hip = (hip - knee) * s + np.array([0.0, 0.055, 0.021])
        self.base = s * (rest - hip) @ self.trunk.T + self.hip
        self.bind_arms(w, lambda p: self.hip + s * self.trunk @ (p - hip))
        pitch = 0.0
        lean = _smooth(0.72, 0.95, v[:, 1] / h)
        leg = arc(v - hip, X, pitch * DEG * lean) + hip - knee
        leg = arc(leg, X, DEG * 94 * w[:, 68:].sum(1))
        # Reduce the prominence of the heel by relaxing the ankle.
        ankle = (np.array([0, 0.08, -0.018]) * h - knee) @ rot(X, 94).T
        leg = arc(leg - ankle, X, DEG * -22 * w[:, 72:].sum(1)) + ankle
        self.base[: len(v)] = s * leg + [0.0, 0.055, 0.021]
        mask = (
            (v[:, 1] > 0.39 * h)
            & (v[:, 1] < 0.56 * h)
            & (abs(v[:, 0]) < 0.17)
            & (self.base[: len(v), 2] > -0.178)
        )
        gap = self.base[: len(v)][mask, 1].min()
        self.base[:, 1] -= gap + 0.002
        self.socket[1] -= gap + 0.002
        offset = Z * (-0.05 if self.pull else -0.089)
        self.base += offset
        self.socket += offset
        self.grip = np.array([0.362, 2.072, 0.151] if self.pull else [0.282, 1.158, -0.106])
        dv = self.grip - self.socket
        height = np.sqrt(self.limit(10.0) ** 2 - dv[0] ** 2 - dv[2] ** 2)
        self.start = dv[1] - (height if self.pull else -height)
        self.end = dv[1] - (0.166 if self.pull else -0.382)

    def _deck(self, t):
        return self.start + (self.end - self.start) * t

    def joints(self, k):
        if self.pull:
            pole = (0.68 + 0.34 * k - 0.33 * np.sin(np.pi * k)) * X - 0.69 * Y - 0.32 * Z
            width = -X
        else:
            pole = 0.19 * X - 0.2 * Y - Z
            width = Z
        pivot = Z * (-0.068)
        turn = rot(X, 0 if self.pull else -15 * k)
        goal = pivot + turn @ (self.grip - Y * self._deck(k) - pivot)
        return self.solve(self.socket, goal, pole, turn @ width)

    def pose(self, k):
        p = super().pose(k) - self.origin
        # Sit slightly forward over the dip bars as the elbows bend.
        if not self.pull:
            blend = np.r_[
                _smooth(0.441, 0.64, self.b.v[:, 1] / self.rig.scale), np.ones(len(self.rig.head))
            ]
            p = arc(p + Z * 0.068, X, DEG * 15 * k * blend) - Z * 0.068
        return p + self.origin + Y * self._deck(k)

    def _lift(self, k):
        return 0.5 * (max(self.start, self.end) - self._deck(k))

    def equipment(self, k):
        m = super().equipment(k)
        m["carriage"][1, 3] += self._deck(k) - 0.5895
        if self.pull:
            for key in ["dip_L", "dip_R"]:
                m[key][:3, :3] = rot(X, -90.0)
        return m


class Dip(Assisted):
    exercise = "assisted-dip"
    pull = False


LESSONS.update(
    {"assisted-pull-up": (Assisted, (4.0, 148, 11, 14)), "assisted-dip": (Dip, (4.0, 141, 15, 13))}
)


class Trunk(Station):
    plant_feet = False

    def __init__(self, sex):
        self.sex = sex
        self.b = b = Body(sex)
        self.rig = Bound(b)
        self.c = Curl(b)
        self.s = s = 1.038 if self.c.female else 1.01
        self.items = [eq] = [Equipment(self.machine)]
        self.trunk = np.eye(3)
        w = self.rig.w.toarray()
        v = b.v
        self.base = s * np.vstack([v, self.rig.head])
        self.bind_arms(w, lambda p: s * p)
        self.arm = np.r_[w[:, 10:62].sum(1), np.ones(len(self.rig.head))]
        h = self.rig.scale
        self.H = s * h * np.array([0.0, 0.865, -0.019])
        self.K = s * h * np.array([0.0, 0.444, -0.028])
        self.A = s * h * np.array([0.0, 0.08, -0.018])
        self.fit()
        self.bound = PressRig.pose(self, 0.0)


class AbCrunch(Trunk):
    exercise = "ab-crunch"
    machine = "ab-crunch"
    pivot = np.array([0.0, 0.760, -0.019])

    def fit(self):
        b = self.b
        v = b.v
        h = self.rig.scale
        self.origin = self.items[0].bind["yoke"][:3, 3] - self.pivot
        self.hip = np.array([0.0, 0.613, -0.035])
        # Establish contact of the upper chest with the roller before flexion.
        body = self.base[: len(v)] - self.H + self.hip
        chest = (abs(v[:, 0]) < 0.131) & (v[:, 1] > 1.19 * h) & (v[:, 1] < 1.41 * h)
        gap = np.sqrt(np.maximum(0.075**2 - (body[chest, 1] - 1.141) ** 2, 0)) + body[chest, 2]
        self.hip[2] += 0.215 - gap.max()
        w = self.rig.w.toarray()
        dy = (v[:, 1] - 0.865 * h) / h
        blend = 0.76 * _smooth(0.14, 0.028, abs(dy))
        thigh = (1 - blend) * w[:, 62:].sum(1) + blend * _smooth(0.131, -0.117, dy)
        leg = arc(self.base[: len(v)] - self.H, X, DEG * -96 * thigh) + self.hip
        knee = self.hip + rot(X, -96) @ (self.K - self.H)
        shin = w[:, 68:].sum(1)
        leg = arc(leg - knee, X, DEG * 90 * shin) + knee
        ankle = knee + rot(X, -6) @ (self.A - self.K)
        leg = arc(leg - ankle, X, DEG * (6 + 22.35) * w[:, 72:].sum(1)) + ankle
        normal = rot(X, 22.35) @ Y
        sole = (leg - [0.0, 0.2295, 0.485]) @ normal
        active = v[:, 1] < 0.11 * h
        target_shift = 0.01 - sole[active].min()
        leg += np.outer(_smooth(0.44, 0.104, v[:, 1] / h), target_shift * normal)
        leg[:, 0] += 0.047 * np.sign(v[:, 0]) * _smooth(0.89, 0.446, v[:, 1] / h) * thigh
        seat = _smooth(0.285, 0.210, leg[:, 2]) * _smooth(0.41, 0.55, leg[:, 1])
        leg[:, 1] += np.maximum(0, 0.519 - leg[:, 1]) * seat
        # Recess the fascia above the central rectus abdominis, as in the plank.
        x, y, z = (v / h).T
        cover = np.isin(
            b.key, ["transversus_abdominis", "external_oblique", "internal_oblique", "connective_tissue"]
        )
        inset = (
            0.025
            * _smooth(0.1, 0.067, abs(x))
            * _smooth(0.01, 0.061, z)
            * _smooth(0.815, 0.87, y)
            * _smooth(1.30, 1.245, y)
            * cover
        )
        self.base[: len(v), 2] -= inset
        leg[:, 2] -= inset
        self.leg = leg
        self.portion = np.maximum(
            self.arm, _smooth(0.841, 1.158, np.r_[v[:, 1] / h, np.full(len(self.rig.head), 1.7)])
        )

    def joints(self, t):
        return self.solve(
            self.socket,
            self.H - self.hip + [0.257, 1.105, 0.283],
            0.68 * X - Y - 0.28 * Z,
            _normalized(Y - 0.362 * Z),
        )

    def pose(self, t):
        body = self.bound - self.H + self.hip
        v = self.b.v
        body[: len(v)] += (self.leg - (self.base[: len(v)] - self.H + self.hip)) * _smooth(
            1.04, 0.944, v[:, 1] / self.rig.scale
        )[:, None]
        return arc(body - self.pivot, X, DEG * 29 * t * self.portion) + self.pivot + self.origin

    def equipment(self, t):
        m = {k: v.copy() for k, v in self.items[0].bind.items()}
        m["selected"][1, 3] += 0.104 * t
        m["yoke"][:3, :3] = rot(X, 29 * t)
        return m


class RomanChair(Trunk):
    exercise = "back-extension"
    machine = "roman-chair"
    rail = rot(X, 45)

    def fit(self):
        self.origin = self.items[0].bind["hip_support"][:3, 3] - [0.0, 0.807, 0.146]
        self.zero = np.array([0.0, 0.242, -0.576]) + self.rail @ np.array([0, 0.051, -0.023])
        v = self.b.v
        self.portion = np.maximum(
            self.arm, np.r_[_smooth(0.747, 0.996, v[:, 1] / self.rig.scale), np.ones(len(self.rig.head))]
        )
        self.spread = 0.043 * np.sign(v[:, 0]) * _smooth(0.89, 0.415, v[:, 1] / self.rig.scale)

    def joints(self, t):
        return self.solve(
            self.socket, self.H + [0.178, 0.048, 0.09], X - 0.42 * Z, _normalized(Z + 0.46 * Y)
        )

    def pose(self, t):
        body = arc(self.bound - self.H, X, DEG * 56 * t * self.portion) + self.H
        body[: len(self.b.v), 0] += self.spread
        return body @ self.rail.T + self.zero + self.origin

    def equipment(self, t):
        m = {k: v.copy() for k, v in self.items[0].bind.items()}
        target = self.zero + self.rail @ (self.H + np.array([0.0, -0.228, 0.135]))
        m["hip_support"][:3, 3] += target - [0.0, 1.052, 0.286]
        return m


LESSONS.update(
    {"ab-crunch": (AbCrunch, (3.8, 52, 13, 11)), "back-extension": (RomanChair, (4.0, 54, 14, 13))}
)


class HipThrust(Trunk):
    exercise = "hip-thrust"
    machine = "hip-thrust"
    pivot = np.array([0.0, 0.448, -0.621])
    seat = np.array([0.0, 0.412, -0.085])
    handhold = np.array([0.316, 0.591, -0.248])
    foot_plate = np.array([0.0, 0.237, 0.552])

    def fit(self):
        self.origin = np.zeros(3)
        self.panel = rot(X, -22.0)
        self.ankle = self.foot_plate + self.panel @ np.array([0.0, 0.052 + self.A[1], -0.036])
        self.thigh = np.linalg.norm(self.H - self.K)
        self.shin = np.linalg.norm(self.K - self.A)
        self.lower = self.rig.w[:, 68:].sum(1).A
        self.foot = self.rig.w[:, 72:].sum(1).A
        v = self.b.v
        h = self.rig.scale
        blend = 0.83 * _smooth(0.16, 0.03, abs(v[:, 1] / h - 0.865))
        self.leg = self.rig.w[:, 62:].sum(1).A1 * (1 - blend) + blend * _smooth(0.99, 0.74, v[:, 1] / h)
        self.hands = np.maximum(
            self.arm[: len(v)], _smooth(0.176, 0.20, abs(v[:, 0])) * _smooth(0.633, 0.686, v[:, 1] / h)
        )
        # Upper back, head and pelvis stay fixed to the moving cradle.
        normal = rot(X, -58.0) @ Z
        ref = np.array([0.0, 0.463, -0.436])
        bed = (self.base - self.H) @ rot(X, -58).T + self.seat
        thorax = (v[:, 1] > 1.2 * h) & (v[:, 1] < 1.36 * h) & (abs(v[:, 0]) < 0.132)
        rear = ((bed[: len(v)][thorax] - ref) @ normal).min()
        head = ((bed[len(v) :] - [0.0, 0.635, -0.703]) @ normal).min()
        stature = np.r_[v[:, 1] / h, np.full(len(self.rig.head), 1.7)]
        self.shift = (0.047 - rear) * _smooth(0.92, 1.20, stature) + (
            0.042 - head - 0.047 + rear
        ) * _smooth(1.385, 1.54, stature)
        self.base += np.outer(self.shift, Z)
        self.socket += Z * (0.047 - rear)

    def joints(self, k):
        R = rot(X, 58.0)
        goal = self.H + R @ (self.handhold - self.seat)
        return self.solve(
            self.socket, goal, R @ _normalized(Z - 0.094 * Y) + 0.455 * X, R @ _normalized(Z - 0.094 * Y)
        )

    def chain(self, k):
        U = rot(X, -31 * k)
        hip = self.pivot + U @ (self.seat - self.pivot)
        d = self.ankle - hip
        length = np.linalg.norm(d)
        direction = d / length
        along = (length**2 + self.thigh**2 - self.shin**2) / (2 * length)
        knee = hip + along * direction + np.cross(direction, X) * np.sqrt(self.thigh**2 - along**2)
        return hip, knee

    def pose(self, k):
        hip, knee = self.chain(k)

        def angle(d):
            return np.arctan2(-d[2], -d[1])

        trunk = (-58.0 - 31 * k) * DEG
        thigh = angle(knee - hip) - angle(self.K - self.H)
        shin = angle(self.ankle - knee) - angle(self.A - self.K)
        n = len(self.b.v)
        v = self.base[:n]
        body = (self.bound - self.H) @ rot(X, trunk / DEG).T + hip
        legs = arc(v - self.H, X, trunk + (thigh - trunk) * self.leg) + hip
        lower = (v - self.K) @ rot(X, shin / DEG).T + knee
        ankle = (v - self.A) @ self.panel.T + self.ankle
        lower += (ankle - lower) * self.foot
        legs += (lower - legs) * self.lower
        legs[:, 0] += 0.066 * np.sign(v[:, 0]) * self.leg * _smooth(0.841, 0.45, v[:, 1])
        body[:n] += (legs - body[:n]) * (1 - self.hands[:, None])
        return body

    def equipment(self, k):
        return dict(base=np.eye(4), cradle=transform(rot(X, -31 * k), self.pivot))

    def warp_part(self, key, vertices, k):
        if key != "cradle":
            return vertices
        # Slide the latch along the two side members to the hip crease.
        v = vertices.copy()
        x, y, z = (vertices + self.pivot).T
        w = _smooth(0.301, 0.228, abs(x)) * _smooth(0.411, 0.455, y) * _smooth(-0.315, -0.291, z)
        v += np.outer(w, np.array([0, 0.114, 0.145]))
        return v


LESSONS["hip-thrust"] = (HipThrust, (4.2, 41, 23, 13))
