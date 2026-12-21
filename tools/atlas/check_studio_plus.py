"""Check the held equipment sockets, unsupported limbs and contact planes on both meshes."""

import numpy as np
from live import Tutorial
from studio_plus import LESSONS, Upper, Pullup


def measure(key, sex):
    clip = Tutorial(key, sex)
    driver = clip.action
    high = []
    stroke = []
    previous = None
    for t in np.linspace(0, 1, 21):
        v = clip.pose(t)
        assert np.isfinite(v).all()
        if previous is not None:
            assert np.linalg.norm(previous - v, axis=1).max() < 0.215, (key, t)
        previous = v
        assert len(clip.placements) == len(clip.items)
        for equipment, mapping in zip(clip.items, clip.placements, strict=True):
            assert set(equipment.bind) == set(mapping)
            for m in mapping.values():
                assert np.allclose(m[:3, :3].T @ m[:3, :3], np.eye(3), atol=0.0001)
        if isinstance(driver, Upper):
            if driver.tool == "hex-dumbbell":
                hands = [m["base"] @ np.array([0, 0.07139, 0, 1]) for m in clip.placements]
                grip = driver.contacts[0]
                assert np.linalg.norm(hands[0][[0, 2]] - grip[[0, 2]]) < 0.001
                assert abs(hands[0][1] - hands[1][1]) < 0.001
            elif driver.tool == "olympic-bar":
                pos = clip.placements[0]["base"][:3, 3]
                assert abs(pos[2] - driver.contacts[0][2]) < 0.001
            elif driver.tool == "smith-machine":
                bar = clip.placements[0]["carriage"][:3, 3]
                stroke.append(bar[2] + bar[1] * np.tan(np.deg2rad(7)))
        if isinstance(driver, Pullup):
            shoulder, elbow, wrist, goal, hand = driver.joints(t)
            assert np.isclose(np.linalg.norm(shoulder - elbow), driver.arm_length)
            assert np.isclose(np.linalg.norm(goal - elbow), driver.grip_length)
        if key == "decline-push-up":
            heights = v[: len(driver.b.v)][driver.rig.hand, 1]
            assert abs(heights.min()) < 0.007
        if key == "box-squat":
            high.append(v[: len(driver.b.v)][driver.b.key == "gluteus_maximus", 1].min())
    if stroke:
        assert np.ptp(stroke) < 0.0002
    if high:
        assert abs(high[-1] - 0.508) < 0.025
    print("OK", key, sex, flush=True)


if __name__ == "__main__":
    for name in LESSONS:
        for sex in ("male", "female"):
            measure(name, sex)
