"""Cardio machines and functional tools, Blender Z up. All lengths in metres."""

from contextlib import nullcontext
from kit import *
from cardio import lcd, _feet

S = (-1, 1)


def wheel(y, z, r, thick):
    disc((0, y, z), X, r, thick, "frame", 48, 0.026)
    for s in S:
        x = s * thick / 2
        disc((x, y, z), X, r * 0.84, 0.017, "slate", 48, 0.006)
        disc((x * 1.05, y, z), X, r * 0.80, 0.018, "dark", 48, 0.005)
        ring((x * 1.10, y, z), X, r * 0.72, r * 0.69, 0.006, "orange", 48)
        disc((x * 1.10, y, z), X, r * 0.31, 0.026, "edge", 36, 0.007)
        disc((x * 1.16, y, z), X, r * 0.20, 0.034, "frame", 28, 0.004)
        for j in range(5):
            a = j * 2 * pi / 5
            bolt((x * 1.16, y + cos(a) * r * 0.25, z + sin(a) * r * 0.25), (s, 0, 0), 0.009)


def stepmill():
    for y in [-0.57, 0.57]:
        _feet(y, 0.83)
    for s in S:
        x = 0.344 * s
        box((x, 0, 0.101), (0.096, 1.39, 0.088), "frame", 0.014)
        prism(
            [
                (-0.691, 0.087),
                (-0.69, 0.235),
                (0.406, 1.082),
                (0.669, 1.071),
                (0.722, 0.892),
                (0.722, 0.109),
            ],
            0.136,
            "frame",
            0.025,
            x,
        )
        beam((x, -0.655, 0.253), (x, 0.408, 1.077), 0.127, 0.038, "slate", 0.009)
        beam((x + s * 0.066, -0.557, 0.242), (x + s * 0.066, 0.436, 1.011), 0.007, 0.019, "orange", 0.002)
        prism(
            [(-0.512, 0.182), (0.45, 0.909), (0.631, 0.859), (0.64, 0.21)],
            0.014,
            "pad",
            0.005,
            x + 0.067 * s,
        )
        for j in range(9):
            box(
                (x + 0.075 * s, 0.228 + 0.038 * j, 0.384),
                (0.004, 0.018, 0.164),
                "dark",
                0.002,
                (0.26, 0, 0),
            )
        for y, z in ((-0.272, 0.24), (0.514, 0.727), (0.598, 0.234)):
            bolt((s * 0.421, y, z), (s, 0, 0), 0.011)
        tube(
            [(x, -0.42, 0.39), (x, -0.42, 1.02), (x, 0.32, 1.598), (x, 0.59, 1.598), (x, 0.6, 0.989)],
            0.035,
            "frame",
            0.11,
            22,
        )
        tube(
            [(x, -0.415, 0.923), (x, -0.415, 1.019), (x, 0.321, 1.598), (x, 0.53, 1.598)],
            0.039,
            "rubber",
            0.113,
            22,
        )
        for y, z in [(-0.42, 0.507), (0.60, 1.15)]:
            disc((x, y, z), Z, 0.044, 0.04, "silver", 22, 0.004)
        tube(
            [(x, 0.517, 1.46), (0.22 * s, 0.317, 1.442), (0.128 * s, 0.338, 1.43), (0, 0.578, 1.42)],
            0.023,
            "rubber",
            0.07,
            20,
        )
        disc((x, 0.463, 1.599), Y, 0.042, 0.053, "orange", 22, 0.005)
    for j in range(4):
        y = -0.542 + j * 0.252
        z = 0.237 + 0.195 * j
        with part("step_" + str(j), (0, y, z)):
            box((0, y, z), (0.546, 0.25, 0.055), "slate", 0.009)
            box((0, y, z + 0.03), (0.534, 0.24, 0.016), "rubber", 0.005)
            box((0, y + 0.114, z + 0.105), (0.548, 0.021, 0.19), "edge", 0.005)
            for k in range(9):
                box((0, y - 0.095 + 0.022 * k, z + 0.04), (0.499, 0.009, 0.006), "pad", 0.001)
            for k in range(-10, 11):
                box((k * 0.024, y + 0.101, z + 0.121), (0.011, 0.005, 0.108), "frame", 0.002)
            box((0, y - 0.125, z + 0.024), (0.528, 0.004, 0.014), "orange", 0.001)
    box((0, 0.51, 0.54), (0.567, 0.341, 1.00), "frame", 0.032)
    box((0, 0.576, 1.403), (0.154, 0.151, 0.851), "frame", 0.036)
    box((0, 0.458, 1.49), (0.412, 0.198, 0.13), "slate", 0.034, (-0.22, 0, 0))
    disc((0, 0.363, 1.50), (0, -1, 0.28), 0.048, 0.04, "orange", 24, 0.007)
    lcd(0.484, 1.861, 0.508, 0.343, 0.118, 15, "09:17", "FLOORS", True)
    box((0, 0.592, 1.813), (0.218, 0.144, 0.125), "frame", 0.024)


def elliptical():
    for y in [-0.879, 0.81]:
        _feet(y, 0.671)
    box((0, 0.018, 0.106), (0.106, 1.95, 0.103), "frame", 0.02)
    wheel(0.733, 0.368, 0.312, 0.307)
    beam((0, 0.672, 0.13), (0, 0.647, 1.463), 0.103, 0.116, "frame", 0.023)
    beam((0, 0.119, 0.15), (0, 0.699, 0.522), 0.153, 0.12, "frame", 0.018)
    beam((0, 0.657, 1.356), (0, 0.573, 1.551), 0.128, 0.114, "slate", 0.018)
    lcd(0.557, 1.552, 0.404, 0.284, 0.102, 33, "21:06", "MIN / SEC", True)
    disc((0, 0.647, 1.077), X, 0.061, 0.56, "slate", 24, 0.008)
    for s in S:
        x = 0.211 * s
        a = 0.714 + 0.205 * s
        z = 0.368
        box((x, -0.392, 0.106), (0.092, 1.164, 0.074), "frame", 0.011)
        box((x, -0.398, 0.146), (0.057, 1.117, 0.011), "silver", 0.004)
        beam((x, 0.095, 0.1), (0, 0.26, 0.115), 0.069, 0.076, "frame")
        rear = a - 1.39
        disc((x, rear, 0.199), X, 0.05, 0.071, "rubber", 28, 0.003)
        disc((x, rear, 0.199), X, 0.032, 0.074, "slate", 24)
        with part("foot_" + str(s + 1), (x, a, z)):
            beam((x, a, z), (x, rear, 0.199), 0.063, 0.066, "slate", 0.012)
            beam((x, 0.733, z), (x, a, z), 0.054, 0.064, "frame", 0.008)
            for y, h in [(0.733, z), (a, z), (rear, 0.199)]:
                disc((x, y, h), X, 0.045, 0.106, "frame", 28, 0.007)
                bolt((x + 0.053 * s, y, h), (s, 0, 0), 0.015)
            y = a - 0.892
            h = 0.318
            box((x, y, h - 0.035), (0.087, 0.241, 0.088), "frame", 0.015)
            box((x, y, h), (0.175, 0.396, 0.05), "slate", 0.021)
            box((x, y, h + 0.025), (0.163, 0.37, 0.022), "rubber", 0.01)
            for i in range(13):
                box((x, y - 0.155 + i * 0.025, h + 0.038), (0.144, 0.009, 0.004), "edge", 0.001)
            box((x, y + 0.18, h + 0.043), (0.158, 0.026, 0.057), "frame", 0.011)
            box((x, y - 0.197, h), (0.112, 0.004, 0.017), "orange", 0.001)
        hx = 0.278 * s
        join = a - 0.527
        with part("lever_" + str(s + 1), (hx, 0.647, 1.077)):
            tube(
                [
                    (hx, join, 0.307),
                    (hx, 0.647, 1.077),
                    (hx, 0.478 - s * 0.152, 1.444),
                    (hx, 0.404 - s * 0.159, 1.59),
                ],
                0.025,
                "slate",
                0.062,
                20,
            )
            cyl(
                (hx, 0.478 - s * 0.152, 1.444), (hx, 0.375 - s * 0.159, 1.663), 0.034, "rubber", 24, 0.006
            )
            disc((hx, 0.647, 1.077), X, 0.055, 0.091, "frame", 28, 0.009)
            disc((hx + s * 0.046, 0.647, 1.077), X, 0.036, 0.007, "orange", 28)
            bolt((hx + s * 0.051, 0.647, 1.077), (s, 0, 0), 0.018)
            disc((x + s * 0.034, join, 0.307), X, 0.034, 0.127, "frame", 24, 0.004)
            bolt((x + 0.098 * s, join, 0.307), (s, 0, 0), 0.011)
        tube(
            [
                (0, 0.65, 1.218),
                (0.142 * s, 0.571, 1.212),
                (0.144 * s, 0.372, 1.254),
                (0.113 * s, 0.348, 1.379),
            ],
            0.022,
            "rubber",
            0.063,
            18,
        )
        disc((0.144 * s, 0.457, 1.236), (0, 1, -0.19), 0.023, 0.078, "silver", 18)


def recumbent():
    for y in [-0.64, 0.642]:
        _feet(y, 0.648)
    box((0, 0, 0.101), (0.138, 1.441, 0.114), "frame", 0.025)
    wheel(0.452, 0.316, 0.249, 0.276)
    beam((0, 0.652, 0.146), (0, 0.581, 1.124), 0.094, 0.102, "frame", 0.017)
    box((0, 0.594, 1.115), (0.146, 0.151, 0.143), "slate", 0.024)
    lcd(0.537, 1.129, 0.438, 0.294, 0.095, 24, "072", "RPM", True)
    # Seat position rail, bearing carriage and ribbed ventilated back.
    beam((0, -0.679, 0.259), (0, 0.088, 0.174), 0.151, 0.103, "frame", 0.015)
    box((0, -0.635, 0.176), (0.134, 0.108, 0.14), "frame", 0.012)
    for s in S:
        beam((0.067 * s, -0.64, 0.304), (0.067 * s, 0.063, 0.226), 0.026, 0.023, "chrome", 0.006)
        tube(
            [(0, 0.585, 0.997), (0.252 * s, 0.525, 0.964), (0.251 * s, 0.366, 0.893)],
            0.026,
            "rubber",
            0.055,
            20,
        )
        x = 0.194 * s
        with part("pedal_" + str(s + 1), (x, 0.452, 0.316)):
            y = 0.452 - 0.123 * s
            z = 0.316 + 0.09 * s
            beam((x, 0.452, 0.316), (x, y, z), 0.029, 0.036, "silver", 0.006)
            disc((x, 0.452, 0.316), X, 0.031, 0.068, "frame", 24, 0.003)
            bolt((x + 0.034 * s, 0.452, 0.316), (s, 0, 0), 0.013)
            disc((x + 0.045 * s, y, z), X, 0.014, 0.114, "chrome", 18)
            q = x + 0.073 * s
            box((q, y, z), (0.109, 0.162, 0.033), "rubber", 0.013, (0.61, 0, 0))
            tube(
                [
                    (q - 0.047, y, z),
                    (q - 0.047, y - 0.051, z + 0.073),
                    (q + 0.047, y - 0.051, z + 0.073),
                    (q + 0.047, y, z),
                ],
                0.012,
                "pad",
                0.024,
                14,
            )
            box((q, y - 0.049, z + 0.069), (0.092, 0.052, 0.016), "edge", 0.005, (0.61, 0, 0))
    with part("seat", (0, -0.344, 0.23)):
        box((0, -0.344, 0.302), (0.204, 0.321, 0.119), "slate", 0.022)
        box((0, -0.325, 0.389), (0.396, 0.36, 0.069), "dark", 0.031)
        box((0, -0.325, 0.427), (0.405, 0.371, 0.087), "pad", 0.037)
        beam((0, -0.446, 0.341), (0, -0.633, 0.938), 0.105, 0.062, "frame", 0.011)
        box((0, -0.58, 0.725), (0.376, 0.082, 0.486), "frame", 0.035, (0.27, 0, 0))
        box((0, -0.543, 0.732), (0.353, 0.065, 0.458), "pad", 0.031, (0.27, 0, 0))
        for j in range(-7, 8):
            box(
                (0, -0.509 - 0.007 * j, 0.742 + 0.025 * j),
                (0.275, 0.008, 0.01),
                "edge",
                0.003,
                (0.27, 0, 0),
            )
        for s in S:
            tube(
                [
                    (0, -0.409, 0.34),
                    (0.272 * s, -0.43, 0.34),
                    (0.274 * s, -0.37, 0.469),
                    (0.274 * s, -0.128, 0.502),
                ],
                0.026,
                "rubber",
                0.064,
                20,
            )
            disc((0.274 * s, -0.229, 0.488), (0, 1, 0.138), 0.027, 0.104, "silver", 24, 0.004)
        cyl((0.115, -0.231, 0.292), (0.258, -0.173, 0.368), 0.018, "orange", 18, 0.004)


LF = "https://www.lifefitness.com/en-us/catalog/cardio/"
ROGUE = "https://www.roguefitness.com/"


def spec(name, build, angle, elev, maker, url, note):
    return dict(name=name, build=build, angle=angle, elevation=elev, refs=[(maker, url)], note=note)


ASSETS = {
    "elliptical": spec(
        "椭圆机",
        elliptical,
        53,
        17,
        "Life Fitness · Integrity+ Elliptical",
        LF + "ellipticals/integrity-cardio-elliptical-cross-trainer",
        "踏板与左右摆臂分别成组，飞轮位于机身前方。",
    ),
    "stairmill": spec(
        "楼梯机",
        stepmill,
        33,
        16,
        "StairMaster · 8Gx",
        "https://www.corehandf.com/products/stairmaster-8gx-1",
        "四级踏板单独分组，内部链条未建模。",
    ),
    "recumbent-bike": spec(
        "卧式健身车",
        recumbent,
        59,
        18,
        "Life Fitness · Integrity+ Lifecycle Recumbent",
        LF + "bikes-indoor-cycles/integrity-lifecycle-recumbent-bike",
        "座椅位置可调，左右曲柄可以分别旋转。",
    ),
}


def swiss():
    r = 0.325
    ball((0, 0, r), r, "slate", 72)
    for j in range(-22, 23):
        z = 0.0131 * j
        if abs(j) not in [2, 3, 9, 10, 18, 19]:
            torus((0, 0, r + z), Z, sqrt(r * r - z * z) - 0.00075, 0.0015, "edge", 64, 6)
    for s in S:
        torus((0, 0, r + 0.12 * s), Z, sqrt(r * r - 0.12**2) - 0.0005, 0.0022, "orange", 76, 6)
    disc((0, 0, 0.648), Z, 0.023, 0.005, "edge", 24, 0.001)
    disc((0, 0, 0.652), Z, 0.009, 0.004, "rubber", 24, 0.001)


def medball():
    r = 0.121
    o = (0, 0, r)
    ball(o, r, "rubber", 56)
    for a in [0, 0.92, -0.92]:
        torus(o, (sin(a), 0, cos(a)), r - 0.001, 0.00267, "edge", 56, 6)
    for s in S:
        torus((0, s * 0.068, r), Y, 0.099, 0.0028, "orange", 52, 8)
        torus((0, s * 0.084, r), Y, 0.086, 0.0017, "slate", 52, 6)
        disc((0, s * 0.114, r), Y, 0.047, 0.014, "frame", 48, 0.003)
        disc((0, s * 0.121, r), Y, 0.041, 0.001, "dark", 44)
        label("4", (0, s * 0.122, r + 0.005), (0, s, 0), Z, 0.038)
        label("KG", (0, s * 0.122, r - 0.021), (0, s, 0), Z, 0.009, "orange")


def jump_box():
    # Commercial foam-covered three-height jump box, dimension marks on each face.
    box((0, 0, 0.254), (0.762, 0.6096, 0.508), "pad", 0.025)
    for s in S:
        for k in S:
            box((s * 0.363, 0, 0.254 + k * 0.235), (0.027, 0.585, 0.026), "edge", 0.009)
            box((0, s * 0.286, 0.254 + k * 0.235), (0.746, 0.025, 0.026), "edge", 0.009)
            box((s * 0.363, k * 0.286, 0.254), (0.028, 0.029, 0.487), "edge", 0.009)
        pair = [
            ((0, 0.3051 * s, 0.254), (0, s, 0), Z, "20"),
            ((s * 0.3814, 0, 0.254), (s, 0, 0), Z, "24"),
        ]
        for p, n, up, num in pair:
            label(num, p, n, up, 0.175, "slate")
            label("IN", Vector(p) - Vector(up) * 0.124, n, up, 0.023, "white")
        for k in S:
            box((0.279 * k, 0.305 * s, 0.064), (0.119, 0.003, 0.011), "orange", 0.001)
            box((0.381 * s, 0.205 * k, 0.065), (0.003, 0.085, 0.011), "orange", 0.001)
        for j in range(-12, 13):
            box((0.027 * j, 0.245 * s, 0.5082), (0.019, 0.004, 0.0008), "slate", 0.0002)
    for s in S:
        box((0, s * 0.307, 0.429), (0.155, 0.007, 0.039), "rubber", 0.003)
        box((0, s * 0.318, 0.429), (0.132, 0.022, 0.028), "frame", 0.006)
        for t in S:
            bolt((0.066 * t, s * 0.318, 0.429), (0, s, 0), 0.008)
    label("MUSCLE SENSE", (0, 0, 0.509), Z, Y, 0.042, "edge")


def roller():
    z = 0.0762
    length = 0.457
    ring((0, 0, z), X, z, 0.031, length, "rubber", 48)
    ring((0, 0, z), X, 0.033, 0.025, length + 0.001, "slate", 48)
    for s in S:
        ring((s * length * 0.5, 0, z), X, 0.067, 0.062, 0.001, "orange", 48)
        ring((s * length * 0.5, 0, z), X, 0.053, 0.051, 0.001, "edge", 48)
    for k in range(22):
        a = k * pi / 11
        for j in range(-3, 4):
            p = (0.064 * j, 0.077 * sin(a), z + 0.077 * cos(a))
            box(p, (0.055, 0.011, 0.005), "frame", 0.002, (-a, 0, 0))


def handles():
    for s in S:
        x = 0.255 * s
        with part("right", (x, 0, 0)) if s > 0 else nullcontext():
            for d in S:
                y = d * 0.255
                box((x, y, 0.037), (0.381, 0.066, 0.052), "frame", 0.009)
                for j in S:
                    box((x + 0.157 * j, y, 0.021), (0.079, 0.081, 0.042), "rubber", 0.008)
                    bolt((x + 0.14 * j, y, 0.064), Z, 0.009)
                box((x, y, 0.191), (0.051, 0.06, 0.281), "frame", 0.008)
                prism(
                    [(y - 0.106 * d, 0.059), (y - 0.031 * d, 0.183), (y - 0.02 * d, 0.06)],
                    0.046,
                    "slate",
                    0.004,
                    x,
                )
                bolt((x + 0.026 * s, y, 0.302), (s, 0, 0), 0.012)
                disc((x, y, 0.33), Y, 0.033, 0.074, "slate", 24, 0.005)
                disc((x, d * 0.211, 0.33), Y, 0.025, 0.016, "orange", 24, 0.002)
            disc((x, 0, 0.33), Y, 0.02, 0.584, "chrome", 24, 0.002)
            disc((x, 0, 0.33), Y, 0.022, 0.367, "rubber", 28, 0.003)
            for y in [-0.162, -0.151, 0.151, 0.162]:
                disc((x, y, 0.33), Y, 0.0226, 0.004, "edge", 24)


def loop_band():
    # One hollow elastomer loop. The vertices inherit stretch from the leg rig.
    ring((0, 0, 0.025), Z, 0.099, 0.094, 0.05, "orange", 72)
    for s in S:
        ring((0, 0, 0.025 + s * 0.0195), Z, 0.0994, 0.098, 0.0027, "dark", 72)
        for i in range(-4, 5):
            a = i * 0.134
            n = (sin(a) * s, -cos(a) * s, 0)
            box(
                (0.099 * n[0], 0.099 * n[1], 0.025),
                (0.007, 0.001, 0.013 if i == 0 else 0.005),
                "white",
                0.0004,
                (0, 0, a + (pi if s < 0 else 0)),
            )


ASSETS.update(
    {
        "stability-ball": spec(
            "健身球",
            swiss,
            30,
            20,
            "BLACKROLL · GymBall",
            ROGUE + "gb/blackroll-gymball-eu",
            "球体直径约 65 cm，带防滑环纹与气嘴。",
        ),
        "medicine-ball": spec(
            "橡胶药球",
            medball,
            33,
            21,
            "Rogue · Rubber Medicine Ball",
            ROGUE + "rogue-rubber-medicine-ball",
            "手持实心训练球，重量数字为标识。",
        ),
        "plyo-box": spec(
            "三面跳箱",
            jump_box,
            32,
            22,
            "Rogue · Flat Pack Games Box",
            ROGUE + "rogue-flat-pack-games-box",
            "参考三种摆放尺寸，外层改为软包和提带。当前高度约 51 cm。",
        ),
        "foam-roller": spec(
            "泡沫轴",
            roller,
            44,
            24,
            "Rogue · Foam Rollers",
            ROGUE + "rogue-usa-foam-rollers",
            "滚动轴向与 X 平行，表面为凸条。",
        ),
        "parallettes": spec(
            "低双杠",
            handles,
            42,
            20,
            "Rogue · Bolt Together Parallette",
            ROGUE + "rogue-bolt-together-parallette-set",
            "双杠握柄沿 Y 方向，单边支架可调距离。",
        ),
        "mini-band": spec(
            "环形弹力带",
            loop_band,
            20,
            36,
            "Rogue · Shorty Monster Bands",
            ROGUE + "rogue-shorty-monster-bands",
            "未拉伸状态的示意几何，动作中按大腿位置变形。",
        ),
    }
)
