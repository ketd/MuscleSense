"""Compile model metadata, local links and reference pages using standard Python."""

from pathlib import Path
import sys, json

here = Path(__file__).resolve().parent
root = Path(sys.argv[1]).resolve()
groups = json.loads((here / "groups.json").read_text())
models = []


def save(obj, p):
    p.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


heading = """# 肌感 · 健身器械库

[查看总览](MuscleSense-Gym.png)　·　[Blender 合集](MuscleSense-Gym.blend)　·　[USDZ 合集](MuscleSense-Gym.usdz)　·　[模型索引](catalog.json)

{count} 件器械按同一比例放置，分为 {parts} 个部件。合集用于查看器械之间的比例，单件文件适合摆放人物、制作动作或在应用中按需加载。单件渲染图为便于观察做了独立取景。

- 在 Blender 的大纲视图按器械名称选择集合。移动 `_base` 根物体会带动整件器械，旋转或平移其子物体可调整座垫、滑座等部件。调整支撑杆、踏板等时需要手动对齐。绳索、跑带和传动机构按静态状态展示，文件未包含动作动画、物理约束或自动联动。
- 单件以米为单位，原点位于外接框底面中心。表格为成品模型的外接尺寸，包含端盖、插销等突出件，四舍五入到毫米。图上重量及仪表读数仅用于外观展示。
- Blender 的 Z 轴向上，`sizeXYZ` 与 `pivot` 使用此坐标系。GLB 和 USDZ 的 Y 轴向上，世界坐标对应 `(x, z, -y)`。USDZ 通过根节点旋转实现轴转换。索引中 `pivotYUp` 表示单件摆在原点时的世界坐标，`usdPath` 指向对应变换节点。
- 模型按下列厂商产品图和公开规格重新建模，结构、配色、细节和比例均有调整。参考页用于追溯造型和尺寸，不代表厂商提供模型。模型适用于视觉演示，不用于加工、承重计算或场地安全规划。

## 模型和参考资料

点器械名称查看 1024 × 1024 渲染图。每行可直接打开三种格式，最右侧链接指向厂商页面。

| 编号 | 名称 | 宽 × 深 × 高（mm） | 部件 | 单件文件 | 参考 |
| --- | --- | --- | ---: | --- | --- |
"""
count = sum(len(g) - 1 for g in groups)
parts = sum(
    len(json.loads((root / "info" / (slug + ".json")).read_text())["parts"])
    for group in groups
    for slug in group[1:]
)
lines = [heading.format(count=count, parts=parts).rstrip()]
notes = ["", "## 部件调节说明", ""]
for cat, *ids in groups:
    notes.extend(["### " + cat, ""])
    for slug in ids:
        item = json.loads((root / "info" / (slug + ".json")).read_text())
        item["category"] = cat
        files = {k: f"{k}/{slug}.{k}" for k in ("blend", "glb", "usdz")}
        item["files"] = {**files, "render": f"renders/{slug}.png"}
        for path in item["files"].values():
            assert (root / path).is_file()
        base = slug.replace("-", "_") + "_base"
        for p in item["parts"]:
            x, y, z = p["pivot"]
            p["pivotYUp"] = [x, z, -y if y else 0.0]
            p["usdPath"] = (
                "/MuscleSense/"
                + base
                + ("" if p["name"] == "base" else "/" + p["node"].replace("-", "_"))
            )
        models.append(item)
        title = item["name"]
        links = " · ".join(f"[{k.upper()}]({path})" for k, path in files.items())
        refs = " · ".join(f"[{name}]({url})" for name, url in item["refs"])
        sizes = " × ".join(str(round(n * 1000)) for n in item["sizeXYZ"])
        lines.append(
            f"| {len(models):02d} | [{title}](renders/{slug}.png) | {sizes} | {len(item['parts'])} | {links} | {refs} |"
        )
        notes.append(f"- [**{title}**](info/{slug}.json)　{item['note']}")
    notes.append("")
save(
    dict(unit="m", axes=dict(blender="Z_UP", glb="Y_UP", usdz="Y_UP"), models=models),
    root / "catalog.json",
)
(root / "README.md").write_text("\n".join(lines + notes), encoding="utf-8")
