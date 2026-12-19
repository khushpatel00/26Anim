#import "Anim26TransitionAnalyzer.h"
#import "Anim26SpringBoardInterfaces.h"
#import <UIKit/UIKit.h>

Anim26TransitionDirection Anim26ClassifyEnvironmentModes(long long fromMode, long long toMode) {
    // Entering Application (3) from Home Screen (1) or App Switcher (2).
    if (toMode == SBUnlockedEnvironmentModeApplication &&
        (fromMode == SBUnlockedEnvironmentModeHomeScreen || fromMode == SBUnlockedEnvironmentModeSwitcher)) {
        return Anim26TransitionDirectionOpening;
    }

    // Leaving Application (3) to Home Screen (1) or App Switcher (2).
    if (fromMode == SBUnlockedEnvironmentModeApplication &&
        (toMode == SBUnlockedEnvironmentModeHomeScreen || toMode == SBUnlockedEnvironmentModeSwitcher)) {
        return Anim26TransitionDirectionClosing;
    }

    return Anim26TransitionDirectionNone;
}

CGPoint Anim26NormalizedOriginForRectInBounds(CGRect iconFrame, CGRect containerBounds, BOOL *outValid) {
    if (CGRectIsEmpty(containerBounds) || CGRectIsNull(containerBounds) ||
        containerBounds.size.width <= 1.0 || containerBounds.size.height <= 1.0) {
        if (outValid) *outValid = NO;
        return CGPointMake(0.0, 0.35);
    }

    if (CGRectIsNull(iconFrame) || CGRectIsEmpty(iconFrame) ||
        CGRectEqualToRect(iconFrame, CGRectZero)) {
        if (outValid) *outValid = NO;
        // Center-bottom fallback (feels natural for Spotlight / center zoom / Home button).
        return CGPointMake(0.0, 0.35);
    }

    CGFloat iconCenterX = CGRectGetMidX(iconFrame);
    CGFloat iconCenterY = CGRectGetMidY(iconFrame);
    CGFloat boundsCenterX = CGRectGetMidX(containerBounds);
    CGFloat boundsCenterY = CGRectGetMidY(containerBounds);

    CGFloat halfW = containerBounds.size.width * 0.5;
    CGFloat halfH = containerBounds.size.height * 0.5;

    CGFloat dx = (iconCenterX - boundsCenterX) / halfW;
    CGFloat dy = (iconCenterY - boundsCenterY) / halfH;

    if (dx < -1.0) dx = -1.0;
    if (dx > 1.0) dx = 1.0;
    if (dy < -1.0) dy = -1.0;
    if (dy > 1.0) dy = 1.0;

    if (outValid) *outValid = YES;
    return CGPointMake(dx, dy);
}

Anim26TransitionDescriptor Anim26AnalyzeTransition(
    SBFluidSwitcherViewController *switcherVC,
    SBMainDisplayLayoutState *fromState,
    SBMainDisplayLayoutState *toState,
    SBAppLayout *targetAppLayout) {

    Anim26TransitionDescriptor desc;
    memset(&desc, 0, sizeof(desc));
    desc.direction = Anim26TransitionDirectionNone;
    desc.normalizedOrigin = CGPointMake(0.0, 0.35);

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

    // Space configuration > 1 or floating configuration > 0 indicates Split View / Slide Over on iPad.
    SBMainDisplayLayoutState *appState = (desc.direction == Anim26TransitionDirectionOpening) ? toState : fromState;
    if ([appState respondsToSelector:@selector(spaceConfiguration)] && appState.spaceConfiguration > 1) {
        desc.isSplitOrMultiApp = YES;
    }
    if ([appState respondsToSelector:@selector(floatingConfiguration)] && appState.floatingConfiguration > 0) {
        desc.isSplitOrMultiApp = YES;
    }

    CGRect bounds = switcherVC.view.bounds;
    CGRect iconFrame = CGRectZero;
    if (targetAppLayout) {
        if ([switcherVC respondsToSelector:@selector(iconImageFrameForAppLayout:)]) {
            iconFrame = [switcherVC iconImageFrameForAppLayout:targetAppLayout];
        }
        if (CGRectIsEmpty(iconFrame) && [switcherVC respondsToSelector:@selector(homeScreenIconFrameForAppLayout:)]) {
            iconFrame = [switcherVC homeScreenIconFrameForAppLayout:targetAppLayout];
        }
    }

    BOOL validIcon = NO;
    desc.normalizedOrigin = Anim26NormalizedOriginForRectInBounds(iconFrame, bounds, &validIcon);
    desc.hasValidIconFrame = validIcon;

    return desc;
}
