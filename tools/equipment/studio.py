"""Flat utility bench, portable exercise step, and grip mat. Blender Z up, metres."""

from kit import *

SIDES = (-1, 1)


def bench():
    # Splayed triangular supports on two cross feet.
    for d in SIDES:
        y = 0.456 * d
        box((0, y, 0.049), (0.383, 0.072, 0.060), "frame", 0.006)
        for s in SIDES:
            x = s * 0.16
            box((x, y, 0.020), (0.083, 0.096, 0.040), "rubber", 0.009)
            box((x, y, 0.040), (0.084, 0.086, 0.008), "slate", 0.003)
            disc((x, y, 0.079), Z, 0.012, 0.004, "dark", 16)
            bolt((x, y, 0.081), Z, 0.008)
            beam((s * 0.123, y, 0.074), (s * 0.031, d * 0.396, 0.349), 0.047, 0.066, "frame", 0.005)
            bolt((s * 0.12, y + d * 0.035, 0.091), (0, d, 0), 0.009)
        beam((0, d * 0.426, 0.205), (0, d * 0.264, 0.343), 0.047, 0.04, "frame", 0.005)
        box((0, y, 0.066), (0.201, 0.074, 0.027), "slate", 0.005)
        box((0, d * 0.398, 0.348), (0.269, 0.081, 0.037), "frame", 0.005)
        for s in SIDES:
            bolt((0.104 * s, d * 0.398, 0.33), (0, 0, -1), 0.011)
    box((0, 0, 0.328), (0.081, 1.09, 0.073), "frame", 0.007)
    for d in SIDES:
        box((0, d * 0.542, 0.328), (0.076, 0.015, 0.067), "rubber", 0.004)
        box((0, d * 0.551, 0.329), (0.041, 0.004, 0.009), "orange", 0.002)
        for y in (-0.49, -0.189, 0.189, 0.49):
            bolt((d * 0.041, y, 0.324), (d, 0, 0), 0.009)
        label("MUSCLE  SENSE", (d * 0.041, 0, 0.327), (d, 0, 0), Z, 0.023)
    box((0, 0, 0.373), (0.286, 1.17, 0.023), "dark", 0.009)
    box((0, 0, 0.411), (0.305, 1.194, 0.092), "pad", 0.024)
    box((0, 0, 0.389), (0.306, 1.195, 0.009), "edge", 0.004)
    for s in SIDES:
        box((s * 0.1533, -0.46, 0.412), (0.002, 0.062, 0.025), "orange", 0.001)
        label("MS", (s * 0.15445, -0.46, 0.412), (s, 0, 0), Z, 0.012)


def deck():
    # 10 cm deck plus removable 5 cm risers. Both halves have full contact shoes.
    for s in SIDES:
        x = s * 0.379
        with part("riser_" + ("R" if s > 0 else "L"), (x, 0, 0.025)):
            for t in SIDES:
                box((x, t * 0.139, 0.006), (0.208, 0.093, 0.012), "rubber", 0.005)
            box((x, 0, 0.033), (0.244, 0.378, 0.050), "frame", 0.016)
            box((x, 0, 0.056), (0.235, 0.372, 0.012), "slate", 0.005)
            box((x, 0, 0.078), (0.239, 0.367, 0.044), "dark", 0.012)
            box((x, 0, 0.101), (0.242, 0.371, 0.012), "orange", 0.005)
            for t in SIDES:
                box((x, t * 0.185, 0.076), (0.13, 0.004, 0.021), "rubber", 0.002)
                for k in range(11):
                    box((x + 0.01 * (k - 5), t * 0.188, 0.076), (0.003, 0.003, 0.016), "slate", 0.001)
    box((0, 0, 0.14), (1.02, 0.385, 0.08), "frame", 0.024)
    box((0, 0, 0.170), (1.007, 0.379, 0.021), "slate", 0.009)
    box((0, 0, 0.184), (0.997, 0.368, 0.028), "rubber", 0.012)
    for s in SIDES:
        label("MUSCLE  SENSE", (0, s * 0.1927, 0.137), (0, s, 0), Z, 0.021)
        label("20 CM", (s * 0.415, -0.1927, 0.137), (0, -1, 0), Z, 0.012)
        for t in SIDES:
            box((s * 0.365, t * 0.1925, 0.137), (0.025, 0.002, 0.015), "orange", 0.001)
        for x in [0.165, 0.325]:
            box((x * s, 0, 0.199), (0.006, 0.332, 0.002), "orange" if x == 0.325 else "edge", 0.001)
        for i in range(31):
            x = (0.013 + i * 0.015) * s
            if min(abs(x * s - u) for u in [0.165, 0.325]) > 0.01:
                box((x, 0, 0.199), (0.005, 0.317, 0.002), "pad", 0.0009)
        box((0, 0.164 * s, 0.199), (0.256, 0.004, 0.002), "slate", 0.001)


def rounded_layer(w, l, r, b, h, mat):
    ringpts = []
    for i, (sx, sy) in enumerate([(1, 1), (-1, 1), (-1, -1), (1, -1)]):
        for j in range(9):
            a = pi / 2 * (i + j / 8)
            ringpts.append((sx * (w / 2 - r) + r * cos(a), sy * (l / 2 - r) + r * sin(a)))
    count = len(ringpts)
    vertices = [(x, y, z) for z in (b, b + h) for x, y in ringpts]
    sides = [((j - 1) % count, j, j + count, (j - 1) % count + count) for j in range(count)]
    put(vertices, sides + [tuple(reversed(range(count))), tuple(range(count, 2 * count))], mat)


def mat():
    rounded_layer(0.66, 1.8, 0.046, 0, 0.002, "rubber")
    rounded_layer(0.66, 1.8, 0.046, 0.002, 0.0014, "orange")
    rounded_layer(0.66, 1.8, 0.046, 0.0034, 0.0026, "frame")
    for s in SIDES:
        box((s * 0.308, 0, 0.00612), (0.003, 1.677, 0.0002), "slate", 0.00008)
        box((0, 0.836 * s, 0.00612), (0.613, 0.003, 0.0002), "slate", 0.00008)
        for d in SIDES:
            box((0.273 * d, 0.837 * s, 0.00631), (0.07, 0.006, 0.0003), "orange", 0.00012)
            box((0.308 * d, 0.801 * s, 0.00631), (0.006, 0.07, 0.0003), "orange", 0.00012)
        for j in range(13):
            box(
                (s * 0.286, 0.11 * (j - 6), 0.0062),
                (0.021 if j % 3 == 0 else 0.011, 0.002, 0.00025),
                "edge",
            )
        for j in range(4):
            box((0, s * (0.069 + 0.158 * j), 0.00623), (0.003, 0.085, 0.0003), "slate")
        for d in SIDES:
            box(
                (d * 0.024, 0.024 * s, 0.0062),
                (0.003, 0.069, 0.0002),
                "orange",
                0.00008,
                (0, 0, d * s * pi / 4),
            )
        for j in range(9):
            box((0, s * (0.69 + 0.006 * j), 0.00623), (0.423, 0.002, 0.0003), "edge", 0.00014)
    label("MUSCLE  SENSE", (0, -0.782, 0.0065), Z, Y, 0.022, "white")


ASSETS = {
    "flat-bench": dict(
        name="平卧推凳",
        build=bench,
        angle=54,
        elevation=24,
        refs=[
            (
                "Rogue · Flat Utility Bench 2.0",
                "https://www.roguefitness.com/rogue-flat-utility-bench-2-0",
            )
        ],
        note="水平卧推凳，垫面离地 457 mm。支撑架和底脚经过适配。",
    ),
    "step-platform": dict(
        name="可调健身踏板",
        build=deck,
        angle=33,
        elevation=27,
        refs=[("Reebok · Step", "https://www.reebokfitness.info/platforms-catalogue/reebok-step")],
        note="踏面高度 200 mm，左右支脚分别成组。调节高度时需要手动对齐踏面。",
    ),
    "training-mat": dict(
        name="防滑训练垫",
        build=mat,
        angle=50,
        elevation=41,
        refs=[("Manduka · PRO 6 mm", "https://www.manduka.com/products/manduka-pro-yoga-mat")],
        note="展开长 1.8 m、宽 0.66 m、厚 6 mm，长轴沿 Y。",
    ),
}
