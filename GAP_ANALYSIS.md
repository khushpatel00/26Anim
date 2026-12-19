# Gap Analysis: Current Implementation (v0.2.0) vs. Actual iPadOS 26/27 App Transition

**Date:** 2026-12-19  
**Audited Revision:** `89da390` (`v0.2.0`)  
**Target Environment:** iPad Air 2 (`J81`, `arm64`), iPadOS 15.8.6, Dopamine (Rootless), ElleKit  

---

## 1. Executive Summary

The current `v0.2.0` implementation successfully hooks iPadOS 15 SpringBoard transitions (`SBFluidSwitcherViewController` -> `performTransitionWithContext:animated:alongsideAnimationHandler:completion:` and layout mode passes) and exposes live-reloading Settings sliders (`Anim26Prefs.bundle`). However, **its visual animation does not reconstruct the actual iPadOS 26/27 application launch and dismissal transition**. It treats the application window as a rigid flat card rotating around its center rather than a deformable surface being pulled out of or contracted into its originating icon.

---

## 2. Specific Visual & Architectural Deficiencies in `v0.2.0`

### 2.1 Rigid Center-Pivoted Rotation Instead of Window Deformation
- **Current State (`Anim26OpeningAnimator.m` / `Anim26ClosingAnimator.m`):** Only attaches 4 scalar `CAKeyframeAnimation` tracks (`transform.rotation.x`, `transform.rotation.y`, `transform.translation.z`, uniform `transform.scale`) around `anchorPoint = (0.5, 0.5)`.
- **Deficiency:** The application window remains strictly planar and rectangular at all times. There is no non-uniform scaling (`scale.x` vs `scale.y`), no trapezoidal/curved funneling, and no visible squeeze toward the originating icon.

### 2.2 No Edge-Leading / Edge-Following Differential Motion
- **Current State:** All four edges scale and rotate simultaneously around the center.
- **Deficiency:**
  - **Bottom / Dock:** The bottom edge does not contract and narrow toward the Dock icon ahead of the top edge.
  - **Top:** The top edge does not lead contraction ahead of the bottom edge.
  - **Left / Right (Landscape):** Horizontal edge compression is absent; a left-edge icon only tilts around Y rather than squeezing horizontally from the left edge first while the right edge follows.
  - **Diagonal Corners (TL, TR, BL, BR):** Diagonal corner origins lack coordinated two-axis edge contraction and diagonal funneling.

### 2.3 Incomplete Icon Position Classification
- **Current State (`Anim26TransitionAnalyzer.m`):** Computes only `(dx, dy)` in `[-1, 1]` and applies a single tilt formula.
- **Deficiency:** Does not compute normalized `[0, 1]` icon coordinates inside the window, distances from Top/Bottom/Left/Right edges, dominant vs. secondary contraction axes, leading-edge identification, or continuous directional blending weights across cardinal and diagonal sectors.

### 2.4 Non-Unified Opening & Closing Geometry
- **Current State:** `Anim26OpeningAnimator` uses an exponential-cosine decay curve (`peak = 0.30`) with `+2.4%` uniform scale boost, while `Anim26ClosingAnimator` uses a `smootherstep` envelope (`peak = 0.42`) with `-1.6%` uniform scale dip.
- **Deficiency:** Opening and closing are tuned independently rather than being exact time-reversed evaluations of a shared continuous directional geometry model.

### 2.5 Unexplored QuartzCore Mesh Deformation (`CAMeshTransform`)
- **Current State:** `QuartzCore`'s `CAMeshTransform` (`CALayer.meshTransform`) is unused, even though runtime verification on `QuartzCore.framework` confirms `CAMeshTransform` + `CAKeyframeAnimation` on keyPath `@"meshTransform"` is natively supported on iOS/macOS GPU render servers (`backboardd`) and is the exact underlying mechanism SpringBoard itself uses for `_meshWarp` transitions.
- **Deficiency:** Without `CAMeshTransform` (plus complementary non-uniform `transform.scale.x`/`transform.scale.y` and directional translation/perspective), a `CALayer` cannot deform one edge narrower/faster than the opposite edge.

### 2.6 Multi-Pane & Fallback Edge Cases
- **Current State:** Icon offset is always computed against `switcherVC.view.bounds`, even if a Split View / Slide Over card only occupies part of the screen, and no explicit `switcherViewBounds` / `containerViewBounds` fallback is checked.
- **Deficiency:** In Split View, the icon's normalized position relative to the card's own frame differs from full-screen bounds.

---

## 3. Reference-Based Verification & Known Limitation

- **Limitation:** Genuine iPadOS 26/27 reference video recordings (60fps screen recordings across Bottom Dock, Top, Left/Right Landscape, and 4 Corners for both Opening and Closing) are **not present in the workspace**.
- **Impact:** While the architectural mechanics (non-uniform directional contraction, leading-edge-first `CAMeshTransform` funneling, complementary non-uniform scaling and perspective, and exact forward/reverse symmetry) can be reconstructed faithfully from Apple's Core Animation primitives, **pixel-for-pixel timing and curvature parity against Apple's exact constants cannot be claimed without genuine iPadOS 26/27 reference footage**. Reference recordings will be explicitly requested for final visual calibration.

---

## 4. Revision Engineering Plan

1. **Position Classification System (`Anim26PositionClassifier`):** Compute continuous `[0, 1]` icon coordinates, center displacement, edge distances, dominant/secondary axes, leading-edge weights, and directional blending without abrupt quadrant switches.
2. **Continuous Directional Geometry Model (`Anim26DeformationGeometry`):**
   - Subdivided `6x6` grid (`49` vertices, `36` faces) `CAMeshTransform` generator where vertex proximity to `(u_icon, v_icon)` drives leading-edge contraction, smooth funnel narrowing, and trailing-edge lag—guaranteeing all deformed vertices remain inside `[0, 1]^2` (zero clipping by `_killScrollView`).
   - Complementary non-uniform `transform.scale.x` / `transform.scale.y`, subtle directional `transform.translation.x` / `transform.translation.y` lead, and subtle `CATransform3D` `m34` perspective pitch/yaw/Z-depth.
   - Single shared `geometryStateAtProgress:descriptor:config:reverse:` model evaluated forward for Closing (`0 -> 1` contraction into icon) and in true geometric reverse for Opening (`1 -> 0` expansion out of icon).
3. **Runtime Guard & Fallback:** Dynamically resolve `CAMeshTransform` + `kCADepthNormalizationNone`; gracefully degrade to non-uniform `scale.x`/`scale.y` + directional translation + perspective if `meshTransform` is unavailable.
4. **Test Matrix & Verification:** Update host unit tests (`Anim26Tests.m`) to verify all 8 directions (Bottom, Top, Left, Right, TL, TR, BL, BR), center fallback, continuity, zero-clipping bounds, and open/close geometric symmetry; document the 18-case physical iPad test matrix (`TEST_MATRIX.md`).
