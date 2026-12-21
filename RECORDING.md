# 肌感 0.0.12 · 训练录像与本机反馈

### 把手机放好再开始

- 选择前置摄像头后，默认优先使用系统允许的更宽视野。可以在录制前切回标准视野。没有可用广角或当前录制组合不支持时会回退。不同手机开放给第三方应用的镜头和视角可能不同。
- 点「开始录制」后，根据提示调整位置。拍不到脚踝时后退一些，做地面动作时把手机放远一些，身体太小时靠近镜头，靠近边界时移向画面中间。弯举要露出肩、髋、肘和手腕。拍到旁人时请先调整机位。
- 需要的部位连续入镜约 0.6 秒后，屏幕依次显示 **3、2、1**。预备和倒数期间不保存录像、不计入训练次数。目标丢失或取景画面中断超过半秒，会重新等待入镜。稳定指连续检测到所需部位，不判断身体是否完全静止。
- 可以点「立即开始」跳过等待，或取消本次准备。倒数结束后请以录制标志和计时为准。重新选镜头会重置准备状态。录制中不能切换镜头，切换训练动作无需再次倒数。
- 已有视频仍从第一帧开始分析。前置广角和录前倒数只影响实时相机。姿态识别与计次仍在本机完成。

### 一段录像覆盖多个动作

1. 在「私教 → 动作纠正」选择动作。从动作详情或训练执行页进来会直接选中该动作。取景卡会告诉你该用正面、侧面还是全身视角。请让同一位训练者和动作要求的关节完整入镜，尽量避开他人。
2. **iOS** 可点「开始录制」，也能选「只分析不保存」。**Android** 可先「开启相机预览」，确认取景后再点「开始录制」。切换前后镜头请在开始录制前完成。录制时固定手机，按页面提示把身体转向所需角度。
3. 看到录制标志，确认计时开始走动。每组开始或结束时可点「标记一组」，便于回看。训练中点「换动作」或「切换动作」选择下一项，动作从新位置开始计数，录像仍然是同一段。Android 还可暂停和继续录制。切换动作请在组间安全停稳后操作。
4. 画面会显示识别状态、当前阶段和适用的角度、次数或时长。持续出现的问题会写入录像时间线。iOS 可开中文系统语音提醒，Android 可开提示音并查看文字。取景不完整时请先检查遮挡和角度。绿色骨架只表示可以跟踪，不能当作姿势合格证明。
5. 点「结束并保存」或「停止并保存」，等文件写完再关闭应用。可以马上回看，也能在「我的 → 训练录像」按日期、动作查找。选择动作、组、计次或提示标记可以跳到相应位置。两端均可 0.5 倍慢放。iOS 的计次和纠正标记会提前 1.5 秒开始播放，方便观察动作过程。
6. 录像里的组和计次独立于训练日志。它们不会自动替你完成计划或修改重量。删除录像时会一起删除对应的标记，已经保存的训练数据保留。

### 时长和中断

- 现场录制没有应用预设的单段计时上限，只在前台录制。设备能力、温度、电量、可用空间、文件系统和来电等都可能影响录制。不能保证任意时长都不会中断。
- 锁屏、离开页面、切到后台或相机中断时会停止并尝试保存已录部分。低空间时会提前尝试结束。突然断电或强制终止可能导致最近部分或整段无法回放。开始前请留足空间，长时间训练可在组间分段保存。
- Android 如不支持视频录制与姿态分析并行，会尝试降低分析负载。仍不兼容时会提示只能进行实时分析。姿态识别不可用时不能提供动作判定。不要为了被计数而加大幅度。
- 「分析已有视频」保留旧的短片入口。iOS 选择最长 3 分钟、250 MiB 的视频，Android 最长 60 秒。这个限制仅用于导入分析。系统相册或文件中的原件不受影响。

### 隐私与保存

- 只在用户主动开启时使用相机，录像为无声原画，骨架绘制在预览层。不会请求麦克风，不自动保存到系统相册。动作、时间标记和提示单独保存在应用私有目录，录像目录排除系统备份。卸载或清空应用数据会丢失本机录像。
- **录像、回看和纠正不调用大语言模型。** 视频、画面、关键点和判定结果不发送给私教聊天、健康同步或云端分析服务。离线时仍可用本地姿态识别。聊天的模型设置不改变这条处理路径。
- iOS 用 [AVFoundation](https://developer.apple.com/documentation/avfoundation/avassetwriter) 和 [Vision](https://developer.apple.com/videos/play/wwdc2020/10653/)。Android 用 [CameraX](https://developer.android.com/media/camera/camerax/video-capture) 和内置的 [ML Kit Pose Detection](https://developers.google.com/ml-kit/vision/pose-detection/android)。[Google 的 ML Kit 隐私说明](https://developers.google.com/ml-kit/terms)确认输入数据和识别输出留在设备上，SDK 仍可能联网接收更新并发送使用和性能统计。
- 在健身房请遵守场地拍摄规定，避免将旁人或其他人的屏幕录入画面。请在查看、删除录像时留意当前设备和本地副本。

## 录像和动作提示范围

[真人视频计次回归记录](POSE_VALIDATION.md) 列出了测试片段、机位和已知局限。

所有 60 个动作都可以选择录像。37 个动作有专项判定，其中 36 个按往返周期计次，平板支撑累计满足识别条件的时间。其他 23 个只检查取景、显示资料库要点，可手动标记组数。没有出现提醒不能证明动作正确。

保持机位固定、水平和单人入镜。正面动作需两侧关键关节同时可见，侧面动作按同一侧关节跟踪。徒手深蹲和哑铃弯举推荐侧面拍摄。两侧关节清楚时可从正面辅助计次，膝角或肘角会显示为横线。正面计次不评价深蹲深度、上臂位置或动作是否合格。暂停、关节遮挡和低置信度画面不计入支撑时间。动作切换后重新识别。画面中只呈现二维关节投影，不能据此判定肌肉激活、杠铃重量、关节内部受力、器械转轴对齐或真实疼痛。

### 专项判定

拍摄时请让相应关节完整入镜。表内角度仅用于软件识别，使用者不需要追求某个角度或计数。动作要点链接来自项目的动作资料库。

| 动作与依据 | 动作 ID | 机位 | 关注角度 | 取景与起止动作 |
| --- | --- | --- | --- | --- |
| [弹力带臀桥](https://www.muscleandstrength.com/exercises/banded-glute-bridge) | `band-bridge` | 侧面 | 髋角 | 仰卧屈膝，肩、髋、膝和踝都要入镜。从落髋位抬起再还原。 |
| [仰卧臀桥](https://www.acefitness.org/resources/everyone/exercise-library/49/glute-bridge/) | `glute-bridge` | 侧面 | 髋角 | 仰卧屈膝，肩、髋、膝和踝都要入镜。从落髋位抬起再还原。 |
| [坐姿器械推胸](https://www.puregym.com/exercises/chest/bench-press/seated-chest-press/) | `chest-press` | 侧面 | 肘角 | 拍到肩、肘、髋和握把旁的手腕。从胸前向前推，再缓慢还原。 |
| [站姿杠铃弯举](https://www.mayoclinic.org/healthy-lifestyle/fitness/multimedia/biceps-curl/vid-20084678) | `barbell-curl` | 侧面 | 肘角 | 让近侧整条手臂和髋部入镜。从放低位开始。双臂同步，按近侧计次。 |
| [哑铃弯举](https://www.mayoclinic.org/healthy-lifestyle/fitness/multimedia/biceps-curl/vid-20084675) | `biceps-curl` | 侧面优先，可正面同步计次 | 侧面肘角 | 让近侧整条手臂和髋部入镜。从放低位开始。双臂同步，按近侧计次。 |
| [低位绳索弯举](https://www.puregym.com/exercises/arms-and-shoulders/bicep-curl/cable-bicep-curls/) | `cable-curl` | 侧面 | 肘角 | 让近侧整条手臂和髋部入镜。从放低位开始。双臂同步，按近侧计次。 |
| [EZ 杠弯举](https://www.muscleandstrength.com/node/3560) | `ez-curl` | 侧面 | 肘角 | 让近侧整条手臂和髋部入镜。从放低位开始。双臂同步，按近侧计次。 |
| [哑铃锤式弯举](https://www.acefitness.org/resources/everyone/exercise-library/10/hammer-curl/) | `hammer-curl` | 侧面 | 肘角 | 让近侧整条手臂和髋部入镜。从放低位开始。双臂同步，按近侧计次。 |
| [杠铃反向弯举](https://www.puregym.com/exercises/arms-and-shoulders/bicep-curl/pronated-bicep-curls/) | `reverse-curl` | 侧面 | 肘角 | 让近侧整条手臂和髋部入镜。从放低位开始。双臂同步，按近侧计次。 |
| [助力双杠臂屈伸](https://www.strengthlog.com/assisted-dips/) | `assisted-dip` | 侧面 | 肘角 | 让近侧整条手臂和髋部清晰入镜。从撑起位屈肘后推起。 |
| [双杠臂屈伸](https://www.puregym.com/exercises/arms-and-shoulders/tricep-extension/tricep-dips/) | `dip` | 侧面 | 肘角 | 让近侧整条手臂和髋部清晰入镜。从撑起位屈肘后推起。 |
| [杠铃前平举](https://www.puregym.com/exercises/arms-and-shoulders/front-raises/barbell-front-raise/) | `bar-front-raise` | 侧面 | 上臂夹角 | 肩、髋与整条手臂入镜。从放低位前举再还原，按近侧计次。 |
| [哑铃前平举](https://www.puregym.com/exercises/arms-and-shoulders/front-raises/dumbbell-front-raise/) | `db-front-raise` | 侧面 | 上臂夹角 | 肩、髋与整条手臂入镜。从放低位前举再还原，按近侧计次。 |
| [器械臀推](https://www.strengthlog.com/hip-thrust-machine/) | `hip-thrust` | 侧面 | 髋角 | 拍到肩、髋、膝和踝。从髋部放低位开始，抬髋再还原。 |
| [俯身哑铃臂屈伸](https://www.puregym.com/exercises/arms-and-shoulders/tricep-extension/tricep-kickbacks/) | `triceps-kickback` | 侧面 | 肘角 | 拍到俯身时近侧的肩、肘、手腕和髋。从屈肘位开始，向后伸肘再收回。 |
| [坐姿腿屈伸](https://www.hoistfitness.com/pages/hd-3400-leg-extension-leg-curl) | `leg-extension` | 侧面 | 膝角 | 坐稳，露出近侧髋、膝、踝和肩部。从屈膝位伸膝再还原。 |
| [仰卧哑铃臂屈伸](https://www.puregym.com/exercises/arms-and-shoulders/tricep-extension/skull-crushers/) | `skullcrusher` | 侧面 | 肘角 | 仰卧，拍到肩、肘、手腕和髋。从手臂上伸开始，屈肘后再伸回。 |
| [平板支撑](https://www.acefitness.org/resources/everyone/exercise-library/32/front-plank/) | `plank` | 侧面 | 髋角 | 镜头对准垫子侧面，拍到前臂和双脚。前臂支撑，手肘靠近肩膀下方。 |
| [坐姿器械弯举](https://www.muscleandstrength.com/exercises/bicep-machine-curl.html) | `preacher-machine` | 侧面 | 肘角 | 近侧肩、肘、手腕与髋部同时入镜，从放低位弯举再还原。 |
| [俯卧腿弯举](https://www.puregym.com/exercises/legs/hamstring-exercises/hamstring-curls/lying-leg-curl/) | `leg-curl` | 侧面 | 膝角 | 俯卧，拍到近侧肩、髋、膝和踝。从小腿放低开始，屈膝再还原。 |
| [直杆绳索下压](https://www.puregym.com/exercises/arms-and-shoulders/tricep-extension/tricep-pushdowns/) | `cable-pushdown` | 侧面 | 肘角 | 近侧手臂与髋部入镜，从屈肘位向下伸肘后再还原。 |
| [下斜俯卧撑](https://www.puregym.com/exercises/chest/press-up/decline-push-ups/) | `decline-push-up` | 侧面 | 肘角 | 拍到手掌与双脚支撑点。先撑起身体，胸和髋一起下降再推起。 |
| [上斜俯卧撑](https://www.puregym.com/exercises/chest/press-up/incline-push-ups/) | `incline-push-up` | 侧面 | 肘角 | 拍到手掌与双脚支撑点。先撑起身体，胸和髋一起下降再推起。 |
| [俯卧撑](https://www.acefitness.org/resources/everyone/exercise-library/41/push-up/) | `push-up` | 侧面 | 肘角 | 拍到手掌与双脚支撑点。先撑起身体，胸和髋一起下降再推起。 |
| [坐姿腿弯举](https://www.puregym.com/exercises/legs/hamstring-exercises/hamstring-curls/seated-leg-curl/) | `seated-leg-curl` | 侧面 | 膝角 | 坐稳，露出近侧髋、膝、踝和肩部。从小腿抬起位屈膝再还原。 |
| [窄握坐姿绳索划船](https://www.puregym.com/exercises/back/rows/seated-cable-row/) | `seated-cable-row` | 侧面 | 肘角 | 近侧手臂与髋部入镜。从手臂向前伸展开始，向后拉再还原。 |
| [胸托器械划船](https://www.muscleandstrength.com/exercises/machine-row.html) | `seated-row` | 侧面 | 肘角 | 近侧手臂与髋部入镜。从手臂向前伸展开始，向后拉再还原。 |
| [箱式深蹲](https://www.puregym.com/exercises/legs/quad-exercises/squats/bodyweight-squat/) | `box-squat` | 侧面 | 膝角 | 肩、髋、膝和脚踝都要入镜。从站稳开始，屈髋屈膝再站起。 |
| [徒手深蹲](https://www.acefitness.org/resources/everyone/exercise-library/135/bodyweight-squat/) | `squat` | 侧面优先，可正面辅助计次 | 侧面膝角 | 肩、髋、膝和脚踝都要入镜。从站稳开始，屈髋屈膝再站起。 |
| [器械侧平举](https://www.muscleandstrength.com/exercises/machine-lateral-raise.html) | `lateral-machine` | 正面 | 上臂夹角 | 让两侧肩、肘和髋部入镜。从两肘放低开始，向外抬起再还原。 |
| [站姿哑铃推肩](https://www.puregym.com/exercises/arms-and-shoulders/shoulder-press/dumbbell-shoulder-press/) | `db-shoulder-press` | 正面 | 肘角 | 双手推到上方时也要入镜。从两手在肩膀附近开始，上推再还原。 |
| [坐姿器械推肩](https://www.puregym.com/exercises/arms-and-shoulders/shoulder-press/shoulder-press-machine/) | `shoulder-press` | 正面 | 肘角 | 双手推到上方时也要入镜。从两手在肩膀附近开始，上推再还原。 |
| [宽握高位下拉](https://www.mayoclinic.org/healthy-lifestyle/fitness/multimedia/lat-pull-down/vid-20084683) | `lat-pulldown` | 正面 | 肘角 | 坐稳，双臂伸向上方也要入镜。从伸展位开始，下拉再还原。 |
| [助力引体向上](https://www.puregym.com/exercises/back/pull-up/assisted-pull-ups/) | `assisted-pull-up` | 正面 | 肘角 | 双手、双肘和髋部都要入镜。从双臂伸展位开始，拉起再还原。 |
| [反握引体向上](https://www.acefitness.org/resources/everyone/exercise-library/190/chin-ups/) | `chin-up` | 正面 | 肘角 | 双手、双肘和髋部都要入镜。从双臂伸展位开始，拉起再还原。 |
| [正握引体向上](https://www.acefitness.org/resources/everyone/exercise-library/191/pull-ups/) | `pull-up` | 正面 | 肘角 | 双手、双肘和髋部都要入镜。从双臂伸展位开始，拉起再还原。 |
| [哑铃侧平举](https://www.acefitness.org/resources/everyone/exercise-library/26/lateral-raise/) | `lateral-raise` | 正面 | 上臂夹角 | 让双臂展开后仍在画面内。从双臂放低位，同步向两侧抬起再还原。 |

### 仅取景提示

以下动作均建议全身入镜，镜头需避开器械立柱和其他遮挡物。请以实际录像回看和动作示范为参考，应用不对这些项目计次、计时或判定姿势标准。

| 部位 | 动作与依据 | 动作 ID | 机位 |
| --- | --- | --- | --- |
| 核心 | [坐姿器械卷腹](https://www.strengthlog.com/machine-crunch/) | `ab-crunch` | 全身 |
| 核心 | [跪姿健腹轮前滚](https://www.puregym.com/exercises/abs/ab-wheel-rollouts/) | `ab-rollout` | 全身 |
| 核心 | [仰卧卷腹](https://www.acefitness.org/resources/everyone/exercise-library/52/crunch/) | `crunch` | 全身 |
| 肩部 | [俯身哑铃反向飞鸟](https://www.puregym.com/exercises/arms-and-shoulders/rear-delt-exercises/rear-delt-flyes/) | `rear-fly` | 全身 |
| 肩部 | [蝴蝶机反向飞鸟](https://www.muscleandstrength.com/exercises/machine-reverse-fly) | `reverse-pec-deck` | 全身 |
| 背部 | [罗马椅背伸](https://www.strengthlog.com/back-extension/) | `back-extension` | 全身 |
| 背部 | [杠铃俯身划船](https://www.puregym.com/exercises/back/rows/barbell-bent-over-row/) | `bent-over-row` | 全身 |
| 背部 | [哑铃俯身划船](https://www.puregym.com/exercises/back/rows/dumbbell-bent-over-row/) | `db-row` | 全身 |
| 背部 | [哑铃耸肩](https://www.puregym.com/exercises/back/shrugs/dumbbell-shrug/) | `db-shrug` | 全身 |
| 背部 | [史密斯机耸肩](https://www.puregym.com/exercises/back/shrugs/barbell-shrug/) | `smith-shrug` | 全身 |
| 胸部 | [站姿绳索夹胸](https://www.acefitness.org/resources/everyone/exercise-library/160/standing-chest-fly/) | `cable-fly` | 全身 |
| 胸部 | [平板哑铃飞鸟](https://www.acefitness.org/resources/everyone/exercise-library/21/lying-chest-fly/) | `dumbbell-fly` | 全身 |
| 胸部 | [平板哑铃卧推](https://www.puregym.com/exercises/chest/bench-press/dumbbell-bench-press/) | `flat-press` | 全身 |
| 胸部 | [上斜哑铃卧推](https://www.puregym.com/exercises/chest/bench-press/incline-dumbbell-press/) | `incline-press` | 全身 |
| 胸部 | [蝴蝶机夹胸](https://www.puregym.com/exercises/chest/chest-fly/machine-fly/) | `pec-deck` | 全身 |
| 腿部 | [站姿提踵](https://www.puregym.com/exercises/legs/calf-exercises/calf-raises/) | `calf-raise` | 全身 |
| 腿部 | [坐姿髋外展](https://www.puregym.com/exercises/legs/inner-outer-thigh/seated-hip-abduction/) | `hip-abduction` | 全身 |
| 腿部 | [坐姿髋内收](https://www.puregym.com/exercises/legs/inner-outer-thigh/seated-hip-adduction/) | `hip-adduction` | 全身 |
| 腿部 | [壶铃硬拉](https://www.acefitness.org/resources/pros/expert-articles/5269/how-to-get-started-with-kettlebells/) | `kettlebell-deadlift` | 全身 |
| 腿部 | [45° 倒蹬](https://www.puregym.com/exercises/legs/quad-exercises/leg-presses/45-degree-leg-press/) | `leg-press` | 全身 |
| 腿部 | [杠铃罗马尼亚硬拉](https://www.puregym.com/exercises/legs/hamstring-exercises/deadlifts/romanian-deadlift/) | `romanian-deadlift` | 全身 |
| 腿部 | [坐姿提踵](https://www.muscleandstrength.com/exercises/seated-calf-raise.html) | `seated-calf-raise` | 全身 |
| 腿部 | [六角杠硬拉](https://www.puregym.com/us/blog/how-to-deadlift-with-proper-form-a-step-by-step-guide) | `trap-bar-deadlift` | 全身 |
