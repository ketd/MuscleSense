<h1 align="center">
  <img src="ios/MuscleSense/Assets.xcassets/brand_mark.imageset/brand_mark.png" width="40" align="absmiddle" alt="">
  肌感 · MuscleSense
</h1>

<p align="center"><strong>点选想练的肌肉，旋转 3D 模型看动作，练完按组回看录像。</strong></p>
<p align="center">
  <a href="https://github.com/ketd/MuscleSense/actions/workflows/build.yml"><img src="https://github.com/ketd/MuscleSense/actions/workflows/build.yml/badge.svg?branch=main" alt="iOS 与 Android 构建状态"></a>
  &nbsp; <a href="https://github.com/ketd/MuscleSense/releases/tag/v0.0.12">v0.0.12</a> &nbsp;·&nbsp; iOS 17+ &nbsp;·&nbsp; Android 8.0+
</p>

<p align="center">
  <a href="#下载安装"><strong>下载安装</strong></a>　·　
  <a href="DIRECTORY.md">器械与动作</a>　·　
  <a href="TRAINING.md">训练计划</a>　·　
  <a href="RECORDING.md">录像与纠正</a>　·　
  <a href="BUILD.md">本地构建</a>
</p>

<p align="center">
  <img src="docs/screenshots/ios-atlas.png" width="31%" alt="iOS 肌肉图谱，选中胸大肌后列出相关动作">
  <img src="docs/screenshots/ios-chest-press.png" width="31%" alt="iOS 坐姿器械推胸演示，标出胸大肌、三角肌前束和肱三头肌">
  <img src="docs/screenshots/ios-equipment.png" width="31%" alt="iOS 器械库，按训练部位筛选设备和教程">
</p>
<p align="center"><sub>iOS　·　肌肉图谱　／　坐姿器械推胸　／　器械库</sub></p>

## 今天练胸，从哪里开始？

在「训练 → 肌肉图谱」点胸大肌，选「坐姿器械推胸」。拖动模型转到侧面，暂停或用 **0.5 倍速**观察手肘和握把的轨迹。橙红色标出主练肌肉，金黄色标出辅助肌肉。到了健身房，也可以先搜器械，再看座椅调节方法和对应动作。

- **60 个动作，120 套 3D 演示**。支持男女模型、360° 旋转、缩放和逐段拖动。切换模型时保留播放进度。
- **48 件器械**。36 件有配套动作，另外 12 件提供可旋转模型和使用提示。[查看器械清单与参考图来源](artwork/equipment/README.md)

## 排好计划，练完按组回看

分化方式和每周训练天数可以分开设置。比如每周练四天，选推拉腿三分化，首周就能排成「推、拉、腿、推」，第二周从「拉」继续。临时有事，在日历里顺延或交换两天的安排。[查看五分化等模板与自定义排期](TRAINING.md)

<p align="center">
  <img src="docs/screenshots/android-calendar.png" width="23%" alt="Android 训练日历，显示练三休一的推拉腿安排">
  <img src="docs/screenshots/android-sets.png" width="23%" alt="Android 逐组登记重量、次数和用力程度，组间休息倒计时">
  <img src="docs/screenshots/android-squat.png" width="23%" alt="Android 用模拟深蹲画面展示本机骨架识别、阶段和膝角">
  <img src="docs/screenshots/android-replay.png" width="23%" alt="Android 录像回看，按组跳转并以半速播放">
</p>
<p align="center"><sub>Android　·　训练日历　／　组间休息　／　本机识别　／　录像回看。画面使用 3D 测试人偶。</sub></p>

从「今日」开始训练，逐组记重量、次数和用力程度，完成一组后自动开始休息倒计时。

想检查动作时，打开「私教 → 动作纠正」。前置摄像头默认优先使用可用的广角。点「开始录制」，按提示调整站位，稳定入镜后倒数 **3、2、1** 再开录，也可点「立即开始」。

保持应用在前台，换动作时可以继续录，每组点一次「标记一组」。回看时点组号或提示就能跳到对应时刻。**全部 60 个动作都能录制**，其中 37 个有专项反馈规则，另外 23 个提供取景和动作提示。[查看机位与识别范围](RECORDING.md) · [真人视频计次测试](POSE_VALIDATION.md)

## 记录体测变化

在「我的 → 身体数据」点选围度部位，或从健身房或医院提供的 CSV、TSV、XLSX 表格导入体测值。支持 **78 个预设指标**和自定义项目。保存前可核对日期、单位和重复项，之后按指标查看趋势。[查看表格格式与示例](BODY_DATA.md)

<details>
<summary>展开查看围度定位、导入核对和体重趋势（示例数据）</summary>

<p align="center">
  <img src="docs/screenshots/ios-measure.png" width="31%" alt="在 3D 人体上选择上臂，分别填写左右围度">
  <img src="docs/screenshots/ios-import.png" width="31%" alt="导入前核对两份示例体测记录的日期、数值和单位">
  <img src="docs/screenshots/ios-trends.png" width="31%" alt="按日期查看体重趋势和历次测量记录">
</p>
</details>

## 下载安装

从 [GitHub Releases](https://github.com/ketd/MuscleSense/releases/latest) 下载最新版本，无需登录。下表提供 v0.0.12 的直接下载链接。

| 使用环境 | 下载文件 | 安装方式 |
| --- | --- | --- |
| Android 手机 | [Android 正式版 APK](https://github.com/ketd/MuscleSense/releases/download/v0.0.12/MuscleSense-0.0.12-android.apk) | 下载后打开 APK 安装。后续正式版使用同一签名，可直接覆盖升级。 |
| Apple 芯片 Mac | [模拟器 ZIP](https://github.com/ketd/MuscleSense/releases/download/v0.0.12/MuscleSense-0.0.12-ios-simulator.zip) | 解压后把 `MuscleSense.app` 拖进已启动的 iOS 模拟器。 |
| iPhone | [未签名 IPA](https://github.com/ketd/MuscleSense/releases/download/v0.0.12/MuscleSense-0.0.12-ios-unsigned.ipa) | 未签名，不能直接安装。需使用自己的 Apple 开发证书和支持 HealthKit 的描述文件签名。 |

**已安装 Android 调试版？** 从 v0.0.11 起，正式版和旧调试版可以同时安装，数据彼此独立。训练记录和录像不会自动迁移，请保留有数据的旧版。体测数据可以通过 [CSV 导出和导入](BODY_DATA.md) 转移。

下载后可使用 [SHA256SUMS.txt](https://github.com/ketd/MuscleSense/releases/download/v0.0.12/SHA256SUMS.txt) 核对文件。

两端分别使用 SwiftUI + Metal 和 Kotlin + Jetpack Compose + OpenGL ES，共用中文资料与三维资源。应用已在模拟器验证，尚未完成实体手机验收。[从源码运行、测试和扩充动作](BUILD.md)

## 隐私与使用范围

- **录像和姿态识别只在本机处理**。录像不含音轨，排除系统备份。画面和姿态数据不交给大模型。Android 的 ML Kit 会发送 SDK 使用和性能统计。
- 无需注册，查动作、排计划和记录体测均可离线进行。健康同步需要手动授权。私教问答可选设备模型或自定义 OpenAI Chat Completions 端点，使用自定义服务前会展示待发送内容。[问答和健康同步设置](COACH_TOOLS.md)
- 肌群着色用于讲解，无法测量个人实际发力。摄像头提示受机位和遮挡影响。模型与动作尚未经过专业教练或解剖专家审核。[查看动作校准记录](CALIBRATION.md)

## 素材与署名

人体图谱基于 [Fit Mit With](https://github.com/slfresh/fitmitwith-anatomy-atlas)、Z-Anatomy 和 BodyParts3D。部分动作改编自 [human-muscle-rig](https://github.com/robin38n/human-muscle-rig)。图谱、缩略图和动作演示采用 CC BY-SA 4.0，原始素材按各自许可保留署名。见[完整署名](content/CREDITS.txt)、[许可文件](licensing/fitmit/)和[器械建模工具](tools/equipment/README.md)。
