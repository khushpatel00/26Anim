# Installation Guide (`26Anim`)

**Target Environment:** iPad Air 2 Wi-Fi (`J81`) running **iPadOS 15.8.6**, **Dopamine (Rootless)**, **ElleKit**, **Sileo** or **Zebra**.

## 1. Prerequisites

- Jailbroken with **Dopamine** (rootless bootstrap at `/var/jb`).
- **ElleKit** installed (provides Substrate hooking ABI at runtime).
- **PreferenceLoader** installed (so **Settings -> 26Anim** appears).
- **Sileo**, **Zebra**, **Filza**, or SSH (`dpkg`) to install `.deb` packages.

## 2. Installing the Prebuilt Rootless `.deb`

The release package is located at:

`packages/com.khushcodes.26anim_0.4.1_iphoneos-arm64.deb`

### Option A: Sileo or Zebra (Recommended)
1. Transfer `com.khushcodes.26anim_0.4.1_iphoneos-arm64.deb` to the iPad (AirDrop, Files, or local transfer).
2. Open the `.deb` in **Sileo** or **Zebra** (via Share Sheet -> Open in Sileo / Zebra).
3. Tap **Get / Install** and confirm.
4. Tap **Restart SpringBoard (Respring)** when prompted.

### Option B: SSH / On-Device Terminal
1. Copy the `.deb` to the device:
   ```zsh
   scp packages/com.khushcodes.26anim_0.4.1_iphoneos-arm64.deb mobile@<IPAD_IP>:/tmp/
   ```
2. Install using rootless `dpkg` and respring:
   ```zsh
   ssh mobile@<IPAD_IP>
   sudo dpkg -i /tmp/com.khushcodes.26anim_0.4.1_iphoneos-arm64.deb
   sbreload
   ```

## 3. Verifying Installed Files (Rootless)

After installation, the files reside under `/var/jb`:
- `/var/jb/Library/MobileSubstrate/DynamicLibraries/Anim26.dylib`
- `/var/jb/Library/MobileSubstrate/DynamicLibraries/Anim26.plist`
- `/var/jb/Library/PreferenceBundles/Anim26Prefs.bundle/`
- `/var/jb/Library/PreferenceLoader/Preferences/Anim26Prefs.plist`

## 4. Safe Mode & Uninstallation

If any SpringBoard issue occurs:
1. Hold **Volume Up** while respringing (or enter **Safe Mode** from Dopamine / ElleKit).
2. Open **Sileo** or **Zebra**, remove **`26Anim` (`com.khushcodes.26anim`)**, and respring—or via SSH:
   ```zsh
   sudo dpkg -r com.khushcodes.26anim
   sbreload
   ```

## 5. Building from Source (macOS)

```zsh
export THEOS=~/theos
make clean && make package FINALPACKAGE=1
```

Output `.deb` is generated via Theos (`dm.pl`) in `packages/`.
