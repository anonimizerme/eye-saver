# Eye Saver 1008.2 for Samsung S27B80P

Based on Samsung’s `M-B8000SGZA-1008.1`, this build adds direct DDC/CI control of the native Eye Saver modes through VCP `0A`. The [app](../README.md) can read the current mode and switch straight from **Low** to **Off** without passing through **High** or opening the monitor’s menu.

The firmware also responds to experimental EasyBox discovery requests (VCP `EB`). Compatibility with Samsung Display Manager remains untested.

> [!WARNING]
> This is an unofficial build. A failed update can leave the monitor without an image or a working menu. Recovery may require hardware repair. The USB updater rejected a downgrade to stock firmware in emulation. Do not rely on automatic rollback.

## Before you start

- Check the rear label for **27-inch S27B80P / ViewFinity S80PB**. The tested model code was `LS27B800PXIXCI`. Do not use this image on the 32-inch model or other ViewFinity monitors.
- Open **Menu → Support → Information** on the monitor. Proceed only from `M-B8000SGZA-1008.1`.
- **USB installation was tested only in an emulator.** The physical test monitor was flashed using MStar ISP over HDMI. All six mode transitions and readback worked over USB-C (DisplayPort) with HDR off.

## Install from a USB drive

The [S80PB user manual, page 34](https://manuals.plus/m/9e0fe47158c08e6c8d170f10cc660439f6a1fdd5150980ff5a49064a91bf5e19_optim.pdf#page=34) describes this procedure for [official Samsung updates](https://www.samsung.com/uk/support/model/LS27B800PXPXXU/).

1. Use a **FAT32** flash drive (USB 3.0 or earlier). Back up its contents before formatting.
2. [Download the firmware](M-B8000SGZA-1008.2%5B1E97%5D.bin?raw=true) and copy `M-B8000SGZA-1008.2[1E97].bin` to the root of the drive. Keep the exact filename, including the brackets. It must be the only `.bin` file there.
3. Verify the SHA-256 checksum **on the drive**. In Terminal on macOS, run the following command after replacing `USB` with the drive name.

   ```sh
   echo 'b6f7c817db490d5d709140e5f0a65cdc9b046049b6b86afb3db1f12cee07f88b  /Volumes/USB/M-B8000SGZA-1008.2[1E97].bin' | shasum -a 256 -c -
   ```

   Continue only if the result ends in `OK`.

4. Eject the drive from the Mac and plug it into the monitor’s USB port marked **SERVICE**. Use the joystick to open **Menu → Support → Software Update**.
5. Confirm only if the monitor offers **1008.2**. If it cannot find the file, check the port, format, and filename. **Leave the drive connected and keep power on until the update finishes and the monitor restarts automatically.**
6. After the automatic restart, turn off the monitor, remove the USB drive, unplug and reconnect the power cord, then turn the monitor back on.
7. Check **Menu → Support → Information** for `M-B8000SGZA-1008.2`. Open Eye Saver and click refresh. The app should show the current mode and all three mode buttons.
