#ifndef ANIM26_POSITION_CLASSIFIER_H
#define ANIM26_POSITION_CLASSIFIER_H

#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, Anim26PrimaryDirection) {
    Anim26PrimaryDirectionCenter = 0,
    Anim26PrimaryDirectionBottom = 1,
    Anim26PrimaryDirectionTop = 2,
    Anim26PrimaryDirectionLeft = 3,
    Anim26PrimaryDirectionRight = 4,
    Anim26PrimaryDirectionTopLeft = 5,
    Anim26PrimaryDirectionTopRight = 6,
    Anim26PrimaryDirectionBottomLeft = 7,
    Anim26PrimaryDirectionBottomRight = 8,
};

typedef struct {
    BOOL hasValidIconFrame;

    // Normalized icon center in [0, 1] x [0, 1] relative to target window/container bounds.
    CGPoint normalizedPoint;

    // Signed displacement from window center in [-1, 1] x [-1, 1].
    CGPoint centerDisplacement;

    // Unit travel direction vector from center toward icon (0, 0 if near exact center).
    CGVector unitDirection;

    // Continuous normalized distances from each window edge in [0, 1] (0 = on edge, 1 = opposite edge).
    CGFloat distanceFromLeft;
    CGFloat distanceFromRight;
    CGFloat distanceFromTop;
    CGFloat distanceFromBottom;

    // Continuous axis weights & directional dominance in [0, 1].
    CGFloat horizontalStrength;
    CGFloat verticalStrength;
    CGFloat radialStrength;       // 0 at center, 1 at corner
    CGFloat directionalWeight;    // smooth ramp 0..1 away from center

    // Continuous edge-leading weights in [0, 1] (smoothly blended, no hard quadrant snaps).
    CGFloat leftEdgeWeight;
    CGFloat rightEdgeWeight;
    CGFloat topEdgeWeight;
    CGFloat bottomEdgeWeight;

    // Diagnostic classification for telemetry/tests (deformation math uses continuous fields above).
    Anim26PrimaryDirection primaryDirection;
} Anim26PositionClassification;

/// Classifies an arbitrary icon frame inside containerBounds into continuous directional metrics.
/// Never fabricates an icon position: when iconFrame is empty/zero/null, sets hasValidIconFrame = NO
/// and returns a symmetric center fallback classification.
Anim26PositionClassification Anim26ClassifyIconPosition(CGRect iconFrame, CGRect containerBounds);

NS_ASSUME_NONNULL_END

#endif /* ANIM26_POSITION_CLASSIFIER_H */
