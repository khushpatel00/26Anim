#ifndef ANIM26_TRANSITION_ANALYZER_H
#define ANIM26_TRANSITION_ANALYZER_H

#import "Anim26PositionClassifier.h"
#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

@class SBAppLayout;
@class SBFluidSwitcherViewController;
@class SBMainDisplayLayoutState;

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, Anim26TransitionDirection) {
    Anim26TransitionDirectionNone = 0,
    Anim26TransitionDirectionOpening = 1,
    Anim26TransitionDirectionClosing = 2,
};

typedef struct {
    Anim26TransitionDirection direction;
    Anim26PositionClassification position;
    CGPoint normalizedOrigin; // Alias for position.centerDisplacement for backward compatibility
    BOOL isFromSwitcher;
    BOOL isSplitOrMultiApp;
    BOOL hasValidIconFrame;
} Anim26TransitionDescriptor;

/// Pure classification helper from unlocked environment modes.
Anim26TransitionDirection Anim26ClassifyEnvironmentModes(long long fromMode, long long toMode);

/// Computes clamped normalized offset [-1, 1] of iconFrame center relative to containerBounds.
CGPoint Anim26NormalizedOriginForRectInBounds(CGRect iconFrame, CGRect containerBounds, BOOL *outValid);

/// Inspects SpringBoard switcher controller & layout context to produce a transition descriptor.
Anim26TransitionDescriptor Anim26AnalyzeTransition(
    SBFluidSwitcherViewController *switcherVC,
    SBMainDisplayLayoutState * _Nullable fromState,
    SBMainDisplayLayoutState * _Nullable toState,
    SBAppLayout * _Nullable targetAppLayout);

NS_ASSUME_NONNULL_END

#endif /* ANIM26_TRANSITION_ANALYZER_H */
