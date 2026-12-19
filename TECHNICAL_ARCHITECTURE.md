# Technical Architecture (`26Anim`)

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
  ├── layoutStateTransitionCoordinator:transitionDidBeginWithTransitionContext:
  │     ├── Arms transition state (Anim26BeginArming)
  │     ├── Calls %orig (updates layoutContext + runs Preparing mode=1 + Animating mode!=1)
  │     └── Fallback apply if _layoutVisibleItemsWithBehaviorMode:completion: did not fire
  ├── _layoutVisibleItemsWithBehaviorMode:completion: (mode != 1)
  │     └── Classifies Open/Close & triggers Anim26OpeningAnimator / Anim26ClosingAnimator
  └── layoutStateTransitionCoordinator:transitionDidEndWithTransitionContext:
        └── Clears armed state ONLY (allows smooth completion or presentationLayer sampling)
```

### Why `SBAppSwitcherPageView` + `Additive CAKeyframeAnimation`?
- `SBFluidSwitcherViewController` actively mutates `SBFluidSwitcherItemContainer`'s `frame`, `center`, and `transform` during layout passes. Overwriting `itemContainer.layer.transform` would conflict with SpringBoard's frame/scale interpolation.
- Inside each `SBFluidSwitcherItemContainer`, `_pageView` (`SBAppSwitcherPageView`) hosts the live scene overlay, snapshot, shadow, and icon crossfade (`SBFluidSwitcherIconOverlayView`).
- `Anim26` installs perspective (`m34 = -1.0 / perspectiveDistance`) on `pageView.layer.superlayer.sublayerTransform` (saving any prior matrix) and attaches **additive** `CAKeyframeAnimation` objects for:
  - `transform.rotation.x` (spatial pitch)
  - `transform.rotation.y` (spatial yaw/bank)
  - `transform.translation.z` (depth lift / retreat)
  - `transform.scale` (subtle spatial breath pulse)
- Every curve returns to exact `0.0` at `t = 1.0` (`removedOnCompletion = YES`), ensuring zero residual transform on active full-screen apps or recycled switcher cards.

## 2. Spatial Origin & Orientation Awareness

`Anim26NormalizedOriginForRectInBounds` computes the normalized vector `(dx, dy)` in `[-1, 1] x [-1, 1]` from the app icon's frame (`iconImageFrameForAppLayout:` / `homeScreenIconFrameForAppLayout:`) relative to `switcherVC.view.bounds` in the active interface orientation.
- Icons in the bottom Dock (`dy > 0`) pitch forward/upward as they lift off the glass.
- Icons on the left (`dx < 0`) or right (`dx > 0`) bank subtly along the Y-axis as they sweep toward center.
- When no icon frame is available (Spotlight, App Library, Notification, physical Home button center-zoom), a natural bottom-center origin `(0.0, 0.35)` is used.
- Split View / Slide Over transitions (`spaceConfiguration > 1` or `floatingConfiguration > 0`) and App Switcher transitions are dampened (`splitViewTiltScale = 0.45`, switcher `0.68`).

## 3. Interruption Continuity & Cleanup

- If an opening animation is interrupted mid-flight by a close (or vice versa), `transitionDidEndWithTransitionContext:` clears only the pending armed flag—not the live `CAAnimation`s.
- `Anim26SamplePresentationState` reads `pageLayer.presentationLayer.transform` (`atan2(m23, m33)` and `atan2(-m13, sqrt(m23^2 + m33^2))`, `m43`) and seeds the reverse curve's `startValue`, eliminating abrupt snaps.
- `Anim26CleanupDelegate` uses a per-layer monotonic generation counter (`kAnim26LayerGenerationKey`) so an expired animation callback never restores `sublayerTransform` while a newer transition is active.
- `-[SBFluidSwitcherItemContainer prepareForReuse]` performs immediate cleanup before container recycling.

## 4. Defensive Runtime Guards

- **Process guard:** `%ctor` exits immediately unless `bundleIdentifier` is `com.apple.springboard`.
- **Class/Selector checks:** All SpringBoard private classes and selectors are verified via `NSClassFromString` and `respondsToSelector:` / `instancesRespondToSelector:`.
- **Ivar access:** `_pageView` and `_visibleItemContainers` are resolved via `class_getInstanceVariable` + `object_getIvar` (with subview-hierarchy fallback for `SBAppSwitcherPageView`) rather than exception-prone KVC.
- **Accessibility & Interactive Gestures:** Animations are skipped when Reduce Motion is enabled or when `layoutContext.activeGesture != nil` (interactive pinch/swipe tracking).
