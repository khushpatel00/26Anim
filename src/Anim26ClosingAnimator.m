#import "Anim26ClosingAnimator.h"
#import "Anim26LayerState.h"
#import <math.h>

@implementation Anim26ClosingAnimator

+ (Anim26ClosingTargets)targetsForDescriptor:(Anim26TransitionDescriptor)descriptor
                                      config:(Anim26Config)config {
    Anim26GeometryFrame peak = Anim26EvaluateGeometryFrame(
        1.0,
        descriptor,
        config,
        CGSizeMake(1024.0, 768.0),
        YES);

    Anim26ClosingTargets targets;
    targets.targetPeakPitchX = peak.pitchX;
    targets.targetPeakYawY = peak.yawY;
    targets.targetPeakZOffset = peak.zOffset;
    targets.targetPeakScaleDip = 0.5 * (peak.scaleDeltaX + peak.scaleDeltaY);
    targets.duration = config.closeDuration;
    return targets;
}

+ (CGFloat)evaluateClosingCurveAtProgress:(CGFloat)t
                               startValue:(CGFloat)startValue
                                peakValue:(CGFloat)peakValue {
    if (t <= 0.0) return startValue;
    if (t >= 1.0) return 0.0;

    // Sustained directional contraction curve:
    // 0.00..0.38: smooth acceleration from startValue into peak directional taper (allows Home Screen reveal)
    // 0.38..0.78: holds graceful taper (1.0 -> 0.72) throughout active flight into icon (no mid-air flattening)
    // 0.78..1.00: settles smoothly to 0.0 inside the final icon-sized crossfade zone
    const CGFloat peakProgress = 0.38;
    const CGFloat holdEnd = 0.78;
    if (t < peakProgress) {
        CGFloat u = t / peakProgress;
        return startValue + (peakValue - startValue) * Anim26SmoothStep(u);
    }
    if (t < holdEnd) {
        CGFloat u = (t - peakProgress) / (holdEnd - peakProgress);
        return peakValue * (1.0 - 0.28 * Anim26SmoothStep(u));
    }

    CGFloat u = (t - holdEnd) / (1.0 - holdEnd);
    return peakValue * 0.72 * (1.0 - Anim26SmootherStep(u));
}

+ (CGFloat)evaluateScaleDipAtProgress:(CGFloat)t peakDip:(CGFloat)peakDip {
    if (t <= 0.0 || t >= 1.0 || fabs(peakDip) < 1e-6) return 0.0;
    return peakDip * sin((CGFloat)M_PI * pow(t, 0.85));
}

+ (void)animateClosingForLayer:(CALayer *)pageLayer
                    descriptor:(Anim26TransitionDescriptor)descriptor
                        config:(Anim26Config)config {
    Anim26ApplySampledDeformationToLayer(
        pageLayer,
        descriptor,
        config,
        config.closeDuration,
        YES,
        ^CGFloat(CGFloat t) {
            return [self evaluateClosingCurveAtProgress:t startValue:0.0 peakValue:1.0];
        });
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
