# Known Issues & Hardware Verification Scope (`26Anim`)

## 1. Pending Physical Device Testing (iPad Air 2, iPadOS 15.8.6)
While `Anim26` compiles cleanly for `arm64` (`minos 15.0`, rootless `/var/jb`, ad-hoc signed) and passes all 121 host-side Core Animation / math unit assertions, **SpringBoard hook execution and visual behavior have NOT yet been tested on physical iPad hardware**:
- Exact visual feel (tilt angle magnitude, duration alignment with iPadOS 15.8.6 `SBFFluidBehaviorSettings`, and 60 Hz pacing on Apple A8X) requires live inspection on the iPad Air 2 (`J81`) and may benefit from tuning constants in `src/Anim26Config.m`.
- Behavior of `_layoutVisibleItemsWithBehaviorMode:completion:` vs fallback `transitionDidBeginWithTransitionContext:` on iPadOS 15.8.6 specifically needs live verification (both paths are implemented safely with `instancesRespondToSelector:` guards).

## 2. Interactive Gesture Transitions (4/5-Finger Pinch & Bottom-Bar Swipe)
- By design, `Anim26AnalyzeTransition` skips timed keyframe animations while `layoutContext.activeGesture != nil` so 1:1 finger tracking is never fought by a fixed-duration animation.
- Depending on whether iPadOS 15.8.6 clears `activeGesture` before `transitionDidBeginWithTransitionContext:` on gesture release, releasing a Home swipe/pinch gesture may either play the closing animation cleanly or fall back to SpringBoard's native velocity-driven zoom.

## 3. Direct App-to-App Switching
- Transitions where both `fromState` and `toState` have `unlockedEnvironmentMode == 3` (e.g., tapping another app directly from the Dock while inside an app, or resizing Split View) intentionally return `Anim26TransitionDirectionNone` to avoid distorting active Split View / Slide Over layouts.

## 4. Configuration Tuning
- Settings sliders (`Settings -> 26Anim`) write to domain `com.khushcodes.26anim` via `CFPreferences` and post `com.khushcodes.26anim/ReloadPrefs` over the Darwin notification center so changes apply live without respringing.
- Requires **PreferenceLoader** to appear in the Settings app; if `Settings -> 26Anim` does not appear after installation, ensure PreferenceLoader is installed and up to date in Sileo/Zebra and restart the Settings app.
