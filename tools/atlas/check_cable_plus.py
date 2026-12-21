"""Inspect attachment points and range throughout each continuous rig path."""

import numpy as np
from cable_plus import LESSONS, Column, Row, Dip, Rollout, DEG
from curl import _normalized
from cover import Cover


def angle(p, q):
    return np.arccos(np.clip(_normalized(p) @ _normalized(q), -1.0, 1.0)) / DEG


def test(cls, sex):
    rig = cls(sex)
    angles = []
    clearances = []
    motion = []
    bends = []
    prior = None
    if isinstance(rig, Row):
        rig.faces = rig.rig.faces
        rig.colors = np.zeros_like(rig.rest)
        wrap = Cover(rig, compact=True, plant_feet=False)
    for t in np.linspace(0.0, 1.0, 35):
        body = rig.pose(t)
        frame = rig.equipment(t)
        S, E, W, G, F = rig.joints(t)
        assert np.isfinite(body).all()
        if prior is not None:
            assert np.linalg.norm(body - prior, axis=1).max() < 0.07
        prior = body
        angles.append(angle(S - E, W - E))
        bends.append(angle(W - E, F[1]))
        assert abs(np.linalg.norm(S - E) - rig.upper) < 1.0e-6
        assert abs(np.linalg.norm(W - E) - rig.c.length) < 1.0e-6
        assert np.allclose(F @ F.T, np.eye(3))
        assert np.allclose(W + rig.palm @ F, G)
        if isinstance(rig, (Column, Row)):
            endpoint = rig.connector(t)
            if isinstance(rig, Column):
                assert np.allclose(frame["bar"][:3, 3], endpoint)
                assert np.allclose(frame["carriage"][:3, 3], rig.outlet)
                v = body[: len(rig.b.v)]
                clearances.append(
                    np.linalg.norm(v[abs(rig.b.v[:, 0]) < 0.155, 1:] - endpoint[1:], axis=1).min() - 0.014
                )
            else:
                assert np.allclose(frame["handle"][:3, 3] - 0.125 * frame["handle"][:3, 2], endpoint)
                n = sum(len(p[3]) for p in wrap.wrap if p[5] == "foot")
                feet = wrap.pose(body)[-n:]
                normal = np.array([0.0, 0.574, 0.819])
                clearances.append(((feet - [0, 0.298, -0.2235]) @ normal).min() - 0.015)
            p = frame["line"]
            assert np.allclose(p[:3, 3], rig.outlet)
            raw_end = (
                np.array([0.0, 1.315, 0.240])
                if isinstance(rig, Column)
                else np.array([0.0, 0.677, -0.2795])
            )
            assert np.allclose(
                p[:3, :3] @ (raw_end - rig.items[0].bind["line"][:3, 3]) + rig.outlet, endpoint
            )
            delta = frame["selected"][1, 3] - rig.items[0].bind["selected"][1, 3]
            assert delta > 0.0
            motion.append(delta)
        elif isinstance(rig, Rollout):
            clearances.append(body[:, 1].min())
            motion.append(frame["wheel"][2, 3])
        else:
            clearances.append(body[:, 1].min() - 0.214)
            motion.append(S[1])
    assert max(bends) < 16 and min(clearances) > -0.002
    if isinstance(rig, Rollout):
        assert max(clearances) < 0.003 and np.all(np.diff(motion) > 0)
    elif isinstance(rig, Dip):
        assert min(angles) > 88 and max(angles) > 167 and np.all(np.diff(motion) < 0)
    else:
        assert np.ptp(motion) > 0.12 and min(np.diff(motion)) > -0.001
    print(
        cls.__name__,
        sex,
        "elbow",
        np.round([angles[0], angles[-1]], 1),
        "bend",
        round(max(bends), 1),
        "clearance mm",
        np.round(1000 * np.array([min(clearances), max(clearances)]), 1),
        "travel mm",
        round(np.ptp(motion) * 1000, 1),
        "min delta",
        round(min(np.diff(motion)), 4),
        flush=True,
    )


if __name__ == "__main__":
    for cls, _ in LESSONS.values():
        for sex in ("male", "female"):
            test(cls, sex)
