# 构建、测试与素材开发

[回到肌感首页](README.md) · [本地运行](#运行和测试) · [扩充动作](#扩充动作)

## 版本发布

安装包见 [GitHub Releases](https://github.com/ketd/MuscleSense/releases/latest)。发布使用同一次成功构建的原文件，保留该次 Android 调试签名，并附带 SHA256SUMS.txt。不同构建的签名仍可能不同。

维护者可在 [Publish release](https://github.com/ketd/MuscleSense/actions/workflows/release.yml) 选择 **Run workflow**，使用 `main` 分支，填写成功的 [Native builds](https://github.com/ketd/MuscleSense/actions/workflows/build.yml) 运行编号、版本号（例如 `0.0.10`）和可选的更新说明。运行编号是构建详情地址中 `/actions/runs/` 后的数字。

发布工作流只接收本仓库 `main` 分支推送或手动触发的成功构建。它核对三个文件名和 SHA-256，再为实际构建的提交创建版本标签和公开 Release。已有 Release 不会被覆盖。请在 Actions 产物过期前发布。

## 自动打包

如需试用尚未发布的构建，登录 [GitHub Actions](https://github.com/ketd/MuscleSense/actions/workflows/build.yml) 后选择 `main` 上成功的构建，在页面底部的 **Artifacts** 下载文件。每次构建保留 14 天。

| 文件 | 用途 |
| --- | --- |
| `*-android-debug.apk` | Android 调试安装包。每次 CI 使用临时调试签名，通常无法覆盖本机或上一次 CI 的安装包。保留本地记录时请继续用原签名构建，卸载会删除应用数据。 |
| `*-ios-simulator.zip` | Apple 芯片 Mac 的 iOS 模拟器包。解压后，把 `MuscleSense.app` 拖到已启动的模拟器窗口。 |
| `*-ios-unsigned.ipa` | iOS 真机未签名包，不能直接安装。需使用自己的 Apple 开发团队、证书和包含 HealthKit 能力的描述文件签名。 |

向 `main` 推送、向其提交拉取请求或推送 `v` 开头的版本标签时会运行[构建工作流](.github/workflows/build.yml)。也可在 Actions 中选择 **Run workflow**。构建工作流使用只读权限，检查版本、运行测试、编译两端并逐个核对随包资源。它不会上传到应用商店。

版本由 [Android 配置](android/app/build.gradle.kts) 和 [iOS 工程](ios/MuscleSense.xcodeproj/project.pbxproj) 共同定义。升级时同步修改 `versionName` 与 `MARKETING_VERSION`，递增 `versionCode` 与 `CURRENT_PROJECT_VERSION`。如需打标签，名称应与显示版本一致，例如 `v0.0.10`。

## 运行和测试

保留 `content/` 与两端工程的相对位置。Xcode 和 Gradle 会在构建时自动打包内容。运行 App 无需安装 Blender、Python 或渲染工具。要在本地复现 CI，在仓库根目录运行 `tools/ci/android.sh` 或在配好 Xcode 的 Mac 上运行 `tools/ci/ios.sh`。两个脚本都需要 Python 3，产物写入 `dist/`。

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
