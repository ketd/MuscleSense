"""Geometry regression checks, not human ROM limits or an assessment of the person.

The common source skeleton is measured before atlas skinning. Chest clearance
and support contact are measured on each retargeted surface, in metres, before
the final hand and foot envelopes, Laplacian pass, and GPU quantisation.
"""

import numpy as np

from actions import Action
from bodyweight import joints
from motion import make_animation
from plank import Plank, arms_body


def length(v):
    return np.linalg.norm(v, axis=-1)


def angle(points, start, mid, end):
    a, b = points[..., start, :] - points[..., mid, :], points[..., end, :] - points[..., mid, :]
    return np.degrees(np.arccos(np.clip((a * b).sum(-1) / (length(a) * length(b)), -1, 1)))


def thigh(points):
    vector = points[65] - points[70]
    return np.degrees(np.arcsin(vector[1] / length(vector)))


def body_line(points):
    # Mid-sagittal distance between hip joint and shoulder-to-ankle line.
    s, h, a = points[..., 17, 1:], points[..., 65, 1:], points[..., 73, 1:]
    segment = s - a
    f = ((h - a) * segment).sum(-1) / length(segment) ** 2
    return length((h - a) - f[..., None] * segment)


def check_rig(before, after, exercise):
    for a, b in [
        (14, 20),
        (17, 22),
        (20, 30),
        (22, 31),
        (62, 68),
        (65, 70),
        (68, 72),
        (70, 73),
        (72, 74),
        (73, 75),
    ]:
        original = length(before[:, a] - before[:, b])
        current = length(after[:, a] - after[:, b])
        assert np.max(abs(original - current)) < 1e-6, (exercise, a, b)
    if exercise == "squat":
        assert np.allclose(before[:, 68:], after[:, 68:])
        assert 0 < thigh(after[61]) < 10
        print(f"squat  thigh above horizontal  {thigh(before[61]):.1f} -> {thigh(after[61]):.1f} deg")
    else:
        assert np.allclose(after[:, 30:32], after[0, 30:32])
        assert body_line(after).max() < 0.012
        a = angle(after[0], 17, 22, 31)
        assert 170 < a < 180
        print(f"push-up  elbow at start  {angle(before[0], 17, 22, 31):.1f} -> {a:.1f} deg")
        print(
            f"push-up  rig wrist span  {length(before[0, 31] - before[0, 30]):.3f} -> {length(after[0, 31] - after[0, 30]):.3f} m"
        )


def main():
    for exercise, end in [("push-up", 75), ("squat", 61)]:
        for sex in ["male", "female"]:
            action = Action(sex, exercise, 120)
            original = make_animation(action.exercise, 120)
            if sex == "male":
                check_rig(joints(original), joints(action.motion), exercise)
            b = action.b
            points = action.pose(end)[: len(b.v)]
            if exercise == "push-up":
                chest = np.char.startswith(b.key, "pectoralis_major")
                action.motion = original
                old = action.pose(end)[: len(b.v)][chest, 1].min()
                current = points[chest, 1].min()
                assert 0.06 < current < old
                print(f"{sex}  chest at bottom  {old:.3f} -> {current:.3f} m")
            else:
                for side in (-1, 1):
                    region = action.rig.feet & (side * b.v[:, 0] > 0)
                    for end_mask in [b.v[:, 2] > 0.06, b.v[:, 2] < -0.012]:
                        assert abs(points[region & end_mask, 1].min()) < 0.008
                print(f"{sex}  squat heel and forefoot contact OK")
    plank = joints(arms_body(0.284))
    assert body_line(plank) < 0.006
    assert length((plank[17] - plank[22])[[0, 2]]) < 0.02
    assert abs(angle(plank, 17, 22, 31) - 90) < 3
    print(
        f"plank  elbow  {angle(plank, 17, 22, 31):.1f} deg, sagittal hip deviation {body_line(plank) * 1000:.1f} mm"
    )
    for sex in ["male", "female"]:
        hold = Plank(sex)
        b = hold.b
        forearms = (b.key == "flexor_digitorum_superficialis") | np.char.startswith(
            b.key, "flexor_carpi"
        )
        v = hold.pose(0)[: len(b.v)]
        for side in (-1, 1):
            idx = side * b.v[:, 0] > 0
            assert v[idx & hold.rig.feet, 1].min() < 0.004
            assert v[idx & hold.rig.hand, 1].min() < 0.004
            assert v[idx & forearms, 1].min() < 0.040
        print(f"{sex}  plank contact OK")


if __name__ == "__main__":
    main()
