# 26Anim (`com.khushcodes.26anim`)

A Home Up-inspired native SpringBoard animation tweaker for **iPadOS 15.8.6** on **iPad Air 2 (`J81`, `arm64`, Dopamine Rootless, ElleKit)** featuring an interactive **in-Settings mini-iPad preview** (tap icons to open, press bezel Home button to close, no drag-to-dismiss), live continuous sliders for every animation parameter, and a unified app-to-icon morph.

## Key Capabilities

- **Interactive Home Up Preview Above Settings Controls ([Anim26PreviewView.m](file:///Users/khushcodes/Documents/26Anim/anim26prefs/Anim26PreviewView.m)):**
  - Mini landscape iPad bezel with 5 tappable directional icons (**Top-Left**, **Top-Right**, **Left Edge**, **Right Edge**, **Bottom Dock**), a physical **Home button** on the right bezel to close (no drag-to-dismiss), quick presets (**Classic**, **iPadOS 26**, **Bouncy**, **Snappy**), and optional Auto Loop.
  - Runs the same `Anim26OpeningAnimator`, `Anim26ClosingAnimator`, `CAMeshTransform`, and `Anim26LayerState` cross-dissolve code live in Settings.
- **Live Continuous SpringBoard Tuning (`Anim26Prefs.bundle` + [Tweak.x](file:///Users/khushcodes/Documents/26Anim/src/Tweak.x)):**
  - Every `PSSliderCell` (`isContinuous = YES`) and `PSSwitchCell` applies immediately without respringing via `CFPreferences` + Darwin notifications.
  - Controls **Animation Speed**, **Spring Damping / Bounciness**, **App Icon Morph Timing**, **Unified App-to-Icon Morph**, **Window Squeeze & Funnel Deformation** (`pinchFraction <= 0.54`, `4x4` `CAMeshTransform`, `subdivisionSteps = 1`), **Home Screen Zoom Scale**, **Wallpaper Zoom Scale**, **Home Screen Blur**, **3D Tilt & Perspective (`m34`, Z-Depth)**, **Scale Pop**, and **Split View Scale**.

## Build & Verification Status

| Stage | Status | Notes |
| --- | --- | --- |
| Implemented | Done | Modular Objective-C / Logos under `src/` + `anim26prefs/` |
| Compiled | Done | `arm64` Mach-O (`minos 15.0`, rootless `/var/jb`, ad-hoc signed via `ldid`) |
| Static-Tested | Done | `plutil`, `otool`, `.deb` payload inspection, and **887/887** macOS QuartzCore/Foundation unit assertions (`tests/Anim26Tests.m`) |
| Simulator-Tested | Not Run | No iPadOS 15.8.6 SpringBoard simulator injection environment on host |
| Physically Device-Tested | **v0.6.0 Pending Hardware** | v0.3.0 recording audited in [RECORDING_AUDIT.md](file:///Users/khushcodes/Documents/26Anim/RECORDING_AUDIT.md); v0.6.0 Home Up preview, live controls, and unified morph await physical iPad verification ([TEST_MATRIX.md](file:///Users/khushcodes/Documents/26Anim/TEST_MATRIX.md)) |

## Documentation & Artifacts

- [com.khushcodes.26anim_0.6.0_iphoneos-arm64.deb](file:///Users/khushcodes/Documents/26Anim/packages/com.khushcodes.26anim_0.6.0_iphoneos-arm64.deb) — Final rootless Debian package
- [RECORDING_AUDIT.md](file:///Users/khushcodes/Documents/26Anim/RECORDING_AUDIT.md) — Frame-by-frame recording audit, root causes, and v0.4.0 performance fixes
- [GAP_ANALYSIS.md](file:///Users/khushcodes/Documents/26Anim/GAP_ANALYSIS.md) — Audit of v0.2.0 deficiencies and revision design
- [TEST_MATRIX.md](file:///Users/khushcodes/Documents/26Anim/TEST_MATRIX.md) — 18-scenario iPad Landscape/Portrait/Dock/Folder/Multitasking test matrix
- [TECHNICAL_ARCHITECTURE.md](file:///Users/khushcodes/Documents/26Anim/TECHNICAL_ARCHITECTURE.md) — SpringBoard hooks, deformation geometry, and cleanup lifecycle
- [INSTALLATION.md](file:///Users/khushcodes/Documents/26Anim/INSTALLATION.md) — Rootless installation & safe-mode removal guide
- [KNOWN_ISSUES.md](file:///Users/khushcodes/Documents/26Anim/KNOWN_ISSUES.md) — Reference footage limitation & hardware notes
