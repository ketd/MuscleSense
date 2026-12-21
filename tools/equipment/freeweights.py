"""Bar stock, sleeves, plates and handheld equipment, metric scale."""

from kit import *

SIGNS = (-1, 1)
ROOT = "https://www.roguefitness.com/"
OLY = ("Rogue · Ohio Bar Stainless Steel", ROOT + "the-ohio-bar-stainless-steel")
PLATE = ("Rogue · Echo Bumper Plates", ROOT + "gb/rogue-echo-bumper-plates-with-white-text-eu")
HEX = ("Rogue · Rubber Hex Dumbbells", ROOT + "rogue-rubber-hex-dumbbell-sets")
KETTLE = ("Rogue · Kettlebells", ROOT + "rogue-kettlebells")
TRAP = ("Rogue · TB-2 Trap Bar", ROOT + "rogue-tb-2-trap-bar")
EZ = ("Rogue · Curl Bar", ROOT + "rogue-curl-bar")


def _weightmark(o, axis, up, value="20", h=0.027, material="white"):
    axis = Vector(axis)
    up = Vector(up)
    o = Vector(o)
    label(value, o + up * (h * 0.16), axis, up, h, material)
    label("KG", o - up * (h * 0.68), axis, up, h * 0.347, material)


def _knurl(x, z, length, radius=0.0175):
    # Recessed bands terminate the diamond grip zone.
    disc((x, 0, z), X, radius, length, "silver", 32, 0.0009)
    for s in SIGNS:
        for i in range(2):
            disc(
                (x + s * (length * 0.5 - 0.004 - i * 0.003), 0, z), X, radius + 0.00016, 0.00095, "slate", 32
            )


def hex_dumbbell():
    z = 0.071
    disc((0, 0, z), X, 0.014, 0.157, "chrome", 32)
    _knurl(0, z, 0.095)
    h = 0.082
    # Raised rolling-stop flats and separate round recessed end caps.
    for s in SIGNS:
        a = (s, 0, 0)
        disc((0.061 * s, 0, z), X, 0.018, 0.012, "chrome", 32, 0.001)
        disc((0.067 * s, 0, z), X, 0.022, 0.005, "frame", 32, 0.001)
        disc((0.074 * s, 0, z), X, 0.031, 0.012, "rubber", 32, 0.002)
        x = 0.111 * s
        poly = [(cos(i * pi / 3) * h, z + sin(i * pi / 3) * h) for i in range(6)]
        prism(poly, 0.078, "rubber", 0.006, x)
        for dx in [-0.024, 0.024]:
            prism(
                [(cos(i * pi / 3) * 0.08245, z + sin(i * pi / 3) * 0.08245) for i in range(6)],
                0.0022,
                "dark",
                0.0007,
                x + dx,
            )
        disc((s * 0.150, 0, z), X, 0.0575, 0.0028, "dark", 48, 0.0008)
        ring((s * 0.1519, 0, z), X, 0.054, 0.0507, 0.0013, "orange", 56)
        disc((s * 0.15165, 0, z), X, 0.046, 0.0016, "frame", 48, 0.0004)
        _weightmark((s * 0.15257, 0, z), a, Z, "10", 0.037)
        label("10 KG", (x, 0, z + h * sin(pi / 3) + 0.00015), Z, Y, 0.012, "white")


def kettlebell():
    profile = [(0, 0), (0, 0.056), (0.002, 0.059), (0.006, 0.060), (0.009, 0.060)]
    # Flat base, cast bell, wide handle and an inset metric badge.
    profile += [(0.082 + 0.096 * sin(a), 0.096 * cos(a)) for a in [radians(-48 + i * 5) for i in range(27)]]
    profile.extend([(0.177, 0.010), (0.177, 0)])
    lathe(ORIGIN, Z, profile, "frame", 52)
    pts = [(-0.046, 0, 0.134), (-0.084, 0, 0.187)]
    for i in range(12):
        a = radians(200 - i * 10)
        pts.append((-0.053 + 0.049 * cos(a), 0, 0.226 + 0.049 * sin(a)))
    pts += [(-x, y, z) for x, y, z in reversed(pts)]
    tube(pts, 0.019, "frame", 0.001, 28, 2)
    for s in SIGNS:
        vec = Vector((s * 0.038, 0, 0.053)).normalized()
        center = Vector((s * 0.046, 0, 0.134)) + vec * 0.037
        disc(center, vec, 0.021, 0.017, "orange", 28, 0.0013)
        disc(center - vec * 0.011, vec, 0.0218, 0.007, "dark", 28, 0.0013)
        ax = (0, s, 0)
        disc((0, 0.088 * s, 0.082), ax, 0.047, 0.018, "slate", 48, 0.002)
        disc((0, 0.096 * s, 0.082), ax, 0.043, 0.004, "dark", 48, 0.001)
        _weightmark((0, 0.0983 * s, 0.082), ax, Z, "16", 0.033)


def plate(center, axis=X, kg="20", rad=0.225, thickness=0.058, detail=True):
    h = thickness / 2
    o = Vector(center)
    axis = Vector(axis).normalized()
    a = [
        (0, rad),
        (0.65 * h, rad),
        (0.88 * h, rad - 0.001),
        (h, rad - 0.005),
        (h, rad - 0.019),
        (h - 0.004, rad - 0.023),
        (h - 0.006, rad - 0.032),
        (h - 0.006, 0.076),
        (h - 0.002, 0.066),
        (h - 0.002, 0.043),
        (h - 0.005, 0.039),
        (h - 0.005, 0.03),
        (0, 0.03),
    ]
    left = [(-u, r) for u, r in a[1:-1][::-1]]
    lathe(o, axis, left + a, "rubber", 56 if detail else 36, True)
    ring(o, axis, 0.036, 0.02525, thickness - 0.007, "chrome", 48)
    u = Vector(Z) if abs(axis.z) < 0.7 else Vector(Y)
    side = u.cross(axis)
    for s in SIGNS:
        n = axis * s
        ring(o + n * (h - 0.0056), n, rad - 0.034, rad - 0.037, 0.0012, "orange", 52)
        if detail:
            ring(o + n * (h - 0.0058), n, 0.084, 0.081, 0.0009, "slate", 52)
            for y in SIGNS:
                _weightmark(o + n * (h - 0.0054) + side * y * rad * 0.61, n, u, kg, 0.041)
                label("MUSCLE SENSE", o + n * (h - 0.0055) + u * y * rad * 0.655, n, u * y, 0.014, "edge")
                for j in [-1, 0, 1]:
                    p = o + n * (h - 0.0058) + u * y * rad * 0.49 + side * 0.012 * j
                    cyl(p - u * 0.005 - side * 0.0025, p + u * 0.005 + side * 0.0025, 0.0016, "slate", 8)
        else:
            label(kg, o + n * (h - 0.0054) - u * rad * 0.6, n, u, 0.038, "white")


def single_plate():
    plate((0, 0, 0.225), Y)


def sleeve(x0, z, end, s, y=0, grip=0.025):
    def loc(x):
        return (s * x, y, z)

    cyl(loc(x0), loc(end), grip, "chrome", 32, 0.001)
    disc(loc(x0 + 0.015), X, 0.039, 0.03, "silver", 32, 0.002)
    ring(loc(x0 + 0.027), X, 0.03955, 0.037, 0.003, "slate", 32)
    disc(loc(x0 + 0.034), X, 0.0256, 0.003, "orange", 32, 0.0004)
    for x in [end - 0.027, end - 0.024, end - 0.003]:
        disc(loc(x), X, grip + 0.0002, 0.0012, "slate", 32)
    disc(loc(end), X, 0.019, 0.0015, "frame", 32)
    ring(loc(end + 0.0009), X, 0.016, 0.014, 0.0008, "orange", 32)


def collar(x, z, s, y=0):
    p = (s * x, y, z)
    ring(p, X, 0.042, 0.025, 0.036, "dark", 32)
    ring(p, X, 0.0424, 0.040, 0.006, "slate", 32)
    box((s * x, y - 0.036, z + 0.024), (0.033, 0.018, 0.041), "orange", 0.004, (0.26, 0, 0))
    bolt((s * (x + 0.0167), y - 0.035, z + 0.026), (s, 0, 0), 0.007)


def olympic():
    z = 0.225
    disc((0, 0, z), X, 0.01425, 1.322, "chrome", 36)
    for s in SIGNS:
        _knurl(0.341 * s, z, 0.398, 0.01455)
        _knurl(0.603 * s, z, 0.100, 0.01455)
        for p in [0.407, 0.457]:
            disc((s * p, 0, z), X, 0.0149, 0.004, "slate", 32)
        with part("sleeve_" + ("R" if s > 0 else "L"), (0.66 * s, 0, z)):
            sleeve(0.658, z, 1.10, s)
        with part("plate_" + ("R" if s > 0 else "L"), (0.722 * s, 0, z)):
            plate((0.722 * s, 0, z))
            collar(0.775, z, s)


def curl_bar():
    pts = [
        (-0.415, 0, 0.060),
        (-0.337, 0, 0.060),
        (-0.289, 0, 0.016),
        (-0.176, 0, 0.099),
        (-0.069, 0, 0.044),
        (0, 0, 0.044),
    ]
    pts += [(-x, y, z) for x, y, z in reversed(pts[:-1])]
    tube(pts, 0.01425, "frame", 0.027, 24, 7)
    for s in SIGNS:
        with part("sleeve_" + ("R" if s > 0 else "L"), (s * 0.40, 0, 0.06)):
            sleeve(0.400, 0.060, 0.692, s)
        for a, b in [((0.289, 0.016), (0.176, 0.099)), ((0.176, 0.099), (0.069, 0.044))]:
            p = Vector((s * a[0], 0, a[1]))
            q = Vector((s * b[0], 0, b[1]))
            d = (q - p).normalized()
            cyl(p + d * 0.025, q - d * 0.025, 0.01465, "slate", 20, 0.0006)
            for t in [p + d * 0.028, q - d * 0.028]:
                disc(t, d, 0.01486, 0.002, "silver", 20)


def trapbar():
    z = 0.037
    for s in SIGNS:
        sleeve(0.687, z, 1.124, s, grip=0.024)
        for t in SIGNS:
            beam((0.302 * s, 0.108 * t, z), (0.302 * s, 0.338 * t, z), 0.04, 0.037, "frame", 0.004)
        for t in SIGNS:
            beam((0, 0.343 * t, z), (0.315 * s, 0.343 * t, z), 0.04, 0.04, "frame", 0.005)
            beam((0.302 * s, 0.343 * t, z), (0.608 * s, 0.049 * t, z), 0.043, 0.04, "frame", 0.004)
        box((s * 0.631, 0, z), (0.144, 0.116, 0.063), "frame", 0.007)
        box((s * 0.631, 0, z + 0.034), (0.096, 0.085, 0.008), "slate", 0.003)
        for t in SIGNS:
            bolt((0.635 * s, 0.024 * t, z + 0.038), Z, 0.009)
        x = 0.303 * s
        for h in [z, 0.195]:
            cyl((x, -0.117, h), (x, 0.117, h), 0.0159, "silver", 28, 0.0016)
            cyl((x, -0.074, h), (x, 0.074, h), 0.01635, "slate", 24, 0.0005)
            for t in SIGNS:
                disc((x, 0.079 * t, h), Y, 0.0166, 0.006, "orange", 24)
        for t in SIGNS:
            beam((x, t * 0.163, z), (x, t * 0.112, 0.196), 0.036, 0.035, "frame", 0.005)
            bolt((x + s * 0.018, 0.113 * t, 0.194), (s, 0, 0), 0.009)


ASSETS = {
    "hex-dumbbell": dict(
        name="六角包胶哑铃",
        build=hex_dumbbell,
        angle=44,
        elevation=26,
        refs=[HEX],
        note="握把沿 X 轴，手柄中央直径约 35 mm。10 kg 为外观标识。",
    ),
    "kettlebell": dict(
        name="铸铁壶铃",
        build=kettlebell,
        angle=24,
        elevation=15,
        refs=[KETTLE],
        note="提梁中心线沿 X，橙色为提梁根部装饰色圈。",
    ),
    "bumper-plate": dict(
        name="奥杆杠铃片",
        build=single_plate,
        angle=29,
        elevation=15,
        refs=[PLATE],
        note="直径 450 mm，中心通孔约 50.5 mm，孔轴沿 Y。",
    ),
    "olympic-bar": dict(
        name="奥林匹克杠铃",
        build=olympic,
        angle=46,
        elevation=24,
        refs=[OLY, PLATE],
        note="杆身沿 X，套筒与左右两组配重各自独立，可隐藏配重切换为空杆。",
    ),
    "ez-bar": dict(
        name="EZ 弯举杆",
        build=curl_bar,
        angle=38,
        elevation=24,
        refs=[EZ],
        note="沿 X 的弯曲握持段，套筒为独立组件。",
    ),
    "trap-bar": dict(
        name="六角硬拉杆",
        build=trapbar,
        angle=30,
        elevation=40,
        refs=[TRAP],
        note="前后开合空间和高低握把按训练姿势预留。",
    ),
}
