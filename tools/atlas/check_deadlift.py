"""Asset-space checks for the two hinge motions, not clinical range limits."""

import numpy as np

from deadlift import KettlebellDeadlift, TrapBarDeadlift, Y


def angle(a, b):
    return np.rad2deg(np.arccos(np.clip((a @ b) / (np.linalg.norm(a) * np.linalg.norm(b)), -1, 1)))


def check(actor):
    height, hips, bend, clearance, flex, wrist_bend = [], [], [], [], [], []
    neutral = actor.b.v
    # Sole contact samples only. Above the sole, ankle skin follows the shin.
    feet = neutral[:, 1] < 0.014 * actor.rig.scale
    ref = actor.pose(0)[: len(neutral)][feet]
    legs = (neutral[:, 1] < 0.91 * actor.rig.scale) & (abs(neutral[:, 0]) < 0.19)
    assert actor.joints(0)[0][1] > actor.joints(0)[1][1]
    for k in np.linspace(0, 1, 51):
        hip, knee, shoulder, elbow, wrist, grip, hand, shin, thigh, pitch = actor.joints(k)
        body = actor.pose(k)[: len(neutral)]
        assert np.allclose(ref, body[feet], atol=1.0e-4)
        assert abs(np.linalg.norm(shoulder - elbow) - actor.upper) < 1.0e-6
        assert abs(np.linalg.norm(elbow - wrist) - actor.c.length) < 1.0e-6
        assert (
            abs(np.linalg.norm(knee - actor.ankle) - np.linalg.norm(actor.knee - actor.ankle)) < 1.0e-6
        )
        assert abs(np.linalg.norm(hip - knee) - np.linalg.norm(actor.hip - actor.knee)) < 1.0e-6
        palm = wrist + (actor.c.center - [0.0, actor.c.length, 0.0]) @ hand
        assert np.allclose(palm, grip)
        mats = actor.equipment(k)
        origin = mats[0]["base"][:3, 3]
        if actor.bell:
            assert np.allclose(origin + [0.046, 0.275, 0], palm)
            lowest = origin[1]
            # Conservative sphere around the bell body.
            gap = np.linalg.norm(body[legs] - (origin + 0.082 * Y), axis=1).min() - 0.0983
        else:
            assert np.allclose(origin + [0.303, 0.19755, 0], palm)
            for key, sgn in [("plate_L", -1), ("plate_R", 1)]:
                centre = mats[1][key][:3, 3]
                assert np.allclose(centre, origin + [sgn * 0.753, 0.03955, 0])
            lowest = centre[1] - 0.225
            # Distance to the inner faces of the long side rails.
            gap = 0.282 - abs(body[legs, 0]).max()
        height.append(lowest)
        clearance.append(gap)
        hips.append(hip[1])
        bend.append(angle(shoulder - elbow, wrist - elbow))
        flex.append(shin - thigh)
        wrist_bend.append(angle(wrist - elbow, hand[1]))
    assert abs(height[0]) < 1.0e-6 and height[-1] > 0.32 and np.all(np.diff(height) > 0)
    # The neutral leg pivots have a small sagittal offset. The terminal
    # approach to neutral can move the hip vertically by a fraction of a mm.
    assert np.max(np.maximum.accumulate(hips) - hips) < 0.00025
    assert np.all(np.diff(flex) < 0)
    assert abs(flex[-1]) < 1.0e-6 and abs(pitch) < 1.0e-6
    assert min(bend) > 169 and max(bend) < 177
    assert min(clearance) > 0.005
    print(
        actor.exercise,
        actor.sex,
        "51 poses: travel mm, starting knee flexion, elbow angle, minimum clearance mm, wrist deviation max",
        np.round([1000 * height[-1], flex[0], np.mean(bend), 1000 * min(clearance), max(wrist_bend)], 2),
        flush=True,
    )


if __name__ == "__main__":
    for movement in [TrapBarDeadlift, KettlebellDeadlift]:
        for model in ["male", "female"]:
            check(movement(model))
