"""Regression checks for body supports and trajectories. All distances are model metres."""

import numpy as np
from live import Tutorial
from cover import Cover


def check(name, sex):
    lesson = Tutorial(name, sex)
    a = lesson.action
    body = lesson.b
    nv = len(body.v)
    wrap = Cover(lesson, compact=True, plant_feet=name != "calf-raise")
    cuts = np.cumsum([len(e[3]) for e in wrap.wrap])[:3]
    x, y, _ = body.v.T
    u = y / lesson.rig.scale
    hip = (abs(x) < 0.135) & (u > 0.74) & (u < 0.98)
    shoulder = (abs(x) < 0.135) & (u > 1.18) & (u < 1.38)
    heights = []
    arm_angles = []
    for t in np.linspace(0.0, 1.0, 21):
        v = wrap.pose(lesson.pose(t))
        palm1, palm2, foot1, foot2 = np.split(v[lesson.body_count :], cuts)
        head = v[nv : lesson.body_count, 1].min()
        pelvis = v[:nv, 1][hip].min()
        thorax = v[:nv, 1][shoulder].min()
        hands = np.array([q[:, 1].min() for q in (palm1, palm2)])
        soles = np.array([q[:, 1].min() for q in (foot1, foot2)])
        assert np.allclose(soles, getattr(a, "foot_level", 0.0), atol=0.0001)
        if name in ("flat-press", "dumbbell-fly"):
            assert np.allclose([head, pelvis, thorax], 0.457, atol=0.004)
            _, upper, elbow, frame = a.drives(t)
            angle = np.arccos(np.clip(-upper @ frame[1], -1, 1))
            arm_angles.append(np.rad2deg(angle))
            if name == "flat-press":
                horizontal = np.linalg.norm((a.c.length * frame[1])[[0, 2]])
                assert horizontal < 0.016
            right, left = lesson.placements[:2]
            assert right["base"][0, 3] > 0 and left["base"][0, 3] < 0
            heights.append(elbow[1])
        elif name == "calf-raise":
            for foot in (foot1, foot2):
                assert foot[foot[:, 1].argmin(), 2] > 0.008
            heights.append(head)
        elif name == "incline-push-up":
            assert np.allclose(hands, 0.2, atol=0.001)
            for hand in (palm1, palm2):
                assert np.abs(hand[:, 2] - a.deck).max() < 0.193
            heights.append(thorax)
        else:
            assert np.allclose(hands, 0.006, atol=0.001)
            assert max(head, thorax) < 0.010
            _, h, k = a.joints(t)
            assert np.isclose(np.linalg.norm(k - h), a.upper)
            assert np.isclose(np.linalg.norm(a.fixed_ankle - k), a.lower)
            heights.append(pelvis)
    if name == "dumbbell-fly":
        assert np.ptp(arm_angles) < 1
    if name in ("glute-bridge", "calf-raise"):
        assert np.all(np.diff(heights) > 0)
    else:
        assert np.all(np.diff(heights) < 0)
    print(name, sex, "tracked travel (mm)", round(np.ptp(heights) * 1000, 2), flush=True)


if __name__ == "__main__":
    for name in ("flat-press", "dumbbell-fly", "incline-push-up", "glute-bridge", "calf-raise"):
        for model in ("male", "female"):
            check(name, model)
