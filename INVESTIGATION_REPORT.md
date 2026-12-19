# Investigation Report: iPadOS 26/27-Inspired SpringBoard App Launch & Dismissal Tweak (`26Anim`)

**Target Device:** iPad Air 2 Wi-Fi (`J81` / `iPad5,3`, Apple A8X, `arm64`)  
**Target OS:** iPadOS 15.8.6  
**Jailbreak / Injection:** Dopamine (Rootless), ElleKit, Sileo / Zebra  
**Date:** 2026-12-19  

---

## 1. Environment & Toolchain Inspection

### 1.1 Local Development Environment
Inspected on the Apple M1 macOS host:
- **Workspace:** `/Users/khushcodes/Documents/26Anim` (initially empty; initialized as local Git repository on branch `main`).
- **Theos Installation:** `/Users/khushcodes/theos` (commit `bdd2cd1`), configured via `export THEOS=~/theos` in `/Users/khushcodes/.zprofile`.
- **Available Theos SDKs:**
  - `$(THEOS)/sdks/iPhoneOS16.5.sdk` (contains `.tbd` stubs for public and private frameworks including `SpringBoard.framework`, `SpringBoardHome.framework`, `SpringBoardFoundation.framework`, `FrontBoard.framework`, `BaseBoard.framework`).
  - `$(THEOS)/sdks/AppleTVOS12.4.sdk`
- **Xcode Toolchain:** `xcodebuild` / `xcrun` / `/usr/bin/clang` (Xcode SDK `iphoneos27.3`), `/usr/bin/perl`, `/opt/homebrew/bin/ldid` & `ldid2`.
- **Packaging Tools:** `dpkg` / `dpkg-deb` are not installed on the host; however, Theos's `makefiles/package/deb.mk` defaults to `dm.pl` (`$(THEOS)/bin/dm.pl -> ../vendor/dm.pl/dm.pl`) with `fakeroot.sh` and `lzma` compression, enabling native `.deb` generation without external `dpkg-deb`.
- **Rootless Libraries & Headers in Theos:**
  - `$(THEOS)/vendor/mod/rootless/` (loaded via `THEOS_PACKAGE_SCHEME=rootless`)
  - `$(THEOS)/vendor/lib/iphone/rootless/CydiaSubstrate.framework` (`libsubstrate.tbd`), `libhooker.tbd`, `libroot.a`
  - `$(THEOS)/vendor/include/CydiaSubstrate.h`, `rootless.h`, `logos/`

### 1.2 Header & Symbol Verification Findings
- The legacy headers in `$(THEOS)/vendor/include/SpringBoard/` reflect older iOS 8/9-era layouts (e.g., `SBAppToAppWorkspaceTransaction.h` only declares `- (void)_begin;`, and Fluid Switcher classes are absent).
- Therefore, class existence, ivars, and method signatures were verified across three sources:
  1. **Local `iPhoneOS16.5.sdk` `.tbd` symbol/ivar tables** (`SpringBoard.tbd`, `SpringBoardHome.tbd`, `SpringBoardFoundation.tbd`).
  2. **iOS 15.7.2 / 15.7.3 RuntimeBrowser headers** (`SpringBoardHome.framework`: `SBHIconManager.h`, `SBCrossfadeIconZoomAnimator.h`, `SBHCenterZoomSettings.h`).
  3. **iOS 13–15 Fluid Switcher RuntimeBrowser headers** (`SBFluidSwitcherViewController`, `SBFluidSwitcherItemContainer`, `SBAppSwitcherPageView`, `SBFullScreenToHomeIconZoomSwitcherModifier`, `SBFullScreenToHomeCenterZoomDownSwitcherModifier`, `SBTransitionSwitcherModifier`, `SBFluidSwitcherLayoutContext`, `SBMainDisplayLayoutState`, `SBLayoutStateTransitionCoordinator`, `SBFluidSwitcherAnimationController`, `SBScaleIconZoomAnimator`, `SBIconZoomAnimator`), cross-checked against `iPhoneOS16.5.sdk` `.tbd` ivar exports to confirm architectural continuity through iOS 15 and 16.
- **Important SDK Gap:** Because `iOS 16.5` `.tbd` files also contain newer Stage Manager / Continuous Expose / Dynamic Island symbols (`_meshSettings`, `SBContinuousExpose*`, `SBSystemAperture*`) that do **not** exist on iPadOS 15.8.6, the tweak must **not** reference iOS 16+ symbols and must use defensive runtime guards (`NSClassFromString`, `respondsToSelector:`, `try`/`nil` checks) on all private selectors.

---

## 2. SpringBoard App Launch & Dismissal Architecture on iPadOS 15.8.6

### 2.1 How iPadOS 15 Animates App Open & Close
Unlike pre-iOS 11 legacy transitions (`SBUIAnimationZoomUpApp`), iPadOS 15 runs the **Fluid Switcher / Medusa** transition architecture (`SBFluidSwitcherViewController`, coordinated by `SBMainSwitcherControllerCoordinator` and `SBSwitcherController`) across all iPads, including Home-button models like the iPad Air 2 (`J81`).

The transition lifecycle proceeds as follows:

1. **Workspace Transaction Initiation:**
   - Launching an app (from Home Screen, Floating Dock, Folder, App Library, Spotlight, Notification, or App Switcher) or dismissing an app (via physical Home button, 4/5-finger pinch, or bottom-edge swipe gesture) creates an `SBMainWorkspaceTransitionRequest` and executes `SBAppToAppWorkspaceTransaction` (subclass of `SBToAppsWorkspaceTransaction`).
   - `SBAppToAppWorkspaceTransaction._setupAnimation` obtains an `SBFluidSwitcherAnimationController` (subclass of `SBUIBlockAnimationController` -> `SBUIAnimationController`) via `-[SBFluidSwitcherViewController animationControllerForTransitionRequest:]`.

2. **Layout State & Modifier Evaluation:**
   - `SBLayoutStateTransitionCoordinator` notifies `SBFluidSwitcherViewController`:
     - `layoutStateTransitionCoordinator:transitionDidBeginWithTransitionContext:`
     - `layoutStateTransitionCoordinator:transitionDidEndWithTransitionContext:`
   - `SBFluidSwitcherLayoutContext` tracks `previousLayoutState` and `currentLayoutState` (`SBMainDisplayLayoutState`), exposing `unlockedEnvironmentMode`:
     - `1` = Home Screen (`SBUnlockedEnvironmentModeHomeScreen`)
     - `2` = App Switcher (`SBUnlockedEnvironmentModeSwitcher`)
     - `3` = Application (`SBUnlockedEnvironmentModeApplication`)
   - `SBFluidSwitcherViewController` dispatches `SBTransitionSwitcherModifierEvent` (phases: preparing -> animating -> completed) to its `rootModifier` (`SBFluidSwitcherRootSwitcherModifier` / `SBMainSwitcherRootSwitcherModifier`), which selects the appropriate `SBTransitionSwitcherModifier`:
     - **Home Screen Icon <-> App:** `SBFullScreenToHomeIconZoomSwitcherModifier` (`_direction` differentiates opening vs closing; coordinates icon frame, corner radius, dock window level, and Home Screen alpha).
     - **App -> Home (no visible icon / Spotlight / App Library):** `SBFullScreenToHomeCenterZoomDownSwitcherModifier`.
     - **App Switcher <-> App:** Grid/Deck switcher modifiers.
     - **Interactive Home Gesture (swipe/pinch):** `SBHomeGestureToHomeSwitcherModifier` / `SBHomeGestureToZoomDownSwitcherModifier`.

3. **View Hierarchy During Transition:**
   - Inside `SBFluidSwitcherViewController`, every transitioning app (single full-screen app, Split View pair, or Slide Over app) is hosted inside an **`SBFluidSwitcherItemContainer`** stored in `_visibleItemContainers`.
   - Each `SBFluidSwitcherItemContainer` contains:
     - `_killScrollView` (`SBFluidSwitcherTouchPassThroughScrollView`)
       - `_pageView` (`SBAppSwitcherPageView`)
         - `_shadowView` (`SBAppSwitcherPageShadowView`)
         - `_viewClippingView` -> live app scene or cached snapshot (`_view`)
         - `_overlayClippingView` -> live content overlay (`_overlayView`) or `SBFluidSwitcherIconOverlayView` (crossfades app icon with app content during icon zoom).
   - `SBFluidSwitcherViewController` drives the transition via `_performModifierPerformTransitionAction:` -> `_layoutVisibleItemsWithBehaviorMode:completion:` and `_applyStyleToVisibleItemContainersWithMode:completion:`, animating frame, scale, corner radius, and opacity using `SBFFluidBehaviorSettings` spring physics (`SBFluidSwitcherAnimationSettings`: `zoomUpSettings`, `iconZoomDownSettings`, `centerZoomSettings`, `launchAppFromSwitcherSettings`).
   - Simultaneously, `SBFluidSwitcherViewController` adjusts the Home Screen background scale and opacity (`homeScreenScaleInApplication`, `homeScreenOpacityInApplication`, `wallpaperScaleInApplication`) and coordinates icon visibility (`hiddenIconViews`).

---

## 3. Relevant Classes & Verified Method Signatures

### 3.1 `SBFluidSwitcherViewController` (`SpringBoard.framework`)
Verified in iOS 13–15 RuntimeBrowser headers and `SpringBoard.tbd` (`iPhoneOS16.5.sdk` ivars: `_visibleItemContainers`, `_layoutContext`, `_rootModifier`, `_contentView`, `_scrollView`, `_layoutStateTransitionCoordinator`, `_hiddenIconViews`):
```objc
@interface SBFluidSwitcherViewController : UIViewController
@property (nonatomic, retain) SBFluidSwitcherLayoutContext *layoutContext;
@property (nonatomic, retain) NSMutableDictionary *visibleItemContainers;
@property (nonatomic, retain) SBFluidSwitcherContentView *contentView;
- (void)layoutStateTransitionCoordinator:(id)coordinator transitionDidBeginWithTransitionContext:(id)context;
- (void)layoutStateTransitionCoordinator:(id)coordinator transitionDidEndWithTransitionContext:(id)context;
- (void)_layoutVisibleItemsWithBehaviorMode:(long long)mode completion:(id)completion;
- (void)_layoutAppLayout:(id)appLayout behaviorMode:(long long)mode completion:(id)completion;
- (void)_performModifierPerformTransitionAction:(id)action;
- (void)_cancelInProcessAnimations;
- (struct CGRect)homeScreenIconFrameForAppLayout:(id)appLayout;
- (struct CGRect)iconImageFrameForAppLayout:(id)appLayout;
- (long long)switcherInterfaceOrientation;
- (bool)isReduceMotionEnabled;
@end
```

### 3.2 `SBFluidSwitcherLayoutContext` & `SBMainDisplayLayoutState` (`SpringBoard.framework`)
Verified identical 11 ivars in iOS 13 RuntimeBrowser and `SpringBoard.tbd` (`iPhoneOS16.5.sdk`):
```objc
@interface SBMainDisplayLayoutState : NSObject
@property (nonatomic, readonly) long long unlockedEnvironmentMode; // 1=Home, 2=Switcher, 3=App
@property (nonatomic, readonly) long long interfaceOrientation;
@property (nonatomic, readonly) long long spaceConfiguration;
@property (nonatomic, readonly) long long floatingConfiguration;
- (id)appLayout;
@end

@interface SBFluidSwitcherLayoutContext : NSObject
@property (nonatomic, readonly) id activeTransitionContext;
@property (nonatomic, retain) id activeGesture;
@property (nonatomic, retain) SBMainDisplayLayoutState *currentLayoutState;
@property (nonatomic, retain) SBMainDisplayLayoutState *previousLayoutState;
@property (nonatomic, retain) id currentAppLayout;
@property (nonatomic, retain) id transitioningFromAppLayout;
@property (nonatomic, retain) id transitioningToAppLayout;
@property (nonatomic, readonly) SBMainDisplayLayoutState *transitioningFromLayoutState;
@property (nonatomic, readonly) SBMainDisplayLayoutState *transitioningToLayoutState;
@end
```

### 3.3 `SBFluidSwitcherItemContainer` & `SBAppSwitcherPageView` (`SpringBoard.framework`)
Verified in RuntimeBrowser headers and `SpringBoard.tbd` (`_pageView`, `_appLayout`, `_contentPageViewScale`, `_view`, `_overlayView`, `_shadowView`):
```objc
@interface SBAppSwitcherPageView : UIView
@property (nonatomic) double switcherCardScale;
@property (nonatomic) long long orientation;
@end

@interface SBFluidSwitcherItemContainer : UIView
@property (nonatomic) double contentPageViewScale;
- (void)prepareForReuse;
- (void)layoutSubviews;
@end
```
*(Note: `_pageView` and `_appLayout` on `SBFluidSwitcherItemContainer` are verified ivars in both iOS 13 headers and iOS 16.5 `SpringBoard.tbd`, accessible safely via `valueForKey:` / `object_getInstanceVariable` or subview lookup if needed, with nil/type validation.)*

### 3.4 `SBFluidSwitcherAnimationSettings` & `SBFFluidBehaviorSettings` (`SpringBoard.framework` / `SpringBoardFoundation.framework`)
Verified via `SpringBoard.tbd` and `SBFluidSwitcherAnimationSettings.h`:
- Provides native spring settings (`zoomUpSettings`, `iconZoomDownSettings`, `centerZoomSettings`, `launchAppFromSwitcherSettings`) and Home Screen scale/opacity targets (`homeScreenScaleInApplication`, `homeScreenOpacityInApplication`, `wallpaperScaleInApplication`).

### 3.5 `SBCrossfadeIconZoomAnimator` / `SBScaleIconZoomAnimator` (`SpringBoardHome.framework`)
Verified in iOS 15.7.3 `Tweaker177` header dump and `SpringBoardHome.tbd`:
- `- (void)_prepareAnimation;`
- `- (void)_setAnimationFraction:(double)arg1;`
- `- (void)_performAnimationToFraction:(double)arg1 withCentralAnimationSettings:(id)arg2 delay:(double)arg3 alreadyAnimating:(bool)arg4 sharedCompletion:(id /* block */)arg5;`
- `- (void)_cleanupAnimation;`
- Used by `SBHIconManager` (`SBHomeScreenIconTransitionAnimator`) for folder/icon zoom coordination; however, **hooking `SBFluidSwitcherViewController` + `SBFluidSwitcherItemContainer` / `SBAppSwitcherPageView` directly covers ALL app launches and dismissals** (Home icons, Dock, Folders, Spotlight, App Library, Switcher cards, Split View, and Home button / gesture dismissals), whereas icon zoom animators alone miss Spotlight, App Switcher, and center-zoom dismissals.

---

## 4. Proposed Architecture & Hooking Strategy

### 4.1 Core Design Principle
Rather than creating an external `UIWindow` overlay or replacing SpringBoard's transition pipeline, the tweak integrates directly into **`SBFluidSwitcherViewController`** and **`SBAppSwitcherPageView` / `SBFluidSwitcherItemContainer`**:
- SpringBoard continues to own app activation, scene hosting, `SBLayoutStateTransitionCoordinator`, icon crossfades (`SBFluidSwitcherIconOverlayView`), corner-radius interpolation, and `FBScene` lifecycle.
- Our tweak hooks the transition lifecycle on `SBFluidSwitcherViewController` to detect transition intent (**Opening** vs **Closing**, **origin/destination coordinates**, **orientation**, and **interruption/cancellation**) and drives a **modular Core Animation 3D perspective & spatial-tilt layer pipeline** on the transitioning `SBAppSwitcherPageView` (and its immediate parent container layer for `m34` perspective projection).

### 4.2 Modular Code Structure
To satisfy modularity and maintainability requirements:
1. **`Tweak.x`** — Lightweight Logos hooks (`%group SpringBoardHooks`) gated to `com.apple.springboard` in `%ctor` with runtime class verification. Hooks `SBFluidSwitcherViewController` transition start/layout/end/cancel and `SBFluidSwitcherItemContainer` `prepareForReuse` (to guarantee zero stale transform leakage on recycled containers).
2. **`Anim26Config.h / .m`** — Tunable animation parameters (perspective distance `m34`, max pitch/yaw angles for open and close, dock vs grid vs center multipliers, spring mass/stiffness/damping or keyframe timing curves, subtle Z-depth / overshoot scale, orientation scaling).
3. **`Anim26TransitionAnalyzer.h / .m`** — Pure decision logic inspecting `SBFluidSwitcherLayoutContext` / `SBMainDisplayLayoutState` / transition context to classify:
   - `Anim26TransitionOpening` (`Home -> App` or `Switcher -> App`)
   - `Anim26TransitionClosing` (`App -> Home` or `App -> Switcher`)
   - `Anim26TransitionNone` (ignore lock screen, alerts, pure in-app Split View resize, Reduce Motion enabled)
   - Spatial origin vector `(dx, dy)` in `[-1, 1] x [-1, 1]` derived from `homeScreenIconFrameForAppLayout:` (or bottom-center for Dock/Center Zoom) relative to switcher bounds.
4. **`Anim26OpeningAnimator.h / .m`** — Independently implements and tunes the **iPadOS 26/27-inspired Opening animation**.
5. **`Anim26ClosingAnimator.h / .m`** — Independently implements and tunes the symmetric **Closing animation** and smooth state restoration.
6. **`Anim26LayerState.h / .m`** — Tracks active transitions per `SBAppSwitcherPageView`, safely manages `sublayerTransform.m34` on the parent layer, reads `presentationLayer` for seamless mid-flight interruption/reversal without snapping, and guarantees deterministic cleanup on completion or `prepareForReuse`.

### 4.3 Logos & ElleKit Strategy
- All hooks target Objective-C methods in `SpringBoard.framework`.
- Compiled with ARC (`-fobjc-arc`), `ARCHS = arm64`, `TARGET = iphone:clang:latest:15.0`.
- `Anim26.plist` filter restricts injection strictly to `com.apple.springboard` so third-party apps and other daemons are never injected.

---

## 5. Animation Implementation Strategy (iPadOS 26/27 Visual Language)

### 5.1 Visual Characteristics to Recreate
The iPadOS 26/27 app transition language replaces flat linear scaling with physical, spatial card motion:
- **True 3D Perspective (`m34`):** Setting `sublayerTransform.m34 = -1.0 / perspectiveDistance` (e.g., `~1100–1400 pt` scaled appropriately for iPad Air 2's `1024x768` logical resolution) on the immediate parent layer of `SBAppSwitcherPageView` (`pageView.superview.layer`, typically `_killScrollView.layer`) establishes a consistent 3D camera frustum in screen-point coordinates without flattening subviews.
- **Origin-Aware Spatial Tilt (Pitch & Yaw):**
  - **Opening:** As the app card launches from an icon at normalized offset `(dx, dy)` from screen center, it briefly pitches forward/backward around the X-axis (proportional to vertical origin `dy`, e.g., Dock icons at `dy > 0` pitch gently into view like a rising card) and banks slightly around the Y-axis (proportional to horizontal offset `dx`, e.g., left-side icons bank gently right-to-flat as they sweep to center), settling cleanly to `0°` (`CATransform3DIdentity`) with critically damped / slight-overshoot spring physics (`CASpringAnimation` + `CAKeyframeAnimation` / additive transform animation).
  - **Closing:** Mirrors the opening axes in reverse as the app leaves full-screen (`0°`) and banks/pitches toward its destination icon or Dock slot (`0° -> θ_close`) while SpringBoard shrinks and crossfades it into the Home Screen icon, then cleanly resets transforms once hidden/recycled.
- **Why Additive / Keyed Core Animation on `SBAppSwitcherPageView.layer`?**
  - `SBFluidSwitcherViewController` animates `SBFluidSwitcherItemContainer`'s `frame`/`center`/`bounds`/`transform` and `SBAppSwitcherPageView`'s `cornerRadii`/`shadowAlpha`/`contentAlpha`.
  - Attaching keyed `CAAnimation`s (`additive = YES` for rotation/scale accents, or carefully coordinated `transform` animations on `pageView.layer`) composes in the Core Animation render server (`backboardd` at 60 fps on iPad Air 2) **without overwriting SpringBoard's model `frame`/`bounds`/`CGAffineTransform`**!
  - Because the Opening animation ends at `0` rotation/offset, the live full-screen app rests with an exact `CATransform3DIdentity` transform and zero hit-testing distortion.
- **Interruption & Symmetry:**
  - If the user interrupts an opening animation by pressing the Home button mid-flight (or launches an app while another is closing), we sample `[pageView.layer.presentationLayer transform]` (or compute the current residual rotation angles) and start the reverse spring from that live angle (`fromValue`) rather than resetting to `0°`, eliminating abrupt visual snapping.

---

## 6. Compatibility Concerns & Edge Cases

1. **iPad Air 2 Hardware & Performance (`A8X`, 2 GB RAM, 60 Hz):**
   - `A8X` handles Core Animation `CATransform3D` transforms effortlessly on GPU (`backboardd`) as long as we avoid expensive offscreen `CALayer` shadow recalculations (`shadowPath` thrashing) or `shouldRasterize = YES` churn per frame. Keep animations GPU-composited (`transform` only).
2. **Portrait vs. Landscape & Upside-Down Orientations:**
   - Normalized `(dx, dy)` icon offsets must be computed using `containerView.bounds` in the active interface orientation (`switcherInterfaceOrientation`) so tilt axes stay visually consistent across all 4 iPad orientations.
3. **Split View & Slide Over (Medusa Multi-App Layouts):**
   - An `SBAppLayout` on iPadOS 15 can contain multiple display items (primary + side Split View, or floating Slide Over). We must ensure transformations apply coherently per transitioning `SBFluidSwitcherItemContainer` and disable/dampen lateral tilt during Split View divider resizes or Slide Over edge peeks (`unlockedEnvironmentMode` stays `3` for app-to-app Split View resize).
4. **Reduce Motion Accessibility:**
   - Respect `UIAccessibilityIsReduceMotionEnabled()` / `-[SBFluidSwitcherViewController isReduceMotionEnabled]` by disabling 3D perspective tilt when Reduce Motion is enabled.
5. **No iOS 16+ Private APIs:**
   - Avoid `SBContinuousExpose*`, `SBSystemAperture*`, `_meshSettings`, or Chamois Stage Manager selectors present in `iPhoneOS16.5.sdk` `.tbd` files; none exist on iPadOS 15.8.6.
6. **Crash / Respring Safety:**
   - All hooked methods guard against `nil` containers, non-`UIView` targets, or missing selectors, and never retain `SBFluidSwitcherItemContainer` strongly beyond transition lifetime (use `NSMapTable` weak-to-strong or associated objects cleaned in `prepareForReuse` and `transitionDidEndWithTransitionContext:`).

---

## 7. Build & Rootless Packaging Requirements

- **Makefile Variables:**
  - `THEOS ?= $(HOME)/theos`
  - `THEOS_PACKAGE_SCHEME = rootless`
  - `TARGET = iphone:clang:latest:15.0`
  - `ARCHS = arm64`
  - `INSTALL_TARGET_PROCESSES = SpringBoard`
  - `$(TWEAK_NAME)_FRAMEWORKS = UIKit QuartzCore CoreGraphics Foundation`
  - `$(TWEAK_NAME)_CFLAGS = -fobjc-arc -Wall -Wextra`
- **Rootless `control` Metadata:**
  - `Package: com.khushcodes.26anim` (or valid lowercase package ID)
  - `Architecture: iphoneos-arm64`
  - `Depends: mobilesubstrate | ellekit, firmware (>= 15.0)`
  - Installed layout inside `.deb` via `THEOS_PACKAGE_SCHEME=rootless`: `/var/jb/Library/MobileSubstrate/DynamicLibraries/Anim26.dylib` and `Anim26.plist`.

---

## 8. Known Limitations

1. **No Local iPadOS 15 Runtime Execution on macOS:** Compilation (`arm64` Mach-O) and static verification (`otool`, `nm`, `ldid`, `dm.pl` `.deb` layout inspection, unit tests on math/config helpers) can run on macOS, but actual `SpringBoard` injection, visual frame pacing, and selector verification on iPadOS 15.8.6 require testing on the physical iPad Air 2 (`J81`).
2. **Exact Selector Verification on iPadOS 15.8.6:** While `SBFluidSwitcherViewController`, `SBFluidSwitcherLayoutContext`, `SBFluidSwitcherItemContainer`, and `SBAppSwitcherPageView` are verified across iOS 13–16.5, minor private helper selectors (e.g. `_layoutVisibleItemsWithBehaviorMode:completion:`) must be validated defensively at runtime (`respondsToSelector:`) with primary public/protocol delegate hooks (`layoutStateTransitionCoordinator:transitionDidBeginWithTransitionContext:` and `transitionDidEndWithTransitionContext:`) as the backbone.

---

## 9. Implementation Milestones

- **Phase 1 (Complete):** Environment inspection & `INVESTIGATION_REPORT.md`.
- **Phase 2:** Theos project foundation (`Makefile`, `control`, `Anim26.plist`, `.gitignore`, modular source skeleton, initial rootless build verification).
- **Phase 3:** Opening animation (`Anim26TransitionAnalyzer`, `Anim26OpeningAnimator`, `Anim26LayerState`, SpringBoard hooks) + build & static validation.
- **Phase 4:** Closing animation (`Anim26ClosingAnimator`, reverse symmetry, Home Screen restoration) + build & static validation.
- **Phase 5:** Stability hardening (rapid launches, mid-flight interruption/presentation-layer continuity, Split View/Slide Over, orientation changes, Reduce Motion, `prepareForReuse` cleanup, host unit tests for math/config/state logic).
- **Phase 6:** Rootless `.deb` packaging, static validation, and physical iPad Air 2 test plan (stopping for hardware testing approval/execution).
- **Phase 7:** Final `.deb`, `README.md`, `INSTALLATION.md`, `TECHNICAL_ARCHITECTURE.md`, `KNOWN_ISSUES.md`, and complete Git history.
