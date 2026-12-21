"""Original selectorized strength stations. Dimensions in metres, Z up."""

from kit import *

_X = (1, 0, 0)
_Y = (0, 1, 0)
_Z = (0, 0, 1)
_FRONT = (0, -1, 0)
_SIDES = (-1, 1)


def _shoe(x, y, w=0.14, d=0.17):
    box((x, y, 0.018), (w, d, 0.036), "rubber", 0.011)
    box((x, y, 0.038), (w * 0.88, d * 0.90, 0.013), "slate", 0.005)
    for s in _SIDES:
        bolt((x, y + s * d * 0.36, 0.0445), _Z, 0.007)


def _post(a, b, size=0.076):
    beam(a, b, size, size * 1.16, "frame", 0.012)


def _pillow(c, w, d, h):
    x, y, z = c
    box((x, y, z - h * 0.48), (w * 0.93, d * 0.95, 0.022), "rubber", 0.010)
    box((x, y, z), (w, d, h), "pad", min(h * 0.40, 0.033))
    box((x, y, z - h * 0.12), (w + 0.002, d + 0.002, 0.007), "edge", 0.003)


def _selector(x, y, z):
    # Captive stop with an orange finger pull.
    cyl((x, y + 0.012, z), (x, y - 0.034, z), 0.007, "chrome", 12)
    disc((x, y - 0.011, z), _Y, 0.014, 0.012, "rubber", 16)
    disc((x, y - 0.033, z), _Y, 0.018, 0.024, "orange", 20, 0.004)
    disc((x, y - 0.045, z), _Y, 0.008, 0.002, "frame", 12)


def _stack(x, y, top, name, plates=17):
    """Two stainless guide rails and a split, pin-selected block."""
    z0 = 0.163
    pitch = 0.034
    head = z0 + plates * pitch + 0.025
    for s in _SIDES:
        xx = x + 0.090 * s
        cyl((xx, y, 0.092), (xx, y, top), 0.0125, "chrome", 16)
        disc((xx, y, 0.136), _Z, 0.029, 0.052, "rubber", 16, 0.005)
        disc((xx, y, top - 0.022), _Z, 0.020, 0.042, "slate", 16)

    def plate(i):
        z = z0 + (i + 0.5) * pitch
        box((x, y, z), (0.294, 0.103, 0.031), "slate", 0.004)
        # Mark every fifth slot with a position index and a long orange dash.
        disc((x, y - 0.052, z), _Y, 0.008, 0.002, "rubber", 12)
        index = plates - i
        box(
            (x - 0.105, y - 0.052, z),
            (0.020 if index % 5 == 0 else 0.011, 0.002, 0.004),
            "orange" if index % 5 == 0 else "edge",
            0,
        )
        if index % 5 == 0 or index == 1:
            label(str(index).zfill(2), (x - 0.064, y - 0.0519, z), _FRONT, _Z, 0.010, "white")

    pick = plates - 6
    for i in range(pick):
        plate(i)
    with part(name, (x, y, z0 + pick * pitch)):
        for i in range(pick, plates):
            plate(i)
        _selector(x, y - 0.052, z0 + (pick + 0.5) * pitch)
        box((x, y, head), (0.297, 0.11, 0.048), "frame", 0.007)
        box((x, y - 0.056, head), (0.122, 0.004, 0.018), "slate", 0.002)
        box((x, y - 0.059, head), (0.083, 0.002, 0.004), "orange", 0.0006)
        for s in _SIDES:
            disc((x + 0.09 * s, y, head + 0.028), _Z, 0.021, 0.012, "silver", 16, 0.002)
        disc((x, y, head + 0.031), _Z, 0.029, 0.016, "slate", 16, 0.003)
        disc((x, y, head + 0.042), _Z, 0.019, 0.016, "chrome", 12)
    return head


def _tower(x, y, h, name, plates=17):
    """Open selector face, side trim, back shell and integral top bridge."""
    span = 0.193
    for s in _SIDES:
        xx = x + s * span
        box((xx, y, h / 2 + 0.02), (0.068, 0.153, h - 0.085), "frame", 0.015)
        box((xx, y - 0.078, h / 2 + 0.033), (0.031, 0.008, h - 0.225), "slate", 0.004)
        box((xx, y - 0.082, h - 0.18), (0.031, 0.004, 0.062), "orange", 0.002)
        box((xx + s * 0.034, y, h * 0.52), (0.003, 0.084, h * 0.79), "slate", 0.001)
        for z in [0.164, h - 0.132]:
            bolt((xx + s * 0.036, y, z), (s, 0, 0), 0.010)
    box((x, y + 0.081, h * 0.5), (0.366, 0.020, h - 0.139), "frame", 0.009)
    box((x, y, 0.077), (0.441, 0.173, 0.071), "frame", 0.016)
    box((x, y - 0.081, 0.113), (0.340, 0.019, 0.033), "rubber", 0.005)
    box((x, y, h - 0.073), (0.456, 0.170, 0.137), "frame", 0.026)
    box((x, y - 0.085, h - 0.103), (0.335, 0.007, 0.008), "slate", 0.003)
    box((x, y - 0.087, h - 0.105), (0.114, 0.005, 0.006), "orange", 0.002)
    # An upper floating shield leaves the lower plates accessible from the front.
    length = 0.268 if h > 1.72 else 0.139
    box((x, y - 0.056, h - 0.118 - length * 0.5), (0.338, 0.037, length), "slate", 0.014)
    box((x, y - 0.077, h - 0.145 - length * 0.36), (0.182, 0.010, 0.082), "rubber", 0.005)
    for i in range(5):
        box(
            (x + (i - 2) * 0.024, y - 0.083, h - 0.145 - length * 0.36),
            (0.010, 0.004, 0.039),
            "slate",
            0.0015,
        )
    if length > 0.18:
        for i in range(3):
            box((x, y - 0.076, h - 0.32 - 0.015 * i), (0.240, 0.005, 0.007), "frame", 0.002)
    return _stack(x, y, h - 0.105, name, plates)


def _pulley(x, y, z, r=0.050, case=False):
    """Grooved cable sheave, axle, side guards and socket caps, X axis."""
    disc((x, y, z), _X, r - 0.001, 0.024, "rubber", 24, 0.002)
    for s in _SIDES:
        disc((x + 0.013 * s, y, z), _X, r + 0.004, 0.004, "slate", 24)
        disc((x + 0.016 * s, y, z), _X, r * 0.53, 0.007, "frame", 16)
        if case:
            disc((x + s * 0.024, y, z), _X, r + 0.010, 0.010, "frame", 24, 0.002)
        disc((x + 0.026 * s, y, z), _X, 0.016, 0.018, "silver", 12)
        bolt((x + 0.035 * s, y, z), (s, 0, 0), 0.009)


def _lead(x, points):
    tube([(x, y, z) for y, z in points], 0.0038, "rubber", 0, 8)


def _curve(y, z, r, start, end):
    return [
        (
            y + r * cos(radians(start + (end - start) * i / 10)),
            z + r * sin(radians(start + (end - start) * i / 10)),
        )
        for i in range(11)
    ]


def _handle(a, b, r=0.021):
    v = (Vector(b) - Vector(a)).normalized()
    cyl(a, b, r, "rubber", 16, 0.002)
    for q, d in [(Vector(a), 1), (Vector(b), -1)]:
        disc(q, v, r + 0.002, 0.009, "silver", 16, 0.0015)
        disc(q + v * d * 0.010, v, r + 0.0006, 0.004, "orange", 16)


def _high_grip(y, z):
    # Free shoulder-width close grip plus two angled wide grips.
    with part("lat_bar", (0, y, z + 0.064)):
        tube(
            [(-0.57, y, z - 0.090), (-0.327, y, z), (0.327, y, z), (0.57, y, z - 0.090)],
            0.016,
            "silver",
            0.044,
            16,
        )
        disc((0, y, z), _X, 0.026, 0.102, "slate", 20, 0.004)
        ring((0, y, z + 0.036), _Y, 0.020, 0.010, 0.013, "chrome", 16)
        for s in _SIDES:
            _handle((s * 0.344, y, z - 0.0063), (s * 0.565, y, z - 0.088), 0.021)
            _handle((s * 0.142, y, z), (s * 0.300, y, z), 0.019)
            disc((s * 0.577, y, z - 0.0925), (s, 0, -0.37), 0.025, 0.017, "rubber", 16, 0.003)
        torus((0, y, z + 0.061), _X, 0.018, 0.0045, "silver", 16, 6)
        disc((0, y, z + 0.087), _Z, 0.010, 0.026, "chrome", 16)
        ball((0, y, z + 0.114), 0.024, "rubber", 16)


def build_lat_pulldown():
    # A travelling stack sheave joins both cable outlets. Either handle
    # can draw cable while the other's ball stop stays seated.
    _post((0, -0.911, 0.078), (0, 0.694, 0.078), 0.075)
    for y, w in [(-0.891, 0.320), (0.686, 0.376)]:
        _post((-w, y, 0.08), (w, y, 0.08), 0.078)
        for s in _SIDES:
            _shoe(s * (w - 0.048), y, 0.150, 0.182)
            box((s * w, y, 0.079), (0.015, 0.10, 0.086), "rubber", 0.006)
    head = _tower(0, 0.736, 2.16, "selector", 19)
    # Behind the high-pulley bridge a triangular twin-rail cantilever
    # transmits vertical load to the upright without crossing the cable.
    for s in _SIDES:
        x = 0.049 * s
        beam((x, -0.192, 2.074), (x, 0.852, 2.074), 0.036, 0.118, "frame", 0.012)
        beam((x, 0.615, 1.745), (x, 0.307, 2.041), 0.042, 0.057, "slate", 0.007)
        box((x, 0.623, 1.801), (0.052, 0.149, 0.119), "frame", 0.009)
        bolt((s * 0.075, 0.589, 1.817), (s, 0, 0), 0.009)
        for y in [-0.18, 0.624, 0.848]:
            bolt((s * 0.068, y, 2.074), (s, 0, 0), 0.011)
        box((s * 0.067, 0.103, 2.074), (0.003, 0.240, 0.018), "slate", 0.0014)
        box((s * 0.069, 0.012, 2.074), (0.002, 0.056, 0.018), "orange", 0.0007)
    box((0, 0.651, 1.787), (0.370, 0.046, 0.092), "frame", 0.007)
    box((0, -0.222, 2.093), (0.136, 0.066, 0.090), "slate", 0.014)
    for y, z in [
        (-0.18, 2.074),
        (0.624, 2.074),
        (0.848, 2.074),
        (0.848, 0.180),
        (0.306, 0.180),
        (0.194, 0.347),
    ]:
        _pulley(0, y, z, 0.056, True)
    for s in _SIDES:
        x = 0.035 * s
        beam((x, 0.677, 0.093), (x, 0.848, 0.183), 0.021, 0.059, "frame")
        beam((x, 0.306, 0.089), (x, 0.306, 0.180), 0.021, 0.059, "frame")
        beam((x, 0.260, 0.092), (x, 0.194, 0.347), 0.019, 0.062, "frame")
    lift = head + 0.115
    with part("leader_sheave", (0, 0.736, lift)):
        _pulley(0, 0.736, lift, 0.056, True)
        for s in _SIDES:
            beam((0.023 * s, 0.736, head + 0.035), (0.023 * s, 0.736, lift), 0.010, 0.044, "slate", 0.003)
    _lead(
        0,
        [(-0.236, 1.948)]
        + _curve(-0.18, 2.074, 0.056, 180, 90)
        + _curve(0.624, 2.074, 0.056, 90, 0)
        + _curve(0.736, lift, 0.056, 180, 360)
        + _curve(0.848, 2.074, 0.056, 180, 0)
        + _curve(0.848, 0.180, 0.056, 0, -90)
        + _curve(0.306, 0.180, 0.056, -90, -180)
        + _curve(0.194, 0.347, 0.056, 0, 90)
        + [(0.084, 0.403)],
    )
    _high_grip(-0.236, 1.843)
    # Long low-row seat and a forward telescoping thigh hold-down.
    for y in (-0.793, -0.313):
        _post((0, y, 0.068), (0, y, 0.419), 0.071)
        box((0, y, 0.386), (0.198, 0.104, 0.025), "slate", 0.008)
        for s in _SIDES:
            bolt((s * 0.036, y, 0.145), (s, 0, 0), 0.009)
    beam((0, -0.918, 0.407), (0, -0.185, 0.407), 0.158, 0.040, "frame", 0.008)
    _pillow((0, -0.556, 0.459), 0.321, 0.796, 0.084)
    for s in _SIDES:
        box((0.155 * s, -0.551, 0.438), (0.009, 0.682, 0.014), "edge", 0.004)
    box((0, -0.113, 0.258), (0.077, 0.077, 0.34), "frame", 0.009)
    box((0, -0.113, 0.429), (0.092, 0.093, 0.038), "slate", 0.006)
    _selector(0, -0.152, 0.401)
    with part("thigh_support", (0, -0.113, 0.438)):
        box((0, -0.113, 0.546), (0.052, 0.052, 0.244), "silver", 0.006)
        for i in range(4):
            disc((0, -0.140, 0.469 + i * 0.035), _Y, 0.006, 0.002, "rubber", 12)
        cyl((-0.314, -0.113, 0.662), (0.314, -0.113, 0.662), 0.018, "chrome", 16)
        for s in _SIDES:
            disc((0.177 * s, -0.113, 0.662), _X, 0.083, 0.244, "pad", 28, 0.013)
            for j in [0.067, 0.287]:
                disc((j * s, -0.113, 0.662), _X, 0.084, 0.005, "edge", 24)
            disc((0.303 * s, -0.113, 0.662), _X, 0.057, 0.011, "rubber", 20, 0.003)
            bolt((0.314 * s, -0.113, 0.662), (s, 0, 0), 0.012)
    # Non-slip, angled foot supports at the low outlet.
    _post((-0.309, 0.166, 0.133), (0.309, 0.166, 0.133), 0.057)
    tilt = radians(-24)
    for s in _SIDES:
        cx = s * 0.229
        beam((cx, 0.166, 0.128), (cx, 0.231, 0.265), 0.081, 0.062, "slate", 0.007)
        box((cx, 0.181, 0.240), (0.175, 0.040, 0.274), "slate", 0.012, (tilt, 0, 0))
        box((cx, 0.160, 0.249), (0.154, 0.016, 0.252), "rubber", 0.007, (tilt, 0, 0))
        for i in range(7):
            a = (i - 3) * 0.030
            box(
                (cx, 0.151 - a * sin(tilt), 0.253 + a * cos(tilt)),
                (0.137, 0.008, 0.008),
                "edge",
                0.002,
                (tilt, 0, 0),
            )
    with part("row_handle", (0, 0.081, 0.403)):
        ball((0, 0.084, 0.403), 0.023, "rubber", 14)
        torus((0, 0.048, 0.403), _X, 0.018, 0.0045, "silver", 16, 6)
        for s in _SIDES:
            tube(
                [(0, 0.035, 0.406), (0.109 * s, 0.010, 0.407), (0.109 * s, -0.007, 0.249), (0, 0.029, 0.284)],
                0.013,
                "silver",
                0.028,
                12,
            )
            _handle((s * 0.109, 0.006, 0.374), (s * 0.109, -0.004, 0.273), 0.018)


def _idler(x, y, z, r=0.043):
    """A guided sheave between stamped-steel cheeks."""
    disc((x, y, z), _X, r, 0.021, "rubber", 18)
    for s in _SIDES:
        disc((x + s * 0.014, y, z), _X, r + 0.004, 0.007, "slate", 18)
        disc((x + s * 0.020, y, z), _X, 0.014, 0.007, "chrome", 12)
        disc((x + s * 0.026, y, z), _X, 0.009, 0.007, "dark", 6)


def _dring(x, y, z, name):
    # Snap hook through the D-handle eye. Grip spins around the pin.
    with part(name, (x, y, z)):
        ball((x, y, z), 0.022, "rubber", 12)
        disc((x, y, z - 0.029), _Z, 0.008, 0.024, "chrome", 12)
        torus((x, y, z - 0.052), _X, 0.018, 0.004, "silver", 14, 5)
        ring((x, y, z - 0.078), _Y, 0.017, 0.010, 0.008, "chrome", 16)
        tube(
            [
                (x, y, z - 0.087),
                (x - 0.095, y, z - 0.130),
                (x - 0.095, y, z - 0.205),
                (x + 0.095, y, z - 0.205),
                (x + 0.095, y, z - 0.130),
                (x, y, z - 0.087),
            ],
            0.010,
            "silver",
            0.022,
            12,
        )
        _handle((x - 0.071, y, z - 0.205), (x + 0.071, y, z - 0.205), 0.019)
        for s in _SIDES:
            bolt((x + s * 0.104, y, z - 0.205), (s, 0, 0), 0.009)


def _slider(x, y, z, s, name):
    # Travelling carriage, vertical swivel shaft and two guide wheels.
    rail = x + s * 0.084
    with part(name, (rail, y, z)):
        box((rail, y, z), (0.111, 0.122, 0.194), "frame", 0.015)
        for offset in [-0.083, 0.083]:
            box((rail, y, z + offset), (0.113, 0.123, 0.018), "slate", 0.004)
        box((rail, y - 0.062, z), (0.049, 0.009, 0.081), "dark", 0.004)
        _selector(rail, y - 0.063, z)
        for a in [-0.05, 0.05]:
            bolt((rail + s * 0.056, y, z + a), (s, 0, 0), 0.009)
        # Swivel pin and a cheek bridge straddling the two pulleys.
        box((x + s * 0.043, y - 0.069, z), (0.083, 0.046, 0.080), "frame", 0.007)
        cyl((x, y - 0.072, z - 0.079), (x, y - 0.072, z + 0.079), 0.019, "chrome", 12)
        for a in [-0.064, 0.064]:
            disc((x, y - 0.072, z + a), _Z, 0.022, 0.016, "slate", 14)
        for a in _SIDES:
            px = x + a * 0.032
            prism(
                [
                    (y - 0.070, z + 0.060),
                    (y - 0.168, z + 0.107),
                    (y - 0.226, z + 0.084),
                    (y - 0.232, z - 0.071),
                    (y - 0.170, z - 0.108),
                    (y - 0.070, z - 0.060),
                ],
                0.012,
                "frame",
                0.005,
                px,
            )
            for d in [-0.048, 0.048]:
                bolt((x + a * 0.038, y - 0.170, z + d), (a, 0, 0), 0.010)
            box((x + a * 0.039, y - 0.111, z), (0.003, 0.021, 0.071), "orange", 0.001)
        for d in [-0.048, 0.048]:
            _idler(x, y - 0.170, z + d, 0.043)
        disc((x, y - 0.226, z), _Y, 0.017, 0.032, "silver", 14)
        disc((x, y - 0.239, z), _Y, 0.021, 0.012, "rubber", 16)
        # Counterbalancing end fastens to the underside of the carriage.
        box((x + s * 0.022, y - 0.046, z - 0.070), (0.054, 0.040, 0.034), "slate", 0.005)
        disc((x, y - 0.046, z - 0.098), _Z, 0.011, 0.034, "silver", 12)


def build_functional_trainer():
    # Uprights sit just outside the two weight stacks. Each has 32 detents.
    y = -0.268
    upper = 1.939
    for sign in _SIDES:
        token = "L" if sign < 0 else "R"
        x = 0.526 * sign
        guide = x + sign * 0.084
        _shoe(guide, -0.430, 0.155, 0.182)
        _shoe(guide, 0.407, 0.155, 0.182)
        beam((guide, -0.496, 0.077), (guide, 0.474, 0.077), 0.111, 0.071, "frame", 0.011)
        box((guide, -0.498, 0.078), (0.109, 0.017, 0.070), "rubber", 0.007)
        # Border welds and an inclined rear brace tie the station to each foot.
        beam((guide, 0.425, 0.091), (x, 0.238, 0.355), 0.053, 0.068, "frame", 0.008)
        box((x, 0.253, 0.075), (0.410, 0.119, 0.071), "frame", 0.011)
        head = _tower(x, 0.217, 1.996, "plates_" + token, 16)
        box((guide, y, 1.004), (0.069, 0.074, 1.833), "silver", 0.006)
        box((guide, y + 0.038, 1.004), (0.059, 0.009, 1.818), "slate", 0.003)
        box((guide, y, 0.148), (0.092, 0.100, 0.104), "frame", 0.010)
        box((guide, y, 1.887), (0.092, 0.100, 0.106), "frame", 0.010)
        for i in range(32):
            z = 0.230 + 0.051 * i
            disc((guide, y - 0.0377, z), _Y, 0.009, 0.002, "dark", 12)
            if (i + 1) % 4 == 0:
                box((guide + 0.020 * sign, y - 0.0377, z), (0.010, 0.0018, 0.003), "slate", 0)
        for h in [0.153, 1.878]:
            bolt((guide, y - 0.051, h), _FRONT, 0.011)
        # Two upper stringers and a base carrier enclose the cable return.
        for d in _SIDES:
            beam(
                (x + 0.030 * d, y - 0.095, upper), (x + 0.030 * d, 0.317, upper), 0.014, 0.102, "frame", 0.005
            )
            beam(
                (x + 0.030 * d, y - 0.021, 0.135), (x + 0.030 * d, 0.430, 0.135), 0.015, 0.064, "frame", 0.005
            )
        box((guide, -0.041, upper), (0.088, 0.651, 0.108), "frame", 0.009)
        box((guide, -0.369, upper), (0.090, 0.016, 0.096), "slate", 0.006)
        box((guide, -0.378, upper), (0.058, 0.003, 0.009), "orange", 0.001)
        for pos in [-0.300, -0.036, 0.205]:
            bolt((guide + 0.045 * sign, pos, upper), (sign, 0, 0), 0.010)
        # Foot return, rear transfer, stack sheave, forward return, swivel wheel.
        z = 0.230 + 0.051 * (22 if sign < 0 else 16)
        _slider(x, y, z, sign, "carriage_" + token)
        _dring(x, y - 0.267, z, "stirrup_" + token)
        rear = 0.217
        radius = 0.043
        height = head + 0.099
        with part("travel_" + token, (x, rear, height)):
            _idler(x, rear, height)
            for d in _SIDES:
                box((x + 0.022 * d, rear, head + 0.067), (0.009, 0.040, 0.079), "slate", 0.003)
        # Constant-length routing: raising a trolley pays out the same length
        # into the lower span that it takes up at the upper span.
        a = y - 0.046 + radius
        b = rear + 2 * radius
        c = rear + 2 * radius
        e = rear - 2 * radius
        front = y - 0.170 + 2 * radius
        for py, pz in [(a, 0.148), (b, 0.148), (c, upper), (e, upper), (front, upper)]:
            _idler(x, py, pz)
        # Cable leaves the lower edge of the upper outlet pulley.
        _lead(
            x,
            [(y - 0.046, z - 0.104)]
            + _curve(a, 0.148, radius, 180, 270)
            + _curve(b, 0.148, radius, 270, 360)
            + _curve(c, upper, radius, 0, 180)
            + _curve(rear, height, radius, 0, -180)
            + _curve(e, upper, radius, 0, 90)
            + _curve(front, upper, radius, 90, 180)
            + _curve(y - 0.170, z + 0.048, radius, 0, -90)
            + [(y - 0.267, z)],
        )
    # Lower and upper cross members connect both sides into one structure.
    _post((-0.612, 0.279, 0.079), (0.612, 0.279, 0.079), 0.079)
    box((0, 0.250, 1.778), (1.002, 0.084, 0.088), "frame", 0.010)
    box((0, 0.250, 0.370), (1.002, 0.084, 0.088), "frame", 0.010)
    # Rear tool-storage plate with slotted mounts and two attachment hooks.
    box((0, 0.218, 1.074), (0.486, 0.029, 1.397), "frame", 0.012)
    for s in _SIDES:
        box((0.238 * s, 0.196, 1.070), (0.020, 0.027, 1.418), "slate", 0.005)
        for h in [0.421, 1.727]:
            bolt((0.238 * s, 0.181, h), _FRONT, 0.008)
    for i in range(10):
        for j in range(-2, 3):
            box((j * 0.076, 0.202, 1.667 - i * 0.056), (0.052, 0.004, 0.012), "dark", 0)
    for s in _SIDES:
        x = 0.138 * s
        box((x, 0.197, 1.111), (0.072, 0.016, 0.090), "slate", 0.005)
        tube([(x, 0.196, 1.124), (x, 0.100, 1.124), (x, 0.098, 1.161)], 0.010, "silver", 0.017, 10)
        disc((x, 0.098, 1.163), _Z, 0.013, 0.019, "rubber", 12)
    # Stored rope attachment and two flared triceps stops.
    torus((-0.138, 0.126, 1.113), _Y, 0.024, 0.005, "silver", 16, 6)
    disc((-0.138, 0.126, 1.078), _Z, 0.021, 0.029, "slate", 14)
    for s in _SIDES:
        end = -0.138 + s * 0.048
        tube(
            [(-0.138 + s * 0.008, 0.126, 1.072), (-0.138 + s * 0.023, 0.126, 0.968), (end, 0.118, 0.763)],
            0.013,
            "rubber",
            0.024,
            10,
        )
        disc((end, 0.118, 0.760), _Z, 0.026, 0.045, "rubber", 16, 0.007)
        disc((end, 0.118, 0.768), _Z, 0.027, 0.006, "orange", 14)
    # Shallow offset pull-up bar with neutral grips and outward knurled handles.
    box((0, -0.197, upper), (1.198, 0.103, 0.105), "frame", 0.014)
    box((0, -0.252, upper), (0.328, 0.007, 0.043), "slate", 0.003)
    box((0, -0.256, upper), (0.178, 0.003, 0.010), "orange", 0.001)
    tube(
        [(-0.554, -0.441, 1.945), (-0.347, -0.441, 2.039), (0.347, -0.441, 2.039), (0.554, -0.441, 1.945)],
        0.017,
        "silver",
        0.034,
        16,
    )
    for s in _SIDES:
        x = 0.258 * s
        tube([(x, -0.186, 1.927), (x, -0.264, 2.039), (x, -0.441, 2.039)], 0.020, "frame", 0.027, 14)
        _handle((x, -0.294, 2.039), (x, -0.415, 2.039), 0.022)
        _handle((s * 0.073, -0.441, 2.039), (s * 0.213, -0.441, 2.039), 0.021)
        _handle((s * 0.374, -0.441, 2.0267), (s * 0.554, -0.441, 1.945), 0.022)


def _press_lever(sign):
    """Press arm with low shaft, twin bearings, quadrant and dual grips."""
    s = sign
    pivot = (s * 0.421, -0.356, 0.224)
    xp, yp, zp = pivot
    # Static fork rises from the side rail, flanking the pivot drum.
    for cx in [0.351, 0.476]:
        prism(
            [
                (-0.455, 0.092),
                (-0.287, 0.092),
                (-0.296, 0.226),
                (-0.324, 0.263),
                (-0.388, 0.263),
                (-0.416, 0.229),
            ],
            0.019,
            "slate",
            0.008,
            x=cx * s,
        )
        disc((s * cx, yp, zp), _X, 0.048, 0.025, "frame", 24, 0.004)
    cyl((s * 0.286, yp, zp), (s * 0.492, yp, zp), 0.021, "chrome", 16)
    disc((s * 0.493, yp, zp), _X, 0.031, 0.014, "slate", 20, 0.003)
    bolt((s * 0.500, yp, zp), (s, 0, 0), 0.013)
    name = "press_arm_L" if s < 0 else "press_arm_R"
    with part(name, pivot):
        # Differential cable rides a grooved cam on the inside of each lever.
        disc((s * 0.310, yp, zp), _X, 0.105, 0.035, "frame", 28, 0.005)
        for j in [0.293, 0.327]:
            disc((s * j, yp, zp), _X, 0.111, 0.005, "slate", 28)
        disc((s * 0.286, yp, zp), _X, 0.053, 0.012, "rubber", 20, 0.003)
        bolt((s * 0.28, yp, zp), (-s, 0, 0), 0.014)
        disc((xp, yp, zp), _X, 0.062, 0.096, "frame", 28, 0.008)
        disc((s * 0.463, yp, zp), _X, 0.064, 0.006, "orange", 24)
        # Angular taper transitions into a rounded return at grip height.
        prism(
            [
                (-0.403, 0.204),
                (-0.312, 0.212),
                (-0.107, 0.685),
                (-0.086, 0.739),
                (-0.084, 0.940),
                (-0.150, 0.945),
                (-0.164, 0.756),
                (-0.180, 0.705),
            ],
            0.073,
            "frame",
            0.015,
            x=xp,
        )
        beam((s * 0.458, -0.331, 0.328), (s * 0.458, -0.173, 0.700), 0.004, 0.027, "slate", 0.0018)
        beam((s * 0.461, -0.206, 0.623), (s * 0.461, -0.174, 0.699), 0.003, 0.020, "orange", 0.0014)
        for cy, cz in [(-0.321, 0.308), (-0.141, 0.749)]:
            bolt((s * 0.4575, cy, cz), (s, 0, 0), 0.009)
        disc((xp, -0.122, 0.937), _X, 0.044, 0.083, "slate", 24, 0.005)
        bolt((s * 0.463, -0.122, 0.937), (s, 0, 0), 0.011)
        # Horizontal pronated handle plus a vertical neutral handle.
        tube(
            [
                (xp, -0.122, 0.94),
                (xp, -0.125, 1.003),
                (xp, -0.247, 1.004),
                (s * 0.243, -0.247, 1.004),
                (s * 0.213, -0.243, 0.974),
                (s * 0.213, -0.236, 0.806),
            ],
            0.016,
            "chrome",
            0.033,
            16,
        )
        _handle((s * 0.264, -0.247, 1.004), (s * 0.386, -0.247, 1.004), 0.022)
        _handle((s * 0.213, -0.242, 0.947), (s * 0.213, -0.236, 0.817), 0.022)
        disc((s * 0.213, -0.236, 0.805), _Z, 0.024, 0.014, "rubber", 16, 0.003)
        cyl((xp, -0.13, 0.883), (xp, -0.204, 0.970), 0.013, "slate", 14)
    _lead(0.310 * s, [(0.304, 0.329)] + _curve(yp, zp, 0.105, 90, 198))
    # Adjustable travel stop lever just forward of the axis.
    beam((xp, -0.437, 0.099), (xp, -0.475, 0.181), 0.068, 0.043, "slate")
    disc((xp, -0.472, 0.194), (0, 0.9, 0.32), 0.025, 0.026, "rubber", 14, 0.003)


def build_chest_press():
    tx = -0.744
    ty = 0.164
    for s in _SIDES:
        x = s * 0.416
        for y in [-0.481, 0.322]:
            _shoe(x, y, 0.172, 0.164)
        box((x, -0.078, 0.079), (0.144, 0.917, 0.080), "frame", 0.019)
        box((x, -0.537, 0.080), (0.136, 0.015, 0.072), "rubber", 0.005)
        _press_lever(s)
    # Selector stack and cam transmission housing.
    _shoe(tx, -0.055, 0.372, 0.142)
    _shoe(tx, 0.322, 0.372, 0.142)
    box((tx, 0.120, 0.080), (0.312, 0.486, 0.077), "frame", 0.013)
    head = _tower(tx, ty, 1.490, "weights", 20)
    box((-0.162, 0.299, 0.080), (1.18, 0.119, 0.080), "frame", 0.013)
    box((0, -0.280, 0.080), (0.842, 0.108, 0.077), "frame", 0.013)
    box((0, -0.011, 0.093), (0.126, 0.635, 0.088), "frame", 0.012)
    # Bridge to the head of the backrest. Under the shell the cable
    # goes around the top sheave and down to a rear equalizing drum.
    beam((tx + 0.160, ty, 1.173), (0.017, 0.266, 1.173), 0.090, 0.092, "frame", 0.012)
    beam((tx + 0.204, ty, 0.939), (tx + 0.455, 0.212, 1.171), 0.051, 0.063, "slate", 0.008)
    for z in [1.139, 1.207]:
        bolt((tx + 0.274, 0.133, z), _FRONT, 0.008)
    _idler(tx, ty + 0.052, 1.412, 0.052)
    _lead(tx, [(ty, head + 0.037)] + _curve(ty + 0.052, 1.412, 0.052, 180, 0) + [(ty + 0.104, 0.375)])
    box((-0.197, 0.304, 0.318), (1.182, 0.108, 0.130), "frame", 0.019)
    for px in [tx, 0.310, -0.310]:
        box((px, 0.302, 0.210), (0.082, 0.088, 0.220), "frame", 0.009)
        disc((px, 0.305, 0.329), _Z, 0.061, 0.086, "slate", 24, 0.004)
        bolt((px, 0.305, 0.373), _Z, 0.011)
    box((-0.430, 0.303, 0.388), (0.425, 0.068, 0.010), "slate", 0.003)
    # Rear cable shield couples the upper sheave to the stack.
    box((tx, 0.276, 1.403), (0.083, 0.113, 0.128), "frame", 0.011)
    # Counter and setup display mounted on the tower shoulder.
    box((tx, ty - 0.085, 1.383), (0.260, 0.026, 0.136), "frame", 0.013)
    box((tx, ty - 0.099, 1.388), (0.225, 0.007, 0.097), "screen", 0.003)
    label("08", (tx - 0.049, ty - 0.103, 1.398), _FRONT, _Z, 0.039, "digit")
    label("REPS", (tx - 0.049, ty - 0.103, 1.357), _FRONT, _Z, 0.010, "white")
    for i in range(6):
        box(
            (tx + 0.019 + i * 0.013, ty - 0.104, 1.387),
            (0.008, 0.002, 0.012 + i * 0.005),
            "orange" if i < 4 else "edge",
            0,
        )
    # 12 degree reclining backrest with segmented top cushion and piping.
    angle = radians(-12)

    def back(y, z):
        return (0, 0.034 + y * cos(angle) - z * sin(angle), 0.46 + y * sin(angle) + z * cos(angle))

    beam((0, 0.292, 0.106), back(0.110, 0.184), 0.096, 0.105, "frame", 0.011)
    beam(back(0.110, 0.040), back(0.110, 0.848), 0.096, 0.095, "frame", 0.013)
    for h, w, d in [(0.292, 0.328, 0.517), (0.700, 0.248, 0.267)]:
        box(back(0.042, h), (w - 0.020, 0.052, d - 0.042), "frame", 0.023, (angle, 0, 0))
        box(back(0.012, h), (w, 0.066, d), "edge", 0.030, (angle, 0, 0))
        box(back(-0.007, h), (w - 0.003, 0.088, d - 0.002), "pad", 0.041, (angle, 0, 0))
        for dz in [-0.063, 0.063]:
            _, cy, cz = back(0.112, h + dz)
            bolt((0.048, cy, cz), _X, 0.010)
    # Telescoping seat, gas spring, numbered adjustment strip.
    box((0, -0.232, 0.219), (0.128, 0.140, 0.240), "frame", 0.016)
    box((0, -0.232, 0.330), (0.136, 0.149, 0.036), "slate", 0.008)
    _selector(0, -0.303, 0.299)
    with part("seat_carriage", (0, -0.232, 0.337)):
        box((0, -0.232, 0.385), (0.087, 0.088, 0.144), "silver", 0.009)
        for j in range(3):
            disc((0, -0.277, 0.36 + j * 0.024), _Y, 0.006, 0.003, "dark", 12)
        box((0, -0.215, 0.437), (0.232, 0.273, 0.036), "frame", 0.012)
        _pillow((0, -0.221, 0.490), 0.354, 0.407, 0.088)
        tube(
            [(-0.101, -0.259, 0.427), (-0.163, -0.260, 0.406), (-0.157, -0.392, 0.407)],
            0.010,
            "slate",
            0.018,
            12,
        )
        cyl((-0.160, -0.312, 0.407), (-0.157, -0.408, 0.407), 0.015, "orange", 14, 0.003)
    disc((0, 0.183, 0.278), _X, 0.054, 0.136, "slate", 20, 0.006)
    beam((0, 0.183, 0.278), (0, 0.183, 0.137), 0.070, 0.067, "frame", 0.009)
    # A small knurled front step braces taller lifters during setup.
    for s in _SIDES:
        box((s * 0.212, -0.280, 0.127), (0.112, 0.091, 0.018), "rubber", 0.006)
        for j in [-1, 0, 1]:
            box((s * 0.212, -0.280 + 0.02 * j, 0.137), (0.095, 0.008, 0.004), "edge", 0.002)


ASSETS = {
    "lat-pulldown": dict(
        name="高位下拉与低位划船机",
        build=build_lat_pulldown,
        angle=38,
        elevation=17,
        refs=[
            (
                "Life Fitness · Axiom Series Lat Pulldown/Low Row",
                "https://www.lifefitness.com/en-us/catalog/strength-training/selectorized/axiom-series-lat-pulldown-low-row",
            )
        ],
        note="上拉杆、低位手柄、压腿垫与配重组均可单独调整。拉索为静态示意，调整配重时需同步移动导轮。",
    ),
    "functional-trainer": dict(
        name="双滑轮龙门架",
        build=build_functional_trainer,
        angle=24,
        elevation=16,
        refs=[
            (
                "REP Fitness · Arcadia Functional Trainer",
                "https://repfitness.com/products/arcadia-functional-trainer",
            )
        ],
        note="左右滑座、拉环、动滑轮与配重分别成组。滑座沿竖轨调节，缆绳为静态示意。",
    ),
    "chest-press": dict(
        name="坐姿推胸机",
        build=build_chest_press,
        angle=18,
        elevation=17,
        refs=[
            (
                "Life Fitness · Insignia Series Chest Press",
                "https://www.lifefitness.com/en-gb/catalog/strength-training/selectorized/insignia-series-chest-press",
            )
        ],
        note="左右推臂各有独立横向低轴。座垫与配重可垂直调整，传动罩内机构为外观简化。",
    ),
}
