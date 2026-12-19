#import "Anim26OpeningAnimator.h"
#import <QuartzCore/QuartzCore.h>
#import <math.h>

static const NSUInteger kAnim26OpenSampleCount = 32;

static inline CGFloat Anim26SmoothStep(CGFloat t) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    return t * t * (3.0 - 2.0 * t);
}

static inline CGFloat Anim26SmootherStep(CGFloat t) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
}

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

    // Dock / lower-half icons (dy > 0) pitch positively around X so top tilts back slightly
    // as the card rises off the glass; upper-half icons pitch gently in the opposite sense.
    CGFloat pitch = (config.openBasePitchRadians * (dy >= -0.15 ? 1.0 : -0.6)) +
                    (dy * config.openMaxPitchRadians);
    // Left icons (dx < 0) bank positively around Y; right icons bank negatively.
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

    // Phase 1 (0.0 -> 0.24): rapid organic swell from startValue to peak tilt as card lifts off icon.
    // Phase 2 (0.24 -> 1.0): smooth critically-damped deceleration back to 0.0 (flat full screen).
    const CGFloat peakProgress = 0.24;
    if (t < peakProgress) {
        CGFloat u = t / peakProgress;
        CGFloat s = Anim26SmoothStep(u);
        return startValue + (peakValue - startValue) * s;
    }

    CGFloat u = (t - peakProgress) / (1.0 - peakProgress);
    // Blend exponential spring decay with smootherstep tail so it reaches exact 0.0 at t=1.
    CGFloat decay = exp(-4.8 * u) * cos(1.15 * (CGFloat)M_PI * u * 0.5);
    CGFloat envelope = 1.0 - Anim26SmootherStep(u);
    CGFloat weight = 0.55 * envelope + 0.45 * decay * (1.0 - u);
    if (weight < 0.0 && fabs(weight) < 1e-4) weight = 0.0;
    return peakValue * weight;
}

+ (CGFloat)evaluateScalePulseAtProgress:(CGFloat)t peakBoost:(CGFloat)peakBoost {
    if (t <= 0.0 || t >= 1.0 || fabs(peakBoost) < 1e-6) return 0.0;
    // Gentle mid-flight spatial breath (peaks around t=0.32, settles smoothly to 0.0).
    CGFloat s = sin((CGFloat)M_PI * pow(t, 0.72));
    CGFloat tail = 1.0 - Anim26SmoothStep(MAX(0.0, (t - 0.65) / 0.35));
    return peakBoost * s * (0.65 + 0.35 * tail);
}

+ (CAKeyframeAnimation *)keyframeAnimationForKeyPath:(NSString *)keyPath
                                            duration:(CFTimeInterval)duration
                                              values:(NSArray<NSNumber *> *)values {
    CAKeyframeAnimation *anim = [CAKeyframeAnimation animationWithKeyPath:keyPath];
    anim.values = values;
    anim.duration = duration;
    anim.additive = YES;
    anim.calculationMode = kCAAnimationLinear;
    anim.removedOnCompletion = YES;
    anim.fillMode = kCAFillModeRemoved;
    return anim;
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

    // If interrupting a previous tilt, start seamlessly from the live presentation angle;
    // otherwise start at a subtle 18% pre-tilt so t=0 has no visual pop at icon size.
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

    CAKeyframeAnimation *pitchAnim = [self keyframeAnimationForKeyPath:@"transform.rotation.x" duration:targets.duration values:pitchValues];
    CAKeyframeAnimation *yawAnim = [self keyframeAnimationForKeyPath:@"transform.rotation.y" duration:targets.duration values:yawValues];
    CAKeyframeAnimation *zAnim = [self keyframeAnimationForKeyPath:@"transform.translation.z" duration:targets.duration values:zValues];
    CAKeyframeAnimation *scaleAnim = [self keyframeAnimationForKeyPath:@"transform.scale" duration:targets.duration values:scaleValues];

    [pageLayer addAnimation:pitchAnim forKey:kAnim26PitchAnimationKey];
    [pageLayer addAnimation:yawAnim forKey:kAnim26YawAnimationKey];
    [pageLayer addAnimation:zAnim forKey:kAnim26ZOffsetAnimationKey];
    [pageLayer addAnimation:scaleAnim forKey:kAnim26ScaleAnimationKey];
}

@end
