import json
import math
import shutil
import struct
import sys
from pathlib import Path

import bpy
import mathutils
import numpy as np

root = Path(__file__).resolve().parents[2]
sex = sys.argv[-1]
assert sex in ("male", "female")
buf = (root / "content" / f"atlas-{sex}.bin").read_bytes()
nv, ni = struct.unpack_from("<II", buf)
v = np.ndarray((nv, 3), np.float32, buf, 8, (16, 4))
g = np.ndarray((nv,), np.uint8, buf, 23, (16,))
tri = np.frombuffer(buf, np.uint32, ni, 8 + nv * 16).reshape(-1, 3)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 6
scene.cycles.max_bounces = 1
scene.cycles.use_denoising = True
scene.render.film_transparent = True
scene.render.resolution_x = 384
scene.render.resolution_y = 384
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.view_settings.view_transform = "Standard"
scene.world = bpy.data.worlds.new("Studio")
scene.world.color = (0.55, 0.56, 0.59)


def material(name, color):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = 0.62
    shader.inputs["Specular IOR Level"].default_value = 0.18
    return mat


grey = material("pewter", (0.32, 0.354, 0.415))
bone = material("bone", (0.575, 0.58, 0.59))
hot = material("active", (0.99, 0.085, 0.018))
assist = material("assist", (0.985, 0.387, 0.032))
mesh = bpy.data.meshes.new("Fit Mit With")
mesh.vertices.add(nv)
mesh.vertices.foreach_set(
    "co", np.ascontiguousarray(np.column_stack((v[:, 0], -v[:, 2], v[:, 1])), np.float32).ravel()
)
mesh.loops.add(ni)
mesh.loops.foreach_set("vertex_index", tri.ravel().view(np.int32))
mesh.polygons.add(ni // 3)
mesh.polygons.foreach_set("loop_start", np.arange(0, ni, 3, dtype=np.int32))
mesh.polygons.foreach_set("use_smooth", np.ones(ni // 3, dtype=np.bool_))
for m in (grey, bone, hot, assist):
    mesh.materials.append(m)
mesh.update()
obj = bpy.data.objects.new("Atlas", mesh)
scene.collection.objects.link(obj)
camdata = bpy.data.cameras.new("Orthographic")
camdata.type = "ORTHO"
cam = bpy.data.objects.new("Lens", camdata)
scene.collection.objects.link(cam)
scene.camera = cam
cam.rotation_euler = (math.radians(90), 0, 0)


def area(name, location, energy, size):
    light = bpy.data.lights.new(name, "AREA")
    light.energy = energy
    light.shape = "DISK"
    light.size = size
    ob = bpy.data.objects.new(name, light)
    scene.collection.objects.link(ob)
    ob.location = location
    ob.rotation_euler = (
        (mathutils.Vector((0, 0, 1.15)) - ob.location).to_track_quat("-Z", "Y").to_euler()
    )


area("Key", (-1.2, -1.6, 2.9), 83, 1.5)
area("Fill", (1.2, -0.5, 1.5), 12, 1.5)
area("Rim", (1, 0.7, 2.3), 95, 1.4)
shots = [
    ("chest", "push-up", 1.275, 0.49, 10),
    ("back", "bent-over-row", 1.17, 0.592, 164),
    ("legs", "squat", 0.64, 0.717, 11),
    ("shoulders", "lateral-raise", 1.285, 0.46, 57),
    ("arms", "biceps-curl", 1.21, 0.495, 32),
    ("core", "plank", 1.082, 0.505, -10),
]
exercises = {m["id"]: m for m in json.loads((root / "content/exercises.json").read_text())}
scale = 0.963 if sex == "female" else 1
for name, ex, cy, span, yaw in shots:
    cam.location = (0, -3, cy * scale)
    camdata.ortho_scale = span * scale
    obj.rotation_euler.z = math.radians(yaw)
    pos = v.copy()
    if name == "core":
        t = np.clip((np.abs(v[:, 0]) - 0.074 * scale) / (0.024 * scale), 0, 1)
        layer = np.isin(g, [43, 44, 45])
        pos[layer, 2] -= 0.035 * (1.0 - (t * t * (3 - 2 * t)))[layer]
    mesh.vertices.foreach_set(
        "co", np.column_stack((pos[:, 0], -pos[:, 2], pos[:, 1])).astype("f").ravel()
    )
    groups = g[tri[:, 0]]
    material_ids = np.where(groups == 240, 1, 0)
    material_ids[np.isin(groups, exercises[ex]["primaryIds"])] = 2
    material_ids[np.isin(groups, exercises[ex]["secondaryIds"])] = 3
    mesh.polygons.foreach_set("material_index", material_ids.astype(np.int32))
    mesh.update()
    asset = "muscle_" + name + ("_female" if sex == "female" else "")
    dest = root / "ios/MuscleSense/Assets.xcassets" / f"{asset}.imageset"
    dest.mkdir(exist_ok=True)
    path = dest / f"{asset}.png"
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    manifest = {
        "images": [{"filename": path.name, "idiom": "universal"}],
        "info": {"version": 1, "author": "xcode"},
    }
    (dest / "Contents.json").write_text(json.dumps(manifest, indent=2) + "\n")
    shutil.copyfile(path, root / "android/app/src/main/res/drawable-nodpi" / path.name)
