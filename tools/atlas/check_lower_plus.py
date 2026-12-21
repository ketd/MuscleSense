"""Rig-space checks for four additional seated movements, Y up, metres."""

import numpy as np
from cover import Cover
from live import Tutorial
from lower_plus import LESSONS


def check(name, sex):
    demo = Tutorial(name, sex)
    a = demo.action
    cover = Cover(demo, compact=True, plant_feet=False)
    n = sum(len(points) for _, _, _, points, _, limb, _ in cover.wrap if limb == "foot")
    feet = []
    joint = []
    stroke = []
    prev = None
    for t in np.linspace(0.0, 1.0, 31):
        pose = demo.pose(t)
        assert np.isfinite(pose).all()
        if prev is not None:
            assert np.linalg.norm(pose - prev, axis=1).max() < 0.05
        prev = pose
        m = demo.placements[0]
        soles = cover.pose(pose)[-n:] - a.offset
        if name == "seated-calf-raise":
            p = soles[(soles[:, 2] > 0.271) & (soles[:, 2] < 0.393)]
            feet.append(p[:, 1].min() - 0.1815)
            r = m["lever"]
            local = (pose[: len(a.b.v)][a.thigh] - r[:3, 3]) @ r[:3, :3] + a.lever
            pad = local[(abs(local[:, 2] - 0.139) < 0.069) & (abs(local[:, 0]) < 0.19)]
            joint.append(0.712 - pad[:, 1].max())
            stroke.append((r[:3, :3] @ (a.pad - a.lever))[1])
        else:
            stroke.append(m["selector"][1, 3])
            if name == "seated-leg-curl":
                roller = m["roller_arm"][:3, :3] @ a.arm + m["roller_arm"][:3, 3]
                shin = pose[: len(a.mask)][a.mask, 1:]
                joint.append(np.linalg.norm(shin - roller[1:], axis=1).min() - 0.082)
            else:
                feet.append(soles[:, 1].min() - a.deck)
                v = a.b.v
                h = v[:, 1] / a.rig.scale
                for s, key, idx, pos in a.sides:
                    select = (v[:, 0] * s > 0) & (h < 0.59) & (h > 0.451) & (np.abs(v[:, 0]) < 0.18)
                    pad = m["pad_" + key]
                    local = (pose[: len(v)][select] - pad[:3, 3]) @ pad[:3, :3]
                    points = local[np.abs(local[:, 2]) < 0.057]
                    joint.append(0.076 - 0.0285 - (s * points[:, 0]).max())
    assert np.all(np.diff(stroke) > 0), np.diff(stroke)
    if feet:
        assert max(abs(np.array(feet))) < 0.005, (min(feet), max(feet))
    assert max(abs(np.array(joint))) < 0.003, (min(joint), max(joint))
    print(
        name,
        sex,
        "load travel mm",
        round(np.ptp(stroke) * 1000, 2),
        "pad clearance mm",
        np.round([min(joint) * 1000, max(joint) * 1000], 2),
        "support deviation mm",
        round(max(abs(np.array(feet))) * 1000, 2) if feet else "roller",
        flush=True,
    )


if __name__ == "__main__":
    for name in LESSONS:
        for sex in ("male", "female"):
            check(name, sex)
