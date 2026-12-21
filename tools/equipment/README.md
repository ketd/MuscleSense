# 肌感器械建模工具

原始几何体在本地按米生成。建模、导出、渲染及尺寸核对在 Blender 5.3.0 中验证过，无需下载厂商模型或外部贴图。所有命令均从此目录运行，`out` 指向输出目录；重复导出会替换同名文件。

## 单件

```sh
out="$PWD/generated"
blender -b --factory-startup --python-exit-code 1 -P export.py -- racks "$out" 1024 22 smith-machine
```

参数依次为器械模块、输出目录、方图边长、Cycles 采样数和可选的器械 ID。省略 ID 会处理整个模块。边长为 0 时跳过渲染。支持空格分隔的多个 ID。

## 批量构建

```sh
set -e
out="$PWD/generated"
for module in freeweights racks cables legs cardio studio conditioning upper_plus lower_plus cable_plus
do
  blender -b --factory-startup --python-exit-code 1 -P export.py -- "$module" "$out" 1024 22
done
blender -b --factory-startup --python-exit-code 1 -P library.py -- "$out"
blender -b --factory-startup --python-exit-code 1 -P verify.py -- "$out"
python3 catalog.py "$out"
```

`kit.py` 定义几何体、材质与轴心，模型模块涵盖自由重量、训练架、上肢、腿部、拉索、有氧和功能训练。`build.py` 按部件合并网格并设置摄影棚。`library.py` 从单件 Blender 工程组合展示场景。模型通过根物体和直接子物体分组，调整父子关系后应同步修改坐标检查与索引逻辑。

`verify.py` 核对单件包围盒、GLB 面数、USDZ 比例与各部件轴心，重新打开合集检查器械间的网格相交。单件内部允许螺栓与结构件等互相嵌合。新增器械后，将 ID 补到 `groups.json` 并在 `guide.json` 写入用法、别名和调节提示。合集按分组和尺寸自动排布。

## 可选的总览图和格式检查

只在重新生成总览图或运行额外的格式检查时需要 Node.js。总览图使用 macOS 的冬青黑体简体中文和 Helvetica 字体。其他平台可在 `sheet.cjs` 中替换字体位置。

```sh
npm install --no-save --no-package-lock @resvg/resvg-js@2.6.2 gltf-validator@2.0.0-dev.3.10
node sheet.cjs "$out" ../../content
node check.cjs "$out"
for file in "$out"/usdz/*.usdz "$out"/MuscleSense-Gym.usdz
do
  usdchecker --arkit "$file"
done
```
