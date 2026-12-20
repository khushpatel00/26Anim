#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuartzCore/QuartzCore.h>
#import <assert.h>
#import <math.h>
#import <stdio.h>

#import "Anim26Config.h"
#import "Anim26DeformationGeometry.h"
#import "Anim26PositionClassifier.h"
#import "Anim26TransitionAnalyzer.h"
#import "Anim26LayerState.h"
#import "Anim26OpeningAnimator.h"
#import "Anim26ClosingAnimator.h"

static int gAssertionsRun = 0;

#define CHECK(cond) do { \
    gAssertionsRun++; \
    if (!(cond)) { \
        fprintf(stderr, "FAIL [%s:%d]: %s\n", __FILE__, __LINE__, #cond); \
        return 1; \
    } \
} while (0)

#define CHECK_NEAR(a, b, eps) CHECK(fabs((double)(a) - (double)(b)) <= (double)(eps))

static int test_config_sanitization(void) {
    Anim26Config def = Anim26DefaultConfig();
    CHECK(def.enabled == YES);
    CHECK(def.perspectiveDistance > 500.0);
    CHECK(def.openDuration > 0.2 && def.openDuration < 1.0);
    CHECK(def.closeDuration > 0.2 && def.closeDuration < 1.0);

    Anim26Config wild = def;
    wild.perspectiveDistance = 10.0;
    wild.openMaxPitchRadians = 5.0;
    wild.closeMaxYawRadians = -2.0;
    wild.openDuration = 99.0;
    wild.splitViewTiltScale = 3.0;
    Anim26Config clamped = Anim26SanitizedConfig(wild);
    CHECK(clamped.perspectiveDistance >= 400.0);
    CHECK(clamped.openMaxPitchRadians <= 0.65);
    CHECK(clamped.closeMaxYawRadians >= 0.0);
    CHECK(clamped.openDuration <= 5.0);
    CHECK(clamped.splitViewTiltScale <= 1.0);

    NSDictionary *defaultsDict = Anim26DefaultPreferencesDictionary();
    Anim26Config fromDefaults = Anim26ConfigFromDictionary(defaultsDict);
    CHECK(fromDefaults.enabled == YES);
    CHECK_NEAR(fromDefaults.speedMultiplier, 1.0, 1e-6);
    CHECK_NEAR(fromDefaults.tiltMultiplier, 1.0, 1e-6);
    CHECK_NEAR(fromDefaults.perspectiveDistance, 1050.0, 1e-6);

    Anim26Config slowHighTilt = Anim26ConfigFromDictionary(@{
        @"enabled": @YES,
        @"speedMultiplier": @0.5,
        @"tiltMultiplier": @1.5,
        @"deformationStrength": @1.4,
        @"openTiltDegrees": @12.0,
        @"closeTiltDegrees": @10.0,
        @"perspectiveDistance": @750.0,
    });
    CHECK_NEAR(slowHighTilt.openDuration, 0.56 / 0.5, 1e-6);
    CHECK_NEAR(slowHighTilt.closeDuration, 0.58 / 0.5, 1e-6);
    CHECK_NEAR(slowHighTilt.openMaxPitchRadians, (12.0 * M_PI / 180.0) * 1.5, 1e-6);
    CHECK_NEAR(slowHighTilt.deformationStrength, 1.4, 1e-6);
    CHECK_NEAR(slowHighTilt.perspectiveDistance, 750.0, 1e-6);

    Anim26Config disabledCfg = Anim26ConfigFromDictionary(@{ @"enabled": @NO });
    CHECK(disabledCfg.enabled == NO);
    return 0;
}

static int test_transition_classification_and_origin(void) {
    CHECK(Anim26ClassifyEnvironmentModes(1, 3) == Anim26TransitionDirectionOpening);
    CHECK(Anim26ClassifyEnvironmentModes(2, 3) == Anim26TransitionDirectionOpening);
    CHECK(Anim26ClassifyEnvironmentModes(3, 1) == Anim26TransitionDirectionClosing);
    CHECK(Anim26ClassifyEnvironmentModes(3, 2) == Anim26TransitionDirectionClosing);
    CHECK(Anim26ClassifyEnvironmentModes(1, 2) == Anim26TransitionDirectionNone);
    CHECK(Anim26ClassifyEnvironmentModes(3, 3) == Anim26TransitionDirectionNone);
    CHECK(Anim26ClassifyEnvironmentModes(0, 0) == Anim26TransitionDirectionNone);

    CGRect ipadLandscape = CGRectMake(0, 0, 1024, 768);
    CGRect ipadPortrait = CGRectMake(0, 0, 768, 1024);

    BOOL valid = NO;
    CGPoint fallback = Anim26NormalizedOriginForRectInBounds(CGRectZero, ipadLandscape, &valid);
    CHECK(valid == NO);
    CHECK_NEAR(fallback.x, 0.0, 1e-6);
    CHECK_NEAR(fallback.y, 0.0, 1e-6);

    // Exhaustive 8-direction + center classification checks across Landscape & Portrait
    Anim26PositionClassification pCenter = Anim26ClassifyIconPosition(CGRectMake(480, 352, 64, 64), ipadLandscape);
    CHECK(pCenter.hasValidIconFrame == YES);
    CHECK(pCenter.primaryDirection == Anim26PrimaryDirectionCenter);

    Anim26PositionClassification pBottomDock = Anim26ClassifyIconPosition(CGRectMake(480, 690, 64, 64), ipadLandscape);
    CHECK(pBottomDock.primaryDirection == Anim26PrimaryDirectionBottom);
    CHECK(pBottomDock.bottomEdgeWeight > 0.7);
    CHECK(pBottomDock.distanceFromBottom < 0.1);

    Anim26PositionClassification pTop = Anim26ClassifyIconPosition(CGRectMake(480, 40, 64, 64), ipadLandscape);
    CHECK(pTop.primaryDirection == Anim26PrimaryDirectionTop);
    CHECK(pTop.topEdgeWeight > 0.7);

    Anim26PositionClassification pLeft = Anim26ClassifyIconPosition(CGRectMake(40, 352, 64, 64), ipadLandscape);
    CHECK(pLeft.primaryDirection == Anim26PrimaryDirectionLeft);
    CHECK(pLeft.leftEdgeWeight > 0.7);

    Anim26PositionClassification pRight = Anim26ClassifyIconPosition(CGRectMake(920, 352, 64, 64), ipadLandscape);
    CHECK(pRight.primaryDirection == Anim26PrimaryDirectionRight);
    CHECK(pRight.rightEdgeWeight > 0.7);

    Anim26PositionClassification pTL = Anim26ClassifyIconPosition(CGRectMake(40, 40, 64, 64), ipadLandscape);
    CHECK(pTL.primaryDirection == Anim26PrimaryDirectionTopLeft);
    CHECK(pTL.leftEdgeWeight > 0.7 && pTL.topEdgeWeight > 0.7);

    Anim26PositionClassification pTR = Anim26ClassifyIconPosition(CGRectMake(920, 40, 64, 64), ipadLandscape);
    CHECK(pTR.primaryDirection == Anim26PrimaryDirectionTopRight);
    CHECK(pTR.rightEdgeWeight > 0.7 && pTR.topEdgeWeight > 0.7);

    Anim26PositionClassification pBL = Anim26ClassifyIconPosition(CGRectMake(40, 670, 64, 64), ipadLandscape);
    CHECK(pBL.primaryDirection == Anim26PrimaryDirectionBottomLeft);
    CHECK(pBL.leftEdgeWeight > 0.7 && pBL.bottomEdgeWeight > 0.7);

    Anim26PositionClassification pBR = Anim26ClassifyIconPosition(CGRectMake(920, 670, 64, 64), ipadLandscape);
    CHECK(pBR.primaryDirection == Anim26PrimaryDirectionBottomRight);
    CHECK(pBR.rightEdgeWeight > 0.7 && pBR.bottomEdgeWeight > 0.7);

    // Dock bottom-right icon in Portrait
    CGPoint dockRight = Anim26NormalizedOriginForRectInBounds(CGRectMake(680, 920, 64, 64), ipadPortrait, &valid);
    CHECK(valid == YES);
    CHECK(dockRight.x > 0.5);
    CHECK(dockRight.y > 0.7);
    return 0;
}

static int test_opening_curve_and_targets(void) {
    Anim26Config cfg = Anim26DefaultConfig();
    CGRect bounds = CGRectMake(0, 0, 1024, 768);
    Anim26PositionClassification pLeftDock = Anim26ClassifyIconPosition(CGRectMake(70, 690, 64, 64), bounds);
    Anim26PositionClassification pRightDock = Anim26ClassifyIconPosition(CGRectMake(890, 690, 64, 64), bounds);
    Anim26TransitionDescriptor leftDock = {
        .direction = Anim26TransitionDirectionOpening,
        .position = pLeftDock,
        .normalizedOrigin = pLeftDock.centerDisplacement,
        .isFromSwitcher = NO,
        .isSplitOrMultiApp = NO,
        .hasValidIconFrame = YES,
    };
    Anim26TransitionDescriptor rightDock = leftDock;
    rightDock.position = pRightDock;
    rightDock.normalizedOrigin = pRightDock.centerDisplacement;

    Anim26OpeningTargets tL = [Anim26OpeningAnimator targetsForDescriptor:leftDock config:cfg];
    Anim26OpeningTargets tR = [Anim26OpeningAnimator targetsForDescriptor:rightDock config:cfg];
    CHECK_NEAR(tL.targetPeakPitchX, tR.targetPeakPitchX, 1e-6);
    CHECK_NEAR(tL.targetPeakYawY, -tR.targetPeakYawY, 1e-6);
    CHECK(tL.targetPeakYawY > 0.0);
    CHECK(tL.targetPeakPitchX > 0.0);

    Anim26TransitionDescriptor splitDesc = leftDock;
    splitDesc.isSplitOrMultiApp = YES;
    Anim26OpeningTargets tSplit = [Anim26OpeningAnimator targetsForDescriptor:splitDesc config:cfg];
    CHECK(fabs(tSplit.targetPeakPitchX) < fabs(tL.targetPeakPitchX));

    // Curve properties: starts at startValue, peaks smoothly, ends at exact 0.0
    CGFloat startVal = 0.03;
    CGFloat peakVal = tL.targetPeakPitchX;
    CHECK_NEAR([Anim26OpeningAnimator evaluateOpeningCurveAtProgress:0.0 startValue:startVal peakValue:peakVal], startVal, 1e-6);
    CHECK_NEAR([Anim26OpeningAnimator evaluateOpeningCurveAtProgress:1.0 startValue:startVal peakValue:peakVal], 0.0, 1e-9);
    CHECK_NEAR([Anim26OpeningAnimator evaluateScalePulseAtProgress:0.0 peakBoost:0.02], 0.0, 1e-9);
    CHECK_NEAR([Anim26OpeningAnimator evaluateScalePulseAtProgress:1.0 peakBoost:0.02], 0.0, 1e-9);

    CGFloat prev = startVal;
    for (int i = 1; i <= 32; i++) {
        CGFloat t = (CGFloat)i / 32.0;
        CGFloat v = [Anim26OpeningAnimator evaluateOpeningCurveAtProgress:t startValue:startVal peakValue:peakVal];
        CHECK(!isnan(v) && !isinf(v));
        CHECK(fabs(v - prev) < 0.06); // smooth step-to-step change
        prev = v;
    }
    CHECK_NEAR(prev, 0.0, 1e-9);
    return 0;
}

static int test_closing_curve_and_symmetry(void) {
    Anim26Config cfg = Anim26DefaultConfig();
    CGRect bounds = CGRectMake(0, 0, 1024, 768);
    Anim26PositionClassification pLeftDock = Anim26ClassifyIconPosition(CGRectMake(110, 670, 64, 64), bounds);
    Anim26TransitionDescriptor desc = {
        .direction = Anim26TransitionDirectionClosing,
        .position = pLeftDock,
        .normalizedOrigin = pLeftDock.centerDisplacement,
        .isFromSwitcher = NO,
        .isSplitOrMultiApp = NO,
        .hasValidIconFrame = YES,
    };

    Anim26ClosingTargets closeTargets = [Anim26ClosingAnimator targetsForDescriptor:desc config:cfg];
    Anim26OpeningTargets openTargets = [Anim26OpeningAnimator targetsForDescriptor:desc config:cfg];

    // Same spatial sign axes for intuitive open/close visual symmetry
    CHECK((closeTargets.targetPeakPitchX > 0) == (openTargets.targetPeakPitchX > 0));
    CHECK((closeTargets.targetPeakYawY > 0) == (openTargets.targetPeakYawY > 0));
    CHECK(closeTargets.targetPeakZOffset < 0.0);
    CHECK(closeTargets.targetPeakScaleDip < 0.0);

    // Mid-flight interruption continuity: startValue = -0.09 -> smoothly sweeps to peak and settles at 0.0
    CGFloat interruptedStart = -0.09;
    CHECK_NEAR([Anim26ClosingAnimator evaluateClosingCurveAtProgress:0.0 startValue:interruptedStart peakValue:closeTargets.targetPeakPitchX], interruptedStart, 1e-6);
    CHECK_NEAR([Anim26ClosingAnimator evaluateClosingCurveAtProgress:1.0 startValue:interruptedStart peakValue:closeTargets.targetPeakPitchX], 0.0, 1e-9);
    CHECK_NEAR([Anim26ClosingAnimator evaluateScaleDipAtProgress:0.0 peakDip:closeTargets.targetPeakScaleDip], 0.0, 1e-9);
    CHECK_NEAR([Anim26ClosingAnimator evaluateScaleDipAtProgress:1.0 peakDip:closeTargets.targetPeakScaleDip], 0.0, 1e-9);
    return 0;
}

static int test_quartzcore_layer_state_and_attachments(void) {
    CALayer *parent = [CALayer layer];
    CALayer *pageLayer = [CALayer layer];
    [parent addSublayer:pageLayer];

    CATransform3D originalParent = CATransform3DMakeTranslation(10.0, 20.0, 0.0);
    parent.sublayerTransform = originalParent;

    Anim26Config cfg = Anim26DefaultConfig();
    CGRect bounds = CGRectMake(0, 0, 1024, 768);
    pageLayer.bounds = bounds;
    Anim26PositionClassification pRightDock = Anim26ClassifyIconPosition(CGRectMake(790, 680, 64, 64), bounds);
    Anim26TransitionDescriptor openDesc = {
        .direction = Anim26TransitionDirectionOpening,
        .position = pRightDock,
        .normalizedOrigin = pRightDock.centerDisplacement,
        .isFromSwitcher = NO,
        .isSplitOrMultiApp = NO,
        .hasValidIconFrame = YES,
    };

    [Anim26OpeningAnimator animateOpeningForLayer:pageLayer descriptor:openDesc config:cfg];
    CHECK(fabs(parent.sublayerTransform.m34 - (-1.0 / cfg.perspectiveDistance)) < 1e-6);
    CHECK([pageLayer animationForKey:kAnim26PitchAnimationKey] != nil);
    CHECK([pageLayer animationForKey:kAnim26YawAnimationKey] != nil);
    CHECK([pageLayer animationForKey:kAnim26ZOffsetAnimationKey] != nil);
    CHECK([pageLayer animationForKey:kAnim26ScaleXAnimationKey] != nil);
    CHECK([pageLayer animationForKey:kAnim26ScaleYAnimationKey] != nil);
    CHECK([pageLayer animationForKey:kAnim26TranslateXAnimationKey] != nil);
    CHECK([pageLayer animationForKey:kAnim26TranslateYAnimationKey] != nil);
    CHECK([pageLayer animationForKey:kAnim26MeshAnimationKey] != nil);

    CAKeyframeAnimation *pitch = (CAKeyframeAnimation *)[pageLayer animationForKey:kAnim26PitchAnimationKey];
    CHECK(pitch.additive == YES);
    CHECK_NEAR([pitch.values.lastObject doubleValue], 0.0, 1e-9);

    CAKeyframeAnimation *meshAnim = (CAKeyframeAnimation *)[pageLayer animationForKey:kAnim26MeshAnimationKey];
    CHECK(meshAnim.additive == NO);
    CHECK(meshAnim.values.count == 9);
    CHECK([[meshAnim.values.firstObject valueForKey:@"subdivisionSteps"] intValue] == 1);

    // Reverse immediately to Closing
    Anim26TransitionDescriptor closeDesc = openDesc;
    closeDesc.direction = Anim26TransitionDirectionClosing;
    [Anim26ClosingAnimator animateClosingForLayer:pageLayer descriptor:closeDesc config:cfg];
    CHECK(fabs(parent.sublayerTransform.m34 - (-1.0 / cfg.perspectiveDistance)) < 1e-6);
    CHECK([pageLayer animationForKey:kAnim26PitchAnimationKey] != nil);
    CHECK([pageLayer animationForKey:kAnim26MeshAnimationKey] != nil);
    CAKeyframeAnimation *closePitch = (CAKeyframeAnimation *)[pageLayer animationForKey:kAnim26PitchAnimationKey];
    CHECK_NEAR([closePitch.values.lastObject doubleValue], 0.0, 1e-9);

    // Cleanup restores exact original parent sublayerTransform and clears meshTransform
    Anim26ClearAnimationsAndPerspectiveForLayer(pageLayer);
    CHECK([pageLayer animationForKey:kAnim26PitchAnimationKey] == nil);
    CHECK([pageLayer animationForKey:kAnim26MeshAnimationKey] == nil);
    CHECK([pageLayer valueForKey:@"meshTransform"] == nil);
    CHECK(CATransform3DEqualToTransform(parent.sublayerTransform, originalParent));

    // Fallback transition without valid icon frame must NOT attach CAMeshTransform (avoids backdrop warp)
    Anim26TransitionDescriptor fallbackDesc = openDesc;
    fallbackDesc.hasValidIconFrame = NO;
    fallbackDesc.position = Anim26ClassifyIconPosition(CGRectZero, CGRectZero);
    [Anim26OpeningAnimator animateOpeningForLayer:pageLayer descriptor:fallbackDesc config:cfg];
    CHECK([pageLayer animationForKey:kAnim26MeshAnimationKey] == nil);
    CHECK([pageLayer animationForKey:kAnim26ScaleXAnimationKey] != nil);
    Anim26ClearAnimationsAndPerspectiveForLayer(pageLayer);

    // Verify rotation sign extraction matches QuartzCore CATransform3DMakeRotation
    CALayer *rotLayer = [CALayer layer];
    CATransform3D rx = CATransform3DMakeRotation(0.12, 1.0, 0.0, 0.0);
    CATransform3D ry = CATransform3DMakeRotation(-0.08, 0.0, 1.0, 0.0);
    rotLayer.transform = CATransform3DConcat(rx, ry);
    // In unit test without presentation tree, verify matrix entries directly via presentationLayer fallback nil check
    Anim26PresentationSample emptySample = Anim26SamplePresentationState(rotLayer);
    CHECK_NEAR(emptySample.pitchX, 0.0, 1e-6);
    CHECK_NEAR(atan2(rx.m23, rx.m33), 0.12, 1e-6);
    CHECK_NEAR(atan2(-ry.m13, ry.m33), -0.08, 1e-6);
    return 0;
}

static int test_directional_deformation_geometry(void) {
    CHECK(Anim26SupportsMeshTransform() == YES);
    CGRect landscape = CGRectMake(0, 0, 1024, 768);
    CGRect iconRects[9] = {
        CGRectMake(480, 352, 64, 64),  // Center
        CGRectMake(480, 690, 64, 64),  // Bottom Dock
        CGRectMake(480, 40, 64, 64),   // Top
        CGRectMake(40, 352, 64, 64),   // Left
        CGRectMake(920, 352, 64, 64),  // Right
        CGRectMake(40, 40, 64, 64),    // TL
        CGRectMake(920, 40, 64, 64),   // TR
        CGRectMake(40, 670, 64, 64),   // BL
        CGRectMake(920, 670, 64, 64),  // BR
    };

    for (int idx = 0; idx < 9; idx++) {
        Anim26PositionClassification pos = Anim26ClassifyIconPosition(iconRects[idx], landscape);
        // Check all 25 vertices (4x4 grid) stay inside [0, 1]^2 and every quad has positive signed area (no folding).
        CGPoint grid[5][5];
        for (int r = 0; r <= 4; r++) {
            for (int c = 0; c <= 4; c++) {
                CGPoint p = Anim26WarpVertexUV(CGPointMake(c / 4.0, r / 4.0), pos, 1.0);
                CHECK(p.x >= -1e-6 && p.x <= 1.0 + 1e-6);
                CHECK(p.y >= -1e-6 && p.y <= 1.0 + 1e-6);
                grid[r][c] = p;
            }
        }
        for (int r = 0; r < 4; r++) {
            for (int c = 0; c < 4; c++) {
                CGPoint a = grid[r][c];
                CGPoint b = grid[r][c + 1];
                CGPoint d = grid[r + 1][c];
                CGFloat cross = (b.x - a.x) * (d.y - a.y) - (b.y - a.y) * (d.x - a.x);
                CHECK(cross > 1e-5);
            }
        }
        id mesh = Anim26CreateMeshTransform(pos, 1.0);
        CHECK(mesh != nil);
        CHECK([[mesh valueForKey:@"subdivisionSteps"] intValue] == 1);
    }

    // Verify leading-edge narrowing for Bottom, Top, Left, Right (clean 28-30% taper, no extreme bowl):
    Anim26PositionClassification pBot = Anim26ClassifyIconPosition(iconRects[1], landscape);
    CGFloat topWidthBot = Anim26WarpVertexUV(CGPointMake(1, 0), pBot, 1.0).x - Anim26WarpVertexUV(CGPointMake(0, 0), pBot, 1.0).x;
    CGFloat botWidthBot = Anim26WarpVertexUV(CGPointMake(1, 1), pBot, 1.0).x - Anim26WarpVertexUV(CGPointMake(0, 1), pBot, 1.0).x;
    CHECK(botWidthBot < topWidthBot * 0.80);

    Anim26PositionClassification pTop = Anim26ClassifyIconPosition(iconRects[2], landscape);
    CGFloat topWidthTop = Anim26WarpVertexUV(CGPointMake(1, 0), pTop, 1.0).x - Anim26WarpVertexUV(CGPointMake(0, 0), pTop, 1.0).x;
    CGFloat botWidthTop = Anim26WarpVertexUV(CGPointMake(1, 1), pTop, 1.0).x - Anim26WarpVertexUV(CGPointMake(0, 1), pTop, 1.0).x;
    CHECK(topWidthTop < botWidthTop * 0.80);

    Anim26PositionClassification pLeft = Anim26ClassifyIconPosition(iconRects[3], landscape);
    CGFloat leftH = Anim26WarpVertexUV(CGPointMake(0, 1), pLeft, 1.0).y - Anim26WarpVertexUV(CGPointMake(0, 0), pLeft, 1.0).y;
    CGFloat rightH = Anim26WarpVertexUV(CGPointMake(1, 1), pLeft, 1.0).y - Anim26WarpVertexUV(CGPointMake(1, 0), pLeft, 1.0).y;
    CHECK(leftH < rightH * 0.80);

    Anim26PositionClassification pRight = Anim26ClassifyIconPosition(iconRects[4], landscape);
    CGFloat leftHR = Anim26WarpVertexUV(CGPointMake(0, 1), pRight, 1.0).y - Anim26WarpVertexUV(CGPointMake(0, 0), pRight, 1.0).y;
    CGFloat rightHR = Anim26WarpVertexUV(CGPointMake(1, 1), pRight, 1.0).y - Anim26WarpVertexUV(CGPointMake(1, 0), pRight, 1.0).y;
    CHECK(rightHR < leftHR * 0.80);

    // Check complementary non-uniform scale & directional translation:
    Anim26Config cfg = Anim26DefaultConfig();
    Anim26TransitionDescriptor dLeft = {
        .direction = Anim26TransitionDirectionClosing,
        .position = pLeft,
        .normalizedOrigin = pLeft.centerDisplacement,
        .hasValidIconFrame = YES,
    };
    Anim26GeometryFrame fLeft = Anim26EvaluateGeometryFrame(1.0, dLeft, cfg, landscape.size, YES);
    CHECK(fLeft.translateX < -10.0);
    CHECK(fLeft.scaleDeltaY < fLeft.scaleDeltaX);

    Anim26TransitionDescriptor dBot = dLeft;
    dBot.position = pBot;
    dBot.normalizedOrigin = pBot.centerDisplacement;
    Anim26GeometryFrame fBot = Anim26EvaluateGeometryFrame(1.0, dBot, cfg, landscape.size, YES);
    CHECK(fBot.translateY > 10.0);
    CHECK(fBot.scaleDeltaX < fBot.scaleDeltaY);
    return 0;
}

static int test_regression_matrix_and_benchmark(void) {
    Anim26Config cfg = Anim26DefaultConfig();
    CGRect portraitBounds = CGRectMake(0, 0, 768.0, 1024.0);
    CGRect landscapeBounds = CGRectMake(0, 0, 1024.0, 768.0);

    // 1. Portrait Dock & Home Screen icon origins (open + reverse close symmetry)
    CGRect portraitDock = CGRectMake(354.0, 934.0, 60.0, 60.0);
    Anim26PositionClassification pDock = Anim26ClassifyIconPosition(portraitDock, portraitBounds);
    Anim26TransitionDescriptor dDock = {
        .direction = Anim26TransitionDirectionOpening,
        .position = pDock,
        .normalizedOrigin = pDock.centerDisplacement,
        .hasValidIconFrame = YES,
    };
    Anim26GeometryFrame fDockOpen = Anim26EvaluateGeometryFrame(1.0, dDock, cfg, portraitBounds.size, NO);
    dDock.direction = Anim26TransitionDirectionClosing;
    Anim26GeometryFrame fDockClose = Anim26EvaluateGeometryFrame(1.0, dDock, cfg, portraitBounds.size, YES);
    CHECK(fDockClose.translateY > 20.0);
    CHECK(fabs(fDockOpen.pitchX) > 1e-4 && fabs(fDockClose.pitchX) > 1e-4);

    // 2. Landscape left/right/folder origins
    CGRect landscapeFolderApp = CGRectMake(120.0, 354.0, 60.0, 60.0);
    Anim26PositionClassification pFolder = Anim26ClassifyIconPosition(landscapeFolderApp, landscapeBounds);
    CHECK(pFolder.primaryDirection == Anim26PrimaryDirectionLeft || pFolder.primaryDirection == Anim26PrimaryDirectionTopLeft || pFolder.primaryDirection == Anim26PrimaryDirectionBottomLeft);

    // 3. App Library / spotlight unavailable icon fallback: never attach CAMeshTransform
    CALayer *parent = [CALayer layer];
    parent.bounds = landscapeBounds;
    CALayer *appA = [CALayer layer];
    appA.bounds = landscapeBounds;
    CALayer *appB = [CALayer layer];
    appB.bounds = landscapeBounds;
    [parent addSublayer:appA];
    [parent addSublayer:appB];

    Anim26TransitionDescriptor fallbackDesc = {
        .direction = Anim26TransitionDirectionOpening,
        .position = Anim26ClassifyIconPosition(CGRectZero, landscapeBounds),
        .normalizedOrigin = CGPointZero,
        .hasValidIconFrame = NO,
    };
    [Anim26OpeningAnimator animateOpeningForLayer:appA descriptor:fallbackDesc config:cfg];
    CHECK([appA animationForKey:kAnim26PitchAnimationKey] != nil);
    CHECK([appA animationForKey:kAnim26MeshAnimationKey] == nil);
    CHECK(fabs(parent.sublayerTransform.m34) > 1e-6);

    // 4. Rapid switch & interrupted animation cleanup across layers
    Anim26ClearAnimationsAndPerspectiveForLayer(appA);
    CHECK([appA animationForKey:kAnim26PitchAnimationKey] == nil);
    CHECK([appA animationForKey:kAnim26ScaleXAnimationKey] == nil);
    CHECK(CATransform3DIsIdentity(parent.sublayerTransform));

    [Anim26ClosingAnimator animateClosingForLayer:appB descriptor:dDock config:cfg];
    CHECK([appB animationForKey:kAnim26MeshAnimationKey] != nil);
    Anim26ClearAnimationsAndPerspectiveForLayer(appB);
    CHECK([appB animationForKey:kAnim26MeshAnimationKey] == nil);
    CHECK(CATransform3DIsIdentity(parent.sublayerTransform));

    // 5. Keyframe setup benchmark (100 full closing animations with 4x4 mesh)
    const int iterations = 100;
    CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent();
    for (int i = 0; i < iterations; i++) {
        [Anim26ClosingAnimator animateClosingForLayer:appB descriptor:dDock config:cfg];
        Anim26ClearAnimationsAndPerspectiveForLayer(appB);
    }
    CFAbsoluteTime elapsedMs = (CFAbsoluteTimeGetCurrent() - t0) * 1000.0;
    CHECK(elapsedMs >= 0.0 && elapsedMs < 5000.0);
    printf("BENCHMARK: %d full 4x4 closing setup+cleanup cycles in %.2f ms (%.3f ms/transition)\n",
           iterations, elapsedMs, elapsedMs / iterations);
    return 0;
}

static int test_icon_reveal_timing_slider(void) {
    // Verify config defaults and bounds clamping [0.0, 1.0]
    Anim26Config def = Anim26DefaultConfig();
    CHECK_NEAR(def.iconRevealTiming, 0.72, 1e-6);

    Anim26Config tooLow = Anim26ConfigFromDictionary(@{ @"iconRevealTiming": @(-0.5) });
    CHECK_NEAR(tooLow.iconRevealTiming, 0.0, 1e-6);

    Anim26Config tooHigh = Anim26ConfigFromDictionary(@{ @"iconRevealTiming": @(2.0) });
    CHECK_NEAR(tooHigh.iconRevealTiming, 1.0, 1e-6);

    // Closing: Start (0.0) morphs early, Midway (0.5) morphs near center, End (1.0) holds off until t >= 0.74
    NSArray<NSNumber *> *closeStart = Anim26BuildIconRevealOpacityValues(YES, 0.0, 16);
    NSArray<NSNumber *> *closeMid = Anim26BuildIconRevealOpacityValues(YES, 0.5, 16);
    NSArray<NSNumber *> *closeEnd = Anim26BuildIconRevealOpacityValues(YES, 1.0, 16);
    CHECK(closeStart.count == 17 && closeMid.count == 17 && closeEnd.count == 17);
    CHECK([closeStart[0] doubleValue] > 0.1);
    CHECK([closeStart[4] doubleValue] >= 0.99);     // icon complete by t=0.25
    CHECK_NEAR([closeMid[4] doubleValue], 0.0, 1e-6); // hidden at t=0.25
    CHECK([closeMid[8] doubleValue] > 0.4 && [closeMid[10] doubleValue] >= 0.99); // midway morph
    CHECK_NEAR([closeEnd[8] doubleValue], 0.0, 1e-6);  // hidden at t=0.50
    CHECK_NEAR([closeEnd[11] doubleValue], 0.0, 1e-6); // still hidden at t=0.6875
    CHECK_NEAR([closeEnd[16] doubleValue], 1.0, 1e-6); // finishes clean at 1.0

    // Complementary page-to-icon dissolve on closing & opening
    NSArray<NSNumber *> *closePageMid = Anim26BuildPageDissolveOpacityValues(YES, 0.5, 16);
    CHECK(closePageMid.count == 17);
    CHECK_NEAR([closePageMid[0] doubleValue], 1.0, 1e-6);
    CHECK_NEAR([closePageMid[16] doubleValue], 0.0, 1e-6);
    for (NSUInteger i = 0; i <= 16; i++) {
        // Total perceived opacity remains >= 0.95 throughout the dissolve (no dark gap)
        CHECK([closePageMid[i] doubleValue] + [closeMid[i] doubleValue] >= 0.95);
    }

    // Opening: End (1.0) transitions icon -> app quickly (t <= 0.22), Start (0.0) keeps icon longer
    NSArray<NSNumber *> *openStart = Anim26BuildIconRevealOpacityValues(NO, 0.0, 16);
    NSArray<NSNumber *> *openEnd = Anim26BuildIconRevealOpacityValues(NO, 1.0, 16);
    NSArray<NSNumber *> *openPageEnd = Anim26BuildPageDissolveOpacityValues(NO, 1.0, 16);
    CHECK_NEAR([openEnd[0] doubleValue], 1.0, 1e-6);
    CHECK_NEAR([openEnd[4] doubleValue], 0.0, 1e-6);     // icon cleared by t=0.25
    CHECK_NEAR([openPageEnd[0] doubleValue], 0.0, 1e-6); // app blooms from icon
    CHECK_NEAR([openPageEnd[4] doubleValue], 1.0, 1e-6); // full app by t=0.25
    CHECK([openStart[8] doubleValue] > 0.9);             // icon still visible midway when set to 0.0
    CHECK_NEAR([openEnd[16] doubleValue], 0.0, 1e-6);    // icon ends clean at 0.0

    // Dual-layer unified spatial transforms + cross-dissolve attachments & cleanup
    CALayer *containerLayer = [CALayer layer];
    containerLayer.bounds = CGRectMake(0, 0, 1024.0, 768.0);
    CALayer *pageLayer = [CALayer layer];
    pageLayer.bounds = containerLayer.bounds;
    CALayer *overlayLayer = [CALayer layer];
    overlayLayer.bounds = CGRectMake(0, 0, 120.0, 120.0);
    CALayer *iconLayer = [CALayer layer];
    [containerLayer addSublayer:pageLayer];
    [containerLayer addSublayer:overlayLayer];
    [overlayLayer addSublayer:iconLayer];

    Anim26PositionClassification pDock = Anim26ClassifyIconPosition(CGRectMake(480, 690, 64, 64), containerLayer.bounds);
    Anim26TransitionDescriptor desc = {
        .direction = Anim26TransitionDirectionClosing,
        .position = pDock,
        .normalizedOrigin = pDock.centerDisplacement,
        .hasValidIconFrame = YES,
    };
    Anim26ApplySampledDeformationToLayerWithReferenceSize(
        overlayLayer, pageLayer.bounds.size, desc, def, 0.58, YES,
        ^CGFloat(CGFloat t) { return [Anim26ClosingAnimator evaluateClosingCurveAtProgress:t startValue:0.0 peakValue:1.0]; });
    CHECK([overlayLayer animationForKey:kAnim26PitchAnimationKey] != nil);
    CHECK([overlayLayer animationForKey:kAnim26MeshAnimationKey] != nil);
    CHECK(fabs(containerLayer.sublayerTransform.m34) > 1e-6);

    Anim26ApplyIconRevealOpacityToLayer(iconLayer, YES, 0.58, 0.72);
    Anim26ApplyPageDissolveOpacityToLayer(pageLayer, YES, 0.58, 0.72);
    CHECK([iconLayer animationForKey:kAnim26IconOpacityAnimationKey] != nil);
    CAAnimation *pageFade = [pageLayer animationForKey:kAnim26PageOpacityAnimationKey];
    CHECK(pageFade != nil && pageFade.removedOnCompletion == NO);

    Anim26ClearIconRevealOpacityFromLayer(iconLayer);
    Anim26ClearAnimationsAndPerspectiveForLayer(overlayLayer);
    Anim26ClearAnimationsAndPerspectiveForLayer(pageLayer);
    CHECK([iconLayer animationForKey:kAnim26IconOpacityAnimationKey] == nil);
    CHECK([overlayLayer animationForKey:kAnim26PitchAnimationKey] == nil);
    CHECK([pageLayer animationForKey:kAnim26PageOpacityAnimationKey] == nil);
    CHECK(CATransform3DIsIdentity(containerLayer.sublayerTransform));
    return 0;
}

static int test_home_up_presets_and_controls(void) {
    Anim26Config def = Anim26DefaultConfig();
    CHECK_NEAR(def.springDampingMultiplier, 1.0, 1e-6);
    CHECK(def.unifiedIconMorph == YES);
    CHECK_NEAR(def.homeScreenScale, 0.90, 1e-6);
    CHECK_NEAR(def.wallpaperScale, 1.10, 1e-6);
    CHECK_NEAR(def.homeScreenBlur, 1.00, 1e-6);

    // Clamping of Home Up background & damping sliders
    Anim26Config extremes = Anim26ConfigFromDictionary(@{
        @"springDampingMultiplier": @0.10,
        @"unifiedIconMorph": @NO,
        @"homeScreenScale": @0.20,
        @"wallpaperScale": @2.00,
        @"homeScreenBlur": @(-1.0),
    });
    CHECK_NEAR(extremes.springDampingMultiplier, 0.50, 1e-6);
    CHECK(extremes.unifiedIconMorph == NO);
    CHECK_NEAR(extremes.homeScreenScale, 0.75, 1e-6);
    CHECK_NEAR(extremes.wallpaperScale, 1.25, 1e-6);
    CHECK_NEAR(extremes.homeScreenBlur, 0.0, 1e-6);

    // Presets produce distinct validated configurations
    Anim26Config classic = Anim26ConfigFromDictionary(Anim26PresetDictionary(@"classic"));
    Anim26Config ipados26 = Anim26ConfigFromDictionary(Anim26PresetDictionary(@"ipados26"));
    Anim26Config bouncy = Anim26ConfigFromDictionary(Anim26PresetDictionary(@"bouncy"));
    Anim26Config snappy = Anim26ConfigFromDictionary(Anim26PresetDictionary(@"snappy"));
    CHECK(classic.deformationStrength < ipados26.deformationStrength);
    CHECK(bouncy.springDampingMultiplier < ipados26.springDampingMultiplier);
    CHECK(snappy.speedMultiplier > ipados26.speedMultiplier);
    CHECK(snappy.openDuration < bouncy.openDuration);

    // Every slider in Root.plist must match Anim26DefaultPreferencesDictionary and enable live continuous updates
    NSDictionary *rootPlist = [NSDictionary dictionaryWithContentsOfFile:@"anim26prefs/Resources/Root.plist"];
    CHECK(rootPlist != nil);
    NSArray *items = rootPlist[@"items"];
    CHECK(items.count > 10);
    NSDictionary *defaultsMap = Anim26DefaultPreferencesDictionary();
    int sliderCount = 0;
    for (NSDictionary *item in items) {
        if ([item[@"cell"] isEqualToString:@"PSSliderCell"]) {
            sliderCount++;
            CHECK([item[@"isContinuous"] boolValue] == YES);
            NSString *key = item[@"key"];
            CHECK(key.length > 0 && defaultsMap[key] != nil);
        }
    }
    CHECK(sliderCount >= 14);
    return 0;
}

int main(void) {
    @autoreleasepool {
        if (test_config_sanitization() != 0) return 1;
        if (test_transition_classification_and_origin() != 0) return 1;
        if (test_opening_curve_and_targets() != 0) return 1;
        if (test_closing_curve_and_symmetry() != 0) return 1;
        if (test_quartzcore_layer_state_and_attachments() != 0) return 1;
        if (test_directional_deformation_geometry() != 0) return 1;
        if (test_regression_matrix_and_benchmark() != 0) return 1;
        if (test_icon_reveal_timing_slider() != 0) return 1;
        if (test_home_up_presets_and_controls() != 0) return 1;
        printf("PASS: All %d unit assertions passed.\n", gAssertionsRun);
    }
    return 0;
}
