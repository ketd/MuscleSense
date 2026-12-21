"""Preserve the source rig's link lengths while bringing landmark paths closer to ACE demonstrations.

These offsets serve these two meshes. They aren't prescriptions for a trainee's range of motion.
All calculations take place before skinning, in the original Y-up rig coordinates.
"""

import numpy as np
from scipy.spatial.transform import Rotation
from motion import g, get


def joints(skin):
    inverse = get(g["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).swapaxes(1, 2)
    return (skin @ np.linalg.inv(inverse))[..., :3, 3]


def rotation(a, b):
    cross = np.cross(a, b)
    m = np.linalg.norm(cross)
    return Rotation.from_rotvec(cross * (np.arctan2(m, a @ b) / max(m, 1e-12))).as_matrix()


def move(raw, R, base, target):
    return R @ raw + np.column_stack([np.zeros((3, 3)), target - R @ base])


def squat(raw, p):
    # ACE Bodyweight Squat, steps 4–6. Flex the thighs further as the hips descend,
    # keeping both knees and both feet in their tracked paths. Translate pelvis and
    # trunk together, so the head and spine retain the source orientation.
    lift = p[65, 1] - p[70, 1]
    factor = np.clip((0.365 - lift) / 0.225, 0.0, 1.0)
    turn = Rotation.from_rotvec([-np.deg2rad(13.0) * factor**2, 0.0, 0.0]).as_matrix()
    out = raw.copy()
    offset = (turn - np.eye(3)) @ (p[65] - p[70])
    out[:62, :, 3] += offset
    for hip, knee in [(62, 68), (65, 70)]:
        out[hip : hip + 3] = move(raw[hip : hip + 3], turn, p[knee], p[knee])
    return out


def push_up(raw, p, start, depth):
    # ACE Push-up, steps 2–4, HSS “Push-Ups Every Day?”.
    # Narrow the grip to a little beyond shoulder width. Pitch the trunk about
    # the ankle line, anchor the palms, and solve the two elbow triangles.
    out = raw.copy()
    hinge = p[[72, 73]].mean(0)
    t = np.clip((start[17, 1] - p[17, 1]) / depth, 0.0, 1.0)
    pitch = Rotation.from_rotvec([np.deg2rad(-0.42 + 3.90 * t), 0.0, 0.0]).as_matrix()
    # Roll over the forefoot as the chest comes forward. The toe pivot remains planted.
    pivot = p[[74, 75]].mean(0)
    roll = Rotation.from_rotvec([np.deg2rad(13 * t), 0.0, 0.0]).as_matrix()
    drift = pivot + roll @ (hinge - pivot) - hinge
    out[72:74] = move(raw[72:74], roll, pivot, pivot)
    out[:72] = move(raw[:72], pitch, hinge, hinge + drift)
    for side, sign in ((0, -1), (1, 1)):
        arm, fore, rad, hand = 14 + 3 * side, 20 + 2 * side, 24 + 3 * side, 30 + side
        S, E, H = p[[arm, fore, hand]]
        shoulder = hinge + drift + pitch @ (S - hinge)
        wrist = start[hand].copy()
        wrist[0] = sign * 0.204
        wrist[2] -= (
            0.039  # Place the middle of the palm, rather than the wrist crease, under the shoulder.
        )
        upper = np.linalg.norm(E - S)
        lower = np.linalg.norm(H - E)
        reach = wrist - shoulder
        d = np.linalg.norm(reach)
        unit = reach / d
        along = (upper**2 + d**2 - lower**2) / (2 * d)
        guide = np.array([0.64 * sign, 0.0, -1.0])
        pole = guide - unit * (unit @ guide)
        elbow = (
            shoulder
            + along * unit
            + pole / np.linalg.norm(pole) * np.sqrt(max(0.0, upper**2 - along**2))
        )
        humerus = rotation(E - S, elbow - shoulder)
        lower_arm = rotation(H - E, wrist - elbow)
        out[arm : arm + 3] = move(raw[arm : arm + 3], humerus, S, shoulder)
        for lane in [slice(fore, fore + 2), slice(rad, rad + 3)]:
            out[lane] = move(raw[lane], lower_arm, E, elbow)
        out[hand:62:2] = move(raw[hand:62:2], np.eye(3), H, wrist)
    return out


def calibrate(name, clip):
    p = joints(clip)
    if name == "squat":
        return np.stack([squat(raw, row) for raw, row in zip(clip, p, strict=True)])
    if name == "push_up":
        depth = max(0.15, p[0, 17, 1] - p[:, 17, 1].min())
        return np.stack([push_up(raw, row, p[0], depth) for raw, row in zip(clip, p, strict=True)])
    return clip
