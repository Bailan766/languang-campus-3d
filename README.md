<div align="center">

# 蓝光中学 · 全校 3D 复刻

**把富平县蓝光中学搬进浏览器、Windows 和安卓手机——能走、能飞、能开车。**

![蓝光中学实拍与 3D 模型同机位对照](docs/social-preview.jpg)

[![在线总览](https://img.shields.io/badge/%E5%9C%A8%E7%BA%BF%E6%80%BB%E8%A7%88-GitHub%20Pages-2ea44f)](https://bailan766.github.io/languang-campus-3d/)
[![第一/第三人称漫游](https://img.shields.io/badge/1P%2F3P%20%E6%BC%AB%E6%B8%B8-%2Fwalk%2F-blue)](https://bailan766.github.io/languang-campus-3d/walk/)
[![最新版本](https://img.shields.io/github/v/release/Bailan766/languang-campus-3d?label=%E6%9C%80%E6%96%B0%E7%89%88%E6%9C%AC)](https://github.com/Bailan766/languang-campus-3d/releases/tag/v8.2.0)
[![Three.js](https://img.shields.io/badge/Three.js-0.173-black)](https://threejs.org/)
[![Godot](https://img.shields.io/badge/Godot-4.3-478cbf)](https://godotengine.org/)
[![Blender](https://img.shields.io/badge/Blender-4.2-orange)](https://www.blender.org/)

[🌐 在线总览](https://bailan766.github.io/languang-campus-3d/) ·
[🚶 第一/第三人称漫游](https://bailan766.github.io/languang-campus-3d/walk/) ·
[⬇️ 下载 v8.2.0 双端版](https://github.com/Bailan766/languang-campus-3d/releases/tag/v8.2.0) ·
[🎬 三段航拍对照原片](https://github.com/Bailan766/languang-campus-3d/releases/tag/v2.0.0)

</div>

---

## 这是什么

一个学生用航拍视频 + 实拍照片，把自己的学校**逐栋复刻**出来的开源 3D 项目。

不是凭印象摆楼：三段航拍被反解出相机轨迹，**21 个跟踪镜头逐帧对齐**（`checks/flight-test.json` 记录 145 项自动检查），实拍与模型可以在同一机位下混合、擦除、左右对照。地面细节来自 **82 张校园实拍照片**——校门、主楼字牌、连廊、文化牌、广场，一处处对着照片抠。

从最初的网页总览，一路长成了能进教室、能开车、能做任务的双端开放世界。

## 快速体验

| 方式 | 入口 | 说明 |
| :--- | :--- | :--- |
| 🌐 在线总览 | <https://bailan766.github.io/languang-campus-3d/> | 全校三维总览，浏览器直接打开 |
| 🚶 在线漫游 | <https://bailan766.github.io/languang-campus-3d/walk/> | 第一/第三人称走进校园 |
| 📱 安卓版 | [LanguangCampus-GTA-v8.2.0.apk](https://github.com/Bailan766/languang-campus-3d/releases/download/v8.2.0/LanguangCampus-GTA-v8.2.0.apk)（99.3 MB） | `arm64-v8a`，独立包名可与旧版并存 |
| 🖥️ Windows 版 | [LanguangCampus-GTA-Win64-v8.2.0.zip](https://github.com/Bailan766/languang-campus-3d/releases/download/v8.2.0/LanguangCampus-GTA-Win64-v8.2.0.zip)（104.9 MB） | 解压即玩（支持 D3D12 / Vulkan / OpenGL） |
| 🎬 对照原片 | [Release v2.0.0](https://github.com/Bailan766/languang-campus-3d/releases/tag/v2.0.0) | 三段「实拍 vs 模型」同机位对照视频 + GLB/Blend 模型 |

## v8.2.0 · 拾光双端正式版（当前最新 Release）

在 v8.0/v8.1 基础上全面开放**东西两翼 4 层共 108 间独立可进教室**（`F8` 教室索引、走廊尽头选层、每间独立门与课表板书/书包组合），补全校门花坛、林荫花树、校外住宅天际线及盛夏/金秋双季漫游，详见 [docs/V8_RELEASE.md](docs/V8_RELEASE.md)。

> **v8.3 画质升级分支（`feat/v8.3-makoto-visual` 开发中）**：面向 Godot 4.3 的新海诚/电影级高饱和光影、逆光透射树冠、菲涅尔天空反射玻璃幕墙、360° 远山天际线与 PC 甜点高画质/安卓流畅双端分级。

## v5.0.0 · 圣安地列斯级双端旗舰版（历史版本）

Blender 4.2.3 LTS（Cycles）+ Godot 4.3 Forward+/Mobile 云端编译，Win64 + Android 双端交付：

- **6 款可驾驶载具**：蓝光 SuperGT 跑车、圣安地列斯肌肉车、红蓝警灯巡逻车、黄色校车、薄荷小电驴、公路赛车；氮气 + 飘移烧胎
- **8 大开放世界任务**：校园大奖赛、60 秒三分球挑战、12 地标巡礼、800 分飘移大师、校园快车快递员、三星巡逻逃脱等
- **20 枚黄金校徽收集** + 通缉警星追缉，集齐解锁永久无限氮气；师生食府小卖部可补给
- **4 款主角随时切换**：蓝光冬装校服少女、JK 水手服少女、蓝光冬装运动男生、经典漫游者；另有 AI 校园同伴跟随
- **4 大校园 FM 电台**、大地图 GPS 导航点、空投刷车
- **材质升级**：Poly Haven CC0 高清 PBR 砖墙/沥青/石板/绿地 + 2K 天空 HDRI，斑马线、停车位、减速带、看台、光荣榜、售货机等校园细节
- **双端优化**：安卓原生 Mobile Vulkan / ETC2_ASTC + 自适应动态分辨率（70%–95%）+ 多指摇杆触控 HUD；PC 端动态 FSR 稳帧

## 操作说明

### 网页漫游版（/walk/）

| 按键 | 作用 |
| :--- | :--- |
| `W` `A` `S` `D` | 行走 |
| `C` | 切换第一 / 第三人称 |
| `V` | 切换飞行 |

### 双端版（节选，以游戏内提示为准）

| 按键 | 作用 |
| :--- | :--- |
| `F6` / `F7` / `F8` | 四站校园导览 / 切换简洁与完整地图界面 / 打开 108 间教室索引 |
| `K` | 切换盛夏绿冠 / 金秋银杏 |
| `V` | 切换第一 / 第三人称 |
| `U` / 手机「换装」 | 切换 5 款主角 |
| `N` | AI 校园同伴跟随 |
| `Shift` | 载具氮气 |
| `Space` | 载具飘移烧胎 |
| `F5` | 切换校园电台 |
| `F1` / `I` / 手机「菜单」 | 空投刷车、大地图 GPS、作弊码 |
| `J` | 任务列表 |
| `E` | 上下车 / 交互 / 小卖部补给 |
| `T` | 切换时段光照（含晚自习夜景） |
| `R` | 细雨 |
| `G` | 画质档位 |
| `P` | 拍照模式（18–135mm 焦距） |
| `F` | 航拍回放（5,143 帧） |
| `O` | 实拍原片左右分屏卷帘对比（`,` / `.` 滑动） |
| `F3` | 性能监控卡片 |
| `M` | 静音 |

## 版本演进

| 版本 | 引擎与管线 | 核心能力 |
| :--- | :--- | :--- |
| `v2.0.0` | Three.js WebGL | 全校 R2 三维总览；三段航拍对照原片、GLB/Blend 模型 |
| `v2.1.0` | Three.js + Vite | 1P/3P 校服角色漫游、82 张实拍细节、离线单 HTML |
| `v3.0.0` | Blender 4.2 + Godot 4.3 | 阴天柔光 PBR、21 镜头 5,143 帧航拍、Win64 版 |
| `v4.0.0` | 模块化 Godot + Shader | 张拉膜校门/校名墙、可进门厅与 101 教室、晚自习夜景、投篮/雷达/拍照 |
| `v4.1.0` | 全修 + 稳帧 + 监控 | 修 4 项 Bug、细节精雕、动态 FSR 稳 60+ FPS、实时 GPU/CPU 监控 |
| `v5.0.0` | 双端 GTA 旗舰版 | 6 载具、8 任务、4 主角、20 校徽、Win64 + Android |
| `v6.0.0` | 写实罪恶都市双端旗舰版 | 写实天空、Veloce 驾控、8 载具、喷漆消星、产业收租、拖拽改键 |
| `v7.0.0` | Cycles 全局光照烘焙 | Blender Cycles GI 烘焙、室内光照贴图 |
| `v8.0.0` | Cycles 光追全写实双端版 | 写实材质、门厅与 101 教室室内烘焙、双端交付 |
| `v8.1.0` | 拾光精修双端版 | 暖砖/玻璃重构、四站漫游、简洁界面与骨骼校服 NPC |
| **`v8.2.0`** | **拾光 · 全翼教室正式版** | **当前最新正式版：108 间可进教室、夏秋双季、花坛树冠与外围楼群** |
| `v8.3 (dev)` | 新海诚高饱和视觉升级分支 | 高动态钴蓝/晚霞天空、树叶逆光透射、玻璃天空反射、360° 远山、PC/安卓画质分级 |

## 复刻是怎么对齐的

1. **航拍反解**：三段航拍视频逐帧跟踪，解出 21 个镜头的相机位姿与焦距（`lab/R2/` 标定数据：`layout.json`、`registration.json`、`cameras.json`、`航拍相机.json`）。
2. **统一坐标系**：所有建筑、树木、碰撞体、相机轨道锁定在同一套 R2 标定坐标系（像素 → 米制换算见交接文档），网页、Blender、Godot 三端零误差重合。
3. **实拍抠细节**：82 张地面实拍照片校正招牌、文化牌、连廊、广场等近景细节。
4. **自动检查**：`checks/` 下留有飞行对齐、渲染、浏览器、glTF 校验等检查记录，其中飞行对齐检查 145 项，含解码时间戳与独立相机矩阵/FOV 校验。
5. **同机位对照**：总览页与 v2.0.0 原片支持实拍/模型混合、擦除、左右分屏——对不对得上，自己拖着看。

## 本地运行 / 构建

网页版（Three.js，依赖见 `package.json`）：

```bash
npm install
npm run assets:fetch  # 下载并校验 GitHub Release 构建资源到被忽略的 payload/
npm run build          # 构建站点
npm run check          # 跑离线结构校验
npm run preview        # 在 http://127.0.0.1:4173 预览 dist/
```

`npm run assets:fetch` 默认使用公开的 `v2.0.0` 和 `v2.1.0` Release，不需要把模型、视频或漫游资源提交进 Git。下载中断时会保留 `.part` 文件，下一次运行会尝试续传。需要重新下载时运行
`npm run assets:fetch -- --force`，只检查已有文件时运行 `npm run assets:verify`。

构建会按文件优先读取 `payload/`，缺少的基础资源会回退到仓库旁的 `release/`，漫游资源会回退到 `release_v2_1/`。因此可以保留一份只含新增漫游包的 `payload/`，继续复用已有的旧版发布资源。

`蓝光照片/` 和 `蓝光视频/` 是纳入版本控制的原始素材目录，供建模和校对使用。它们不会自动复制到 `dist/`，如果需要发布到站点需另行配置。

原生双端版走 GitHub Actions 纯云端流水线（`.github/workflows/build-native-cs2.yml`）：云端 Blender 建模/烘焙 → Godot 4.3 导出 Win64 与 Android → 自动发布 Release。二次开发前请先读 [HANDOVER_DEV_GUIDE.md](HANDOVER_DEV_GUIDE.md)——坐标系、管线、避坑清单都在里面，**坐标系严禁改坏**。

## 目录结构

```text
.
├── HANDOVER_DEV_GUIDE.md  # 开发者完整交接文档（坐标系/管线/优化/避坑）
├── lab/R2/                # 核心真值标定数据（布局/配准/相机）
├── checks/                # 自动检查记录（飞行对齐/渲染/glTF 等）
├── src/                   # 网页总览源码
├── site/                  # 站点静态资源
├── walk-src/              # 第一/第三人称漫游源码
├── blender_build/         # Blender 4.2 建模/贴图/音频/烘焙脚本
├── godot-campus/          # Godot 4.3 工程（scripts/shaders/scenes）
├── tools/                 # 构建与校验工具（build.py / verify.py）
└── .github/workflows/     # Pages 部署 + 双端云端构建流水线
```

## 致谢与素材来源

- 校园航拍素材：三段原始航拍视频，来源见原片水印；本项目仅作非商业复刻与对照展示，版权归原作者所有。
- 校园实拍照片：作者本人拍摄（82 张）。
- 材质与天空：[Poly Haven](https://polyhaven.com/) CC0 资产。
- 引擎与工具：[Three.js](https://threejs.org/)、[Godot](https://godotengine.org/)、[Blender](https://www.blender.org/)。

## 说明

- 本项目为个人非商业作品，与富平县蓝光中学官方无关；建筑布局以航拍与实拍为准，仍可能有出入，欢迎在 Issues 里指出哪栋不对。
- 模型与代码供学习交流使用；航拍原片等第三方素材请勿二次商用。

---

<div align="center">

**分得清哪边是实拍吗？** 👉 [在线总览](https://bailan766.github.io/languang-campus-3d/) · [走进校园](https://bailan766.github.io/languang-campus-3d/walk/) · [下载双端版](https://github.com/Bailan766/languang-campus-3d/releases/tag/v8.2.0)

</div>
