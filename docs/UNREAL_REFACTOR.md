# 蓝光中学 Unreal 并行重构说明

本目录说明 Unreal Engine 旗舰版的交付边界。现有 Three.js Web 版和 Godot 原生版继续保留，Unreal 工程作为新的高质量 Windows/Android 客户端，不覆盖旧管线。

## 目标架构

- Unreal 工程位于 `unreal-campus/`，使用固定的 Unreal Engine 5.5.x。
- `lab/R2` 是跨引擎空间真值源，包含布局、配准、树数据和 21 个航拍镜头的 5,143 帧位姿。
- Web 继续由根目录 `package.json`、`tools/build.py` 和 `tools/verify.py` 构建。
- Godot 继续由 `godot-campus/` 和现有发布工作流构建。
- Windows 使用 Unreal PC 渲染档位，Android 使用移动渲染档位。Web 不打包 Unreal 运行时。

## 本地低占用策略

本地开发机只需要 Git、Node.js、Python 和少量占位资源。不要把 Unreal Engine、Derived Data Cache、Intermediate、Saved、完整视频、未压缩纹理或完整 Cook 产物提交进仓库。

大文件通过以下方式流转：

1. GitHub Release 保存可复用的模型、角色、车辆和媒体。
2. GitHub Actions 在 Runner 上把 Release 资源下载到临时目录。
3. Unreal Runner 完成导入、Cook、Pak 和打包。
4. 构建结果上传为短期 Artifact，发布时再写入 Release。

默认工作流是 `.github/workflows/unreal-campus.yml`。它要求远程 Windows Runner 带有 `self-hosted`、`Windows`、`unreal` 标签。Android Runner 还需要 `android` 标签。

## Runner 前置条件

远程 Windows Runner 必须预装以下组件：

- Unreal Engine 5.5.x
- Visual Studio Build Tools 和 C++ Desktop workload
- Android SDK、Android NDK、Java 和 Unreal Android 工具链
- GitHub Actions Runner
- `gh` 命令行工具

Runner 环境变量：

- `UE_ROOT` 指向固定版本 Unreal Engine 根目录
- `ANDROID_HOME` 或 `ANDROID_SDK_ROOT` 指向 Android SDK

Unreal Engine 二进制和账号凭据不写入仓库。Runner 注册令牌、发布令牌和任何 Epic 访问凭据只放在 GitHub Secrets 或 Runner 的安全环境变量中。

GitHub Hosted Runner 不会自动提供 Unreal Engine。没有预装 Unreal 的远程 Runner 时，R2 校验和 Web 构建仍可运行，Unreal Cook/Package 会在前置检查阶段停止。

## 资产来源和版权记录

当前仓库可以复用 GitHub Release 中的基础资产：

- `v2.0.0` 提供 R2 基础 GLB、Blend、航拍对照 MP4 和 Web 媒体。
- `v2.1.0` 提供第一/第三人称漫游资产包。
- `v7.0.0` 提供 `campus_hq.glb`、`campus_tree_hq.glb`、角色 GLB、车辆 GLB、Cycles 静帧和视频。

真实校园素材进入 Unreal 前必须登记：

- 原始 URL 或本地来源
- 拍摄或发布者
- 使用许可和限制
- 下载时间
- SHA-256
- 导入用途
- 是否含可识别人物、车牌或其他隐私内容

公开网页素材只用于可追溯的建筑和环境参考。未经授权的图片、视频、音乐和人物内容不得直接打进发行包。学校实景的精确还原优先使用用户拥有或明确授权的照片、航拍和模型。

## Unreal 内容拆分

首批 Unreal 模块按以下边界实现：

- `R2CoordinateSubsystem` 负责像素坐标、米制坐标和 Unreal 厘米坐标互换。
- `CampusWorld` 负责 World Partition、Data Layer、HLOD、碰撞和校园边界。
- `CampusEnvironment` 负责昼夜、雨、秋季、风、湿地和平台画质档位。
- `CampusCharacter` 负责玩家、同伴和 NPC。
- `CampusVehicle` 负责 Chaos Vehicles、载具镜头、漂移、氮气和车载音频。
- `CampusMission` 负责任务、地标、校徽、GPS、奖励和存档。
- `CampusAerial` 负责 21 个航拍镜头、5,143 帧回放和实拍对照。
- `CampusUI` 负责小地图、任务卡、触屏 HUD、设置和性能卡片。

任务、载具、角色、地标和平台设置使用 Data Asset 或版本化 JSON，避免把规则继续集中在一个主控制脚本中。

## 第一垂直切片

第一阶段只交付一个完整可玩的切片：

- 主楼广场
- 主楼门厅
- 西翼 101 教室
- 一个角色
- 一辆可驾驶车辆
- 一个任务
- 一个 NPC
- 一个黄金校徽
- 白天、夜景和雨天
- 一段航拍回放
- Windows 和 Android 打包
- Web 端同步地标和 R2 数据

切片通过后才迁移全校建筑、6 款车辆、4 个角色、8 类任务、20 枚校徽、12 个地标、NPC、车载电台和完整天气系统。

## 验收门槛

### 空间一致性

- 21 个镜头可以回放。
- 5,143 帧位姿全部通过校验。
- 12 个关键地标的 R2 转换误差不超过 0.25 米。
- 主楼、门厅、101 教室、校门、广场、球场和道路没有明显漂移。

### 玩法完整性

- 4 个角色可以切换。
- 6 款载具可以驾驶。
- 8 类任务可以开始、失败、完成和保存。
- 20 枚校徽可以收集并恢复。
- 12 个地标可以发现。
- 航拍、拍照、天气、昼夜、广播、NPC 和小地图正常。

### 性能和发布

- GTX 1650 4GB 目标为 1080p Balanced 档稳定 60 FPS。
- Android Balanced 档目标为稳定 30 FPS。
- 不允许出现黑屏、空场景、缺失材质、丢失碰撞或脚本错误。
- 每次构建都要保存提交 SHA、资产哈希、R2 校验结果和打包日志。

## 使用方式

手动触发 `Languang Campus Unreal Cloud Build`，选择 Release tag 和需要的目标平台。

```text
release_tag  v7.0.0
build_windows true
build_android true
build_web true
```

推送涉及 `lab/R2`、`unreal-campus` 或构建工具的提交时，工作流会自动执行 R2 校验和目标构建。原有 `pages.yml` 继续负责 Web 发布，原有 Godot/Blender 工作流继续负责现有原生版本。
