"""Two symmetrical loaded hip hinges, starting from the floor. Y up, metres.

The low points are constrained by the actual handle and plate meshes. Both hands
are solved to the same rigid body. Only the simulated lifter determines how much
hip and knee flexion is needed to reach a given handle height.
"""

from functools import lru_cache

import numpy as np
from scipy.optimize import brentq
from scipy.spatial.transform import Rotation

from actions import Action
from curl import Curl, _normalized, _smooth
from fitdata import Body
from gear import Equipment, load, transform
from motion import Bound
from strength import X, Y, Z, DEG, aim, arc, rot


class Deadlift(Action):
    def __init__(self, sex):
        self.sex = sex
        b = self.b = Body(sex)
        self.rig = Bound(b)
        self.faces = self.rig.faces
        self.colors = self.palette(self.exercise)
        self.c = c = Curl(b)
        h = self.rig.scale
        self.hip = h * np.array([0.0, 0.865, -0.019])
        self.knee = h * np.array([0.080, 0.444, -0.028])
        self.ankle = h * np.array([0.080, 0.080, -0.018])
        self.shoulder = np.array([0.155, 1.326, -0.029] if c.female else [0.176, 1.377, -0.033])
        self.upper = np.linalg.norm(c.elbow - self.shoulder)
        self.stance = (0.193 if self.bell else 0.149) - self.ankle[0]
        self.rest = np.vstack([b.v, self.rig.head])
        w = self.rig.w
        leg = w[:, 62:].sum(1).A1
        high = (b.v[:, 1] - self.hip[1]) / h
        ratio = 0.75 * _smooth(0.152, 0.023, abs(high))
        self.leg = leg * (1 - ratio) + _smooth(0.12, -0.12, high) * ratio
        self.calf = w[:, 68:].sum(1).A1
        self.foot = w[:, 72:].sum(1).A1
        self.sides = []
        for idx, mir, *_ in c.parts:
            arm = w[:, 14:62].sum(1).A1
            girdle = w[:, 10:14].sum(1).A1
            arm[idx] = 1
            active = np.flatnonzero((b.v[:, 0] * mir[0] > 0) & ((arm + girdle) > 0.0001))
            self.sides.append((active, arm[active], girdle[active]))

        if self.bell:
            self.items = [load("kettlebell")]
        else:
            self.items = [
                load("trap-bar"),
                Equipment("olympic-bar", omit=("base", "sleeve_L", "sleeve_R")),
            ]
        self.depth = brentq(lambda f: self._reach(f)[5][1] - self.floor_handle, 0.45, 1.18)

    def _reach(self, f):
        # Sagittal flexion of each segment about its proximal or distal joint.
        shin_angle = (13.0 if self.bell else 11.0) * f
        thigh_angle = (-63.0 if self.bell else -55.0) * f
        pitch = (67.0 if self.bell else 58.0) * f
        knee = self.ankle + rot(X, shin_angle) @ (self.knee - self.ankle)
        hip = knee + rot(X, thigh_angle) @ (self.hip - self.knee)
        trunk = rot(X, pitch)
        # Protract the shoulder girdle slightly as the upper arms converge
        # toward a single handle in front of the torso.
        protract = 0.049 * (1.0 - _smooth(0.0, 1.0, f)) if self.bell else 0.0
        shoulder = hip + trunk @ (self.shoulder - self.hip + (Z + 0.33 * X) * protract)
        # The handle is held in a symmetrical closed grip. The bell travels
        # forward slightly as the hips come through to clear the upper thighs.
        gx = 0.046 if self.bell else 0.303
        gz = (0.052 + 0.129 * (1.0 - _smooth(0.0, 1.0, f))) if self.bell else 0.019
        width = -X if self.bell else Z
        hand_offset = self.c.center - np.array([0.0, self.c.length, 0.0])
        reach_length = np.sqrt(
            self.upper**2
            + self.c.length**2
            + 2 * self.upper * self.c.length * np.cos((9 if self.bell else 6) * DEG)
        )

        def arm_at(y):
            grip = np.array([gx, y, gz])
            d = grip - shoulder
            along = _normalized(d - width * (d @ width))
            hand = np.array([width, along, np.cross(along, width)])
            wrist = grip - hand_offset @ hand
            return grip, hand, wrist

        grip_y = brentq(
            lambda y: np.linalg.norm(arm_at(y)[2] - shoulder) - reach_length,
            shoulder[1] - 0.8,
            shoulder[1] - 0.3,
        )
        grip, hand, wrist = arm_at(grip_y)
        direction = _normalized(wrist - shoulder)
        along = (self.upper**2 - self.c.length**2 + reach_length**2) / (2 * reach_length)
        pole = np.array([1.0, 0.0, 0.08] if self.bell else [0.47, 0.0, -1.0])
        guide = _normalized(pole - direction * (pole @ direction))
        elbow = shoulder + along * direction + guide * np.sqrt(self.upper**2 - along**2)
        return hip, knee, shoulder, elbow, wrist, grip, hand, shin_angle, thigh_angle, pitch

    @lru_cache(maxsize=8)
    def joints(self, k):
        return self._reach((1.0 - k) * self.depth)

    def equipment(self, k):
        grip = self.joints(k)[5]
        if self.bell:
            return [dict(base=transform(position=grip - [0.046, 0.275, 0.0]))]
        centre = grip - [0.303, 0.158, 0.0]
        return [
            dict(base=transform(position=centre - 0.03955 * Y)),
            {
                name: transform(position=centre + sign * 0.753 * X)
                for name, sign in [("plate_L", -1), ("plate_R", 1)]
            },
        ]

    def pose(self, k):
        v = self.b.v
        hip, knee, shoulder, elbow, wrist, grip, hand, shin, thigh, pitch = self.joints(k)
        trunk = rot(X, pitch)
        pose = (self.rest - self.hip) @ trunk.T + hip
        # Blend rotations, keeping both feet independently planted through the hinge.
        thigh_pos = arc(v - self.hip, X, DEG * (pitch + (thigh - pitch) * self.leg)) + hip
        shin_pos = (v - self.ankle) @ rot(X, shin).T + self.ankle
        legs = thigh_pos + (shin_pos - thigh_pos) * self.calf[:, None]
        legs += (v - legs) * self.foot[:, None]
        legs[:, 0] += (
            np.sign(v[:, 0]) * self.stance * self.leg * _smooth(0.887, 0.116, v[:, 1] / self.rig.scale)
        )
        feet = np.column_stack(
            [v[:, 0] - np.sign(v[:, 0]) * self.ankle[0], v[:, 1], v[:, 2] - self.ankle[2]]
        )
        toe = arc(feet, Y, (12.0 if self.bell else 5.0) * DEG * np.sign(v[:, 0]))
        legs += (toe - feet) * self.foot[:, None]
        pose[: len(v)] = legs
        self._grip(pose, shoulder, elbow, wrist, grip, hand, trunk, hip)
        return pose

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
        target = aim(hand[1], direction) @ hand[0]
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


class TrapBarDeadlift(Deadlift):
    exercise = "trap-bar-deadlift"
    bell = False
    floor_handle = 0.383


class KettlebellDeadlift(Deadlift):
    exercise = "kettlebell-deadlift"
    bell = True
    floor_handle = 0.275
