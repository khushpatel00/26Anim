#import "Anim26ClosingAnimator.h"
#import "Anim26Config.h"
#import "Anim26LayerState.h"
#import "Anim26OpeningAnimator.h"
#import "Anim26SpringBoardInterfaces.h"
#import "Anim26TransitionAnalyzer.h"

static Anim26Config gConfig;

static void Anim26ApplyTransition(SBFluidSwitcherViewController *switcherVC) {
    if (!gConfig.enabled || !switcherVC) return;

    SBFluidSwitcherLayoutContext *layoutContext = nil;
    if ([switcherVC respondsToSelector:@selector(layoutContext)]) {
        layoutContext = switcherVC.layoutContext;
    }
    if (!layoutContext) return;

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

    if (!targetLayout) return;

    Anim26TransitionDescriptor desc = Anim26AnalyzeTransition(switcherVC, fromState, toState, targetLayout);
    if (desc.direction == Anim26TransitionDirectionNone) return;

    SBFluidSwitcherItemContainer *container = Anim26ItemContainerForAppLayout(switcherVC, targetLayout);
    UIView *pageView = Anim26PageViewForItemContainer(container);
    if (!pageView) return;

    if (desc.direction == Anim26TransitionDirectionOpening) {
        [Anim26OpeningAnimator animateOpeningForPageView:pageView descriptor:desc config:gConfig];
    } else if (desc.direction == Anim26TransitionDirectionClosing) {
        [Anim26ClosingAnimator animateClosingForPageView:pageView descriptor:desc config:gConfig];
    }
}

%group SpringBoardHooks

%hook SBFluidSwitcherViewController

- (void)layoutStateTransitionCoordinator:(id)coordinator transitionDidBeginWithTransitionContext:(id)context {
    %orig;
    Anim26ApplyTransition(self);
}

- (void)layoutStateTransitionCoordinator:(id)coordinator transitionDidEndWithTransitionContext:(id)context {
    SBFluidSwitcherLayoutContext *layoutContext = [self respondsToSelector:@selector(layoutContext)] ? self.layoutContext : nil;
    SBAppLayout *fromLayout = [layoutContext respondsToSelector:@selector(transitioningFromAppLayout)] ? layoutContext.transitioningFromAppLayout : nil;
    SBAppLayout *toLayout = [layoutContext respondsToSelector:@selector(transitioningToAppLayout)] ? layoutContext.transitioningToAppLayout : nil;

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

%end // SpringBoardHooks

%ctor {
    NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier];
    if (![bundleID isEqualToString:@"com.apple.springboard"]) {
        return;
    }

    if (!NSClassFromString(@"SBFluidSwitcherViewController") ||
        !NSClassFromString(@"SBFluidSwitcherItemContainer")) {
        return;
    }

    gConfig = Anim26SanitizedConfig(Anim26DefaultConfig());
    %init(SpringBoardHooks);
}
