# Known Issues & Hardware Verification Scope (`26Anim`)

## 1. Reference Footage & Pending Physical Device Re-Verification (iPad Air 2, iPadOS 15.8.6)
While `26Anim v0.4.0` compiles cleanly for `arm64` (`minos 15.0`, rootless `/var/jb`, ad-hoc signed) and passes all **794/794** host-side QuartzCore/Foundation unit & regression assertions (`tests/Anim26Tests.m`, including `CAMeshTransform` `subdivisionSteps == 1`, non-clipping `[0, 1]^2` bounds, 8-direction narrowing, App Library fallback, and rapid-switch cleanup in `6.55 ms` per 100 setup+cleanup cycles), **`v0.4.0` has NOT yet been visually re-verified on the physical iPad Air 2** after auditing the `v0.3.0` recording (`RPReplay_Final1797673019.MP4`), and **no genuine iPadOS 26/27 reference video recordings are present in the workspace**:
- Actual on-device A8X GPU frame pacing (`16.67ms` / 60 Hz vs `v0.3.0`'s `20fps` drops during mesh transitions) and visual icon crossfade elimination require a fresh screen recording on the physical iPad Air 2 (`J81`).
- Comparing timing curves against genuine iPadOS 26/27 reference recordings remains unverified without reference footage.

## 2. Interactive Gesture Transitions (4/5-Finger Pinch & Bottom-Bar Swipe)
- By design, `Anim26AnalyzeTransition` skips timed keyframe animations while `layoutContext.activeGesture != nil` so 1:1 finger tracking is never fought by a fixed-duration animation.
- Depending on whether iPadOS 15.8.6 clears `activeGesture` before `transitionDidBeginWithTransitionContext:` on gesture release, releasing a Home swipe/pinch gesture may either play the closing animation cleanly or fall back to SpringBoard's native velocity-driven zoom.

## 3. Direct App-to-App Switching
- Transitions where both `fromState` and `toState` have `unlockedEnvironmentMode == 3` (e.g., tapping another app directly from the Dock while inside an app, or resizing Split View) intentionally return `Anim26TransitionDirectionNone` to avoid distorting active Split View / Slide Over layouts.

## 4. Configuration Tuning
- Settings sliders (`Settings -> 26Anim`) write to domain `com.khushcodes.26anim` via `CFPreferences` and post `com.khushcodes.26anim/ReloadPrefs` over the Darwin notification center so changes apply live without respringing.
- Requires **PreferenceLoader** to appear in the Settings app; if `Settings -> 26Anim` does not appear after installation, ensure PreferenceLoader is installed and up to date in Sileo/Zebra and restart the Settings app.
