"""Model-space checks for the supported curls and bent-over row.

Dot products use the model's shoulder, elbow and forearm axes rather than
screen projections. Tolerances below are regression tests for these assets,
not exercise prescriptions.
"""

import numpy as np

from live import Tutorial, Y
from scipy.optimize import brentq


def angle(u, v):
    return np.degrees(np.arccos(np.clip(u @ v / (np.linalg.norm(u) * np.linalg.norm(v)), -1, 1)))


def arm_check(name, sex):
    lesson = Tutorial(name, sex)
    a = lesson.action
    b = lesson.b
    c = a.curl if hasattr(a, "curl") else a.c
    elbows, angles, distances, grips, head_gap = [], [], [], [], []
    for t in np.linspace(0.0, 1.0, 25):
        if hasattr(a, "curl"):
            shoulder = np.array([0.155, 1.326, -0.029] if c.female else [0.176, 1.377, -0.033])
            frame, offset = c.drive(t)
            elbow = c.elbow + offset
        else:
            shift, _, elbow, frame = a.drives(t)
            shoulder = a.S + shift
        elbows.append(elbow)
        angles.append(angle(shoulder - elbow, frame[1]))
        assert np.allclose(frame @ frame.T, np.eye(3), atol=1e-6)
        if name == "hammer-curl":
            assert frame[2, 0] < -0.94
        # The analytic station has already applied easing. Invert that stage to
        # compare it to the actual motion evaluated by the adapter.
        phase = brentq(lambda w: 0.45 * w * w * (3 - 2 * w) + 0.55 * w - t, 0, 1)
        verts = lesson.pose(phase)
        # Non-hand surface samples, excluding the arms.
        root = verts[: len(b.v)]
        lower = root[(b.v[:, 1] < 0.975 * lesson.rig.scale) & (abs(b.v[:, 0]) < 0.194)]
        if name in ("biceps-curl", "hammer-curl"):
            for sign, M in zip((1.0, -1.0), lesson.placements):
                dumbbell = M["base"]
                center = dumbbell[:3, 3] + dumbbell[:3, :3] @ (0.07139 * Y)
                hold = (elbow + c.center @ frame) * [sign, 1, 1]
                assert np.linalg.norm((center - hold)[[0, 2]]) < 0.0001
                # Conservative cylinder around each hex head, in grip space.
                leg = lower
                p = (leg - center) @ dumbbell[:3, :3]
                dr = np.linalg.norm(p[:, 1:], axis=1) - 0.0825
                dx = abs(abs(p[:, 0]) - 0.111) - 0.041
                head_gap.append(np.max([dr, dx], axis=0).min())
        else:
            center = lesson.placements[0]["base"][:3, 3] + Y * 0.225
            torso = root[abs(b.v[:, 0]) < 0.150]
            distances.append(np.linalg.norm(torso[:, 1:] - center[1:], axis=1).min() - 0.01425)
            grips.append((elbow + c.center @ frame)[0])
    drift = np.linalg.norm(np.array(elbows) - elbows[0], axis=1).max()
    print(
        f"{name:16} {sex:6} elbow {angles[0]:5.1f} -> {angles[-1]:4.1f} deg; "
        f"elbow travel {1000 * drift:.2f} mm; clearance proxy {1000 * min(distances or head_gap):.1f} mm",
        flush=True,
    )
    assert np.max(np.diff(angles)) < 0
    assert 165 < angles[0] <= 180 and 49 < angles[-1] < 67
    if name != "bent-over-row":
        assert drift < 0.0001
    if grips:
        assert np.ptp(grips) < 0.001
    if distances:
        assert min(distances) > 0
    if head_gap:
        assert min(head_gap) > 0


if __name__ == "__main__":
    for name in ("biceps-curl", "barbell-curl", "hammer-curl", "bent-over-row"):
        for sex in ("male", "female"):
            arm_check(name, sex)
