[简体中文](README.md) · English · [Changelog](CHANGELOG.md#english)

<img src="docs/icon.png" width="128" alt="">

# DJI Mic Bar

Check battery levels, monitor live input and change settings for **DJI Mic Mini** and
**DJI Mic Mini 2** transmitters from the macOS menu bar. The app follows your Mac’s
language preferences and supports English and Simplified Chinese.

![Menu bar states](docs/screenshots/menubar-states.png)

<p>
  <img src="docs/screenshots/panel-linked-light.png" width="300" alt="One linked transmitter in light mode">
  <img src="docs/screenshots/panel-two-mics-dark.png" width="300" alt="Two linked transmitters in dark mode">
</p>

## Install

You need **macOS 26 or later on an Apple silicon Mac**. Connect a DJI Mic Mini receiver,
DJI Mic Mini 2 receiver or DJI Mic Series Mobile Receiver over USB-C. The app includes libusb.
Neither installation nor building from source requires Homebrew.

1. Open [GitHub Releases](https://github.com/darknessomi/dji-mic-bar/releases/latest)
   and download the **.dmg** file under **Assets**.
2. Quit any running copy of DJI Mic Bar. Open the DMG and drag **DJI Mic Bar** to **Applications**.
3. If you trust the download, sign the installed copy locally in Terminal.

   ```sh
   codesign --force --sign - "/Applications/DJI Mic Bar.app"
   ```

4. Open **DJI Mic Bar** from Applications and click the mic icon in the menu bar.
   No window opens at launch. Enable **Open at Login** in the panel to start it automatically.

Apple hasn’t notarized this build. If macOS blocks the first launch because it can’t verify
the developer, follow [Apple’s instructions](https://support.apple.com/guide/mac-help/open-a-mac-app-from-an-unknown-developer-mh40616/mac)
to choose **System Settings → Privacy & Security → Open Anyway**.

## Using the panel

- **Battery and charging.** Each transmitter has a seven-step battery indicator. The menu bar
  shows the lowest charge among linked transmitters.
- **Model and connection.** The Mini icon has a solid face and the Mini 2 adds an inner rim.
  Hover over a tile for the model and battery step. See a mixed pair in
  [light](docs/screenshots/panel-mixed-mics-light.png) or
  [dark mode](docs/screenshots/panel-mixed-mics-dark.png).
  The panel also shows whether the receiver and charging case are connected over USB.
- **Transmitters.** Watch each input level, toggle low cut and clipping control, or choose a
  voice tone preset on the Mini 2. **Mic LEDs** controls the lights on all linked transmitters.
  To toggle noise cancellation, press the transmitter’s power button once on the Mini or
  twice on the Mini 2.
- **Receiver.** Switch between mono and stereo, adjust output gain or toggle the safety track.
- **Auto-Switch System Input.** The switch sits just below the battery indicators and is off
  by default. Turn it on to see the macOS default mic under **Current input**.
  When all transmitters have been disconnected or charging
  for two seconds, the app switches to a backup mic if DJI is still the macOS default input.

When the first transmitter comes online after all were unavailable, the app selects DJI
regardless of the previous input. You can then select another microphone. The app respects
that choice as long as at least one transmitter stays available.

For backup, the app prefers the Mac's built-in mic. If the lid is closed or the Mac has no built-in
mic, it looks for another connected hardware microphone. If none is available, the panel
says so and the default stays unchanged.

DJI Mic Bar reads status and sends settings over the USB control interface. The receiver
usually confirms changes within a second. Auto-switching changes only the macOS default
input and captures no audio. To follow these changes in a recording or meeting app, set
that app's input to the system default.

## DJI resources

- [DJI Mic Mini User Manual (PDF)](https://dl.djicdn.com/downloads/DJI_Mic_Mini/20251230/DJI_Mic_Mini_User_Manual_EN.pdf)
- [DJI Mic Mini 2 User Manual (PDF)](https://dl.djicdn.com/downloads/MIC_MINI_2/20260421/UM/MINI2_um_en2.pdf)
- [DJI Mic Mini 2 features and FAQs](https://store.dji.com/uk/product/dji-mic-mini-2?set_region=GB&vid=218901)

## Build from source

Use the Xcode 27 Command Line Tools. The build script downloads the libusb source pinned in
[`Dependencies/libusb.conf`](Dependencies/libusb.conf), checks its SHA-256 digest and links it
statically. The first build needs an internet connection.

Only the `--dmg` option requires Python 3.11 or later with pip. The script verifies the
[packaging tools](Dependencies/dmgbuild.txt), installs them in a temporary directory and
removes them after packaging.

```sh
./build.sh             # Create an ad hoc signed build/DJIMicBar.app
./build.sh --dmg       # Create and verify the disk image in build/
./build.sh --install   # Replace /Applications/DJI Mic Bar.app and launch it
```

The DMG filename uses the version and build number from [`Info.plist`](Info.plist)
(`CFBundleShortVersionString` and `CFBundleVersion`). For version 1.1, build 2, the file is
`build/DJIMicBar-1.1-build2.dmg`.

[Build DMG](.github/workflows/dmg.yml) runs on each push to `main` or manually via
**Run workflow** in GitHub Actions. It tests the receiver protocol and input switching,
mounts the DMG and verifies the architecture, runtime dependencies, language resources and local signing. Maintainers
can publish the resulting DMG artifact on GitHub Releases.

[Renovate](.github/workflows/renovate.yml) checks libusb every Monday and proposes the version
and source archive SHA-256 together in a pull request for manual review. Dependency PR builds
only run checks. They do not publish an installer or merge automatically.

To change the app icon, edit [`tools/make-icon.swift`](tools/make-icon.swift) and run
`swift tools/make-icon.swift Resources/AppIcon.icns docs/icon.png`.

## Debug modes

Quit the menu bar app before running commands that access the receiver.

```sh
BIN=build/DJIMicBar.app/Contents/MacOS/DJIMicBar
$BIN --dump                          # Read for 5 seconds and print JSON
$BIN --log                           # Log changes until Ctrl-C
$BIN --set micLed=off                # Turn off all transmitter LEDs (micLed=on to restore)
$BIN --set lowCut=off                # Change a setting and wait for confirmation
$BIN --set voiceTone=rich --slot 2   # Set the second transmitter’s voice tone
$BIN --snapshot /tmp/snap            # Render the live panel as PNGs
$BIN -AppleLanguages '(en)' --screenshots docs/screenshots  # Render demo states
$BIN --glyphs /tmp/glyphs.png        # Render all icon variants
```

`--set` accepts `on` or `off` for `lowCut`, `clippingControl`, `micLed`, `stereo` and
`safetyTrack`. Use `regular`, `rich` or `bright` for `voiceTone` and `-12`, `-6`, `0`, `6`
or `12` for `gain`.

## Limitations

- Only one process can use the receiver’s control interface at a time. Quit DJI Mic Bar
  before opening DJI’s web tool or `dji-mic-mo.py`, and vice versa.
- A docked transmitter may appear as **Charging** or **Not linked**. The charging case reports
  its USB connection but doesn’t expose its battery level.
- The receiver reports seven battery steps, with 1 for full and 7 for empty. The tooltip
  shows the remaining charge, so a full battery reads 7 of 7.

## Credits

This project builds on Alex Zamai’s [zamai/dji-mic-bar](https://github.com/zamai/dji-mic-bar)
and retains the original [MIT license](LICENSE).

The protocol parser comes from [usokawa/dji-mic-mo](https://github.com/usokawa/dji-mic-mo)
([BSD 2-Clause](THIRD_PARTY_LICENSE-dji-mic-mo.md)). The app includes
[libusb](https://github.com/libusb/libusb) under LGPL 2.1 or later. In Finder, choose
**Show Package Contents** and open `Contents/Resources/Licenses` for licenses and source code.

DJI Mic Bar is an unofficial project. DJI does not sponsor or endorse it. “DJI” and
“DJI Mic” are trademarks of SZ DJI Technology Co., Ltd.
