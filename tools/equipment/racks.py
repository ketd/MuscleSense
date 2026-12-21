"""Metric bench, four-post cage and guided lifting station."""

from kit import *
from freeweights import sleeve, plate, SIGNS


def bench():
    # Central spine, narrow front foot, rear stabiliser and transport wheels
    box((0, 0, 0.164), (0.082, 1.285, 0.082), "frame", 0.006)
    for y, w in [(-0.548, 0.235), (0.58, 0.606)]:
        box((0, y, 0.059), (w, 0.086, 0.076), "frame", 0.008)
        box((0, y, 0.119), (0.085, 0.088, 0.086), "frame", 0.005)
        for s in SIGNS:
            x = (w / 2 - 0.041) * s
            box((x, y, 0.017), (0.097, 0.107, 0.034), "rubber", 0.009)
            box((x, y, 0.034), (0.098, 0.098, 0.007), "slate", 0.002)
            bolt((x, y, 0.097), Z, 0.009)
            bolt((s * 0.044, y, 0.121), (s, 0, 0))
    for s in SIGNS:
        x = 0.193 * s
        for d in SIGNS:
            prism(
                [(0.558, 0.031), (0.672, 0.041), (0.685, 0.093), (0.606, 0.136), (0.556, 0.112)],
                0.011,
                "frame",
                0.004,
                x + d * 0.026,
            )
        disc((x, 0.661, 0.065), X, 0.059, 0.039, "rubber", 36, 0.006)
        for d in SIGNS:
            disc((x + d * 0.020, 0.661, 0.065), X, 0.038, 0.006, "slate", 24)
        bolt((x + s * 0.032, 0.661, 0.065), (s, 0, 0), 0.011)
        # Two ladders with recessed triangular gaps.
        x = 0.048 * s
        box((x, 0.253, 0.204), (0.013, 0.784, 0.062), "slate", 0.004)
        for i in range(10):
            y = 0.546 - 0.074 * i
            prism(
                [
                    (y - 0.021, 0.224),
                    (y + 0.025, 0.224),
                    (y + 0.023, 0.264),
                    (y + 0.008, 0.264),
                    (y - 0.004, 0.242),
                ],
                0.013,
                "slate",
                0.003,
                x,
            )
            label([0, 15, 30, 40, 45, 55, 60, 70, 75, 85][i], (x + s * 0.0067, y, 0.207), (s, 0, 0), Z, 0.012)
        for y in [-0.113, 0.59]:
            bolt((0.055 * s, y, 0.191), (s, 0, 0), 0.008)
        prism(
            [
                (-0.345, 0.171),
                (-0.161, 0.171),
                (-0.17, 0.335),
                (-0.22, 0.361),
                (-0.29, 0.361),
                (-0.33, 0.323),
            ],
            0.012,
            "frame",
            0.004,
            s * 0.062,
        )
        for y in [-0.231, -0.275]:
            disc((0, y, 0.333), X, 0.014, 0.141, "silver", 24)
            bolt((0.070 * s, y, 0.333), (s, 0, 0), 0.012)
        prism(
            [(-0.61, 0.195), (-0.379, 0.194), (-0.443, 0.287), (-0.525, 0.304)],
            0.012,
            "frame",
            0.003,
            s * 0.052,
        )
        for j in range(3):
            disc((s * 0.058, -0.54 + j * 0.046, 0.229 + j * 0.013), X, 0.01, 0.001, "dark", 14)
        bolt((0.058 * s, -0.44, 0.206), (s, 0, 0), 0.009)
    tube(
        [(-0.07, -0.565, 0.133), (-0.07, -0.696, 0.167), (0.07, -0.696, 0.167), (0.07, -0.565, 0.133)],
        0.014,
        "silver",
        0.034,
        18,
    )
    box((0, -0.575, 0.135), (0.172, 0.054, 0.041), "frame")
    disc((0, -0.696, 0.167), X, 0.018, 0.086, "rubber", 24, 0.003)
    for s in SIGNS:
        disc((0.045 * s, -0.696, 0.167), X, 0.017, 0.005, "orange")
    # Separate hinge centres let the pads return to the flat position.
    for is_back, y0, sign, a, L in [
        (True, -0.231, 1, radians(40), 0.906),
        (False, -0.275, -1, radians(-15), 0.294),
    ]:

        def at(t, h=0, x=0):
            return (x, y0 + t * cos(a) - h * sin(a), 0.333 + t * sin(a) + h * cos(a))

        with part("backrest" if is_back else "seat", at(0)):
            t = sign * (0.036 + L / 2)
            for h, dw, dl, thick, mat, bv in [
                (0.035, 0.242, 0.043, 0.021, "dark", 0.009),
                (0.052, 0.275, 0.006, 0.022, "edge", 0.009),
                (0.077, 0.28, 0, 0.068, "pad", 0.022),
                (0.057, 0.281, 0.0001, 0.006, "edge", 0.003),
            ]:
                box(at(t, h), (dw, L - dl, thick), mat, bv, (a, 0, 0))
            for s in SIGNS:
                x = s * 0.041
                beam(at(-sign * 0.011, 0, x), at(sign * (L - 0.026), 0, x), 0.029, 0.056, "frame", 0.005)
                for b in [0.08, L - 0.08]:
                    bolt(at(b * sign, 0.001, 0.056 * s), (s, 0, 0), 0.008)
            if is_back:
                disc(at(0.468, -0.014), X, 0.015, 0.212, "chrome", 24, 0.001)
                for s in SIGNS:
                    bolt(at(0.468, -0.014, 0.106 * s), (s, 0, 0), 0.011)
            else:
                for s in SIGNS:
                    beam(at(-0.216, -0.013, 0.036 * s), (s * 0.036, -0.494, 0.243), 0.024, 0.028, "slate")
                disc((0, -0.494, 0.243), X, 0.011, 0.169, "chrome", 20)
                disc((0.103, -0.494, 0.243), X, 0.022, 0.038, "orange", 20, 0.003)
        if is_back:
            with part("support", at(0.468, -0.014)):
                y = 0.546 - 0.074 * 3 - 0.025
                for s in SIGNS:
                    x = 0.083 * s
                    beam(at(0.468, -0.014, x), (x, y, 0.252), 0.032, 0.044, "frame", 0.005)
                    disc((x, y, 0.252), X, 0.025, 0.033, "frame", 24, 0.002)
                    disc((0.117 * s, y, 0.252), X, 0.019, 0.036, "orange", 24, 0.003)
                    bolt((0.136 * s, y, 0.252), (s, 0, 0), 0.009)
                disc((0, y, 0.252), X, 0.016, 0.255, "silver", 28)


ASSETS = {
    "adjustable-bench": dict(
        name="可调式训练凳",
        build=bench,
        angle=58,
        elevation=22,
        refs=[("Rogue · Adjustable Bench 3.0", "https://www.roguefitness.com/rogue-adjustable-bench-3-0")],
        note="初始靠背 40°、坐垫 15°，两处转轴均沿 X。支撑杆是独立组件，改变角度时需同步调整。",
    )
}


def upright(x, y):
    # Hollow square section, four series of pierced faces at two-inch spacing.
    h = 0.0381
    step = 0.0508
    r = 0.0127
    start = 0.164
    count = 38
    low = start - step / 2
    high = low + count * step
    for a, b in [(0.011, low), (high, 2.287)]:
        box((x, y, 0.5 * (a + b)), (h * 2, h * 2, b - a), "frame", 0.003)
    box((x, y, 2.29), (0.078, 0.078, 0.009), "rubber", 0.002)
    for s in SIGNS:
        for t in SIGNS:
            box(
                (x + s * (h - 0.0033), y + t * (h - 0.0033), 0.5 * (low + high)),
                (0.0066, 0.0066, high - low),
                "frame",
                0.0016,
            )
    for normal in [X, Y, (-1, 0, 0), (0, -1, 0)]:
        n = Vector(normal)
        u = Vector(Z).cross(n)
        for i in range(count):
            center = Vector((x, y, start + step * i)) + n * h
            rim = []
            edge = []
            for k in range(16):
                a = pi * k / 8
                c = cos(a)
                s = sin(a)
                rim.append(center + (u * c + Vector(Z) * s) * r)
                edge.append(
                    center + (u * ((h - 0.003) * c) + Vector(Z) * (0.5 * step * s)) / max(abs(c), abs(s))
                )
            sides = [(j - 1 if j else 15, j, j + 16, (j - 1) % 16 + 16) for j in range(16)]
            put(edge + rim, sides, "frame")
            put(rim + [v - n * 0.005 for v in rim], sides, "dark")
            if i % 5 == 4 and n.y < 0:
                label(i + 1, center + u * 0.023 + n * 0.00025, n, Z, 0.009, "silver")
    box((x, y, 0.008), (0.126, 0.126, 0.016), "slate", 0.004)
    for a in SIGNS:
        for b in SIGNS:
            disc((x + 0.048 * a, y + 0.048 * b, 0.016), Z, 0.0065, 0.001, "dark", 12)


def rack():
    d = 0.584
    for s in SIGNS:
        x = s * d
        axis = (s, 0, 0)
        for t in SIGNS:
            y = t * d
            upright(x, y)
            for z in [0.093, 2.204]:
                box((x, y - t * 0.044, z), (0.078, 0.012, 0.154), "slate", 0.003)
                for dz in [-0.049, 0.049]:
                    bolt((x, y + 0.038 * t, z + dz), (0, t, 0), 0.017)
            for z in [2.14, 2.24]:
                bolt((x + s * 0.0382, y, z), axis, 0.015)
        for z in [0.093, 2.204]:
            box((x, 0, z), (0.076, 1.071, 0.076), "frame", 0.005)
            for i in range(-9, 10):
                disc((x + s * 0.0382, i * 0.0508, z), axis, 0.011, 0.0006, "dark", 12)
        # Straddle brackets on both ends of a removable flip-down safety.
        with part("safety_" + ("R" if s == 1 else "L"), (x, 0, 0.777)):
            box((x, 0, 0.777), (0.076, 1.081, 0.073), "slate", 0.004)
            box((x, 0, 0.816), (0.071, 1.053, 0.013), "rubber", 0.005)
            for t in SIGNS:
                for j in SIGNS:
                    prism(
                        [
                            (t * 0.461, 0.738),
                            (t * 0.618, 0.738),
                            (t * 0.618, 0.861),
                            (t * 0.553, 0.861),
                            (t * 0.476, 0.797),
                        ],
                        0.01,
                        "frame",
                        0.003,
                        x + j * 0.043,
                    )
                disc((x, d * t, 0.7736), X, 0.012, 0.125, "silver", 16)
                disc((x + s * 0.071, d * t, 0.7736), X, 0.019, 0.036, "orange", 24, 0.002)
                bolt((x + s * 0.089, d * t, 0.7736), axis, 0.008)
        with part("j_cup_" + ("R" if s == 1 else "L"), (x, -d, 1.3324)):
            box((x, -0.537, 1.296), (0.086, 0.019, 0.197), "frame", 0.004)
            box((x, -0.523, 1.313), (0.076, 0.012, 0.152), "rubber", 0.003)
            box((x, -0.48, 1.236), (0.079, 0.113, 0.023), "frame", 0.004)
            box((x, -0.48, 1.251), (0.074, 0.101, 0.012), "rubber", 0.004)
            box((x, -0.429, 1.256), (0.078, 0.017, 0.048), "orange", 0.004, (0.18, 0, 0))
            box((x + 0.043 * s, -d, 1.264), (0.012, 0.101, 0.064), "frame", 0.003)
            disc((x, -d, 1.3324), Y, 0.012, 0.118, "silver", 16)
            bolt((x, -0.643, 1.3324), (0, -1, 0), 0.016)
            for j in SIGNS:
                bolt((x + j * 0.025, -0.47, 1.224), (0, 0, -1), 0.007)
        # Upper grips and corner joints
        for t in SIGNS:
            box((x - s * 0.044, d * t, 2.188), (0.012, 0.078, 0.162), "slate", 0.003)
        for k in [0.156, 0.435]:
            cyl((s * k, -d, 2.19), (s * k, -0.355, 2.19), 0.016, "frame", 20)
            disc((s * k, -0.467, 2.19), Y, 0.0173, 0.156, "rubber", 20, 0.002)
            disc((s * k, -0.543, 2.19), Y, 0.0176, 0.006, "orange", 20)
        beam((x, -0.546, 2.19), (s * 0.477, -0.355, 2.19), 0.036, 0.042, "frame")
    for y in [-d, -0.355]:
        end = 0.543 if y == -d else 0.483
        cyl((-end, y, 2.19), (end, y, 2.19), 0.018, "frame", 24)
        for s in SIGNS:
            disc((s * 0.292, y, 2.19), X, 0.019, 0.18, "rubber", 20, 0.002)
    box((0, d, 2.19), (1.069, 0.08, 0.132), "frame", 0.006)
    label("MUSCLE  SENSE", (0, d - 0.0402, 2.195), (0, -1, 0), Z, 0.047)
    for s in SIGNS:
        box((s * 0.404, d - 0.0404, 2.19), (0.094, 0.001, 0.008), "orange", 0.0002)


ASSETS["power-rack"] = dict(
    name="四柱深蹲架",
    build=rack,
    angle=34,
    elevation=15,
    refs=[
        (
            "Rogue · RM-4 Monster Rack 2.0",
            "https://www.roguefitness.com/rogue-rm-4-bolt-together-monster-rack-2-0",
        )
    ],
    note="四柱带通孔，孔距 50.8 mm。J 钩和安全横梁可分别沿 Z 轴调节，顶端有多握位引体杆。",
)


def smith():
    # The carriage travels rearward as it rises, along two seven-degree shafts.
    a = radians(7)
    guide = (0, sin(a), cos(a))
    rot = (-a, 0, 0)

    def path(z):
        return -0.36 + z * tan(a)

    h = 1.265
    bar_y = path(h) - 0.08
    for s in SIGNS:
        name = "R" if s > 0 else "L"
        x = s * 0.652
        axis = (s, 0, 0)
        box((x, 0, 0.082), (0.118, 1.223, 0.10), "frame", 0.014)
        for t in SIGNS:
            box((x, 0.537 * t, 0.023), (0.15, 0.176, 0.046), "rubber", 0.012)
            box((x, 0.611 * t, 0.079), (0.104, 0.01, 0.083), "slate", 0.005)
            for u in SIGNS:
                bolt((x + 0.034 * u, t * 0.559, 0.132), Z, 0.009)
        # Rear plate tree doubles as a rake brace.
        beam((x, 0.54, 0.104), (x, 0.272, 2.272), 0.104, 0.112, "frame", 0.013)
        beam((x, 0.505, 0.134), (x, path(0.594) + 0.154, 0.594), 0.07, 0.078, "frame", 0.007)
        box((x, 0.539, 0.141), (0.139, 0.168, 0.034), "slate")
        for j in range(4):
            z = 0.393 + 0.507 * j
            y = 0.54 - (z - 0.104) * 0.268 / 2.168
            disc((s * 0.72, y, z), X, 0.044, 0.055, "rubber", 24, 0.004)
            cyl((s * 0.722, y, z), (s * 0.975, y, z), 0.024, "chrome", 28, 0.001)
            disc((s * 0.971, y, z), X, 0.025, 0.017, "dark", 24, 0.002)
            disc((s * 0.981, y, z), X, 0.015, 0.005, "slate", 20)
            if j in [0, 1]:
                plate(
                    (s * 0.78, y, z),
                    X,
                    "20" if j == 0 else "10",
                    rad=(0.225 if j == 0 else 0.178),
                    detail=False,
                )
        # Structural spine and individual catch points
        beam((x, path(0.119) + 0.154, 0.119), (x, path(2.27) + 0.154, 2.27), 0.094, 0.097, "frame", 0.009)
        beam(
            (x + 0.048 * s, path(0.202) + 0.154, 0.202),
            (x + 0.048 * s, path(2.183) + 0.154, 2.183),
            0.005,
            0.057,
            "slate",
            0.002,
        )
        for i in range(14):
            z = 0.255 + 0.14 * i
            y = path(z) + 0.154
            disc((x - 0.069 * s, y, z), X, 0.013, 0.090, "chrome", 18)
            disc((x - 0.11 * s, y, z), X, 0.019, 0.009, "slate", 18, 0.001)
            disc((x + 0.052 * s, y, z), X, 0.011, 0.006, "dark", 14)
            if i % 2 == 0:
                label(i + 1, (x, y - 0.049, z), (0, -cos(a), sin(a)), guide, 0.018, "white")
        prism(
            [(-0.478, 0.12), (-0.114, 0.12), (-0.109, 0.286), (-0.269, 0.199), (-0.46, 0.176)],
            0.13,
            "frame",
            0.007,
            x,
        )
        for y in [-0.401, -0.192]:
            bolt((x + s * 0.066, y, 0.15), axis, 0.012)
        cyl((x, path(0.165), 0.165), (x, path(2.236), 2.236), 0.022, "chrome", 28)
        for z in [0.209, 2.202]:
            disc((x, path(z), z), guide, 0.039, 0.082, "slate", 24, 0.003)
            disc((x, path(z), z), guide, 0.04, 0.012, "orange", 24, 0.002)
        with part("stop_" + name, (x, path(0.566), 0.566)):
            box((x, path(0.566), 0.566), (0.093, 0.095, 0.112), "slate", 0.01, rot)
            box((x, path(0.566) + 0.052, 0.56), (0.064, 0.111, 0.067), "frame", 0.008, rot)
            disc((x, path(0.63), 0.63), guide, 0.047, 0.031, "rubber", 24, 0.003)
            disc((x + 0.065 * s, path(0.566), 0.566), axis, 0.021, 0.059, "orange", 20, 0.003)
            bolt((x + 0.095 * s, path(0.566), 0.566), axis, 0.01)
        # Top bearing cover and counterbalance line
        prism(
            [
                (-0.21, 2.253),
                (-0.17, 2.21),
                (0.34, 2.21),
                (0.364, 2.289),
                (0.34, 2.36),
                (-0.17, 2.36),
                (-0.21, 2.326),
            ],
            0.144,
            "frame",
            0.012,
            x,
        )
        for y in [-0.108, 0.25]:
            disc((x + s * 0.073, y, 2.286), axis, 0.044, 0.011, "slate", 24, 0.003)
            bolt((x + s * 0.079, y, 2.286), axis, 0.016)
        box((x + s * 0.072, 0.067, 2.285), (0.005, 0.16, 0.015), "orange", 0.002)
        cyl((x - 0.039 * s, path(1.38), 1.38), (x - 0.039 * s, path(2.227), 2.227), 0.0038, "cable", 12)
    box((0, 0.535, 0.085), (1.32, 0.098, 0.082), "frame", 0.009)
    box((0, 0.251, 2.269), (1.312, 0.085, 0.113), "frame", 0.01)
    box((0, -0.145, 2.287), (1.271, 0.105, 0.139), "frame", 0.012)
    box((0, -0.199, 2.287), (0.791, 0.013, 0.097), "dark", 0.006)
    label("MUSCLE  SENSE", (0, -0.206, 2.287), (0, -1, 0), Z, 0.048, "white")
    for s in SIGNS:
        box((s * 0.472, -0.198, 2.288), (0.092, 0.003, 0.012), "orange", 0.001)
    with part("carriage", (0, bar_y, h)):
        disc((0, bar_y, h), X, 0.016, 1.512, "chrome", 28)
        for s in SIGNS:
            x = s * 0.652
            y = path(h)
            axis = (s, 0, 0)
            disc((x, y, h), guide, 0.047, 0.281, "slate", 28, 0.005)
            for k in SIGNS:
                z = h + 0.126 * k
                disc((x, path(z), z), guide, 0.049, 0.031, "dark", 24, 0.002)
                disc((x, path(z), z), guide, 0.05, 0.007, "silver", 24)
            box((x, y - 0.037, h), (0.102, 0.161, 0.131), "frame", 0.012, rot)
            disc((x, bar_y, h), X, 0.041, 0.129, "slate", 24, 0.003)
            disc((x - 0.07 * s, bar_y, h), X, 0.032, 0.021, "orange", 24, 0.003)
            disc((s * 0.335, bar_y, h), X, 0.0166, 0.427, "silver", 28)
            disc((s * 0.403, bar_y, h), X, 0.017, 0.007, "slate", 20)
            # Profiled hook wraps the nearest safety peg.
            prism(
                [
                    (bar_y - 0.029, h - 0.025),
                    (bar_y + 0.05, h - 0.034),
                    (y + 0.143, h - 0.006),
                    (y + 0.17, h - 0.008),
                    (y + 0.17, h - 0.053),
                    (y + 0.193, h - 0.052),
                    (y + 0.191, h + 0.024),
                    (y + 0.124, h + 0.03),
                    (bar_y, h + 0.032),
                ],
                0.016,
                "slate",
                0.004,
                s * 0.569,
            )
            bolt((s * 0.561, bar_y, h), (-s, 0, 0), 0.013)
            sleeve(0.712, h, 1.103, s, bar_y)


ASSETS["smith-machine"] = dict(
    name="史密斯机",
    build=smith,
    angle=32,
    elevation=16,
    refs=[
        (
            "Life Fitness · Smith Machine",
            "https://www.lifefitness.com/en-us/catalog/strength-training/benches/life-fitness-smith-machine",
        )
    ],
    note="杠杆与滑套在同一组件，向上沿 (0, sin 7°, cos 7°) 移动，两侧限位分开。挂钩和配重线为静态示意。",
)
