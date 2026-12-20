# Recording Audit & Root-Cause Report (`RPReplay_Final1797673019.MP4`)

**Target Device:** iPad Air 2 Wi-Fi (`J81`, `arm64`), iPadOS 15.8.6, Dopamine (Rootless), ElleKit  
**Audited Recording:** `.resources/RPReplay_Final1797673019.MP4` (`65.72s`, `1440x1920` rotated `90°` Landscape, ReplayKit VFR `1901` frames, median `16.67ms` = 60 Hz active, `28.93 fps` average including idle intervals)  
**Settings Captured in Recording (`55s–64s`):** `Animation Speed = 0.25x`, `Window Squeeze & Funnel Deformation = 2.00`, `Complementary Tilt Intensity = 1.20`  

---

## 1. Frame-by-Frame Visual & Timing Findings

### 1.1 Opening & Closing Settings in Folder (`3.2s – 15.0s`, `segA_01`–`segA_08`)
- **Opening (`segA_01`, `~3.8s–5.2s`):**
  - The giant square `Settings` gear icon (`SBFluidSwitcherIconOverlayView`) expands up to ~45% of screen width and remains visible as a large translucent square overlay directly over the emerging Settings UI (`segA_01` rows 3–4).
  - Our opening deformation peaked at `t = 0.22` (`~0.46s` at `0.25x`) while the window was still small and obscured by the icon overlay, leaving minimal visible directional unfolding once the app content appeared.
- **Closing (`segA_05` rows 4–6 -> `segA_07` rows 1–2, `~12.8s–14.5s`):**
  - **Black Void (`segA_05` rows 4–6 -> `segA_06` row 1):** As soon as closing begins, the full-screen window edges pull sharply inward (`pinchFraction = 0.62` at `deformationStrength = 2.0`), exposing a **solid black background** around the window for ~1.2 seconds before the grey Folder backdrop suddenly fades in at `segA_06` row 2.
  - **Banana/Bowl Distortion (`segA_06` rows 4–6):** The bottom and side edges bow deeply into a curved cup/bowl (`sin(pi * prox)` axial wave + `62%` transverse pinch) while the Floating Dock renders over the lower edge.
  - **Mid-Air Flattening (`segA_07` row 1):** Because `closeDuration` (`0.48 / 0.25 = 1.92s`) ended far earlier than SpringBoard's `SBFFluidBehaviorSettings` spring settling time (`~2.15 * response`), the deformed card flattened back into a wide 2D rectangle mid-air (`segA_07` row 1 cols 2–6) before reaching the Folder icon.
  - **Detached Icon Pop (`segA_07` row 2):** A large square `Settings` icon pops over the Folder before settling into the Folder grid.

### 1.2 Cold Launch from App Library (`19.0s – 24.5s`, `segB_01`–`segB_04`)
- **Backdrop Warping (`segB_01` row 3 – `segB_03` row 6):** When tapping `App Store` in App Library (`hasValidIconFrame == NO`), `SBAppSwitcherPageView` had not yet received an opaque app launch frame while its backdrop/blur subtree sampled App Library behind it. Attaching `CAMeshTransform` to `pageView.layer` warped the **App Library backdrop itself** into a blurry trapezoid surrounded by **solid black** for ~1.9 seconds until App Store's white launch screen faded in (`segB_04` row 4).

### 1.3 Closing Apple TV to App Library (`46.5s – 53.5s`, `segC_03`–`segC_06`)
- **Curved Edge Distortion & Mid-Air Un-Bend (`segC_03` row 6 -> `segC_04` row 5):** The window pinches into a curved banana shape toward the right, then un-curves back into a flat tilted rectangle mid-air before reaching App Library.
- **Detached Square Icon Overlay (`segC_04` row 6 -> `segC_05` rows 1–6):** A giant `1:1` square `tv` icon (`SBFluidSwitcherIconOverlayView`) fades to 100% opacity in the center of the screen while the `4:3` warped Apple TV window still protrudes out the left and right sides (`segC_05` row 1), then lingers as an oversized square icon across App Library (`segC_05` rows 2–6).

---

## 2. Frame Pacing & ReplayKit VFR Analysis (`pts.txt`)

| Segment | Frames | Median `dt` | Max `dt` | Frames `> 34ms` | Interpretation |
| --- | --- | --- | --- | --- | --- |
| `segA` (`3.5–14.5s`, Settings open/close) | 515 | `16.7ms` (60 Hz) | `283.3ms` | 17 (`166.7, 250.0, 200.0, 283.3, 183.3ms`) | **Device-side startup hitches & transition drops** during mesh creation + closing |
| `segB` (`19.5–24.5s`, App Library -> App Store) | 212 | `16.7ms` | `566.7ms` | 21 (`566.7ms`, repeated `50.0ms` = 20fps) | **Cold-launch main-thread/GPU stall + sustained 20fps** during backdrop `CAMeshTransform` |
| `segC` (`47.0–53.5s`, TV close) | 248 | `16.7ms` | `133.3ms` | 16 (`83.3ms`, sustained `50.0ms`, `133.3ms`) | **Sustained 20fps GPU bottleneck** on A8X during `CAMeshTransform` contraction |
| Settings scroll (`55.0–63.5s`) | 308 | `16.7ms` | `683.3ms` | 24 (`400, 683ms` only when static) | Active scroll runs at smooth `16.7ms` (60 Hz); large `dt` values occur only when finger stops (ReplayKit idle VFR suppression) |

*Note on ReplayKit VFR:* ReplayKit omits duplicate frames when the screen is static (causing large `dt` during idle pauses in Settings), so idle gaps are recording-induced, whereas repeated `50.0ms` (`20fps`) intervals during continuous motion in `segB`/`segC` and `167–283ms` stalls at active transition starts represent **actual device-side GPU/CPU frame drops**.

---

## 3. Confirmed Root Causes

1. **Speed Multiplier Desync & Premature `SBFluidSwitcherIconOverlayView` Crossfade:**
   - `Tweak.x` slowed `zoomUpSettings` / `iconZoomDownSettings` without scaling `cornerRadiusSettings` / `clippingSettings` / `iconFadeInSettings` / `switcherZoomDownIconFadeOutSettings`. At `0.25x` speed, `SBFluidSwitcherIconOverlayView` crossfaded to the `1:1` square icon ~4x too early while the `4:3` app card was still huge, causing the giant detached icon and side-overhang defect.
2. **Slowed `homeScreenOpacitySettings` & Unconditional `CAMeshTransform` Causing Black Voids:**
   - Slowing `homeScreenOpacitySettings` / `wallpaperScaleSettings` delayed Home Screen / Folder reveal behind the contracting app, exposing pure black whenever `CAMeshTransform` pulled edges inward.
   - Applying `CAMeshTransform` when `hasValidIconFrame == NO` (App Library cold launch) warped `SBAppSwitcherPageView`'s backdrop/blur layer over black instead of waiting for opaque app content.
3. **Excessive Curved Bowl Geometry & Short Timeline Causing Mid-Air Flattening:**
   - `0.105 * sin(pi * prox)` + `62%` pinch bowed edges into a U-bowl, and `duration = 0.48 / speed` finished halfway through SpringBoard's spring (`~2.15 * response`), flattening the card back into a wide rectangle mid-flight.
4. **QuartzCore `CAMeshTransform` Default `subdivisionSteps = -1` GPU Bottleneck:**
   - `CAMeshTransform` defaults to `subdivisionSteps = -1` (confirmed via macOS QuartzCore runtime inspection), recursively tessellating all 36 quads into thousands of triangles per frame across an offscreen `1536x2048` buffer on iPad Air 2's A8X GPU, alongside 17 `CAMeshTransform` + 7×33 `NSNumber` allocations per transition.

---

## 4. Fixes Implemented in `v0.4.0`

1. **Icon Overlay Synchronization & Backdrop Isolation ([src/Tweak.x](file:///Users/khushcodes/Documents/26Anim/src/Tweak.x), [src/Anim26SpringBoardInterfaces.h](file:///Users/khushcodes/Documents/26Anim/src/Anim26SpringBoardInterfaces.h)):**
   - Scaled `cornerRadiusSettings`, `clippingSettings`, `iconFadeInSettings`, `switcherZoomDownIconFadeOutSettings`, and `emptySwitcherDismissalSettings` alongside `zoomUpSettings` / `iconZoomDownSettings`.
   - Adjusted `_iconCrossfadeTimingFunction` on `SBFluidSwitcherIconOverlayView` (`(0.84, 0.0, 0.98, 1.0)`) so the icon crossfade waits until the contracting window actually approaches icon proportions.
   - Excluded `homeScreenOpacitySettings`, `homeScreenScaleSettings`, and `wallpaperScaleSettings` from slowdown so the Home Screen / Folder backdrop renders immediately behind the contracting window without black voids.
2. **Valid-Icon & Page-Readiness Mesh Gating ([src/Anim26LayerState.m](file:///Users/khushcodes/Documents/26Anim/src/Anim26LayerState.m), [src/Tweak.x](file:///Users/khushcodes/Documents/26Anim/src/Tweak.x)):**
   - Added `Anim26PageViewIsReadyForAnimation()` and restricted `CAMeshTransform` attachment strictly to transitions with `hasValidIconFrame == YES`, preventing `CABackdropLayer` warping over black during App Library / Spotlight cold launches.
3. **Coordinated Window Contraction Timing & Reduced Pinch ([src/Anim26DeformationGeometry.m](file:///Users/khushcodes/Documents/26Anim/src/Anim26DeformationGeometry.m), [src/Anim26OpeningAnimator.m](file:///Users/khushcodes/Documents/26Anim/src/Anim26OpeningAnimator.m), [src/Anim26ClosingAnimator.m](file:///Users/khushcodes/Documents/26Anim/src/Anim26ClosingAnimator.m)):**
   - Replaced the `0.105 * sin(π * prox)` bowl wave with a bounded monotonic axial pull, capped `pinchFraction <= 0.40` (`0.28` base), aligned durations (`openDuration = 0.88 / speed`, `closeDuration = 0.92 / speed`), and sustained closing deformation through `t = 0.78` before easing cleanly to `0` at `t = 1.0`.
4. **Mesh Tessellation & Per-Transition Allocation Optimization ([src/Anim26DeformationGeometry.m](file:///Users/khushcodes/Documents/26Anim/src/Anim26DeformationGeometry.m), [src/Anim26LayerState.m](file:///Users/khushcodes/Documents/26Anim/src/Anim26LayerState.m)):**
   - Switched from a `6x6` (`49` vertices, `36` faces, default `subdivisionSteps = -1`) mesh to a `4x4` (`25` vertices, `16` static precomputed `const` faces via `dispatch_once`) mesh with explicit `CAMutableMeshTransform.subdivisionSteps = 1`.
   - Reduced keyframe counts (`33 -> 17` scalar samples, `17 -> 9` mesh samples) and cached `Ivar` / `Class` lookups with `dispatch_once`.
5. **Interrupted & Rapid-Switch Cleanup ([src/Anim26LayerState.m](file:///Users/khushcodes/Documents/26Anim/src/Anim26LayerState.m), [src/Tweak.x](file:///Users/khushcodes/Documents/26Anim/src/Tweak.x)):**
   - Added `Anim26ClearStaleSwitcherAnimationsExcept()`, invoked when applying a new transition or in `-[SBFluidSwitcherViewController _cancelInProcessAnimations]`, ensuring rapid switches leave zero orphaned meshes or `sublayerTransform` state.

---

## 5. Host Performance Comparison & Verification Boundary

| Aspect | Prior (`v0.3.0` Recording) | Updated (`v0.4.0`) | Evidence Basis |
| --- | --- | --- | --- |
| `CAMeshTransform` topology | `6x6` (`49` vertices, `36` rebuilt faces/sample) | `4x4` (`25` vertices, `16` `dispatch_once` static faces) | Verified in source & macOS QuartzCore tests |
| `subdivisionSteps` | Default (`-1`, recursive) | Explicit `1` | Verified via `[mesh valueForKey:@"subdivisionSteps"] == 1` |
| Keyframe samples / transition | `33` scalar, `17` mesh | `17` scalar, `9` mesh | Verified in source (`Anim26LayerState.m`) |
| Host setup + cleanup throughput | Not benchmarked | **100 cycles in `6.55 ms` (`0.065 ms/transition`)** | Measured in `./tests/build/anim26_tests` |
| On-device `segB`/`segC` 20fps / stalls | Observed (`50ms` frames, `567ms` launch stall) | **Pending physical iPad Air 2 test** | Must be re-recorded on physical device to verify live GPU frame pacing |
