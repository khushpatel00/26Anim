#import "Anim26OpeningAnimator.h"
#import <QuartzCore/QuartzCore.h>
#import <math.h>

@implementation Anim26OpeningAnimator

+ (Anim26OpeningTargets)targetsForDescriptor:(Anim26TransitionDescriptor)descriptor
                                      config:(Anim26Config)config {
    Anim26GeometryFrame peak = Anim26EvaluateGeometryFrame(
        1.0,
        descriptor,
        config,
        CGSizeMake(1024.0, 768.0),
        NO);

    Anim26OpeningTargets targets;
    targets.targetPeakPitchX = peak.pitchX;
    targets.targetPeakYawY = peak.yawY;
    targets.targetPeakZOffset = peak.zOffset;
    targets.targetPeakScaleBoost = 0.5 * (peak.scaleDeltaX + peak.scaleDeltaY);
    targets.duration = config.openDuration;
    return targets;
}

+ (CGFloat)evaluateOpeningCurveAtProgress:(CGFloat)t
                               startValue:(CGFloat)startValue
                                peakValue:(CGFloat)peakValue {
    if (t <= 0.0) return startValue;
    if (t >= 1.0) return 0.0;

    // Reverse expansion envelope: surges rapidly to peak directional funneling around t=0.22
    // as the window emerges out of its icon, then un-squeezes smoothly with spring damping to 0.0.
    const CGFloat peakProgress = 0.22;
    if (t < peakProgress) {
        CGFloat u = t / peakProgress;
        return startValue + (peakValue - startValue) * Anim26SmoothStep(u);
    }

    CGFloat u = (t - peakProgress) / (1.0 - peakProgress);
    CGFloat decay = exp(-4.6 * u) * cos(1.10 * (CGFloat)M_PI * u * 0.5);
    CGFloat envelope = 1.0 - Anim26SmootherStep(u);
    CGFloat weight = 0.58 * envelope + 0.42 * decay * (1.0 - u);
    if (weight < 0.0 && fabs(weight) < 1e-4) weight = 0.0;
    return peakValue * weight;
}

+ (CGFloat)evaluateScalePulseAtProgress:(CGFloat)t peakBoost:(CGFloat)peakBoost {
    if (t <= 0.0 || t >= 1.0 || fabs(peakBoost) < 1e-6) return 0.0;
    CGFloat s = sin((CGFloat)M_PI * pow(t, 0.72));
    CGFloat tail = 1.0 - Anim26SmoothStep(MAX(0.0, (t - 0.65) / 0.35));
    return peakBoost * s * (0.65 + 0.35 * tail);
}

+ (void)animateOpeningForLayer:(CALayer *)pageLayer
                    descriptor:(Anim26TransitionDescriptor)descriptor
                        config:(Anim26Config)config {
    Anim26ApplySampledDeformationToLayer(
        pageLayer,
        descriptor,
        config,
        config.openDuration,
        NO,
        ^CGFloat(CGFloat t) {
            return [self evaluateOpeningCurveAtProgress:t startValue:0.38 peakValue:1.0];
        });
}

#if TARGET_OS_IPHONE
+ (void)animateOpeningForPageView:(UIView *)pageView
                       descriptor:(Anim26TransitionDescriptor)descriptor
                           config:(Anim26Config)config {
    if (!pageView) return;
    [self animateOpeningForLayer:pageView.layer descriptor:descriptor config:config];
}
#endif

@end
