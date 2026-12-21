# 肌感素材来源

## 图谱和动作

[Fit Mit With](https://github.com/slfresh/fitmitwith-anatomy-atlas) 的男女 GLB 和原始编号表保存在 [fitmit](fitmit/)。底层来自 Z-Anatomy 和 BodyParts3D，原始授权及改动说明见 [ATTRIBUTION.txt](fitmit/ATTRIBUTION.txt)。原始版本为静态网格，女性体型是基于男性网格调整的示意版本。App 聚焦肌肉层，省略女性胸部的辅助软组织。头部、手部和脚部用平滑外壳衔接。

[human-muscle-rig 1.0.0](https://github.com/robin38n/human-muscle-rig/releases/tag/v1.0.0) 提供骨骼权重参考以及深蹲与俯卧撑的动作。保留了供生成工具使用的原始 GLB、元数据和[许可说明](human-muscle-rig/human-muscle-rig.NOTICE.md)。编译 App 时不打包此目录。

## 交互动作

[建模与绑定脚本](../tools/atlas/README.md) 从两套人体、骨骼及器械网格生成动作，动作目录见 [exercises.json](../content/exercises.json)。手掌与器械的相对位置在同一坐标系求解。App 用相邻姿势间的顶点和法线插值进行实时绘制，安装包不含视频。完整许可见 [CREDITS.txt](../content/CREDITS.txt)。

## 健身器械

[48 件器械与参考资料](equipment/README.md)　·　[预览总图](equipment/MuscleSense-Gym.png)　·　[建模与导出工具](../tools/equipment/README.md)

0.5.0 加入 27 件器械，包含力量站、有氧设备和功能训练工具，全部可在器械库旋转查看。0.4.0 加入平卧推凳、健身踏板与训练垫。教程还使用六角哑铃、奥杆及杠铃片、上斜凳、腿屈伸机、高位下拉机、六角硬拉杆、壶铃、推胸机、龙门架、倒蹬机与腿弯举机。站姿绳索夹胸的两侧立柱各外移 525 毫米，属于加宽示意版本。独立的原始器械模型保留默认尺寸。构建只打包 content 下的压缩动作、器械模型、预览图与说明，原始 GLB、USDZ、Blender 工程与照片参考页均不会进入应用。

旧版素材、Blender 工作文件和高分辨率单件渲染图仅保存在本地。需要编辑器械时，可按[建模工具说明](../tools/equipment/README.md)重新生成。
