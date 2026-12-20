#ifndef ANIM26_LAYER_STATE_H
#define ANIM26_LAYER_STATE_H

#import "Anim26Config.h"
#import "Anim26TransitionAnalyzer.h"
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
    CGFloat translateX;
    CGFloat translateY;
    CGFloat scaleMultiplier;
} Anim26PresentationSample;

extern NSString * const kAnim26LayerAnimationKeyPrefix;
extern NSString * const kAnim26PitchAnimationKey;
extern NSString * const kAnim26YawAnimationKey;
extern NSString * const kAnim26ZOffsetAnimationKey;
extern NSString * const kAnim26ScaleAnimationKey;
extern NSString * const kAnim26ScaleXAnimationKey;
extern NSString * const kAnim26ScaleYAnimationKey;
extern NSString * const kAnim26TranslateXAnimationKey;
extern NSString * const kAnim26TranslateYAnimationKey;
extern NSString * const kAnim26MeshAnimationKey;

/// Shared smooth interpolation helpers.
CGFloat Anim26SmoothStep(CGFloat t);
CGFloat Anim26SmootherStep(CGFloat t);

/// Builds a standardized additive linear-sampled keyframe animation.
CAKeyframeAnimation *Anim26BuildAdditiveKeyframeAnimation(
    NSString *keyPath,
    CFTimeInterval duration,
    NSArray<NSNumber *> *values);

/// Builds a non-additive linear-sampled meshTransform keyframe animation.
CAKeyframeAnimation *Anim26BuildMeshKeyframeAnimation(
    CFTimeInterval duration,
    NSArray *meshValues);

/// Shared sampled deformation builder & attacher used by Opening and Closing animators.
void Anim26ApplySampledDeformationToLayer(
    CALayer *pageLayer,
    Anim26TransitionDescriptor descriptor,
    Anim26Config config,
    CFTimeInterval duration,
    BOOL isClosing,
    CGFloat (^intensityCurve)(CGFloat t));

/// Installs m34 perspective projection on pageLayer's immediate superlayer without overwriting 2D layout.
void Anim26EnsurePerspectiveOnParentOfLayer(CALayer *pageLayer, CGFloat perspectiveDistance);

/// Attaches coordinated directional deformation + perspective animations atomically with a
/// generation-guarded completion cleanup so parent sublayerTransform and meshTransform restore cleanly.
void Anim26AttachDeformationAnimationsToLayer(
    CALayer *pageLayer,
    CGFloat perspectiveDistance,
    CAKeyframeAnimation *pitchAnim,
    CAKeyframeAnimation *yawAnim,
    CAKeyframeAnimation *zAnim,
    CAKeyframeAnimation *scaleXAnim,
    CAKeyframeAnimation *scaleYAnim,
    CAKeyframeAnimation *transXAnim,
    CAKeyframeAnimation *transYAnim,
    CAKeyframeAnimation * _Nullable meshAnim);

/// Immediately removes active Anim26 animations, clears meshTransform, and restores parent sublayerTransform.
void Anim26ClearAnimationsAndPerspectiveForLayer(CALayer *pageLayer);

/// Samples current live presentation-layer tilt/translation/depth/scale if an animation is mid-flight.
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

/// Returns YES if pageView is visible with non-zero alpha and valid bounds for animation.
BOOL Anim26PageViewIsReadyForAnimation(UIView *pageView);

/// Clears active Anim26 animations, meshes, and parent perspective across visible containers
/// except for `activeAppLayout` (pass nil to clear all visible containers).
void Anim26ClearStaleSwitcherAnimationsExcept(
    SBFluidSwitcherViewController *switcherVC,
    id _Nullable activeAppLayout);
#endif

NS_ASSUME_NONNULL_END

#endif /* ANIM26_LAYER_STATE_H */
