#ifndef ANIM26_LAYER_STATE_H
#define ANIM26_LAYER_STATE_H

#import <QuartzCore/QuartzCore.h>
#import <UIKit/UIKit.h>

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

/// Safely locates the SBAppSwitcherPageView inside an SBFluidSwitcherItemContainer.
UIView * _Nullable Anim26PageViewForItemContainer(SBFluidSwitcherItemContainer *container);

/// Safely locates the active item container for a given appLayout on switcherVC.
SBFluidSwitcherItemContainer * _Nullable Anim26ItemContainerForAppLayout(
    SBFluidSwitcherViewController *switcherVC,
    id appLayout);

/// Installs m34 perspective projection on pageView's immediate superlayer without overwriting 2D layout.
void Anim26EnsurePerspectiveOnParentOfLayer(CALayer *pageLayer, CGFloat perspectiveDistance);

/// Restores parent sublayerTransform and removes active Anim26 layer animations cleanly.
void Anim26ClearAnimationsAndPerspectiveForPageView(UIView *pageView);

/// Samples current live presentation-layer tilt/depth/scale if an animation is mid-flight.
Anim26PresentationSample Anim26SamplePresentationState(CALayer *pageLayer);

NS_ASSUME_NONNULL_END

#endif /* ANIM26_LAYER_STATE_H */
