"""Check the two dumbbell lessons in the same metre-scale frame used for binding.

Numerical tolerances describe this rig and geometry, not clinical training limits.
Technique references:
https://www.acefitness.org/resources/everyone/exercise-library/26/lateral-raise/
https://www.puregym.com/exercises/chest/bench-press/incline-dumbbell-press/
https://www.acefitness.org/resources/everyone/exercise-library/25/incline-chest-press/
"""

import numpy as np
from live import Tutorial, VIEWS
from strength import Y, Z


def degrees(v, reference):
    return np.degrees(np.arccos(np.clip(v @ reference, -1, 1)))


def check(name, sex):
    demo = Tutorial(name, sex)
    action = demo.action
    press = name == "incline-press"
    back_normal = action.trunk @ Z
    back_axis = action.trunk @ Y
    offsets = []
    tilts = []
    loads = []
    elevations = []
    heights = []
    gaps = []
    for t in np.linspace(0, 1, 101):
        shift, upper, elbow, frame = action.drives(t)
        wrist = elbow + action.c.length * frame[1]
        handle = elbow + action.c.center @ frame
        offsets.append(np.linalg.norm((wrist - elbow)[[0, 2]]) * 1000)
        loads.append(np.linalg.norm((handle - elbow)[[0, 2]]) * 1000)
        tilts.append(90 - degrees(frame[0], Y))
        elevations.append(degrees(upper, -Y))
        heights.append(handle[1])
        np.testing.assert_allclose(frame @ frame.T, np.eye(3), atol=1e-8)
        np.testing.assert_allclose(np.linalg.norm(elbow - action.S - shift), action.L, atol=1e-8)
        if not press:
            assert handle[1] < elbow[1] < action.S[1] + shift[1]
            assert 3 < degrees(upper, frame[1]) < 10

    for sample in np.linspace(0, 1, VIEWS[name][-1]):
        posed = demo.pose(sample)
        for h, xf in enumerate(demo.placements[:2]):
            center = (xf["base"] @ [0, 0.07139, 0, 1])[:3]
            contact = action.contacts[h] - Y * action.base[: len(action.b.v)][action.rig.feet, 1].min()
            np.testing.assert_allclose(center, contact, atol=0.0001)
        if press:
            # Both contact regions are well inside the upholstered face, away
            # from the rounded corners. Negative means soft-pad compression.
            local = posed - [0, 0.333, 0.234]
            lateral = abs(local[:, 0])
            depth = local @ back_normal
            along = local @ back_axis
            back = (lateral < 0.135) & (along > 0.42) & (along < 0.61)
            head = np.arange(len(posed)) >= len(action.b.v)
            seat = (lateral < 0.135) & (posed[:, 2] > 0.32) & (posed[:, 2] < 0.59)
            gaps.append(
                np.array(
                    [posed[seat, 1].min() - 0.444, depth[back].min() - 0.111, depth[head].min() - 0.111]
                )
                * 1000
            )
            # Inner end caps cannot pass through each other.
            weights = demo.items[0].pose(demo.placements[0], sample)
            assert min(p[:, 0].min() for p, _ in weights) > 0.01
    assert np.all(np.diff(heights) > 0)
    if press:
        assert max(offsets) < 13 and max(loads) < 13
        assert np.max(np.abs(gaps)) < 6
        print(
            name,
            sex,
            "max wrist/elbow and load/elbow offset in mm:",
            np.round([max(offsets), max(loads)], 2),
            "seat/back/head gaps in mm:",
            np.round(np.min(gaps, axis=0), 2),
            np.round(np.max(gaps, axis=0), 2),
        )
    else:
        assert np.all(np.diff(tilts) > -1e-7)
        assert 89 < elevations[-1] <= 90 and 4 < tilts[-1] < 6
        assert np.max(np.abs(np.array(tilts)[np.array(elevations) < 60])) < 1.0e-6
        print(
            name,
            sex,
            "peak elevation / max handle tilt (degrees):",
            np.round([max(elevations), max(tilts)], 2),
        )


if __name__ == "__main__":
    for exercise in ("incline-press", "lateral-raise"):
        for model in ("male", "female"):
            check(exercise, model)
