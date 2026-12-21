"""Seated anatomical rig and the leg-extension machine in GLB coordinates.

Y up, +Z forward. Parameter k goes from the seated rest position to the top
of a single repetition. Device frame, axial pivot and loaded positions are
all in metres in the original GLB coordinate system.
"""

import numpy as np

from actions import Action
from curl import Curl, _normalized, _smooth
from fitdata import Body
from motion import Bound
from strength import X, Y, Z, DEG, aim, arc, rot


class LegExtension(Action):
    exercise = "leg-extension"
    source_pivot = np.array([0.464, 0.623, 0.192])
    origin = np.array([0.077, 0.0, 0.0])
    knee = np.array([0.0, 0.642, 0.227])
    pivot = np.array([source_pivot[0], *knee[1:]])
    # Local roller centre relative to the arm's mechanical axis.
    roller = np.array([0.0, -0.418, 0.139])

    def __init__(self, sex):
        self.sex = sex
        self.b = b = Body(sex)
        self.rig = Bound(b)
        self.faces = self.rig.faces
        self.colors = self.palette(self.exercise)
        self.size = 1.02 if sex == "female" else 1.03
        self.retraction = 0.149 if sex == "female" else 0.135
        self.back_offset = 0.051 if sex == "female" else 0.018
        self._bind()

    def _bind(self):
        b, s, h = self.b, self.size, self.rig.scale
        v = b.v
        w = self.rig.w.toarray()
        hip = h * np.array([0.0, 0.865, -0.019])
        self.knee_rest = h * np.array([0.0, 0.444, -0.028])
        trunk = rot(X, -14)
        hip_final = self.knee + s * rot(X, -90) @ (hip - self.knee_rest)
        rest = np.vstack([v, self.rig.head])
        posed = s * (rest - hip) @ trunk.T + hip_final

        # At the hip, transfer the glutes and pelvic connective tissue
        # progressively into the rotated femur instead of folding the crease.
        lower = w[:, 62:].sum(1)
        rise = (v[:, 1] - hip[1]) / h
        hinge = 0.75 * _smooth(0.155, 0.025, np.abs(rise))
        lower = (1 - hinge) * lower + hinge * _smooth(0.125, -0.120, rise)
        posed[: len(v)] = s * arc(v - hip, X, DEG * (-14 - 76 * lower)) + hip_final
        self.shin = w[:, 68:].sum(1)
        self.active = np.flatnonzero((self.shin > 0.0001) & (v[:, 1] < 0.61 * h))
        # Keep the knees directed forward in line with the middle of each pad.
        stance = 0.042 * np.sign(v[:, 0]) * _smooth(0.89 * h, 0.467 * h, v[:, 1]) * lower
        posed[: len(v), 0] += stance

        # A neutral gaze above the gently inclined back support.
        neck = h * np.array([0.0, 1.465, -0.023])
        neck_final = s * trunk @ (neck - hip) + hip_final
        head = _smooth(1.39, 1.525, rest[:, 1] / h) * _smooth(0.14, 0.085, np.abs(rest[:, 0]))
        posed = arc(posed - neck_final, X, DEG * 12 * head) + neck_final
        self._hold_handles(posed, w, trunk, hip, hip_final)
        # Compression at the two foam contact surfaces.
        _, y, z = posed.T
        gap = z + 0.426 - self.back_offset + 0.268 * (y - 0.873) - 0.0525
        z += np.maximum(-gap - 0.004, 0.0) * _smooth(0.54, 0.61, y) * _smooth(1.23, 1.15, y)
        gap = y - (0.5845 + 0.087 * (z + 0.059))
        y += np.maximum(-gap - 0.004, 0.0) * _smooth(0.205, 0.120, z)
        self.base = posed + self.origin
        self.tibia = np.flatnonzero((v[:, 1] > 0.12 * h) & (v[:, 1] < 0.32 * h))

    def _hold_handles(self, posed, w, trunk, hip, hip_final):
        c = Curl(self.b)
        s = self.size
        shoulder = np.array([0.155, 1.326, -0.029] if c.female else [0.176, 1.377, -0.033])
        root = hip_final + s * trunk @ (shoulder - hip)
        reach = root + np.array([0.0, -0.013, 0.024])
        grip = np.array([0.258, 0.614, -0.049])
        # Grip and wrist share the handle's longitudinal lean.
        hand = np.array([Z, -Y, -X]) @ rot(X, 3.27).T
        wrist = grip - s * (c.center - [0.0, c.length, 0.0]) @ hand
        upper_len = s * np.linalg.norm(c.elbow - shoulder)
        ratio = upper_len / (upper_len + s * c.length)
        fore = wrist - reach
        elbow = reach + fore * ratio + _normalized(X - fore * (fore[0] / (fore @ fore))) * 0.042
        rise = aim(trunk @ (c.elbow - shoulder), elbow - reach)
        distal = _normalized(wrist - elbow)
        fore_frame = hand @ aim(hand[1], distal).T
        turn = rise @ trunk
        for idx, mir, orig, local, flex, _, _ in c.parts:
            # Skin the shoulder insertion into the new upper-arm direction.
            sel = np.flatnonzero((self.b.v[:, 0] * mir[0] > 0) & (w[:, 10:62].sum(1) > 0.0002))
            hum = w[sel, 14:62].sum(1)
            girdle = w[sel, 10:62].sum(1)
            p = posed[sel] * mir
            p += ((p - root) @ rise.T - (p - root)) * hum[:, None]
            p += (reach - root) * girdle[:, None]
            posed[sel] = p * mir
            arm = reach + s * (orig - shoulder) @ turn.T
            arm += (elbow - reach - s * turn @ (c.elbow - shoulder)) * _smooth(
                0.25, 0.035, orig[:, 1] - c.elbow[1]
            )[:, None]
            forearm = elbow + s * local @ fore_frame
            forearm += (wrist - elbow - s * c.length * distal) * _smooth(0.0, c.length, local[:, 1])[
                :, None
            ]
            fingers = grip + s * (local - c.center) @ hand
            forearm += (fingers - forearm) * _smooth(0.82 * c.length, c.length + 0.024, local[:, 1])[
                :, None
            ]
            posed[idx] = (arm + (forearm - arm) * flex[:, None]) * mir

    def warp_part(self, key, vertices, k):
        """Seat the drive bearings at the projected knee axis of the seated rig."""
        if key != "base":
            return vertices
        x, y, z = vertices.T
        support = (
            _smooth(0.269, 0.282, np.abs(x - self.origin[0]))
            * _smooth(0.015, 0.05, z)
            * _smooth(0.305, 0.475, y)
        )
        return vertices + support[:, None] * (self.pivot - self.source_pivot)

    def adjust_arm(self, vertices):
        """Retract the telescoping arms once in local coordinates, before rigid animation."""
        direction = _normalized(self.roller)
        slide = np.clip((-vertices[:, 1] - 0.120) / 0.216, 0.0, 1.0)
        return vertices - self.retraction * slide[:, None] * direction

    def pose(self, k):
        theta = -DEG * (9 + 76 * float(k))
        out = self.base.copy()
        idx = self.active
        pivot = self.knee + self.origin
        out[idx] = arc(out[idx] - pivot, X, (theta + np.pi / 2) * self.shin[idx]) + pivot
        return out

    def equipment(self, k):
        # The outside tangent of a circle of radius 82 mm at every shin
        # vertex bounds the lever’s rotation. The upper envelope gives the
        # first contact with the roller, allowing 1 mm of padding compression.
        arm = np.eye(4)
        lower = self.pose(k)[self.tibia, 1:] - self.pivot[1:]
        length = np.linalg.norm(self.roller) - self.retraction
        radius = np.linalg.norm(lower, axis=1)
        cosine = (length**2 + radius**2 - 0.081**2) / (2 * length * radius)
        turn = np.arctan2(lower[:, 1], -lower[:, 0]) + np.arccos(np.clip(cosine, -1.0, 1.0))
        phase = np.max(turn[cosine < 1.0]) - np.arctan2(self.roller[2], -self.roller[1])
        arm[:3, :3] = rot(X, -phase / DEG)
        arm[:3, 3] = self.pivot
        back = np.eye(4)
        back[:3, 3] = (0.077, 0.409, -0.406 + self.back_offset)
        return dict(base=np.eye(4), back_slider=back, extension_arm=arm)
