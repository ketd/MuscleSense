# 肌感 · 3D 动作校准记录

## 0.5.0 · 新增 38 项动作

新增动作沿用专业机构、厂商说明和公开教学材料，具体链接见[器械与动作对照表](DIRECTORY.md)。分别对两种体型进行姿态采样。数字描述这套模型，只用于版本和几何检查。未经过真人动捕拟合或教练逐项审校。器械和身体之间按选定接触点匹配，并非实时碰撞或受力模拟。手脚使用简化表面。

| 动作组 | 每种体型的采样 | 核对内容 |
| --- | ---: | --- |
| 11 项固定器械及辅助训练 | 每项 31 个姿势 | 肘腕方向、器械行程、支撑接触。调整臀推与背伸的握点后，臀推髋垫接触偏差约 1.4 和 2.3 毫米。 |
| 4 项坐姿下肢训练 | 每项 31 个姿势 | 内收、外展、腿弯举的膝侧轨迹和配重位置。坐姿提踵检查足底支点及膝垫行程。 |
| 5 项拉索、双杠和健腹轮动作 | 每项 35 个姿势 | 滑索与配重同步、握把与关节位置，健腹轮检查膝盖着地和轮体前滚。 |
| 18 项自由重量、架上及地面动作 | 每项 21 个姿势 | 左右握持、轨迹连续、史密斯机导轨方向、引体向上的握杆及上臂长度、箱式深蹲的接触高度。 |

以下检查命令在仓库根运行。全量验证另读出压缩包并检查设备和教程之间的双向索引、姿态数、顶点、运动包围范围、法线、着色与落地。

```sh
python tools/atlas/check_upper_plus.py
python tools/atlas/check_lower_plus.py
python tools/atlas/check_cable_plus.py
python tools/atlas/check_studio_plus.py
python tools/atlas/verify_live.py
```

## 0.4.0 · 新增 11 项动作

本版为新增动作分别制作男女两套姿态。表中数值是这套动画模型和器械的几何测量，仅用于版本复查。专业机构的公开教学资料用于核对姿势与动作顺序。模型未经真人动捕拟合或教练逐项签核，关节活动范围、重量标识与器械设置均为示例。

| 动作 | 主要检查项 | 动作参考 |
| --- | --- | --- |
| 45° 倒蹬 | 检查脚跟与前掌贴合、髋背支撑、退回时的膝部弯曲。两版滑车沿 45° 导轨移动约 176 和 173 毫米。 | [PureGym](https://www.puregym.com/exercises/legs/quad-exercises/leg-presses/45-degree-leg-press/) |
| 俯卧腿弯举 | 膝关节对齐转轴，踝后滚垫随小腿移动。杠杆转动约 86°，选中的配重移动约 186 毫米。 | [PureGym](https://www.puregym.com/exercises/legs/hamstring-exercises/hamstring-curls/lying-leg-curl/) |
| 坐姿器械推胸 | 检查握把和手掌接触、靠背支撑、肘部伸展与配重同步，两版推出端肘内角均约 160°。 | [PureGym](https://www.puregym.com/exercises/chest/bench-press/seated-chest-press/) |
| 站姿绳索夹胸 | 两列立柱各向外移 525 毫米，构成加宽版龙门架。双手沿弧线收拢，肘角变化在 0.5° 以内。复核了绳索、D 形把和配重的运动。 | [ACE](https://www.acefitness.org/resources/everyone/exercise-library/160/standing-chest-fly/) |
| 六角杠硬拉 | 使用高把手和两侧带锁扣杠铃片。核对双脚与侧梁间距、站起时的肩髋运动和双手握持。 | [PureGym](https://www.puregym.com/us/blog/how-to-deadlift-with-proper-form-a-step-by-step-guide) |
| 壶铃硬拉 | 双手握住同一提梁，铃体从两脚之间起落。核对手臂自然伸展、腿部间隙和足底接触。 | [ACE](https://www.acefitness.org/resources/pros/expert-articles/5269/how-to-get-started-with-kettlebells/) |
| 平板哑铃卧推 | 保持双脚落地，头、上背和臀部贴住凳垫。腕与肘的水平偏移小于 16 毫米。 | [PureGym](https://www.puregym.com/exercises/chest/bench-press/dumbbell-bench-press/) |
| 平板哑铃飞鸟 | 确认两臂沿弧线打开，掌心相对，肘角变化小于 1°。核对头背与坐垫支撑。 | [ACE](https://www.acefitness.org/resources/everyone/exercise-library/21/lying-chest-fly/) |
| 仰卧臀桥 | 按固定肩部支点和踝部位置求解膝髋轨迹。核对头、上背和四肢支撑，髋部抬起后受控回落。 | [ACE](https://www.acefitness.org/resources/everyone/exercise-library/49/glute-bridge/) |
| 上斜俯卧撑 | 双手固定于 200 毫米踏面，脚尖在地面支撑。核对下降过程中手掌没有滑出踏板。 | [PureGym](https://www.puregym.com/exercises/chest/press-up/incline-push-ups/) |
| 站姿提踵 | 复核前脚掌保持在踏面、脚跟抬起和控制回落。示范范围从踏面高度开始。 | [PureGym](https://www.puregym.com/exercises/legs/calf-exercises/calf-raises/) |

### 复查命令

按 tools/atlas/README.md 安装依赖后，从仓库根目录运行。腿部机械检查采样 31 个姿势，胸部机械及硬拉各 51 个，平凳、垫上与踏板动作各 21 个。手足外壳和机械传动是视觉简化，离散采样无法排除任意时刻的细小穿插。

```sh
python tools/atlas/check_leg_machines.py
python tools/atlas/check_chest_machines.py
python tools/atlas/check_deadlift.py
python tools/atlas/check_floorwork.py
python tools/atlas/verify_live.py
```

## 0.3.1 · 原有 11 项动作

本轮对照了专业机构公开的分步说明、视频页面的讲解文字、教学图和器械厂商的调节指南。每个动作均检查男女两套三维模型。11 个动作中修改了 9 个，另外 2 个保留原动画。所有动作都更新了中文提示。

**如何理解数字**　表中角度与距离来自本项目的骨架、网格和器械轴心。数值仅用于比较 0.3.0 和 0.3.1，不是训练者需要达到的标准。未用专业运动员的三维动捕数据拟合，也没有教练或临床人员逐项签核。不同体型、活动度与器械结构都会改变合适的动作范围。

### 主要调整

| 动作 | 核对要点与模型变更 | 参考资料 |
| --- | --- | --- |
| 俯卧撑 | 重新求解肩、肘、腕位置，手掌和脚尖提供支撑。起始肘内角从 165.7° 增至 174.1°。底部胸大肌最低网格点的离地距离，男版从 19.7 降至 11.4 厘米，女版从 20.5 降至 12.6 厘米。 | [ACE](https://www.acefitness.org/resources/everyone/exercise-library/41/push-up/) · [HSS](https://news.hss.edu/should-you-start-doing-push-ups-every-day-and-how-to-get-the-proper-form/) |
| 徒手深蹲 | 在保留膝踝路径、脚跟和前脚掌接触的前提下增加髋部下降幅度。底部大腿骨架轴线高于水平面的角度由 19.4° 降至 6.7°。提示中强调在能稳定控制的范围内下蹲。 | [ACE](https://www.acefitness.org/resources/everyone/exercise-library/135/bodyweight-squat/) |
| 哑铃弯举 | 对照大学教学图中的自然下垂与屈肘姿势，稳定上臂，调整起点并给哑铃头留出空间。起始肘内角男版 158.0° → 173.5°，女版 157.3° → 170.5°。 | [田纳西大学健康科学中心分解图](https://uthsc.edu/studentsuccess/campus-rec/documents/bicep-curls.pdf) · [Mayo Clinic](https://www.mayoclinic.org/healthy-lifestyle/fitness/multimedia/biceps-curl/vid-20084675) |
| 哑铃锤式弯举 | 保留掌心相对的中立握法，减少起始屈肘，固定肘部。把两套模型的前臂外展量分开调节，检查哑铃头与大腿的间隙。 | [ACE](https://www.acefitness.org/resources/everyone/exercise-library/10/hammer-curl/) |
| 站姿杠铃弯举 | 固定双手握距和肘部位置。起始肘内角从两版约 155° 增至约 168°，核对下放过程中的杆身间隙。 | [Mayo Clinic](https://www.mayoclinic.org/healthy-lifestyle/fitness/multimedia/biceps-curl/vid-20084678) |
| 哑铃侧平举 | 抬臂初期让哑铃前端保持水平，接近肩高才逐渐上旋。峰值抬臂约 89.5°，哑铃前端上旋约 5°。 | [ACE](https://www.acefitness.org/resources/everyone/exercise-library/26/lateral-raise/) |
| 上斜哑铃卧推 | 保持本例 40° 凳角，校正头、上背、臀部的支撑位置。腕心相对肘心的最大水平偏移，男版由 24.6 毫米降至 12.1 毫米，女版由 24.3 毫米降至 12.1 毫米。凳角参考 PureGym，接触点和手腕控制参考 ACE。 | [PureGym](https://www.puregym.com/exercises/chest/bench-press/incline-dumbbell-press/) · [ACE](https://www.acefitness.org/resources/everyone/exercise-library/25/incline-chest-press/) |
| 坐姿腿屈伸 | 调整轴座及滚垫连杆。模型膝关节中心在侧面到转轴的距离由 39.8 毫米降至 0.0 毫米。滚垫保持约 1 毫米的软垫压入量。厂商资料用于核对定位原则，模型与参考页的器械型号不同。 | [HOIST 原厂说明](https://www.hoistfitness.com/pages/hd-3400-leg-extension-leg-curl) · [PureGym](https://www.puregym.com/exercises/legs/quad-exercises/leg-extensions/) |
| 宽握高位下拉 | 调整起始伸展、肘部方向和握把倾角。起始肘内角约 158° → 172°。手掌方向与前臂的最大夹角，男版约 32° → 16.2°，女版约 30° → 15.9°。检查拉杆、缆绳与配重联动，终点靠近上胸。 | [Mayo Clinic](https://www.mayoclinic.org/healthy-lifestyle/fitness/multimedia/lat-pull-down/vid-20084683) · [PureGym](https://www.puregym.com/exercises/back/lat-exercises/wide-grip-lat-pulldown/) |

### 保留原动画的两项

- [平板支撑](https://www.acefitness.org/resources/everyone/exercise-library/32/front-plank/)核对了前臂与脚尖支撑、肩肘位置和躯干排列。绑定骨架肘内角约 91.5°，侧面髋点距肩踝连线约 0.8 毫米。保留原来的静态保持和轻微呼吸起伏。
- [杠铃俯身划船](https://www.puregym.com/exercises/back/rows/barbell-bent-over-row/)核对了躯干稳定、肘部向后移动、握距和杆身与腹部间隙。男、女版起始肘内角分别约 174.8°、175.3°。保留正握向腹部拉动的路径。

### 原版复查方法与边界

在仓库根目录按 tools/atlas/README.md 安装依赖，再执行下列命令。检查脚本使用模型的关节中心、选定表面网格和器械几何量。弯举与划船取 25 个姿势，腿屈伸与下拉取 51 个姿势，卧推和侧平举检查 101 个轨迹点与关键帧。骨架测量发生在动作生成阶段，MSA 检查还会读取最终量化的姿势数据。

```sh
python tools/atlas/check_bodyweight.py
python tools/atlas/check_arms.py
python tools/atlas/check_press.py
python tools/atlas/check_machines.py
python tools/atlas/verify_live.py
```

离散采样不能排除所有关节或软组织的穿插。手足为简化外壳，肌群颜色表示教学关注区域，没有测量肌电、关节受力或个体活动度。对照图使用同一机位、相同比例的项目网格渲染，不包含第三方示范者图像。
