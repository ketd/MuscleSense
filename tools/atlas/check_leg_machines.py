"""Regression checks for contact and carriage travel of the leg press and prone curl."""

import numpy as np

from cover import Cover
from leg_curl import LegCurl
from leg_press import LegPress
from strength import Z


def check_press(sex):
    a = LegPress(sex)
    shell = Cover(a, compact=True, plant_feet=False)
    n = sum(len(part[3]) for part in shell.wrap if part[5] == "foot")
    gaps = []
    travel = []
    bend = []
    for t in np.linspace(0.0, 1.0, 31):
        hip, knee, ankle, q = a.joints(t)
        thigh = hip - knee
        tibia = ankle - knee
        assert abs(np.linalg.norm(thigh) - a.femur) < 1.0e-6
        assert abs(np.linalg.norm(tibia) - a.tibia) < 1.0e-6
        bend.append(np.degrees(np.arccos((thigh @ tibia) / (a.femur * a.tibia))))
        travel.append(q)
        p = shell.pose(a.pose(t))[-n:] * a.flip
        sled = a.equipment(t)["sled"]
        panel = (a.plate - a.sled) * a.flip
        ref = (a.warp_part("sled", panel[None], t)[0] + sled[:3, 3]) * a.flip
        assert np.allclose(ref, a.platform + q * a.track)
        sole = (p - ref) @ a.panel
        assert abs(sole[:, 2]).max() < 0.227 and abs(sole[:, 0]).max() < 0.29
        for side in [-1, 1]:
            heel = sole[(side * sole[:, 0] > 0) & (sole[:, 2] < 0.03)]
            toe = sole[(side * sole[:, 0] > 0) & (sole[:, 2] > 0.08)]
            gaps.extend((heel[:, 1].min() - 0.039, toe[:, 1].min() - 0.039))
    print(
        sex,
        "leg press: knee angles (deg)",
        np.round([bend[0], bend[-1]], 2),
        "tread travel (mm)",
        round(np.ptp(travel) * 1000, 2),
        "heel/forefoot gap to tread ribs (mm)",
        np.round([min(gaps) * 1000, max(gaps) * 1000], 2),
    )
    assert min(gaps) > -0.001 and max(gaps) < 0.003
    assert np.all(np.diff(travel) < 0) and np.all(np.diff(bend) < 0)
    assert np.allclose([bend[0], bend[-1]], [167, 101])


def check_curl(sex):
    a = LegCurl(sex)
    gaps = []
    travel = []
    turn = []
    assert np.allclose((a.knee * a.flip + a.center)[1:], a.pivot[1:])
    for t in np.linspace(0.0, 1.0, 31):
        p = a.pose(t)
        mat = a.equipment(t)["curl_arm"]
        roller = a.warp_part("curl_arm", a.roller[None], t)[0]
        assert np.allclose(roller, a.roller - a.retract * Z)
        center = mat[:3, :3] @ roller + mat[:3, 3]
        for side in [-1, 1]:
            region = side * (p[:, 0] - a.center[0])
            calf = p[(region > 0.025) & (region < 0.256)]
            gaps.append(np.linalg.norm(calf[:, 1:] - center[1:], axis=1).min() - 0.082)
        turn.append(np.arctan2(mat[1, 2], mat[2, 2]))
        travel.append(a.warp_part("base", np.array([[-0.424, 0.813, -0.134]]), t)[0, 1])
    print(
        sex,
        "leg curl: lever travel (deg)",
        round(np.degrees(np.ptp(turn)), 2),
        "stack travel (mm)",
        round(np.ptp(travel) * 1000, 2),
        "roller compression (mm)",
        np.round([-max(gaps) * 1000, -min(gaps) * 1000], 2),
    )
    assert np.all(np.diff(turn) > 0) and np.all(np.diff(travel) > 0)
    assert min(gaps) > -0.003 and max(gaps) < 0.003
    assert abs(np.ptp(turn) * 0.124 - np.ptp(travel)) < 0.001


if __name__ == "__main__":
    for sex in ("male", "female"):
        check_press(sex)
        check_curl(sex)
