# 26Anim (`com.khushcodes.26anim`)

An iPadOS 26/27-inspired SpringBoard application launch and dismissal animation tweak built natively for **iPadOS 15.8.6** on **iPad Air 2 (`J81`, `arm64`)** running **Dopamine (Rootless)** and **ElleKit**.

## Features

- **Native SpringBoard Integration:** Hooks directly into `SBFluidSwitcherViewController` and `SBFluidSwitcherItemContainer` transitions without external floating windows, fake Home Screens, or background animation daemons.
- **iPadOS 26/27-Inspired 3D Perspective Tilt:** Installs GPU-composited `CATransform3D` perspective (`m34`) and spatial origin-aware pitch/yaw/Z-depth spring-like curves on `SBAppSwitcherPageView`.
- **Opening & Closing Symmetry:**
  - Opening lifts and banks the launching app card smoothly from its icon/Dock quadrant (`dx, dy`) and settles cleanly to `0°` (`CATransform3DIdentity`) at full screen.
  - Closing folds the dismissing app card back toward its destination icon/Dock quadrant before leveling flat into the icon crossfade.
- **Interruption & Lifecycle Safety:** Samples live `presentationLayer` tilt angles on mid-flight interruptions, skips interactive finger-tracking (`activeGesture != nil`), respects Reduce Motion, dampens multi-app Split View/Slide Over transitions, and cleans up on `prepareForReuse` / generation-guarded completion.
- **Live Settings Preferences (`Anim26Prefs`):** Adds a **26Anim** pane to iOS Settings (via PreferenceLoader) with live-updating sliders for Animation Speed (`0.25x`–`2.5x`, synchronizing both SpringBoard's zoom speed and 3D tilt duration), Tilt Intensity, Opening/Closing Tilt Degrees, Base Lift Pitch, Perspective Depth (`m34`), Z-Depth Travel, Scale Pop, Split View Tilt Scale, Reset to Defaults, and Respring.
- **System-Wide Third-Party Compatibility:** Works with all apps automatically via SpringBoard (`com.apple.springboard` filter only).

## Build & Verification Status

| Stage | Status | Notes |
| --- | --- | --- |
| Implemented | Done | Modular Objective-C / Logos under `src/` + `anim26prefs/` |
| Compiled | Done | `arm64` Mach-O (`minos 15.0`, rootless `/var/jb`, ad-hoc signed via `ldid`) |
| Static-Tested | Done | `otool`, `nm -u`, `.deb` payload inspection, and 130 macOS QuartzCore/Foundation unit assertions (`tests/Anim26Tests.m`) |
| Simulator-Tested | Not Run | No iPadOS 15.8.6 SpringBoard simulator injection environment on host |
| Physically Device-Tested | **v0.1.1 Verified / v0.2.0 Ready** | Core open/close animation verified on iPad Air 2 (`J81`, iPadOS 15.8.6); v0.2.0 adds Settings bundle & live reload ready for on-device test |

## Repository Layout

- `Makefile`, `control`, `Anim26.plist` — Rootless Theos build & packaging configuration
- `src/Tweak.x` — Logos hooks, `SBFluidSwitcherAnimationSettings` speed scaling, Darwin prefs reload, & SpringBoard process filter
- `src/Anim26Config.h/.m` — Configurable animation parameters, dictionary loader, and sanitization
- `src/Anim26TransitionAnalyzer.h/.m` — Transition classification, Reduce Motion/gesture guards, and spatial origin math
- `src/Anim26LayerState.h/.m` — Safe ivar/subview resolution, `sublayerTransform.m34` management, presentation sampling, and generation-guarded cleanup
- `src/Anim26OpeningAnimator.h/.m` — Opening launch animation curves and target math
- `src/Anim26ClosingAnimator.h/.m` — Closing dismissal animation curves and target math
- `anim26prefs/` — Rootless Settings `PreferenceBundle` (`Anim26Prefs.bundle`) and PreferenceLoader entry (`Anim26Prefs.plist`)
- `tests/Anim26Tests.m` — Host unit tests for configuration, preference loading, spatial origin, curve continuity, symmetry, and `CALayer` state
- `packages/com.khushcodes.26anim_0.2.0_iphoneos-arm64.deb` — Release rootless Debian package
- `INVESTIGATION_REPORT.md` — Phase 1 SpringBoard architecture & SDK investigation
- `TECHNICAL_ARCHITECTURE.md` — Detailed runtime architecture and math reference
- `INSTALLATION.md` — Build and installation instructions for Dopamine / Sileo / Zebra
- `KNOWN_ISSUES.md` — Known limitations and hardware verification checklist

## Quick Build

```zsh
export THEOS=~/theos
make clean && make package FINALPACKAGE=1
```

Unit tests on macOS:

```zsh
mkdir -p tests/build
clang -fobjc-arc -Isrc -Wall -Wextra -framework Foundation -framework CoreGraphics -framework QuartzCore \
  tests/Anim26Tests.m src/Anim26Config.m src/Anim26TransitionAnalyzer.m src/Anim26LayerState.m \
  src/Anim26OpeningAnimator.m src/Anim26ClosingAnimator.m -o tests/build/anim26_tests
./tests/build/anim26_tests
```
