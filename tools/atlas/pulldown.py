"""Symmetric lat-pulldown IK with a travelling stack pulley, metres, Y up."""

import numpy as np
from scipy.spatial.transform import Rotation
from actions import Action
from curl import Curl, _normalized, _smooth
from fitdata import Body
from motion import Bound
from strength import X, Y, Z, DEG, aim, arc, rot


class Pulldown(Action):
    exercise = "lat-pulldown"
    face_tower = np.array([-1.0, 1.0, -1.0])

    def __init__(self, sex):
        self.sex = sex
        self.b = b = Body(sex)
        self.rig = Bound(b)
        self.faces = self.rig.faces
        self.colors = self.palette(self.exercise)
        self.c = Curl(b)
        self.s = 1.065 if self.c.female else 1.052
        self.seat_drop = 0.051 if self.c.female else 0.035
        self._bind()

    def _bind(self):
        b, s, h = self.b, self.s, self.rig.scale
        v = b.v
        weights = self.rig.w.toarray()
        hip = h * np.array([0.0, 0.865, -0.019])
        knee = h * np.array([0.0, 0.444, -0.028])
        self.hip = np.array([0.0, 0.501 - self.seat_drop + 0.091, -0.360])
        self.trunk = rot(X, -11)
        thigh = rot(X, -82)
        final_knee = self.hip + s * thigh @ (knee - hip)
        rest = np.vstack([v, self.rig.head])
        posed = s * (rest - hip) @ self.trunk.T + self.hip
        lower = weights[:, 62:].sum(1)
        dy = (v[:, 1] - hip[1]) / h
        blend = 0.75 * _smooth(0.155, 0.025, np.abs(dy))
        lower = (1 - blend) * lower + blend * _smooth(0.125, -0.120, dy)
        legs = s * arc(v - hip, X, DEG * (-11 - 71 * lower)) + self.hip
        shin = weights[:, 68:].sum(1)
        # Bring both feet flat beside the central beam.
        legs = arc(legs - final_knee, X, DEG * 82 * shin) + final_knee
        stance = 0.096 * np.sign(v[:, 0]) * _smooth(0.88 * h, 0.446 * h, v[:, 1]) * lower
        legs[:, 0] += stance
        legs[:, 1] -= (legs[:, 1].min() - 0.008) * _smooth(0.44 * h, 0.09 * h, v[:, 1])
        legs[:, 2] -= 0.034 * _smooth(0.44 * h, 0.09 * h, v[:, 1])
        top = 0.501 - self.seat_drop
        seat = _smooth(0.23, 0.15, np.abs(legs[:, 0])) * _smooth(-0.103, -0.146, legs[:, 2])
        legs[:, 1] += np.maximum(0.0, top - legs[:, 1] - 0.004) * seat
        posed[: len(v)] = legs
        neck = self.hip + s * self.trunk @ (np.array([0.0, 1.465, -0.023]) * h - hip)
        head = _smooth(1.39, 1.525, rest[:, 1] / h) * _smooth(0.14, 0.085, np.abs(rest[:, 0]))
        self.base = arc(posed - neck, X, DEG * 10 * head) + neck
        self.shoulder = np.array([0.155, 1.326, -0.029] if self.c.female else [0.176, 1.377, -0.033])
        self.socket = self.hip + s * self.trunk @ (self.shoulder - hip)
        self.arm_length = s * np.linalg.norm(self.c.elbow - self.shoulder)
        self.grip_length = s * np.linalg.norm(self.c.center)
        self.width = 0.412 if self.c.female else 0.421
        self.grip_slope = 0.14
        self.slope = (self.width - 0.327) * self.grip_slope
        span = self.arm_length + self.grip_length - 0.001
        shoulder = self._shoulder(0.0)
        self.top = (
            shoulder[1]
            + np.sqrt(span**2 - (self.width - shoulder[0]) ** 2 - (0.224 + shoulder[2]) ** 2)
            + self.slope
        )
        self.bottom = self.socket[1] - 0.018
        self.parts = []
        for idx, mir, orig, local, flex, _, _ in self.c.parts:
            sel = np.flatnonzero((b.v[:, 0] * mir[0] > 0) & (weights[:, 10:62].sum(1) > 0.0002))
            hum = weights[sel, 14:62].sum(1)
            girdle = weights[sel, 10:62].sum(1)
            lat = b.key[sel] == "latissimus_dorsi"
            # Keep broad muscle fibres attached to the back. Only the narrow
            # upper insertion follows the humerus through its whole arc.
            hum[lat] = np.minimum(hum[lat], 0.40 * _smooth(1.105 * h, 1.314 * h, b.v[sel[lat], 1]))
            girdle[lat] = np.minimum(girdle[lat], hum[lat] + 0.08)
            self.parts.append((idx, mir, orig, local, flex, sel, hum, girdle))

    def _shoulder(self, k):
        return self.socket + np.array([0.004 - 0.009 * k, 0.025 - 0.029 * k, 0.012 - 0.022 * k])

    def _bar(self, k):
        return np.array(
            [
                0.0,
                self.top + (self.bottom - self.top) * k,
                0.224 + 0.058 * k + (0.024 if self.c.female else 0.016) * k**3,
            ]
        )

    def joints(self, k):
        s = self.s
        c = self.c
        goal = self._bar(k) * self.face_tower + np.array([self.width, -self.slope, 0.0])
        shoulder = self._shoulder(k)
        d = goal - shoulder
        u = _normalized(d)
        pole = (
            X * (0.64 - 0.40 * k + (0.55 if self.c.female else 0.45) * k**3 - 0.46 * np.sin(np.pi * k))
            - Y * (0.43 + 0.57 * k)
            - Z * (0.06 + 0.08 * k)
        )
        bend_dir = _normalized(pole - u * (pole @ u))
        along = (self.arm_length**2 - self.grip_length**2 + d @ d) / (2 * np.linalg.norm(d))
        elbow = shoulder + along * u + np.sqrt(max(0.0, self.arm_length**2 - along**2)) * bend_dir
        distal = _normalized(goal - elbow)
        width = _normalized(-X + self.grip_slope * Y)
        inter = _normalized(width - distal * (width @ distal))
        side = np.cross(distal, inter)
        hand = np.array([width, np.cross(width, side), side])
        wrist = goal - s * (c.center - Y * c.length) @ hand
        return shoulder, elbow, wrist, goal, hand

    def pose(self, k):
        s, c = self.s, self.c
        shoulder, elbow, wrist, goal, hand = self.joints(k)
        width = hand[0]
        upper = _normalized(elbow - shoulder)
        rise = aim(self.trunk @ (c.elbow - self.shoulder), upper)
        rv = Rotation.from_matrix(rise).as_rotvec()
        turn = rise @ self.trunk
        distal = _normalized(wrist - elbow)
        inter = _normalized(width - distal * (width @ distal))
        # The elbow crease faces the forearm. Rotate the humerus about
        # its long axis without moving either end of the upper arm.
        anterior = turn @ Z
        normal = _normalized(anterior - upper * (upper @ anterior))
        direction = _normalized(distal - upper * (upper @ distal))
        roll = np.arctan2(upper @ np.cross(normal, direction), normal @ direction)
        turn = rot(upper, roll / DEG) @ turn
        # Spread pronation over the forearm, keeping the grip rigid.
        old = c.rest @ turn.T
        bend = aim(old[1], distal)
        phi = Rotation.from_matrix(bend).as_rotvec()
        target = bend @ old[0]
        twist = np.arctan2(distal @ np.cross(target, inter), target @ inter)
        body = self.base.copy()
        for idx, mir, orig, local, flex, sel, hum, girdle in self.parts:
            p = body[sel] * mir - self.socket
            rotation = hum + 0.22 * (1 - k) * (girdle - hum)
            p = arc(p, _normalized(rv), np.linalg.norm(rv) * rotation)
            body[sel] = (p + self.socket + (shoulder - self.socket) * girdle[:, None]) * mir
            arm = s * (orig - c.elbow) @ turn.T
            bent = arc(arm, _normalized(phi), flex * np.linalg.norm(phi))
            bent = arc(bent, distal, twist * _smooth(0.015, c.length * 0.94, local[:, 1]))
            posed = elbow + bent
            posed += (wrist - elbow - s * c.length * distal) * _smooth(0.01, c.length, local[:, 1])[
                :, None
            ]
            contact = goal + s * (local - c.center) @ hand
            posed += (contact - posed) * _smooth(c.length * 0.74, c.length - 0.005, local[:, 1])[:, None]
            body[idx] = posed * mir
        return body * self.face_tower

    def _lift(self, k):
        _, y, z = self._bar(k)
        return 0.5 * (np.hypot(2.074 - y - 0.105, z - 0.202) - 0.126)

    def equipment(self, k):
        def t(x, y, z):
            m = np.eye(4)
            m[:3, 3] = [x, y, z]
            return m

        _, y, z = self._bar(k)
        lift = self._lift(k)
        return dict(
            base=np.eye(4),
            lat_bar=t(0.0, y + 0.064, z),
            selector=t(0.0, 0.605 + lift, -0.770),
            leader_sheave=t(0.0, 0.949 + lift, -0.770),
            row_handle=t(0.0, 0.403, -0.115),
            thigh_support=t(0.0, 0.488 - self.seat_drop, 0.079),
        )

    def warp_part(self, key, vertices, k):
        if key == "lat_bar":
            # Fit a shallower grip bend at the same handle socket. The
            # bar, grips, palms and forearms share the same inclination.
            v = vertices.copy()
            u = np.abs(v[:, 0]) - 0.327
            h = v[:, 1] + 0.064
            a = np.arctan(0.37) - np.arctan(self.grip_slope)
            blend = _smooth(-0.009, 0.012, u)
            v[:, 0] += np.sign(v[:, 0]) * blend * (u * (np.cos(a) - 1) - h * np.sin(a))
            v[:, 1] += blend * (u * np.sin(a) + h * (np.cos(a) - 1))
            return v
        if key != "base":
            return vertices
        v = vertices.copy()
        x, y, z = vertices.T
        # Adjust the post height and the upholstered seat together.
        cushion = (z > 0.121) & (y < 0.52) & (y > 0.17)
        v[cushion, 1] -= self.seat_drop
        # Terminal cable ring, then the two-to-one travelling pulley.
        cable = (np.abs(x) < 0.005) & (np.abs(y - 1.948) < 0.005) & (np.abs(z - 0.202) < 0.005)
        _, bar_y, bar_z = self._bar(k)
        v[cable, 1] += bar_y - 1.843
        v[cable, 2] += bar_z - 0.202
        around = (np.abs(x) < 0.005) & (np.abs(y - 0.921) < 0.034) & (np.abs(z + 0.770) < 0.061)
        v[around, 1] += self._lift(k)
        return v
