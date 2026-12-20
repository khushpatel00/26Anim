# Technical Architecture (`26Anim v0.6.0`)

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
        ├── Scales zoom, cornerRadius, and launch SBFFluidBehaviorSettings response & dampingRatio live
        ├── Overrides homeScreenScaleInApplication, wallpaperScaleInApplication, and homeScreenBlurInApplication live
        ├── Excludes homeScreenOpacitySettings, homeScreenScaleSettings, and wallpaperScaleSettings from slowdown
        └── Syncs overlayView transforms & cross-dissolves inner _iconOverlayView.layer opacity with pageView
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
- **Unified App ↔ Icon Morph (`Anim26SyncIconOverlayForContainer`):** When an `SBFluidSwitcherIconOverlayView` exists, applies identical spatial transforms + mesh (using `pageView.bounds.size` reference geometry, guarded by `![pageView isDescendantOfView:overlayView]`) to `overlayView.layer`, while cross-dissolving `pageView.layer` opacity (`1.0 -> 0.0` on close with forwards hold, `0.0 -> 1.0` on open) in lockstep with `_iconOverlayView.layer` opacity (`iconRevealTiming`, `0.72` default).
- **Cleanup:** `Anim26CleanupDelegate` clears transform/mesh animations and restores `parent.sublayerTransform` at motion stop (preserving forwards `pageOpacity = 0.0` until handoff), while `transitionDidEndWithTransitionContext:`, `_cancelInProcessAnimations`, and `-[SBFluidSwitcherItemContainer prepareForReuse]` invoke `Anim26ClearAllAnimationsForItemContainer` to strip all page and icon animations.
