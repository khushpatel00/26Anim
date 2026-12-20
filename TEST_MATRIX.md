# Directional & Regression Test Matrix (`26Anim v0.4.0`)

**Target Device:** iPad Air 2 Wi-Fi (`J81`, `arm64`)  
**Target OS:** iPadOS 15.8.6 (Dopamine Rootless + ElleKit)  

## Reference Footage Limitation
Genuine 60fps iPadOS 26/27 reference video recordings are not present in this workspace. Consequently, while directional classification, non-uniform scale/translation geometry, `CAMeshTransform` leading-edge narrowing, non-clipping bounds (`[0, 1]^2`), and opening/closing geometric symmetry are mathematically verified in host unit tests (`tests/Anim26Tests.m`), visual pixel-timing parity against Apple's exact reference curves cannot be claimed until tested alongside reference recordings on physical hardware.

---

## Required Test Matrix (Tests 01–18)

Each scenario must be checked for:
1. Correct leading edge
2. Correct contraction/expansion direction
3. Visible non-uniform window deformation (not rigid rotation)
4. Accurate icon origin/destination alignment
5. Zero clipping or self-intersecting distortion
6. Zero snapping at start/end or mid-flight reversal
7. SpringBoard stability (no crash / Safe Mode / stuck transform)
8. Symmetric reverse behavior between opening and closing

| Test | Icon Position | Orientation | Expected Leading Edge & Deformation | Host Geometry Unit Status | Physical iPadOS 15.8.6 Status |
| --- | --- | --- | --- | --- | --- |
| 01 | Bottom Dock | Landscape | Bottom edge leads; lower region pinches toward Dock slot (`botWidth < 80% topWidth`), upper edge follows | Verified (`test_directional_deformation_geometry`) | **Unverified (Pending Hardware)** |
| 02 | Top row | Landscape | Top edge leads; upper region pinches toward top icon (`topWidth < 80% botWidth`), lower edge follows | Verified (`test_directional_deformation_geometry`) | **Unverified (Pending Hardware)** |
| 03 | Left edge | Landscape | Left edge leads horizontally; left side compresses vertically (`leftH < 80% rightH`), right side follows | Verified (`test_directional_deformation_geometry`) | **Unverified (Pending Hardware)** |
| 04 | Right edge | Landscape | Right edge leads horizontally; right side compresses vertically (`rightH < 80% leftH`), left side follows | Verified (`test_directional_deformation_geometry`) | **Unverified (Pending Hardware)** |
| 05 | Top-left corner | Landscape | Combined top + left leading edges; diagonal funnel toward top-left without twisting | Verified (`test_directional_deformation_geometry`) | **Unverified (Pending Hardware)** |
| 06 | Top-right corner | Landscape | Combined top + right leading edges; diagonal funnel toward top-right without twisting | Verified (`test_directional_deformation_geometry`) | **Unverified (Pending Hardware)** |
| 07 | Bottom-left corner | Landscape | Combined bottom + left leading edges; diagonal funnel toward bottom-left without twisting | Verified (`test_directional_deformation_geometry`) | **Unverified (Pending Hardware)** |
| 08 | Bottom-right corner | Landscape | Combined bottom + right leading edges; diagonal funnel toward bottom-right without twisting | Verified (`test_directional_deformation_geometry`) | **Unverified (Pending Hardware)** |
| 09 | Bottom row | Portrait | Bottom edge leads; lower region pinches toward icon in `768x1024` bounds | Verified (`Anim26ClassifyIconPosition` + `WarpVertexUV`) | **Unverified (Pending Hardware)** |
| 10 | Top row | Portrait | Top edge leads; upper region pinches toward icon in `768x1024` bounds | Verified (`Anim26ClassifyIconPosition` + `WarpVertexUV`) | **Unverified (Pending Hardware)** |
| 11 | Left side | Portrait | Left edge leads horizontally in Portrait bounds | Verified (`Anim26ClassifyIconPosition` + `WarpVertexUV`) | **Unverified (Pending Hardware)** |
| 12 | Right side | Portrait | Right edge leads horizontally in Portrait bounds | Verified (`Anim26ClassifyIconPosition` + `WarpVertexUV`) | **Unverified (Pending Hardware)** |
| 13 | Dock icon | Portrait | Bottom Dock edge leads; pinches accurately into Portrait Dock slot | Verified (`test_transition_classification_and_origin`) | **Unverified (Pending Hardware)** |
| 14 | Folder application | Landscape | Resolves open folder/icon frame or center fallback cleanly without fabricated origin | Logic Verified (`Anim26TransitionAnalyzer`) | **Unverified (Pending Hardware)** |
| 15 | Folder application | Portrait | Resolves open folder/icon frame or center fallback cleanly in Portrait | Logic Verified (`Anim26TransitionAnalyzer`) | **Unverified (Pending Hardware)** |
| 16 | Rapid consecutive launches | Both | Generation-guarded cleanup prevents stale `meshTransform` or `sublayerTransform` | Verified (`test_quartzcore_layer_state_and_attachments`) | **Unverified (Pending Hardware)** |
| 17 | Rapid launch and dismissal | Both | Presentation-layer sampling blends mid-flight reversal cleanly without snapping | Verified (`test_quartzcore_layer_state_and_attachments`) | **Unverified (Pending Hardware)** |
| 18 | Multitasking transition (Split View / Slide Over) | Supported configurations | Dampened `splitViewTiltScale` (`0.45`); skips pure in-app resize (`3 -> 3`) | Logic Verified (`Anim26DeformationGeometry`) | **Unverified (Pending Hardware)** |

## Audit Regression Test Scenarios (`v0.4.0`)

| Scenario | Expected Behaviour & Fix Applied | Host Unit / Integration Coverage | Physical iPadOS 15.8.6 Status |
| --- | --- | --- | --- |
| Open app from Dock | Smooth unfolding, icon crossfade synced with zoom curve | Verified (`test_regression_matrix_and_benchmark`) | **Pending Hardware Verification** |
| Close app to Dock | Monotonic bottom contraction without detached icon or black void | Verified (`test_regression_matrix_and_benchmark`) | **Pending Hardware Verification** |
| Open app from Home Screen | Correct icon-origin deformation and synchronized fade-out | Verified (`test_directional_deformation_geometry`) | **Pending Hardware Verification** |
| Close app to Home Screen | Symmetric reverse restoration into originating Home icon | Verified (`test_closing_curve_and_symmetry`) | **Pending Hardware Verification** |
| Open from folder | Resolves folder icon frame continuously without snapping | Verified (`test_regression_matrix_and_benchmark`) | **Pending Hardware Verification** |
| Open from App Library | `hasValidIconFrame == NO` disables mesh cleanly (no blurred backdrop warp) | Verified (`test_regression_matrix_and_benchmark`) | **Pending Hardware Verification** |
| Multiple apps open | `4x4` mesh (`subdivisionSteps=1`), 17/9 keyframes, cached lookups | Verified (`6.55 ms` / 100 setup+cleanup cycles) | **Pending Hardware Verification** |
| Rapid app switching | `Anim26ClearStaleSwitcherAnimationsExcept` strips prior container meshes | Verified (`test_regression_matrix_and_benchmark`) | **Pending Hardware Verification** |
| Rapid opening/closing | `presentationLayer` blending + generation-guarded cleanup | Verified (`test_quartzcore_layer_state_and_attachments`) | **Pending Hardware Verification** |
| Portrait | Correct `768x1024` vertical/horizontal directional mapping | Verified (`test_regression_matrix_and_benchmark`) | **Pending Hardware Verification** |
| Landscape | Correct `1024x768` horizontal & corner funnel mapping | Verified (`test_directional_deformation_geometry`) | **Pending Hardware Verification** |
| Interrupted transition | `_cancelInProcessAnimations` clears armed state and all container layers | Verified (`test_regression_matrix_and_benchmark`) | **Pending Hardware Verification** |
| Respring | Clean SpringBoard launch with zero persistent visual artefacts | Static Mach-O + rootless bundle verified | **Pending Hardware Verification** |

## On-Device Verification Commands (Optional Diagnostics)

While testing on the physical iPad Air 2, you can inspect `[Anim26]` telemetry (`primary` direction, `mesh` support, normalized icon coordinates) via macOS **Console.app** (filtering for `Anim26`) or over SSH:

```zsh
log stream --predicate 'subsystem == "com.khushcodes.26anim"' --info --debug
```
