"""A coached forearm plank pose for the FitMit atlas.

The high-plank pose of human-muscle-rig is the starting point, re-articulated
with forearm support. The entire trunk and legs rotate together, the palms
retain the reference's orientation, and the arm segment lengths are preserved.
"""

import numpy as np
from actions import Action
from fitdata import Body
from motion import Bound, g, get, make_animation, n, sm
from scipy.spatial.transform import Rotation


def align(a, b, portion=1):
    a = a / np.linalg.norm(a)
    b = b / np.linalg.norm(b)
    cr = np.cross(a, b)
    angle = np.arctan2(np.linalg.norm(cr), np.dot(a, b))
    return Rotation.from_rotvec(cr * (portion * angle / max(np.linalg.norm(cr), 1e-12))).as_matrix()


def transform(R, source, target):
    T = np.eye(4)
    T[:3, :3] = R
    T[:3, 3] = target - R @ source
    return T


def arms_body(shoulder_height):
    high = make_animation("push_up", 2)[0]
    X = np.tile(np.eye(4), (n, 1, 1))
    X[:, :3, :] = high
    inv = get(g["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).swapaxes(1, 2)
    point = (X @ np.linalg.inv(inv))[:, :3, 3]
    anchor = point[[72, 73]].mean(axis=0)
    diff = point[17] - anchor
    delta = np.arctan2(diff[1], diff[2]) - np.arcsin(
        (shoulder_height - anchor[1]) / np.linalg.norm(diff[1:])
    )
    tilt = Rotation.from_rotvec([delta, 0, 0]).as_matrix()
    T = transform(tilt, anchor, anchor)
    Y = T @ X
    Y[72:] = X[72:]
    for j, sign in enumerate([-1, 1]):
        arm, fore, rad, hand = 14 + 3 * j, 20 + 2 * j, 24 + 3 * j, 30 + j
        S, E, H = point[arm], point[fore], point[hand]
        shoulder = tilt @ (S - anchor) + anchor
        u = np.array([0.067 * sign, -1, 0.008])
        f = np.array([-0.095 * sign, -0.025, 1.0])
        elbow = shoulder + np.linalg.norm(E - S) * u / np.linalg.norm(u)
        wrist = elbow + np.linalg.norm(H - E) * f / np.linalg.norm(f)

        lower = align(H - E, f)
        for idx, t in zip([arm, arm + 1, arm + 2], [1, 1 / 3, 2 / 3]):
            rot = align(tilt @ (E - S), u, t) @ tilt
            Y[idx] = transform(rot, S, shoulder) @ X[idx]
        for idx in [fore, fore + 1, rad, rad + 1, rad + 2]:
            Y[idx] = transform(lower, E, elbow) @ X[idx]
        palm = Rotation.from_rotvec([0, -0.12 * sign, 0]).as_matrix()
        for idx in range(hand, 62, 2):
            Y[idx] = transform(palm, H, wrist) @ X[idx]

    return Y[:, :3, :]


class Plank(Action):
    def __init__(self, sex):
        self.b = b = Body(sex)
        self.rig = r = Bound(b)
        self.faces = r.faces
        self.exercise = "push_up"  # contact flag on Cover
        self.sex = sex
        self.count = 1
        self.colors = self.palette("plank")
        # Recess the sheath over the central abdominal wall for didactic visibility.
        x, y, z = (b.v / r.scale).T
        over = np.isin(
            b.key, ["transversus_abdominis", "external_oblique", "internal_oblique", "connective_tissue"]
        )
        window = sm(abs(x), 0.1, 0.067) * sm(z, 0.01, 0.061) * sm(y, 0.815, 0.87) * sm(y, 1.30, 1.245)
        r.rest[:, 2] -= 0.026 * window * over
        self.state = r.eval(arms_body(0.284))
        verts = self.state
        verts[:, 1] -= verts[: len(b.v)][r.feet, 1].min()
        # Set the thin ulnar and elbow contact surfaces on the same plane.
        h = verts[:, 1] / r.scale
        zz = verts[:, 2] / r.scale
        arm = sm(zz, 1.30, 1.34) * sm(zz, 1.615, 1.572) * sm(h, 0.081, 0.039)
        h -= arm * np.interp(
            zz, [1.33, 1.36, 1.40, 1.47, 1.539, 1.58], [0.008, 0.004, 0.001, 0.002, 0.008, 0.006]
        )
        # Smoothly flatten the final few millimetres without inverting triangles.
        verts[:, 1] = 0.5 * r.scale * (h + np.sqrt(h * h + 1.0e-6))

    def pose(self, k):
        return self.state.copy()
