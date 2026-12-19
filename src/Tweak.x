#import "Anim26ClosingAnimator.h"
#import "Anim26Config.h"
#import "Anim26LayerState.h"
#import "Anim26OpeningAnimator.h"
#import "Anim26SpringBoardInterfaces.h"
#import "Anim26TransitionAnalyzer.h"
#import <objc/runtime.h>

static Anim26Config gConfig;
static const void *kAnim26ArmedStateKey = &kAnim26ArmedStateKey;

@interface Anim26ArmedTransition : NSObject
@property (nonatomic, assign) BOOL inTransitionBegin;
@property (nonatomic, assign) BOOL prepared;
@property (nonatomic, assign) BOOL applied;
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

static void Anim26BeginArming(SBFluidSwitcherViewController *switcherVC) {
    if (!gConfig.enabled || !switcherVC) return;
    Anim26ArmedTransition *armed = [[Anim26ArmedTransition alloc] init];
    armed.inTransitionBegin = YES;
    armed.prepared = NO;
    armed.applied = NO;
    objc_setAssociatedObject(switcherVC, kAnim26ArmedStateKey, armed, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void Anim26PrepareArmedIfNeeded(SBFluidSwitcherViewController *switcherVC) {
    if (!gConfig.enabled || !switcherVC) return;
    Anim26ArmedTransition *armed = Anim26GetArmedTransition(switcherVC);
    if (!armed || armed.prepared) return;
    armed.prepared = YES;

    SBFluidSwitcherLayoutContext *layoutContext = nil;
    if ([switcherVC respondsToSelector:@selector(layoutContext)]) {
        layoutContext = switcherVC.layoutContext;
    }
    if (!layoutContext) {
        Anim26ClearArmedTransition(switcherVC);
        return;
    }

    SBMainDisplayLayoutState *fromState = [layoutContext respondsToSelector:@selector(transitioningFromLayoutState)]
                                              ? layoutContext.transitioningFromLayoutState
                                              : nil;
    SBMainDisplayLayoutState *toState = [layoutContext respondsToSelector:@selector(transitioningToLayoutState)]
                                            ? layoutContext.transitioningToLayoutState
                                            : nil;

    SBAppLayout *targetLayout = nil;
    if (toState && [toState respondsToSelector:@selector(unlockedEnvironmentMode)] &&
        toState.unlockedEnvironmentMode == SBUnlockedEnvironmentModeApplication) {
        targetLayout = [layoutContext respondsToSelector:@selector(transitioningToAppLayout)]
                           ? layoutContext.transitioningToAppLayout
                           : nil;
    } else if (fromState && [fromState respondsToSelector:@selector(unlockedEnvironmentMode)] &&
               fromState.unlockedEnvironmentMode == SBUnlockedEnvironmentModeApplication) {
        targetLayout = [layoutContext respondsToSelector:@selector(transitioningFromAppLayout)]
                           ? layoutContext.transitioningFromAppLayout
                           : nil;
    }

    if (!targetLayout) {
        Anim26ClearArmedTransition(switcherVC);
        return;
    }

    Anim26TransitionDescriptor desc = Anim26AnalyzeTransition(switcherVC, fromState, toState, targetLayout);
    if (desc.direction == Anim26TransitionDirectionNone) {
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
    if (!pageView) return;

    armed.applied = YES;
    if (armed.descriptor.direction == Anim26TransitionDirectionOpening) {
        [Anim26OpeningAnimator animateOpeningForPageView:pageView descriptor:armed.descriptor config:gConfig];
    } else if (armed.descriptor.direction == Anim26TransitionDirectionClosing) {
        [Anim26ClosingAnimator animateClosingForPageView:pageView descriptor:armed.descriptor config:gConfig];
    }
}

%group SpringBoardCoreHooks

%hook SBFluidSwitcherViewController

- (void)layoutStateTransitionCoordinator:(id)coordinator transitionDidBeginWithTransitionContext:(id)context {
    Anim26BeginArming(self);
    %orig;
    // Fallback if _layoutVisibleItemsWithBehaviorMode:completion: was not invoked with animated mode.
    Anim26ApplyIfArmed(self);
    Anim26ArmedTransition *armed = Anim26GetArmedTransition(self);
    if (armed) {
        armed.inTransitionBegin = NO;
    }
}

- (void)layoutStateTransitionCoordinator:(id)coordinator transitionDidEndWithTransitionContext:(id)context {
    SBFluidSwitcherLayoutContext *layoutContext = [self respondsToSelector:@selector(layoutContext)] ? self.layoutContext : nil;
    SBAppLayout *fromLayout = [layoutContext respondsToSelector:@selector(transitioningFromAppLayout)] ? layoutContext.transitioningFromAppLayout : nil;
    SBAppLayout *toLayout = [layoutContext respondsToSelector:@selector(transitioningToAppLayout)] ? layoutContext.transitioningToAppLayout : nil;

    Anim26ClearArmedTransition(self);
    %orig;

    if (fromLayout) {
        UIView *fromPage = Anim26PageViewForItemContainer(Anim26ItemContainerForAppLayout(self, fromLayout));
        if (fromPage) Anim26ClearAnimationsAndPerspectiveForPageView(fromPage);
    }
    if (toLayout && toLayout != fromLayout) {
        UIView *toPage = Anim26PageViewForItemContainer(Anim26ItemContainerForAppLayout(self, toLayout));
        if (toPage) Anim26ClearAnimationsAndPerspectiveForPageView(toPage);
    }
}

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

%group SpringBoardLayoutModeHooks

%hook SBFluidSwitcherViewController

- (void)_layoutVisibleItemsWithBehaviorMode:(long long)mode completion:(id)completion {
    %orig;
    // Behavior mode 1 is non-animated preparation; modes >= 2 represent animated/interactive layout.
    if (mode != 1) {
        Anim26ApplyIfArmed(self);
    }
}

%end

%end // SpringBoardLayoutModeHooks

%ctor {
    NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier];
    if (![bundleID isEqualToString:@"com.apple.springboard"]) {
        return;
    }

    Class switcherVCClass = NSClassFromString(@"SBFluidSwitcherViewController");
    Class itemContainerClass = NSClassFromString(@"SBFluidSwitcherItemContainer");
    if (!switcherVCClass || !itemContainerClass) {
        return;
    }

    gConfig = Anim26SanitizedConfig(Anim26DefaultConfig());
    %init(SpringBoardCoreHooks);

    if ([switcherVCClass instancesRespondToSelector:@selector(_layoutVisibleItemsWithBehaviorMode:completion:)]) {
        %init(SpringBoardLayoutModeHooks);
    }
}
