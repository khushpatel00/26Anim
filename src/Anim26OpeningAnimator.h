#ifndef ANIM26_OPENING_ANIMATOR_H
#define ANIM26_OPENING_ANIMATOR_H

#import "Anim26Config.h"
#import "Anim26DeformationGeometry.h"
#import "Anim26LayerState.h"
#import "Anim26TransitionAnalyzer.h"
#import <TargetConditionals.h>
#if TARGET_OS_IPHONE
#import <UIKit/UIKit.h>
#endif

NS_ASSUME_NONNULL_BEGIN

typedef struct {
    CGFloat targetPeakPitchX;
    CGFloat targetPeakYawY;
    CGFloat targetPeakZOffset;
    CGFloat targetPeakScaleBoost;
    CFTimeInterval duration;
} Anim26OpeningTargets;

@interface Anim26OpeningAnimator : NSObject

+ (Anim26OpeningTargets)targetsForDescriptor:(Anim26TransitionDescriptor)descriptor
                                      config:(Anim26Config)config;

+ (CGFloat)evaluateOpeningCurveAtProgress:(CGFloat)t
                               startValue:(CGFloat)startValue
                                peakValue:(CGFloat)peakValue;

+ (CGFloat)evaluateScalePulseAtProgress:(CGFloat)t peakBoost:(CGFloat)peakBoost;

+ (void)animateOpeningForLayer:(CALayer *)pageLayer
                    descriptor:(Anim26TransitionDescriptor)descriptor
                        config:(Anim26Config)config;

#if TARGET_OS_IPHONE
+ (void)animateOpeningForPageView:(UIView *)pageView
                       descriptor:(Anim26TransitionDescriptor)descriptor
                           config:(Anim26Config)config;
#endif

@end

NS_ASSUME_NONNULL_END

#endif /* ANIM26_OPENING_ANIMATOR_H */
