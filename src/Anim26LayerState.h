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
extern NSString * const kAnim26IconOpacityAnimationKey;
extern NSString * const kAnim26PageOpacityAnimationKey;

typedef CGFloat (^Anim26IntensityCurveBlock)(CGFloat t);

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

/// Shared sampled deformation builder & attacher using an explicit reference frame size.
void Anim26ApplySampledDeformationToLayerWithReferenceSize(
    CALayer *targetLayer,
    CGSize referenceSize,
    Anim26TransitionDescriptor descriptor,
    Anim26Config config,
    CFTimeInterval duration,
    BOOL isClosing,
    CGFloat (^intensityCurve)(CGFloat t));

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

/// Evaluates icon overlay opacity keyframe values for [0.0..1.0] progress according to
/// `revealTiming` (0.0 = immediately at start, 0.5 = midway, 1.0 = only at/after animation finish).
NSArray<NSNumber *> *Anim26BuildIconRevealOpacityValues(
    BOOL isClosing,
    CGFloat revealTiming,
    NSUInteger steps);

/// Evaluates complementary app page opacity keyframe values so the app window smoothly
/// cross-dissolves into the icon instead of remaining opaque behind it.
NSArray<NSNumber *> *Anim26BuildPageDissolveOpacityValues(
    BOOL isClosing,
    CGFloat revealTiming,
    NSUInteger steps);

/// Applies or clears the icon reveal timing opacity animation on an icon layer.
void Anim26ApplyIconRevealOpacityToLayer(
    CALayer *iconLayer,
    BOOL isClosing,
    CFTimeInterval duration,
    CGFloat revealTiming);
void Anim26ClearIconRevealOpacityFromLayer(CALayer *iconLayer);

/// Applies complementary page window cross-dissolve animation on a page layer when an icon overlay exists.
void Anim26ApplyPageDissolveOpacityToLayer(
    CALayer *pageLayer,
    BOOL isClosing,
    CFTimeInterval duration,
    CGFloat revealTiming);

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

/// Records active unified morph plan on container and applies it immediately if overlay is already present.
void Anim26SyncIconOverlayForContainer(
    SBFluidSwitcherItemContainer *container,
    UIView *pageView,
    Anim26TransitionDescriptor descriptor,
    Anim26Config config,
    BOOL isClosing,
    CFTimeInterval duration,
    Anim26IntensityCurveBlock _Nullable intensityCurve);

/// Called by SBFluidSwitcherIconOverlayView lifecycle hooks to pick up an active container reveal plan.
void Anim26ApplyIconOverlayIfPlannedForOverlayView(UIView *overlayView);

/// Clears page view + icon overlay animations and overlay plan for an item container.
void Anim26ClearAllAnimationsForItemContainer(SBFluidSwitcherItemContainer *container);

/// Clears active Anim26 animations, meshes, and parent perspective across visible containers
/// except for `activeAppLayout` (pass nil to clear all visible containers).
void Anim26ClearStaleSwitcherAnimationsExcept(
    SBFluidSwitcherViewController *switcherVC,
    id _Nullable activeAppLayout);
#endif

NS_ASSUME_NONNULL_END

#endif /* ANIM26_LAYER_STATE_H */
