"""Six original strength stations. SI metres, Z up, -Y towards the user.
The cable strands, machine adjustments, loaded plates and grip positions
are independent meshes so the exercise authoring tool can fit them.
"""

from kit import *
from cables import _shoe, _post, _tower, _pulley, _selector, _handle, _pillow
from legs import _pad

S = (-1, 1)
FRONT = (0, -1, 0)
LF = "https://www.lifefitness.com/en-us/catalog/strength-training/"
REFS = {
    "cable-column": (
        "Life Fitness · Signature Cable Column",
        LF + "cable-machines-functional-trainers/signature-series-cable-column",
    ),
    "low-row": (
        "Life Fitness · Signature Row",
        LF + "cable-machines-functional-trainers/signature-series-row",
    ),
    "ab-crunch": ("Life Fitness · Insignia Abdominal", LF + "selectorized/insignia-series-abdominal"),
    "dip-station": ("Body-Solid · GDIP59", "https://bodysolid.com/body-solid-dip-station"),
    "preacher-bench": ("Hammer Strength · Seated Arm Curl", LF + "benches/seated-arm-curl"),
    "ab-wheel": ("Rogue · Ab Wheel", "https://www.roguefitness.com/rogue-ab-wheel"),
}


def paint(code, p, size=0.022):
    label(code, p, FRONT, Z, size, "white")
    box((p[0], p[1], p[2] - 0.031), (0.074, 0.003, 0.006), "orange", 0.001)


def tube_ends(x, y, z):
    for s in S:
        box((s * x, y, z), (0.016, 0.092, 0.074), "rubber", 0.004)
        bolt((s * (x + 0.008), y, z), (s, 0, 0), 0.011)


def basebar(y, w):
    _post((-w, y, 0.08), (w, y, 0.08))
    tube_ends(w, y, 0.08)
    for s in S:
        _shoe(s * (w - 0.057), y)


def line(name, p, q):
    with part(name, p):
        cyl(p, q, 0.004, "cable", 10)


def swivel(y, z):
    with part("carriage", (0, y, z)):
        box((0, y + 0.193, z), (0.116, 0.132, 0.219), "slate", 0.022)
        for s in S:
            c = (s * 0.063, y + 0.183, z)
            disc(c, X, 0.035, 0.024, "dark", 24, 0.003)
            bolt((s * 0.077, y + 0.183, z), (s, 0, 0), 0.019)
            box((0, y + 0.192, z + s * 0.102), (0.124, 0.136, 0.019), "dark", 0.008)
            box((0, y + 0.109, z + s * 0.073), (0.069, 0.076, 0.024), "frame", 0.005)
        _selector(0, y + 0.131, z + 0.041)
        for sign in S:
            yoke = [
                (y + 0.124, z + 0.072),
                (y + 0.04, z + 0.102),
                (y - 0.007, z + 0.043),
                (y - 0.007, z - 0.043),
                (y + 0.04, z - 0.102),
                (y + 0.124, z - 0.07),
            ]
            prism(yoke, 0.013, "frame", 0.004, sign * 0.034)
            for side in S:
                bolt((sign * 0.042, y + 0.05, z + side * 0.05), (sign, 0, 0), 0.011)
        for s in S:
            _pulley(0, y + 0.05, z + 0.05 * s, 0.046)
        disc((0, y, z), Y, 0.02, 0.022, "silver", 20, 0.004)
        cyl((0, y + 0.09, z - 0.1), (0, y + 0.09, z + 0.1), 0.012, "chrome")


def stack_drive(ty, high, plates):
    # Moving pulley gives 2:1 displacement at the weight stack.
    head = _tower(0, ty, high, "selected", plates)
    cz = head + 0.104
    with part("moving_sheave", (0, ty, cz)):
        _pulley(0, ty, cz, 0.045)
        for s in S:
            box((s * 0.024, ty, cz - 0.036), (0.012, 0.062, 0.105), "frame", 0.006)
            bolt((s * 0.031, ty, cz), (s, 0, 0), 0.011)
        box((0, ty, cz - 0.082), (0.063, 0.083, 0.016), "frame", 0.005)
        tube(
            [(0, ty + 0.045 * cos(i * pi / 12), cz - 0.045 * sin(i * pi / 12)) for i in range(13)],
            0.0038,
            "cable",
            0,
            8,
        )
    for s in S:
        line(
            "reeve_" + ("a" if s == 1 else "b"),
            (0, ty + 0.045 * s, cz),
            (0, ty + 0.045 * s, high - 0.084),
        )
    return head


def cable_column():
    basebar(0.615, 0.428)
    for s in S:
        _post((s * 0.156, 0.613, 0.084), (s * 0.636, -0.607, 0.084))
        _shoe(s * 0.636, -0.607, 0.175, 0.186)
        box((s * 0.636, -0.606, 0.089), (0.153, 0.166, 0.091), "frame", 0.012)
        for y in (-0.631, -0.579):
            bolt((s * 0.635, y, 0.1345), Z, 0.010)
        _post((s * 0.199, 0.497, 0.358), (s * 0.331, 0.184, 0.094), 0.058)
        _post((s * 0.192, 0.618, 0.109), (s * 0.192, 0.446, 0.13), 0.077)
        box((s * 0.190, 0.528, 0.235), (0.079, 0.166, 0.264), "frame", 0.011)
    stack_drive(0.508, 2.34, 20)
    # Long track and rack holes.
    _post((0, 0.574, 0.099), (0, 0.091, 0.099))
    box((0, 0.272, 2.257), (0.172, 0.533, 0.134), "frame", 0.023)
    box((0, 0.271, 2.298), (0.178, 0.503, 0.028), "slate", 0.009)
    paint("CABLE", (0, 0.004, 2.26), 0.021)
    box((0, 0.123, 1.164), (0.079, 0.092, 2.135), "chrome", 0.009)
    for i in range(35):
        z = 0.196 + i * 0.057
        disc((0, 0.0763, z), Y, 0.008, 0.002, "dark", 12)
        if i % 5 == 0:
            label(str(i + 1), (0.023, 0.0758, z), FRONT, Z, 0.011, "frame")
    for s in S:
        cyl((s * 0.057, 0.129, 0.133), (s * 0.057, 0.129, 2.215), 0.011, "silver", 16)
        for z in (0.149, 2.17):
            disc((s * 0.057, 0.129, z), Z, 0.019, 0.058, "frame", 16, 0.002)
        tube(
            [(s * 0.179, 0.499, 1.694), (s * 0.195, 0.297, 1.789), (s * 0.082, 0.124, 1.839)],
            0.023,
            "frame",
            0.035,
            16,
        )
        tube(
            [
                (s * 0.187, 0.511, 0.86),
                (s * 0.299, 0.326, 1.007),
                (s * 0.299, 0.326, 1.516),
                (s * 0.19, 0.511, 1.655),
            ],
            0.016,
            "silver",
            0.042,
            14,
        )
        _handle((s * 0.299, 0.326, 1.067), (s * 0.299, 0.326, 1.457), 0.020)
    for z in (0.106, 2.265):
        _pulley(0, 0.239, z, 0.046, True)
        _pulley(0, 0.458, z, 0.046, True)
        cyl((0, 0.236, z + 0.044), (0, 0.464, z + 0.044), 0.004, "cable", 10)
    cyl((0, 0.194, 0.106), (0, 0.194, 2.265), 0.004, "cable", 10)
    swivel(-0.07, 1.622)
    line("line", (0, -0.07, 1.622), (0, -0.24, 1.315))
    with part("bar", (0, -0.24, 1.315)):
        cyl((-0.309, -0.24, 1.315), (0.309, -0.24, 1.315), 0.014, "chrome", 24)
        disc((0, -0.24, 1.315), X, 0.024, 0.068, "slate", 24, 0.003)
        for s in S:
            _handle((s * 0.123, -0.24, 1.315), (s * 0.293, -0.24, 1.315), 0.016)
            disc((s * 0.305, -0.24, 1.315), X, 0.023, 0.014, "dark", 20, 0.003)
        disc((0, -0.24, 1.346), Z, 0.010, 0.033, "chrome", 16)
        ring((0, -0.24, 1.373), X, 0.019, 0.011, 0.011, "chrome", 20)
        ball((0, -0.24, 1.402), 0.023, "dark", 16)


def low_row():
    basebar(0.845, 0.634)
    basebar(-0.842, 0.294)
    _post((0, -0.84, 0.08), (0, 0.85, 0.08))
    stack_drive(0.752, 1.71, 17)
    _post((0, 0.842, 0.137), (0, 0.579, 0.101))
    box((0, 0.623, 0.807), (0.121, 0.092, 1.30), "frame", 0.012)
    for s in S:
        _post((s * 0.193, 0.757, 0.7), (s * 0.363, 0.475, 0.095), 0.063)
        _post((s * 0.363, 0.473, 0.095), (s * 0.382, 0.836, 0.095), 0.063)
        for z in [0.233, 1.387]:
            _post((0, 0.646, z), (s * 0.189, 0.755, z), 0.056)
    _pulley(0, 0.589, 0.626, 0.051, True)
    _pulley(0, 0.576, 1.562, 0.053, True)
    cyl((0, 0.528, 0.626), (0, 0.522, 1.562), 0.004, "cable", 10)
    cyl((0, 0.578, 1.611), (0, 0.708, 1.611), 0.004, "cable", 10)
    for s in S:
        box((s * 0.056, 0.537, 0.675), (0.014, 0.204, 0.133), "slate", 0.007)
        for y in (0.474, 0.583):
            bolt((s * 0.064, y, 0.675), (s, 0, 0), 0.012)
        beam((s * 0.043, 0.518, 0.664), (s * 0.045, 0.337, 0.602), 0.026, 0.032, "frame")
        box((s * 0.047, 0.329, 0.611), (0.026, 0.028, 0.037), "rubber", 0.007)
    disc((0, 0.463, 0.677), Y, 0.026, 0.083, "dark", 24, 0.003)
    # Angled slip-resistant footrests with heel stops.
    _post((-0.334, 0.192, 0.117), (0.334, 0.192, 0.117), 0.06)
    for s in S:
        x = 0.185 * s
        _post((x, 0.192, 0.115), (x, 0.273, 0.32), 0.055)
        beam((x, 0.107, 0.094), (x, 0.314, 0.428), 0.052, 0.044, "frame")
        for h, d, mat in [(-0.019, 0.034, "frame"), (0.002, 0.011, "rubber")]:
            box(
                (x, 0.225 - 0.819 * h, 0.298 + 0.574 * h),
                (0.213, 0.351, d),
                mat,
                0.009,
                (radians(55), 0, 0),
            )
        for i in range(-6, 7):
            u = i * 0.025
            box(
                (x, 0.225 + 0.574 * u - 0.009, 0.298 + 0.819 * u + 0.006),
                (0.179, 0.008, 0.007),
                "edge",
                0.003,
                (radians(55), 0, 0),
            )
        box((x, 0.104, 0.181), (0.222, 0.029, 0.073), "frame", 0.008, (radians(55), 0, 0))
        box((x, 0.093, 0.19), (0.126, 0.006, 0.037), "orange", 0.002, (radians(55), 0, 0))
    for y in (-0.766, -0.154):
        _post((0, y, 0.103), (0, y, 0.353))
        box((0, y, 0.335), (0.267, 0.096, 0.028), "frame", 0.008)
        for s in S:
            bolt((s * 0.042, y, 0.211), (s, 0, 0), 0.012)
    _post((0, -0.854, 0.332), (0, -0.051, 0.332), 0.055)
    _pillow((0, -0.444, 0.402), 0.318, 0.849, 0.085)
    line("line", (0, 0.422, 0.677), (0, 0.281, 0.677))
    with part("handle", (0, 0.156, 0.677)):
        for s in S:
            x = s * 0.098
            for t in S:
                a = (0, 0.281, 0.677)
                b = (x, 0.161, 0.677 + 0.091 * t)
                cyl(a, b, 0.011, "chrome", 16)
                cyl(b, (x, 0.156, 0.677 + t * 0.060), 0.014, "silver", 16)
            _handle((x, 0.156, 0.609), (x, 0.156, 0.745), 0.016)
        ball((0, 0.281, 0.677), 0.023, "rubber")
        disc((0, 0.266, 0.677), Y, 0.025, 0.029, "silver", 16, 0.003)
        ring((0, 0.287, 0.677), X, 0.023, 0.012, 0.013, "silver", 20)


def dip_station():
    # Open front, foot ledges either side. Height matched to parallel training rails.
    for s in S:
        x = 0.285 * s
        _post((x, -0.433, 0.081), (x, 0.433, 0.081), 0.068)
        for d in S:
            _shoe(x, d * 0.397, 0.125, 0.17)
            box((x, d * 0.436, 0.081), (0.069, 0.018, 0.077), "rubber", 0.006)
            _post((x, d * 0.32, 0.095), (x, d * 0.236, 1.298), 0.064)
            beam((x, d * 0.411, 0.08), (x, d * 0.295, 0.412), 0.04, 0.047, "slate")
            for z in [0.147, 0.282, 1.225]:
                bolt((s * 0.317, d * (0.32 - 0.07 * (z - 0.095)), z), (s, 0, 0), 0.012)
            box((x, d * 0.238, 1.292), (0.089, 0.102, 0.052), "slate", 0.012)
        cyl((x, -0.335, 1.317), (x, 0.348, 1.317), 0.019, "silver", 24)
        _handle((x, -0.186, 1.317), (x, 0.167, 1.317), 0.023)
        for d in S:
            disc((x, d * 0.326, 1.317), Y, 0.022, 0.022, "dark", 20, 0.003)
        # Step aligned to near support.
        beam((x, -0.303, 0.281), (s * 0.185, -0.343, 0.281), 0.046, 0.054, "frame")
        box((s * 0.21, -0.342, 0.305), (0.125, 0.174, 0.027), "slate", 0.007)
        for q in range(-4, 5):
            box((s * 0.21, -0.342 + 0.017 * q, 0.323), (0.118, 0.009, 0.008), "rubber", 0.003)
        box((s * 0.21, -0.425, 0.296), (0.09, 0.004, 0.015), "orange", 0.001)
    for y, z in [(0.355, 0.084), (0.355, 0.176)]:
        _post((-0.286, y, z), (0.286, y, z), 0.065)
        for s in S:
            bolt((s * 0.32, y, z), (s, 0, 0), 0.013)
    paint("DIP", (0, 0.316, 0.184), 0.023)


def preacher():
    basebar(0.396, 0.423)
    basebar(-0.398, 0.236)
    _post((0, 0.398, 0.083), (0, -0.398, 0.083))
    # Seat height adjustment
    box((0, -0.319, 0.24), (0.092, 0.126, 0.318), "frame")
    box((0, -0.319, 0.353), (0.109, 0.140, 0.037), "slate")
    _selector(0, -0.395, 0.327)
    with part("seat", (0, -0.319, 0.373)):
        box((0, -0.319, 0.394), (0.075, 0.096, 0.134), "silver")
        box((0, -0.319, 0.45), (0.264, 0.132, 0.027), "frame")
        _pillow((0, -0.317, 0.508), 0.296, 0.325, 0.085)
    # Sloped upper arm pad, upper edge toward seat.
    beam((0, 0.143, 0.088), (0, 0.002, 0.847), 0.086, 0.105, "frame")
    beam((0, 0.328, 0.104), (0, 0.065, 0.541), 0.056, 0.064, "slate")
    _post((-0.262, 0.025, 0.837), (0.262, 0.025, 0.837), 0.071)
    for s in S:
        x = 0.35 * s
        beam((x, 0.387, 0.079), (x, 0.361, 0.633), 0.063, 0.075, "frame")
        beam((x, 0.361, 0.633), (x, 0.322, 0.666), 0.067, 0.067, "frame")
        prism(
            [
                (0.246, 0.663),
                (0.248, 0.717),
                (0.262, 0.721),
                (0.288, 0.687),
                (0.354, 0.69),
                (0.403, 0.771),
                (0.414, 0.757),
                (0.373, 0.655),
            ],
            0.058,
            "slate",
            0.006,
            x,
        )
        box((x, 0.324, 0.697), (0.061, 0.078, 0.014), "rubber", 0.003)
        box((x, 0.25, 0.706), (0.062, 0.013, 0.033), "orange", 0.003)
        for y, z in [(0.368, 0.581), (0.385, 0.149)]:
            bolt((s * 0.382, y, z), (s, 0, 0), 0.012)
        beam((0.232 * s, 0.029, 0.84), (0.205 * s, 0.173, 0.733), 0.034, 0.047, "frame")
    _pad((0, 0.072, 0.889), 0.618, 0.392, -radians(48), 0.089)


def wheel():
    disc((0, 0, 0.121), X, 0.013, 0.404, "chrome", 28)
    for s in S:
        _handle((s * 0.059, 0, 0.121), (s * 0.192, 0, 0.121), 0.017)
        for i in range(13):
            disc((s * (0.064 + 0.01 * i), 0, 0.121), X, 0.01745, 0.002, "edge", 20)
        disc((s * 0.198, 0, 0.121), X, 0.021, 0.012, "slate", 24, 0.002)
        bolt((s * 0.204, 0, 0.121), (s, 0, 0), 0.008)
    with part("wheel", (0, 0, 0.121)):
        ring((0, 0, 0.121), X, 0.116, 0.092, 0.069, "rubber", 56)
        ring((0, 0, 0.121), X, 0.096, 0.079, 0.064, "slate", 56)
        ring((0, 0, 0.121), X, 0.034, 0.0135, 0.082, "frame", 32)
        for s in S:
            ring((s * 0.041, 0, 0.121), X, 0.027, 0.013, 0.008, "chrome", 36)
            ring((s * 0.034, 0, 0.121), X, 0.093, 0.088, 0.002, "orange", 48)
            for i in range(10):
                a = 2 * pi * i / 10
                u = Vector((0, cos(a), sin(a)))
                v = Vector((0, -sin(a), cos(a)))
                p = Vector((s * 0.022, 0, 0.121))
                beam(p + 0.029 * u, p + 0.079 * u + 0.022 * v, 0.016, 0.012, "frame", 0.003)
            for i in range(44):
                a = 2 * pi * i / 44
                box(
                    (s * 0.018, 0.117 * cos(a), 0.121 + 0.117 * sin(a)),
                    (0.036, 0.007, 0.009),
                    "rubber",
                    0.002,
                    (a, 0, s * 0.185),
                )


def crunch():
    _post((0, -0.565, 0.085), (0, 0.564, 0.085))
    basebar(0.56, 0.349)
    basebar(-0.531, 0.341)
    _post((0.101, 0.284, 0.081), (0.685, 0.284, 0.081))
    _tower(0.653, 0.282, 1.48, "selected", 13)
    for x in (0.461, 0.84):
        _post((x, 0.16, 0.082), (x, 0.414, 0.082))
        for y in (0.168, 0.414):
            _shoe(x, y, 0.109, 0.123)
    seat_y = -0.024
    _post((0, seat_y, 0.09), (0, seat_y, 0.442), 0.102)
    _selector(0, -0.084, 0.371)
    _pillow((0, seat_y, 0.481), 0.412, 0.38, 0.081)
    # Lumbar support and vertical drive shaft
    beam((0, 0.366, 0.087), (0, 0.265, 1.139), 0.109, 0.092, "frame")
    _pad((0, 0.178, 0.805), 0.365, 0.433, radians(83), 0.093)
    box((0, 0.212, 1.109), (0.298, 0.105, 0.164), "pad", 0.032, (-0.13, 0, 0))
    for s in S:
        x = s * 0.286
        _post((x, 0.106, 0.091), (x, 0.037, 0.747), 0.066)
        _post((x, 0.125, 0.082), (0, 0.149, 0.082), 0.06)
        disc((x, 0.019, 0.76), X, 0.077, 0.083, "slate", 28, 0.004)
        disc((x + s * 0.042, 0.019, 0.76), X, 0.061, 0.018, "frame", 24, 0.004)
        bolt((x + s * 0.051, 0.019, 0.76), (s, 0, 0), 0.021)
        beam((0, -0.262, 0.082), (s * 0.143, -0.438, 0.172), 0.064, 0.087, "frame")
        box((s * 0.133, -0.484, 0.203), (0.19, 0.248, 0.034), "slate", 0.01, (0.39, 0, 0))
        for i in range(-5, 6):
            box(
                (s * 0.133, -0.485 + i * 0.018, 0.225 + i * 0.0074),
                (0.171, 0.009, 0.009),
                "rubber",
                0.003,
                (0.39, 0, 0),
            )
    cyl((0.319, 0.019, 0.76), (0.521, 0.019, 0.76), 0.024, "silver", 24)
    box((0.528, 0.152, 0.768), (0.078, 0.316, 0.159), "frame", 0.018)
    with part("yoke", (0, 0.019, 0.76)):
        for s in S:
            x = s * 0.257
            tube(
                [(x, 0.019, 0.76), (x, -0.034, 1.222), (x, -0.222, 1.266), (x, -0.285, 1.117)],
                0.024,
                "slate",
                0.069,
                18,
            )
            _handle((x, -0.253, 1.188), (x, -0.308, 1.036), 0.021)
            cyl((0, -0.215, 1.141), (x, -0.215, 1.141), 0.023, "frame", 16)
            cyl((s * 0.214, -0.215, 1.141), (x, -0.272, 1.141), 0.018, "chrome", 16)
            disc((s * 0.105, -0.215, 1.141), X, 0.077, 0.191, "pad", 28, 0.012)
            disc((s * 0.198, -0.215, 1.141), X, 0.063, 0.014, "edge", 24, 0.003)


def spec(key, name, fn, yaw, tilt, notes):
    return dict(name=name, build=fn, angle=yaw, elevation=tilt, refs=[REFS[key]], note=notes)


ASSETS = {
    "cable-column": spec(
        "cable-column",
        "单柱拉力器",
        cable_column,
        32,
        13,
        "滑座、直杆、钢缆、动滑轮和选中配重分组，滑座可沿立柱升降。",
    ),
    "low-row": spec("low-row", "低位划船机", low_row, 42, 19, "窄距 V 把、活动钢缆和配重各有独立轴心。"),
    "dip-station": spec(
        "dip-station",
        "双杠臂屈伸架",
        dip_station,
        35,
        16,
        "双侧带登台的开放式平行双杠，握把中心距 570 mm。",
    ),
    "preacher-bench": spec(
        "preacher-bench", "牧师凳", preacher, 43, 19, "两侧弯举杆支架、48° 托垫和独立高度可调座垫。"
    ),
    "ab-wheel": spec(
        "ab-wheel", "健腹轮", wheel, 53, 21, "转轮绕 X 轴转动，橡胶轮面和轴承独立于固定握把。"
    ),
    "ab-crunch": spec(
        "ab-crunch",
        "坐姿卷腹机",
        crunch,
        26,
        18,
        "胸部滚垫和两侧握柄组成绕 X 轴旋转的摆臂，配重单独分组。",
    ),
}
