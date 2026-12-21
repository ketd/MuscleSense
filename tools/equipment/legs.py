"""Original lower-body training equipment. All dimensions in metres, Z up."""

from kit import *

_X = (1, 0, 0)
_Y = (0, 1, 0)
_Z = (0, 0, 1)
_S = (-1, 1)


def _shoe(x, y, width=0.114, length=0.154):
    box((x, y, 0.016), (width, length, 0.032), "rubber", 0.012)
    box((x, y, 0.041), (width * 0.96, length * 0.94, 0.023), "slate", 0.008)


def _pad(c, w, length, tilt=0, depth=0.074):
    # Quiet graphite piping on the base and shoulders of each foam section.
    for offset, dw, dl, height, finish, radius in (
        (-depth / 2 - 0.010, -0.013, -0.012, 0.023, "frame", 0.010),
        (-depth * 0.38, 0.002, 0.002, 0.020, "edge", 0.009),
        (0, 0, 0, depth, "pad", 0.029),
        (depth * 0.32, -0.014, -0.014, 0.003, "edge", 0.0014),
        (depth * 0.396, -0.026, -0.026, 0.023, "pad", 0.011),
    ):
        box(
            (c[0], c[1] - sin(tilt) * offset, c[2] + cos(tilt) * offset),
            (w + dw, length + dl, height),
            finish,
            radius,
            (tilt, 0, 0),
        )


def _grip(a, b, r=0.021):
    d = (Vector(b) - Vector(a)).normalized()
    disc(a, d, r * 1.13, 0.019, "orange", 20, 0.003)
    cyl(Vector(a) + d * 0.008, b, r, "rubber", 20, 0.004)
    disc(b, d, r * 1.05, 0.012, "edge", 20, 0.003)
    disc(Vector(b) + d * 0.006, d, r * 0.65, 0.002, "rubber", 16)


def _button(pos, axis, r=0.020):
    a = Vector(axis).normalized()
    p = Vector(pos)
    disc(p + a * 0.005, a, r, 0.012, "slate", 18, 0.001)
    cyl(p, p + a * 0.028, 0.45 * r, "chrome", 16)
    disc(p + a * 0.031, a, 1.18 * r, 0.029, "orange", 20, 0.005)
    disc(p + a * 0.046, a, 0.63 * r, 0.002, "rubber", 16)


def _plates(s, y, z, start):
    axis = (s, 0, 0)

    def p(x):
        return (s * x, y, z)

    cyl(p(start - 0.038), p(0.814), 0.0245, "chrome", 24, 0.003)
    disc(p(0.814), axis, 0.022, 0.006, "rubber", 20, 0.002)
    disc(p(start + 0.012), axis, 0.071, 0.024, "slate", 28, 0.004)
    for i in range(2):
        x = start + 0.0514 + i * 0.054
        ring(p(x), axis, 0.215, 0.026, 0.049, "rubber", 40)
        ring(p(x), axis, 0.21, 0.184, 0.054, "frame", 40)
        ring(p(x), axis, 0.051, 0.0249, 0.055, "silver", 26)
        if i == 1:
            ring(p(x + 0.025), axis, 0.166, 0.160, 0.004, "slate", 40)
            ring(p(x + 0.025), axis, 0.086, 0.080, 0.004, "slate", 28)
            for j in range(3):
                a = (j * 2 / 3 + 0.5) * pi
                pos = (s * (x + 0.024), y + 0.122 * cos(a), z + 0.122 * sin(a))
                box(pos, (0.009, 0.045, 0.079), "slate", 0.004, (a, 0, 0))
                box((pos[0] + s * 0.0045, pos[1], pos[2]), (0.004, 0.035, 0.065), "rubber", 0.002, (a, 0, 0))
            label("20", (s * (x + 0.0248), y, z - 0.120), axis, _Z, 0.039, "white")
    # Clamp collars sit flush to the outside hub.
    disc(p(start + 0.149), axis, 0.042, 0.029, "frame", 20, 0.004)
    box((s * (start + 0.149), y, z + 0.041), (0.025, 0.066, 0.019), "orange", 0.005)


def build_leg_press():
    a = radians(45)
    co = cos(a)
    across = (0, co, co)

    # Rails are parallel to Y+Z and supported along their full length.
    def track(x, y):
        return (x, y, 0.735 + y)

    for y, span in [(-0.995, 0.74), (-0.555, 0.976), (1.047, 1.10)]:
        box((0, y, 0.080), (span, 0.090, 0.070), "frame", 0.011)
        for s in _S:
            _shoe(s * (span / 2 - 0.049), y)
            box((s * (span / 2), y, 0.08), (0.012, 0.085, 0.065), "rubber", 0.005)
    box((0, -0.427, 0.083), (0.117, 1.17, 0.085), "frame", 0.012)
    box((0, 0.129, 0.081), (0.810, 0.082, 0.071), "frame", 0.009)
    box((0, -1.054, 0.621), (0.138, 0.074, 0.069), "rubber", 0.008, (radians(30), 0, 0))
    for s in _S:
        x = 0.401 * s
        beam((x, -0.55, 0.083), (x, 1.05, 0.083), 0.089, 0.081, "frame", 0.009)
        beam((x, 1.058, 0.086), (x, 0.65, 1.315), 0.082, 0.106, "frame", 0.011)
        beam((x, 0.41, 0.094), (x, 0.966, 0.372), 0.068, 0.074, "slate", 0.008)
        beam((x, -0.50, 0.103), (x, 0.72, 1.323), 0.083, 0.068, "frame", 0.009)
        beam((x + 0.042 * s, -0.460, 0.143), (x + 0.042 * s, 0.255, 0.858), 0.003, 0.013, "slate", 0.001)
        # Lower and upper guide anchors, hardware and end-of-travel bumpers.
        cyl(track(x, -0.524), track(x, 0.674), 0.024, "chrome", 28)
        for y, d in [(-0.52, 1), (0.653, -1)]:
            box(track(x, y - 0.024), (0.106, 0.122, 0.169), "slate", 0.014, (a, 0, 0))
            disc(track(x, y + 0.049 * d), across, 0.046, 0.034, "rubber", 20, 0.003)
            disc(track(x, y + 0.063 * d), across, 0.041, 0.007, "orange", 20)
            for t in _S:
                bolt((x + s * 0.0525, y - 0.042 + 0.020 * t, y + 0.693 + 0.020 * t), (s, 0, 0), 0.009)
        # Indexed safety stop and release handle.
        y = -0.184
        box(track(x, y - 0.02), (0.111, 0.116, 0.156), "frame", 0.011, (a, 0, 0))
        disc(track(x, y + 0.041), across, 0.047, 0.034, "rubber", 18, 0.004)
        _button((s * 0.457, y - 0.018, 0.735 + y - 0.018), (s, 0, 0))
        for j in range(5):
            u = -0.38 + j * 0.076
            disc((s * 0.443, u, u + 0.603), _X, 0.008, 0.003, "rubber", 12)
        beam((s * 0.318, -0.55, 0.126), (s * 0.318, -0.215, 0.454), 0.041, 0.043, "slate")
        tube(
            [(s * 0.318, -0.25, 0.419), (s * 0.313, -0.48, 0.445), (s * 0.313, -0.633, 0.508)],
            0.016,
            "silver",
        )
        _grip((s * 0.313, -0.516, 0.46), (s * 0.313, -0.67, 0.524), 0.019)
        disc((s * 0.319, -0.247, 0.416), _X, 0.035, 0.063, "frame", 20, 0.002)
        bolt((s * 0.350, -0.247, 0.416), (s, 0, 0), 0.012)
        for u, h in [(1.035, 0.112), (0.926, 0.477), (-0.527, 0.123)]:
            bolt((s * 0.444, u, h), (s, 0, 0), 0.012)
        # Empty storage horns on the rear uprights.
        tube([(x, 0.943, 0.43), (s * 0.495, 0.943, 0.43)], 0.041, "slate")
        cyl((s * 0.479, 0.943, 0.43), (s * 0.726, 0.943, 0.43), 0.024, "chrome", 20, 0.003)
        disc((s * 0.726, 0.943, 0.43), _X, 0.022, 0.010, "rubber", 18, 0.002)
    box((0, 1.009, 0.230), (0.827, 0.061, 0.068), "slate", 0.008)
    box((0, 0.661, 1.361), (0.881, 0.071, 0.075), "frame", 0.011, (a, 0, 0))
    # Seat support, inclined pan, hinged back and headrest.
    beam((0, -0.607, 0.11), (0, -0.607, 0.238), 0.111, 0.089, "slate")
    beam((0, -0.823, 0.136), (0, -0.402, 0.225), 0.146, 0.066, "frame")
    _pad((0, -0.599, 0.264), 0.418, 0.413, radians(12), 0.078)
    axle = (0, -0.831, 0.255)
    for s in _S:
        beam((s * 0.164, -0.973, 0.102), (s * 0.164, -0.831, 0.256), 0.059, 0.065, "frame")
        disc((s * 0.184, -0.831, 0.255), _X, 0.068, 0.028, "slate", 24, 0.003)
        bolt((s * 0.199, -0.831, 0.255), (s, 0, 0), 0.012)
        tube(
            [
                (s * 0.172, -0.807, 0.232),
                (s * 0.251, -0.804, 0.25),
                (s * 0.251, -0.746, 0.349),
                (s * 0.251, -0.535, 0.372),
            ],
            0.015,
            "slate",
        )
        _grip((s * 0.251, -0.722, 0.352), (s * 0.251, -0.537, 0.372), 0.018)
    beam((0, -1.011, 0.099), (0, -1.053, 0.642), 0.088, 0.079, "frame")
    with part("backrest", axle):
        disc(axle, _X, 0.029, 0.375, "silver", 22)
        theta = -radians(60)

        def back(t, q=0):
            return (0, axle[1] - cos(theta) * t - sin(theta) * q, axle[2] - sin(theta) * t + cos(theta) * q)

        beam(axle, back(0.765), 0.120, 0.066, "slate")
        _pad(back(0.306, 0.093), 0.386, 0.564, theta, 0.091)
        _pad(back(0.691, 0.089), 0.319, 0.191, theta, 0.08)
    # Entire moving assembly, including the two pairs of plates.
    center = track(0, 0.334)
    with part("sled", center):
        box(center, (0.898, 0.136, 0.10), "slate", 0.012, (a, 0, 0))
        for s in _S:
            x = s * 0.401
            for u in [0.231, 0.431]:
                disc(track(x, u), across, 0.054, 0.172, "slate", 22, 0.004)
                for d in _S:
                    disc(track(x, u + 0.058 * d), across, 0.057, 0.013, "rubber", 20)
                beam(track(x - 0.051 * s, u), track(x - 0.090 * s, u), 0.084, 0.105, "frame")
            beam(track(s * 0.336, 0.196), track(s * 0.336, 0.466), 0.063, 0.093, "frame")
            beam(track(s * 0.32, 0.33), track(s * 0.26, 0.13), 0.076, 0.078, "slate")
            _plates(s, center[1], center[2], 0.475)

        # Wide tread with matching anti-slip ribs.
        def tread(x, u, q):
            return (x, 0.149 - u * co - q * co, 0.884 + u * co - q * co)

        rot = (radians(135), 0, 0)
        box(tread(0, 0, 0), (0.692, 0.492, 0.054), "slate", 0.013, rot)
        # The two steel channels spread the carriage load over the footplate.
        for s in _S:
            box(tread(0.196 * s, 0, -0.044), (0.058, 0.435, 0.038), "frame", 0.006, rot)
            beam(tread(0.196 * s, 0.152, -0.046), track(0.238 * s, 0.33), 0.044, 0.050, "slate", 0.008)
            beam(tread(0.196 * s, -0.152, -0.046), track(0.238 * s, 0.33), 0.044, 0.050, "slate", 0.008)
            for u in (-0.182, 0.182):
                bolt(tread(0.196 * s, u, -0.063), across, 0.009)
            box(tread(0.162 * s, 0, 0.028), (0.308, 0.461, 0.015), "rubber", 0.006, rot)
            for j in range(13):
                u = (j - 6) * 0.032
                box(tread(0.164 * s, u, 0.036), (0.261, 0.010, 0.006), "edge", 0.002, rot)
            box(tread(s * 0.327, 0, 0.028), (0.009, 0.392, 0.005), "orange", 0.002, rot)
            for u in (-0.202, 0.202):
                bolt(tread(s * 0.329, u, 0.030), (0, -co, -co), 0.008)
        box(tread(0, -0.24, 0.046), (0.676, 0.029, 0.052), "frame", 0.006, rot)


ASSETS = {
    "leg-press": dict(
        name="45° 倒蹬机",
        build=build_leg_press,
        angle=117,
        elevation=19,
        refs=[
            (
                "Hammer Strength · Plate Loaded Linear Leg Press",
                "https://www.lifefitness.com/en-eu/catalog/strength-training/plate-loaded/plate-loaded-linear-leg-press",
            )
        ],
        note="sled 沿局部 Y、Z 等量平移，配重片和踏板随动。backrest 绕 X 轴调整靠背。",
    )
}

# Shared selectorized platform. The cable and return sheaves are in the
# central plane of the tower, outboard of the usable bench width.
_T = -0.50


def _sheave(x, y, z, r, width=0.028):
    disc((x, y, z), _X, r, width, "rubber", 26, 0.004)
    for s in _S:
        disc((x + s * width * 0.49, y, z), _X, r * 0.77, 0.006, "slate", 22)
        disc((x + s * width * 0.64, y, z), _X, r * 0.30, 0.009, "silver", 16)
        bolt((x + s * (width * 0.64 + 0.004), y, z), (s, 0, 0), 0.009)


def _tower(cy, py, pz, code):
    x = _T
    box((x, cy, 0.081), (0.228, 0.595, 0.079), "frame", 0.023)
    box((x - 0.093, cy, 0.758), (0.021, 0.465, 1.296), "frame", 0.009)
    for s in _S:
        y = cy + 0.248 * s
        _shoe(x, y, 0.218, 0.145)
        box((x, y, 0.739), (0.205, 0.095, 1.312), "frame", 0.026)
        box((x + 0.088, y, 0.74), (0.036, 0.077, 1.29), "slate", 0.017)
        box((x + 0.107, y, 0.76), (0.003, 0.025, 1.165), "rubber", 0.001)
        box((x + 0.109, y, 0.29), (0.003, 0.008, 0.183), "orange", 0.001)
        for z in (0.158, 1.354):
            bolt((x + 0.1055, y, z), _X, 0.009)
        cyl((x, cy + 0.097 * s, 0.128), (x, cy + 0.097 * s, 1.382), 0.011, "chrome", 18)
        disc((x, cy + 0.097 * s, 0.163), _Z, 0.025, 0.091, "rubber", 16, 0.003)
        disc((x, cy + 0.097 * s, 1.365), _Z, 0.026, 0.04, "slate", 16, 0.002)
    # Steel counterweights with inset markings and selector.
    for i in range(15):
        z = 0.226 + 0.039 * i
        box((x, cy, z), (0.146, 0.308, 0.035), "slate", 0.006)
        box((x + 0.074, cy, z), (0.004, 0.283, 0.028), "frame", 0.002)
        disc((x + 0.076, cy, z), _X, 0.009, 0.002, "rubber", 12)
        box((x + 0.0764, cy + 0.10, z), (0.001, 0.029, 0.003), "edge", 0)
        if i % 3 == 2:
            label(str((15 - i) * 5), (x + 0.0763, cy - 0.107, z), _X, _Z, 0.014, "white")
    _button((x + 0.077, cy, 0.226 + 0.039 * 9), _X, 0.015)
    box((x, cy, 0.813), (0.151, 0.325, 0.043), "frame", 0.009)
    for s in _S:
        disc((x, cy + s * 0.097, 0.841), _Z, 0.025, 0.017, "slate", 18, 0.003)
    disc((x, cy, 0.852), _Z, 0.031, 0.049, "silver", 18, 0.002)
    disc((x, cy, 0.881), _Z, 0.016, 0.022, "rubber", 18, 0.002)
    box((x, cy, 1.415), (0.238, 0.617, 0.114), "frame", 0.035)
    box((x, cy, 1.465), (0.211, 0.585, 0.032), "slate", 0.015)
    box((x + 0.118, cy, 1.414), (0.009, 0.343, 0.074), "rubber", 0.004)
    label(code, (x + 0.1228, cy, 1.414), _X, _Z, 0.026, "white")
    box((x + 0.123, cy - 0.147, 1.415), (0.003, 0.010, 0.045), "orange", 0.001)
    # Exercise placard faces the aisle. Two exposed guide rods.
    y = cy - 0.296
    box((x, y, 1.198), (0.15, 0.012, 0.247), "slate", 0.006)
    box((x, y - 0.006, 1.198), (0.135, 0.003, 0.227), "rubber", 0.001)
    box((x, y - 0.008, 1.286), (0.089, 0.003, 0.008), "orange", 0.0009)
    for s in _S:
        box((x + 0.029 * s, y - 0.0082, 1.229), (0.046, 0.002, 0.067), "edge", 0.001)
        disc((x + 0.029 * s, y - 0.0104, 1.245), _Y, 0.006, 0.003, "silver", 10)
        beam((x + 0.029 * s, y - 0.011, 1.232), (x + 0.023 * s, y - 0.011, 1.216), 0.005, 0.002, "silver", 0)
        cyl((x + 0.023 * s, y - 0.011, 1.216), (x + 0.039 * s, y - 0.011, 1.216), 0.002, "orange", 8)
    for i in range(4):
        box(
            (x - 0.006 * (i % 2), y - 0.0082, 1.174 - 0.017 * i),
            (0.099 - 0.012 * (i % 2), 0.002, 0.0028),
            "silver",
            0,
        )
    # Route cable round the head, down beside the stack and across the plinth.
    y2 = cy + 0.183
    _sheave(x, cy + 0.09, 1.318, 0.088)
    box((x - 0.056, cy + 0.09, 1.352), (0.025, 0.055, 0.107), "slate", 0.008)
    _sheave(x, y2 - 0.030, 0.166, 0.028)
    box((x - 0.032, cy + 0.153, 0.131), (0.044, 0.047, 0.072), "slate", 0.007)
    for p in [(cy + 0.09, 1.318), (y2 - 0.030, 0.166)]:
        box((x - 0.047, p[0], p[1]), (0.089, 0.044, 0.045), "slate", 0.008)
    C = [(x, cy, 0.872), (x, cy, 1.318)]
    for i in range(1, 13):
        a = i * pi / 12
        C.append((x, cy + 0.09 - 0.09 * cos(a), 1.318 + 0.09 * sin(a)))
    C.append((x, y2, 0.166))
    for i in range(1, 6):
        a = i * pi / 10
        C.append((x, y2 - 0.030 + 0.030 * cos(a), 0.166 - 0.030 * sin(a)))
    C.append((x, py - 0.074, 0.136))
    for i in range(1, 6):
        a = i * pi / 10
        C.append((x, py - 0.074 - 0.050 * sin(a), 0.186 - 0.050 * cos(a)))
    C.append((x, py - 0.124, pz))
    tube(C, 0.005, "rubber", bend=0.014, n=8, steps=2)
    _sheave(x, py - 0.074, 0.186, 0.049)
    beam((x, cy, 0.072), (x, py - 0.132, 0.072), 0.079, 0.074, "frame")
    box((x, py - 0.073, 0.14), (0.077, 0.033, 0.140), "slate")
    # The tower and cam connect to the carriage on the left.
    beam((x, py - 0.047, 0.094), (x, py, pz), 0.076, 0.077, "frame", 0.010)
    disc((x, py, pz), _X, 0.124, 0.035, "frame", 36, 0.005)
    ring((x + 0.018, py, pz), _X, 0.104, 0.089, 0.008, "slate", 34)
    disc((x + 0.028, py, pz), _X, 0.050, 0.031, "slate", 26, 0.003)
    cyl((x, py, pz), (-0.276, py, pz), 0.027, "chrome", 22, 0.003)
    box((-0.395, py, 0.083), (0.251, 0.087, 0.069), "frame", 0.008)
    _shoe(x, py - 0.082)


def _drive(cy, cz):
    # Exposed side bearing and indexed range-of-motion flange.
    for s in _S:
        x = 0.312 * s
        disc((x, cy, cz), _X, 0.089, 0.058, "frame", 28, 0.004)
        disc((x + s * 0.028, cy, cz), _X, 0.067, 0.016, "slate", 26, 0.003)
    disc((0.357, cy, cz), _X, 0.139, 0.021, "slate", 42, 0.003)
    ring((0.368, cy, cz), _X, 0.134, 0.093, 0.004, "frame", 42)
    for i in range(15):
        a = -2.55 + i * 0.305
        y = cy + sin(a) * 0.111
        z = cz + cos(a) * 0.111
        disc((0.3702, y, z), _X, 0.0065, 0.003, "rubber", 12)
        if i % 2 == 0:
            box(
                (0.371, cy + sin(a) * 0.127, cz + cos(a) * 0.127),
                (0.002, 0.003, 0.008),
                "silver",
                0,
                (-a, 0, 0),
            )
    disc((0.378, cy, cz), _X, 0.057, 0.037, "silver", 24, 0.003)
    disc((0.396, cy, cz), _X, 0.047, 0.017, "frame", 24, 0.003)
    bolt((0.404, cy, cz), _X, 0.016)


def _roller(y, z):
    cyl((-0.283, y, z), (0.421, y, z), 0.021, "chrome", 20, 0.002)
    for s in _S:
        x = 0.141 * s
        disc((x, y, z), _X, 0.082, 0.235, "pad", 28, 0.016)
        for d in _S:
            ring((x + d * 0.107, y, z), _X, 0.082, 0.072, 0.006, "edge", 28)
            disc((x + d * 0.117, y, z), _X, 0.047, 0.008, "slate", 20, 0.002)
        disc((s * 0.267, y, z), _X, 0.053, 0.015, "rubber", 22, 0.003)
        bolt((s * 0.274, y, z), (s, 0, 0), 0.011)
    disc((0.341, y, z), _X, 0.032, 0.132, "slate", 18, 0.003)
    bolt((0.421, y, z), _X, 0.014)


def _bar(y, z, span=0.781):
    box((0, y, z), (span, 0.096, 0.069), "frame", 0.011)
    for s in _S:
        _shoe(s * (span / 2 - 0.045), y)
        box((s * span / 2, y, z), (0.013, 0.087, 0.062), "rubber", 0.006)


def build_leg_extension():
    py, pz = -0.192, 0.623
    _tower(0.266, py, pz, "EXTENSION")
    _bar(-0.686, 0.078)
    _bar(0.686, 0.078)
    box((-0.279, 0.431, 0.079), (0.576, 0.074, 0.067), "frame", 0.009)
    beam((0, -0.685, 0.079), (0, 0.687, 0.079), 0.097, 0.092, "frame", 0.012)
    box((0, 0.175, 0.079), (0.683, 0.086, 0.073), "frame", 0.008)
    for s in _S:
        x = 0.309 * s
        beam((x, -0.686, 0.079), (x, 0.688, 0.079), 0.071, 0.065, "frame", 0.008)
        beam((x, 0.176, 0.093), (x, py, pz), 0.071, 0.084, "frame", 0.011)
        beam((x, 0.139, 0.449), (x, 0.57, 0.08), 0.068, 0.078, "frame", 0.010)
        beam((x, -0.136, 0.453), (x, 0.209, 0.453), 0.059, 0.053, "slate", 0.008)
        for y, z in [(py + 0.047, 0.55), (0.099, 0.204), (0.327, 0.285), (0.532, 0.112)]:
            bolt((x + 0.0335 * s, y, z), (s, 0, 0), 0.009)
        tube(
            [
                (x, 0.119, 0.453),
                (0.258 * s, 0.119, 0.475),
                (0.258 * s, 0.14, 0.619),
                (0.258 * s, -0.085, 0.606),
            ],
            0.017,
            "slate",
            0.035,
        )
        _grip((0.258 * s, 0.09, 0.616), (0.258 * s, -0.085, 0.606), 0.018)
    # Separate seat and sliding back with detent points.
    for y in (-0.121, 0.171):
        box((0, y, 0.458), (0.614, 0.074, 0.052), "frame", 0.007)
    _pad((0, 0.059, 0.539), 0.434, 0.477, -radians(5), 0.086)
    beam((0, 0.192, 0.139), (0, 0.298, 0.432), 0.098, 0.096, "slate", 0.010)
    beam((0, 0.117, 0.410), (0, 0.51, 0.410), 0.113, 0.095, "frame", 0.011)
    _button((0.057, 0.459, 0.412), _X)
    with part("back_slider", (0, 0.406, 0.409)):
        beam((0, 0.26, 0.410), (0, 0.588, 0.410), 0.075, 0.067, "silver", 0.006)
        beam((0, 0.557, 0.399), (0, 0.461, 0.611), 0.081, 0.076, "slate", 0.008)
        beam((0, 0.444, 0.60), (0, 0.608, 1.222), 0.092, 0.065, "slate", 0.009)
        box((0, 0.585, 1.224), (0.121, 0.039, 0.083), "frame", 0.007, (radians(-15), 0, 0))
        for i in range(3):
            disc((0.038, 0.525 + i * 0.021, 0.410), _X, 0.005, 0.002, "rubber", 10)
        _pad((0, 0.426, 0.873), 0.372, 0.585, radians(75), 0.099)
        _pad((0, 0.527, 1.232), 0.297, 0.155, radians(75), 0.060)
    _drive(py, pz)
    with part("extension_arm", (0.387, py, pz)):
        prism(
            [(py - 0.034, pz + 0.026), (py + 0.038, pz + 0.011), (-0.238, 0.330), (-0.307, 0.316)],
            0.046,
            "frame",
            0.008,
            x=0.395,
        )
        beam((0.395, -0.266, 0.395), (0.395, -0.331, 0.205), 0.046, 0.049, "silver", 0.006)
        _button((0.418, -0.211, 0.514), _X, 0.016)
        _button((0.418, -0.272, 0.354), _X, 0.018)
        disc((0.395, -0.331, 0.205), _X, 0.052, 0.046, "frame", 24, 0.004)
        _roller(-0.331, 0.205)
        beam((-0.367, py, pz), (-0.367, -0.331, 0.205), 0.037, 0.058, "slate", 0.006)
        cyl((-0.392, -0.331, 0.205), (-0.268, -0.331, 0.205), 0.028, "silver", 18, 0.002)
        bolt((-0.391, -0.331, 0.205), (-1, 0, 0), 0.012)


ASSETS["leg-extension"] = dict(
    name="坐姿腿屈伸机",
    build=build_leg_extension,
    angle=44,
    elevation=19,
    refs=[
        (
            "Life Fitness · Insignia Series Leg Extension",
            "https://www.lifefitness.com/en-us/catalog/strength-training/selectorized/insignia-series-leg-extension",
        )
    ],
    note="extension_arm 围绕膝侧 X 轴带动小腿滚垫。back_slider 沿局部 Y 轴滑动。配重塔和钢索为静态示意。",
)


def build_leg_curl():
    py, pz = -0.249, 0.67
    _tower(0.224, py, pz, "LEG CURL")
    box((-0.320, 0.257, 0.076), (0.385, 0.071, 0.067), "frame", 0.007)
    _bar(-0.439, 0.078, 0.794)
    _bar(0.687, 0.078, 0.773)
    for s in _S:
        # The folded double frame lifts the hip above both knee and shoulders.
        x = 0.151 * s
        beam((x, -0.428, 0.079), (x, 0.69, 0.079), 0.070, 0.079, "frame", 0.009)
        beam((x, -0.347, 0.093), (x, 0.111, 0.669), 0.077, 0.101, "frame", 0.011)
        beam((x, 0.273, 0.092), (x, 0.102, 0.641), 0.073, 0.073, "slate", 0.008)
        beam((x, 0.682, 0.095), (x, 0.60, 0.553), 0.064, 0.086, "frame", 0.009)
        beam((x, -0.193, 0.583), (x, 0.11, 0.665), 0.068, 0.061, "frame", 0.009)
        beam((x, 0.11, 0.665), (x, 0.702, 0.548), 0.064, 0.063, "frame", 0.008)
        # Rear stirrups give two forearm supports and forward angled grips.
        tube(
            [
                (x, 0.532, 0.572),
                (0.253 * s, 0.534, 0.567),
                (0.267 * s, 0.567, 0.531),
                (0.267 * s, 0.794, 0.497),
                (0.267 * s, 0.888, 0.653),
            ],
            0.018,
            "frame",
            0.043,
        )
        _grip((0.267 * s, 0.817, 0.535), (0.267 * s, 0.891, 0.662), 0.019)
        box((0.260 * s, 0.655, 0.532), (0.059, 0.104, 0.050), "slate", 0.009, (radians(-8), 0, 0))
        _pad((0.257 * s, 0.652, 0.587), 0.112, 0.185, -radians(8), 0.059)
        # Knee bearing is cantilevered to clear the moving ankle roller.
        beam((0.312 * s, -0.427, 0.088), (0.312 * s, py, pz), 0.073, 0.085, "frame", 0.010)
        beam((0.312 * s, -0.287, 0.544), (0.151 * s, -0.115, 0.606), 0.063, 0.059, "slate", 0.009)
        beam((0.312 * s, -0.361, 0.255), (0.151 * s, -0.177, 0.255), 0.047, 0.060, "slate", 0.008)
        for y, z in [(-0.311, 0.470), (-0.385, 0.20), (-0.423, 0.107)]:
            bolt((s * 0.348, y, z), (s, 0, 0), 0.010)
        for y, z in [(0, 0.535), (0.650, 0.271), (0.602, 0.527)]:
            bolt((s * 0.183, y, z), (s, 0, 0), 0.009)
    for y, z in [(-0.138, 0.59), (0.101, 0.653), (0.555, 0.577)]:
        box((0, y, z), (0.36, 0.067, 0.064), "slate", 0.011)
    _pad((0, -0.059, 0.712), 0.443, 0.329, radians(13), 0.085)
    _pad((0, 0.316, 0.709), 0.404, 0.410, -radians(11), 0.082)
    _pad((0, 0.609, 0.652), 0.305, 0.164, -radians(11), 0.080)
    _drive(py, pz)
    with part("curl_arm", (0.395, py, pz)):
        # Boxed articulated crank and telescopic lower leg adjustment.
        prism(
            [
                (py + 0.027, pz + 0.041),
                (py + 0.026, pz - 0.039),
                (-0.458, 0.594),
                (-0.524, 0.607),
                (-0.525, 0.677),
                (-0.445, 0.67),
            ],
            0.05,
            "frame",
            0.006,
            x=0.395,
        )
        beam((0.395, -0.492, 0.64), (0.395, -0.648, 0.723), 0.039, 0.051, "silver", 0.005)
        for i in range(3):
            disc((0.415, -0.548 - 0.025 * i, 0.67 + 0.0129 * i), _X, 0.005, 0.003, "rubber", 12)
        disc((0.395, -0.648, 0.723), _X, 0.054, 0.049, "frame", 24, 0.005)
        _button((0.420, -0.356, 0.654), _X, 0.017)
        _button((0.420, -0.494, 0.644), _X, 0.020)
        _roller(-0.648, 0.723)
        beam((-0.367, py, pz), (-0.367, -0.648, 0.723), 0.034, 0.049, "frame", 0.006)
        cyl((-0.385, -0.648, 0.723), (-0.267, -0.648, 0.723), 0.026, "silver", 18, 0.002)
        bolt((-0.384, -0.648, 0.723), (-1, 0, 0), 0.012)


ASSETS["leg-curl"] = dict(
    name="俯卧腿弯举机",
    build=build_leg_curl,
    angle=126,
    elevation=21,
    refs=[
        (
            "Life Fitness · Insignia Series Leg Curl",
            "https://www.lifefitness.com/en-us/catalog/strength-training/selectorized/insignia-series-leg-curl",
        )
    ],
    note="curl_arm 以膝关节侧方的 X 轴为中心抬起踝垫。导杆、配重塔和绳索是静态示意。",
)
