# 肌感 · MuscleSense

[![两端构建状态](https://github.com/ketd/MuscleSense/actions/workflows/build.yml/badge.svg?branch=main)](https://github.com/ketd/MuscleSense/actions/workflows/build.yml)

[下载构建产物](#自动打包) · [运行和测试](#运行和测试) · [器械与动作](DIRECTORY.md) · [训练录像](RECORDING.md) · [素材署名](content/CREDITS.txt)

肌感 0.0.10 是一款原生健身工具。iOS 使用 SwiftUI 和 Metal，Android 使用 Kotlin、Jetpack Compose 和 OpenGL ES。两端共用中文动作资料、分化模板与三维资产，各自实现排期、训练和本地存储。无需注册肌感账号，动作库、训练与体测支持离线使用。自定义模型服务、模型下载、ML Kit 统计与外部链接可能使用网络。

## 训练录像

60 个动作均有录制入口。在「私教 → 动作纠正」选择动作并主动录制。单次可跨动作、标记组数，支持本地反馈和时间点回看。37 个动作具备专项规则，23 个支持取景和动作库提示。见[操作说明与全部机位表](RECORDING.md)。录像无音轨、保存在本机、排除系统备份，不交给大模型。现场录制需保持页面在前台。分析已有短视频另有限制。

## 问答、动作纠正与健康同步

从「私教」进入问答或动作纠正。「我的 → 健康同步」可从系统读取体重、身高和体脂率，或将选定力量训练写入系统。见[设置、支持范围与隐私说明](COACH_TOOLS.md)。设备模型不可用时，可查阅资料或配置自建服务。Android 的 ML Kit 会发送 SDK 使用与性能统计。苹果芯片 Mac 可以运行 `bash tools/coach/start-mac.sh` 启动可选的本地模型服务。

## 身体数据与训练进步

打开「我的 → 身体数据」按日期记录、导入或导出体测结果。支持 78 个预设数值指标、用户自定义项目、3D 选择围度部位、按指标查看变化、报告原件留存和本地计算。导入前先在预览里核对记录，尤其是日期和单位。详见[身体数据与报告导入](BODY_DATA.md)。档案和体测历史分别保存。私教读取最近的体重、体脂率和目标，训练进步页按已保存训练显示统计、主练肌肉分布和个人纪录。

## 私教、日历和训练记录

1. 在「我的」填写训练经验、目标、可用时间和固定训练日。按实际情况选择器械、重点部位和想避开的动作。变更档案后，已有计划保留原来的动作。可在计划编辑中主动重新生成。
2. 在「私教」选择全身、上下肢二分化、推拉腿三分化、经典三分化、四分化、五分化、六分化或自定义。点训练日可改名、排序、添加动作、设定组数、次数、重量、组间休息和备用动作。可以保存多套计划、复制修改和切换。
3. 选择开始日期和 4、8、12 周或长期。勾选每周可训练的日子，或指定连续练几天、休几天，也可以把休息插进自定义循环。保存过训练日偏好后，新模板默认按星期排期。未填写时，推拉腿预设练三休一，五分化预设练五休二。可在保存前检查日程。
4. 在「日历」点日期，编辑当天、互换日期、跳过或单独休息。顺延会让后续安排整体往后移一天，有限期计划相应延长一天。可以逐次撤销临时调整。进行中和已记录的训练独立保存。修改原计划的排期时，如需清空临时调整，应用会先让你确认。
5. 从「今日」开始训练，也可选自由训练。点 3D 演示查看动作，点组数值编辑实际重量、次数和主观用力程度（RPE）。勾选完成后按组间设置倒计时。超级组关联后一个动作，递减组需要自行填写重量。临时替换动作可保留已经完成的组。收起后可从今日页返回。
6. 结束时保存实际完成的组及笔记。在「我的」回看训练记录。训练日提醒默认关闭，打开后需要系统通知授权。iOS 每次激活应用或调整计划时刷新后续 30 天的提醒。Android 在本地检查当天计划，系统省电策略可能推迟通知。

### 分化与训练频率可以独立设置

例如周一开始，每周一、二、四、六训练，选择推拉腿三分化并开启 A/B。首周依次为推 A、拉 A、腿 A、推 B，次周从拉 B 继续。A/B 按完整训练轮次切换，休息日不占序号。按日序排期会循环整个自定义列表。漏练不会自动重排，可手动顺延或互换。

[分化模板](content/splits.json) 中每个预设训练日均有两套候选动作。30、45、60、90 分钟分别默认选至多 3、4、5、5 个动作。筛选受限时优先匹配主练肌肉有重合的动作，数量可能减少。训练日没有动作时需要补选或改动排期才能保存。入门默认 2 组，其他经验默认 3 组，初始 10 次，平板支撑按 30 秒，组间休息 90 秒。重量 0 表示未指定，可带入同一动作历史重量。时间预算和训练量均可编辑，实际耗时取决于组数、动作节奏和休息。

训练排期使用本地模板与规则。训练目标和基础身体资料用于个人档案，程序不会据此推断可承受重量，也不做伤病诊断。iOS 对连续两天相同主练肌群的排期给出复查提示，可参阅 [Mayo Clinic 力量训练基础](https://www.mayoclinic.org/healthy-lifestyle/fitness/basics/strength-training/hlv-20049447)。健康同步由用户手动触发。尚无独立手表客户端或应用账户云同步。iOS 档案及训练记录存于应用沙盒 Application Support 下的 `coach-v1.json`，Android 使用应用私有 SharedPreferences。卸载或清理应用数据可能丢失本地记录。

## 训练与动作查询

1. 「训练」页可按名称、器械或肌肉搜索。点「器械」选择设备，可与部位和搜索词组合。选「胸部」和「平卧推凳」可找到卧推、飞鸟两项。点击书签收藏常用动作。
2. 点击「肌肉图谱」，轻点模型查看肌肉名称和相关动作。左右拖动旋转，双指缩放，放大后可上下移动。也可切到背面，或从「肌肉列表」选择深层肌肉并透视高亮。
3. 打开动作详情的「3D 演示」。单指左右拖动可连续绕场景旋转，上下拖动可调整俯仰角。双指缩放，放大后可用双指移动。点复位按钮返回默认镜头。播放与暂停时均可操控视角。
4. 切换「男 / 女」对比体型。轻点暂停，拖动进度条定位画面，点「1×」切换半速。切换模型会保留播放进度，模型偏好和收藏会保存在设备上。
5. 在详情中切换到「肌肉图谱」，以当前动作的目标部位为中心旋转查看。橙红和金黄色与下方的主练、辅助图例一一对应。

在「训练」中点「器械库」浏览或搜索全部设备，打开器械可单独旋转、缩放并查看使用说明。例如搜「夹腿机」，可以在同一台器械下分别进入坐姿髋内收、外展。点「只看有教程」可隐藏当前只有器械图解的条目。训练页动作列表旁的筛选只列出有教程的器械及徒手选项。

共有 60 个动作、120 个男女版实时演示，另有 48 件可独立交互的设备模型。[器械模型与来源](artwork/equipment/README.md) 和 [完整器械与动作对照表](DIRECTORY.md) 可单独查阅。每个动作可使用多件器械。36 件设备已关联动作，12 件保留三维图解和使用提示。

| 部位 | 数量 | 动作 |
| --- | ---: | --- |
| 胸部 | 9 | 俯卧撑、上斜哑铃卧推、坐姿器械推胸、站姿绳索夹胸、平板哑铃卧推、平板哑铃飞鸟、上斜俯卧撑、蝴蝶机夹胸、下斜俯卧撑 |
| 背部 | 11 | 杠铃俯身划船、宽握高位下拉、胸托器械划船、助力引体向上、罗马椅背伸、窄握坐姿绳索划船、哑铃俯身划船、哑铃耸肩、史密斯机耸肩、正握引体向上、反握引体向上 |
| 腿部 | 16 | 徒手深蹲、坐姿腿屈伸、45° 倒蹬、俯卧腿弯举、六角杠硬拉、壶铃硬拉、仰卧臀桥、站姿提踵、器械臀推、坐姿髋外展、坐姿髋内收、坐姿腿弯举、坐姿提踵、杠铃罗马尼亚硬拉、弹力带臀桥、箱式深蹲 |
| 肩部 | 8 | 哑铃侧平举、坐姿器械推肩、器械侧平举、蝴蝶机反向飞鸟、站姿哑铃推肩、哑铃前平举、杠铃前平举、俯身哑铃反向飞鸟 |
| 手臂 | 12 | 哑铃弯举、哑铃锤式弯举、站姿杠铃弯举、坐姿器械弯举、助力双杠臂屈伸、直杆绳索下压、低位绳索弯举、双杠臂屈伸、俯身哑铃臂屈伸、杠铃反向弯举、EZ 杠弯举、仰卧哑铃臂屈伸 |
| 核心 | 4 | 平板支撑、坐姿器械卷腹、跪姿健腹轮前滚、仰卧卷腹 |

平板支撑只保留轻微呼吸起伏。握持和器械调节按示范姿势预先计算，训练者可控制镜头、时间与体型。器械重量为外观示例。手足使用平滑外壳，局部接触为近似。深层肌肉可能被遮挡，可切换图谱查看。左右同名肌肉归为同一项，对应原模型的 218 个区域。肌肉列表共 109 项，只有目前训练库涵盖的肌肉会显示相关动作。

## 自动打包

在 [GitHub Actions](https://github.com/ketd/MuscleSense/actions/workflows/build.yml) 登录后，选择 `main` 上成功的构建，在页面底部的 **Artifacts** 下载文件。每次构建保留 14 天。

| 文件 | 用途 |
| --- | --- |
| `*-android-debug.apk` | Android 调试安装包。每次 CI 使用临时调试签名，通常无法覆盖本机或上一次 CI 的安装包。保留本地记录时请继续用原签名构建，卸载会删除应用数据。 |
| `*-ios-simulator.zip` | Apple 芯片 Mac 的 iOS 模拟器包。解压后，把 `MuscleSense.app` 拖到已启动的模拟器窗口。 |
| `*-ios-unsigned.ipa` | iOS 真机未签名包，不能直接安装。需使用自己的 Apple 开发团队、证书和包含 HealthKit 能力的描述文件签名。 |

向 `main` 推送、向其提交拉取请求或推送 `v` 开头的版本标签时会运行[构建工作流](.github/workflows/build.yml)。也可在 Actions 中选择 **Run workflow**。工作流使用只读权限，检查版本、运行测试、编译两端并逐个核对随包资源。它不会上传到应用商店。

版本由 [Android 配置](android/app/build.gradle.kts) 和 [iOS 工程](ios/MuscleSense.xcodeproj/project.pbxproj) 共同定义。升级时同步修改 `versionName` 与 `MARKETING_VERSION`，递增 `versionCode` 与 `CURRENT_PROJECT_VERSION`。如需打标签，名称应与显示版本一致，例如 `v0.0.10`。

## 运行和测试

从仓库根目录保留 `content/` 与两端工程的相对位置。Xcode 和 Gradle 会在构建时自动打包内容。运行 App 无需安装 Blender、Python 或渲染工具。

| 平台 | 打开方式 | 环境 |
| --- | --- | --- |
| iOS | Xcode 打开 `ios/MuscleSense.xcodeproj`，选择 MuscleSense 和模拟器，按 ⌘R | iOS 17+，Swift 6、SwiftUI、MetalKit |
| Android | Android Studio 打开 `android/`，同步 Gradle 后运行 app | Android 8.0+，Kotlin、Jetpack Compose、OpenGL ES 3.0 |

iOS 验证环境为 Xcode 26.6 和 iPhone 17 Pro 模拟器。真机安装需要在 Signing & Capabilities 中选择开发团队，必要时调整包名。测试命令中的设备名可替换为本机已安装的模拟器。

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild \
  -project ios/MuscleSense.xcodeproj -scheme MuscleSense \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -parallel-testing-enabled NO test
```

iOS 的排期、训练和数据写入测试也能在 macOS 上单独运行。UI 测试采用独立文件，避免清空日常训练记录。

```sh
cd ios
xcrun swiftc -swift-version 6 MuscleSense/{BodyData,RecordingJournal,RecordingLibrary}.swift Tools/RecordingChecks.swift -o /tmp/recording-check && /tmp/recording-check
xcrun swiftc -swift-version 6 MuscleSense/{CaptureWriter,CaptureFixture,PoseMeter,PoseRecognition}.swift Tools/CaptureChecks.swift -o /tmp/capture-check && /tmp/capture-check
xcrun swiftc -swift-version 6 MuscleSense/PoseMeter.swift Tools/FormRulesChecks.swift -o /tmp/form-rules && /tmp/form-rules
xcrun swiftc -swift-version 6 MuscleSense/CoachAnswer.swift Tools/CoachAnswerChecks.swift -o /tmp/coach-check && /tmp/coach-check
xcrun swiftc -swift-version 6 MuscleSense/{PoseMeter,PoseRecognition}.swift Tools/PoseChecks.swift -o /tmp/pose-check && /tmp/pose-check
xcrun swiftc -swift-version 6 MuscleSense/{BodyData,HealthMapping}.swift Tools/HealthMappingChecks.swift -o /tmp/health-check && /tmp/health-check
xcrun swiftc -swift-version 6 MuscleSense/{BodyData,BodyImport,BodyImportReader,BodyImportXLSX}.swift Tools/BodyImportChecks.swift -o /tmp/body-import && /tmp/body-import
xcrun swiftc -swift-version 6 MuscleSense/{Exercise,PlanSchedule,TrainingSession,CoachStore,BodyData,BodyStore}.swift Tools/BodyStoreChecks.swift -o /tmp/body-store && /tmp/body-store
xcrun swiftc -swift-version 6 MuscleSense/PlanSchedule.swift Tools/VerifySchedule.swift -o /tmp/check-schedule && /tmp/check-schedule
xcrun swiftc -swift-version 6 MuscleSense/{PlanSchedule,TrainingSession}.swift Tools/TrainingSessionChecks.swift -o /tmp/check-session && /tmp/check-session
xcrun swiftc -swift-version 6 MuscleSense/{Exercise,PlanSchedule,TrainingSession,CoachStore}.swift Tools/CoachStoreChecks.swift -o /tmp/check-store && /tmp/check-store
cd ..
```

录制回归测试仅在隔离的 iOS 模拟器中使用合成测试视频。先安装 Debug 构建，再将可循环的无声短片放进该应用数据容器的 `tmp/record-fixture.mp4`。测试专用视频源需要 Debug、`-isolatedCoach` 以及 `-fixtureCamera` 同时生效，缺少测试短片不会回退到真实相机。发布版不含此入口。

Android 构建使用 JDK 17、Android SDK 36、Build Tools 35.0.0 和仓库内 Gradle wrapper。在本机配置好 `JAVA_HOME` 与 `ANDROID_HOME` 后执行下列命令。

```sh
cd android
./gradlew :app:assembleDebug :app:testDebugUnitTest
```

调试包输出到 `android/app/build/outputs/apk/debug/app-debug.apk`。应用标识为 `com.musclesense.app`。已在 Android 16 ARM64 模拟器中验证模型点选、跳转、播放器、模型切换与收藏持久化。iOS 和 Android 都还没有在实体手机上验收。

## 扩充动作

- [动作数据](content/exercises.json) 使用唯一的英文 id。三维动作按 `<id>-male.msa` 和 `<id>-female.msa` 命名，放在 `content/` 根目录。场景以 MSZ1 无损压缩保存，保留 MSA1 读取兼容性。两版时长和动作阶段应对齐，否则切换模型时动作会跳变。
- `primaryIds` 与 `secondaryIds` 关联 [肌肉编号表](content/muscles.json)。这些编号还用于缩略图、命中检测、肌肉高亮和关联搜索。改动编号后应同步重建两套网格。
- [素材目录](artwork/README.md) 说明模型来源与适配范围。[制作工具](tools/atlas/README.md) 包含离线生成网格、缩略图与训练演示的命令。新动作需在 `tools/atlas/live.py` 中注册视角和姿态生成逻辑，生成两套场景后执行 `python tools/atlas/verify_live.py`。详见[器械素材与参考页](artwork/equipment/README.md)。
- 体型、关节运动和肌群高亮均为教学示意，不代表个人肌电测量或动作评估。女性体型由原作者从男性网格调整而来。这些内容没有经过专业教练或解剖专家审核。

动作参考、模型测量和复查方法见[动作校准记录](CALIBRATION.md)。完整署名见 [content/CREDITS.txt](content/CREDITS.txt)。模型网格、缩略图和动作网格采用 CC BY-SA 4.0；上游原始许可与修改记录保存在 [licensing/fitmit](licensing/fitmit/)。
