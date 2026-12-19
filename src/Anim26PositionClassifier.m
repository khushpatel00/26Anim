#import "Anim26PositionClassifier.h"
#import <math.h>
#import <string.h>

static inline CGFloat Anim26Clamp01(CGFloat v) {
    if (isnan(v) || isinf(v)) return 0.5;
    if (v < 0.0) return 0.0;
    if (v > 1.0) return 1.0;
    return v;
}

static inline CGFloat Anim26ClampSigned(CGFloat v) {
    if (isnan(v) || isinf(v)) return 0.0;
    if (v < -1.0) return -1.0;
    if (v > 1.0) return 1.0;
    return v;
}

static Anim26PrimaryDirection Anim26DiagnosticDirection(CGFloat dx, CGFloat dy, BOOL valid) {
    if (!valid) return Anim26PrimaryDirectionCenter;

    CGFloat ax = fabs(dx);
    CGFloat ay = fabs(dy);
    if (ax < 0.14 && ay < 0.14) {
        return Anim26PrimaryDirectionCenter;
    }

    // Diagonal sector when both axes are significant (>= 42% of the dominant axis and >= 0.22).
    if (ax >= 0.22 && ay >= 0.22 && fmin(ax, ay) >= 0.42 * fmax(ax, ay)) {
        if (dx < 0.0 && dy < 0.0) return Anim26PrimaryDirectionTopLeft;
        if (dx > 0.0 && dy < 0.0) return Anim26PrimaryDirectionTopRight;
        if (dx < 0.0 && dy > 0.0) return Anim26PrimaryDirectionBottomLeft;
        return Anim26PrimaryDirectionBottomRight;
    }

    if (ay >= ax) {
        return (dy >= 0.0) ? Anim26PrimaryDirectionBottom : Anim26PrimaryDirectionTop;
    }
    return (dx >= 0.0) ? Anim26PrimaryDirectionRight : Anim26PrimaryDirectionLeft;
}

Anim26PositionClassification Anim26ClassifyIconPosition(CGRect iconFrame, CGRect containerBounds) {
    Anim26PositionClassification c;
    memset(&c, 0, sizeof(c));

    if (CGRectIsEmpty(containerBounds) || CGRectIsNull(containerBounds) ||
        containerBounds.size.width <= 1.0 || containerBounds.size.height <= 1.0 ||
        CGRectIsNull(iconFrame) || CGRectIsEmpty(iconFrame) ||
        CGRectEqualToRect(iconFrame, CGRectZero)) {
        c.hasValidIconFrame = NO;
        c.normalizedPoint = CGPointMake(0.5, 0.5);
        c.centerDisplacement = CGPointZero;
        c.unitDirection = CGVectorMake(0.0, 0.0);
        c.distanceFromLeft = 0.5;
        c.distanceFromRight = 0.5;
        c.distanceFromTop = 0.5;
        c.distanceFromBottom = 0.5;
        c.directionalWeight = 0.0;
        c.primaryDirection = Anim26PrimaryDirectionCenter;
        return c;
    }

    CGFloat u = Anim26Clamp01((CGRectGetMidX(iconFrame) - CGRectGetMinX(containerBounds)) /
                              containerBounds.size.width);
    CGFloat v = Anim26Clamp01((CGRectGetMidY(iconFrame) - CGRectGetMinY(containerBounds)) /
                              containerBounds.size.height);

    CGFloat dx = Anim26ClampSigned(2.0 * u - 1.0);
    CGFloat dy = Anim26ClampSigned(2.0 * v - 1.0);
    CGFloat mag = hypot(dx, dy);

    c.hasValidIconFrame = YES;
    c.normalizedPoint = CGPointMake(u, v);
    c.centerDisplacement = CGPointMake(dx, dy);
    c.unitDirection = (mag > 1e-5) ? CGVectorMake(dx / mag, dy / mag) : CGVectorMake(0.0, 0.0);

    c.distanceFromLeft = u;
    c.distanceFromRight = 1.0 - u;
    c.distanceFromTop = v;
    c.distanceFromBottom = 1.0 - v;

    c.horizontalStrength = fabs(dx);
    c.verticalStrength = fabs(dy);
    c.radialStrength = Anim26Clamp01(mag / sqrt(2.0));
    c.directionalWeight = Anim26Clamp01(mag / 0.22);

    c.leftEdgeWeight = (dx < 0.0) ? -dx : 0.0;
    c.rightEdgeWeight = (dx > 0.0) ? dx : 0.0;
    c.topEdgeWeight = (dy < 0.0) ? -dy : 0.0;
    c.bottomEdgeWeight = (dy > 0.0) ? dy : 0.0;

    c.primaryDirection = Anim26DiagnosticDirection(dx, dy, YES);
    return c;
}
