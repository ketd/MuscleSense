# 肌感 · 健身器械库

[查看总览](MuscleSense-Gym.png)　·　[重建 Blender 工程](../../tools/equipment/README.md)　·　[USDZ 合集](MuscleSense-Gym.usdz)　·　[模型索引](catalog.json)

48 件器械按同一比例放置，分为 171 个部件。合集用于查看器械之间的比例，单件文件适合摆放人物、制作动作或在应用中按需加载。单件渲染图为便于观察做了独立取景。

- 在 Blender 的大纲视图按器械名称选择集合。移动 `_base` 根物体会带动整件器械，旋转或平移其子物体可调整座垫、滑座等部件。调整支撑杆、踏板等时需要手动对齐。绳索、跑带和传动机构按静态状态展示，文件未包含动作动画、物理约束或自动联动。
- 单件以米为单位，原点位于外接框底面中心。表格为成品模型的外接尺寸，包含端盖、插销等突出件，四舍五入到毫米。图上重量及仪表读数仅用于外观展示。
- Blender 的 Z 轴向上，`sizeXYZ` 与 `pivot` 使用此坐标系。GLB 和 USDZ 的 Y 轴向上，世界坐标对应 `(x, z, -y)`。USDZ 通过根节点旋转实现轴转换。索引中 `pivotYUp` 表示单件摆在原点时的世界坐标，`usdPath` 指向对应变换节点。
- 模型按下列厂商产品图和公开规格重新建模，结构、配色、细节和比例均有调整。参考页用于追溯造型和尺寸，不代表厂商提供模型。模型适用于视觉演示，不用于加工、承重计算或场地安全规划。

## 模型和参考资料

点器械名称查看应用预览。每行提供 GLB 与 USDZ 两种格式，最右侧链接指向厂商页面。

| 编号 | 名称 | 宽 × 深 × 高（mm） | 部件 | 单件文件 | 参考 |
| --- | --- | --- | ---: | --- | --- |
| 01 | [坐姿推胸机](../../content/gear-chest-press.png) | 1491 × 967 × 1486 | 5 | [GLB](glb/chest-press.glb) · [USDZ](usdz/chest-press.usdz) | [Life Fitness · Insignia Series Chest Press](https://www.lifefitness.com/en-gb/catalog/strength-training/selectorized/insignia-series-chest-press) |
| 02 | [蝴蝶夹胸机](../../content/gear-pec-deck.png) | 1935 × 1744 × 2019 | 5 | [GLB](glb/pec-deck.glb) · [USDZ](usdz/pec-deck.usdz) | [Life Fitness · Insignia Pectoral Fly / Rear Deltoid](https://www.lifefitness.com/en-us/catalog/strength-training/selectorized/insignia-series-pectoral-fly-rear-deltoid) |
| 03 | [坐姿推肩机](../../content/gear-shoulder-press.png) | 1629 × 1644 × 1500 | 5 | [GLB](glb/shoulder-press.glb) · [USDZ](usdz/shoulder-press.usdz) | [Life Fitness · Insignia Shoulder Press](https://www.lifefitness.com/en-us/catalog/strength-training/selectorized/insignia-series-shoulder-press) |
| 04 | [侧平举机](../../content/gear-lateral-machine.png) | 1508 × 1338 × 1476 | 5 | [GLB](glb/lateral-machine.glb) · [USDZ](usdz/lateral-machine.usdz) | [Life Fitness · Insignia Lateral Raise](https://www.lifefitness.com/en-us/catalog/strength-training/selectorized/insignia-series-lateral-raise) |
| 05 | [双杠臂屈伸架](../../content/gear-dip-station.png) | 695 × 964 × 1342 | 1 | [GLB](glb/dip-station.glb) · [USDZ](usdz/dip-station.usdz) | [Body-Solid · GDIP59](https://bodysolid.com/body-solid-dip-station) |
| 06 | [助力引体双杠机](../../content/gear-assisted-chin-dip.png) | 1664 × 1650 × 2195 | 5 | [GLB](glb/assisted-chin-dip.glb) · [USDZ](usdz/assisted-chin-dip.usdz) | [Life Fitness · Insignia Assist Dip Chin](https://www.lifefitness.com/en-us/catalog/strength-training/selectorized/insignia-series-assist-dip-chin) |
| 07 | [高位下拉与低位划船机](../../content/gear-lat-pulldown.png) | 1185 × 1896 × 2156 | 6 | [GLB](glb/lat-pulldown.glb) · [USDZ](usdz/lat-pulldown.usdz) | [Life Fitness · Axiom Series Lat Pulldown/Low Row](https://www.lifefitness.com/en-us/catalog/strength-training/selectorized/axiom-series-lat-pulldown-low-row) |
| 08 | [坐姿划船机](../../content/gear-seated-row.png) | 1594 × 1612 × 1486 | 6 | [GLB](glb/seated-row.glb) · [USDZ](usdz/seated-row.usdz) | [Life Fitness · Insignia Row](https://www.lifefitness.com/en-us/catalog/strength-training/selectorized/insignia-series-row) |
| 09 | [低位划船机](../../content/gear-low-row.png) | 1301 × 1857 × 1706 | 7 | [GLB](glb/low-row.glb) · [USDZ](usdz/low-row.usdz) | [Life Fitness · Signature Row](https://www.lifefitness.com/en-us/catalog/strength-training/cable-machines-functional-trainers/signature-series-row) |
| 10 | [单柱拉力器](../../content/gear-cable-column.png) | 1447 × 1400 × 2336 | 8 | [GLB](glb/cable-column.glb) · [USDZ](usdz/cable-column.usdz) | [Life Fitness · Signature Cable Column](https://www.lifefitness.com/en-us/catalog/strength-training/cable-machines-functional-trainers/signature-series-cable-column) |
| 11 | [双滑轮龙门架](../../content/gear-functional-trainer.png) | 1526 × 1055 × 2063 | 9 | [GLB](glb/functional-trainer.glb) · [USDZ](usdz/functional-trainer.usdz) | [REP Fitness · Arcadia Functional Trainer](https://repfitness.com/products/arcadia-functional-trainer) |
| 12 | [固定配重弯举机](../../content/gear-preacher-machine.png) | 1586 × 1599 × 1476 | 5 | [GLB](glb/preacher-machine.glb) · [USDZ](usdz/preacher-machine.usdz) | [Life Fitness · Insignia Biceps Curl](https://www.lifefitness.com/en-us/catalog/strength-training/selectorized/insignia-series-biceps-curl) |
| 13 | [45° 倒蹬机](../../content/gear-leg-press.png) | 1634 × 2364 × 1461 | 3 | [GLB](glb/leg-press.glb) · [USDZ](usdz/leg-press.usdz) | [Hammer Strength · Plate Loaded Linear Leg Press](https://www.lifefitness.com/en-eu/catalog/strength-training/plate-loaded/plate-loaded-linear-leg-press) |
| 14 | [哈克深蹲机](../../content/gear-hack-squat.png) | 1528 × 2105 × 1606 | 2 | [GLB](glb/hack-squat.glb) · [USDZ](usdz/hack-squat.usdz) | [Hammer Strength · Plate Loaded Hack Squat](https://www.lifefitness.com/en-eu/catalog/strength-training/plate-loaded/hack-squat) |
| 15 | [坐姿腿屈伸机](../../content/gear-leg-extension.png) | 1084 × 1526 × 1481 | 3 | [GLB](glb/leg-extension.glb) · [USDZ](usdz/leg-extension.usdz) | [Life Fitness · Insignia Series Leg Extension](https://www.lifefitness.com/en-us/catalog/strength-training/selectorized/insignia-series-leg-extension) |
| 16 | [俯卧腿弯举机](../../content/gear-leg-curl.png) | 1086 × 1640 × 1481 | 2 | [GLB](glb/leg-curl.glb) · [USDZ](usdz/leg-curl.usdz) | [Life Fitness · Insignia Series Leg Curl](https://www.lifefitness.com/en-us/catalog/strength-training/selectorized/insignia-series-leg-curl) |
| 17 | [坐姿腿弯举机](../../content/gear-seated-leg-curl.png) | 1127 × 1541 × 1482 | 5 | [GLB](glb/seated-leg-curl.glb) · [USDZ](usdz/seated-leg-curl.usdz) | [Life Fitness · Insignia Seated Leg Curl](https://www.lifefitness.com/en-us/catalog/strength-training/selectorized/insignia-series-seated-leg-curl) |
| 18 | [坐姿提踵机](../../content/gear-seated-calf-raise.png) | 814 × 1336 × 916 | 3 | [GLB](glb/seated-calf-raise.glb) · [USDZ](usdz/seated-calf-raise.usdz) | [Hammer Strength · Plate Loaded Seated Calf Raise](https://www.lifefitness.com/en-us/catalog/strength-training/plate-loaded/plate-loaded-seated-calf-raise) |
| 19 | [髋外展内收机](../../content/gear-hip-combo.png) | 1102 × 1523 × 1482 | 7 | [GLB](glb/hip-combo.glb) · [USDZ](usdz/hip-combo.usdz) | [Life Fitness · Axiom Hip Abductor / Adductor](https://www.lifefitness.com/en-us/catalog/strength-training/selectorized/axiom-series-hip-abductor-adductor) |
| 20 | [臀推机](../../content/gear-hip-thrust.png) | 1470 × 1638 × 713 | 2 | [GLB](glb/hip-thrust.glb) · [USDZ](usdz/hip-thrust.usdz) | [Hammer Strength · Plate Loaded Glute Drive](https://www.lifefitness.com/en-us/catalog/strength-training/plate-loaded/hammer-strength-plate-loaded-glute-drive) |
| 21 | [45° 罗马椅](../../content/gear-roman-chair.png) | 725 × 1444 × 1180 | 2 | [GLB](glb/roman-chair.glb) · [USDZ](usdz/roman-chair.usdz) | [Hammer Strength · Back Extension](https://www.lifefitness.com/en-us/catalog/strength-training/benches/hammer-strength-back-extension) |
| 22 | [坐姿卷腹机](../../content/gear-ab-crunch.png) | 1260 × 1261 × 1476 | 3 | [GLB](glb/ab-crunch.glb) · [USDZ](usdz/ab-crunch.usdz) | [Life Fitness · Insignia Abdominal](https://www.lifefitness.com/en-us/catalog/strength-training/selectorized/insignia-series-abdominal) |
| 23 | [健腹轮](../../content/gear-ab-wheel.png) | 421 × 247 × 241 | 2 | [GLB](glb/ab-wheel.glb) · [USDZ](usdz/ab-wheel.usdz) | [Rogue · Ab Wheel](https://www.roguefitness.com/rogue-ab-wheel) |
| 24 | [健身球](../../content/gear-stability-ball.png) | 652 × 652 × 654 | 1 | [GLB](glb/stability-ball.glb) · [USDZ](usdz/stability-ball.usdz) | [BLACKROLL · GymBall](https://www.roguefitness.com/gb/blackroll-gymball-eu) |
| 25 | [史密斯机](../../content/gear-smith-machine.png) | 2209 × 1354 × 2360 | 4 | [GLB](glb/smith-machine.glb) · [USDZ](usdz/smith-machine.usdz) | [Life Fitness · Smith Machine](https://www.lifefitness.com/en-us/catalog/strength-training/benches/life-fitness-smith-machine) |
| 26 | [四柱深蹲架](../../content/gear-power-rack.png) | 1359 × 1303 × 2294 | 5 | [GLB](glb/power-rack.glb) · [USDZ](usdz/power-rack.usdz) | [Rogue · RM-4 Monster Rack 2.0](https://www.roguefitness.com/rogue-rm-4-bolt-together-monster-rack-2-0) |
| 27 | [可调式训练凳](../../content/gear-adjustable-bench.png) | 622 × 1434 × 1014 | 4 | [GLB](glb/adjustable-bench.glb) · [USDZ](usdz/adjustable-bench.usdz) | [Rogue · Adjustable Bench 3.0](https://www.roguefitness.com/rogue-adjustable-bench-3-0) |
| 28 | [平卧推凳](../../content/gear-flat-bench.png) | 404 × 1195 × 457 | 1 | [GLB](glb/flat-bench.glb) · [USDZ](usdz/flat-bench.usdz) | [Rogue · Flat Utility Bench 2.0](https://www.roguefitness.com/rogue-flat-utility-bench-2-0) |
| 29 | [牧师凳](../../content/gear-preacher-bench.png) | 879 × 964 × 1052 | 2 | [GLB](glb/preacher-bench.glb) · [USDZ](usdz/preacher-bench.usdz) | [Hammer Strength · Seated Arm Curl](https://www.lifefitness.com/en-us/catalog/strength-training/benches/seated-arm-curl) |
| 30 | [低双杠](../../content/gear-parallettes.png) | 903 × 591 × 363 | 2 | [GLB](glb/parallettes.glb) · [USDZ](usdz/parallettes.usdz) | [Rogue · Bolt Together Parallette](https://www.roguefitness.com/rogue-bolt-together-parallette-set) |
| 31 | [六角包胶哑铃](../../content/gear-hex-dumbbell.png) | 305 × 165 × 143 | 1 | [GLB](glb/hex-dumbbell.glb) · [USDZ](usdz/hex-dumbbell.usdz) | [Rogue · Rubber Hex Dumbbells](https://www.roguefitness.com/rogue-rubber-hex-dumbbell-sets) |
| 32 | [铸铁壶铃](../../content/gear-kettlebell.png) | 242 × 197 × 294 | 1 | [GLB](glb/kettlebell.glb) · [USDZ](usdz/kettlebell.usdz) | [Rogue · Kettlebells](https://www.roguefitness.com/rogue-kettlebells) |
| 33 | [奥林匹克杠铃](../../content/gear-olympic-bar.png) | 2203 × 450 × 450 | 5 | [GLB](glb/olympic-bar.glb) · [USDZ](usdz/olympic-bar.usdz) | [Rogue · Ohio Bar Stainless Steel](https://www.roguefitness.com/the-ohio-bar-stainless-steel) · [Rogue · Echo Bumper Plates](https://www.roguefitness.com/gb/rogue-echo-bumper-plates-with-white-text-eu) |
| 34 | [EZ 弯举杆](../../content/gear-ez-bar.png) | 1387 × 79 × 96 | 3 | [GLB](glb/ez-bar.glb) · [USDZ](usdz/ez-bar.usdz) | [Rogue · Curl Bar](https://www.roguefitness.com/rogue-curl-bar) |
| 35 | [六角硬拉杆](../../content/gear-trap-bar.png) | 2251 × 726 × 214 | 1 | [GLB](glb/trap-bar.glb) · [USDZ](usdz/trap-bar.usdz) | [Rogue · TB-2 Trap Bar](https://www.roguefitness.com/rogue-tb-2-trap-bar) |
| 36 | [奥杆杠铃片](../../content/gear-bumper-plate.png) | 450 × 58 × 450 | 1 | [GLB](glb/bumper-plate.glb) · [USDZ](usdz/bumper-plate.usdz) | [Rogue · Echo Bumper Plates](https://www.roguefitness.com/gb/rogue-echo-bumper-plates-with-white-text-eu) |
| 37 | [商用电动跑步机](../../content/gear-treadmill.png) | 894 × 2095 × 1415 | 4 | [GLB](glb/treadmill.glb) · [USDZ](usdz/treadmill.usdz) | [Life Fitness · Integrity+ Treadmill](https://www.lifefitness.com/en-us/catalog/cardio/treadmills/integrity-plus) |
| 38 | [椭圆机](../../content/gear-elliptical.png) | 686 × 2019 × 1694 | 5 | [GLB](glb/elliptical.glb) · [USDZ](usdz/elliptical.usdz) | [Life Fitness · Integrity+ Elliptical](https://www.lifefitness.com/en-us/catalog/cardio/ellipticals/integrity-cardio-elliptical-cross-trainer) |
| 39 | [楼梯机](../../content/gear-stairmill.png) | 859 × 1417 × 2037 | 5 | [GLB](glb/stairmill.glb) · [USDZ](usdz/stairmill.usdz) | [StairMaster · 8Gx](https://www.corehandf.com/products/stairmaster-8gx-1) |
| 40 | [动感单车](../../content/gear-spin-bike.png) | 615 × 1262 × 1218 | 7 | [GLB](glb/spin-bike.glb) · [USDZ](usdz/spin-bike.usdz) | [Keiser · M3i Indoor Bike](https://www.keiser.com/fitness-equipment/cardio-training/m3i-indoor-cycle) |
| 41 | [卧式健身车](../../content/gear-recumbent-bike.png) | 654 × 1441 × 1277 | 4 | [GLB](glb/recumbent-bike.glb) · [USDZ](usdz/recumbent-bike.usdz) | [Life Fitness · Integrity+ Lifecycle Recumbent](https://www.lifefitness.com/en-us/catalog/cardio/bikes-indoor-cycles/integrity-lifecycle-recumbent-bike) |
| 42 | [风阻划船机](../../content/gear-rower.png) | 615 × 2437 × 1003 | 6 | [GLB](glb/rower.glb) · [USDZ](usdz/rower.usdz) | [Concept2 · RowErg](https://www.concept2.com/ergs/rowerg) |
| 43 | [橡胶药球](../../content/gear-medicine-ball.png) | 245 × 245 × 242 | 1 | [GLB](glb/medicine-ball.glb) · [USDZ](usdz/medicine-ball.usdz) | [Rogue · Rubber Medicine Ball](https://www.roguefitness.com/rogue-rubber-medicine-ball) |
| 44 | [三面跳箱](../../content/gear-plyo-box.png) | 765 × 658 × 509 | 1 | [GLB](glb/plyo-box.glb) · [USDZ](usdz/plyo-box.usdz) | [Rogue · Flat Pack Games Box](https://www.roguefitness.com/rogue-flat-pack-games-box) |
| 45 | [可调健身踏板](../../content/gear-step-platform.png) | 1020 × 387 × 200 | 3 | [GLB](glb/step-platform.glb) · [USDZ](usdz/step-platform.usdz) | [Reebok · Step](https://www.reebokfitness.info/platforms-catalogue/reebok-step) |
| 46 | [环形弹力带](../../content/gear-mini-band.png) | 199 × 199 × 50 | 1 | [GLB](glb/mini-band.glb) · [USDZ](usdz/mini-band.usdz) | [Rogue · Shorty Monster Bands](https://www.roguefitness.com/rogue-shorty-monster-bands) |
| 47 | [防滑训练垫](../../content/gear-training-mat.png) | 660 × 1800 × 6 | 1 | [GLB](glb/training-mat.glb) · [USDZ](usdz/training-mat.usdz) | [Manduka · PRO 6 mm](https://www.manduka.com/products/manduka-pro-yoga-mat) |
| 48 | [泡沫轴](../../content/gear-foam-roller.png) | 458 × 158 × 159 | 1 | [GLB](glb/foam-roller.glb) · [USDZ](usdz/foam-roller.usdz) | [Rogue · Foam Rollers](https://www.roguefitness.com/rogue-usa-foam-rollers) |

## 部件调节说明

### 胸肩训练

- [**坐姿推胸机**](info/chest-press.json)　左右推臂各有独立横向低轴。座垫与配重可垂直调整，传动罩内机构为外观简化。
- [**蝴蝶夹胸机**](info/pec-deck.json)　双功能蝴蝶机，顶部有两组起始角调节盘。两臂绕各自竖直轴运动。
- [**坐姿推肩机**](info/shoulder-press.json)　双侧推臂绕后横轴转动，横握与平行握把共用同一组杠杆。
- [**侧平举机**](info/lateral-machine.json)　两侧软滚垫和握把同步外展，肩旁转轴沿纵向。
- [**双杠臂屈伸架**](info/dip-station.json)　双侧带登台的开放式平行双杠，握把中心距 570 mm。
- [**助力引体双杠机**](info/assisted-chin-dip.json)　可翻转双杠、辅助跪垫、上方多握把与可调助力配重。

### 背臂拉索

- [**高位下拉与低位划船机**](info/lat-pulldown.json)　上拉杆、低位手柄、压腿垫与配重组均可单独调整。拉索为静态示意，调整配重时需同步移动导轮。
- [**坐姿划船机**](info/seated-row.json)　带可调胸托和两种握把，双臂绕低位横轴拉向躯干。
- [**低位划船机**](info/low-row.json)　窄距 V 把、活动钢缆和配重各有独立轴心。
- [**单柱拉力器**](info/cable-column.json)　滑座、直杆、钢缆、动滑轮和选中配重分组，滑座可沿立柱升降。
- [**双滑轮龙门架**](info/functional-trainer.json)　左右滑座、拉环、动滑轮与配重分别成组。滑座沿竖轨调节，缆绳为静态示意。
- [**固定配重弯举机**](info/preacher-machine.json)　斜臂垫支撑上臂，双握把绕肘侧转轴运动。

### 下肢力量

- [**45° 倒蹬机**](info/leg-press.json)　sled 沿局部 Y、Z 等量平移，配重片和踏板随动。backrest 绕 X 轴调整靠背。
- [**哈克深蹲机**](info/hack-squat.json)　滑车沿 45° 双轨运动，靠背、肩垫、握把及负重片同组。
- [**坐姿腿屈伸机**](info/leg-extension.json)　extension_arm 围绕膝侧 X 轴带动小腿滚垫。back_slider 沿局部 Y 轴滑动。配重塔和钢索为静态示意。
- [**俯卧腿弯举机**](info/leg-curl.json)　curl_arm 以膝关节侧方的 X 轴为中心抬起踝垫。导杆、配重塔和绳索是静态示意。
- [**坐姿腿弯举机**](info/seated-leg-curl.json)　膝部横轴、压腿锁杆、靠背和配重独立分组，小腿滚垫随杠杆旋转。
- [**坐姿提踵机**](info/seated-calf-raise.json)　双侧挂片、膝垫与握把随主杠杆绕后方横轴起落，起始限位杆单独分组。

### 臀腿核心

- [**髋外展内收机**](info/hip-combo.json)　双腿摆臂绕独立竖轴开合。膝垫在内收和外展模式间翻转，活动配重独立分组。
- [**臀推机**](info/hip-thrust.json)　托架围绕后端横轴旋转，托架上的髋垫和挂片同步，固定踏板带防滑肋条。
- [**45° 罗马椅**](info/roman-chair.json)　分体大腿支撑沿主轴调节，后方有踝垫和斜面踏板。
- [**坐姿卷腹机**](info/ab-crunch.json)　胸部滚垫和两侧握柄组成绕 X 轴旋转的摆臂，配重单独分组。
- [**健腹轮**](info/ab-wheel.json)　转轮绕 X 轴转动，橡胶轮面和轴承独立于固定握把。
- [**健身球**](info/stability-ball.json)　球体直径约 65 cm，带防滑环纹与气嘴。

### 训练架凳

- [**史密斯机**](info/smith-machine.json)　杠杆与滑套在同一组件，向上沿 (0, sin 7°, cos 7°) 移动，两侧限位分开。挂钩和配重线为静态示意。
- [**四柱深蹲架**](info/power-rack.json)　四柱带通孔，孔距 50.8 mm。J 钩和安全横梁可分别沿 Z 轴调节，顶端有多握位引体杆。
- [**可调式训练凳**](info/adjustable-bench.json)　初始靠背 40°、坐垫 15°，两处转轴均沿 X。支撑杆是独立组件，改变角度时需同步调整。
- [**平卧推凳**](info/flat-bench.json)　水平卧推凳，垫面离地 457 mm。支撑架和底脚经过适配。
- [**牧师凳**](info/preacher-bench.json)　两侧弯举杆支架、48° 托垫和独立高度可调座垫。
- [**低双杠**](info/parallettes.json)　双杠握柄沿 Y 方向，单边支架可调距离。

### 自由重量

- [**六角包胶哑铃**](info/hex-dumbbell.json)　握把沿 X 轴，手柄中央直径约 35 mm。10 kg 为外观标识。
- [**铸铁壶铃**](info/kettlebell.json)　提梁中心线沿 X，橙色为提梁根部装饰色圈。
- [**奥林匹克杠铃**](info/olympic-bar.json)　杆身沿 X，套筒与左右两组配重各自独立，可隐藏配重切换为空杆。
- [**EZ 弯举杆**](info/ez-bar.json)　沿 X 的弯曲握持段，套筒为独立组件。
- [**六角硬拉杆**](info/trap-bar.json)　前后开合空间和高低握把按训练姿势预留。
- [**奥杆杠铃片**](info/bumper-plate.json)　直径 450 mm，中心通孔约 50.5 mm，孔轴沿 Y。

### 有氧器械

- [**商用电动跑步机**](info/treadmill.json)　显示屏绕横轴调整角度，前后滚筒分别绕 X 轴转动。跑带为静态表面。
- [**椭圆机**](info/elliptical.json)　踏板与左右摆臂分别成组，飞轮位于机身前方。
- [**楼梯机**](info/stairmill.json)　四级踏板单独分组，内部链条未建模。
- [**动感单车**](info/spin-bike.json)　飞轮和曲柄各有 X 轴转心。脚踏可绕各自轴心转动，需跟随曲柄平移。座管和前把立可沿各自倾角调节。
- [**卧式健身车**](info/recumbent-bike.json)　座椅位置可调，左右曲柄可以分别旋转。
- [**风阻划船机**](info/rower.json)　滑座沿 Y 轴滑动，风轮、风门和仪表支臂可绕 X 轴转动。握把独立，牵引链长度为静态参考。

### 功能训练

- [**橡胶药球**](info/medicine-ball.json)　手持实心训练球，重量数字为标识。
- [**三面跳箱**](info/plyo-box.json)　参考三种摆放尺寸，外层改为软包和提带。当前高度约 51 cm。
- [**可调健身踏板**](info/step-platform.json)　踏面高度 200 mm，左右支脚分别成组。调节高度时需要手动对齐踏面。
- [**环形弹力带**](info/mini-band.json)　未拉伸状态的示意几何，动作中按大腿位置变形。
- [**防滑训练垫**](info/training-mat.json)　展开长 1.8 m、宽 0.66 m、厚 6 mm，长轴沿 Y。
- [**泡沫轴**](info/foam-roller.json)　滚动轴向与 X 平行，表面为凸条。
