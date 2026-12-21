"""Inspect each GLB, USDZ and the combined scene inside Blender, units in metres."""

import bpy, sys, json, struct
from pathlib import Path
from pxr import Usd, UsdGeom
import numpy as np
from mathutils.bvhtree import BVHTree

root = Path(sys.argv[sys.argv.index("--") + 1]).resolve()


def check_usd(path):
    stage = Usd.Stage.Open(str(path))
    assert UsdGeom.GetStageUpAxis(stage) == "Y"
    assert UsdGeom.GetStageMetersPerUnit(stage) == 1.0
    assert stage.GetDefaultPrim()
    cache = UsdGeom.BBoxCache(Usd.TimeCode.Default(), [UsdGeom.Tokens.default_])
    box = cache.ComputeWorldBound(stage.GetDefaultPrim()).ComputeAlignedRange()
    pos = {
        p.GetName(): list(
            UsdGeom.Xformable(p).ComputeLocalToWorldTransform(Usd.TimeCode.Default()).ExtractTranslation()
        )
        for p in stage.Traverse()
        if p.IsA(UsdGeom.Xform)
    }
    return np.array([box.GetMin(), box.GetMax()]), pos


def check_model(m):
    slug = m["id"]
    with (root / "glb" / (slug + ".glb")).open("rb") as f:
        magic, version, sz, header_len, section = struct.unpack("<4sIII4s", f.read(20))
        assert magic == b"glTF" and version == 2 and section == b"JSON"
        data = json.loads(f.read(header_len))
    assert len(data["nodes"]) == len(m["parts"])
    bbox, usd_nodes = check_usd(root / "usdz" / (slug + ".usdz"))
    glb_bounds = []
    triangles = 0
    for p in m["parts"]:
        node = next(n for n in data["nodes"] if n["name"] == p["node"])
        offset = np.array(node.get("translation", [0.0, 0.0, 0.0]))
        x, y, z = p["pivot"]
        assert np.allclose(offset, [x, z, -y], atol=1e-6)
        assert np.allclose(usd_nodes[p["node"].replace("-", "_")], offset, atol=1e-6)
        assert not any(v in node for v in ("rotation", "scale", "matrix"))
        for prim in data["meshes"][node["mesh"]]["primitives"]:
            triangles += data["accessors"][prim["indices"]]["count"] // 3
            v = data["accessors"][prim["attributes"]["POSITION"]]
            glb_bounds.extend([np.array(v[key]) + offset for key in ["min", "max"]])
    assert triangles == m["triangles"]
    w, d, h = m["sizeXYZ"]
    expected = [[-w / 2, 0, -d / 2], [w / 2, h, d / 2]]
    glb = np.array([np.min(glb_bounds, axis=0), np.max(glb_bounds, axis=0)])
    assert np.allclose(glb, expected, atol=1e-5), (slug, glb, expected)
    assert np.allclose(bbox, expected, atol=1e-5), (slug, bbox, expected)
    print("OK", slug, len(m["parts"]), m["triangles"])


info = [json.loads(p.read_text()) for p in sorted((root / "info").glob("*.json"))]
for m in info:
    check_model(m)
bpy.ops.wm.open_mainfile(filepath=str(root / "MuscleSense-Gym.blend"))
s = bpy.context.scene
assert len(s.collection.children) == len(info)
bounds, nodes = check_usd(root / "MuscleSense-Gym.usdz")
assert len(s.objects) == len(nodes) - 1 == sum(len(m["parts"]) for m in info)
trees = {}
for group in s.collection.children:
    vert = []
    faces = []
    for ob in group.objects:
        ix = len(vert)
        vert.extend(ob.matrix_world @ v.co for v in ob.data.vertices)
        faces.extend(tuple(ix + n for n in face.vertices) for face in ob.data.polygons)
        assert np.allclose(
            [ob.matrix_world.translation[i] * sg for i, sg in ((0, 1), (2, 1), (1, -1))],
            nodes[ob.name.replace("-", "_")],
            atol=1e-5,
        )
    parts = BVHTree.FromPolygons(vert, faces)
    for other, tree in trees.items():
        collisions = parts.overlap(tree)
        if collisions:
            raise AssertionError((group.name, other, len(collisions)))
    trees[group.name] = parts
print(
    "VERIFIED",
    len(info),
    "models",
    len(s.objects),
    "objects",
    sum(m["triangles"] for m in info),
    "triangles. No inter-model intersections.",
)
