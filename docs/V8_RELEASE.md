从校门花坛走到林荫大道，抬头看树叶透下来的光。沿着走廊去上课，或在四楼看看窗外的校园。

**[Windows 64 位下载](https://github.com/Bailan766/languang-campus-3d/releases/download/v8.2.0/LanguangCampus-GTA-Win64-v8.2.0.zip)　·　[Android 64 位下载](https://github.com/Bailan766/languang-campus-3d/releases/download/v8.2.0/LanguangCampus-GTA-v8.2.0.apk)**

[12 秒游戏内预览](https://github.com/Bailan766/languang-campus-3d/releases/download/v8.2.0/Campus-Walk.mp4)　·　[全套游戏截图与验收记录](https://github.com/Bailan766/languang-campus-3d/releases/download/v8.2.0/Campus-Views-v8.2.0.zip)

![广场](https://github.com/Bailan766/languang-campus-3d/releases/download/v8.2.0/plaza_wide.png)

### 去教室

| 操作 | Windows | 手机 |
| --- | --- | --- |
| 打开教室索引 | F8 | 快捷操作 → 教室索引 |
| 开关门、使用走廊尽头的选层入口 | 靠近后按 E | 靠近后点「互动」 |
| 依次去校门、大道、主楼和西翼 101 | F6 | 点左上角「下一站」 |
| 切换第一、第三人称 | V | 快捷操作 → 切换视角 |
| 切换夏秋 | K | 快捷操作 → 盛夏 / 金秋 |
| 切换日光、阴天、夕阳、夜晚 | T | 快捷操作 → 切换光影 |
| 显示地图和状态栏 | F7 | 快捷操作 → 简洁 / 完整界面 |

选楼层和门牌后会到达门外，开门后向前走。楼层切换通过选层菜单实现。东西两翼共八个楼段，每层 27 间，四层共 108 间。每间都有独立的门、桌椅、课本、讲台和板书，座椅上的书包按八种组合摆放。房间沿用 101 的室内模型和烘焙光照，板书分八门课。教室数量、门牌、室内布置和校外住宅是依据游戏尺度设计的，尚无真实学校的逐层图纸可核对。

### 光影与环境

- 校名墙周围和大道两侧增加细叶、草丛和白花。树干保留刷白的痕迹，树叶随风摆动并随季节变色。
- 主楼采用暖砖和蓝灰玻璃。校园外围按航拍中的层次补入住宅远景。晴天和傍晚分别使用天空全景图。
- 默认校服改为运动长裤，调整发型、布料褶皱、鞋底和脚下阴影。其余可选造型仍有风格化元素。

![秋季大道](https://github.com/Bailan766/languang-campus-3d/releases/download/v8.2.0/autumn_avenue.png)

### 安装与验证

Windows 请完整解压后运行 `LanguangCampusCS2.exe`，保留同目录的 PCK 文件。若默认图形模式无法启动，可尝试压缩包里的 OpenGL 兼容启动器。

Android 适配 arm64-v8a，采用调试签名。8.2 使用独立的应用标识和存档目录，可与 8.1 并存。只想游玩时下载对应平台的一个安装包即可。`SHA256SUMS.txt` 可用于核对文件完整性。

预览为游戏内脚本镜头，视频静音。截图来自 GitHub Actions 的 1080p OpenGL 兼容渲染。自动验收覆盖场景加载、独立门碰撞、逐间进出及代表性机位。桌面版额外叠加地砖纹理、窗边光照和桌椅接触阴影，Android 沿用烘焙地面。云端软件渲染耗时不代表手机或电脑显卡帧率。
