"""Cable and support-station rigs in metres. Y up and local Z forward."""

from functools import lru_cache
import numpy as np
from scipy.optimize import brentq
from actions import Action
from curl import Curl, _normalized, _smooth
from scipy.spatial.transform import Rotation
from gear import Equipment, transform
from fitdata import Body
from motion import Bound
from strength import X, Y, Z, arc, rot, DEG, aim

TURN = np.diag([-1.0, 1.0, -1.0])


def frame(width, fore):
    width = _normalized(width)
    palm = _normalized(fore - width * (width @ fore))
    return np.array([width, palm, np.cross(palm, width)])


class Rig(Action):
    facing = TURN
    bell = False

    def __init__(self, sex):
        self.sex = sex
        self.b = b = Body(sex)
        self.rig = Bound(b)
        self.c = c = Curl(b)
        self.rest = np.vstack([b.v, self.rig.head])
        self.h = self.rig.scale
        self.hip = self.h * np.array([0.0, 0.865, -0.019])
        self.knee = self.h * np.array([0.0, 0.444, -0.028])
        self.ankle = self.h * np.array([0.0, 0.080, -0.018])
        self.shoulder = np.array([0.155, 1.326, -0.029] if c.female else [0.176, 1.377, -0.033])
        self.upper = np.linalg.norm(c.elbow - self.shoulder)
        self.palm = c.center - c.length * Y
        v = b.v
        w = self.rig.w
        self.sides = []
        for idx, mir, *_ in c.parts:
            arm = w[:, 14:62].sum(1).A1
            scap = w[:, 10:14].sum(1).A1
            arm[idx] = 1.0
            active = np.flatnonzero((v[:, 0] * mir[0] > 0) & ((arm + scap) > 0.0001))
            self.sides.append((active, arm[active], scap[active]))
        leg = w[:, 62:].sum(1).A1
        dy = (v[:, 1] - self.hip[1]) / self.h
        blend = 0.75 * _smooth(0.152, 0.023, abs(dy))
        self.leg = leg * (1 - blend) + _smooth(0.12, -0.12, dy) * blend
        self.calf = w[:, 68:].sum(1).A1
        self.foot = w[:, 72:].sum(1).A1
        self.items = [Equipment(self.machine)]
        self.setup()

    def body(self, hip, pitch, thigh, shin, foot, spread=0.052):
        trunk = rot(X, pitch)
        knee = hip + rot(X, thigh) @ (self.knee - self.hip)
        ankle = knee + rot(X, shin) @ (self.ankle - self.knee)
        v = self.b.v
        base = (self.rest - self.hip) @ trunk.T + hip
        proximal = arc(v - self.hip, X, DEG * (pitch + (thigh - pitch) * self.leg)) + hip
        lower = (v - self.knee) @ rot(X, shin).T + knee
        toes = (v - self.ankle) @ rot(X, foot).T + ankle
        lower += (toes - lower) * self.foot[:, None]
        proximal += (lower - proximal) * self.calf[:, None]
        proximal[:, 0] += np.sign(v[:, 0]) * spread * _smooth(0.85, 0.44, v[:, 1] / self.h) * self.leg
        base[: len(v)] = proximal
        return base

    def arm(self, shoulder, goal, hand, pole):
        wrist = goal - self.palm @ hand
        dif = wrist - shoulder
        length = np.linalg.norm(dif)
        u = dif / length
        along = (self.upper**2 - self.c.length**2 + length**2) / (2 * length)
        bend = _normalized(pole - u * (pole @ u))
        elbow = shoulder + u * along + bend * np.sqrt(max(0.0, self.upper**2 - along**2))
        return shoulder, elbow, wrist, goal, hand

    def pose(self, t):
        body = self.base.copy()
        self._grip(body, *self.joints(t), self.trunk, self.anchor)
        return body @ self.facing.T

    def _grip(self, pose, shoulder, elbow, wrist, grip, hand, trunk, hip):
        c = self.c
        upper = _normalized(elbow - shoulder)
        change = aim(trunk @ (c.elbow - self.shoulder), upper)
        rotation = Rotation.from_matrix(change).as_rotvec()
        angle = np.linalg.norm(rotation)
        axis = rotation / max(angle, 1.0e-9)
        upper_matrix = change @ trunk
        direction = _normalized(wrist - elbow)
        rest = c.rest @ upper_matrix.T
        bend = aim(rest[1], direction)
        baseline = bend @ rest[0]
        target = hand[0] if direction @ hand[1] > 0.999999 else aim(hand[1], direction) @ hand[0]
        twist = np.arctan2(direction @ np.cross(baseline, target), baseline @ target)
        if self.bell and twist < 0:
            twist += 2 * np.pi
        for anchors, side in zip(self.sides, c.parts, strict=True):
            idx, mir, orig, local, w, p, dy = side
            active, arm, scap = anchors
            socket = hip + trunk @ (self.shoulder - self.hip)
            delta = pose[active] * mir - socket
            pose[active] = (
                arc(delta, axis, angle * np.minimum(arm + 0.12 * scap, 1.0))
                + socket
                + np.minimum(arm + scap, 1.0)[:, None] * (shoulder - socket)
            ) * mir
            u = (orig - c.elbow) @ upper_matrix.T
            f = u @ bend.T
            pronate = np.clip((local[:, 1] + 0.036) / (0.036 + c.length * 0.92), 0, 1)
            f = arc(f, direction, twist * pronate)
            distal = elbow + u + (f - u) * w[:, None]
            fingers = grip + (local - c.center) @ hand
            pose[idx] = (
                distal
                + (fingers - distal) * _smooth(0.78 * c.length, c.length + 0.02, local[:, 1])[:, None]
            ) * mir


class Cable(Rig):
    def stack(self, t, base, start, end):
        # Both supports travel with the loaded head, shortening each return by half the pull.
        device = self.items[0]
        matrices = dict(device.bind)
        line = matrices["line"][:3, 3]
        dist = np.linalg.norm(end - start)
        rest_dist = np.linalg.norm(self.connector(0.0) - start)
        lift = 0.5 * (dist - rest_dist) + 0.018
        for key in ["selected", "moving_sheave", "reeve_a", "reeve_b"]:
            M = matrices[key].copy()
            if key.startswith("reeve"):
                M[1, 1] = 1 - lift / (self.tower - 0.084 - M[1, 3])
            M[1, 3] += lift
            matrices[key] = M
        # Cable has a unit longitudinal axis in its undeformed GLB; endpoint
        # placement is exact even when ground clearance changes across models.
        tangent = _normalized(end - start)
        origin = base - line
        R = rot(X, np.degrees(np.arctan2(tangent[2], tangent[1]) - np.arctan2(origin[2], origin[1])))
        axis = _normalized(origin)
        M = R @ (np.eye(3) + (dist / np.linalg.norm(origin) - 1) * np.outer(axis, axis))
        matrices["line"] = transform(M, start)
        return matrices


class Column(Cable):
    machine = "cable-column"
    tower = 2.34

    def setup(self):
        self.bell = self.push
        pitch = 7 if self.push else 0
        shin = 4 if self.push else 0
        thigh = -6 if self.push else 0
        knee = self.ankle + rot(X, shin) @ (self.knee - self.ankle)
        self.anchor = knee + rot(X, thigh) @ (self.hip - self.knee) - (0.813 if self.push else 0.472) * Z
        self.trunk = rot(X, pitch)
        self.base = self.body(self.anchor, pitch, thigh, shin, 0)
        self.socket = self.anchor + self.trunk @ (self.shoulder - self.hip)
        self.outlet = np.array([0.0, (1.987 if self.push else 0.241), 0.07])

    def joints(self, t):
        s = self.socket
        u = _normalized(np.array([0.149, -1, 0.127 if self.push else 0.119]))
        elbow = s + self.upper * u
        theta = ((102.0 - 88 * t) if self.push else (19 + 110 * t)) * DEG
        along = np.array([0, -np.cos(theta), np.sin(theta)])
        hand = frame(-X if self.push else X, along)
        wrist = elbow + self.c.length * along
        goal = wrist + self.palm @ hand
        return s, elbow, wrist, goal, hand

    def connector(self, t):
        return self.facing @ self.joints(t)[3] * [0.0, 1.0, 1.0]

    def equipment(self, t):
        goal = self.connector(t)
        out = self.stack(t, np.array([0.0, 1.315, 0.240]), self.outlet, goal)
        axis = self.outlet - goal
        out["bar"] = transform(rot(X, np.degrees(np.arctan2(axis[2], axis[1]))), goal)
        out["carriage"] = transform(position=self.outlet)
        return out


class Pushdown(Column):
    exercise = "cable-pushdown"
    push = True


class CableCurl(Column):
    exercise = "cable-curl"
    push = False


class Row(Cable):
    machine = "low-row"
    exercise = "seated-cable-row"
    plant_feet = False
    tower = 1.71

    def setup(self):
        self.trunk = rot(X, -4)
        self.anchor = np.array([0.0, 0.532, -0.571 * self.h])
        self.socket = self.anchor + self.trunk @ (self.shoulder - self.hip)
        # Anatomical ankle 80mm above the sole, tilted into the fixed 55° plate.
        center = np.array([0.0, 0.298, 0.2235])
        ankle = center + rot(X, -55) @ np.array([0.0, self.ankle[1] + 0.018, -0.031])
        # Analytical knee location between anchored hips and the plate.
        d = ankle - self.anchor
        L = np.linalg.norm(d)
        self.anchor[2] += max(0, L - (0.752 * self.h))
        d = ankle - self.anchor
        L = np.linalg.norm(d)
        u = d / L
        a = np.linalg.norm(self.hip - self.knee)
        b = np.linalg.norm(self.knee - self.ankle)
        along = (a * a - b * b + L * L) / (2 * L)
        knee = self.anchor + u * along + np.cross(u, X) * np.sqrt(max(0.0, a * a - along * along))

        def bend(a, b):
            return np.degrees(np.arctan2(-a[2], -a[1]) - np.arctan2(-b[2], -b[1]))

        thigh = bend(knee - self.anchor, self.knee - self.hip)
        shin = bend(ankle - knee, self.ankle - self.knee)
        self.angles = (thigh, shin)
        self.base = self.body(self.anchor, -4, thigh, shin, -55, 0.101)
        v = self.b.v
        y = self.base[: len(v), 1]
        hip_area = _smooth(0.729, 0.85, v[:, 1] / self.h) * _smooth(1.0, 0.92, v[:, 1] / self.h)
        y += (0.443 - y[hip_area > 0.5].min()) * hip_area
        self.outlet = np.array([0, 0.677, -0.4205])
        self.bottom = self.anchor[2] + 0.195
        self.start = brentq(
            lambda z: self.reach(z) - self.upper - self.c.length + 0.002,
            self.anchor[2] + 0.322,
            self.anchor[2] + 0.781,
        )

    def goal(self, t, z):
        shoulder = self.socket + Z * (0.033 - 0.057 * t) + Y * (0.005 - 0.011 * t)
        goal = np.array([0.098, 0.741 + 0.032 * t, z])
        # The V bar pitches with the wrists in the sagittal plane.
        R = rot(X, self.tilt(t))
        hand = frame(R @ Y, R @ Z - X * (0.15 + 0.244 * np.sqrt(t + 0.0001)))
        return shoulder, goal, hand

    def tilt(self, t):
        return 24 * (1 - t) ** 4 - 5 * t

    def reach(self, z):
        s, g, h = self.goal(0, z)
        return np.linalg.norm(s - g + self.palm @ h)

    def joints(self, t):
        s, g, h = self.goal(t, (1 - t) * self.start + t * self.bottom)
        return self.arm(s, g, h, np.array([0.56, -1.0, -1.0]))

    def connector(self, t):
        return self.facing @ self.joints(t)[3] * [0, 1, 1] - 0.125 * (rot(X, -self.tilt(t)) @ Z)

    def equipment(self, t):
        end = self.connector(t)
        out = self.stack(t, np.array([0.0, 0.677, -0.2795]), self.outlet, end)
        R = rot(X, -self.tilt(t))
        out["handle"] = transform(R, end + 0.125 * R @ Z)
        return out


class Dip(Rig):
    machine = "dip-station"
    exercise = "dip"
    plant_feet = False
    facing = np.eye(3)

    def setup(self):
        self.trunk = rot(X, 8)
        # Thigh almost vertical, toes behind the body but clear of step and cross rail.
        self.offset = self.trunk @ (self.shoulder - self.hip)

    def joints(self, t):
        goal = np.array([0.285, 1.317, 0.056])
        fore = _normalized(np.array([0.221 * (1.0 - t) + 0.032, -1.0, 0.0]))
        hand = frame(Z, fore)
        wrist = goal - self.palm @ hand
        elbow = wrist - self.c.length * fore
        lateral = (elbow[0] - self.shoulder[0]) / self.upper
        rise = np.sqrt(1 - lateral * lateral)
        angle = DEG * (6 + 80 * t)
        upper = np.array([lateral, -rise * np.cos(angle), -rise * np.sin(angle)])
        shoulder = elbow - self.upper * upper
        return shoulder, elbow, wrist, goal, hand

    def pose(self, t):
        s, *_ = self.joints(t)
        self.anchor = s - self.offset
        self.base = self.body(self.anchor, 8, 6, 54, 21, 0.015)
        return super().pose(t)

    def equipment(self, t):
        return self.items[0].bind


LESSONS = {
    "cable-pushdown": (Pushdown, (3.8, 124.0, 12.0, 12)),
    "cable-curl": (CableCurl, (3.7, 116.0, 10.0, 13)),
    "seated-cable-row": (Row, (4.1, 42.0, 16.0, 12)),
    "dip": (Dip, (3.9, 34.0, 12.0, 11)),
}


class Rollout(Rig):
    """Wheel rotation follows axle travel, with the shins and knees supported."""

    exercise = "ab-rollout"
    machine = "ab-wheel"
    facing = np.eye(3)
    plant_feet = False
    bell = True

    def setup(self):
        self.fixed = np.array([0.0, 0.031 * self.h, -0.289])
        self.axle = 0.1205
        self.hold = 0.1255
        self.width = -X
        self.start = self.solution(0.0)[1][3][2]

    @lru_cache(maxsize=12)
    def solution(self, t):
        theta = 8 + 60 * t
        hip = self.fixed + rot(X, theta) @ (self.hip - self.knee)
        # On the straight-arm reach, retain a few degrees of elbow softness.
        u = rot(X, -(2 + 60 * t)) @ (-Y)
        f = rot(X, -(9 + 60 * t)) @ (-Y)
        lateral = (self.hold - self.shoulder[0] - 0.004) / self.upper
        arm = lateral * X + np.sqrt(1 - lateral * lateral) * u
        hand = frame(-X, f)
        delta = self.upper * arm + self.c.length * f + self.palm @ hand

        def shoulder(q):
            return hip + rot(X, q) @ (self.shoulder - self.hip)

        pitch = brentq(lambda a: shoulder(a)[1] + delta[1] - self.axle, 38, 93)
        socket = shoulder(pitch)
        elbow = socket + self.upper * arm
        wrist = elbow + self.c.length * f
        grip = socket + delta
        return (hip, theta, pitch), (socket, elbow, wrist, grip, hand)

    def joints(self, t):
        return self.solution(t)[1]

    def pose(self, t):
        self.anchor, angle, pitch = self.solution(t)[0]
        self.trunk = rot(X, pitch)
        self.base = self.body(self.anchor, pitch, angle, 96, 158, 0.037)
        y = self.base[:, 1]
        # Flatten the contact patches without pulling the patella or metatarsals through the floor.
        y[:] = 0.5 * (y + np.sqrt(y * y + 0.00002))
        return super().pose(t)

    def equipment(self, t):
        z = self.joints(t)[3][2]
        return dict(
            base=transform(position=Z * z),
            wheel=transform(rot(X, (z - self.start) / self.axle / DEG), [0.0, self.axle, z]),
        )


LESSONS["ab-rollout"] = (Rollout, (4.6, 67.0, 11.0, 24))
