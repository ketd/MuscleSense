"""Metric models of commercial cardiovascular equipment. In all scenes
the athlete faces +Y. References establish scale and equipment type only."""

from kit import *

X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
sides = (-1, 1)


def lcd(y, z, w, h, depth, tilt, readout, metric, big=False):
    """A molded shell, gasket and inset digital instrument face."""
    a = radians(tilt)
    up = Vector((0, sin(a), cos(a)))
    front = Vector((0, -cos(a), sin(a)))
    rot = (-a, 0, 0)

    def p(x, v, d=0):
        return Vector((x * w, y, z)) + up * (h * v) + front * (depth * 0.5 + d)

    def cell(x, v, dx, dy, mat, d=0.00403):
        box(p(x, v, d), (w * dx, 0.00085, h * dy), mat, 0.00022, rot)

    box((0, y, z), (w, depth, h), "frame", min(0.021, depth * 0.4), rot)
    box(p(0, 0), (w * 0.974, 0.006, h * 0.954), "rubber", 0.003, rot)
    box(p(0, 0.013, 0.002), (w * 0.91, 0.004, h * 0.84), "screen", 0.002, rot)
    label(readout, p(0, 0.16, 0.00432), front, up, h * (0.18 if big else 0.207), "digit")
    label(metric, p(0, -0.022, 0.00432), front, up, h * 0.078, "white")
    cell(-0.325, 0.341, 0.17, 0.016, "orange")
    cell(0.324, 0.341, 0.14, 0.014, "edge")
    cell(0.327, 0.341, 0.077, 0.016, "digit", 0.00423)
    cell(0, -0.117, 0.787, 0.007, "edge")
    if big:
        for i in range(28):
            ht = 0.052 + 0.035 * (1 + sin(i * 0.77)) + 0.045 * abs(sin(i * 1.72)) + 0.018 * (i % 3)
            cell(
                -0.385 + i * 0.0286, -0.353 + ht / 2, 0.0195, ht, "orange" if i in range(12, 16) else "slate"
            )
        label("5.0", p(-0.329, 0.109, 0.00432), front, up, h * 0.083, "white")
        label("138", p(0.329, 0.109, 0.00432), front, up, h * 0.083, "white")
        label("KM", p(-0.329, -0.016, 0.00432), front, up, h * 0.057, "edge")
        label("BPM", p(0.329, -0.016, 0.00432), front, up, h * 0.057, "edge")
    else:
        for i in range(9):
            cell((i - 4) * 0.075, -0.227, 0.054, 0.048, "digit" if i < 5 else "slate")
        for i in range(3):
            disc(
                p((i - 1) * 0.195, -0.35, 0.0047), front, w * 0.036, 0.002, "orange" if i == 1 else "edge", 12
            )


def _feet(y, width):
    box((0, y, 0.059), (width, 0.074, 0.075), "frame", 0.019)
    for side in sides:
        x = side * (width * 0.5 - 0.045)
        disc((x, y, 0.013), Z, 0.044, 0.026, "rubber", 24, 0.004)
        box((side * (width * 0.5 - 0.014), y, 0.059), (0.034, 0.081, 0.079), "rubber", 0.011)
        bolt((x, y, 0.096), Z, 0.008, "slate")


def build_treadmill():
    # Independent front and back roller pivots, static belt surface.
    for s in sides:
        x = s * 0.35
        for y in (-0.836, 0.775):
            box((x, y, 0.051), (0.105, 0.154, 0.081), "frame", 0.019)
            box((x, y, 0.014), (0.109, 0.156, 0.028), "rubber", 0.009)
        prism(
            [
                (-1.047, 0.129),
                (-0.998, 0.078),
                (-0.88, 0.061),
                (0.899, 0.061),
                (1.037, 0.116),
                (1.037, 0.163),
                (0.932, 0.205),
                (-0.97, 0.205),
                (-1.047, 0.179),
            ],
            0.133,
            "frame",
            0.015,
            x,
        )
        prism(
            [(-0.974, 0.152), (-0.841, 0.108), (0.496, 0.108), (0.698, 0.166), (-0.97, 0.166)],
            0.008,
            "slate",
            0.003,
            s * 0.417,
        )
        beam((s * 0.418, -0.83, 0.103), (s * 0.418, 0.465, 0.103), 0.006, 0.008, "orange", 0.002)
        for y in (-0.935, 0.48, 0.918):
            bolt((s * 0.4165, y, 0.13), (s, 0, 0), 0.010, "slate")
        box((x, -0.196, 0.208), (0.13, 1.593, 0.025), "slate", 0.011)
        box((x, -0.196, 0.221), (0.103, 1.551, 0.012), "rubber", 0.005)
        for i in range(5):
            box((x + 0.017 * (i - 2), -0.19, 0.227), (0.009, 1.496, 0.003), "frame", 0.001)
        for i in range(4):
            box(
                (x, -0.892 + i * 0.036, 0.22975), (0.056, 0.011, 0.003), "orange" if i == 0 else "edge", 0.001
            )
        box((x, -0.994, 0.157), (0.14, 0.103, 0.133), "rubber", 0.018)
        disc((x, -1.043, 0.155), Y, 0.021, 0.009, "slate", 24)
        disc((x, -1.049, 0.155), Y, 0.014, 0.006, "rubber", 12)
        disc((x, -1.053, 0.155), Y, 0.008, 0.006, "silver", 6)
        # Front transit wheel and concealed fasteners.
        disc((s * 0.389, 0.915, 0.054), X, 0.051, 0.048, "rubber", 32, 0.005)
        disc((s * 0.414, 0.915, 0.054), X, 0.021, 0.006, "slate", 22)
        bolt((s * 0.417, 0.915, 0.054), (s, 0, 0), 0.008)
    box((0, -0.195, 0.119), (0.579, 1.52, 0.076), "frame", 0.008)
    for pos, key in ((-0.969, "rear_roller"), (0.575, "drive_roller")):
        with part(key, (0, pos, 0.158)):
            disc((0, pos, 0.158), X, 0.045, 0.56, "rubber", 48)
            disc((0, pos, 0.158), X, 0.019, 0.594, "silver", 24)
    box((0, -0.197, 0.2), (0.558, 1.544, 0.006), "rubber", 0.001)
    # Flush recessed tread seam and service stripes.
    for y in (-0.585, -0.581):
        box((0, y, 0.20312), (0.532, 0.0016, 0.00032), "frame", 0)
    for s in sides:
        box((s * 0.268, -0.197, 0.2033), (0.0028, 1.531, 0.001), "edge", 0)
        for i in range(13):
            box((s * 0.258, -0.929 + i * 0.119, 0.2036), (0.009, 0.022, 0.0012), "edge", 0)
    # Curved motor shroud, layered bevel and vent pattern.
    prism(
        [
            (0.531, 0.212),
            (0.546, 0.248),
            (0.686, 0.32),
            (0.759, 0.33),
            (0.951, 0.33),
            (1.031, 0.273),
            (1.04, 0.112),
            (0.866, 0.083),
            (0.618, 0.083),
            (0.61, 0.212),
        ],
        0.753,
        "frame",
        0.023,
    )
    prism(
        [(0.575, 0.264), (0.714, 0.328), (0.911, 0.332), (0.957, 0.312), (0.915, 0.283), (0.716, 0.287)],
        0.65,
        "slate",
        0.009,
    )
    for i in range(19):
        box(
            (i * 0.026 - 0.234, 0.639, 0.2975), (0.012, 0.086, 0.006), "rubber", 0.0025, (radians(24.8), 0, 0)
        )
    for s in sides:
        x = s * 0.383
        prism(
            [(0.573, 0.165), (0.599, 0.33), (0.71, 0.40), (0.905, 0.373), (0.961, 0.219), (0.921, 0.143)],
            0.114,
            "slate",
            0.017,
            x,
        )
        cyl((x, 0.692, 0.357), (x, 0.792, 0.355), 0.035, "rubber")
        beam((x, 0.793, 0.246), (x, 0.542, 1.04), 0.09, 0.132, "frame", 0.018)
        beam((x + s * 0.044, 0.756, 0.353), (x + s * 0.044, 0.566, 0.955), 0.009, 0.085, "slate", 0.004)
        beam((x + s * 0.049, 0.764, 0.374), (x + s * 0.049, 0.713, 0.536), 0.003, 0.017, "orange", 0.001)
        for y, z in ((0.718, 0.31), (0.865, 0.299), (0.571, 0.933)):
            bolt((s * 0.44 if z < 0.4 else s * 0.431, y, z), (s, 0, 0), 0.009)
        # Long side grips with a recurved brace and trim rings.
        tube(
            [(x, 0.658, 0.7), (x, 0.553, 0.796), (x, 0.322, 0.927), (x, 0.032, 0.929)], 0.024, "frame", 0.046
        )
        tube([(x, 0.553, 1.013), (x, 0.46, 0.971), (x, 0.29, 0.93), (x, -0.153, 0.93)], 0.029, "frame", 0.075)
        disc((x, 0.086, 0.93), Y, 0.034, 0.48, "rubber", 32, 0.008)
        for y in (-0.133, 0.30):
            disc((x, y, 0.93), Y, 0.035, 0.009, "slate", 28, 0.002)
        disc((x, -0.155, 0.93), Y, 0.028, 0.009, "frame", 24, 0.003)
    # Dash bridge with recessed drink caddies on either side.
    box((0, 0.546, 1.015), (0.873, 0.272, 0.115), "frame", 0.038)
    box((0, 0.55, 1.055), (0.887, 0.258, 0.044), "slate", 0.021)
    for s in sides:
        x = 0.335 * s
        ring((x, 0.533, 1.096), Z, 0.074, 0.055, 0.043, "frame", 40)
        disc((x, 0.533, 1.078), Z, 0.055, 0.003, "rubber", 40)
        torus((x, 0.533, 1.118), Z, 0.065, 0.009, "rubber", 40, 8)
        # Heart-rate grips are integrated into the transverse bar.
        tube(
            [
                (s * 0.321, 0.46, 1.01),
                (s * 0.278, 0.301, 0.984),
                (s * 0.115, 0.301, 0.984),
                (s * 0.086, 0.44, 1.009),
            ],
            0.022,
            "rubber",
            0.038,
        )
        disc((s * 0.194, 0.301, 0.984), X, 0.023, 0.121, "silver", 24, 0.003)
        disc((s * 0.194, 0.301, 0.984), X, 0.0235, 0.01, "frame", 20)
        box((s * 0.169, 0.437, 1.077), (0.108, 0.045, 0.015), "rubber", 0.007)
        for off in (-1, 1):
            box((s * 0.169 + 0.024 * off, 0.437, 1.087), (0.041, 0.033, 0.009), "frame", 0.004)
            box((s * 0.169 + 0.024 * off, 0.437, 1.092), (0.018, 0.003, 0.001), "white", 0)
            if off == 1:
                box((s * 0.169 + 0.024 * off, 0.437, 1.0921), (0.003, 0.018, 0.001), "white", 0)
    box((0, 0.449, 1.08), (0.17, 0.093, 0.016), "frame", 0.008)
    disc((0, 0.429, 1.094), Z, 0.032, 0.016, "rubber", 32, 0.004)
    disc((0, 0.429, 1.106), Z, 0.028, 0.013, "orange", 32, 0.004)
    box((0, 0.429, 1.11285), (0.017, 0.017, 0.001), "white", 0.0003)
    # Monitor pivots about the lower edge, fixed friction caps at the sides.
    for s in sides:
        beam((s * 0.161, 0.594, 1.03), (s * 0.161, 0.573, 1.125), 0.042, 0.055, "frame", 0.009)
    disc((0, 0.573, 1.123), X, 0.027, 0.376, "rubber", 28, 0.002)
    with part("display_tilt", (0, 0.573, 1.123)):
        beam((0, 0.573, 1.123), (0, 0.643, 1.235), 0.148, 0.032, "frame", 0.008)
        lcd(0.626, 1.267, 0.501, 0.305, 0.063, 19, "08:42", "MIN / SEC", True)


ASSETS = {
    "treadmill": dict(
        name="商用电动跑步机",
        build=build_treadmill,
        angle=48,
        elevation=23,
        refs=[
            (
                "Life Fitness · Integrity+ Treadmill",
                "https://www.lifefitness.com/en-us/catalog/cardio/treadmills/integrity-plus",
            )
        ],
        note="显示屏绕横轴调整角度，前后滚筒分别绕 X 轴转动。跑带为静态表面。",
    ),
}


def build_bike():
    # Wide outriggers and a raised longitudinal backbone allow full crank rotation.
    for y in (-0.438, 0.473):
        _feet(y, 0.609)
    beam((0, -0.448, 0.103), (0, 0.479, 0.103), 0.108, 0.068, "frame", 0.016)
    for s in sides:
        beam((0.053 * s, -0.389, 0.1), (0.053 * s, 0.399, 0.1), 0.003, 0.023, "slate", 0.001)
        # Front pick-up wheels rotate on their own through-bolts.
        x = 0.215 * s
        prism(
            [(0.46, 0.066), (0.46, 0.111), (0.552, 0.086), (0.571, 0.04), (0.507, 0.04)],
            0.031,
            "slate",
            0.007,
            x,
        )
        disc((x + s * 0.032, 0.543, 0.044), X, 0.041, 0.031, "rubber", 30, 0.005)
        disc((x + s * 0.048, 0.543, 0.044), X, 0.02, 0.004, "frame", 20)
        bolt((x + s * 0.05, 0.543, 0.044), (s, 0, 0), 0.007)
        # Split rear triangle; the rotor and centerline seat column clear one another.
        beam((x * 0.23, -0.396, 0.362), (x * 0.23, -0.412, 0.129), 0.033, 0.062, "frame", 0.012)
        beam((x * 0.23, -0.4, 0.388), (x * 0.23, -0.052, 0.143), 0.033, 0.054, "frame", 0.011)
        beam((x * 0.23, -0.398, 0.377), (x * 0.23, -0.176, 0.669), 0.033, 0.052, "frame", 0.011)
        beam((x * 0.23, -0.176, 0.669), (x * 0.23, 0.051, 0.245), 0.033, 0.064, "frame", 0.011)
        prism(
            [(-0.44, 0.35), (-0.421, 0.428), (-0.37, 0.429), (-0.31, 0.367), (-0.376, 0.321)],
            0.028,
            "slate",
            0.01,
            s * 0.051,
        )
    # Laminated flywheel with two stainless brake tracks and a keyed central boss.
    rear = (0, -0.396, 0.384)
    with part("flywheel", rear):
        disc(rear, X, 0.229, 0.03, "slate", 72, 0.003)
        ring(rear, X, 0.241, 0.206, 0.039, "silver", 72)
        ring(rear, X, 0.227, 0.221, 0.04, "orange", 72)
        disc(rear, X, 0.038, 0.082, "silver", 36, 0.004)
        for s in sides:
            ring((s * 0.016, -0.396, 0.384), X, 0.181, 0.146, 0.004, "frame", 64)
            ring((s * 0.0167, -0.396, 0.384), X, 0.14, 0.137, 0.004, "silver", 56)
            for i in range(6):
                a = pi * i / 3
                disc(
                    (s * 0.0165, -0.396 + 0.115 * sin(a), 0.384 + 0.115 * cos(a)),
                    X,
                    0.013,
                    0.005,
                    "rubber",
                    16,
                )
    disc(rear, X, 0.017, 0.169, "chrome", 20)
    for s in sides:
        if s < 0:
            bolt((s * 0.084, -0.396, 0.384), (s, 0, 0), 0.012)
        # Magnetic braking caliper astride the rim at its highest point.
        prism(
            [
                (-0.405, 0.629),
                (-0.403, 0.573),
                (-0.297, 0.551),
                (-0.266, 0.583),
                (-0.307, 0.632),
                (-0.358, 0.657),
            ],
            0.034,
            "frame",
            0.006,
            s * 0.042,
        )
        bolt((s * 0.0588, -0.35, 0.6), (s, 0, 0), 0.008)
        beam((s * 0.041, -0.323, 0.606), (s * 0.041, -0.188, 0.676), 0.028, 0.036, "frame", 0.008)
    box((0, -0.353, 0.64), (0.117, 0.071, 0.027), "frame", 0.008)
    # Adjustable saddle assembly. The sliding rail, clamp and cushion share a post.
    beam((0, -0.15, 0.591), (0, -0.189, 0.746), 0.081, 0.082, "frame", 0.012)
    beam((0, -0.181, 0.719), (0, -0.19, 0.755), 0.091, 0.093, "rubber", 0.006)
    with part("seat_post", (0, -0.189, 0.746)):
        beam((0, -0.168, 0.675), (0, -0.232, 0.918), 0.05, 0.051, "silver", 0.007)
        for i in range(8):
            disc((0.025, -0.195 - 0.0044 * i, 0.772 + 0.0167 * i), X, 0.0038, 0.0015, "frame", 12)
        box((0, -0.234, 0.915), (0.068, 0.112, 0.047), "slate", 0.008)
        box((0, -0.241, 0.938), (0.046, 0.212, 0.021), "silver", 0.005)
        box((0, -0.241, 0.952), (0.052, 0.054, 0.022), "frame", 0.006)
        for s in sides:
            tube(
                [
                    (s * 0.05, -0.322, 0.99),
                    (s * 0.045, -0.314, 0.959),
                    (s * 0.014, -0.239, 0.957),
                    (s * 0.014, -0.147, 0.967),
                    (s * 0.014, -0.139, 0.99),
                ],
                0.006,
                "chrome",
                0.022,
                10,
            )
        # Variable-width saddle with relieved crown and a welt around its edge.
        sections = [
            (-0.38, 0.009, 1.016, 0.008),
            (-0.374, 0.048, 1.016, 0.015),
            (-0.36, 0.077, 1.013, 0.022),
            (-0.338, 0.086, 1.008, 0.026),
            (-0.312, 0.084, 1.003, 0.027),
            (-0.282, 0.071, 0.999, 0.026),
            (-0.245, 0.05, 0.994, 0.024),
            (-0.209, 0.035, 0.992, 0.022),
            (-0.161, 0.029, 0.991, 0.021),
            (-0.138, 0.026, 0.991, 0.019),
            (-0.124, 0.019, 0.991, 0.016),
            (-0.117, 0.009, 0.991, 0.009),
        ]
        saddle = []
        panels = []
        count = 28
        for i, (ys, rx, zc, rz) in enumerate(sections):
            for j in range(count):
                a = j * 2 * pi / count
                xx = rx * cos(a)
                relief = exp(-((xx / 0.017) ** 2) - ((ys + 0.304) / 0.07) ** 2) * 0.007 * max(sin(a), 0)
                saddle.append((xx, ys, zc + rz * sin(a) - relief))
                if i:
                    l = (i - 1) * count + j
                    n = (i - 1) * count + (j + 1) % count
                    panels.append((l, l + count, n + count, n))
        panels.extend([tuple(range(count)), tuple(reversed(range(len(saddle) - count, len(saddle))))])
        put(saddle, panels, "pad")
        for ss in sides:
            tube(
                [(ss * rx * 0.996, ys, zc - 0.004) for ys, rx, zc, rz in sections],
                0.0028,
                "edge",
                0.008,
                8,
                3,
            )
        box((0, -0.241, 0.97), (0.045, 0.098, 0.024), "rubber", 0.005)
        disc((0, -0.236, 0.909), X, 0.012, 0.115, "chrome", 18)
        disc((0.063, -0.236, 0.909), X, 0.019, 0.021, "orange", 24, 0.003)
    disc((0, -0.233, 0.728), Y, 0.011, 0.058, "silver", 16)
    disc((0, -0.271, 0.728), Y, 0.024, 0.028, "orange", 24, 0.005)
    # Angular forward mast. The forged shell straddles the bottom bracket.
    prism(
        [(-0.092, 0.143), (-0.065, 0.346), (0.053, 0.385), (0.226, 0.153), (0.179, 0.113), (-0.02, 0.102)],
        0.089,
        "frame",
        0.013,
    )
    beam((0, 0.092, 0.168), (0, 0.336, 0.809), 0.09, 0.114, "frame", 0.018)
    beam((0, 0.29, 0.68), (0, 0.403, 0.147), 0.079, 0.084, "frame", 0.015)
    for s in sides:
        beam((s * 0.0455, 0.153, 0.346), (s * 0.0455, 0.311, 0.758), 0.006, 0.058, "slate", 0.002)
        beam((s * 0.049, 0.165, 0.385), (s * 0.049, 0.20, 0.478), 0.002, 0.037, "orange", 0.001)
        bolt((s * 0.047, 0.291, 0.689), (s, 0, 0), 0.008)
    beam((0, 0.327, 0.785), (0, 0.341, 0.823), 0.098, 0.118, "rubber", 0.008)
    # Saddle-to-handle resistance dial and bottle cradle.
    cyl((0, 0.223, 0.657), (0, 0.18, 0.759), 0.016, "chrome", 20)
    cyl((0, 0.183, 0.753), (0, 0.172, 0.788), 0.038, "frame", 28, 0.005)
    cyl((0, 0.171, 0.782), (0, 0.159, 0.807), 0.04, "orange", 32, 0.006)
    for s in sides:
        tube(
            [
                (s * 0.037, 0.309, 0.481),
                (s * 0.055, 0.284, 0.419),
                (s * 0.051, 0.196, 0.446),
                (s * 0.049, 0.188, 0.593),
                (s * 0.033, 0.235, 0.615),
            ],
            0.005,
            "slate",
            0.026,
            10,
        )
    tube([(-0.033, 0.235, 0.615), (0, 0.243, 0.613), (0.033, 0.235, 0.615)], 0.005, "slate", 0.014, 10)
    # Adjustable stem and multi-position road-style handlebars.
    disc((0.065, 0.32, 0.786), X, 0.015, 0.059, "silver", 16)
    disc((0.091, 0.32, 0.786), X, 0.025, 0.029, "orange", 24, 0.006)
    with part("handle_stem", (0, 0.336, 0.809)):
        beam((0, 0.311, 0.743), (0, 0.408, 0.997), 0.055, 0.067, "silver", 0.008)
        box((0, 0.405, 1.005), (0.083, 0.137, 0.056), "slate", 0.009)
        box((0, 0.402, 1.032), (0.062, 0.247, 0.035), "frame", 0.01)
        disc((0, 0.336, 1.052), X, 0.028, 0.407, "frame", 28, 0.004)
        for s in sides:
            x = s * 0.215
            tube(
                [
                    (s * 0.112, 0.336, 1.052),
                    (x, 0.336, 1.052),
                    (x, 0.426, 1.057),
                    (x, 0.557, 1.179),
                    (s * 0.164, 0.608, 1.183),
                ],
                0.022,
                "rubber",
                0.057,
                16,
            )
            tube(
                [
                    (s * 0.131, 0.338, 1.053),
                    (s * 0.131, 0.358, 1.122),
                    (s * 0.119, 0.473, 1.154),
                    (s * 0.09, 0.509, 1.15),
                ],
                0.017,
                "rubber",
                0.031,
                14,
            )
            disc((s * 0.136, 0.336, 1.052), X, 0.029, 0.018, "orange", 22, 0.002)
            disc((s * 0.165, 0.606, 1.183), (-s, 1, 0), 0.021, 0.012, "slate", 18)
            bolt((s * 0.0412, 0.395, 1.01), (s, 0, 0), 0.009)
        beam((0, 0.449, 1.04), (0, 0.503, 1.149), 0.048, 0.03, "slate", 0.005)
        lcd(0.491, 1.158, 0.145, 0.139, 0.035, 45, "086", "RPM")
    # Belt guard, raised front pulley cover and left-side exposed crank.
    crank = (0, 0, 0.318)
    prism(
        [
            (-0.419, 0.343),
            (-0.024, 0.213),
            (0.025, 0.218),
            (0.076, 0.253),
            (0.091, 0.329),
            (0.066, 0.385),
            (0.027, 0.413),
            (-0.404, 0.43),
            (-0.442, 0.411),
            (-0.445, 0.37),
        ],
        0.045,
        "frame",
        0.012,
        0.087,
    )
    beam((0.11, -0.363, 0.412), (0.11, -0.012, 0.398), 0.003, 0.012, "slate", 0.001)
    disc((0.111, 0, 0.318), X, 0.089, 0.014, "slate", 48, 0.004)
    disc((0.112, -0.396, 0.384), X, 0.042, 0.013, "slate", 32, 0.004)
    bolt((0.118, -0.396, 0.384), X, 0.009)
    disc(crank, X, 0.044, 0.237, "frame", 36, 0.003)
    disc((-0.075, 0, 0.318), X, 0.058, 0.027, "slate", 36, 0.006)
    with part("crank", crank):
        disc(crank, X, 0.018, 0.267, "chrome", 24)
        for s in sides:
            axis = (s, 0, 0)
            x = s * 0.132
            end = (x, s * 0.119, 0.318 - s * 0.12)
            disc((x, 0, 0.318), X, 0.032, 0.026, "frame", 24, 0.004)
            bolt((x + s * 0.0127, 0, 0.318), axis, 0.011)
            beam((x, 0, 0.318), end, 0.022, 0.028, "slate", 0.007)
            disc(end, X, 0.017, 0.028, "frame", 20, 0.003)
            cyl(end, (s * 0.206, end[1], end[2]), 0.009, "chrome", 14)
    for s in sides:
        x = s * 0.202
        y = s * 0.119
        z = 0.318 - s * 0.12
        with part("pedal_right" if s == 1 else "pedal_left", (x, y, z)):
            box((x, y, z), (0.114, 0.095, 0.025), "slate", 0.006)
            for i in range(5):
                box((x, y + i * 0.016 - 0.032, z + 0.014), (0.107, 0.009, 0.006), "rubber", 0.001)
            for j in sides:
                tube(
                    [
                        (x + j * 0.044, y - 0.016, z),
                        (x + j * 0.048, y - 0.004, z + 0.078),
                        (x + j * 0.041, y + 0.102, z + 0.068),
                        (x + j * 0.035, y + 0.112, z + 0.03),
                        (x + j * 0.035, y + 0.038, z),
                    ],
                    0.006,
                    "rubber",
                    0.019,
                    10,
                )
            tube(
                [
                    (x - 0.047, y + 0.016, z + 0.045),
                    (x - 0.049, y + 0.017, z + 0.086),
                    (x + 0.049, y + 0.017, z + 0.086),
                    (x + 0.047, y + 0.016, z + 0.045),
                ],
                0.009,
                "frame",
                0.023,
                10,
            )
            box((x + s * 0.048, y + 0.012, z + 0.057), (0.012, 0.024, 0.025), "orange", 0.004)


ASSETS["spin-bike"] = dict(
    name="动感单车",
    build=build_bike,
    angle=62,
    elevation=15,
    refs=[
        (
            "Keiser · M3i Indoor Bike",
            "https://www.keiser.com/fitness-equipment/cardio-training/m3i-indoor-cycle",
        )
    ],
    note="飞轮和曲柄各有 X 轴转心。脚踏可绕各自轴心转动，需跟随曲柄平移。座管和前把立可沿各自倾角调节。",
)


def _row_pads(y):
    # Molded bucket with a broad rear lip and a relieved front edge.
    def surface(xi, yi):
        x = 0.163 * xi * (1 - 0.16 * abs(yi) ** 4 - 0.055 * yi)
        yy = y + 0.112 * yi * (1 - 0.18 * abs(xi) ** 5)
        z = 0.35 + 0.011 * xi**4 + 0.009 * yi**4 - 0.006 * exp(-12 * (abs(xi) - 0.48) ** 2 - 6 * yi**2)
        return (x, yy, z)

    grid = 18
    v = []
    f = []
    for i in range(grid + 1):
        for j in range(grid + 1):
            v.append(surface(2 * i / grid - 1, 2 * j / grid - 1))
            if i and j:
                b = len(v) - 1
                f.append((b - grid - 2, b - 1, b, b - grid - 1))
    edge = [i * (grid + 1) for i in range(grid)] + [grid * (grid + 1) + i for i in range(grid)]
    edge += [(grid + 1) ** 2 - 1 - i * (grid + 1) for i in range(grid)] + [grid - i for i in range(grid)]
    top = edge
    for d, k in ((0.005, 1.038), (0.014, 1.061), (0.036, 1.055), (0.046, 1.021), (0.051, 0.955)):
        bot = []
        for i in edge:
            x, yy, z = v[i]
            bot.append(len(v))
            v.append((x * k, y + (yy - y) * k, z - d))
        for i in range(len(edge)):
            j = (i + 1) % len(edge)
            f.append((top[i], bot[i], bot[j], top[j]))
        top = bot
    mid = len(v)
    v.append((0, y, 0.298))
    for i in range(len(edge)):
        f.append((top[i], mid, top[(i + 1) % len(edge)]))
    put(v, f, "pad")


def build_rower():
    # Hollow extruded rail with steel running surface and fine channels.
    rail0, rail1 = -1.191, 0.181
    box((0, (rail1 + rail0) / 2, 0.19), (0.083, rail1 - rail0, 0.094), "frame", 0.009)
    box((0, -0.502, 0.238), (0.073, 1.358, 0.006), "silver", 0.002)
    for s in sides:
        for h in (0.167, 0.205):
            beam((s * 0.0415, -1.167, h), (s * 0.0415, 0.151, h), 0.0016, 0.005, "slate", 0)
        box((s * 0.038, -0.501, 0.228), (0.01, 1.359, 0.012), "silver", 0.002)
    box((0, -1.191, 0.19), (0.092, 0.058, 0.115), "rubber", 0.013)
    box((0, -1.131, 0.245), (0.084, 0.044, 0.023), "frame", 0.006)
    bolt((0, -1.131, 0.2563), Z, 0.008)
    _feet(-1.129, 0.43)
    _feet(0.912, 0.609)
    for s in sides:
        prism(
            [(-1.184, 0.085), (-1.184, 0.188), (-1.078, 0.19), (-1.043, 0.159), (-1.103, 0.085)],
            0.01,
            "slate",
            0.004,
            s * 0.0455,
        )
        bolt((s * 0.0503, -1.107, 0.162), (s, 0, 0), 0.01)
    box((0, -1.131, 0.12), (0.087, 0.09, 0.058), "frame", 0.009)
    # Carriage retains two sets of rollers; their outer shrouds run beside the rail.
    sy = -0.452
    with part("seat_slide", (0, sy, 0.254)):
        for s in sides:
            x = 0.053 * s
            prism(
                [
                    (sy - 0.11, 0.218),
                    (sy - 0.084, 0.191),
                    (sy + 0.084, 0.191),
                    (sy + 0.108, 0.23),
                    (sy + 0.076, 0.292),
                    (sy - 0.076, 0.292),
                ],
                0.013,
                "frame",
                0.005,
                x,
            )
            for off in (-0.065, 0.065):
                disc((s * 0.042, sy + off, 0.205), X, 0.016, 0.035, "rubber", 20)
                bolt((s * 0.0592, sy + off, 0.205), (s, 0, 0), 0.009)
                bolt((s * 0.0592, sy + off, 0.262), (s, 0, 0), 0.009)
        for off in (-0.065, 0.065):
            disc((0, sy + off, 0.262), X, 0.021, 0.079, "rubber", 24, 0.003)
            disc((0, sy + off, 0.262), X, 0.008, 0.125, "chrome", 18)
        box((0, sy, 0.297), (0.227, 0.186, 0.029), "frame", 0.013)
        _row_pads(sy)
    # Removable locking collar between the monorail and forward chain housing.
    box((0, 0.171, 0.201), (0.113, 0.111, 0.139), "frame", 0.016)
    box((0, 0.185, 0.266), (0.103, 0.168, 0.039), "slate", 0.012)
    disc((0, 0.134, 0.258), X, 0.011, 0.16, "silver", 20)
    box((0, 0.185, 0.287), (0.068, 0.104, 0.014), "orange", 0.005)
    prism(
        [
            (0.179, 0.152),
            (0.218, 0.302),
            (0.389, 0.38),
            (0.69, 0.535),
            (0.747, 0.539),
            (0.776, 0.424),
            (0.331, 0.177),
        ],
        0.097,
        "frame",
        0.018,
    )
    for s in sides:
        beam((s * 0.048, 0.347, 0.298), (s * 0.048, 0.744, 0.489), 0.004, 0.039, "slate", 0.002)
        beam((s * 0.05, 0.381, 0.314), (s * 0.05, 0.537, 0.389), 0.002, 0.014, "orange", 0.001)
        for yy, zz in ((0.212, 0.234), (0.14, 0.176), (0.575, 0.408)):
            bolt((s * (0.049 if yy > 0.35 else 0.056), yy, zz), (s, 0, 0), 0.009)
    # A side-mounted chain tunnel keeps the chain clear of the spinning blades.
    prism(
        [(0.611, 0.39), (0.64, 0.511), (0.935, 0.575), (1.02, 0.554), (1.023, 0.495), (0.91, 0.443)],
        0.033,
        "slate",
        0.007,
        -0.108,
    )
    box((-0.071, 0.667, 0.474), (0.06, 0.089, 0.067), "frame", 0.012)
    # Heel cups, traction ribs, toe plates, webbing and cam buckles.
    a = radians(43)
    rot = (a, 0, 0)
    up = Vector((0, cos(a), sin(a)))
    out = Vector((0, -sin(a), cos(a)))
    disc((0, 0.306, 0.213), X, 0.027, 0.375, "frame", 26, 0.004)
    for s in sides:
        x = s * 0.121

        def fp(dx, v, n):
            return Vector((x + dx, 0.3, 0.235)) + v * up + n * out

        box(fp(0, 0, 0), (0.135, 0.36, 0.024), "slate", 0.011, rot)
        box(fp(0, 0.002, 0.013), (0.129, 0.34, 0.021), "rubber", 0.01, rot)
        box(fp(0, 0.048, 0.023), (0.103, 0.221, 0.008), "frame", 0.003, rot)
        for k in range(11):
            box(fp(0, -0.054 + 0.019 * k, 0.0286), (0.093, 0.009, 0.004), "edge", 0.001, rot)
        for i in sides:
            box(fp(0.057 * i, -0.127, 0.044), (0.01, 0.091, 0.054), "rubber", 0.004, rot)
            bolt(fp(0.053 * i, 0.149, 0.023), out, 0.005)
        box(fp(0, -0.166, 0.042), (0.118, 0.017, 0.06), "rubber", 0.005, rot)
        for i in range(5):
            disc(fp(0, -0.14 + i * 0.016, 0.0241), out, 0.005, 0.002, "slate", 12)
        # Strap cross-section built in plate space, with finite width.
        cross = [
            (-0.064, 0.019),
            (-0.063, 0.071),
            (-0.043, 0.105),
            (-0.022, 0.112),
            (0.025, 0.112),
            (0.052, 0.098),
            (0.064, 0.066),
            (0.064, 0.019),
        ]
        for (x0, z0), (x1, z1) in zip(cross, cross[1:]):
            p0 = fp(x0, 0.042, z0)
            p1 = fp(x1, 0.042, z1)
            direction = (p1 - p0).normalized()
            normal = direction.cross(up).normalized()
            quat = Matrix((up, normal, direction)).transposed().to_quaternion()
            box((p0 + p1) / 2, (0.036, 0.006, (p1 - p0).length + 0.0015), "rubber", 0.002, quat)
        box(fp(s * 0.065, 0.042, 0.07), (0.016, 0.05, 0.039), "slate", 0.006, rot)
        box(fp(s * 0.073, 0.042, 0.07), (0.007, 0.032, 0.021), "orange", 0.002, rot)
        bolt(fp(s * 0.067, 0, 0), (s, 0, 0), 0.008)
    # Front fork and transit rollers either side of the fan.
    for s in sides:
        x = s * 0.109
        prism(
            [(0.838, 0.081), (0.912, 0.078), (1.014, 0.48), (1.005, 0.554), (0.93, 0.55)],
            0.02,
            "frame",
            0.006,
            x,
        )
        beam((x, 0.907, 0.091), (s * 0.054, 0.687, 0.422), 0.035, 0.046, "frame", 0.008)
        for y, z in ((0.89, 0.124), (0.96, 0.493)):
            bolt((s * 0.119, y, z), (s, 0, 0), 0.01)
        xx = s * 0.229
        prism(
            [(0.91, 0.061), (0.909, 0.106), (0.98, 0.095), (1.013, 0.061), (0.998, 0.035), (0.953, 0.035)],
            0.021,
            "slate",
            0.005,
            xx,
        )
        disc((xx + s * 0.023, 0.987, 0.049), X, 0.045, 0.03, "rubber", 24, 0.005)
        disc((xx + s * 0.04, 0.987, 0.049), X, 0.024, 0.008, "frame", 24)
        bolt((xx + s * 0.0438, 0.987, 0.049), (s, 0, 0), 0.008)
    # Air brake: fan, backing plate, ventilated barrel, fixed intake grille.
    fy, fz = 0.978, 0.532
    c = (0, fy, fz)
    disc((-0.087, fy, fz), X, 0.229, 0.018, "frame", 72, 0.005)
    disc(c, X, 0.02, 0.276, "silver", 26)
    ring(c, X, 0.219, 0.213, 0.163, "rubber", 72)
    for s in sides:
        ring((s * 0.083, fy, fz), X, 0.239, 0.198, 0.022, "frame", 72)
        torus((s * 0.094, fy, fz), X, 0.227, 0.009, "slate", 72, 8)

    def radial(x, r, a):
        return (x, fy + cos(a) * r, fz + sin(a) * r)

    for i in range(68):
        a = 2 * pi * i / 68
        box(radial(0, 0.224, a), (0.15, 0.011, 0.006), "slate", 0.0016, (a, 0, 0))
    with part("air_fan", c):
        disc(c, X, 0.058, 0.106, "frame", 36)
        for i in range(14):
            a = 2 * pi * i / 14
            beam(radial(0.008, 0.051, a), radial(0.008, 0.199, a + 0.21), 0.106, 0.006, "slate", 0.002)
    for i in range(36):
        a = 2 * pi * i / 36
        beam(radial(0.084, 0.053, a), radial(0.084, 0.206, a + 0.06), 0.01, 0.005, "frame", 0.001)
    for r in (0.082, 0.12, 0.158, 0.19):
        ring((0.087, fy, fz), X, r, r - 0.003, 0.009, "frame", 54)
    disc((0.094, fy, fz), X, 0.069, 0.024, "slate", 44, 0.005)
    disc((0.102, fy, fz), X, 0.053, 0.019, "frame", 44, 0.004)
    disc((0.126, fy, fz), X, 0.032, 0.027, "slate", 32, 0.004)
    bolt((0.1393, fy, fz), X, 0.013)
    bolt((-0.138, fy, fz), (-1, 0, 0), 0.013)
    for i in range(10):
        a = pi * 0.54 + 0.164 * i
        beam(
            radial(0.094, 0.207, a),
            radial(0.094, 0.218, a),
            0.003,
            0.004,
            "white" if i % 3 == 0 else "silver",
            0,
        )
    with part("damper", c):
        a = pi * 0.81
        beam(radial(0.115, 0.149, a), radial(0.115, 0.242, a), 0.046, 0.026, "orange", 0.009)
        bolt(radial(0.1378, 0.177, a), X, 0.006, "slate")
    # Pull chain and handle cradle. The cable length is a static reference.
    for s in sides:
        tube(
            [
                (s * 0.061, 0.523, 0.416),
                (s * 0.064, 0.458, 0.493),
                (s * 0.061, 0.415, 0.497),
                (s * 0.061, 0.397, 0.521),
            ],
            0.01,
            "slate",
            0.018,
            12,
        )
    beam((0, 0.429, 0.52), (0, 0.727, 0.541), 0.011, 0.009, "silver", 0.001)
    for i in range(17):
        box((0, 0.457 + 0.015 * i, 0.522 + 0.00104 * i), (0.012, 0.006, 0.01), "slate", 0.0005)
    with part("pull_grip", (0, 0.429, 0.52)):
        box((0, 0.426, 0.521), (0.129, 0.039, 0.039), "frame", 0.015)
        for s in sides:
            cyl((s * 0.044, 0.425, 0.52), (s * 0.238, 0.391, 0.52), 0.016, "frame", 20)
            cyl((s * 0.084, 0.418, 0.52), (s * 0.239, 0.391, 0.52), 0.021, "rubber", 24, 0.004)
            cyl((s * 0.228, 0.393, 0.52), (s * 0.24, 0.391, 0.52), 0.0215, "slate", 20, 0.002)
            bolt((s * 0.027, 0.4067, 0.52), (0, -1, 0), 0.007)
    # The instrument arm reaches backwards from the fan to face the athlete.
    arm_p = (0, 0.844, 0.702)
    for ss in sides:
        beam((ss * 0.089, 0.838, 0.702), (ss * 0.089, 0.898, 0.721), 0.024, 0.039, "slate", 0.006)
    disc(arm_p, X, 0.034, 0.206, "slate", 32, 0.003)
    for s in sides:
        bolt((s * 0.103, 0.844, 0.702), (s, 0, 0), 0.01)
    with part("monitor_arm", arm_p):
        beam((0, 0.845, 0.696), (0, 0.719, 0.855), 0.061, 0.045, "frame", 0.009)
        beam((0, 0.734, 0.842), (0, 0.609, 0.864), 0.064, 0.038, "frame", 0.007)
        disc((0, 0.627, 0.861), X, 0.029, 0.098, "slate", 24, 0.004)
        tube(
            [(-0.028, 0.863, 0.704), (-0.037, 0.773, 0.785), (-0.034, 0.68, 0.832), (-0.029, 0.614, 0.849)],
            0.004,
            "rubber",
            0.031,
            10,
        )
        lcd(0.59, 0.882, 0.153, 0.177, 0.042, 19, "2:09", "500 M")
        box((0, 0.615, 0.976), (0.092, 0.046, 0.035), "frame", 0.007)
        box((0, 0.602, 0.995), (0.105, 0.035, 0.016), "rubber", 0.005)


ASSETS["rower"] = dict(
    name="风阻划船机",
    build=build_rower,
    angle=56,
    elevation=22,
    refs=[("Concept2 · RowErg", "https://www.concept2.com/ergs/rowerg")],
    note="滑座沿 Y 轴滑动，风轮、风门和仪表支臂可绕 X 轴转动。握把独立，牵引链长度为静态参考。",
)
