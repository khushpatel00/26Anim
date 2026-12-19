#import "Anim26ClosingAnimator.h"
#import "Anim26Config.h"
#import "Anim26LayerState.h"
#import "Anim26OpeningAnimator.h"
#import "Anim26SpringBoardInterfaces.h"
#import "Anim26TransitionAnalyzer.h"
#import <objc/runtime.h>
#import <os/log.h>

static Anim26Config gConfig;
static os_log_t gLog;
static const void *kAnim26ArmedStateKey = &kAnim26ArmedStateKey;

@interface Anim26ArmedTransition : NSObject
@property (nonatomic, assign) BOOL prepared;
@property (nonatomic, assign) BOOL applied;
@property (nonatomic, strong, nullable) id transitionContext;
@property (nonatomic, assign) Anim26TransitionDescriptor descriptor;
@property (nonatomic, weak, nullable) SBAppLayout *targetLayout;
@end

@implementation Anim26ArmedTransition
@end

static Anim26ArmedTransition *Anim26GetArmedTransition(SBFluidSwitcherViewController *switcherVC) {
    if (!switcherVC) return nil;
    return objc_getAssociatedObject(switcherVC, kAnim26ArmedStateKey);
}

static void Anim26ClearArmedTransition(SBFluidSwitcherViewController *switcherVC) {
    if (!switcherVC) return;
    objc_setAssociatedObject(switcherVC, kAnim26ArmedStateKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void Anim26BeginArming(SBFluidSwitcherViewController *switcherVC, id context) {
    if (!gConfig.enabled || !switcherVC) return;
    Anim26ArmedTransition *armed = [[Anim26ArmedTransition alloc] init];
    armed.prepared = NO;
    armed.applied = NO;
    armed.transitionContext = context;
    objc_setAssociatedObject(switcherVC, kAnim26ArmedStateKey, armed, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static SBMainDisplayLayoutState *Anim26ExtractFromState(SBFluidSwitcherLayoutContext *layoutContext, id context) {
    if (layoutContext && [layoutContext respondsToSelector:@selector(transitioningFromLayoutState)]) {
        SBMainDisplayLayoutState *s = layoutContext.transitioningFromLayoutState;
        if (s) return s;
    }
    if (context && [context respondsToSelector:@selector(previousLayoutState)]) {
        SBMainDisplayLayoutState *s = [context previousLayoutState];
        if (s) return s;
    }
    if (layoutContext && [layoutContext respondsToSelector:@selector(previousLayoutState)]) {
        return layoutContext.previousLayoutState;
    }
    return nil;
}

static SBMainDisplayLayoutState *Anim26ExtractToState(SBFluidSwitcherLayoutContext *layoutContext, id context) {
    if (layoutContext && [layoutContext respondsToSelector:@selector(transitioningToLayoutState)]) {
        SBMainDisplayLayoutState *s = layoutContext.transitioningToLayoutState;
        if (s) return s;
    }
    if (context && [context respondsToSelector:@selector(layoutState)]) {
        SBMainDisplayLayoutState *s = [context layoutState];
        if (s) return s;
    }
    if (layoutContext && [layoutContext respondsToSelector:@selector(currentLayoutState)]) {
        return layoutContext.currentLayoutState;
    }
    return nil;
}

static void Anim26PrepareArmedIfNeeded(SBFluidSwitcherViewController *switcherVC) {
    if (!gConfig.enabled || !switcherVC) return;
    Anim26ArmedTransition *armed = Anim26GetArmedTransition(switcherVC);
    if (!armed || armed.prepared) return;
    armed.prepared = YES;

    SBFluidSwitcherLayoutContext *layoutContext = [switcherVC respondsToSelector:@selector(layoutContext)]
                                                      ? switcherVC.layoutContext
                                                      : nil;
    id context = armed.transitionContext;

    SBMainDisplayLayoutState *fromState = Anim26ExtractFromState(layoutContext, context);
    SBMainDisplayLayoutState *toState = Anim26ExtractToState(layoutContext, context);

    long long fromMode = (fromState && [fromState respondsToSelector:@selector(unlockedEnvironmentMode)])
                             ? fromState.unlockedEnvironmentMode
                             : 0;
    long long toMode = (toState && [toState respondsToSelector:@selector(unlockedEnvironmentMode)])
                           ? toState.unlockedEnvironmentMode
                           : 0;

    SBAppLayout *targetLayout = nil;
    if (toMode == SBUnlockedEnvironmentModeApplication) {
        if (layoutContext && [layoutContext respondsToSelector:@selector(transitioningToAppLayout)]) {
            targetLayout = layoutContext.transitioningToAppLayout;
        }
        if (!targetLayout && toState && [toState respondsToSelector:@selector(appLayout)]) {
            targetLayout = [toState appLayout];
        }
    } else if (fromMode == SBUnlockedEnvironmentModeApplication) {
        if (layoutContext && [layoutContext respondsToSelector:@selector(transitioningFromAppLayout)]) {
            targetLayout = layoutContext.transitioningFromAppLayout;
        }
        if (!targetLayout && fromState && [fromState respondsToSelector:@selector(appLayout)]) {
            targetLayout = [fromState appLayout];
        }
    }

    if (!targetLayout) {
        if (gLog) {
            os_log_debug(gLog, "[Anim26] No targetLayout (fromMode=%{public}lld toMode=%{public}lld)", fromMode, toMode);
        }
        Anim26ClearArmedTransition(switcherVC);
        return;
    }

    Anim26TransitionDescriptor desc = Anim26AnalyzeTransition(switcherVC, fromState, toState, targetLayout);
    if (desc.direction == Anim26TransitionDirectionNone) {
        if (gLog) {
            os_log_debug(gLog, "[Anim26] Transition ignored (fromMode=%{public}lld toMode=%{public}lld)", fromMode, toMode);
        }
        Anim26ClearArmedTransition(switcherVC);
        return;
    }

    armed.descriptor = desc;
    armed.targetLayout = targetLayout;
}

static void Anim26ApplyIfArmed(SBFluidSwitcherViewController *switcherVC) {
    if (!gConfig.enabled || !switcherVC) return;
    Anim26PrepareArmedIfNeeded(switcherVC);

    Anim26ArmedTransition *armed = Anim26GetArmedTransition(switcherVC);
    if (!armed || armed.applied) return;

    SBAppLayout *targetLayout = armed.targetLayout;
    if (!targetLayout) {
        Anim26ClearArmedTransition(switcherVC);
        return;
    }

    SBFluidSwitcherItemContainer *container = Anim26ItemContainerForAppLayout(switcherVC, targetLayout);
    UIView *pageView = Anim26PageViewForItemContainer(container);
    if (!pageView) {
        if (gLog) {
            os_log_debug(gLog, "[Anim26] Deferred: container=%{public}d pageView=nil", container != nil);
        }
        return;
    }

    armed.applied = YES;
    if (gLog) {
        os_log_info(gLog, "[Anim26] Applying dir=%{public}ld origin=(%{public}.2f, %{public}.2f) validIcon=%{public}d",
                    (long)armed.descriptor.direction,
                    (double)armed.descriptor.normalizedOrigin.x,
                    (double)armed.descriptor.normalizedOrigin.y,
                    armed.descriptor.hasValidIconFrame);
    }

    if (armed.descriptor.direction == Anim26TransitionDirectionOpening) {
        [Anim26OpeningAnimator animateOpeningForPageView:pageView descriptor:armed.descriptor config:gConfig];
    } else if (armed.descriptor.direction == Anim26TransitionDirectionClosing) {
        [Anim26ClosingAnimator animateClosingForPageView:pageView descriptor:armed.descriptor config:gConfig];
    }
}

%group SpringBoardCoreHooks

%hook SBFluidSwitcherViewController

- (void)_cancelInProcessAnimations {
    Anim26ClearArmedTransition(self);
    %orig;
}

%end

%hook SBFluidSwitcherItemContainer

- (void)prepareForReuse {
    UIView *pageView = Anim26PageViewForItemContainer(self);
    if (pageView) {
        Anim26ClearAnimationsAndPerspectiveForPageView(pageView);
    }
    %orig;
}

%end

%end // SpringBoardCoreHooks

%group SpringBoardPerformTransitionHooks

%hook SBFluidSwitcherViewController

- (void)performTransitionWithContext:(id)context
                            animated:(bool)animated
           alongsideAnimationHandler:(id)handler
                          completion:(id)completion {
    if (animated) {
        Anim26BeginArming(self, context);
    } else {
        Anim26ClearArmedTransition(self);
    }

    %orig;

    if (animated) {
        Anim26ApplyIfArmed(self);
    }
    Anim26ClearArmedTransition(self);
}

%end

%end // SpringBoardPerformTransitionHooks

%group SpringBoardCoordinatorHooks

%hook SBFluidSwitcherViewController

- (void)layoutStateTransitionCoordinator:(id)coordinator transitionDidBeginWithTransitionContext:(id)context {
    if (!Anim26GetArmedTransition(self)) {
        Anim26BeginArming(self, context);
    }
    %orig;
    Anim26ApplyIfArmed(self);
}

- (void)layoutStateTransitionCoordinator:(id)coordinator transitionDidEndWithTransitionContext:(id)context {
    Anim26ClearArmedTransition(self);
    %orig;
}

%end

%end // SpringBoardCoordinatorHooks

%group SpringBoardLayoutModeHooks

%hook SBFluidSwitcherViewController

- (void)_layoutVisibleItemsWithBehaviorMode:(long long)mode completion:(id)completion {
    %orig;
    if (mode != 1) {
        Anim26ApplyIfArmed(self);
    }
}

%end

%end // SpringBoardLayoutModeHooks

%group SpringBoardUpdateLayoutModeHooks

%hook SBFluidSwitcherViewController

- (void)_updateVisibleItemsLayoutAndStyleWithBehaviorMode:(long long)mode completion:(id)completion {
    %orig;
    if (mode != 1) {
        Anim26ApplyIfArmed(self);
    }
}

%end

%end // SpringBoardUpdateLayoutModeHooks

%group SpringBoardLayoutAppHooks

%hook SBFluidSwitcherViewController

- (void)_layoutAppLayout:(id)appLayout behaviorMode:(long long)mode completion:(id)completion {
    %orig;
    if (mode != 1) {
        Anim26ApplyIfArmed(self);
    }
}

%end

%end // SpringBoardLayoutAppHooks

%ctor {
    NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier];
    if (![bundleID isEqualToString:@"com.apple.springboard"]) {
        return;
    }

    gLog = os_log_create("com.khushcodes.26anim", "SpringBoard");

    Class switcherVCClass = NSClassFromString(@"SBFluidSwitcherViewController");
    Class itemContainerClass = NSClassFromString(@"SBFluidSwitcherItemContainer");
    if (!switcherVCClass || !itemContainerClass) {
        os_log_error(gLog, "[Anim26] Missing required SpringBoard switcher classes");
        return;
    }

    gConfig = Anim26SanitizedConfig(Anim26DefaultConfig());
    %init(SpringBoardCoreHooks);

    BOOL hasPerform = [switcherVCClass instancesRespondToSelector:@selector(performTransitionWithContext:animated:alongsideAnimationHandler:completion:)];
    BOOL hasCoord = [switcherVCClass instancesRespondToSelector:@selector(layoutStateTransitionCoordinator:transitionDidBeginWithTransitionContext:)];
    BOOL hasLayoutVis = [switcherVCClass instancesRespondToSelector:@selector(_layoutVisibleItemsWithBehaviorMode:completion:)];
    BOOL hasUpdateVis = [switcherVCClass instancesRespondToSelector:@selector(_updateVisibleItemsLayoutAndStyleWithBehaviorMode:completion:)];
    BOOL hasLayoutApp = [switcherVCClass instancesRespondToSelector:@selector(_layoutAppLayout:behaviorMode:completion:)];

    if (hasPerform) %init(SpringBoardPerformTransitionHooks);
    if (hasCoord) %init(SpringBoardCoordinatorHooks);
    if (hasLayoutVis) %init(SpringBoardLayoutModeHooks);
    if (hasUpdateVis) %init(SpringBoardUpdateLayoutModeHooks);
    if (hasLayoutApp) %init(SpringBoardLayoutAppHooks);

    os_log_info(gLog, "[Anim26] Loaded in SpringBoard (perform=%{public}d coord=%{public}d layoutVis=%{public}d updateVis=%{public}d layoutApp=%{public}d)",
                hasPerform, hasCoord, hasLayoutVis, hasUpdateVis, hasLayoutApp);
}
