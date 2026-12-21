"""Machine-specific kinematic checks. All tolerances describe the authored meshes only."""

import numpy as np
from leg_extension import LegExtension
from pulldown import Pulldown


def angle(a, b):
    return float(
        np.degrees(np.arccos(np.clip((a @ b) / (np.linalg.norm(a) * np.linalg.norm(b)), -1.0, 1.0)))
    )


def extension(sex, samples):
    a = LegExtension(sex)
    # Both end bearings share this transverse mechanical axis.
    center = a.warp_part("base", a.source_pivot[None], 0)[0]
    err = np.linalg.norm(center[1:] - a.knee[1:])
    assert err < 0.0001 and np.allclose(center, a.pivot)
    roller = a.adjust_arm(a.roller[None])[0]
    min_gap = []
    y = []
    for t in samples:
        frame = a.equipment(t)["extension_arm"]
        pos = frame[:3, :3] @ roller + frame[:3, 3]
        v = a.pose(t)
        gap = np.linalg.norm(v[:, 1:] - pos[1:], axis=1) - 0.082
        for side in (-1, 1):
            inside_pad = ((v[:, 0] - a.origin[0]) * side > 0.025) & (
                (v[:, 0] - a.origin[0]) * side < 0.256
            )
            min_gap.append(gap[inside_pad].min())
        y.append(pos[1])
    assert np.all(np.diff(y) > 0)
    assert -0.003 < min(min_gap) and max(min_gap) < 0.003
    print(
        f"leg-extension {sex}: knee offset {1000 * err:.2f} mm, "
        f"roller gap {1000 * min(min_gap):.2f} to {1000 * max(min_gap):.2f} mm"
    )


def pulldown(sex, samples):
    a = Pulldown(sex)
    bend = []
    angles = []
    stack = []
    clearance = []
    for t in samples:
        shoulder, elbow, wrist, goal, hand = a.joints(t)
        angles.append(angle(shoulder - elbow, wrist - elbow))
        bend.append(angle(wrist - elbow, hand[1]))
        pose = a.equipment(t)
        bar = pose["lat_bar"][:3, 3] - [0, 0.064, 0]
        assert np.allclose((goal - [a.width, -a.slope, 0]) * a.face_tower, bar)
        v = a.pose(t)
        central = (abs(v[:, 0]) < 0.145) & (v[:, 1] > 0.68)
        clearance.append(np.min(np.linalg.norm(v[central, 1:] - bar[1:], axis=1)) - 0.026)
        cable = a.warp_part("base", np.array([[0.0, 1.948, 0.202]]), t)[0]
        assert np.allclose(cable - bar, [0, 0.105, 0])
        shear = np.linalg.norm(cable - [0.0, 2.074, 0.202]) - 0.126
        lift = pose["selector"][1, 3] - 0.605
        assert abs(2 * lift - shear) < 1.0e-6
        assert abs(pose["leader_sheave"][1, 3] - 0.949 - lift) < 1.0e-6
        stack.append(lift)
    assert np.all(np.diff(stack) > 0)
    assert min(clearance) > 0.001 and clearance[-1] < 0.04
    assert 167 < angles[0] < 180 and max(bend) < 18
    print(
        f"lat-pulldown {sex}: elbow {angles[0]:.1f} to {angles[-1]:.1f} deg, "
        f"peak wrist deviation {max(bend):.1f} deg, "
        f"bar clearance {1000 * min(clearance):.1f} mm, stack travel {1000 * np.ptp(stack):.1f} mm"
    )


if __name__ == "__main__":
    for sex in ["male", "female"]:
        for run in [extension, pulldown]:
            run(sex, np.linspace(0, 1, 51))
