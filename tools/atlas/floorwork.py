"""Press, fly, bridge and step work, with support heights in metres."""

import numpy as np
from actions import Action
from fitdata import Body
from motion import Bound
from gear import grip, load, transform
from strength import X, Y, Z, rot, arc, Strength, DEG, _normalized, _smooth


class FlatPress(Strength):
    """Plant both feet before fitting the spine and head to the horizontal cushion."""

    def __init__(self, sex):
        super().__init__(sex, "lateral-raise")
        self.items = [load("hex-dumbbell")] * 2 + [load("flat-bench")]
        v = self.b.v
        s = self.rig.scale
        source = np.vstack([v, self.rig.head])
        hip = s * np.array([0, 0.865, -0.019])
        knee = s * np.array([0, 0.444, -0.028])
        ankle = s * np.array([0, 0.080, -0.018])
        start = np.array([0, 0.55, 0.319])
        self.trunk = rot(X, -90)
        # Close the leg chain from the bench to the floor with matching shin pitch.
        shank = rot(X, 6)
        knee_y = ankle[1] + (shank @ (knee - ankle))[1]
        pitch = -np.arccos((start[1] - knee_y) / np.linalg.norm(hip - knee)) - np.arctan2(
            (hip - knee)[2], (hip - knee)[1]
        )
        knee_at = start + rot(X, pitch / DEG) @ (knee - hip)
        ankle_at = knee_at + shank @ (ankle - knee)
        w = self.rig.w
        leg = w[:, 62:].sum(1).A1
        base = (source - hip) @ self.trunk.T + start
        thigh = arc(v - hip, X, -np.pi / 2 + (pitch + np.pi / 2) * leg) + start
        shin = (v - knee) @ shank.T + knee_at
        shin += (v - ankle + ankle_at - shin) * w[:, 72:].sum(1).A
        base[: len(v)] = thigh + (shin - thigh) * w[:, 68:].sum(1).A
        base[: len(v), 0] += np.sign(v[:, 0]) * 0.151 * _smooth(0.85, 0.54, v[:, 1] / s) * leg
        self.base = base
        self.S = (self.shoulder - hip) @ self.trunk.T + start

    def drives(self, t):
        # Begin extended. Descend outwards with forearms nearly vertical.
        spread = DEG * (6 + 91 * t)
        up = np.array([0.801 * np.sin(spread), np.cos(spread), 0.59866 * np.sin(spread)])
        up = _normalized(up)
        e = self.S + self.L * up
        width = _normalized(-X + 0.18 * t * Z)
        arm = _normalized(
            Y
            - (width * self.c.center[0] + np.cross(Y, width) * self.c.center[2])
            / (self.c.length + self.c.center[1])
        )
        width = _normalized(width - arm * (arm @ width))
        return np.zeros(3), up, e, np.array([width, arm, np.cross(arm, width)])

    def pose(self, t):
        data = super().pose(self.count * np.arccos(1 - 2 * t) / (2 * np.pi))
        body = data[: len(self.base)]
        self.hand_frames = [
            item.place(grip(self.gear, x))
            for item, x in zip(self.items[:2], np.split(data[len(body) :], 2), strict=True)
        ]
        v = self.b.v
        # Anchor head, upper back and buttocks; leave a natural lumbar curve.
        station = np.r_[v[:, 1] / self.rig.scale, np.full(len(self.rig.head), 1.6)]
        for a, b in ((0.764, 0.95), (1.17, 1.395), (1.53, 1.74)):
            window = (station >= a) & (station < b) & (abs(body[:, 0]) < 0.145)
            contact = 0.455 - body[window, 1].min()
            w = _smooth(a - 0.08, a, station) * _smooth(b + 0.08, b, station)
            body[:, 1] += (
                contact * w * _smooth(0.17, 0.132, abs(body[:, 0])) * _smooth(0.592, 0.489, body[:, 1])
            )
        return body

    def equipment(self, t):
        return self.hand_frames + [self.items[2].bind]


class DumbbellFly(FlatPress):
    def drives(self, t):
        # Keep elbow flexion constant as both forearms trace a broad arc.
        a = (7 + 79 * t) * DEG
        u = _normalized(np.array([np.sin(a), np.cos(a), 0.11]))
        e = self.S + self.L * u
        arm = rot(Z, 17) @ u
        width = _normalized(-Z + arm * (arm @ Z))
        return np.zeros(3), u, e, np.array([width, arm, np.cross(arm, width)])


class ElevatedPushup(Action):
    hand_level = 0.200

    def __init__(self, sex):
        super().__init__(sex, "push-up", 120)
        self.stages = [super(ElevatedPushup, self).pose(i) for i in range(76)]
        # Parametrise by shoulder travel, not the varying source clip speed.
        travel = np.linalg.norm(np.diff(np.asarray(self.stages)[:, ::128], axis=0), axis=(1, 2))
        self.ts = np.r_[0, travel.cumsum()] / travel.sum()
        self.exercise = "incline-push-up"
        r = self.rig
        ref = self.stages[0][: len(self.b.v)]
        toe = ref[r.feet][np.argmin(ref[r.feet, 1])]
        palm = ref[r.hand].mean(0)
        self.turn = rot(X, -np.arcsin(self.hand_level / (palm[2] - toe[2])) / DEG)
        self.hinge = toe
        self.hand_rest = ref.copy()
        self.deck = palm[2] + ((self.turn - np.eye(3)) @ (palm - toe))[2]

    def pose(self, t):
        k = np.interp(t, self.ts, np.arange(len(self.ts)))
        i = min(int(k), len(self.ts) - 2)
        v = self.stages[i] * (i + 1 - k) + self.stages[i + 1] * (k - i)
        points = (v - self.hinge) @ self.turn.T + self.hinge
        # The wrists rotate to keep palms parallel to the step top.
        src = self.b.v
        w = (
            _smooth(0.918, 0.836, src[:, 1] / self.rig.scale)
            * _smooth(0.599, 0.657, src[:, 1] / self.rig.scale)
            * _smooth(0.178, 0.201, abs(src[:, 0]))
        )
        hand = self.hand_rest + np.array([0, self.hand_level, self.deck - 1.364 * self.rig.scale])
        points[: len(src)] += (hand - points[: len(src)]) * w[:, None]
        return points

    def equipment(self, t):
        return load("step-platform").place(transform(position=Z * self.deck))


class GroundAction(Action):
    def __init__(self, sex):
        self.sex = sex
        self.b = Body(sex)
        self.rig = Bound(self.b)
        self.source = np.vstack([self.b.v, self.rig.head])
        self.s = self.rig.scale


class CalfRaise(GroundAction):
    exercise = "calf-raise"
    foot_level = 0.2

    def __init__(self, sex):
        super().__init__(sex)
        s = self.s
        self.ball = s * np.array([0.0, 0.0, 0.073])
        self.ankle = s * np.array([0.0, 0.08, -0.018])
        # Keep the toe pads on the platform while the heels lift.
        self.footblend = _smooth(0.154, 0.085, self.source[:, 1] / s)
        self.toeblend = _smooth(0.135, 0.065, self.source[:, 2] / s)
        self.source[:, 1] -= self.source[:, 1].min()
        self.source[:, 0] += (
            np.sign(self.source[:, 0]) * 0.042 * _smooth(0.86, 0.1, self.source[:, 1] / s)
        )

    def pose(self, t):
        src = self.source
        rotator = rot(X, 32 * t)
        shift = (rotator - np.eye(3)) @ (self.ankle - self.ball)
        foot = arc(src - self.ball, X, self.toeblend * (32 * t * DEG)) + self.ball
        body = src + shift
        return body + (foot - body) * self.footblend[:, None] + Y * 0.2

    def equipment(self, t):
        return load("step-platform").place(transform(position=0.20 * Z))


class Bridge(GroundAction):
    exercise = "glute-bridge"
    foot_level = 0.006
    hand_level = 0.006

    def __init__(self, sex):
        super().__init__(sex)
        s = self.s
        self.hip = s * np.array([0, 0.865, -0.019])
        self.knee = s * np.array([0, 0.444, -0.028])
        self.ankle = s * np.array([0, 0.080, -0.018])
        self.shoulder = s * np.array([0, 1.366, -0.02])
        self.anchor = s * np.array([0, 0.094, -0.436]) + 0.006 * Y
        self.fixed_ankle = s * np.array([0, 0.080, 0.403]) + 0.006 * Y
        self.upper = np.linalg.norm(self.hip - self.knee)
        self.lower = np.linalg.norm(self.ankle - self.knee)
        w = self.rig.w
        v = self.b.v
        blend = 0.83 * _smooth(0.16, 0.03, abs(v[:, 1] / s - 0.865))
        self.leg = w[:, 62:].sum(1).A1 * (1 - blend) + blend * _smooth(0.99, 0.74, v[:, 1] / s)
        self.shin = w[:, 68:].sum(1).A
        self.foot = w[:, 72:].sum(1).A
        self.bed = (self.source - self.shoulder) @ rot(X, -90).T + self.anchor
        rest = self.source
        # Leave the head and the arms in contact with the mat throughout.
        self.fixed = np.maximum(
            _smooth(1.28, 1.46, rest[:, 1] / s),
            np.r_[w[:, 10:62].sum(1).A1, np.ones(len(self.rig.head))],
        )
        head = np.arange(len(rest)) >= len(v)
        self.bed[:, 1] += (0.007 - self.bed[head, 1].min()) * _smooth(1.38, 1.53, rest[:, 1] / s)
        arm = (
            self.fixed[: len(v)] * _smooth(0.125, 0.195, abs(v[:, 0])) * _smooth(1.39, 0.88, v[:, 1] / s)
        )
        self.bed[: len(v), 1] -= 0.079 * arm
        self.bed[: len(v), 0] += 0.021 * arm * np.sign(v[:, 0])

    def joints(self, t):
        # Inverse kinematics in the sagittal plane: shoulder support and feet fixed.
        a = -90.0 - 27.5 * t
        hip = self.anchor + rot(X, a) @ (self.hip - self.shoulder)
        d = self.fixed_ankle - hip
        length = np.linalg.norm(d)
        direction = d / length
        along = (length**2 + self.upper**2 - self.lower**2) / (2 * length)
        knee = hip + along * direction + np.cross(direction, X) * np.sqrt(self.upper**2 - along**2)
        return a, hip, knee

    def pose(self, t):
        a, hip, knee = self.joints(t)

        def angle(x):
            return np.arctan2(-x[2], -x[1])

        thigh = angle(knee - hip) - angle(self.knee - self.hip)
        shin = angle(self.fixed_ankle - knee) - angle(self.ankle - self.knee)
        v = self.b.v
        upper = arc(v - self.hip, X, a * DEG + (thigh - a * DEG) * self.leg) + hip
        lower = (v - self.knee) @ rot(X, shin / DEG).T + knee
        lower += (v - self.ankle + self.fixed_ankle - lower) * self.foot
        pose = self.bed.copy()
        pose[: len(v)] = upper + (lower - upper) * self.shin
        pose += (self.bed - pose) * self.fixed[:, None]
        pose[: len(v), 0] += 0.033 * np.sign(v[:, 0]) * _smooth(0.86, 0.44, v[:, 1] / self.s) * self.leg
        y = pose[:, 1] - 0.006
        pose[:, 1] = 0.006 + 0.5 * (y + np.sqrt(y * y + 1.2e-5))
        return pose

    def equipment(self, t):
        return load("training-mat").bind
