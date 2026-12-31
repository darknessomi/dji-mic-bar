简体中文 · [English](README.en.md) · [更新日志](CHANGELOG.md)

<img src="docs/icon.png" width="128" alt="">

# DJI Mic Bar

在 Mac 菜单栏查看 **DJI Mic Mini 和 DJI Mic Mini 2** 发射器的电量、充电状态和实时输入电平，点击图标即可调节麦克风和接收器。应用随 macOS 的语言偏好自动选择简体中文或英文。

![菜单栏图标的五种状态](docs/screenshots/zh-Hans/menubar-states.png)

<p>
  <img src="docs/screenshots/zh-Hans/panel-linked-light.png" width="300" alt="浅色模式下连接一个发射器">
  <img src="docs/screenshots/zh-Hans/panel-two-mics-dark.png" width="300" alt="深色模式下连接两个发射器">
</p>

## 下载安装

适用于搭载 **Apple 芯片、运行 macOS 26 或更高版本** 的 Mac。可通过 USB-C 接入 DJI Mic Mini 接收器、DJI Mic Mini 2 接收器或 DJI Mic 系列手机版接收器。应用已内置 libusb，无需安装 Homebrew 或其他依赖。

1. 前往 [GitHub Releases](https://github.com/darknessomi/dji-mic-bar/releases/latest)，在 **Assets** 下下载 `.dmg` 安装包。
2. 如有旧版正在运行，请先退出。打开 DMG，将 **DJI Mic Bar** 拖到「应用程序」。
3. 确认下载来源可信后，在「终端」中为安装好的应用签名，无需开发者证书。

   ```sh
   codesign --force --sign - "/Applications/DJI Mic Bar.app"
   ```

4. 从「应用程序」打开 **DJI Mic Bar**。启动时只显示菜单栏图标，点击图标即可打开面板。勾选「登录时打开」可随系统登录自动启动。

应用未经 Apple 公证。若首次启动时系统提示无法验证开发者，可参照 [Apple 的说明](https://support.apple.com/zh-cn/102445)，在「系统设置」→「隐私与安全性」中选择「仍要打开」。

## 使用面板

- **电量与充电**。面板分别显示每个发射器的 7 档电量。连接多个发射器时，菜单栏显示其中最低的电量。
- **型号与连接**。一代发射器图标为实心，二代多一圈内框。把指针移到电量卡片上可查看型号和电量档位。面板也显示接收器和充电盒是否接入 USB。两代混连效果可查看[浅色截图](docs/screenshots/zh-Hans/panel-mixed-mics-light.png)和[深色截图](docs/screenshots/zh-Hans/panel-mixed-mics-dark.png)。
- **发射器**。可查看各路输入电平，开关低切、自动限幅（防爆音），为 Mini 2 选择常规、饱满或明亮音色。「发射器指示灯」同时控制所有已连接发射器。要切换降噪，请短按 Mini 发射器电源按键一次，或短按 Mini 2 发射器电源按键两次。
- **接收器**。可切换单声道与立体声、调节接收器增益、开关安全音轨。
- **自动切换系统输入**。开关在顶部设备卡片的电量信息下方，默认关闭。开启后，「当前输入」会显示 macOS 默认麦克风的名称。所有发射器都离线或正在充电时，应用会等待 2 秒。如果 macOS 默认输入仍是 DJI，应用会切到备用麦克风。

所有发射器都不可用后，只要有一支开机或出盒并重新连接，应用就会将 DJI 设为默认麦克风，无论之前选了哪个输入。发射器在线期间，你仍可手动换用其他麦克风。

备用麦克风优先使用 Mac 内置麦克风，合盖或没有内置麦克风时才查找其他已连接的实体麦克风。没有可用麦克风时，面板会提示，系统输入保持不变。

应用通过 USB 控制接口读取设备状态和修改设置，接收器通常会在一秒内回报结果。自动切换只更改 macOS 默认输入，不采集音频。录音或会议软件若指定了固定设备，请在软件中选择跟随系统默认输入。

## 大疆官方资料

- [DJI Mic Mini 用户手册（PDF）](https://dl.djicdn.com/downloads/DJI_Mic_Mini/20251230/DJI_Mic_Mini_User_Manual_CHS.pdf)
- [DJI Mic Mini 2 用户手册（PDF）](https://dl.djicdn.com/downloads/MIC_MINI_2/20260421/UM/DJI_MIC_MINI2_um_zh-cn.pdf)
- [DJI Mic Mini 2 产品介绍与常见问题](https://store.dji.com/cn/product/dji-mic-mini-2?set_region=CN&vid=218901)

## 从源码构建

使用 Xcode 27 的命令行工具构建。首次构建需要联网，脚本会下载 [`Dependencies/libusb.conf`](Dependencies/libusb.conf) 指定的官方源码包，校验 SHA-256 后静态链接到应用。构建也无需 Homebrew。

仅制作 DMG 时需要 Python 3.11 或更高版本及 pip。脚本会校验并临时安装[打包工具](Dependencies/dmgbuild.txt)，打包结束后自动清理。

```sh
./build.sh             # 生成已做本地签名的 build/DJIMicBar.app
./build.sh --dmg       # 在 build/ 中生成并校验 DMG
./build.sh --install   # 替换「应用程序」中的 DJI Mic Bar 并启动
```

安装包文件名取自 [`Info.plist`](Info.plist) 中的版本号 `CFBundleShortVersionString` 和构建号 `CFBundleVersion`。当前版本 1.1、构建号 2 对应 `build/DJIMicBar-1.1-build2.dmg`。

推送到 `main` 时，[Build DMG](.github/workflows/dmg.yml) 会自动运行。也可在 GitHub Actions 手动点击 **Run workflow**。工作流测试接收器协议和系统输入切换逻辑，打包后挂载镜像，验证架构、依赖、双语资源和本地签名，再将 DMG 上传至 Artifacts，供维护者发布到 Releases。

[Renovate](.github/workflows/renovate.yml) 每周一检查 libusb 官方版本。有更新时，会在同一个 PR 中更新版本和源码包的 SHA-256，交由维护者审核，不自动合并。依赖更新 PR 的构建只做验证，不上传安装包。

如需更换图标，修改 [`tools/make-icon.swift`](tools/make-icon.swift)，执行 `swift tools/make-icon.swift Resources/AppIcon.icns docs/icon.png`。

## 调试命令

执行需要访问接收器的命令前，请先退出菜单栏应用。

```sh
BIN=build/DJIMicBar.app/Contents/MacOS/DJIMicBar
$BIN --dump                          # 读取 5 秒，输出 JSON
$BIN --log                           # 持续打印状态变化，按 Ctrl-C 结束
$BIN --set micLed=off                # 关闭所有发射器指示灯，用 micLed=on 恢复
$BIN --set lowCut=off                # 关闭低切，等待接收器确认
$BIN --set voiceTone=rich --slot 2   # 将第二个发射器的音色设置为饱满
$BIN --snapshot /tmp/snap            # 将实时面板保存为 PNG
$BIN -AppleLanguages '(zh-Hans)' --screenshots docs/screenshots/zh-Hans  # 用模拟数据生成中文截图
$BIN --glyphs /tmp/glyphs.png        # 生成所有图标样式
```

`--set` 支持用 `on` 和 `off` 控制 `lowCut`、`clippingControl`、`micLed`、`stereo`、`safetyTrack`。音色 `voiceTone` 可选 `regular`、`rich`、`bright`，增益 `gain` 可选 `-12`、`-6`、`0`、`6`、`12`。

## 使用限制

- 接收器的控制接口一次只能由一个程序占用。使用 DJI 网页工具或 `dji-mic-mo.py` 前请退出本应用，反之亦然。
- 发射器放回充电盒后可能显示「充电中」或「未连接」。充电盒通过 USB 连接时不提供电量数据，只显示连接状态。
- 接收器上报的电量值从 1（满电）到 7（耗尽）。悬停提示按剩余电量显示，满电为 7/7。

## 致谢

本项目基于 Alex Zamai 的 [zamai/dji-mic-bar](https://github.com/zamai/dji-mic-bar) 开发，沿用原项目的 [MIT 许可](LICENSE)。

协议解析移植自 [usokawa/dji-mic-mo](https://github.com/usokawa/dji-mic-mo)（[BSD 2-Clause](THIRD_PARTY_LICENSE-dji-mic-mo.md)）。应用包含 [libusb](https://github.com/libusb/libusb)（LGPL 2.1 或更高版本）。在访达中选择「显示包内容」，进入 `Contents/Resources/Licenses` 可查看许可和源码。

DJI Mic Bar 是非官方项目，与大疆无隶属关系，未获大疆背书。DJI 和 DJI Mic 是深圳市大疆创新科技有限公司的商标。
