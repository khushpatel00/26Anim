#ifndef ANIM26_CLOSING_ANIMATOR_H
#define ANIM26_CLOSING_ANIMATOR_H

#import "Anim26Config.h"
#import "Anim26DeformationGeometry.h"
#import "Anim26TransitionAnalyzer.h"
#import <QuartzCore/QuartzCore.h>
#import <TargetConditionals.h>
#if TARGET_OS_IPHONE
#import <UIKit/UIKit.h>
#endif

NS_ASSUME_NONNULL_BEGIN

typedef struct {
    CGFloat targetPeakPitchX;
    CGFloat targetPeakYawY;
    CGFloat targetPeakZOffset;
    CGFloat targetPeakScaleDip;
    CFTimeInterval duration;
} Anim26ClosingTargets;

@interface Anim26ClosingAnimator : NSObject

+ (Anim26ClosingTargets)targetsForDescriptor:(Anim26TransitionDescriptor)descriptor
                                      config:(Anim26Config)config;

+ (CGFloat)evaluateClosingCurveAtProgress:(CGFloat)t
                               startValue:(CGFloat)startValue
                                peakValue:(CGFloat)peakValue;

+ (CGFloat)evaluateScaleDipAtProgress:(CGFloat)t peakDip:(CGFloat)peakDip;

+ (void)animateClosingForLayer:(CALayer *)pageLayer
                    descriptor:(Anim26TransitionDescriptor)descriptor
                        config:(Anim26Config)config;

#if TARGET_OS_IPHONE
+ (void)animateClosingForPageView:(UIView *)pageView
                       descriptor:(Anim26TransitionDescriptor)descriptor
                           config:(Anim26Config)config;
#endif

@end

NS_ASSUME_NONNULL_END

#endif /* ANIM26_CLOSING_ANIMATOR_H */
