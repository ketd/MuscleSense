"""Headless Blender asset compiler and studio turntable stills."""

import sys, json, importlib
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import kit, bpy
from mathutils import Vector
from math import sin, cos, radians
import numpy as np


def get_assets(module):
    return importlib.import_module(module).ASSETS


def start():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.unit_settings.system = "METRIC"
    s.unit_settings.length_unit = "METERS"
    return s


def compile_one(slug, meta):
    kit.reset()
    meta["build"]()
    cloud = np.array([list(v) for p, vv, ff, mm in kit.parts.values() for v in vv])
    lo = cloud.min(axis=0)
    hi = cloud.max(axis=0)
    offset = Vector(((lo[0] + hi[0]) * 0.5, (lo[1] + hi[1]) * 0.5, lo[2]))
    group = bpy.data.collections.new(slug)
    bpy.context.scene.collection.children.link(group)
    objects = []
    for name, (pivot, verts, faces, ma) in kit.parts.items():
        if not faces:
            continue
        me = bpy.data.meshes.new(slug + "_" + name)
        ctr = Vector(pivot) if name != "base" else offset
        me.from_pydata([v - ctr for v in verts], [], faces)
        keys = sorted(set(ma))
        for key in keys:
            me.materials.append(kit.material(key))
        me.polygons.foreach_set("material_index", np.asarray([keys.index(m) for m in ma], dtype=np.int32))
        me.update()
        me.shade_smooth()
        me.set_sharp_from_angle(angle=radians(39))
        o = bpy.data.objects.new(slug + "_" + name, me)
        group.objects.link(o)
        o.location = ctr - offset
        o["assembly"] = name
        # Keep wide, flat panels flat; bevels and tube bends remain smooth.
        mod = o.modifiers.new("Face area normals", "WEIGHTED_NORMAL")
        mod.keep_sharp = True
        mod.weight = 50
        mod.mode = "FACE_AREA_WITH_ANGLE"
        if name != "base" and objects:
            o.parent = objects[0]
        objects.append(o)
    bpy.context.view_layer.update()
    tri = 0
    for obj in objects:
        obj.data.calc_loop_triangles()
        tri += len(obj.data.loop_triangles)
    print(
        "BUILT",
        slug,
        "parts",
        len(objects),
        "triangles",
        tri,
        "size",
        np.round(hi - lo, 4),
        "origin_shift",
        np.round(offset, 4),
        flush=True,
    )
    return objects, cloud - np.array(offset), tri


def studio(scene, meta, cloud, path, width=620, samples=7, angle=None):
    scene.render.engine = "CYCLES"
    scene.cycles.samples = samples
    scene.cycles.max_bounces = 3
    scene.cycles.diffuse_bounces = 1
    scene.cycles.glossy_bounces = 2
    scene.cycles.use_denoising = True
    scene.cycles.device = "CPU"
    scene.render.resolution_x = scene.render.resolution_y = width
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    a = radians(meta["angle"] if angle is None else angle)
    e = radians(meta.get("elevation", 22))
    eye = Vector((sin(a) * cos(e), -cos(a) * cos(e), sin(e)))
    rot = (-eye).to_track_quat("-Z", "Y")
    R = rot.to_matrix()
    c = cloud @ np.array(R)
    high = c.max(0)
    low = c.min(0)
    length = max(np.ptp(cloud, axis=0))
    span = max((high - low)[:2]) * 1.15
    center = R @ Vector((high + low) * 0.5)
    camdata = bpy.data.cameras.new("Studio lens")
    camdata.type = "ORTHO"
    camdata.ortho_scale = span
    camdata.clip_start = 0.001
    camdata.clip_end = 100
    cam = bpy.data.objects.new("Studio camera", camdata)
    scene.collection.objects.link(cam)
    cam.location = center + eye * length * 5
    cam.rotation_euler = rot.to_euler()
    scene.camera = cam

    def lamp(name, xyz, power, sz, color):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy = power * length**2
        ld.shape = "RECTANGLE"
        ld.size = sz[0] * length
        ld.size_y = sz[1] * length
        ld.color = color
        light = bpy.data.objects.new(name, ld)
        scene.collection.objects.link(light)
        light.location = center + R @ Vector(xyz) * length
        light.rotation_euler = (center - light.location).to_track_quat("-Z", "Y").to_euler()

    lamp("Key", (-0.85, 1.3, 1.22), 87, (0.75, 1.35), (1, 0.935, 0.88))
    lamp("Fill", (1.35, 0.2, 0.72), 38, (0.33, 1.65), (0.82, 0.905, 1))
    lamp("Softbox", (0, 1.62, -0.78), 111, (1.45, 0.65), (0.89, 0.93, 1))
    lamp("Rim", (-1.05, 0.32, -1.05), 54, (0.25, 1.1), (0.83, 0.89, 1))
    scene.world = bpy.data.worlds.new("Studio world")
    scene.world.use_nodes = True
    tree = scene.world.node_tree
    bg = tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.82, 0.87, 0.96, 1)
    bg.inputs[1].default_value = 0.5
    bpy.ops.mesh.primitive_plane_add(size=length * 150, location=(0, 0, -0.00015 * length))
    floor = bpy.context.object
    floor.name = "Studio floor"
    mat = bpy.data.materials.new("Studio floor")
    mat.use_nodes = True
    nt = mat.node_tree
    ns = nt.nodes
    lk = nt.links.new
    ao = ns.new("ShaderNodeAmbientOcclusion")
    ao.samples = 12
    ao.inputs["Distance"].default_value = 0.165 * length
    ambient = ns.new("ShaderNodeMath")
    ambient.operation = "POWER"
    ambient.inputs[1].default_value = 3.5
    lk(ao.outputs["AO"], ambient.inputs[0])
    rgb = ns.new("ShaderNodeMixRGB")
    rgb.inputs[1].default_value = (0.015, 0.017, 0.02, 1)
    rgb.inputs[2].default_value = (0.91, 0.937, 0.975, 1)
    lk(ambient.outputs[0], rgb.inputs[0])
    emit = ns.new("ShaderNodeEmission")
    emit.inputs["Strength"].default_value = 3.7
    lk(rgb.outputs[0], emit.inputs[0])
    lk(emit.outputs[0], ns.get("Material Output").inputs[0])
    floor.data.materials.append(mat)
    floor.visible_diffuse = False
    floor.visible_glossy = False
    path.parent.mkdir(exist_ok=True, parents=True)
    scene.render.filepath = str(path.resolve())
    bpy.ops.render.render(write_still=True)


def test():
    module, slug, *args = sys.argv[sys.argv.index("--") + 1 :]
    scene = start()
    m = get_assets(module)[slug]
    ob, v, t = compile_one(slug, m)
    studio(
        scene,
        m,
        v,
        HERE.parent / "test" / (slug + ".png"),
        int(args[0]) if args else 540,
        5,
        float(args[1]) if len(args) > 1 else None,
    )


if __name__ == "__main__":
    test()
