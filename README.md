# 26Anim (`com.khushcodes.26anim`)

A native SpringBoard app launch and dismissal animation tweak for **iPadOS 15.8.6** on **iPad Air 2 (`J81`, `arm64`, Dopamine Rootless, ElleKit)** that reconstructs directional window contraction/expansion using QuartzCore `CAMeshTransform` (`4x4` grid deformation, `subdivisionSteps = 1`), non-uniform axial/transverse scaling, directional leading-edge translation, synchronized `SBFluidSwitcherIconOverlayView` timing, and complementary 3D perspective.

## Key Capabilities

- **Directional Window Deformation ([Anim26DeformationGeometry.m](file:///Users/khushcodes/Documents/26Anim/src/Anim26DeformationGeometry.m)):**
  - Computes continuous proximity-weighted `CAMeshTransform` warps across a precomputed `5x5` vertex / `16`-quad (`4x4`) grid (`kCADepthNormalizationNone`, explicit `subdivisionSteps = 1`), narrowing the leading edge toward the exact icon coordinates `(u_icon, v_icon)` while the trailing edge follows smoothly.
  - Uses bounded monotonic axial contraction (`pinchFraction <= 0.40`, zero U-bowl inversion) combined with non-uniform `transform.scale.x` / `transform.scale.y`, directional translation, and subtle complementary `CATransform3D` (`m34`) perspective.
  - Restricts mesh deformation to transitions with valid icon frames (`hasValidIconFrame == YES`) so App Library / Spotlight launches avoid warping `CABackdropLayer` over black.
- **Arbitrary Position & Diagonal Interpolation ([Anim26PositionClassifier.m](file:///Users/khushcodes/Documents/26Anim/src/Anim26PositionClassifier.m)):**
  - Supports Bottom (Dock/bottom row), Top, Left, Right, and all 4 Diagonal Corners (Top-Left, Top-Right, Bottom-Left, Bottom-Right) continuously in both Landscape and Portrait orientations.
  - Falls back cleanly to radial center contraction when an originating icon frame is unavailable (e.g., Spotlight or App Library).
- **Geometric Opening & Closing Symmetry ([Anim26OpeningAnimator.m](file:///Users/khushcodes/Documents/26Anim/src/Anim26OpeningAnimator.m), [Anim26ClosingAnimator.m](file:///Users/khushcodes/Documents/26Anim/src/Anim26ClosingAnimator.m)):**
  - Opening and closing evaluate the same continuous geometry model in reverse directions with `presentationLayer` interruption blending.
- **Live Settings Controls (`Anim26Prefs.bundle`):**
  - **Settings -> 26Anim** provides live sliders for **Animation Speed** (`0.25x`–`2.5x`), **Window Squeeze & Funnel Deformation**, **App Icon Reveal Timing** (`0.0` = immediately after start, `0.5` = midway, `1.0` = only after window animation finishes, `0.85` default), **Complementary Tilt Intensity**, **Opening/Closing Tilt Degrees**, **Perspective Depth (`m34`)**, **Z-Depth**, **Scale Pop**, **Split View Scale**, **Reset to Defaults**, and **Respring**.

## Build & Verification Status

| Stage | Status | Notes |
| --- | --- | --- |
| Implemented | Done | Modular Objective-C / Logos under `src/` + `anim26prefs/` |
| Compiled | Done | `arm64` Mach-O (`minos 15.0`, rootless `/var/jb`, ad-hoc signed via `ldid`) |
| Static-Tested | Done | `otool`, `.deb` payload inspection, and **811/811** macOS QuartzCore/Foundation unit assertions (`tests/Anim26Tests.m`) |
| Simulator-Tested | Not Run | No iPadOS 15.8.6 SpringBoard simulator injection environment on host |
| Physically Device-Tested | **v0.4.1 Pending Hardware** | v0.3.0 recording audited in [RECORDING_AUDIT.md](file:///Users/khushcodes/Documents/26Anim/RECORDING_AUDIT.md); v0.4.1 fixes & icon timing slider await physical iPad verification ([TEST_MATRIX.md](file:///Users/khushcodes/Documents/26Anim/TEST_MATRIX.md)) |

## Documentation & Artifacts

- [com.khushcodes.26anim_0.4.1_iphoneos-arm64.deb](file:///Users/khushcodes/Documents/26Anim/packages/com.khushcodes.26anim_0.4.1_iphoneos-arm64.deb) — Final rootless Debian package
- [RECORDING_AUDIT.md](file:///Users/khushcodes/Documents/26Anim/RECORDING_AUDIT.md) — Frame-by-frame recording audit, root causes, and v0.4.0 performance fixes
- [GAP_ANALYSIS.md](file:///Users/khushcodes/Documents/26Anim/GAP_ANALYSIS.md) — Audit of v0.2.0 deficiencies and revision design
- [TEST_MATRIX.md](file:///Users/khushcodes/Documents/26Anim/TEST_MATRIX.md) — 18-scenario iPad Landscape/Portrait/Dock/Folder/Multitasking test matrix
- [TECHNICAL_ARCHITECTURE.md](file:///Users/khushcodes/Documents/26Anim/TECHNICAL_ARCHITECTURE.md) — SpringBoard hooks, deformation geometry, and cleanup lifecycle
- [INSTALLATION.md](file:///Users/khushcodes/Documents/26Anim/INSTALLATION.md) — Rootless installation & safe-mode removal guide
- [KNOWN_ISSUES.md](file:///Users/khushcodes/Documents/26Anim/KNOWN_ISSUES.md) — Reference footage limitation & hardware notes
