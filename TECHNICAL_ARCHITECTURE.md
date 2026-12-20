# Technical Architecture (`26Anim v0.4.1`)

## 1. SpringBoard Transition Integration

On iPadOS 15.8.6, all application launches and dismissals (Home Screen, Dock, Folders, Spotlight, App Library, App Switcher, Split View, and Slide Over) run through SpringBoard's Fluid Switcher (`SBFluidSwitcherViewController`).

```
User launches/closes app
  │
  ▼
SBMainWorkspace -> SBAppToAppWorkspaceTransaction -> SBFluidSwitcherAnimationController
  │
  ▼
SBFluidSwitcherViewController
  ├── performTransitionWithContext:animated:alongsideAnimationHandler:completion:
  │     ├── Arms transition state (Anim26BeginArming)
  │     ├── Calls %orig (updates layoutContext + runs Preparing mode=1 + Animating mode!=1)
  │     └── Fallback apply if layout mode hooks did not fire
  ├── _layoutVisibleItemsWithBehaviorMode:completion: / _updateVisibleItemsLayoutAndStyleWithBehaviorMode:completion:
  │     └── Classifies direction & triggers Anim26OpeningAnimator / Anim26ClosingAnimator
  └── SBFluidSwitcherAnimationSettings & SBFluidSwitcherIconOverlayView
        ├── Scales zoom, cornerRadius, and launch SBFFluidBehaviorSettings by speedMultiplier
        ├── Excludes homeScreenOpacitySettings, homeScreenScaleSettings, and wallpaperScaleSettings from slowdown
        └── Syncs inner _iconOverlayView.layer opacity envelope to live iconRevealTiming slider (0.0..1.0)
```

## 2. Continuous Position Classification (`Anim26PositionClassifier`)

`Anim26ClassifyIconPosition(iconFrame, containerBounds)` converts the icon rect inside the active oriented switcher bounds (`switcherViewBounds` / `containerViewBounds` / `view.bounds`) into:
- Normalized point `I = (u_icon, v_icon) ∈ [0, 1]^2`
- Signed center displacement `(dx, dy) ∈ [-1, 1]^2` and unit vector `dHat = (hx, hy)`
- Continuous directional ramp `directionalWeight = clamp(||D|| / 0.22, 0, 1)`
- Individual edge distances and edge-leading weights (`left`, `right`, `top`, `bottom`)

When `iconFrame` is empty or unavailable (Spotlight, App Library, offscreen page), `hasValidIconFrame = NO` and the system falls back smoothly to symmetric center deformation without fabricating coordinates.

## 3. Directional Deformation Model (`Anim26DeformationGeometry`)

Instead of rotating a rigid rectangle around its center, `Anim26DeformationGeometry` drives three coordinated GPU-composited mechanisms on `SBAppSwitcherPageView.layer`:

1. **`CAMeshTransform` (`4x4` quad faces / `25` vertices, `kCADepthNormalizationNone`, `subdivisionSteps = 1`):**
   - Uses `dispatch_once`-cached static `const` face topology and explicit `subdivisionSteps = 1` so A8X GPU tessellation stays constant-cost instead of QuartzCore's `-1` recursive default.
   - Attached only when `hasValidIconFrame == YES` and `Anim26PageViewIsReadyForAnimation(pageView)` returns `YES` (avoiding `CABackdropLayer` warp over black on App Library / Spotlight launches).
   - **Monotonic Transverse Pinch & Axial Pull:** `pinchFraction <= 0.54` pulls vertices strongly toward `(u_icon, v_icon)` along `nHat = (-hy, hx)` alongside monotonic axial contraction, staying inside `[0, 1]^2` without U-bowl distortion.
2. **Non-Uniform Scaling & Directional Translation:**
   - Independent `transform.scale.x` and `transform.scale.y` squeeze the transverse axis relative to the travel axis in Landscape and Portrait, while diagonal corners contract along both axes smoothly.
   - Directional `transform.translation.x` and `transform.translation.y` pull the leading edge toward the icon.
3. **Complementary 3D Perspective:**
   - Parent `sublayerTransform.m34` + subtle `transform.rotation.x` / `transform.rotation.y` / `transform.translation.z` enhance depth without overpowering the deformation.

## 4. Opening / Closing Symmetry & Interruption Safety

- **Closing (`0.58s / speed`):** Smoothstep accelerates to peak deformation `1.0` over `t ∈ [0, 0.30]`, holds strong directional taper (`1.0 -> 0.78`) through `t = 0.76`, then eases smoothly to `0.0` at `t = 1.0`.
- **Opening (`0.56s / speed`):** Starts tapered at `0.68 -> 1.0` by `t = 0.18` as the app emerges, then unfolds cleanly to `0.0` at `t = 0.94` (`17` scalar samples / `9` mesh samples).
- **Icon Reveal Control:** `Anim26BuildIconRevealOpacityValues` drives `_iconOverlayView.layer` opacity (`kAnim26IconOpacityAnimationKey`) via `iconRevealTiming` (`0.0` = immediately after start, `0.5` = midway, `1.0` = after window animation finishes, `0.85` default), leaving `_iconCrossfadeView` app content unobstructed.
- **Cleanup:** `Anim26CleanupDelegate` uses a per-layer monotonic generation counter to clear `meshTransform = nil` and restore `parent.sublayerTransform`; `Anim26ClearStaleSwitcherAnimationsExcept` and `-[SBFluidSwitcherItemContainer prepareForReuse]` call `Anim26ClearAllAnimationsForItemContainer` to strip both page and icon animations.
