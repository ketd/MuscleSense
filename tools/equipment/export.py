"""Build single-model GLB, USDZ and source files. Invoke inside Blender."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build import start, compile_one, get_assets, studio, bpy, Vector, sin, cos, radians, np, json


def output(model, slug, root, size=0, samples=16):
    scene = start()
    objs, cloud, n = compile_one(slug, model)
    for folder in ["glb", "usdz", "blend", "info", "renders"]:
        (root / folder).mkdir(parents=True, exist_ok=True)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    # All exports use the very same evaluated meshes. Ground-centred at real scale.
    bpy.ops.export_scene.gltf(
        filepath=str(root / "glb" / (slug + ".glb")),
        export_format="GLB",
        export_cameras=False,
        export_lights=False,
        export_extras=True,
        export_apply=True,
        export_yup=True,
        export_animations=False,
        export_texcoords=False,
        export_tangents=False,
        export_attributes=False,
        export_materials="EXPORT",
        export_normals=True,
    )
    bpy.ops.wm.usd_export(
        filepath=str(root / "usdz" / (slug + ".usdz")),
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
    meta = {k: v for k, v in model.items() if k != "build"}
    meta.update(
        id=slug,
        triangles=n,
        sizeXYZ=[round(x, 5) for x in np.ptp(cloud, axis=0)],
        parts=[dict(name=o["assembly"], node=o.name, pivot=[round(d, 6) for d in o.location]) for o in objs],
    )
    (root / "info" / (slug + ".json")).write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n")
    bpy.ops.object.select_all(action="DESELECT")
    ctrl = bpy.context.scene
    ctrl.name = slug
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                sp = area.spaces.active
                sp.overlay.show_overlays = False
                sp.shading.color_type = "MATERIAL"
                sp.shading.show_cavity = True
                sp.shading.cavity_type = "WORLD"
                sp.region_3d.view_distance = max(np.ptp(cloud, axis=0)) * 1.73
                sp.region_3d.view_perspective = "ORTHO"
                sp.region_3d.view_location = (0, 0, cloud[:, 2].max() * 0.5)
                a = radians(meta["angle"])
                e = radians(meta["elevation"])
                sp.region_3d.view_rotation = (
                    -Vector((sin(a) * cos(e), -cos(a) * cos(e), sin(e)))
                ).to_track_quat("-Z", "Y")
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(root / "blend" / (slug + ".blend")), compress=True)
    if size:
        studio(scene, model, cloud, root / "renders" / (slug + ".png"), size, samples)


if __name__ == "__main__":
    module, output_dir, size, samples, *slugs = sys.argv[sys.argv.index("--") + 1 :]
    assets = get_assets(module)
    for key in slugs or assets.keys():
        output(assets[key], key, Path(output_dir).resolve(), int(size), int(samples))
