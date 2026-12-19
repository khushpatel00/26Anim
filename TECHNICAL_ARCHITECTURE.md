# Technical Architecture (`26Anim v0.3.0`)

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
  └── SBFluidSwitcherAnimationSettings
        └── Scales transition SBFFluidBehaviorSettings.response by speedMultiplier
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

1. **`CAMeshTransform` (`7x7` vertices / `36` quad faces, `kCADepthNormalizationNone`):**
   - Computes continuous directional proximity `prox(P) ∈ [0, 1]` from trailing edge (`0`) to leading edge (`1`) via exact bounding-box projection along `dHat` (blended smoothly with radial distance near center).
   - **Transverse Funnel Pinch:** `pinchFraction = k * (0.04 + 0.44 * prox^1.45 * wDir + ...)` pulls vertices toward the icon's line along `nHat = (-hy, hx)`, narrowing the leading edge up to ~48% while the trailing edge remains broad and follows behind.
   - **Axial Contraction Wave:** Shifts interior rows smoothly toward the leading edge (`0.105 * sin(π * prox) + 0.075 * (1 - prox)`), producing a curved funnel without triangle folding or exceeding `[0, 1]^2` bounds (zero clipping).
2. **Non-Uniform Scaling & Directional Translation:**
   - Independent `transform.scale.x` and `transform.scale.y` squeeze the transverse axis relative to the travel axis in Landscape and Portrait, while diagonal corners contract along both axes smoothly.
   - Directional `transform.translation.x` and `transform.translation.y` pull the leading edge toward the icon.
3. **Complementary 3D Perspective:**
   - Parent `sublayerTransform.m34` + subtle `transform.rotation.x` / `transform.rotation.y` / `transform.translation.z` enhance depth without overpowering the deformation.

## 4. Opening / Closing Symmetry & Interruption Safety

- **Closing:** Accelerates from `0` to peak deformation `1.0` at `t = 0.44` as the window funnels into the icon, then relaxes cleanly to `0.0` at `t = 1.0` as the card crossfades into the flat icon.
- **Opening:** Evaluates the reverse expansion curve (`0.38 -> 1.0` at `t = 0.22`, then critically-damped un-squeeze to `0.0` at `t = 1.0`).
- **Cleanup:** `Anim26CleanupDelegate` uses a per-layer monotonic generation counter to clear `meshTransform = nil` and restore `parent.sublayerTransform` once all animations finish, and `-[SBFluidSwitcherItemContainer prepareForReuse]` cleans up immediately on cell recycling.
