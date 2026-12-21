"""Chest fly on a wide dual-pulley variant of the functional trainer."""

import numpy as np
from chest_press import PressRig
from curl import _normalized, _smooth
from gear import transform
from strength import X, Y, Z, DEG, arc, rot


class CableFly(PressRig):
    exercise = "cable-fly"
    # The same two columns on a wider cross member provide forearm clearance.
    extension = 0.525
    tower = 0.526 + extension
    swivel = 0.3105

    def _bind(self):
        self.s = 1.0
        b, h = self.b, self.rig.scale
        weights = self.rig.w.toarray()
        hip = np.array([0.0, 0.865, -0.019]) * h
        self.hip = hip + np.array([0.0, -0.026, 0.917])
        self.trunk = rot(X, 8)
        rest = np.vstack([b.v, self.rig.head])

        def turn(p):
            return self.hip + self.trunk @ (p - hip)

        base = self.hip + (rest - hip) @ self.trunk.T
        v = b.v
        lower = weights[:, 62:].sum(1)
        shin = weights[:, 68:].sum(1)
        foot = weights[:, 72:].sum(1)
        knee = np.array([0, 0.444, -0.028]) * h
        ankle = np.array([0, 0.080, -0.018]) * h
        # Staggered stance. Counter-rotate the foot about the ankle after
        # shaping each knee, then set both soles on the same support plane.
        for sign, femur, shank in [(1, -21, -6), (-1, 1, 25)]:
            idx = np.flatnonzero(v[:, 0] * sign > 0)
            F = rot(X, femur)
            R = rot(X, shank)
            k = self.hip + F @ (knee - hip)
            a = k + R @ (ankle - knee)
            legs = arc(v[idx] - hip, X, DEG * (8 + (femur - 8) * lower[idx])) + self.hip
            legs = arc(legs - k, X, DEG * (shank - femur) * shin[idx]) + k
            legs = arc(legs - a, X, -shank * DEG * foot[idx]) + a
            legs[:, 1] -= (legs[:, 1].min() - 0.007) * _smooth(0.50, 0.09, v[idx, 1] / h)
            legs[:, 0] += 0.077 * sign * _smooth(0.88, 0.09, v[idx, 1] / h) * lower[idx]
            base[idx] = legs
        neck = turn(np.array([0, 1.465, -0.023]) * h)
        head = _smooth(1.39, 1.525, rest[:, 1] / h) * _smooth(0.14, 0.085, abs(rest[:, 0]))
        self.base = arc(base - neck, X, -DEG * 7 * head) + neck
        self.bind_arms(weights, turn)
        # Equal-height carriages on actual 51 mm detents, just above the shoulders.
        self.height = 0.230 + 0.051 * (22 if self.c.female else 23)
        self.pivot = np.array([self.tower, self.height, self.swivel])
        self.radius = np.sqrt(
            self.arm_length**2
            + self.grip_length**2
            + 2 * self.arm_length * self.grip_length * np.cos(24 * DEG)
        )
        self.start = self._line(0)[2]

    def joints(self, k):
        S = self.socket + np.array([-0.013, 0, 0.031]) * k
        end = np.arcsin((0.066 - S[0]) / np.sqrt(self.radius**2 - 0.088**2))
        swing = DEG * 68 * (1 - k) + k * end
        dy = -0.089 + 0.001 * k
        goal = (
            S + np.sqrt(self.radius**2 - dy**2) * np.array([np.sin(swing), 0.0, np.cos(swing)]) + dy * Y
        )
        pole = np.array([np.cos(swing), -0.45, -np.sin(swing)])
        _, E, _, _, _ = self.solve(S, goal, pole, Y)
        # D-handle pins are orthogonal to the taut cable and the forearm.
        u = self._direction(goal)
        width = _normalized(np.cross(u, goal - E))
        if width[1] < 0:
            width = -width
        return self.solve(S, goal, pole, width)

    def _direction(self, goal):
        d = goal - self.pivot
        outlet = self.pivot + 0.098 * _normalized(d * ([1, 0, 1]))
        return _normalized(goal - outlet)

    def _line(self, k):
        _, _, _, goal, hand = self.joints(k)
        direction = self._direction(goal)
        # Let the stirrup roll around its grip pin as the wrists approach.
        # This keeps the eye and snap hook clear of the ulnar forearm.
        direction = rot(hand[0], -18 * k**2) @ direction
        hook = goal - 0.205 * direction
        offset = hook - self.pivot
        angle = np.arctan2(offset[0], offset[2]) / DEG
        outlet = self.pivot + 0.098 * (rot(Y, angle) @ Z)
        return angle, hook, np.linalg.norm(hook - outlet), hand[0], direction

    def _lift(self, k):
        return 0.5 * (self._line(k)[2] - self.start)

    def equipment(self, k):
        _, hook, _, width, d = self._line(k)
        lift = self._lift(k)
        m = {"base": np.eye(4)}
        for label, sign in [("L", -1), ("R", 1)]:
            mir = np.array([sign, 1.0, 1.0])
            col = self.tower * sign
            m["plates_" + label] = transform(position=[col, 0.503 + lift, -0.2465])
            m["travel_" + label] = transform(position=[col, 0.831 + lift, -0.2465])
            m["carriage_" + label] = transform(position=[col + 0.084 * sign, self.height, 0.2385])
            w = width * mir
            y = -d * mir
            m["stirrup_" + label] = transform(np.array([w, y, np.cross(w, y)]).T, hook * mir)
        return m

    def warp_part(self, key, vertices, k):
        if key != "base" and not key.startswith("carriage_"):
            return vertices
        v = vertices.copy()
        angle, hook, length, _, _ = self._line(k)
        if key != "base":
            s = 1 if key.endswith("R") else -1
            center = np.array([-0.084 * s, 0, 0.072])
            idx = vertices[:, 2] > 0.101
            v[idx] = (vertices[idx] - center) @ rot(Y, s * angle).T + center
            return v
        x, y, z = vertices.T
        # Only lengthen the crossbars. Preserve the rear accessory plate.
        v[:, 0] += self.extension * np.sign(x) * _smooth(0.252, 0.298, abs(x))
        cable = abs(abs(x) - 0.526) < 0.0041
        moving = cable & (y > 0.779) & (y < 0.84) & (abs(z + 0.2465) < 0.051)
        v[moving, 1] += 0.5 * (length - self.start)
        for sign, initial in [(-1, 1.352), (1, 1.046)]:
            mir = np.array([sign, 1.0, 1.0])
            side = cable & (x * sign > 0)
            anchor = side & (abs(z - 0.2845) < 0.005) & (abs(y - initial + 0.104) < 0.005)
            v[anchor, 1] += self.height - initial
            rotating = side & (z > 0.353) & (abs(y - initial) < 0.056)
            end = rotating & (z > 0.498)
            v[rotating, 1] += self.height - initial
            pivot = mir * self.pivot
            v[rotating] = (v[rotating] - pivot) @ rot(Y, sign * angle).T + pivot
            v[end] += hook * mir - (pivot + 0.195 * (rot(Y, sign * angle) @ Z))
        return v
