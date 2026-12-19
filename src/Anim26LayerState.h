#ifndef ANIM26_LAYER_STATE_H
#define ANIM26_LAYER_STATE_H

#import <QuartzCore/QuartzCore.h>
#import <TargetConditionals.h>
#if TARGET_OS_IPHONE
#import <UIKit/UIKit.h>
#endif

@class SBFluidSwitcherItemContainer;
@class SBFluidSwitcherViewController;

NS_ASSUME_NONNULL_BEGIN

typedef struct {
    CGFloat pitchX;
    CGFloat yawY;
    CGFloat zOffset;
    CGFloat scaleMultiplier;
} Anim26PresentationSample;

extern NSString * const kAnim26LayerAnimationKeyPrefix;
extern NSString * const kAnim26PitchAnimationKey;
extern NSString * const kAnim26YawAnimationKey;
extern NSString * const kAnim26ZOffsetAnimationKey;
extern NSString * const kAnim26ScaleAnimationKey;

/// Shared smooth interpolation helpers.
CGFloat Anim26SmoothStep(CGFloat t);
CGFloat Anim26SmootherStep(CGFloat t);

/// Builds a standardized additive linear-sampled keyframe animation.
CAKeyframeAnimation *Anim26BuildAdditiveKeyframeAnimation(
    NSString *keyPath,
    CFTimeInterval duration,
    NSArray<NSNumber *> *values);

/// Installs m34 perspective projection on pageLayer's immediate superlayer without overwriting 2D layout.
void Anim26EnsurePerspectiveOnParentOfLayer(CALayer *pageLayer, CGFloat perspectiveDistance);

/// Attaches the 4 additive animations atomically with a generation-guarded completion cleanup
/// so parent sublayerTransform is restored automatically once the transition finishes.
void Anim26AttachAnimationsToLayer(
    CALayer *pageLayer,
    CGFloat perspectiveDistance,
    CAKeyframeAnimation *pitchAnim,
    CAKeyframeAnimation *yawAnim,
    CAKeyframeAnimation *zAnim,
    CAKeyframeAnimation *scaleAnim);

/// Immediately removes active Anim26 animations and restores parent sublayerTransform.
void Anim26ClearAnimationsAndPerspectiveForLayer(CALayer *pageLayer);

/// Samples current live presentation-layer tilt/depth/scale if an animation is mid-flight.
Anim26PresentationSample Anim26SamplePresentationState(CALayer *pageLayer);

#if TARGET_OS_IPHONE
/// Safely locates the SBAppSwitcherPageView inside an SBFluidSwitcherItemContainer.
UIView * _Nullable Anim26PageViewForItemContainer(SBFluidSwitcherItemContainer *container);

/// Safely locates the active item container for a given appLayout on switcherVC.
SBFluidSwitcherItemContainer * _Nullable Anim26ItemContainerForAppLayout(
    SBFluidSwitcherViewController *switcherVC,
    id appLayout);

/// Convenience wrapper for UIView-backed page views.
void Anim26ClearAnimationsAndPerspectiveForPageView(UIView *pageView);
#endif

NS_ASSUME_NONNULL_END

#endif /* ANIM26_LAYER_STATE_H */
