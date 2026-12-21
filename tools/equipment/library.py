"""Compose a real-scale collection from individual asset files, without lights or floor meshes."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build import start, bpy, Vector, sin, cos, radians, np

# Coordinates describe the display layout, not required training clearances.
import json


def layout(root):
    # Machine centres are placed by measured extents. Pad the end rows to keep the
    # free weights visible without allocating full bays to handheld implements.
    groups = json.loads(Path(__file__).with_name("groups.json").read_text())
    sizes = {f.stem: json.loads(f.read_text())["sizeXYZ"] for f in (root / "info").glob("*.json")}
    items = {}
    rows = []
    for _, *keys in groups:
        rows.append((keys, max(sizes[key][1] for key in keys)))
    y = sum(h + 0.52 for _, h in rows) * 0.5
    for keys, height in rows:
        y -= height / 2 + 0.26
        x = -sum(max(0.89, sizes[key][0]) + 0.57 for key in keys) / 2
        for key in keys:
            width = max(0.89, sizes[key][0]) + 0.57
            x += width / 2
            items[key] = (x, y, 0)
            x += width / 2
        y -= height / 2 + 0.26
    return items


def assemble(root):
    LAYOUT = layout(root)
    scene = start()
    scene.name = "MuscleSense Studio"
    vertices = []
    for slug, (x, y, angle) in LAYOUT.items():
        with bpy.data.libraries.load(str(root / "blend" / (slug + ".blend")), link=False) as (src, dst):
            assert slug in src.collections
            dst.collections = [slug]
        collection = dst.collections[0]
        scene.collection.children.link(collection)
        for o in collection.objects:
            if not o.parent:
                o.location = (x, y, 0)
                o.rotation_euler.z = radians(angle)
            # Reuse the same library of surface finishes across the scene.
            for slot in o.material_slots:
                name = slot.material.name.partition(".")[0]
                if name in bpy.data.materials:
                    slot.material = bpy.data.materials[name]
    bpy.context.view_layer.update()
    for mat in list(bpy.data.materials):
        if not mat.users:
            bpy.data.materials.remove(mat)
    for ob in scene.objects:
        vertices.extend([tuple(ob.matrix_world @ v.co) for v in ob.data.vertices])
        ob.select_set(False)
    cloud = np.array(vertices)
    print(
        "SCENE",
        len(scene.objects),
        len(scene.collection.children),
        cloud.min(axis=0),
        cloud.max(axis=0),
        flush=True,
    )
    assert len(scene.collection.children) == len(LAYOUT)
    a = radians(18)
    e = radians(46)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                sp = area.spaces.active
                sp.overlay.show_overlays = False
                sp.shading.color_type = "MATERIAL"
                sp.shading.show_cavity = True
                sp.shading.cavity_type = "WORLD"
                sp.region_3d.view_distance = 19.0
                sp.region_3d.view_perspective = "ORTHO"
                sp.region_3d.view_location = (0.15, -0.73, 0.95)
                sp.region_3d.view_rotation = (
                    -Vector((sin(a) * cos(e), -cos(a) * cos(e), sin(e)))
                ).to_track_quat("-Z", "Y")
    bpy.ops.wm.usd_export(
        filepath=str(root / "MuscleSense-Gym.usdz"),
        export_animation=False,
        export_uvmaps=False,
        export_materials=True,
        export_normals=True,
        export_custom_properties=False,
        export_lights=False,
        export_cameras=False,
        convert_world_material=False,
        convert_orientation=True,
        triangulate_meshes=True,
        root_prim_path="/MuscleSense",
        convert_scene_units="METERS",
        generate_materialx_network=False,
        export_subdivision="IGNORE",
    )
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(root / "MuscleSense-Gym.blend"), compress=True)
    return scene, cloud


if __name__ == "__main__":
    root = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
    assemble(root)
