#import "Anim26ClosingAnimator.h"
#import "Anim26LayerState.h"
#import <math.h>

static const NSUInteger kAnim26CloseSampleCount = 32;

@implementation Anim26ClosingAnimator

+ (Anim26ClosingTargets)targetsForDescriptor:(Anim26TransitionDescriptor)descriptor
                                      config:(Anim26Config)config {
    Anim26ClosingTargets targets;
    memset(&targets, 0, sizeof(targets));

    CGFloat dx = descriptor.normalizedOrigin.x;
    CGFloat dy = descriptor.normalizedOrigin.y;
    CGFloat multiAppFactor = descriptor.isSplitOrMultiApp ? config.splitViewTiltScale : 1.0;
    CGFloat switcherFactor = descriptor.isFromSwitcher ? 0.68 : 1.0;
    CGFloat factor = multiAppFactor * switcherFactor;

    CGFloat pitch = (config.closeBasePitchRadians * (dy >= -0.15 ? 1.0 : -0.6)) +
                    (dy * config.closeMaxPitchRadians);
    CGFloat yaw = -dx * config.closeMaxYawRadians;

    targets.targetPeakPitchX = pitch * factor;
    targets.targetPeakYawY = yaw * factor;
    targets.targetPeakZOffset = config.closeZDepthOffset * factor;
    targets.targetPeakScaleDip = -0.016 * factor;
    targets.duration = config.closeDuration;

    return targets;
}

+ (CGFloat)evaluateClosingCurveAtProgress:(CGFloat)t
                               startValue:(CGFloat)startValue
                                peakValue:(CGFloat)peakValue {
    if (t <= 0.0) return startValue;
    if (t >= 1.0) return 0.0;

    const CGFloat peakProgress = 0.42;
    if (t < peakProgress) {
        CGFloat u = t / peakProgress;
        return startValue + (peakValue - startValue) * Anim26SmoothStep(u);
    }

    CGFloat u = (t - peakProgress) / (1.0 - peakProgress);
    return peakValue * (1.0 - Anim26SmootherStep(u));
}

+ (CGFloat)evaluateScaleDipAtProgress:(CGFloat)t peakDip:(CGFloat)peakDip {
    if (t <= 0.0 || t >= 1.0 || fabs(peakDip) < 1e-6) return 0.0;
    return peakDip * sin((CGFloat)M_PI * pow(t, 0.85));
}

+ (void)animateClosingForLayer:(CALayer *)pageLayer
                    descriptor:(Anim26TransitionDescriptor)descriptor
                        config:(Anim26Config)config {
    if (!pageLayer || !config.enabled) return;

    Anim26PresentationSample sample = Anim26SamplePresentationState(pageLayer);
    Anim26ClosingTargets targets = [self targetsForDescriptor:descriptor config:config];

    CGFloat startPitch = (fabs(sample.pitchX) > 1e-4) ? sample.pitchX : 0.0;
    CGFloat startYaw = (fabs(sample.yawY) > 1e-4) ? sample.yawY : 0.0;
    CGFloat startZ = (fabs(sample.zOffset) > 0.1) ? sample.zOffset : 0.0;

    NSMutableArray<NSNumber *> *pitchValues = [NSMutableArray arrayWithCapacity:kAnim26CloseSampleCount + 1];
    NSMutableArray<NSNumber *> *yawValues = [NSMutableArray arrayWithCapacity:kAnim26CloseSampleCount + 1];
    NSMutableArray<NSNumber *> *zValues = [NSMutableArray arrayWithCapacity:kAnim26CloseSampleCount + 1];
    NSMutableArray<NSNumber *> *scaleValues = [NSMutableArray arrayWithCapacity:kAnim26CloseSampleCount + 1];

    for (NSUInteger i = 0; i <= kAnim26CloseSampleCount; i++) {
        CGFloat t = (CGFloat)i / (CGFloat)kAnim26CloseSampleCount;
        [pitchValues addObject:@([self evaluateClosingCurveAtProgress:t startValue:startPitch peakValue:targets.targetPeakPitchX])];
        [yawValues addObject:@([self evaluateClosingCurveAtProgress:t startValue:startYaw peakValue:targets.targetPeakYawY])];
        [zValues addObject:@([self evaluateClosingCurveAtProgress:t startValue:startZ peakValue:targets.targetPeakZOffset])];
        [scaleValues addObject:@([self evaluateScaleDipAtProgress:t peakDip:targets.targetPeakScaleDip])];
    }

    Anim26AttachAnimationsToLayer(
        pageLayer,
        config.perspectiveDistance,
        Anim26BuildAdditiveKeyframeAnimation(@"transform.rotation.x", targets.duration, pitchValues),
        Anim26BuildAdditiveKeyframeAnimation(@"transform.rotation.y", targets.duration, yawValues),
        Anim26BuildAdditiveKeyframeAnimation(@"transform.translation.z", targets.duration, zValues),
        Anim26BuildAdditiveKeyframeAnimation(@"transform.scale", targets.duration, scaleValues));
}

#if TARGET_OS_IPHONE
+ (void)animateClosingForPageView:(UIView *)pageView
                       descriptor:(Anim26TransitionDescriptor)descriptor
                           config:(Anim26Config)config {
    if (!pageView) return;
    [self animateClosingForLayer:pageView.layer descriptor:descriptor config:config];
}
#endif

@end
