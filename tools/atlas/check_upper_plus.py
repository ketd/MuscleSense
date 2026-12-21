"""Regression checks for the upper-body stations and trunk rigs.

These geometric limits describe this particular character and equipment set.
They are not recommendations for a trainee.
"""

import numpy as np
from strength import Y
from upper_plus import LESSONS, Fly, Assisted, AbCrunch, HipThrust, RomanChair, Raise


def angle(a, b):
    cosine = a @ b / np.linalg.norm(a) / np.linalg.norm(b)
    return np.degrees(np.arccos(np.clip(cosine, -1, 1)))


def check(cls, sex):
    actor = cls(sex)
    elbow = []
    wrist = []
    lifts = []
    previous = None
    contacts = []
    feet = None
    for t in np.linspace(0, 1, 31):
        body = actor.pose(t)
        assert np.isfinite(body).all()
        if previous is not None:
            assert np.max(np.linalg.norm(body - previous, axis=1)) < 0.073
        previous = body
        positions = actor.equipment(t)
        assert positions.keys() == actor.items[0].bind.keys()
        for m in positions.values():
            assert np.isclose(np.linalg.det(m[:3, :3]), 1)
        S, E, W, G, H = actor.joints(t)
        assert np.allclose(H @ H.T, np.eye(3))
        elbow.append(angle(S - E, W - E))
        wrist.append(angle(W - E, H[1]))
        local = body - actor.origin
        if not isinstance(actor, Assisted):
            current = body[: len(actor.b.v)][actor.rig.feet]
            if feet is None:
                feet = current
            if isinstance(actor, HipThrust):
                # The ankle rotates above the planted sole. Check the
                # contact band behind the 10 mm outer shoe envelope.
                support = (feet - actor.foot_plate) @ actor.panel
                planted = support[:, 1] < 0.073
                assert planted.sum() > 10
                assert np.max(abs(current[planted] - feet[planted])) < 0.0001
                assert np.max(np.linalg.norm(current - feet, axis=1)) < 0.01
            else:
                assert np.max(abs(current - feet)) < 0.0001

        if "weights" in positions:
            lifts.append(positions["weights"][1, 3])
            # Follow the cable end from the surface of the selector stack.
            start = actor.origin + [0 - 0.813, 0.905, -0.363]
            lead = actor.warp_part("base", start[None, :], t)[0]
            assert np.allclose(lead, positions["weights"][:3, 3] + 0.266 * Y, atol=1e-6)
        if isinstance(actor, Assisted):
            # Ensure clearance around the top grip, including the last part of each repetition.
            crown = local[len(actor.b.v) :]
            assert np.linalg.norm(crown[:, 1:] - [2.072, 0.151], axis=1).min() > 0.020
            assert np.isclose(positions["carriage"][1, 3] + 0.1565, actor._deck(t))
            continue
        if isinstance(actor, AbCrunch):
            m = positions["yoke"]
            roller = m[:3, 3] + m[:3, :3] @ np.array([0.0, 0.381, 0.234])
            chest = (
                (abs(actor.b.v[:, 0]) < 0.131)
                & (actor.b.v[:, 1] > 1.19 * actor.rig.scale)
                & (actor.b.v[:, 1] < 1.41 * actor.rig.scale)
            )
            gap = np.min(np.linalg.norm((body[: len(chest)][chest] - roller)[:, 1:], axis=1)) - 0.077
            contacts.append(gap)
            assert abs(gap) < 0.005
            continue
        if isinstance(actor, HipThrust):
            hip, knee = actor.chain(t)
            assert np.isclose(np.linalg.norm(knee - hip), actor.thigh)
            assert np.isclose(np.linalg.norm(actor.ankle - knee), actor.shin)
            rail = positions["cradle"]
            assert np.allclose(hip, rail[:3, 3] + rail[:3, :3] @ (actor.seat - actor.pivot))
            pad = rail[:3, 3] + rail[:3, :3] @ (np.array([0, 0.641, -0.08]) - actor.pivot)
            central = body[abs(body[:, 0]) < 0.18]
            gap = np.min(np.linalg.norm(central[:, 1:] - pad[1:], axis=1)) - 0.070
            contacts.append(gap)
            assert abs(gap) < 0.006
            continue
        if isinstance(actor, RomanChair):
            # Evaluate the anterior thigh surface in the local pad frame.
            pad = positions["hip_support"][:3, 3] + [0, 0.245, 0.14]
            q = (body[: len(actor.b.v)] - pad) @ actor.rail
            i = (abs(q[:, 1]) < 0.142) & (abs(q[:, 0]) < 0.232) & (abs(actor.b.v[:, 0]) < 0.175)
            gap = -0.054 - q[i, 2].max()
            contacts.append(gap)
            assert abs(gap) < 0.006
            continue
        if isinstance(actor, Raise):
            pts = (local - actor.fixed) @ actor.axis(t, 1) + actor.fixed
            inside = pts[(pts[:, 2] > -0.029) & (pts[:, 2] < 0.21)]
            radius = 0.35 - (0.025 - 0.004 * t if actor.c.female else 0.012 + 0.015 * t)
            gap = np.linalg.norm(inside[:, :2] - [radius, 0.873], axis=1).min() - 0.065
            contacts.append(gap)
            assert abs(gap) < 0.005
        # Check that each tracked palm centre is carried by the actual handle.
        part = "arm_R"
        m = positions[part]
        origin = actor.items[0].bind[part][:3, 3]
        gp = actor.grip + actor.origin - origin
        real = m[:3, :3] @ actor.warp_part(part, gp[None, :], t)[0] + m[:3, 3]
        goal = G * actor.face_tower
        if isinstance(actor, Fly):
            goal[0] = abs(goal[0])
        assert np.linalg.norm(real - actor.origin - goal) < 0.0001
    if lifts:
        assert np.all(np.diff(lifts) > 0) or np.all(np.diff(lifts) < 0)
    assert max(wrist) < 30
    mm = np.max(np.abs(contacts)) * 1000 if contacts else None
    print(
        actor.exercise,
        sex,
        "elbow range and max wrist angle",
        np.round([min(elbow), max(elbow), max(wrist)], 1),
        "contact deviation (mm)",
        round(mm, 2) if mm is not None else "-",
        flush=True,
    )


if __name__ == "__main__":
    for cls, _ in LESSONS.values():
        for sex in ("male", "female"):
            check(cls, sex)
