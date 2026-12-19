#import "Anim26TransitionAnalyzer.h"
#if TARGET_OS_IPHONE
#import "Anim26SpringBoardInterfaces.h"
#import <UIKit/UIKit.h>
#endif
#import <string.h>

Anim26TransitionDirection Anim26ClassifyEnvironmentModes(long long fromMode, long long toMode) {
    // Entering Application (3) from Home Screen (1) or App Switcher (2).
    if (toMode == 3 && (fromMode == 1 || fromMode == 2)) {
        return Anim26TransitionDirectionOpening;
    }

    // Leaving Application (3) to Home Screen (1) or App Switcher (2).
    if (fromMode == 3 && (toMode == 1 || toMode == 2)) {
        return Anim26TransitionDirectionClosing;
    }

    return Anim26TransitionDirectionNone;
}

CGPoint Anim26NormalizedOriginForRectInBounds(CGRect iconFrame, CGRect containerBounds, BOOL *outValid) {
    Anim26PositionClassification pos = Anim26ClassifyIconPosition(iconFrame, containerBounds);
    if (outValid) *outValid = pos.hasValidIconFrame;
    return pos.centerDisplacement;
}

#if TARGET_OS_IPHONE
static CGRect Anim26ResolvedSwitcherBounds(SBFluidSwitcherViewController *switcherVC) {
    if (!switcherVC) return CGRectZero;
    if ([switcherVC respondsToSelector:@selector(switcherViewBounds)]) {
        CGRect b = [(id)switcherVC switcherViewBounds];
        if (!CGRectIsEmpty(b) && b.size.width > 1.0 && b.size.height > 1.0) {
            return b;
        }
    }
    if ([switcherVC respondsToSelector:@selector(containerViewBounds)]) {
        CGRect b = [(id)switcherVC containerViewBounds];
        if (!CGRectIsEmpty(b) && b.size.width > 1.0 && b.size.height > 1.0) {
            return b;
        }
    }
    return switcherVC.view.bounds;
}

Anim26TransitionDescriptor Anim26AnalyzeTransition(
    SBFluidSwitcherViewController *switcherVC,
    SBMainDisplayLayoutState *fromState,
    SBMainDisplayLayoutState *toState,
    SBAppLayout *targetAppLayout) {

    Anim26TransitionDescriptor desc;
    memset(&desc, 0, sizeof(desc));
    desc.direction = Anim26TransitionDirectionNone;
    desc.position = Anim26ClassifyIconPosition(CGRectZero, CGRectZero);

    if (!switcherVC || !fromState || !toState) {
        return desc;
    }

    if (UIAccessibilityIsReduceMotionEnabled()) {
        return desc;
    }
    if ([switcherVC respondsToSelector:@selector(isReduceMotionEnabled)] &&
        [switcherVC isReduceMotionEnabled]) {
        return desc;
    }

    if ([switcherVC respondsToSelector:@selector(layoutContext)]) {
        SBFluidSwitcherLayoutContext *layoutContext = switcherVC.layoutContext;
        if (layoutContext && [layoutContext respondsToSelector:@selector(activeGesture)] &&
            layoutContext.activeGesture != nil) {
            return desc;
        }
    }

    long long fromMode = [fromState respondsToSelector:@selector(unlockedEnvironmentMode)]
                             ? fromState.unlockedEnvironmentMode
                             : 0;
    long long toMode = [toState respondsToSelector:@selector(unlockedEnvironmentMode)]
                           ? toState.unlockedEnvironmentMode
                           : 0;

    desc.direction = Anim26ClassifyEnvironmentModes(fromMode, toMode);
    if (desc.direction == Anim26TransitionDirectionNone) {
        return desc;
    }

    desc.isFromSwitcher = (fromMode == SBUnlockedEnvironmentModeSwitcher || toMode == SBUnlockedEnvironmentModeSwitcher);

    SBMainDisplayLayoutState *appState = (desc.direction == Anim26TransitionDirectionOpening) ? toState : fromState;
    if ([appState respondsToSelector:@selector(spaceConfiguration)] && appState.spaceConfiguration > 1) {
        desc.isSplitOrMultiApp = YES;
    }
    if ([appState respondsToSelector:@selector(floatingConfiguration)] && appState.floatingConfiguration > 0) {
        desc.isSplitOrMultiApp = YES;
    }

    CGRect bounds = Anim26ResolvedSwitcherBounds(switcherVC);
    CGRect iconFrame = CGRectZero;
    if (targetAppLayout) {
        if ([switcherVC respondsToSelector:@selector(iconImageFrameForAppLayout:)]) {
            iconFrame = [switcherVC iconImageFrameForAppLayout:targetAppLayout];
        }
        if (CGRectIsEmpty(iconFrame) && [switcherVC respondsToSelector:@selector(homeScreenIconFrameForAppLayout:)]) {
            iconFrame = [switcherVC homeScreenIconFrameForAppLayout:targetAppLayout];
        }
    }

    desc.position = Anim26ClassifyIconPosition(iconFrame, bounds);
    desc.normalizedOrigin = desc.position.centerDisplacement;
    desc.hasValidIconFrame = desc.position.hasValidIconFrame;

    return desc;
}
#endif
