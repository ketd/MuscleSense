# 肌感离线素材

在仓库根目录运行以下命令。制作动作需要 Python 3.12 及下方的依赖。生成动作列表预览需要 C++17 编译器。重建备用部位图需要 Blender。

```sh
python3.12 -m venv build/atlas-env
source build/atlas-env/bin/activate
python -m pip install -r tools/atlas/requirements.txt
```

## 生成交互动作

从仓库根目录执行。以下命令会更新 content 目录中的 MSA 资源。验证脚本检查动作清单、男女模型文件、关键帧范围、着色、落地、帧间连续性和默认倍率下的全角度取景。

```sh
python tools/atlas/live.py
python tools/atlas/previews.py
python tools/atlas/apparatus.py
python tools/atlas/verify_live.py
```

可使用 `--exercise incline-press --model female --output build/poses` 单独生成一个姿势序列。若希望在 Blender 中直接查看，用以下命令把已生成的动作转换为含颜色和形态键动画的标准 GLB。省略 `--exercise` 导出全部。

```sh
python tools/atlas/export_live_glb.py --exercise lat-pulldown --output build/glb
```

### 动作绑定

- `motion.py` 将 human-muscle-rig 的骨骼权重转移到两套 Fit Mit With 网格。俯卧撑和深蹲从原动作片段中提取下降轨迹，按移动距离重新采样。平板支撑调整前臂落点并在躯干叠加呼吸起伏。
- `curl.py` 与 `strength.py` 计算握持、前臂旋转与肩肘轨迹。几何体在 `gear.py` 根据手掌坐标系与器械节点轴心放置。上斜卧推使用 `pressing.py` 匹配靠背角度，坐垫调平。杠铃弯举使用空杆，俯身划船装有左右配重。
- `leg_extension.py` 将伸缩杆与小腿长度匹配，算出各姿态的滚垫位置。`pulldown.py` 按拉杆位置求解手肘与握点，让拉索、动滑轮与配重同步。机器与人体随相同的时间参数运动，未加入实时物理约束或逐指碰撞。
- `live.py` 组装网格，固定拓扑，生成相机、颜色与关键帧。坐标用米表示，Y 向上。App 运行时无需 Blender 或 Python。

- `floorwork.py` 计算平卧推凳、踏板和训练垫上的姿势。`leg_press.py`、`leg_curl.py`、`chest_press.py` 和 `cable_fly.py` 将机器部件与四肢关联。`deadlift.py` 处理壶铃与六角杠的不同握距和起始高度。
- `previews.py` 在每个场景选择代表性姿态，调用本地 C++ 光栅化器为列表生成两种体型的 288 × 288 PNG。旧的 `thumbnails.py` 只负责备用部位图。

### 器械图鉴与新动作

`upper_plus.py`、`lower_plus.py`、`cable_plus.py` 和 `studio_plus.py` 各自通过 LESSONS 注册动作类和取景参数。动作在 `content/exercises.json` 中配置中文信息，`equipmentIds` 引用器械 ID，`equipment` 是界面筛选名称。每个动作类应返回对应体型的固定拓扑和设备姿态。只有完成设备 GLB 导出后，才能生成相应动作。

`apparatus.py` 从 `tools/equipment/guide.json`、`groups.json`、器械 GLB、单件信息和渲染图构建 `content/equipment.json`、`gear-*.msa` 与 `gear-*.png`。每台器械单独使用一个关键姿态，在原生渲染器里支持旋转和缩放。动作关联索引由构建工具生成。动作导出程序会跳过这些单姿态资产。

仓库包含应用尺寸的预览图。没有本地高分辨率渲染图时，`apparatus.py` 会沿用现成预览。更改器械外观后，请按[器械建模说明](../equipment/README.md)重新渲染，将单件 PNG 放入 `artwork/equipment/renders/` 后再运行脚本。

### MSZ1 无损压缩

0.4.0 及之后的 .msa 文件以 `MSZ1` 开头，随后为小端 UInt32 原始字节数及 raw DEFLATE 压缩流。解压后按下方布局读出 MSA1 网格。拓扑、颜色和第一帧原样存储，后续帧的每条记录都是与上一帧对应记录的逐位异或值。解码时按正序与上一帧已恢复的记录异或。Python 生成器会执行完整回读校验。Swift 与 Kotlin 均兼容早期未压缩文件，按需解码当前动作。

### MSA1 数据格式

每个场景用小端序存储。前 48 字节为 `<4s3I8f`，依次包含魔数 MSA1、顶点数 N、索引数 I、关键帧数 K、完整往返秒数、取景宽度、初始方位角与仰角（度）、地面 Y、阴影中心 X 和 Z、阴影半径。其后依次为 I 个 UInt32 三角形索引、N 个 RGBA8 颜色（sRGB，A 表示表面高光强度）、K 组各 N 个 8 字节顶点。每个顶点的前三个 Int16 除以 16384 得到位置，最后两个 Int8 除以 127 得到八面体编码法线。

每段从起始到顶点只保存一次。给定进度 p，取 `(K - 1) * (0.5 - 0.5 * cos(2πp))` 的相邻两帧。Metal 与 OpenGL ES 在顶点着色器中混合位置和解码后的法线，再应用独立的相机变换。暂停、调速、进度定位和切换视角都不需要重新生成动作。

## 重建图谱与缩略图

第一条命令重写 `content/atlas-{male,female}.bin`。后两条命令读取对应图谱并更新 iOS 和 Android 的动作缩略图。

```sh
python tools/atlas/prepare_atlas.py
blender -b --factory-startup --python-exit-code 1 -P tools/atlas/thumbnails.py -- male
blender -b --factory-startup --python-exit-code 1 -P tools/atlas/thumbnails.py -- female
```

素材采用 CC BY-SA 4.0。GLB 内嵌 [署名与改编说明](../../content/CREDITS.txt)，分发时请一并保留上游署名和许可。颜色标示训练关注区域，不能据此推算实际肌肉激活量。
