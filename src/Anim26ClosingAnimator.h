#ifndef ANIM26_CLOSING_ANIMATOR_H
#define ANIM26_CLOSING_ANIMATOR_H

#import "Anim26Config.h"
#import "Anim26TransitionAnalyzer.h"
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef struct {
    CGFloat targetPeakPitchX;
    CGFloat targetPeakYawY;
    CGFloat targetPeakZOffset;
    CGFloat targetPeakScaleDip;
    CFTimeInterval duration;
} Anim26ClosingTargets;

@interface Anim26ClosingAnimator : NSObject

/// Computes symmetric reverse fold-away tilt targets from descriptor and config.
+ (Anim26ClosingTargets)targetsForDescriptor:(Anim26TransitionDescriptor)descriptor
                                      config:(Anim26Config)config;

/// Evaluates the normalized closing curve at progress t in [0, 1], starting from startValue
/// (0 or interrupted presentation angle), sweeping through peakValue, and tucking smoothly to 0.0 at t=1.
+ (CGFloat)evaluateClosingCurveAtProgress:(CGFloat)t
                               startValue:(CGFloat)startValue
                                peakValue:(CGFloat)peakValue;

/// Evaluates subtle mid-flight pull-back scale dip, returning 0.0 at endpoints.
+ (CGFloat)evaluateScaleDipAtProgress:(CGFloat)t peakDip:(CGFloat)peakDip;

/// Attaches the closing 3D perspective animation to pageView's layer.
+ (void)animateClosingForPageView:(UIView *)pageView
                       descriptor:(Anim26TransitionDescriptor)descriptor
                           config:(Anim26Config)config;

@end

NS_ASSUME_NONNULL_END

#endif /* ANIM26_CLOSING_ANIMATOR_H */
