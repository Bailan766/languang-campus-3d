# 蓝光中学 3D 数字孪生与 Cycles 光追罪恶都市双端开放世界 — 开发者完整交接文档 (`v7.0.0`)

> 本文档面向接手本项目的二次开发人员，覆盖 **仓库/目录地图、像素-三维-航拍相机数学坐标系、云端 Blender 4.2 建模/烘焙/音频管线、Godot 4.3 Forward+ 模块化原生引擎、WebGL 版结构、GitHub Actions 纯云端 CI/CD、骁龙/天玑/麒麟芯片级稳 60 帧与显卡驱动优化手册、极简 4 区 HUD 与拖拽改键架构，以及避坑清单**。

---

## 1. 项目总览与资产/仓库地图

- **GitHub 源码仓库**：`https://github.com/Bailan766/languang-campus-3d`（本地克隆：`D:\蓝光3d\三维校园重构\GitHub发布_R2\repo_v2_1`）
- **在线网页漫游版（`v2.1.0`）**：
  - 全校第一/第三人称漫游直达：`https://bailan766.github.io/languang-campus-3d/walk/`
  - 全校三维总览门户：`https://bailan766.github.io/languang-campus-3d/`
- **版本演进与产物对照表**：

| 版本 | 引擎与管线 | 核心能力 | Release 地址 / 本地路径 |
| :--- | :--- | :--- | :--- |
| `v2.0.0` | Three.js WebGL | 基础全校 R2 三维总览 | Release `v2.0.0` |
| `v2.1.0` | Three.js + Vite | 1P/3P `LGZX` 校服角色、82 张实拍细节、离线单 HTML | `全校第一人称_R2/` & Release `v2.1.0` |
| `v3.0.0` | Blender 4.2 + Godot 4.3 | 去周围假建筑 `X`、阴天柔光 PBR、21 镜头 5143 帧航拍、Win64 `.exe` | Release `v3.0.0` |
| `v4.0.0` | 模块化 Godot + Shader | 抖音张拉膜校门/校名墙、可进门厅与 101 教室、Ray-AO、晚自习夜景、声景/投篮/雷达/拍照/卷帘 | Release `v4.0.0` |
| **`v4.1.0`** | **全修 + 稳帧 + 监控版** | **修 4 项 Bug、3D 窗台/屋顶/门柱/篮架精雕、动态 FSR 稳 60+ FPS、实时 GPU/CPU/1%低帧监控** | **Release `v4.1.0`** |
| `v5.0.0–v5.0.3` | 双端 GTA 圣安地列斯版 | Poly Haven CC0 高清 PBR、5x 精雕双女主+男生 GLB、6 台载具、Android `BaseMaterial3D` 可见性修复、音量设置 | Release `v5.0.0` / `v5.0.3` |
| **`v6.0.0`** | **写实画质 × Veloce × 罪恶都市全芯片 60 帧版** | **3 套 2K 全景实景天空 + 风化细节图、Veloce 烧胎/甜甜圈/弹射/双踏板/计时赛、Pay 'n' Spray 喷漆消星、4 大产业收租、6 座慢镜特技跳台、汤米花衬衫 + Infernus & Cheetah（共 8 车）、骁龙/天玑/麒麟三芯片专优、极简 4 区 UI + 常驻 FPS 胶囊 + 拖拽/PC 自定义改键** | **Release `v6.0.0`** |
| **`v7.0.0`** | **Blender Cycles 光追全烘焙 + 4K/1080p 媒体旗舰版** | **1024px `Classroom101_Interior` / `Lobby_Interior` `COMBINED` 光追光照贴图 + 全校室外 RGB GI `COLOR_0` 烘焙、`Mat_CyclesBaked_*` 双端兼容加载、`512px RGBA` 交叉叶簇树冠（零尖刺三角）、`AgX` 4 张 `4K (3840×2160)` 实景壁纸 + `1080p/24fps` 三镜头电影短片、`⚡ 快捷轮盘` 直达教室/大厅传送** | **Release `v7.0.0`（当前最新主线）** |

- **原始素材与本地工程目录 (`D:\蓝光3d\`)**：
  - `D:\蓝光3d\照片实拍\`：82 张校园地面与建筑实拍照片（校门、主楼字牌、连廊、`三字经`、`每天四问`文化牌、校服、广场等）。
  - `D:\蓝光3d\视频\`：三段原始航拍 MP4（`V1` 26.84s、`V2` 51.78s、`V3` 35.04s）。
  - `D:\蓝光3d\三维校园重构\全校第一人称_R2\`：WebGL 离线单页与 Vite 源码 (`src/r2-*.js`, `scripts/build-offline.mjs`)。
  - `D:\蓝光3d\三维校园重构\GitHub发布_R2\repo_v2_1\`：**唯一核心 Git 仓库**，关键子目录：
    - `lab/R2/`：核心真值标定数据（`layout.json`, `registration.json`, `cameras.json`, `航拍相机.json`）；
    - `blender_build/`：纯云端 Blender 4.2 贴图/音效/建模/烘焙/出片脚本；
    - `godot-campus/`：Godot 4.3 Forward+ 模块化工程（`scripts/`, `shaders/`, `scenes/`, `data/aerial_refs/`）；
    - `.github/workflows/`：`build-native-cs2.yml`（主云端构建）、`pages.yml`（WebGL 发布）、`fetch-douyin-refs.yml`（云端抖音抽帧工具）。

---

## 2. 核心空间坐标系与航拍 5,143 帧数学换算（严禁改坏！）

本项目所有建筑、树木、碰撞体、相机轨道均锁定在 **R2 标定坐标系** 下，数据源位于 `lab/R2/registration.json` 与 `lab/R2/layout.json`：

- `origin_px = [781.5, 655.0]`（正射纠偏底图像素原点：主楼前广场中轴）
- `M_PER_PX = 0.3208364643913673`（每像素对应真实米数）
- `FAC (uniformScale) = 1.0694548813045577`（原始布局高度换算真实米数的比例因子）

### 2.1 三大坐标系转换公式

1. **像素坐标 `(px, h_raw, pz)` → Godot 4 / glTF 2.0 右手 Y-up（单位：米）**：
   ```text
   wx = (px - 781.5) * 0.3208364643913673    # +X 为东
   wz = (pz - 655.0) * 0.3208364643913673    # +Z 为南，-Z 为北（主楼朝南）
   wy = h_raw * 1.0694548813045577           # +Y 为高度向上
   ```
   *(若高度已是绝对米制 `y_m`，直接用 `wy = y_m`，勿再乘 `FAC`。)*

2. **glTF (Y-up) ↔ Blender (Z-up)**：
   ```text
   B.x = wx
   B.y = -wz
   B.z = wy
   ```
   Blender 导出 glTF 时会自动执行上述逆变换，保证 Godot 加载 `campus_hq.glb` 后与 `layout.json` / `r2-trees-data.json` 坐标零误差重合。

3. **21 镜头 / 5,143 帧航拍外参还原 (`lab/R2/航拍相机.json`)**：
   每帧位姿 `q = [rx, ry, rz, tx, ty, tz, focal]`（OpenCV Rodrigues 旋转向量 + 平移向量 + 焦距），还原公式：
   - **Godot 4 (`scripts/aerial_sync.gd`)**：
     ```gdscript
     var axis := Vector3(q[0], q[1], q[2])
     var R := Basis.IDENTITY if axis.length() < 1e-8 else Basis(axis.normalized(), axis.length())
     var t := Vector3(q[3], q[4], q[5]) * uniform_scale
     var m_inv := Transform3D(R, t).affine_inverse()
     var flip := Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, -1))
     camera.global_transform = Transform3D(m_inv.basis * flip, m_inv.origin)
     camera.fov = rad_to_deg(2.0 * atan(225.0 / float(q[6])))
     ```
   - **Blender 4.2 (`blender_build/build_campus_hq.py`)**：
     ```python
     C = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
     D = Matrix(((1, 0, 0), (0, -1, 0), (0, 0, -1)))
     cam_pos = C @ (-FAC * (R.transposed() @ t))
     cam_rot = (C @ R.transposed() @ D).to_quaternion()
     cam_data.lens = focal * 36.0 / 800.0  # cameras.json 1280px 基准用 1280.0
     ```

### 2.2 纯校园主体准则
导入 `languang-r2.glb` 时**必须剔除前缀为 `X`（校外假体块）和 `V`（旧球形树）的所有对象**，再挂接 `r2-trees-data.json` 中的 698 棵扫描实景树（含白底红环树干）。任何新增雕琢均不得越出校界或遮挡 `V1/V2/V3` 航拍视锥。

---

## 3. 云端 Blender 4.2 建模、烘焙与音频管线 (`blender_build/`)

| 文件 | 运行环境 | 职责 |
| :--- | :--- | :--- |
| `blender_build/gen_signs.py` | 系统 Python 3 + `Pillow` + `fonts-noto-cjk` | 解压 `walk-assets-v2.1.0.zip`，预调色生成低饱和去塑料感 PBR 砖石/草地/风化灰石板贴图（规避 glTF 丢失 Mix 节点）；绘制主楼金字、LED 屏、《三字经》、蓝色宣传栏、弧形「蓝光中学 2008」石碑、教室黑板与标语、2×2 室内视差图集 `interior_room_atlas.png` |
| `blender_build/gen_audio.py` | 系统 Python 3 + `NumPy` + `wave` | 纯代码程序化合成 13 份 16-bit 22050Hz 单声道 WAV（5 种地表脚步声、微风/鸟鸣/雨声循环、校园和弦电铃、推门声、篮球弹跳/刷网声、探索音效），总计仅 `~653 KB`，零版权风险 |
| `blender_build/build_campus_hq.py` | Blender 4.2.3 LTS Headless（仅内置库） | 1. 去 `X/V` 与盒装米制 UV；<br>2. 实景加建：3D 窗台窗眉、外廊白栏杆、屋顶机房、柱廊石方柱、花坛、广场长椅、白色双帆张拉膜东南校门、弧形校名墙、大道高杆路灯、南球场钢化玻璃篮板；<br>3. `bmesh.ops.bisect_plane` 切片雕刻打通**主楼一楼门厅**与**西翼 101 标准教室**，生成带铰链原点的独立门体 `Door_MainLobby`、`Door_Classroom1`；<br>4. `BVHTree` 10 向斐波那契半球射线采样将建筑 AO 烘焙到 `COLOR_0` 顶点色；<br>5. 导出 `campus_hq.glb` 与 `campus_tree_hq.glb`（树叶采样 `indices[::4] * 1.86`）；<br>6. 渲染 6 张 Cycles + OIDN 校验静帧（`V1/V2/V3` + 广场 + 教室 + 晚自习夜景）及 32 帧 `V3` 航拍序列，最后写入 21 路 60fps 相机动画并保存 `.blend` |

---

## 4. Godot 4.3 Forward+ 模块化原生引擎架构 (`godot-campus/`)

### 4.1 目录与脚本职责

- `project.godot`：配置 Forward+、`[shader_globals]`（`campus_wetness`, `campus_night_glow`, `campus_autumn`, `campus_wind`）与默认 FSR 1.0 (`0.86`)。
- `export_presets.cfg`：Windows x64 导出预设，**务必保留 `*.json,*.glb,*.hdr,*.png,*.webp,*.wav,*.ogg,*.gdshader` 过滤规则**。
- **着色器 (`shaders/`)**：
  - `campus_pbr_wet.gdshader`：融合 `COLOR.r` 烘焙顶点 AO、雨天水平积水噪声与波纹法线（联动 SSR 镜面反射）以及玻璃窗 **Interior Mapping 伪三维室内深度 + 晚自习亮灯**。
  - `foliage_wind.gdshader`：GPU 零 CPU 开销风动（698 棵树冠、五彩三角旗、主楼五星红旗），平滑过渡 `campus_autumn`（盛夏绿冠 ↔ 金秋银杏黄叶）。
- **模块化脚本 (`scripts/`)**：
  - `campus_main.gd`：场景总控、AABB 与走廊穿行碰撞构建、Material 去重缓存 (`mat_cache`)、4 组块视锥剔除 `MultiMeshInstance3D`、4 时段光照（`T` 键，含 10 盏无阴影 `OmniLight3D` 晚自习灯光池）、细雨粒子 (`R`)、3 档画质 (`G`)、全校解析高程 (`_analytic_ground`) 与室内门框碰撞动态豁免 (`_is_blocked`)。
  - `camera_rig.gd` (`CameraRig`)：3 档物理手感（`B` 键：`0=CS2丝滑物理`、`1=工业云台零抖动`、`2=电影沉浸动态`）与专业拍照模式（`P` 键：`18–135mm` 焦距、`CameraAttributesPractical` 景深、滚转角、无 UI 截图）。
  - `perf_monitor.gd` (`PerfMonitor`)：计算 FPS 与 `1% Low`、GPU/CPU 帧耗时、`Draw Calls`；通过后台 `Thread` + `Mutex` 每 `1.5s` 静默调用 `nvidia-smi` 读取独显真实利用率/显存/温度（无黑框不卡顿）；并在默认档运行 **1.4s 窗口动态 FSR 1.0 稳帧闭环（目标 60+ FPS）**。
  - `audio_manager.gd` (`AudioManager`)：依实时像素坐标判定脚下 5 类材质播放随机音高脚步声，交叉淡入微风/鸟鸣/雨声，管理电铃/开门/投篮音效（`M` 键静音）。
  - `campus_interactions.gd` (`CampusInteractions`)：统一 `E` 键上下文交互——推开 `Door_MainLobby`/`Door_Classroom1`、主楼值班台电铃、南侧球场捡球与抛物线投篮计分（`Backspace` 球回球场）、12 地标探索打卡图鉴。
  - `aerial_sync.gd` (`AerialSync`)：接管 `F` 键 5,143 帧航拍回放及 `O` 键**实拍原片左右分屏卷帘对比**（内置 `data/aerial_refs/ref_*.webp` 总计 `266.4 KB`，`,` / `.` 滑动比对）。
  - `radar_hud.gd` (`RadarHud`)：右上角 15Hz 节流 CS2 圆形雷达小地图、实时 GPU/CPU/VRAM/1%低帧硬件监控卡片（`F3` 开关）、底部提示与 `[E]` 浮窗（全面使用 Windows `Microsoft YaHei UI` 避免缺字）。
  - `student_avatar.gd` (`StudentAvatar`)：蓝光中学 `LGZX` 藏青拼白黄条校服 3D 学生角色与步态/跳跃/飞行骨骼动画。

### 4.2 可进室内地面与碰撞坐标速查

| 室内区域 | 像素范围 `(px, pz)` | 地面高程 | 门口像素与门体节点 |
| :--- | :--- | :--- | :--- |
| **主楼一楼门厅** | `px 763.5..799.5, pz 637.5..661.5` | `1.16m`（对齐台阶顶） | 门洞 `px 777..786, pz 654.2..657.2`，铰链门 `Door_MainLobby` |
| **西翼 101 标准教室** | `px 479.5..512.5, pz 759.5..790.0` | `0.085m` | 门洞 `px 503..509, pz 787.2..790.2`，铰链门 `Door_Classroom1` |

---

## 5. WebGL 浏览器版架构 (`全校第一人称_R2/` & Pages)

- 模块位于 `D:\蓝光3d\三维校园重构\全校第一人称_R2\src\`：`r2-app.js`, `r2-physics.js`, `r2-controls.js`, `r2-environment.js`, `r2-realism.js`, `r2-details.js`, `r2-character.js`。
- 离线单 HTML 由 `scripts/build-offline.mjs` 打包为 `全校第一人称漫游_R2.html`（4.53 MB），用函数替换 `() => str` 注入脚本以规避 Three.js 混淆代码中 `$'` 被 `String.prototype.replace` 误展开成 HTML 闭合标签的致命问题。
- GitHub Pages 通过 `tools/build.py` + `tools/verify.py` + `.github/workflows/pages.yml` 自动部署在线 `walk/` 页面。

---

## 6. GitHub Actions 纯云端 CI/CD 流水线（0 本地盘占用）

1. **主客户端流水线 (`.github/workflows/build-native-cs2.yml`)**：
   - `Job 1 (ubuntu-latest)` → 安装字体/Pillow/NumPy/FFmpeg → 下载底模 `v2.0.0` + 贴图包 `v2.1.0` → 下载 Blender 4.2.3 LTS → 执行 `gen_signs.py`、`gen_audio.py`、`build_campus_hq.py` → `ffmpeg` 合成 `cycles_aerial_showcase_v4.mp4`。
   - `Job 2 (windows-latest)` → 注入 `campus_hq.glb`、`campus_tree_hq.glb`、WAV、JSON、`aerial_refs/` → 无头运行 Godot 4.3 `--import` 与 `--export-release "Windows Desktop"` → 生成默认 `D3D12` 独显启动批处理 → 校验产物 ZIP `< 78 MB`。
   - `Job 3 (ubuntu-latest)` → 创建/覆盖 GitHub Release。
   - **手动发版命令**：
     ```powershell
     gh workflow run build-native-cs2.yml -f release_tag=v4.2.0
     ```
2. **云端抖音参考抓图工具 (`.github/workflows/fetch-douyin-refs.yml`)**：
   - 在 `ubuntu-latest` 临时通过 Docker 拉起 `Evil0ctal/Douyin_TikTok_Download_API`，抓取无水印流后用 `ffmpeg` 抽帧成轻量化 WebP 上传 Artifact，**本地 0 MB 占用**。

---

## 7. 显卡驱动层与引擎层性能优化手册（针对 `GTX 980M` 等独显）

### 7.1 为什么此前未直接改动系统显卡驱动层，以及“驱动层能做什么”？
实测当前测试机硬件为 **`NVIDIA GeForce GTX 980M (4GB VRAM, Maxwell 架构)`**，但安装的 NVIDIA 驱动版本为 **`389.12`（2018 年旧版驱动）**：
- **驱动版本硬限制**：`389.12` 仅暴露 **Vulkan 1.0 API**，而 Godot 4.3 Forward+ 的 Vulkan 后端强制要求 **Vulkan 1.1+**；因此启动脚本必须默认切换为 **`--rendering-driver d3d12`**。
- **D3D12 驱动特性局限**：Godot 4.3 的 `drivers/d3d12` 尚未实现持久化 **PSO（管线状态对象）磁盘缓存**，导致每次启动需编译约 8–12 秒着色器，且整体 Draw Call 提交与显存压缩效率不如现代 **Vulkan 1.3**。
- **出于保护本机环境与 C 盘考虑**：Agent 不擅自在本地低剩余空间的系统盘刷写/覆盖内核级显卡驱动，改为通过应用层与注册表最大限度挖掘 `389.12 + D3D12` 潜能。

### 7.2 接手后立即可做的 3 项驱动层终极提速方案（预计再提 +15%~30% 帧率）
1. **升级 NVIDIA Maxwell WHQL 驱动（最核心）**：
   - 将 GTX 980M 驱动升级至 **`472.12+` 或 `550+` Game Ready / Studio 版本**即可直接解锁 **Vulkan 1.3 + 原生着色器 PSO 缓存**；
   - 随后只需双击压缩包自带的 **`用Vulkan启动_新驱动专用.cmd`**，秒开且完全消除转视角着色器编译卡顿。
2. **NVIDIA 控制面板 → 管理 3D 设置 → 程序设置（添加 `LanguangCampusCS2.exe`）**：
   - **电源管理模式** → `最高性能优先`（锁定 GTX 980M 满血 Boost 频率，避免漫游时降频掉帧）
   - **线程优化** → `开`
   - **纹理过滤 - 质量** → `高性能`
   - **低延迟模式** → `开` / `超高`（显著压低鼠标准心移动延迟）
   - **着色器缓存大小** → `10 GB` 或 `无限制`
3. **Windows 系统图形与电源绑定（已通过脚本自动写入）**：
   - 启动脚本已自动向 `HKCU\Software\Microsoft\DirectX\UserGpuPreferences` 写入 `GpuPreference=2;` 强制走高性能独显；建议配合 Windows 电源计划切为 **「高性能 / 卓越性能」**。

### 7.3 引擎层已内置的 7 项稳帧优化（`v4.1.0`）
1. **智能动态 FSR 1.0 稳 60+ 闭环**：每 1.4 秒采样滚动平均帧，低于 `56 FPS` 自动下调内部分辨率至最低 `72%`（配合 FSR 锐化 + TAA 保持清晰度），高于 `74 FPS` 且 GPU < 82% 时自动升回 `100%`。
2. **关闭 3D MSAA（省约 40% GTX 980M 显存带宽）**：默认用 TAA 抗锯齿，极大减轻老架构 4GB 显存带宽压力。
3. **材质实例去重缓存 (`mat_cache`)**：相同材质共享唯一 `ShaderMaterial` 实例，锐减 D3D12 PSO 状态切换。
4. **2-Split 2048 CSM + 树枝/树干免阴影**：仅树叶投射阴影，且 4×4 空间分块树群在 `275m` 外自动距离剔除。
5. **Cycles 射线 AO 预烘焙**：将昂贵的全局遮蔽在云端预写入 `COLOR_0`，运行时近乎 **0 GPU 耗时**。
6. **15 Hz 小地图节流 + 后台异步 `nvidia-smi` 线程**：UI 与硬件监控绝不拖累主渲染帧。
7. **全景微调合批**：窗台、屋顶机房、柱廊、长椅、篮架合批为仅 3 个额外静态网格。

---

## 8. 二次开发实操指南 (How-To Cookbook)

### 8.1 如何新增一间可进入的室内房间与开门动画？
1. 在 `blender_build/build_campus_hq.py` 的 `add_walkable_rooms()` 中仿照 `Classroom101`：
   - 调用 `carve_opening_in_mesh(ob, ...)` 切出空腔（确保只针对 `A`/`W`/`E`/`F` 对应网格）；
   - 添加内部地板/内墙/天花/家具以及带铰链原点的 `Door_<RoomName>`；
2. 在 `godot-campus/scripts/campus_interactions.gd` 注册新门节点查找；
3. 在 `godot-campus/scripts/campus_main.gd` 的 `_analytic_ground()` 与 `_is_blocked()` 中为该像素矩形范围返回室内标高并在门打开时放行碰撞。

### 8.2 如何替换或新增校园实拍文字招牌/壁画？
- 在 `blender_build/gen_signs.py` 中生成 PNG，并在 `blender_build/build_campus_hq.py` 的 `add_real_campus_details()` 调用 `make_textured_plane(name, png, px, h, pz, w_m, h_m, yaw_deg, ...)`。
- **朝向口诀**：平面局部默认法线朝南（`-Y`）。`yaw = 0°` 朝南；`yaw = +90°` 朝东（`+X`）；`yaw = -90°` 朝西（`-X`）；`yaw = 180°` 朝北（`+Y`）。站在法线正前方看文字永远是正向不镜像！

### 8.3 如何用新的抖音/航拍视频补充参考图？
1. 若要本地抽帧：用 `ffmpeg -ss <秒> -i video.mp4 -frames:v 1 -vf "scale=960:540" -q:v 60 out.webp` 放到 `godot-campus/data/aerial_refs/`，并在 `aerial_sync.gd` 注册映射。
2. 若想零本地磁盘抓抖音原片：在 GitHub 仓库 Actions 页面运行 **`Cloud Douyin Reference Frame Fetcher`**（填入视频链接），下载产出的 WebP 图板即可。

---

## 9. 踩坑避雷清单（前人血泪总结）

1. **`String.prototype.replace` 替换正则特殊串 `$'` 坑**：Node 注入超长混淆 JS 到 HTML 模板时，必须写 `.replace('@@TOKEN@@', () => code)`，绝对不能直接传字符串！
2. **Blender 独立叶面网格禁止用 `DECIMATE` 塌陷**：扫描树 `tree-lod.json` 中的叶面是相互独立的三角面片，`Collapse Decimate` 会直接将树冠粉碎成“枯枝”；正确做法是 `indices[::4]` 等距抽样完好三角面片并围绕重心放大 `1.86x`。
3. **Blender 时间轴标记劫持静帧相机**：一旦调用 `scene.timeline_markers.new(...).camera = obj`，后续 `bpy.ops.render.render()` 会自动切回第 1 帧绑定的相机导致多机位全拍同一张！**所有静态校验图必须在绑定航拍时间轴之前渲染完毕。**
4. **双面薄板必须核实法线朝向**：虽然 `use_backface_culling = False` 会让背面也可见，但背面文字会水平镜像（如 `v4.0` 曾抓到的教室黑板镜像，改 `yaw = +90°` 即正）。
5. **Blender 4.2 glTF 导出规范**：不要在 `Base Color` 前插 `Mix` / `AO` 节点（会被导出器丢弃）；用 `gen_signs.py` 提前把颜色/去饱和烘焙进 PNG，AO 走 `COLOR_0` 顶点色并在 Godot Shader 读取。
6. **Blender 4.2 API 兼容**：`mat.blend_method` 在部分 4.2 节点配置中可能变动，建议加 `hasattr(mat, 'blend_method')` 防护，且 `export_scene.gltf` 建议动态检测 `rna_type().properties`。
7. **Godot `export_presets.cfg` 资源漏打**：`.json`、`.wav`、`.webp`、`.gdshader` 均非 `.tscn/.tres`，必须显式写进 `include_filter`。
8. **Godot 内置字体缺中文**：所有新建 `Control` / `Theme`（含 `RadarMapControl` 与 `AerialSync`）务必绑定 `SystemFont`（`Microsoft YaHei UI`），切忌使用 `ThemeDB.fallback_font` 绘制中文。
9. **材质关键字过宽污染夜景**：匹配玻璃发光务必严格限定 `.to_lower().contains("glass")`，切勿包含 `blue` 或 `aqua`（否则主楼蓝立柱和双跨蓝弧顶体育馆会在夜景整块发白光）。
10. **Windows 终端与 GitHub YAML 细节**：本地 Windows PowerShell 5.1 不支持 `&&`，需用 `;` 与 `$LASTEXITCODE`；在 GitHub Actions `pwsh` 多行脚本写入批处理文件时，优先用数组 `-join "\`r\`n"` 而非易因缩进报错的 `@'...'@` Here-String。
11. **Godot 4.3 Android 移动端纯云端打包踩坑总结 (`v5.0.0`)**：
    - `project.godot` 必须显式配置 `renderer/rendering_method.mobile="mobile"` 与 `textures/vram_compression/import_etc2_astc=true`（否则 Android `--export-debug` 会拒绝导出）；
    - `ubuntu-latest` CI 里写入 `~/.config/godot/editor_settings-4.3.tres` 时禁止在 YAML heredoc 内保留行首空格缩进，推荐用 `python3` 脚本零缩进写出并注入 `$ANDROID_HOME`、`$JAVA_HOME` 及 `keytool` 生成的 `debug.keystore`；
    - Windows Runner 下载 `Godot` 安装包建议携带 `curl.exe --ssl-no-revoke --retry 4` 规避 Runner 偶发证书吊销服务器超时 (`0x80092013`)；
    - Blender 雕塑造型的车辆车体务必使用 `AutoBevel` 而非对单一 8 顶点立方体直接施用 `SUBSURF`（否则 Catmull-Clark 会把车体缩成球芯浮在车窗里）；人物刘海与肩臀接口采用紧贴发冠的连续渐变片与关节咬合重叠设计。

---

## 10. `v5.0.0` 双端 GTA 新增模块速查（Win64 + Android Snapdragon）
- **云端资产脚本 (`blender_build/`)**：`fetch_cc0_pbr.py`（Poly Haven CC0 砖墙/石板/沥青/草地/木纹 + 2K 天空 HDRI）、`gen_character_textures.py`（2048px 精细眼眸与双红杠 JK 贴图/车牌）、`build_gta_assets.py`（3 位高精雕塑角色 + 6 台倒角 GTA 载具 + 3 张 Cycles 校验图）。
- **核心玩法脚本 (`godot-campus/scripts/`)**：`character_visual.gd`（4 款角色切换与发丝飘动）、`vehicle_system.gd`（6 载具驾驶/氮气/飘移烟雾/空投召唤）、`campus_npcs.gd`（全校巡逻学生）、`gta_rpg_system.gd`（金钱/生命/体能/5星通缉/警灯巡逻车/20枚黄金校徽与 `user://languang_sa_save.json` 存档）、`gta_missions.gd`（8 大 GTA 任务 + 3D 头顶 GPS 箭头）、`gta_radio.gd`（4 套 FM 校园电台）、`gta_menu_overlay.gd`（`F1`/`I` 控制中心：全校交互地图 GPS/刷车库/作弊码/骁龙画质）、`mobile_touch_hud.gd`（多指虚拟摇杆与触控按键，Android 自动激活，`F4` 键 PC 可预览）。

---

## 11. `v7.0.0` Blender Cycles 全光追烘焙与 4K 媒体管线补充
- **`Mat_CyclesBaked_*` 光照贴图机制**：`build_campus_hq.py` 中的 `bake_cycles_gi_and_interiors()` 在 `export_glb_safe()` 前会为 `Classroom101_Interior` 与 `Lobby_Interior` 生成 `CyclesBakeUV` + `1024×1024 COMBINED` 路径追踪光照贴图并打包为单材质 `Mat_CyclesBaked_*`，随后立即恢复原始高反 PBR 材质用于渲染 4 张 `3840×2160` 4K 壁纸与 `48` 帧电影序列；Godot 的 `_upgrade_materials()` 对 `Mat_CyclesBaked_*` 统一保持原生 `BaseMaterial3D (SHADING_MODE_UNSHADED)`，确保桌面端与安卓端呈现完全一致的 Cycles 光影而不重复叠光。
- **交叉 RGBA 叶簇树冠**：`gen_signs.py` 生成 `tex/leaf_cluster_rgba.png`，`build_tree_template_meshes()` 构造黄金角交叉双四边面替代三角片（带 `CLIP 0.45` 与 `Subsurface Weight = 0.25`；注意 `698` 棵树开启 `Subsurface` 时 CPU Cycles 全校渲染耗时约 `1.5h`）；`foliage_wind.gdshader` 通过 `alpha_cutout` (`ALPHA_SCISSOR_THRESHOLD = 0.45`) 与 `BACKLIGHT` 实现零透贴毛边风动树冠。
- **已知微调项（后续 `v7.1.0` 可选）**：`Classroom_WallCharts`（`pz=784.85`）目前 `yaw=0°` 面向室内北侧看时呈水平镜像，改为 `yaw=180.0` 即可正显；若希望室内水磨石地面暖调更沉稳，可将室内 `AREA` 区域光能量由 `2400W` 下调至 `900–1200W`。

---

## Turn 2 supervisor handoff

### 1. Session objective

Run the next implementation session on the Unreal-capable environment and extend the current vertical slice toward a 1:1 GTA V-style presentation. The main scope is the full HUD, vitals, wanted stars, weapon wheels, iFruit phone, radio, input bindings, platform adaptation, Web HUD upgrades, and real campus details sourced from the newly pulled asset and reference directories.

### 2. Completed in this turn

- Corrected R2 pixel/glTF to Unreal Z-up centimeter mapping and aerial pose/FOV conversion.
- Added `UR2TruthDataSubsystem` for layout, registration, 21 shots, 5,143 poses, and 698 trees.
- Added `UCampusGtaVStateSubsystem` backed by the UE-independent `CampusCoreMath.h` state core.
- Fixed `ToCoreQuickAction` to return `LanguangCampus::Core::PhoneQuickAction` and removed the unnecessary namespace import.
- Added deterministic C++20 and Python verification under `unreal-campus/Tests/`.

### 3. Verification status

Passing commands are `node tools/run-python.js -I unreal-campus/Tests/verify_r2.py`, the `g++ -std=c++20 -Wall -Wextra -pedantic` build and execution of `CampusCoreMathTests`, and `git diff --check`. The R2 result is 21 shots, 5,143 poses, and 698 trees. Native UBT was unavailable in the current environment. The existing `npm run check` still requires the repository's absent `dist/` output.

### 4. Next-session implementation plan

1. Inspect the newly pulled assets and references before choosing Unreal or Web import paths.
2. Build the 1:1 GTA-style HUD layout with three vitals bars, five wanted stars, grey-star cooldown feedback, character switch slots, weapon wheel, phone, radio, GPS waypoint, interaction prompts, and input rebinding.
3. Connect every visual state to `UCampusGtaVStateSubsystem` and keep input/state transitions shared and deterministic.
4. Add desktop/mobile adaptation for Unreal and the corresponding Web HUD upgrade without changing R2 truth data.
5. Integrate real campus signs, doors, trees, vehicles, character details, and reference imagery only after checking source, license, and asset hashes.

### 5. Guardrails and handoff inputs

Keep `lab/R2/` immutable, preserve the existing Web and Godot pipelines, avoid credentials and tokens, and introduce no GPL, AGPL, or LGPL code. Do not claim Unreal packaging until UBT, Cook, and target-platform checks run on the Unreal-capable environment. Record the exact newly pulled asset paths, licenses, hashes, import decisions, test commands, and remaining blockers in the next handoff.
