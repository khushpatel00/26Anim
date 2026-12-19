# Known Issues & Hardware Verification Scope (`26Anim`)

## 1. Reference Footage & Pending Physical Device Testing (iPad Air 2, iPadOS 15.8.6)
While `Anim26 v0.3.0` compiles cleanly for `arm64` (`minos 15.0`, rootless `/var/jb`, ad-hoc signed) and passes all **1381/1381** host-side QuartzCore/Foundation unit assertions (`CAMeshTransform` grid monotonicity, non-clipping `[0, 1]^2` bounds, 8-direction leading-edge narrowing, and interruption cleanup), **v0.3.0 has NOT yet been visually verified on the physical iPad Air 2**, and **no genuine iPadOS 26/27 reference video recordings are present in the workspace**:
- Exact visual fidelity against Apple's iPadOS 26/27 curve timing and `CAMeshTransform` deformation intensity requires live testing on the iPad Air 2 (`J81`) and comparison against genuine iPadOS 26/27 screen recordings.
- On-device runtime support of `CALayer.meshTransform` (`CAMeshTransform`) inside SpringBoard's `SBAppSwitcherPageView` subtree (`CALayerHost` remote app portals) on iPadOS 15.8.6 specifically needs physical verification; if any sublayer interaction occurs, `Anim26SupportsMeshTransform()` can be toggled or non-uniform `scale.x`/`scale.y` + translation fallback used cleanly.

## 2. Interactive Gesture Transitions (4/5-Finger Pinch & Bottom-Bar Swipe)
- By design, `Anim26AnalyzeTransition` skips timed keyframe animations while `layoutContext.activeGesture != nil` so 1:1 finger tracking is never fought by a fixed-duration animation.
- Depending on whether iPadOS 15.8.6 clears `activeGesture` before `transitionDidBeginWithTransitionContext:` on gesture release, releasing a Home swipe/pinch gesture may either play the closing animation cleanly or fall back to SpringBoard's native velocity-driven zoom.

## 3. Direct App-to-App Switching
- Transitions where both `fromState` and `toState` have `unlockedEnvironmentMode == 3` (e.g., tapping another app directly from the Dock while inside an app, or resizing Split View) intentionally return `Anim26TransitionDirectionNone` to avoid distorting active Split View / Slide Over layouts.

## 4. Configuration Tuning
- Settings sliders (`Settings -> 26Anim`) write to domain `com.khushcodes.26anim` via `CFPreferences` and post `com.khushcodes.26anim/ReloadPrefs` over the Darwin notification center so changes apply live without respringing.
- Requires **PreferenceLoader** to appear in the Settings app; if `Settings -> 26Anim` does not appear after installation, ensure PreferenceLoader is installed and up to date in Sileo/Zebra and restart the Settings app.
