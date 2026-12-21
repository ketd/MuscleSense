"""Metric solid modelling primitives. Blender coordinates, metres. +Z is up."""

import bpy, bmesh
from math import *
from contextlib import contextmanager
from mathutils import Vector, Quaternion, Matrix, Euler
from functools import lru_cache

X = (1.0, 0.0, 0.0)
Y = (0.0, 1.0, 0.0)
Z = (0.0, 0.0, 1.0)
ORIGIN = (0.0, 0.0, 0.0)
PALETTE = {
    "frame": ("30363D", 0.52, 0.34),
    "slate": ("59626C", 0.6, 0.37),
    "silver": ("AEB7C2", 0.72, 0.30),
    "chrome": ("E2E7ED", 0.91, 0.21),
    "rubber": ("171A1F", 0.02, 0.62),
    "pad": ("25282E", 0.02, 0.44),
    "edge": ("41454D", 0.06, 0.49),
    "orange": ("FA521E", 0.14, 0.29),
    "white": ("E5E8EB", 0.07, 0.34),
    "screen": ("09131B", 0.08, 0.15),
    "digit": ("84F1DC", 0.04, 0.31),
    "dark": ("10141A", 0.53, 0.40),
    "cable": ("191C20", 0.38, 0.48),
}


def linear(c):
    def conv(x):
        return x / 12.92 if x < 0.04045 else ((x + 0.055) / 1.055) ** 2.4

    return tuple(conv(int(c[i : i + 2], 16) / 255) for i in range(0, 6, 2)) + (1.0,)


def material(name):
    asset = "MS_" + name
    if bpy.data.materials.get(asset):
        return bpy.data.materials[asset]
    col, metal, rough = PALETTE[name]
    m = bpy.data.materials.new(asset)
    m.use_nodes = True
    m.diffuse_color = linear(col)
    m.metallic = metal
    m.roughness = rough
    bs = m.node_tree.nodes.get("Principled BSDF")
    for s, v in [("Base Color", linear(col)), ("Metallic", metal), ("Roughness", rough)]:
        bs.inputs[s].default_value = v
    if name == "digit":
        bs.inputs["Emission Color"].default_value = linear(col)
        bs.inputs["Emission Strength"].default_value = 0.65
    return m


parts = {}
active = "base"


def reset():
    global active
    parts.clear()
    active = "base"
    parts[active] = [ORIGIN, [], [], []]


@contextmanager
def part(name, pivot=ORIGIN):
    global active
    prev = active
    active = name
    if name in parts and (Vector(parts[name][0]) - Vector(pivot)).length > 1e-6:
        raise ValueError("two pivots: " + name)
    parts.setdefault(active, [tuple(pivot), [], [], []])
    try:
        yield
    finally:
        active = prev


def put(v, f, mat="frame", center=ORIGIN, rot=None):
    assert mat in PALETTE, mat
    pos = Vector(center)
    if rot is not None and not isinstance(rot, (Quaternion, Matrix)):
        rot = Euler(rot, "XYZ")
    rot = rot.to_matrix() if isinstance(rot, (Quaternion, Euler)) else rot
    pivot, verts, faces, materials = parts[active]
    n = len(verts)
    if rot is None:
        verts.extend(pos + Vector(p) for p in v)
    else:
        verts.extend(pos + (rot @ Vector(p)) for p in v)
    faces.extend(tuple(n + i for i in face) for face in f)
    materials.extend([mat] * len(f))


def _finish(b, bv=0, segments=2):
    bmesh.ops.recalc_face_normals(b, faces=list(b.faces))
    if bv > 1.0e-6:
        bmesh.ops.bevel(
            b,
            geom=list(b.edges),
            offset=bv,
            segments=segments,
            affect="EDGES",
            profile=0.5,
            clamp_overlap=True,
        )
    b.verts.index_update()
    v = [tuple(p.co) for p in b.verts]
    f = [tuple(p.index for p in face.verts) for face in b.faces]
    b.free()
    return v, f


@lru_cache(None)
def _block(x, y, z, bv):
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=1.0)
    bmesh.ops.scale(b, vec=(x, y, z), verts=list(b.verts))
    return _finish(b, min(bv, 0.48 * min(x, y, z)), 3 if bv > 0.013 else 2)


def box(center, size, mat="frame", bevel=0.006, rot=None):
    if isinstance(size, (float, int)):
        size = (size,) * 3
    size = tuple(abs(x) for x in size)
    assert min(size) > 1e-7, size
    put(*_block(*size, bevel), mat, center, rot)


def _frame(direction, roll=0.0):
    z = Vector(direction).normalized()
    if z.length < 0.1:
        raise ValueError("zero length axis")
    ref = Vector(Y if abs(z.x) > 0.9999 else X)
    y = z.cross(ref).normalized()
    x = y.cross(z)
    q = Matrix((x, y, z)).transposed().to_quaternion()
    return q @ Quaternion(Z, roll) if roll else q


def beam(a, b, w, d=None, mat="frame", bevel=0.005, roll=0):
    a, b = Vector(a), Vector(b)
    if isinstance(d, str):
        mat = d
        d = w
    box((a + b) * 0.5, (w, d or w, (b - a).length), mat, bevel, _frame(b - a, roll))


def prism(points, width, mat="frame", bevel=0.004, x=0):
    p = list(points)
    if p[0] == p[-1]:
        p.pop()
    b = bmesh.new()
    layers = [[b.verts.new((side * width * 0.5, y, z)) for y, z in p] for side in (-1, 1)]
    for row in layers:
        b.faces.new(row)
    for i in range(len(p)):
        b.faces.new([layers[0][i - 1], layers[0][i], layers[1][i], layers[1][i - 1]])
    put(*_finish(b, min(bevel, width * 0.45)), mat, (x, 0, 0))


@lru_cache(None)
def _round(n):
    return [(cos(t * 2 * pi / n), sin(t * 2 * pi / n)) for t in range(n)]


def lathe(center, axis, profile, mat="silver", n=40, closed=False, spin=0):
    """Revolve (distance along axis, radius) pairs, in bottom-to-top order."""
    v = []
    f = []
    ix = []
    for h, r in profile:
        ix.append(len(v))
        if r == 0:
            v.append((0, 0, h))
        else:
            v.extend((r * x, r * y, h) for x, y in _round(n))
    for i in range(len(profile) if closed else len(profile) - 1):
        j = (i + 1) % len(profile)
        for q in range(n):
            u = (q + 1) % n
            if profile[i][1] == 0:
                f.append((ix[i], ix[j] + u, ix[j] + q))
            elif profile[j][1] == 0:
                f.append((ix[i] + q, ix[i] + u, ix[j]))
            else:
                f.append((ix[i] + q, ix[i] + u, ix[j] + u, ix[j] + q))
    put(v, f, mat, center, _frame(axis, spin))


def disc(center, axis, r, width, mat="silver", n=24, bevel=0):
    h = abs(width) * 0.5
    k = min(h * 0.96, r * 0.49, bevel)
    profile = [(-h, 0)]
    if k > 1.0e-6:
        for a in [-pi * 0.5, -pi * 0.25, 0]:
            profile.append((-h + k + sin(a) * k, r - k + cos(a) * k))
        for a in [0, pi * 0.25, pi * 0.5]:
            profile.append((h - k + sin(a) * k, r - k + cos(a) * k))
    else:
        profile.extend([(-h, r), (h, r)])
    profile.append((h, 0))
    lathe(center, axis, profile, mat, n)


def cyl(a, b, r, mat="silver", n=20, bevel=0):
    a, b = Vector(a), Vector(b)
    if (b - a).length < 1.0e-6:
        return
    disc((a + b) * 0.5, b - a, r, (b - a).length, mat, n, bevel)


def ring(center, axis, outer, inner, width, mat="silver", n=32):
    h = width / 2
    if inner > outer:
        inner, outer = outer, inner
    lathe(center, axis, [(-h, outer), (h, outer), (h, inner), (-h, inner)], mat, n, True)


def torus(center, axis, r, t, mat="rubber", n=32, k=8):
    lathe(center, axis, [(t * y, r + t * x) for x, y in _round(k)], mat, n, True)


def ball(center, r, mat="rubber", n=16):
    profile = (
        [(-r, 0)]
        + [(-r * cos(a * pi / (n // 2)), r * sin(a * pi / (n // 2))) for a in range(1, n // 2)]
        + [(r, 0)]
    )
    lathe(center, Z, profile, mat, n)


def bolt(center, axis=(1, 0, 0), r=0.009, mat="silver"):
    o = Vector(center)
    u = Vector(axis).normalized()
    disc(o + u * (r * 0.10), axis, 1.29 * r, 0.2 * r, "slate", 12)
    disc(o + u * (r * 0.47), axis, r, 0.58 * r, mat, 6)
    disc(o + u * (r * 0.77), axis, r * 0.43, 0.036 * r, "rubber", 6)


def tube(points, r, mat="frame", bend=0.045, n=12, steps=5):
    pts = []
    for a in points:
        if not pts or (pts[-1] - Vector(a)).length > 1.0e-6:
            pts.append(Vector(a))
    if len(pts) < 2:
        return
    pp = [pts[0]]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        s = min(bend, (b - a).length * 0.48, (c - b).length * 0.48)
        if s < 0.0001:
            pp.append(b)
            continue
        x = b + (a - b).normalized() * s
        y = b + (c - b).normalized() * s
        for i in range(steps + 1):
            t = i / steps
            pp.append((1 - t) ** 2 * x + 2 * t * (1 - t) * b + t * t * y)
    pp.append(pts[-1])
    v = []
    f = []
    t = (pp[1] - pp[0]).normalized()
    w = t.orthogonal().normalized()
    for i, p in enumerate(pp):
        z = (pp[min(i + 1, len(pp) - 1)] - p).normalized() + (p - pp[max(0, i - 1)]).normalized()
        if z.length < 0.0001:
            z = t
        z = z.normalized()
        w = (t.rotation_difference(z) @ w).normalized()
        t = z
        h = t.cross(w)
        v.extend(p + w * (r * x) + h * (r * y) for x, y in _round(n))
        if i:
            a = (i - 1) * n
            for b in range(n):
                c = (b + 1) % n
                f.append((a + b, a + c, a + c + n, a + b + n))
    f.extend([tuple(reversed(range(n))), tuple(range(len(v) - n, len(v)))])
    put(v, f, mat)


@lru_cache(None)
def glyph(text):
    cv = bpy.data.curves.new("Mark", "FONT")
    cv.align_x = "CENTER"
    cv.align_y = "CENTER"
    cv.resolution_u = 3
    cv.body = text
    cv.fill_mode = "FRONT"
    cv.size = 1
    o = bpy.data.objects.new("Mark", cv)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.update()
    ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = ev.to_mesh()
    v = [x.co.copy() for x in mesh.vertices]
    f = [tuple(x.vertices) for x in mesh.polygons]
    ev.to_mesh_clear()
    bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.curves.remove(cv)
    return v, f


def label(text, center, normal, up, size, mat="white"):
    v, f = glyph(str(text))
    if not v:
        return
    z = Vector(normal).normalized()
    x = Vector(up).cross(z).normalized()
    y = z.cross(x)
    vmin = min(p.y for p in v)
    vmax = max(p.y for p in v)
    c = Vector(((max(p.x for p in v) + min(p.x for p in v)) / 2, (vmin + vmax) / 2, 0))
    s = size / (vmax - vmin)
    put([(p - c) * s for p in v], f, mat, center, Matrix((x, y, z)).transposed())


reset()
