# Languang Campus 3D · 5 天全速冲刺原子级任务清单 (`BACKLOG.md`)

> 本清单追踪 `Bailan766/languang-campus-3d` 向 **1:1 GTA 5 全操作与 UI 体验 + `cf40620` 实拍写实细节 + 全端流畅适配** 演进的所有原子可测任务。每完成一批均需通过 `g++ -std=c++20` / `python3` / `node --check` / `git diff --check` 校验后勾选 `[x]` 并提交到 `feat/gta5-sprint`。

---

## Phase 1 — R2 真值底座与 GTA 5 状态核心（已完成）
- [x] 修复 `UR2CoordinateSubsystem::PixelsToWorldCentimeters` / `WorldCentimetersToR2` Unreal Z-up 厘米轴映射
- [x] 实现 `UR2CoordinateSubsystem::AerialPoseToWorldTransform` 与 `AerialPoseToFovDegrees`（对齐 `aerial_sync.gd` 与 `航拍相机.json`）
- [x] 实现 `UR2TruthDataSubsystem` 解析 `layout.json` / `registration.json` / 21 镜头 5,143 帧 / 698 棵树
- [x] 实现 `CampusCoreMath.h` 与 `UCampusGtaVStateSubsystem`（三色状态条、5 星通缉 LoS 消星、4 角色槽、iFruit 手机/电台/GPS 基础状态）
- [x] 建立 `unreal-campus/Tests/CampusCoreMathTests.cpp` 与 `verify_r2.py` 确定性校验
- [x] 修复 `ToCoreQuickAction` 返回类型与清理多余头文件引用
- [x] 在 `.github/workflows/unreal-campus.yml` 的 `validate-r2` 接入全量 `g++ -std=c++20` + `verify_r2.py` 自动门禁

---

## Phase 2 — 1:1 GTA 5 全操作 UI、扇形轮盘与 iFruit 手机（Unreal + WebGL 同步）

### 2.1 Unreal `CampusHudCore.h` & `UCampusGtaHudSubsystem`
- [x] `LanguangCampus.Build.cs` 增补 `UMG`、`Slate`、`SlateCore` 模块依赖
- [x] 实现动态透视矩形 GPS 小地图核心模型（步行 vs 驾车速度自动缩放/俯仰倾斜/提前预瞄）
- [x] 实现 `Z` 键三段小地图模式循环（常规 → 放大全校概览 → 还原）
- [x] 实现校园道路网与地标向小地图投影裁剪 + 实时 GPS 路径距离/ETA 计算
- [x] 实现警员视线锥（View Cone）二维投影与红蓝交替 / 灰色闪烁倒计时显示状态
- [x] 实现三色状态条呼吸阈值逻辑（生命 `<25%` 告警脉冲、护甲吸收、特殊能力充能/消耗）
- [x] 实现长按呼出扇形轮盘（角色切换轮盘 / 电台轮盘 / 道具轮盘）：`0.25x` 时间膨胀 + 极坐标死区 + 角度滞回防抖 + 松开确认
- [x] 实现完整多级 iFruit 手机状态机（9 态 8 应用：主屏/GPS/联系人任务/载具库/拍照/天气时间/校徽/HUD布局/快存）
- [x] 实现 `UCampusGtaHudSubsystem` UWorldSubsystem 包装与 Blueprint 接口
- [x] 增补 `CampusHudInputTests.cpp` 全量覆盖小地图缩放/裁剪/视线锥、扇形轮盘滞回、手机多级跳转
- [ ] 在 Unreal 5.5 编辑器 / C++ `SCompoundWidget` 中搭建可视化 UMG/Slate 渲染层并绑定 `UCampusGtaHudSubsystem`

### 2.2 Three.js 网页版 1:1 GTA 5 HUD 与操作 (`walk-src/`)
- [x] 新增 `walk-src/r2-gta5-hud.js` 管理三色精细状态条、右上角通缉警星/金钱时钟、沉浸 5 秒自动隐退
- [x] 升级 `walk-src/r2-minimap.js` 为左下角 GTA 5 风格矩形旋转/跟随视角 GPS 小地图（`Z` 键三段缩放、道路规划线与地标传送）
- [x] 实现网页端按住 `Alt` 呼出扇形角色/电台切换轮盘（极坐标扇区高亮、时间慢放、Web Audio 音效、松开执行三段式切人过渡）
- [x] 实现网页端 `M`/`↑`/触钮滑出可操作 iFruit 校园智能手机（GPS/天气/时间/拍照/HUD预设/存档读写 `localStorage`）
- [x] 更新 `walk-src/template.html`、`walk-src/styles.css`、`walk-src/r2-app.js` 完整接线并通过 `node --check` 检验

---

## Phase 3 — 全平台输入热切换、SafeZone 与自定义布局适配
- [x] 实现 `CampusInputAdaptationCore.h`：KeyboardMouse / Gamepad / Touch 最后活跃设备毫秒级热切换
- [x] 实现三端动作按键提示表（`[E]` / `(X)` / 触控浮钮图标映射）与手柄径向死区配置
- [x] 实现屏幕 `SafeZone` 刘海/挖孔内缩 + `16:9` / `16:10` / `21:9` 带鱼屏锚点约束 + DPI 缩放（`0.75x–1.50x`）+ CJK 字体回退链
- [x] 实现 4 套预设与单控件位置/缩放/透明度 JSON 序列化与损坏回滚
- [x] 实现 `UCampusInputAdaptationSubsystem` UObject 封装及 `CampusHudInputTests.cpp` 单元测试
- [x] 升级 `walk-src/r2-controls.js` 接入浏览器标准 Gamepad API（双摇杆/扳机/快捷切换）与安全区 CSS `env(safe-area-inset-*)`

---

## Phase 4 — 拟真角色物理、三段高空切人 & 可进室内交互
- [x] 实现 `CampusCharacterCore.h`：真实起步加速度/急停惯性、冲刺体力消耗恢复、低矮障碍翻越（Vault）
- [x] 实现跌落伤害阈值计算（`11.5 m/s`）、Ragdoll 布娃娃状态切换与安全恢复
- [x] 实现 18–135mm 专业拍照焦距 FOV 变换与 GTA 5 三段高空切人相机状态机（`Ascend -> Pan -> Descend`）
- [x] 实现主楼一楼门厅（`1.16m`）与西翼 101 教室（`0.085m`）门框碰撞豁免与室内高程映射 (`CampusCharacterSubsystem`)
- [x] 在 `walk-src/r2-app.js` 同步三段高空切人 (`skySwitchTimer`)
- [ ] 在 Unreal 5.5 地图/Actor 中挂载 `Door_MainLobby` / `Door_Classroom1` 铰链旋转动画与弹簧臂防穿墙测试

---

## Phase 5 — Chaos 载具物理、校园生态、警星追捕与电台任务
- [x] 实现 `CampusVehicleCore.h`：8 款蓝光载具（SuperGT、MuscleCar、PoliceCruiser、SchoolBus、EScooter、RoadRacer、Infernus、Cheetah）独立参数表
- [x] 实现载具悬挂侧倾/俯仰、手刹漂移、原地烧胎、氮气加速、空中俯仰横滚与上下车偏移出口
- [x] 实现 4 套校园 FM 电台状态、警力多星级路障/警车/搜捕视线锥调度表与 JSON 存档检查点/损坏回滚
- [x] 实现 `UCampusVehicleEcologySubsystem` 封装并补齐 C++20 `CampusGameplayPerfTests.cpp` 全量单元测试
- [ ] 在 Unreal 5.5 接入 ChaosVehicles 实体 Actor、校园 NPC 日常寻路实体与 20 枚黄金校徽/8 大任务触发器

---

## Phase 6 — `cf40620`（36 张实拍 + 4 段视频）1:1 校园细节精雕
- [x] 盘点 `蓝光照片/`（36 张）与 `蓝光视频/`（5 个媒体文件）元数据并写入 `unreal-campus/Content/Data/campus_real_props.json`（41 项）
- [x] 修复 `blender_build/build_campus_hq.py` 中 `Classroom_WallCharts` 水平镜像（`yaw=180.0`）并校准室内区域光（`1050W`–`1100W`）
- [x] 基于照片 71 更新 `blender_build/gen_signs.py` 与 `build_campus_hq.py`：新增《每日学习任务》黑板与蓝色海景标语「落实“背会、听懂、会做” 追求“学精、用熟、善成”」、三叶吊扇、角落 18.9L 蓝色桶装水
- [x] 基于照片 49/50/53/54/57/60/66/80/84 更新 `walk-src/r2-details.js`：屋顶钢架「创中国名校」、绿色安全出口灯、广播喇叭、蓝白直饮水亭、石桌石凳、成对空调外机、101 室吊扇与后墙标语及桶装水（全 `InstancedMesh` 低 DrawCall）
- [ ] 在有 Blender 与 `payload/` 的环境重烘 `.blend`/`.glb` 贴图并导出新版网页/Unreal 资产包

---

## Phase 7 — 流畅度闭环优化与全仓库回归门禁
- [x] 实现 `CampusPerfCore.h` 与 `UCampusPerfScalerSubsystem`：1.4 秒滑动窗口采样 FPS / `1% Low` / 动态分辨率缩放（PC `72%–100%`，Android `70%–95%`）与 `275m` 树木空间剔除
- [x] 更新 `unreal-campus/Config/DefaultEngine.ini` 开启 `r.PSOPrecaching=1`、`r.DynamicRes.OperationMode=2` 与 Android ASTC/Arm64 配置
- [x] 全仓库端到端验证：`g++ -std=c++20`（`CampusCoreMathTests`、`CampusHudInputTests`、`CampusGameplayPerfTests`）、`verify_r2.py`、`py_compile`、`node --check` 与 `git diff --check` 全部通过
- [ ] Windows `self-hosted` Runner 执行 UE 5.5 Win64 Shipping / Android ASTC APK 打包与实机帧率压测
