#import "Anim26Config.h"
#import <math.h>

static inline CGFloat Anim26ClampCGFloat(CGFloat value, CGFloat minVal, CGFloat maxVal) {
    if (value < minVal) return minVal;
    if (value > maxVal) return maxVal;
    return value;
}

static inline CGFloat Anim26DegToRad(CGFloat degrees) {
    return degrees * ((CGFloat)M_PI / 180.0);
}

Anim26Config Anim26DefaultConfig(void) {
    Anim26Config cfg = {
        .enabled = YES,
        .perspectiveDistance = 900.0,

        // Opening: distinct iPadOS 26/27 spatial perspective tilt without harsh distortion.
        .openMaxPitchRadians = Anim26DegToRad(12.5),
        .openMaxYawRadians = Anim26DegToRad(12.5),
        .openBasePitchRadians = Anim26DegToRad(4.8),
        .openInitialScaleBoost = 1.024,
        .openZDepthOffset = 24.0,
        .openDuration = 0.52,
        .openSpringMass = 1.0,
        .openSpringStiffness = 290.0,
        .openSpringDamping = 26.0,
        .openSpringInitialVelocity = 0.0,

        // Closing: symmetric fold-away tilt back toward icon/dock origin.
        .closeMaxPitchRadians = Anim26DegToRad(11.5),
        .closeMaxYawRadians = Anim26DegToRad(11.5),
        .closeBasePitchRadians = Anim26DegToRad(4.2),
        .closeZDepthOffset = -20.0,
        .closeDuration = 0.46,
        .closeSpringMass = 1.0,
        .closeSpringStiffness = 310.0,
        .closeSpringDamping = 28.0,
        .closeSpringInitialVelocity = 0.0,

        .splitViewTiltScale = 0.45,
    };
    return cfg;
}

Anim26Config Anim26SanitizedConfig(Anim26Config cfg) {
    CGFloat maxTiltRad = Anim26DegToRad(24.0);
    cfg.perspectiveDistance = Anim26ClampCGFloat(cfg.perspectiveDistance, 450.0, 4000.0);
    cfg.openMaxPitchRadians = Anim26ClampCGFloat(cfg.openMaxPitchRadians, 0.0, maxTiltRad);
    cfg.openMaxYawRadians = Anim26ClampCGFloat(cfg.openMaxYawRadians, 0.0, maxTiltRad);
    cfg.openBasePitchRadians = Anim26ClampCGFloat(cfg.openBasePitchRadians, 0.0, maxTiltRad);
    cfg.openInitialScaleBoost = Anim26ClampCGFloat(cfg.openInitialScaleBoost, 0.95, 1.08);
    cfg.openZDepthOffset = Anim26ClampCGFloat(cfg.openZDepthOffset, -60.0, 60.0);
    cfg.openDuration = Anim26ClampCGFloat(cfg.openDuration, 0.12, 1.25);
    cfg.openSpringMass = Anim26ClampCGFloat(cfg.openSpringMass, 0.2, 5.0);
    cfg.openSpringStiffness = Anim26ClampCGFloat(cfg.openSpringStiffness, 50.0, 1200.0);
    cfg.openSpringDamping = Anim26ClampCGFloat(cfg.openSpringDamping, 5.0, 100.0);

    cfg.closeMaxPitchRadians = Anim26ClampCGFloat(cfg.closeMaxPitchRadians, 0.0, maxTiltRad);
    cfg.closeMaxYawRadians = Anim26ClampCGFloat(cfg.closeMaxYawRadians, 0.0, maxTiltRad);
    cfg.closeBasePitchRadians = Anim26ClampCGFloat(cfg.closeBasePitchRadians, 0.0, maxTiltRad);
    cfg.closeZDepthOffset = Anim26ClampCGFloat(cfg.closeZDepthOffset, -60.0, 60.0);
    cfg.closeDuration = Anim26ClampCGFloat(cfg.closeDuration, 0.12, 1.25);
    cfg.closeSpringMass = Anim26ClampCGFloat(cfg.closeSpringMass, 0.2, 5.0);
    cfg.closeSpringStiffness = Anim26ClampCGFloat(cfg.closeSpringStiffness, 50.0, 1200.0);
    cfg.closeSpringDamping = Anim26ClampCGFloat(cfg.closeSpringDamping, 5.0, 100.0);

    cfg.splitViewTiltScale = Anim26ClampCGFloat(cfg.splitViewTiltScale, 0.0, 1.0);
    return cfg;
}
