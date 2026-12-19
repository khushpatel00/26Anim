#ifndef ANIM26_OPENING_ANIMATOR_H
#define ANIM26_OPENING_ANIMATOR_H

#import "Anim26Config.h"
#import "Anim26LayerState.h"
#import "Anim26TransitionAnalyzer.h"
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef struct {
    CGFloat targetPeakPitchX;
    CGFloat targetPeakYawY;
    CGFloat targetPeakZOffset;
    CGFloat targetPeakScaleBoost;
    CFTimeInterval duration;
} Anim26OpeningTargets;

@interface Anim26OpeningAnimator : NSObject

/// Computes target peak tilt, Z-depth, and scale boost from the transition descriptor and config.
+ (Anim26OpeningTargets)targetsForDescriptor:(Anim26TransitionDescriptor)descriptor
                                      config:(Anim26Config)config;

/// Evaluates the normalized opening curve at progress t in [0, 1], blending smoothly from startValue.
/// Returns 0.0 exactly at t = 1.0 so resting full-screen state has zero residual transform.
+ (CGFloat)evaluateOpeningCurveAtProgress:(CGFloat)t
                               startValue:(CGFloat)startValue
                                peakValue:(CGFloat)peakValue;

/// Evaluates the subtle scale-boost envelope at progress t in [0, 1], ending at 0.0.
+ (CGFloat)evaluateScalePulseAtProgress:(CGFloat)t peakBoost:(CGFloat)peakBoost;

/// Attaches the opening 3D perspective animation to pageView's layer.
+ (void)animateOpeningForPageView:(UIView *)pageView
                       descriptor:(Anim26TransitionDescriptor)descriptor
                           config:(Anim26Config)config;

@end

NS_ASSUME_NONNULL_END

#endif /* ANIM26_OPENING_ANIMATOR_H */
