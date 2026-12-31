# 更新日志 · Changelog

[简体中文](#简体中文) · [English](#english)

## 简体中文

### [1.1](https://github.com/darknessomi/dji-mic-bar/releases/tag/v1.1) · 2026-12-31

新增**自动切换系统输入**。开关位于顶部设备卡片的电量信息下方，默认关闭。开启后，「当前输入」显示 macOS 选中的麦克风。

- **关机或入盒**。所有发射器都离线或正在充电时，应用会等待 2 秒。如果系统默认输入仍是 DJI，就切换到备用麦克风。只要还有一支发射器可用，就不会切换。
- **选择备用麦克风**。优先使用 Mac 内置麦克风。合盖或内置麦克风不可用时，查找其他已连接的实体麦克风。如果没有可用设备，保留当前输入并在面板提示。
- **开机或出盒**。第一支发射器恢复可用时，无论之前选了哪个输入，应用都会将 DJI 设为系统默认麦克风。随后手动更换输入仍然有效，直到所有发射器再次离线并重新连接。应用不保存输入历史。

### [1.0](https://github.com/darknessomi/dji-mic-bar/releases/tag/v1.0) · 2026-12-31

本分支的首个发行版，基于 Alex Zamai 的 [DJI Mic Bar](https://github.com/zamai/dji-mic-bar/tree/65b1eded59de1c79faf3ddced205ca0a4c0f612a)。

- **型号识别**。面板优先显示发射器型号。混用 Mic Mini 和 Mic Mini 2 时，电量卡片用不同图标区分两代设备，悬停可查看型号和电量档位。更换发射器后清除旧的音色设置显示。
- **指示灯与设置**。合入 Vinam Arora 的[上游 PR #1](https://github.com/zamai/dji-mic-bar/pull/1)，可通过面板或 `--set micLed=on|off` 统一控制发射器指示灯。修复快速反向切换设置时最后一次操作可能丢失的问题。
- **后台性能**。关闭面板后暂停电平更新，继续跟踪电量和连接状态。减少接收器离线时的后台唤醒和菜单栏重绘。
- **语言与文档**。界面随系统自动选择简体中文或英文。补充双语使用说明、混连截图、手机版接收器连接说明和大疆官方资料链接。
- **安装与构建**。为运行 macOS 26 或更高版本的 Apple 芯片 Mac 提供银白色拖拽安装界面的 DMG。构建脚本自动下载并校验 libusb 源码，无需 Homebrew。GitHub Actions 自动测试和打包，Renovate 每周检查 libusb 更新。

## English

### [1.1](https://github.com/darknessomi/dji-mic-bar/releases/tag/v1.1) · 2026-12-31

**Auto-Switch System Input** is available below the battery indicators. It's off by default. Turn it on to see the macOS default microphone under **Current input**.

- **Power off or dock the mics.** If all transmitters are disconnected or charging for two seconds and DJI is still the default input, the app switches to a backup mic. One available transmitter is enough to keep DJI selected.
- **Choose a backup automatically.** The app prefers the Mac's built-in mic. If the lid is closed or the built-in mic is unavailable, it looks for another connected hardware mic. If none is available, the panel lets you know and the input stays unchanged.
- **Power on or undock a mic.** When the first transmitter becomes available again, the app selects DJI regardless of the previous input. You can still change the input manually while a transmitter is online. The app saves no input history.

### [1.0](https://github.com/darknessomi/dji-mic-bar/releases/tag/v1.0) · 2026-12-31

The first release of this fork builds on Alex Zamai's [DJI Mic Bar](https://github.com/zamai/dji-mic-bar/tree/65b1eded59de1c79faf3ddced205ca0a4c0f612a).

- **Model identification.** The panel shows transmitter models first. Distinct icons identify the Mic Mini and Mini 2 in mixed pairs. Hover over a battery tile to see its model and battery step. Swapping transmitters clears stale voice tone settings from the panel.
- **LEDs and controls.** Integrated Vinam Arora's [upstream PR #1](https://github.com/zamai/dji-mic-bar/pull/1) to control all transmitter LEDs from the panel or with `--set micLed=on|off`. Fixed a bug that could drop the last change when quickly reversing a setting.
- **Background performance.** Level meters pause while the panel is closed. Battery and connection updates continue, with fewer background wakeups and menu bar redraws when the receiver is offline.
- **Language and documentation.** The app follows the Mac's language preferences for English and Simplified Chinese. Added bilingual guides, mixed-pair screenshots, Mobile Receiver instructions and links to DJI manuals.
- **Installation and builds.** A silver drag-and-drop DMG is available for Apple silicon Macs running macOS 26 or later. The build script fetches and verifies libusb source without Homebrew. GitHub Actions tests and packages the app, and Renovate checks for libusb updates weekly.
