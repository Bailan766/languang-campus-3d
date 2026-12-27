# Languang Campus 3D · 5 天全速冲刺原子级任务清单 (`BACKLOG.md`)

> 本清单追踪 `Bailan766/languang-campus-3d` 向 **1:1 GTA 5 全操作与 UI 体验 + `cf40620` 实拍写实细节 + 全端流畅适配** 演进的所有原子可测任务。

---

## Phase 1 — R2 真值底座与 GTA 5 状态核心（已完成）
- [x] 修复 `UR2CoordinateSubsystem::PixelsToWorldCentimeters` / `WorldCentimetersToR2` Unreal Z-up 厘米轴映射
- [x] 实现 `UR2CoordinateSubsystem::AerialPoseToWorldTransform` 与 `AerialPoseToFovDegrees`
- [x] 实现 `UR2TruthDataSubsystem` 解析 `layout.json` / `registration.json` / 21 镜头 5,143 帧 / 698 棵树
- [x] 实现 `CampusCoreMath.h` 与 `UCampusGtaVStateSubsystem`（三色状态条、5 星通缉 LoS 消星、4 角色槽、iFruit 手机/电台/GPS 状态）
- [x] 建立 `unreal-campus/Tests/CampusCoreMathTests.cpp` 与 `verify_r2.py` 确定性校验
- [x] 修复 `ToCoreQuickAction` 返回类型与清理多余头文件引用
- [x] 在 `.github/workflows/unreal-campus.yml` 的 `validate-r2` 接入全量 `g++ -std=c++20`、`verify_r2.py`、`verify_cf40620_details.py` 与 `verify_walk_src.mjs` 自动门禁

---

## Phase 2 — 1:1 GTA 5 全操作 UI、扇形轮盘与 iFruit 手机（Unreal + WebGL 同步完成）
- [x] `LanguangCampus.Build.cs` 增补 `UMG`、`Slate`、`SlateCore` 模块依赖
- [x] `CampusHudCore.h` & `UCampusGtaHudSubsystem`（动态倾斜/速度缩放小地图、`Z` 三段切换、警员视线锥与消星闪烁、三色状态条阈值、长按 `0.25x` 扇形轮盘与滞回、9 态 8 应用 iFruit 手机）
- [x] `CampusHudRenderCore.h` + `SCampusGtaHudWidget` (`SCompoundWidget`) + `UCampusGtaHudUserWidget` (`UUserWidget`) 原生 Slate GPU HUD 绘制与绑定
- [x] WebGL 版：`walk-src/r2-gta5-hud.js`、`r2-minimap.js`、`r2-app.js`、`template.html`、`styles.css` 完整实现小地图雷达、LoS 视线锥、三色条、警星资金、长按 `Alt` 轮盘与 11 屏 iFruit 手机

---

## Phase 3 — 全平台输入热切换、SafeZone 与自定义布局适配（已完成）
- [x] `CampusInputAdaptationCore.h` & `UCampusInputAdaptationSubsystem`（键鼠/手柄/触控毫秒级热切换、`[E]`/`(X)`/触钮提示、径向死区、刘海/带鱼屏 SafeZone、CJK 字体回退链、4 预设 JSON 序列化与损坏回滚）
- [x] `walk-src/r2-controls.js`、`r2-gameplay.js`、`styles.css` 接入 Gamepad API、`env(safe-area-inset-*)` 与可拖拽 HUD 布局编辑器

---

## Phase 4 — 拟真角色物理、三段高空切人 & 可进室内交互（已完成）
- [x] `CampusCharacterCore.h` & `UCampusCharacterSubsystem`（冲刺体力/惯性、Vault 翻越、跌落伤害与 Ragdoll、18–135mm 焦距 FOV、3 段高空切人相机轨道、主楼门厅 `1.16m` & 101 教室 `0.085m` 门框碰撞豁免）
- [x] `ACampusInteractiveDoorActor` 平滑铰链开门与门框碰撞豁免 Actor
- [x] `walk-src/r2-app.js` 同步三段高空切人、18–135mm 快拍焦距与室内通行高度

---

## Phase 5 — 载具物理、校园生态、警星追捕、20 校徽与 8 大任务（已完成）
- [x] `CampusVehicleCore.h` & `UCampusVehicleEcologySubsystem` + `ACampusVehiclePawn`（8 款载具、悬挂侧倾/俯仰、手刹漂移、烧胎、氮气加速、空中俯仰横滚、上下车、动态 FOV、4 套 FM 电台、警力路障调度与 JSON 检查点存档）
- [x] `CampusWorldProgressionCore.h` & `UCampusWorldProgressionSubsystem` + `ACampusNpcActor` + `ACampusCollectibleBadgeActor`（20 枚黄金校徽解锁无限氮气、8 大任务、5,143 帧航拍回放与实景分屏对比、分时段校园日程）
- [x] WebGL 版：`walk-src/r2-vehicles.js` 与 `r2-gameplay.js` 同步可驾驶 8 款载具、`LGZX` 冬装 NPC 与警员 LoS 巡逻、20 黄金校徽、8 校园任务与 5,143 帧航拍分屏对比

---

## Phase 6 — `cf40620`（36 张实拍 + 5 个视频文件）1:1 校园细节精雕（已完成）
- [x] 盘点 `蓝光照片/` 与 `蓝光视频/` 元数据并写入 `unreal-campus/Content/Data/campus_real_props.json`（41 项）
- [x] 修复 `blender_build/build_campus_hq.py` 中 `Classroom_WallCharts` `yaw=180.0` 并校准室内区域光（`1050W`/`1100W`）
- [x] 更新 `blender_build/gen_signs.py` & `build_campus_hq.py` & `walk-src/r2-details.js`：101 教室《每日学习任务》黑板、蓝色海景标语「落实“背会、听懂、会做” 追求“学精、用熟、善成”」、LED 灯管、三叶吊扇、蓝灰钢框门、18.9L 桶装水、屋顶钢架「创中国名校」、绿色安全出口灯、广播喇叭、直饮水亭、石桌石凳、成对空调外机、一楼防盗窗、白色下水管、白色红圈树干、银杏金叶及校外米黄公寓楼

---

## Phase 7 — 流畅度闭环与全仓库验证门禁（源码与自动化校验已完成）
- [x] `CampusPerfCore.h` & `UCampusPerfScalerSubsystem` + `DefaultEngine.ini`（1.4 秒滑动窗口 FPS / `1% Low`、PC `72%–100%` / Android `70%–95%` 动态缩放、275m 树木剔除、PSO 预热与 Android ASTC）
- [x] 4 套 C++20 单元测试、`verify_r2.py`、`verify_cf40620_details.py`（实绘 PNG 校验）、`verify_walk_src.mjs`（WebGL 模块运行时行为校验）、`node --check` 与 `py_compile` 全数通过

---

## 发布构建说明（需在 GitHub Actions 云端执行以生成最新 `.exe` + `.apk` Release 资产）
- 仓库已内置 `.github/workflows/build-native-cs2.yml`（生成 `LanguangCampus-GTA-Win64-<tag>.zip` 含 `LanguangCampusCS2.exe` 与 `LanguangCampus-GTA-<tag>.apk` 并自动发布到 GitHub Release）及 `.github/workflows/unreal-campus.yml`（Windows Self-Hosted Unreal Runner）。
- 当前本地提交位于 `feat/gta5-sprint`；推送到远程后即可触发工作流生成包含最新全部改动的 `.apk` 与 `.exe` 发行版。
