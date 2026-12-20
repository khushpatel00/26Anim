#ifndef ANIM26_SPRINGBOARD_INTERFACES_H
#define ANIM26_SPRINGBOARD_INTERFACES_H

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, SBUnlockedEnvironmentMode) {
    SBUnlockedEnvironmentModeHomeScreen = 1,
    SBUnlockedEnvironmentModeSwitcher = 2,
    SBUnlockedEnvironmentModeApplication = 3,
};

@interface SBAppLayout : NSObject
@end

@interface SBMainDisplayLayoutState : NSObject
@property (nonatomic, readonly) long long unlockedEnvironmentMode;
@property (nonatomic, readonly) long long interfaceOrientation;
@property (nonatomic, readonly) long long spaceConfiguration;
@property (nonatomic, readonly) long long floatingConfiguration;
- (nullable SBAppLayout *)appLayout;
@end

@interface SBWorkspaceApplicationSceneTransitionContext : NSObject
@property (nonatomic, readonly, nullable) SBMainDisplayLayoutState *layoutState;
@property (nonatomic, readonly, nullable) SBMainDisplayLayoutState *previousLayoutState;
@end

@interface SBFluidSwitcherLayoutContext : NSObject
@property (nonatomic, readonly, nullable) id activeTransitionContext;
@property (nonatomic, retain, nullable) id activeGesture;
@property (nonatomic, retain, nullable) SBMainDisplayLayoutState *currentLayoutState;
@property (nonatomic, retain, nullable) SBMainDisplayLayoutState *previousLayoutState;
@property (nonatomic, retain, nullable) SBAppLayout *currentAppLayout;
@property (nonatomic, retain, nullable) SBAppLayout *transitioningFromAppLayout;
@property (nonatomic, retain, nullable) SBAppLayout *transitioningToAppLayout;
@property (nonatomic, readonly, nullable) SBMainDisplayLayoutState *transitioningFromLayoutState;
@property (nonatomic, readonly, nullable) SBMainDisplayLayoutState *transitioningToLayoutState;
@end

@interface SBAppSwitcherPageView : UIView
@property (nonatomic) double switcherCardScale;
@property (nonatomic) long long orientation;
@property (nonatomic) double contentAlpha;
@end

@interface SBFluidSwitcherItemContainer : UIView
@property (nonatomic) double contentPageViewScale;
- (void)prepareForReuse;
- (void)layoutSubviews;
@end

@interface SBFluidSwitcherViewController : UIViewController
@property (nonatomic, retain, nullable) SBFluidSwitcherLayoutContext *layoutContext;
@property (nonatomic, retain, nullable) NSMutableDictionary *visibleItemContainers;
@property (nonatomic, retain, nullable) UIView *contentView;
- (void)performTransitionWithContext:(id)context
                            animated:(bool)animated
           alongsideAnimationHandler:(nullable id)handler
                          completion:(nullable id)completion;
- (void)layoutStateTransitionCoordinator:(id)coordinator transitionDidBeginWithTransitionContext:(id)context;
- (void)layoutStateTransitionCoordinator:(id)coordinator transitionDidEndWithTransitionContext:(id)context;
- (void)_layoutVisibleItemsWithBehaviorMode:(long long)mode completion:(nullable id)completion;
- (void)_updateVisibleItemsLayoutAndStyleWithBehaviorMode:(long long)mode completion:(nullable id)completion;
- (void)_layoutAppLayout:(id)appLayout behaviorMode:(long long)mode completion:(nullable id)completion;
- (void)_cancelInProcessAnimations;
- (struct CGRect)homeScreenIconFrameForAppLayout:(SBAppLayout *)appLayout;
- (struct CGRect)iconImageFrameForAppLayout:(SBAppLayout *)appLayout;
- (long long)switcherInterfaceOrientation;
- (struct CGRect)switcherViewBounds;
- (struct CGRect)containerViewBounds;
- (bool)isReduceMotionEnabled;
@end

@interface SBFFluidBehaviorSettings : NSObject
@property (nonatomic) double response;
@property (nonatomic) double dampingRatio;
@end

@interface SBFluidSwitcherAnimationSettings : NSObject
- (nullable SBFFluidBehaviorSettings *)zoomUpSettings;
- (nullable SBFFluidBehaviorSettings *)iconZoomDownSettings;
- (nullable SBFFluidBehaviorSettings *)centerZoomSettings;
- (nullable SBFFluidBehaviorSettings *)launchAppFromSwitcherSettings;
- (nullable SBFFluidBehaviorSettings *)appToSwitcherCornerRadiusSettings;
- (nullable SBFFluidBehaviorSettings *)iconFadeInSettings;
- (nullable SBFFluidBehaviorSettings *)switcherZoomDownIconFadeOutSettings;
- (nullable SBFFluidBehaviorSettings *)floatingDockIconFadeSettings;
- (nullable SBFFluidBehaviorSettings *)centerZoomOpacitySettings;
- (double)homeScreenScaleInApplication;
- (double)wallpaperScaleInApplication;
- (double)homeScreenBlurInApplication;
@end

@interface SBSwitcherAnimationAttributes : NSObject
- (nullable SBFFluidBehaviorSettings *)layoutSettings;
- (nullable SBFFluidBehaviorSettings *)positionSettings;
- (nullable SBFFluidBehaviorSettings *)scaleSettings;
- (nullable SBFFluidBehaviorSettings *)cornerRadiusSettings;
- (nullable SBFFluidBehaviorSettings *)clippingSettings;
@end

@interface SBFluidSwitcherIconOverlayView : UIView
- (void)_setUpIconCrossfadeAnimatableProperty;
@end

NS_ASSUME_NONNULL_END

#endif /* ANIM26_SPRINGBOARD_INTERFACES_H */
