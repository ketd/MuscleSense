"""Free-weight shoulder, back, hip-hinge and core lessons. +Y up, +Z anterior."""

import numpy as np
from functools import lru_cache
from scipy.optimize import brentq
from actions import Action
from deadlift import TrapBarDeadlift
from gear import Equipment, load, transform, grip
from floorwork import Bridge
from strength import Strength, X, Y, Z, DEG, _normalized, rot, arc, _smooth


def hand_frame(direction, axis):
    a = _normalized(np.asarray(direction))
    width = _normalized(axis - a * (axis @ a))
    return np.array([width, a, np.cross(a, width)])


class Upper(Strength):
    bent = False
    tool = "hex-dumbbell"

    def __init__(self, sex):
        super().__init__(sex, "bent-over-row" if self.bent else "lateral-raise")
        self.exercise = type(self).move
        self.row = False
        self.gear = self.c.bell
        if self.tool == "hex-dumbbell":
            self.items = [load(self.tool)] * 2
        elif self.tool == "olympic-bar":
            self.items = [Equipment(self.tool, omit=("plate_L", "plate_R"))]
        else:
            self.items = [load(self.tool)]

    def pose(self, t):
        out = super().pose(self.count * np.arccos(1 - 2 * t) / (2 * np.pi))
        attached = out[len(self.base) :]
        if self.tool == "hex-dumbbell":
            self.devices = [
                obj.place(grip(self.gear, p))
                for obj, p in zip(self.items, np.split(attached, 2), strict=True)
            ]
        else:
            self.devices = self.locate(attached.mean(0), t)
        return out[: len(self.base)]

    def locate(self, center, t):
        return [self.items[0].place(transform(position=center - 0.225 * Y))]

    def equipment(self, t):
        return self.devices

    def station(self, upper, fore, axis, shift=None):
        shift = np.zeros(3) if shift is None else shift
        u = _normalized(upper)
        return shift, u, self.S + shift + self.L * u, hand_frame(fore, axis)


class DBPress(Upper):
    move = "db-shoulder-press"

    def drives(self, t):
        a = (95 - 89 * t) * DEG
        u = np.array([0.90 * np.sin(a), np.cos(a), 0.436 * np.sin(a)])
        return self.station(u, Y - 0.035 * Z, -X + 0.14 * (1 - t) * Z, (Y * 0.025 - X * 0.009) * t)


class FrontRaise(Upper):
    move = "db-front-raise"

    def drives(self, t):
        d = (15 + 75 * t) * DEG
        x = 0.225 * (1 - t) + 0.075 * t
        upper = np.array([x, -np.cos(d), np.sin(d)])
        arm = np.array([x, -np.cos(d + 0.10), np.sin(d + 0.10)])
        return self.station(upper, arm, -X, Y * 0.012 * t)


class BarRaise(FrontRaise):
    tool = "olympic-bar"
    move = "bar-front-raise"

    def drives(self, t):
        d = (16 + 72 * t) * DEG
        share = (0.226 - self.S[0]) / (self.L + self.c.center[1])
        return self.station(
            np.array([share, -np.cos(d), np.sin(d)]),
            np.array([share, -np.cos(d + 0.055), np.sin(d + 0.055)]),
            -X,
            Y * 0.010 * t,
        )


class RearRaise(Upper):
    move = "rear-fly"
    bent = True

    def drives(self, t):
        ang = (8 + 77 * t) * DEG
        # In the bottom position gravity points down. Sweep toward the scapular plane.
        upper = _normalized(np.array([np.sin(ang), -np.cos(ang), -0.12 * t]))
        fore = rot(Z, -14) @ upper
        return self.station(upper, fore, Z, self.trunk @ Z * (0.02 - 0.031 * t))


class Kickback(Upper):
    move = "triceps-kickback"
    bent = True

    def drives(self, t):
        q = (4 + 78 * t) * DEG
        return self.station(
            np.array([0.27, -0.102, -1.0]),
            np.array([0.036, -np.cos(q), -np.sin(q)]),
            np.array([0.0, -np.sin(q), np.cos(q)]),
        )


class DBRow(Upper):
    move = "db-row"
    bent = True

    def drives(self, t):
        shift = self.trunk @ np.array([-0.005 * t, 0.002 * t, 0.010 - 0.029 * t])
        p = DEG * (3 + 89 * t)
        u = np.array([0.3, -np.cos(p), -np.sin(p)])
        angle = DEG * (3 + 20 * t)
        return self.station(u, [0.126, -np.cos(angle), np.sin(angle)], Z, shift)


class Shrug(Upper):
    move = "db-shrug"

    def drives(self, t):
        v = np.array([0.22, -1.0, 0.115])
        return self.station(v, v, Z, np.array([-0.007 * t, 0.064 * t, 0.003]))


class SmithShrug(Upper):
    tool = "smith-machine"
    move = "smith-shrug"

    def drives(self, t):
        v = np.array([0.14, -1.0, 0.243])
        return self.station(v, v, -X, np.array([0, 0.062 * t, 0.027 - 0.062 * t * np.tan(7 * DEG)]))

    def locate(self, center, t):
        gear = self.items[0]
        p = gear.bind["carriage"][:3, 3]
        z = p[2] - (center[1] - p[1]) * np.tan(7 * DEG)
        setup = gear.place(transform(position=Z * (center[2] - z)))
        setup["carriage"] = transform(position=center)
        for key in ("stop_L", "stop_R"):
            setup[key][:3, 3] -= 0.087 * np.array([0, 1, -np.tan(7 * DEG)])
        return [setup]


class Reverse(Upper):
    move = "reverse-curl"
    tool = "olympic-bar"

    def drives(self, t):
        angle = (24 + 93 * t) * DEG
        return self.station(
            self.c.elbow - self.shoulder + 0.004 * Z, [0.0, -np.cos(angle), np.sin(angle)], -X, Z * 0.024
        )


class EZCurl(Upper):
    move = "ez-curl"
    tool = "ez-bar"

    def drives(self, t):
        pitch = (19 + 108 * t) * DEG
        axis = rot(X, -pitch - 90) @ _normalized(np.array([0.113, -0.083, 0]))
        d = (
            0.2325
            - self.S[0]
            - self.c.center[0] * axis[0]
            - self.c.center[2] * np.cross(np.array([0.0, -np.cos(pitch), np.sin(pitch)]), axis)[0]
        ) / self.L
        return self.station(
            np.array([d, -np.sqrt(1 - d * d), 0]), [0.0, -np.cos(pitch), np.sin(pitch)], axis, Z * 0.026
        )

    def locate(self, center, t):
        eased = 0.45 * t * t * (3 - 2 * t) + 0.55 * t
        a = rot(X, -109 - 108 * eased)
        return [self.items[0].place(transform(a, center - a @ np.array([0, 0.0575, 0])))]


class RDL(TrapBarDeadlift):
    exercise = "romanian-deadlift"

    def __init__(self, sex):
        super().__init__(sex)
        self.items = [load("olympic-bar")]
        self.bell = True

    @lru_cache(maxsize=8)
    def joints(self, t):
        pitch = 61 * t
        thigh = -30 * t
        shin = 3 * t
        knee = self.ankle + rot(X, shin) @ (self.knee - self.ankle)
        hip = knee + rot(X, thigh) @ (self.hip - self.knee)
        shoulder = hip + rot(X, pitch) @ (self.shoulder - self.hip) + Z * 0.012
        target_z = 0.107 + 0.009 * t
        width = -X
        length = np.sqrt(
            self.upper**2 + self.c.length**2 + 2 * self.upper * self.c.length * np.cos(7 * DEG)
        )

        def solve(y):
            handle = np.array([0.246, y, target_z])
            axis = handle - shoulder
            hand = hand_frame(np.array([0.0, axis[1], axis[2]]), width)
            wrist = handle - (self.c.center - Y * self.c.length) @ hand
            return handle, wrist, hand

        y = brentq(
            lambda y: np.linalg.norm(solve(y)[1] - shoulder) - length,
            shoulder[1] - 0.82,
            shoulder[1] - 0.35,
        )
        handle, wrist, hand = solve(y)
        direction = _normalized(wrist - shoulder)
        pole = X - 0.5 * Z
        pole = _normalized(pole - direction * (direction @ pole))
        x = (self.upper**2 + length**2 - self.c.length**2) / (2 * length)
        e = shoulder + x * direction + np.sqrt(self.upper**2 - x**2) * pole
        return hip, knee, shoulder, e, wrist, handle, hand, shin, thigh, pitch

    def equipment(self, t):
        p = self.joints(t)[5]
        return [self.items[0].place(transform(position=p - 0.246 * X - 0.225 * Y))]


LESSONS = {
    cls.move: (cls, (duration, angle, elev, keys))
    for cls, duration, angle, elev, keys in [
        (DBPress, 4, 31, 10, 14),
        (FrontRaise, 3.8, 38, 10, 12),
        (BarRaise, 4, 31, 12, 14),
        (RearRaise, 4, 150, 26, 13),
        (Kickback, 3.6, 114, 14, 12),
        (DBRow, 4, 130, 21, 14),
        (Shrug, 3, 151, 14, 5),
        (SmithShrug, 3, 146, 12, 5),
        (Reverse, 3.8, 38, 14, 12),
        (EZCurl, 3.8, 32, 12, 14),
    ]
}
LESSONS[RDL.exercise] = (RDL, (4.3, 57, 13, 14))

from chest_press import PressRig
from floorwork import ElevatedPushup, FlatPress


class Pullup(PressRig):
    exercise = "pull-up"
    plant_feet = False
    underhand = False

    def _bind(self):
        self.s = 1.0
        self.items = [load("power-rack")]
        self.trunk = np.eye(3)
        self.base = np.vstack([self.b.v, self.rig.head])
        self.bind_arms(self.rig.w.toarray(), lambda p: p)
        self.gx = 0.243 if self.underhand else 0.325
        reach = self.arm_length + self.grip_length - 0.007
        self.start = np.sqrt(reach**2 - (self.gx - self.socket[0]) ** 2 - 0.135**2)

    def goal(self, t):
        return self.socket + np.array(
            [self.gx - self.socket[0], self.start * (1 - t) + 0.105 * t, 0.135 + 0.051 * t]
        )

    def joints(self, t):
        target = self.goal(t)
        pole = (0.14 if self.underhand else 1.1) * X - 0.78 * Y - (0.67 if self.underhand else 0.30) * Z
        return self.solve(self.socket, target, pole, X if self.underhand else -X)

    def pose(self, t):
        p = super().pose(t)
        x, y, z = self.goal(t)
        # Face the rack from outside. Both hands remain on the knurled front bar.
        return p * [-1, 1, -1] + [0, 2.19 - y, 0.5797 + z]

    def equipment(self, t):
        return self.items[0].bind


class Chinup(Pullup):
    exercise = "chin-up"
    underhand = True


class Decline(ElevatedPushup):
    exercise = "decline-push-up"
    hand_level = 0.0
    foot_level = 0.20

    def __init__(self, sex):
        super().__init__(sex)
        self.exercise = "decline-push-up"
        self.items = [load("step-platform")]
        self.turn = rot(X, np.arcsin(0.2 / (1.364 * self.rig.scale - self.hinge[2])) / DEG)
        self.deck = self.hinge[2] + (1.364 * self.rig.scale - self.hinge[2]) * self.turn[2, 2]
        self.hand_rest = self.hand_rest - 0.2 * Y

    def pose(self, t):
        return super().pose(t) + 0.20 * Y

    def equipment(self, t):
        return self.items[0].place(transform(position=Z * self.hinge[2]))


class BandBridge(Bridge):
    exercise = "band-bridge"

    def __init__(self, sex):
        super().__init__(sex)
        self.items = [load("training-mat"), Equipment("mini-band", warp=self.band)]

    def band(self, key, v, t):
        # Map the unstretched loop to two thigh arcs and two straight spans.
        q = v.copy()
        a = np.arctan2(v[:, 2], v[:, 0])
        half = 0.114 + 0.009 * t
        radius = 0.077 if self.sex == "male" else 0.083
        q[:, 0] = radius * np.cos(a) + half * np.clip(np.cos(a) * 12, -1, 1)
        q[:, 2] = radius * np.sin(a) + (np.hypot(v[:, 0], v[:, 2]) - 0.094) * np.sin(a)
        q[:, 0] += (np.hypot(v[:, 0], v[:, 2]) - 0.094) * np.cos(a)
        q[:, 1] -= 0.025
        return q

    def pose(self, t):
        p = super().pose(t)
        v = self.b.v
        p[: len(v), 0] += 0.009 * t * np.sign(v[:, 0]) * _smooth(0.86, 0.50, v[:, 1] / self.s) * self.leg
        return p

    def equipment(self, t):
        _, h, k = self.joints(t)
        angle = np.arctan2((k - h)[2], (k - h)[1])
        return [self.items[0].bind, dict(base=transform(rot(X, angle / DEG), h * 0.26 + k * 0.74))]


class Crunch(Bridge):
    exercise = "crunch"
    hand_level = None

    def __init__(self, sex):
        super().__init__(sex)
        self.items = [load("training-mat")]
        self.start = super().pose(0.0)
        # Recess fascia over the rectus as in the interactive plank lesson.
        x, h, z = (self.b.v / self.s).T
        sheath = np.isin(
            self.b.key,
            ["connective_tissue", "external_oblique", "internal_oblique", "transversus_abdominis"],
        )
        view = (
            _smooth(0.106, 0.068, abs(x))
            * _smooth(0.012, 0.059, z)
            * _smooth(0.83, 0.91, h)
            * _smooth(1.31, 1.23, h)
        )
        self.start[: len(x), 1] -= 0.029 * view * sheath

    def pose(self, t):
        # Roll the upper trunk toward the thighs without pulling on the neck.
        p = self.start.copy()
        v = self.source / self.s
        pivot = np.array([0.0, 0.067, -0.083]) * self.s
        bend = _smooth(0.99, 1.29, v[:, 1])
        arm = np.r_[self.rig.w[:, 10:62].sum(1).A1, np.zeros(len(self.rig.head))]
        bend += arm * (1 - bend)
        rest = p - pivot
        p = arc(rest, X, DEG * 26 * t * bend) + pivot
        lift = 0.12 * t * arm * _smooth(1.35, 0.75, v[:, 1])
        p[:, 1] += lift
        p[:, 2] += 0.033 * t * arm
        return p


class LyingExtension(FlatPress):
    def __init__(self, sex):
        super().__init__(sex)
        self.exercise = "skullcrusher"

    def drives(self, t):
        u = _normalized(np.array([0.077, 1, -0.056]))
        e = self.S + self.L * u
        angle = (9 + 82 * t) * DEG
        arm = _normalized(np.array([0.019, np.cos(angle), -np.sin(angle)]))
        axis = np.array([0, -np.sin(angle), -np.cos(angle)])
        return np.zeros(3), u, e, hand_frame(arm, axis)

    def pose(self, t):
        return super().pose(t)

    def equipment(self, t):
        return self.hand_frames + [self.items[2].bind]


class BoxSquat(Action):
    exercise = "box-squat"

    def __init__(self, sex):
        super().__init__(sex, "squat", 120)
        self.exercise = "box-squat"
        self.items = [load("plyo-box")]
        self.samples = [super(BoxSquat, self).pose(i) for i in range(62)]
        rear = (self.b.key == "gluteus_maximus") & (abs(self.b.v[:, 0]) < 0.121)
        heights = np.array([x[: len(rear)][rear, 1].min() for x in self.samples])
        # Keep the foam on the side of the lifter behind the shins.
        self.end = np.interp(0.508, heights[::-1], np.arange(62)[::-1])
        d = np.linalg.norm(np.diff(np.array(self.samples)[:, ::90], axis=0), axis=(1, 2))
        arc = np.r_[0, d.cumsum()]
        self.f = arc / np.interp(self.end, np.arange(len(arc)), arc)

    def pose(self, t):
        k = np.interp(t, self.f, np.arange(len(self.f)))
        i = min(int(k), 60)
        return self.samples[i] * (i + 1 - k) + self.samples[i + 1] * (k - i)

    def equipment(self, t):
        return self.items[0].place(transform(position=-Z * 0.343))


LESSONS.update(
    {
        c.exercise: (c, cam)
        for c, cam in [
            (Pullup, (4.0, 21.0, 11.0, 16)),
            (Chinup, (4.0, 34.0, 11.0, 16)),
            (BandBridge, (4.0, 56.0, 17.0, 11)),
            (Crunch, (3.6, 55.0, 16.0, 10)),
            (Decline, (4.0, 66.0, 16.0, 11)),
            (BoxSquat, (4.0, 52.0, 12.0, 13)),
        ]
    }
)
LESSONS["skullcrusher"] = (LyingExtension, (4.0, 60.0, 24.0, 13))
