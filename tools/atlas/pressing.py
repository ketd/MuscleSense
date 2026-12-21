"""Incline dumbbell press against the actual 40-degree training bench."""

import numpy as np
from strength import Strength, X, Y, Z, rot, arc, DEG, _normalized, _smooth


class InclinePress(Strength):
    def __init__(self, sex):
        super().__init__(sex, "lateral-raise")
        # Assemble seated legs from foot contact toward the hip.
        v = self.b.v
        rest = np.vstack([v, self.rig.head])
        s = self.rig.scale
        hip = s * np.array([0, 0.865, -0.019])
        knee = s * np.array([0, 0.444, -0.028])
        ankle = s * np.array([0, 0.080, -0.018])
        shin = rot(X, 7)
        # Set the hip according to pad thickness, then solve for femur pitch.
        hip_final = np.array([0, 0.545 if sex == "male" else 0.549, 0.321])
        ankle_final = np.array([0, ankle[1], 0])
        knee_final = ankle_final + shin @ (knee - ankle)
        pitch = np.arccos((hip_final[1] - knee_final[1]) / np.linalg.norm(hip - knee)) + np.arctan2(
            (hip - knee)[2], (hip - knee)[1]
        )
        pitch = -pitch / DEG
        thigh = rot(X, pitch)
        knee_final = hip_final + thigh @ (knee - hip)
        ankle_final = knee_final + shin @ (ankle - knee)
        self.trunk = rot(X, -50)
        base = (rest - hip) @ self.trunk.T + hip_final
        w = self.rig.w
        leg = w[:, 62:].sum(1).A1
        h = (v[:, 1] - hip[1]) / s
        blend = 0.8 * _smooth(0.16, 0.029, abs(h))
        leg = leg * (1 - blend) + blend * _smooth(0.14, -0.11, h)
        primary = arc(v - hip, X, DEG * (-50 + (pitch + 50) * leg)) + hip_final
        lower = (v - knee) @ shin.T + knee_final
        foot = v - ankle + ankle_final
        # Lock the feet and blend the lower leg into the top of the knee.
        lower += (foot - lower) * w[:, 72:].sum(1).A
        base[: len(v)] = primary + (lower - primary) * w[:, 68:].sum(1).A
        base[: len(v), 0] += np.sign(v[:, 0]) * 0.145 * _smooth(0.85, 0.54, v[:, 1] / s) * leg
        # Seat flat, backrest at 40 degrees. Match upper back and occiput to the pad.
        normal = self.trunk @ Z
        chest = 0.004 if sex == "male" else 0.010
        rest_h = rest[:, 1] / s
        base -= np.outer(chest * _smooth(0.94, 1.21, rest_h), normal)
        distance = (base[len(v) :] - [0, 0.333, 0.234]) @ normal
        base -= np.outer((distance.min() - 0.109) * _smooth(1.37, 1.545, rest_h), normal)
        self.base = base
        self.S = (self.shoulder - hip) @ self.trunk.T + hip_final - chest * normal

    def drives(self, t):
        # Flat seat and a 40° backrest. Keep the shoulder blades on the pad;
        # the load rises above the shoulders without a forward shoulder shrug.
        shift = self.trunk @ np.array([-0.002 * t, 0.002 * t, 0.0])
        angle = DEG * (113 - 108 * t)
        upper = _normalized(np.array([0.79 * np.sin(angle), np.cos(angle), 0.613 * np.sin(angle)]))
        elbow = self.S + shift + self.L * upper
        # Compensate half the hand-to-handle offset. This minimises the larger
        # of the horizontal distances from wrist to elbow and load to elbow.
        width = _normalized(-X + 0.18 * (1 - t) * Z)
        offset = width * self.c.center[0] + np.cross(Y, width) * self.c.center[2]
        arm = _normalized(Y - offset / (self.c.length + self.c.center[1]))
        width = _normalized(width - arm * (arm @ width))
        return shift, upper, elbow, np.array([width, arm, np.cross(arm, width)])

    def pose(self, k):
        xyz = super().pose(k)
        # Strength grounds the mesh after skinning. Correct only the contact
        # surface along the back-pad normal, never the grip or the elbow.
        body = xyz[: len(self.b.v) + len(self.rig.head)]
        normal = self.trunk @ Z
        local = body - [0.0, 0.333, 0.234]
        depth = local @ normal
        along = local @ (self.trunk @ Y)
        lateral = np.abs(local[:, 0])
        back = (lateral < 0.135) & (along > 0.42) & (along < 0.61)
        contact = _smooth(0.153, 0.130, depth) * _smooth(0.175, 0.135, lateral)
        contact *= _smooth(0.31, 0.42, along) * _smooth(0.69, 0.61, along)
        adjust = (0.109 - depth[back].min()) * contact
        head = np.arange(len(body)) >= len(self.b.v)
        neck = _smooth(1.405, 1.535, self.b.v[:, 1] / self.rig.scale)
        adjust += (0.109 - depth[head].min()) * np.r_[neck, np.ones(len(self.rig.head))]
        body += np.outer(adjust, normal)
        return xyz
