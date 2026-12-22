# Eye Saver

Switch the native Eye Saver mode on your **Samsung S27B80P / ViewFinity S80PB** from the app, Control Center, or Shortcuts. Eye Saver leaves macOS gamma, HDR, Night Shift, and color profiles unchanged.

## Requirements

- An Apple Silicon Mac running **macOS 27 or later**.
- Exactly one **S27B80P** connected to the Mac. Other displays can stay connected.

## Firmware support

Eye Saver works with both stock and custom firmware. It detects the available controls automatically. **Flashing the monitor is optional.**

| Firmware | App window | Tested connection |
| --- | --- | --- |
| Samsung (stock) | **Next mode** opens the monitor’s menu, advances one mode, and closes the menu. The app cannot read the current mode. | DisplayPort to DisplayPort |
| Custom (experimental) | See the current mode and select **Off**, **Low**, or **High** directly without opening the monitor’s menu. | USB-C (DisplayPort), HDR off |

Control over HDMI or with HDR enabled remains unverified. See the [custom firmware and USB installation guide](firmware/README.md) for the download, compatibility checks, and risks.

<p align="center">
  <img src="media/stock-firmware.gif" width="480" alt="The Samsung menu opens and closes for each change from Off to Low, Low to High, and High back to Off.">
  <br>
  <em>Three presses of Next mode on stock firmware</em>
</p>

## Install

Keep one copy of Eye Saver at `~/Applications/EyeSaver.app`. Wait for any mode change to finish before updating or removing the app.

### Homebrew

For a new installation, use **Homebrew 7 or later**. Review the [Eye Saver cask](Casks/eye-saver.rb) before [granting trust](https://docs.brew.sh/Tap-Trust).

```sh
brew tap anonimizerme/eye-saver https://github.com/anonimizerme/eye-saver.git
brew trust --cask anonimizerme/eye-saver/eye-saver
brew install --cask anonimizerme/eye-saver/eye-saver
```

If you installed Eye Saver manually, the [migration script](scripts/migrate-to-brew.sh) backs up your copy and installs the cask.

- **Update** with `brew update` followed by `brew upgrade --cask anonimizerme/eye-saver/eye-saver`.
- **Remove** with `brew uninstall --cask anonimizerme/eye-saver/eye-saver`.

### Manual installation

1. Download the `.pkg` or `.zip` and its matching `.sha256` file from [GitHub Releases](https://github.com/anonimizerme/eye-saver/releases). Check the release notes for signing details.
2. In the folder containing the two files, run `shasum -a 256 -c EyeSaver-*.sha256`. Continue only if the result is `OK`.
3. Open the `.pkg` in Installer. If you chose the ZIP, extract it, move `EyeSaver.app` to `~/Applications`, and open it once.

## Control Center and Shortcuts

1. Open **Control Center → Edit Controls**.
2. Select **EyeSaver** in the sidebar and drag **Eye Saver Modes** into Control Center.
3. Click **Done**. On either firmware, each press of the control advances **Off → Low → High → Off** without opening an app window.

<p align="center">
  <img src="media/control-center.gif" width="720" alt="Adding Eye Saver Modes to Control Center and cycling through Off, Low, and High on stock and custom firmware.">
</p>

- **Stock firmware** — The control shows a plain eye. Close the monitor’s menu before switching and wait for it to close again before the next press.
- **Custom firmware** — The icon shows the last confirmed mode. A crossed-out eye means Off, a yellow sunrise means Low, and an orange moon means High. After using the joystick, click refresh in the app to update the icon. Each press reads the monitor again before switching.

Older builds have a single **Eye Saver** control that cycles modes directly. If it stops working after an update, remove it and add **Eye Saver Modes**.

In **Shortcuts**, **Next Eye Saver mode** works with either firmware. **Set Eye Saver mode** requires custom firmware.

## Build from source

The build requires **Xcode 27.2 or 27.3** and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
git clone https://github.com/anonimizerme/eye-saver.git
cd eye-saver
brew install xcodegen
./scripts/check.sh
./scripts/build.sh
```

The checks run without a monitor. The default build produces and verifies an ad hoc signed test app at `.build-app/Build/Products/Release/EyeSaver.app`.

For a local Control Center installation, build with your Apple signing identity and Team ID.

```sh
DEVELOPMENT_TEAM=YOUR_TEAM_ID SIGNING_IDENTITY='Apple Development' ./scripts/build.sh
./scripts/install.sh
open "$HOME/Applications/EyeSaver.app"
```

The [build workflow](.github/workflows/build.yml) produces test artifacts. The [release workflow](.github/workflows/release.yml) publishes signed builds and triggers the [Homebrew cask update](.github/workflows/update-cask.yml).

### Command line

Build just the helper with `./scripts/build.sh --helper-only`. Run `.build-app/ddc-key` with one of these arguments.

| Argument | Action |
| --- | --- |
| `--self-test` | Run checks without accessing the monitor. |
| `--check` | Check the connection without sending DDC commands. |
| `--status` | Read the current mode. `legacy` means only `next` is available. |
| `off`, `low`, `high` | Set a specific mode. |
| `next` | Advance one mode. |

## How it works

The [helper](ddc-key.swift) checks the monitor model and external DDC service before sending commands. It reads VCP `0A`, skips writes if the requested mode is already active, and verifies changes after 500 ms.

Only an explicit “unsupported” reply lets `next` use the [virtual joystick](App/Shared/DDCSequence.swift). It sends **Center → Right → Center → Left → Center** via VCP `E7` to advance the mode and close the menu. A failed write stops the sequence without retrying.

DDC communication uses [AppleSiliconDDC](https://github.com/waydabber/AppleSiliconDDC/tree/67ff964ab8123d9d35fadf7d8e1a7c677d31da14) by [@waydabber](https://github.com/waydabber). Its [MIT license](Vendor/AppleSiliconDDC/LICENSE) is included in the app.
