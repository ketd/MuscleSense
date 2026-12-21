"""Smooth, featureless display head lofted to FitMit's crown and neck.
Y up, Z forward. The last loops sit underneath the existing neck.
"""

import numpy as np
from scipy.interpolate import CubicSpline


def make_head(b):
    top = float(np.max(b.v[:, 1]))
    female = b.sex == "female"
    sx, sy, sz = (0.931, 0.963, 0.94) if female else (1.0, 1.0, 1.0)
    # A swept set of cranial, zygomatic, mandibular and cervical sections.
    # Each ring runs front -> left -> back. All measurements in mm.
    # down  pitch  halfwidth   rear    front   lower-face taper
    rings = np.array(
        [
            [-4, 0, 0, -10, -10, 0],
            [-2, 0, 20, -35, 14, 0],
            [5, 0, 40, -58, 39, 0],
            [17, 0, 57, -78, 60, 0],
            [36, 0, 71, -95, 79, 0],
            [59, 0, 79, -103, 90, 0.01],
            [84, 0, 82, -108, 96, 0.025],
            [106, 0, 80, -106, 97, 0.025],
            [124, 2, 76, -99, 96, 0.015],
            [139, 7, 73, -89, 99, 0.013],
            [151, 13, 69, -80, 100, 0.055],
            [163, 20, 65, -71, 98, 0.11],
            [174, 26, 60, -64, 95, 0.16],
            [181, 31, 55, -60, 91, 0.19],
            [187, 32, 51, -60, 81, 0.18],
            [191, 29, 49, -60, 61, 0.08],
            [201, 18, 49, -65, 48, 0.03],
            [214, 10, 50, -70, 44, 0.01],
            [228, 5, 51, -73, 42, 0.00],
            [240, 2, 50, -71, 38, 0.00],
            [255, 0, 40, -60, 29, 0.00],
            [280, 0, 24, -42, 12, 0.00],
            [295, 0, 0, -19, -19, 0.00],
        ],
        float,
    )
    if female:
        rings[10:16, 2] *= [0.998, 0.986, 0.961, 0.943, 0.94, 0.97]
        rings[11:16, 4] -= [1, 1, 2, 2, 1]
    nr, nt = 67, 88
    t = np.linspace(0, len(rings) - 1, nr + 2)[1:-1]
    d, pitch, w, rear, front, taper = CubicSpline(np.arange(len(rings)), rings)(t).T[:, :, None]
    theta = np.arange(nt) * (2 * np.pi / nt)
    c, s = np.cos(theta), np.sin(theta)
    # Place the lateral flare of the jaw behind the chin. Keep the cheek
    # plane broad but turn toward the chin on the lower-most facial rings.
    x = w * s * (1 - taper * c)
    y = -(d + pitch * c)
    z = (front + rear) / 2 + (front - rear) / 2 * c
    z += np.exp(-(((d - 123) / 58) ** 2)) * c.clip(min=0) * s**2 * 17
    z -= np.exp(-(((d - 183) / 22) ** 2)) * c.clip(min=0) * s**2 * 16
    v = np.vstack((np.stack((x, y, z), axis=-1).reshape(-1, 3), [0, 4, -10], [0, -295, -19]))
    v *= np.array([sx, sy, sz]) * 0.001
    v[:, 1] += top
    a = np.arange((nr - 1) * nt)
    n = a + np.where(a % nt == nt - 1, 1 - nt, 1)
    u = np.arange(nt)
    vtx = (u + 1) % nt
    last = nt * (nr - 1)
    f = np.vstack(
        (
            np.c_[a, a + nt, n],
            np.c_[n, a + nt, n + nt],
            np.c_[u, vtx, np.full(nt, nr * nt)],
            np.c_[last + u, np.full(nt, nr * nt + 1), last + vtx],
        )
    ).astype(np.int32)
    return v, f, top - 0.225 * sy
