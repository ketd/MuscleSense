"""Model-space contact and motion checks for the lever and cable rigs."""

import numpy as np

from scipy.spatial import cKDTree
from chest_press import ChestPress
from cable_fly import CableFly
from gear import Equipment
from strength import Z


def angle(a, b):
    return np.degrees(np.arccos(np.clip(a @ b / np.linalg.norm(a) / np.linalg.norm(b), -1, 1)))


def check(cls, sex):
    a = cls(sex)
    fly = cls is CableFly
    eq = Equipment("functional-trainer" if fly else "chest-press", warp=a.warp_part)
    prior = None
    lifts = []
    bend = []
    wrist = []
    distances = []
    palm = []
    arms = np.zeros(len(a.base), dtype=bool)
    for idx, _, _, local, *_ in a.parts:
        arms[idx[local[:, 1] < a.c.length * 0.86]] = True
    surface = np.vstack(
        [s.position for s in eq.surfaces if s.key == ("stirrup_R" if fly else "press_arm_R")]
    )
    raw = np.vstack([s.position for s in eq.surfaces if s.key == "base"])
    for k in np.linspace(0, 1, 51):
        body = a.pose(k)
        assert np.isfinite(body).all()
        if prior is not None:
            assert np.linalg.norm(body - prior, axis=1).max() < 0.047
        prior = body
        s, e, w, goal, hand = a.joints(k)
        state = a.equipment(k)
        assert np.allclose(hand @ hand.T, np.eye(3))
        assert np.isclose(np.linalg.norm(e - s), a.arm_length)
        bend.append(angle(s - e, w - e))
        wrist.append(angle(w - e, hand[1]))
        for token, sign in [("R", 1), ("L", -1)]:
            mirror = [sign, 1, 1]
            if fly:
                transform = state["stirrup_" + token]
                axis = transform[:3, 0]
                point = transform[:3, 3] - 0.205 * transform[:3, 1]
                assert np.allclose(point, goal * mirror)
                lift = state["plates_" + token][1, 3] - 0.503
                assert np.isclose(lift, state["travel_" + token][1, 3] - 0.831)
                assert np.isclose(2 * lift, a._line(k)[2] - a.start)
                # The actual eight-vertex cable end ring remains centered in the hook.
                end = np.array([0.526 * sign, 1.352 if sign < 0 else 1.046, 0.5055])
                ring = raw[np.linalg.norm(raw - end, axis=1) < 0.005]
                assert len(ring) >= 8
                placed = a.warp_part("base", ring, k).mean(0)
                assert np.linalg.norm(placed - transform[:3, 3]) < 0.001
            else:
                transform = state["press_arm_" + token]
                axis = transform[:3, 0]
                point = transform[:3, 3] + transform[:3, :3] @ ((a.grip - a.pivot) * mirror)
                assert np.allclose(point, a.origin + goal * mirror)
                lift = state["weights"][1, 3] - 0.639
                seat = (abs(a.base[:, 0]) < 0.15) & (a.base[:, 2] > 0.02) & (a.base[:, 2] < 0.39)
                assert abs(a.base[seat, 1].min() - (0.534 - a.seat_drop)) < 0.005
                for select in [
                    (abs(a.base[:, 0]) < 0.143) & (a.base[:, 1] > 0.646) & (a.base[:, 1] < 0.989),
                    np.arange(len(body)) >= len(a.b.v),
                ]:
                    gap = ((a.base[select] - [0, 0.46, -0.034]) @ (a.trunk @ Z)).min() - 0.051
                    assert abs(gap) < 0.005
            assert abs(axis @ (hand[0] * mirror)) > 0.999
            sole = a.b.v[:, 0] * sign > 0
            assert 0.0 <= body[: len(sole)][sole & a.rig.feet, 1].min() < 0.01
            if sign == 1:
                moved = surface @ transform[:3, :3].T + transform[:3, 3]
                distances.append(cKDTree(moved).query(body[arms])[0].min())
                palm.append(goal)
                lifts.append(lift)
    assert np.all(np.diff(lifts) > 0)
    if fly:
        assert np.ptp(bend) < 1
        assert np.all(np.diff(np.array(palm)[:, 0]) < 0)
    else:
        assert np.all(np.diff(bend) > 0) and 152 < bend[-1] < 170
        assert np.all(np.diff(np.array(palm)[:, 2]) > 0)
    print(
        a.exercise,
        sex,
        "elbow range",
        np.round([min(bend), max(bend)], 1),
        "wrist deviation",
        round(max(wrist), 1),
        "stack travel",
        round(np.ptp(lifts) * 1000, 1),
        "mm; surface clearance proxy",
        round(1000 * min(distances), 2),
        "mm",
        flush=True,
    )
    assert max(wrist) < 19
    assert min(distances) > 0.004


if __name__ == "__main__":
    for machine in [ChestPress, CableFly]:
        for model in ["male", "female"]:
            check(machine, model)
