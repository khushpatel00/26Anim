#import "Anim26OpeningAnimator.h"
#import <QuartzCore/QuartzCore.h>
#import <math.h>

static const NSUInteger kAnim26OpenSampleCount = 32;

@implementation Anim26OpeningAnimator

+ (Anim26OpeningTargets)targetsForDescriptor:(Anim26TransitionDescriptor)descriptor
                                      config:(Anim26Config)config {
    Anim26OpeningTargets targets;
    memset(&targets, 0, sizeof(targets));

    CGFloat dx = descriptor.normalizedOrigin.x;
    CGFloat dy = descriptor.normalizedOrigin.y;
    CGFloat multiAppFactor = descriptor.isSplitOrMultiApp ? config.splitViewTiltScale : 1.0;
    CGFloat switcherFactor = descriptor.isFromSwitcher ? 0.68 : 1.0;
    CGFloat factor = multiAppFactor * switcherFactor;

    CGFloat pitch = (config.openBasePitchRadians * (dy >= -0.15 ? 1.0 : -0.6)) +
                    (dy * config.openMaxPitchRadians);
    CGFloat yaw = -dx * config.openMaxYawRadians;

    targets.targetPeakPitchX = pitch * factor;
    targets.targetPeakYawY = yaw * factor;
    targets.targetPeakZOffset = config.openZDepthOffset * factor;
    targets.targetPeakScaleBoost = (config.openInitialScaleBoost - 1.0) * factor;
    targets.duration = config.openDuration;

    return targets;
}

+ (CGFloat)evaluateOpeningCurveAtProgress:(CGFloat)t
                               startValue:(CGFloat)startValue
                                peakValue:(CGFloat)peakValue {
    if (t <= 0.0) return startValue;
    if (t >= 1.0) return 0.0;

    const CGFloat peakProgress = 0.24;
    if (t < peakProgress) {
        CGFloat u = t / peakProgress;
        return startValue + (peakValue - startValue) * Anim26SmoothStep(u);
    }

    CGFloat u = (t - peakProgress) / (1.0 - peakProgress);
    CGFloat decay = exp(-4.8 * u) * cos(1.15 * (CGFloat)M_PI * u * 0.5);
    CGFloat envelope = 1.0 - Anim26SmootherStep(u);
    CGFloat weight = 0.55 * envelope + 0.45 * decay * (1.0 - u);
    if (weight < 0.0 && fabs(weight) < 1e-4) weight = 0.0;
    return peakValue * weight;
}

+ (CGFloat)evaluateScalePulseAtProgress:(CGFloat)t peakBoost:(CGFloat)peakBoost {
    if (t <= 0.0 || t >= 1.0 || fabs(peakBoost) < 1e-6) return 0.0;
    CGFloat s = sin((CGFloat)M_PI * pow(t, 0.72));
    CGFloat tail = 1.0 - Anim26SmoothStep(MAX(0.0, (t - 0.65) / 0.35));
    return peakBoost * s * (0.65 + 0.35 * tail);
}

+ (void)animateOpeningForPageView:(UIView *)pageView
                       descriptor:(Anim26TransitionDescriptor)descriptor
                           config:(Anim26Config)config {
    if (!pageView || !config.enabled) return;
    CALayer *pageLayer = pageView.layer;
    if (!pageLayer) return;

    Anim26PresentationSample sample = Anim26SamplePresentationState(pageLayer);
    Anim26ClearAnimationsAndPerspectiveForPageView(pageView);
    Anim26EnsurePerspectiveOnParentOfLayer(pageLayer, config.perspectiveDistance);

    Anim26OpeningTargets targets = [self targetsForDescriptor:descriptor config:config];

    CGFloat startPitch = (fabs(sample.pitchX) > 1e-4) ? sample.pitchX : (targets.targetPeakPitchX * 0.18);
    CGFloat startYaw = (fabs(sample.yawY) > 1e-4) ? sample.yawY : (targets.targetPeakYawY * 0.18);
    CGFloat startZ = (fabs(sample.zOffset) > 0.1) ? sample.zOffset : 0.0;

    NSMutableArray<NSNumber *> *pitchValues = [NSMutableArray arrayWithCapacity:kAnim26OpenSampleCount + 1];
    NSMutableArray<NSNumber *> *yawValues = [NSMutableArray arrayWithCapacity:kAnim26OpenSampleCount + 1];
    NSMutableArray<NSNumber *> *zValues = [NSMutableArray arrayWithCapacity:kAnim26OpenSampleCount + 1];
    NSMutableArray<NSNumber *> *scaleValues = [NSMutableArray arrayWithCapacity:kAnim26OpenSampleCount + 1];

    for (NSUInteger i = 0; i <= kAnim26OpenSampleCount; i++) {
        CGFloat t = (CGFloat)i / (CGFloat)kAnim26OpenSampleCount;
        [pitchValues addObject:@([self evaluateOpeningCurveAtProgress:t startValue:startPitch peakValue:targets.targetPeakPitchX])];
        [yawValues addObject:@([self evaluateOpeningCurveAtProgress:t startValue:startYaw peakValue:targets.targetPeakYawY])];
        [zValues addObject:@([self evaluateOpeningCurveAtProgress:t startValue:startZ peakValue:targets.targetPeakZOffset])];
        [scaleValues addObject:@([self evaluateScalePulseAtProgress:t peakBoost:targets.targetPeakScaleBoost])];
    }

    [pageLayer addAnimation:Anim26BuildAdditiveKeyframeAnimation(@"transform.rotation.x", targets.duration, pitchValues)
                     forKey:kAnim26PitchAnimationKey];
    [pageLayer addAnimation:Anim26BuildAdditiveKeyframeAnimation(@"transform.rotation.y", targets.duration, yawValues)
                     forKey:kAnim26YawAnimationKey];
    [pageLayer addAnimation:Anim26BuildAdditiveKeyframeAnimation(@"transform.translation.z", targets.duration, zValues)
                     forKey:kAnim26ZOffsetAnimationKey];
    [pageLayer addAnimation:Anim26BuildAdditiveKeyframeAnimation(@"transform.scale", targets.duration, scaleValues)
                     forKey:kAnim26ScaleAnimationKey];
}

@end
