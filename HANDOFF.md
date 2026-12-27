# HANDOFF.md — 蓝光中学 3D（5 天冲刺交接文档）

## 1. 当前总目标与验收标准
在 5 天内将 `Bailan766/languang-campus-3d` 推进至 **1:1 GTA 5 全功能操作与 UI 体验 + `cf40620` 实拍写实细节 + 全端流畅适配**（Unreal 5.5 + Three.js Web + Blender）。
验收标准：
- `unreal-campus/Tests/*Tests.cpp` 全部使用 `g++ -std=c++20 -Wall -Wextra -pedantic` 零警告编译通过；
- `python3 -I unreal-campus/Tests/verify_r2.py` 校验 21 镜头 / 5,143 帧 / 698 棵树与 `lab/R2/` 空间真值通过；
- `walk-src/*.js` 通过 `node --check`（及有 `node_modules` 时 `esbuild` 打包），`blender_build/*.py` 与 `tools/*.py` 通过 `py_compile`，`git diff --check` 无空白错误；
- 严禁改动 `lab/R2/`、严禁引入 GPL/AGPL/LGPL 代码、严禁在代码/日志/测试出现真实密钥或个人敏感信息。

## 2. 已完成改动清单
- **CI 门禁 & 规划文档**：`.github/workflows/unreal-campus.yml`（`validate-r2` 自动编译全量 `Tests/*Tests.cpp` + `verify_r2.py`）、`BACKLOG.md`、`HANDOFF.md`。
- **Unreal 5.5 C++20 核心与子系统 (`unreal-campus/Source/LanguangCampus/`)**：
  - `LanguangCampus.Build.cs`（接入 `UMG`、`Slate`、`SlateCore`）与 `Config/DefaultEngine.ini`（`r.PSOPrecaching=1`、`r.DynamicRes.OperationMode=2`、Android Arm64/ASTC）；
  - `Public/CampusHudCore.h` & `CampusGtaHudSubsystem.*`（动态倾斜/速度缩放小地图、`Z` 三段切换、警员视线锥与消星闪烁、三色状态条阈值、长按 `0.25x` 扇形轮盘与滞回、9 态 8 应用 iFruit 手机）；
  - `Public/CampusInputAdaptationCore.h` & `CampusInputAdaptationSubsystem.*`（KB+M/Gamepad/Touch 毫秒级热切换、动作提示表、刘海/带鱼屏 SafeZone、CJK 字体链、4 预设布局 JSON 序列化与损坏回滚）；
  - `Public/CampusCharacterCore.h` & `CampusCharacterSubsystem.*`（冲刺体力与惯性、Vault 翻越、跌落伤害与 Ragdoll、18–135mm 焦距 FOV、3 段高空切人状态机、主楼门厅 `1.16m` & 101 教室 `0.085m` 门框碰撞豁免）；
  - `Public/CampusVehicleCore.h` & `CampusVehicleEcologySubsystem.*`（8 款载具参数表、悬挂侧倾/漂移/烧胎/氮气/空中姿态/上下车、4 FM 电台、多星警力路障调度、JSON 检查点存档）；
  - `Public/CampusPerfCore.h` & `CampusPerfScalerSubsystem.*`（1.4s 滑动窗口 FPS + `1% Low`、PC `72%–100%` / Android `70%–95%` 动态分辨率、`275m` 树木空间剔除）；
  - 单元测试：`Tests/CampusCoreMathTests.cpp`、`Tests/CampusHudInputTests.cpp`、`Tests/CampusGameplayPerfTests.cpp`。
- **Three.js 网页版 & `cf40620` 实拍细节**：
  - `walk-src/r2-minimap.js`、`r2-gta5-hud.js`、`r2-controls.js`、`r2-app.js`、`template.html`、`styles.css`：1:1 GTA 5 左下角动态 GPS 小地图、三色状态条、右上角警星时钟、长按 `Alt` 扇形轮盘、iFruit 智能手机、Gamepad API 与 SafeZone CSS 适配；
  - `unreal-campus/Content/Data/campus_real_props.json`（`cf40620` 41 项媒体资产索引）；
  - `blender_build/gen_signs.py` & `build_campus_hq.py`（修复 `Classroom_WallCharts` `yaw=180.0`、校准室内光 `1050W`/`1100W`、新增照片 71《每日学习任务》黑板/「落实“背会、听懂、会做” 追求“学精、用熟、善成”」蓝色海景标语/三叶吊扇/18.9L 桶装水）；
  - `walk-src/r2-details.js`（新增 `InstancedMesh` 屋顶「创中国名校」钢架、绿色安全出口灯、广播喇叭、直饮水亭、石桌石凳、成对空调外机、101 室吊扇与后墙标语及桶装水）。

## 3. 已运行验证与真实结果
- `python3 -I unreal-campus/Tests/verify_r2.py` -> `R2 verification passed: 21 shots, 5143 poses, 698 trees`
- `CampusCoreMathTests.cpp` (`g++ -std=c++20 -Wall -Wextra -pedantic`) -> `CampusCoreMathTests passed`
- `CampusHudInputTests.cpp` (`g++ -std=c++20 -Wall -Wextra -pedantic`) -> `CampusHudInputTests passed`
- `CampusGameplayPerfTests.cpp` (`g++ -std=c++20 -Wall -Wextra -pedantic`) -> `CampusGameplayPerfTests passed`
- `node --check walk-src/*.js` (10 files) -> exit code `0`
- `python3 -m py_compile blender_build/gen_signs.py blender_build/build_campus_hq.py tools/build.py tools/verify.py` -> exit code `0`
- `git diff --check` -> exit code `0`
- 说明：Linux 环境未安装 UE5 Editor / Blender / `node_modules`，原生 UE 打包与 `npm run build` 需 Windows runner / 联网 `assets:fetch` 环境。

## 4. 未完成事项与下一步第一条指令
00:00（Asia/Shanghai）Pirten 额度恢复后，由 `codex`（`gpt-6.2-sol`）阅读本文档后立即按顺序推进：
1. 在 `unreal-campus/Source/LanguangCampus/` 下继续补全可视 UMG/Slate Widget C++ 控件类（HUD Canvas、扇形轮盘绘制、iFruit 屏幕 Widget）、ChaosVehicles Pawn/Actor 与 NPC/20 枚黄金校徽 Actor 接入，并写对应 `Tests/*Tests.cpp` 保持 `g++ -std=c++20` 零警告通过；
2. 安装/检查网页依赖（或校验 `walk-src` 交互与 Godot `godot-campus/scripts/*.gd` 同步）并完善 `cf40620` 其余建筑细部（连廊红幅优化、田径场外米黄住宅楼与 `LGZX` 校服 NPC 配色变体）；
3. 提醒：当前 GitHub `origin` 远程 Token 对推送返回 `403`，所有验证通过的改动请继续栈式提交在本地 `feat/gta5-sprint` 分支。

## 5. 关键约束与已排雷结论
- `lab/R2/` 坐标系锁定：`origin_px=[781.5,655.0]`, `M_PER_PX=0.3208364643913673`, `FAC=1.0694548813045577`。
- `DynamicPerfScaler` 的 `1% Low` 统计必须使用 `ceil(0.99 * N) - 1` 索引，避免 84 帧滑窗内单帧毛刺被 `floor` 忽略。
- `Classroom_WallCharts` 朝北面应为 `yaw=180.0`（`0.0` 会镜像文字）；室内 `AREA` 灯能量上限控制在 `900-1200W` 防白曝。
- Pirten 合规硬约束：单会话 2+ 轮、20–75 次工具调用，78–80 轮或 180K–200K input tokens 前写好交接停下；严禁 `/compact` 与密钥输出。
