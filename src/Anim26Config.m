#import "Anim26Config.h"
#import <math.h>

NSString * const kAnim26PrefsDomain = @"com.khushcodes.26anim";
NSString * const kAnim26ReloadNotification = @"com.khushcodes.26anim/ReloadPrefs";

static inline CGFloat Anim26ClampCGFloat(CGFloat value, CGFloat minVal, CGFloat maxVal) {
    if (isnan(value) || isinf(value)) return minVal;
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
        .speedMultiplier = 1.0,
        .tiltMultiplier = 1.0,

        .openMaxPitchRadians = Anim26DegToRad(12.5),
        .openMaxYawRadians = Anim26DegToRad(12.5),
        .openBasePitchRadians = Anim26DegToRad(4.8),
        .openInitialScaleBoost = 1.024,
        .openZDepthOffset = 24.0,
        .openDuration = 0.52,

        .closeMaxPitchRadians = Anim26DegToRad(11.5),
        .closeMaxYawRadians = Anim26DegToRad(11.5),
        .closeBasePitchRadians = Anim26DegToRad(4.2),
        .closeZDepthOffset = -20.0,
        .closeDuration = 0.46,

        .splitViewTiltScale = 0.45,
    };
    return cfg;
}

NSDictionary<NSString *, id> *Anim26DefaultPreferencesDictionary(void) {
    return @{
        @"enabled": @YES,
        @"speedMultiplier": @1.0,
        @"tiltMultiplier": @1.0,
        @"openTiltDegrees": @12.5,
        @"closeTiltDegrees": @11.5,
        @"basePitchDegrees": @4.8,
        @"perspectiveDistance": @900.0,
        @"zDepthOffset": @24.0,
        @"scaleBoostPercent": @2.4,
        @"splitViewTiltScale": @0.45,
    };
}

static CGFloat Anim26ReadDouble(NSDictionary *prefs, NSString *key, CGFloat fallback) {
    id val = prefs[key];
    if ([val isKindOfClass:[NSNumber class]] || [val isKindOfClass:[NSString class]]) {
        return (CGFloat)[val doubleValue];
    }
    return fallback;
}

Anim26Config Anim26ConfigFromDictionary(NSDictionary *prefs) {
    Anim26Config cfg = Anim26DefaultConfig();
    if (!prefs || ![prefs isKindOfClass:[NSDictionary class]]) {
        return Anim26SanitizedConfig(cfg);
    }

    id enabledVal = prefs[@"enabled"];
    if ([enabledVal isKindOfClass:[NSNumber class]] || [enabledVal isKindOfClass:[NSString class]]) {
        cfg.enabled = [enabledVal boolValue];
    }

    CGFloat speed = Anim26ClampCGFloat(Anim26ReadDouble(prefs, @"speedMultiplier", 1.0), 0.20, 3.00);
    CGFloat tilt = Anim26ClampCGFloat(Anim26ReadDouble(prefs, @"tiltMultiplier", 1.0), 0.0, 2.50);
    cfg.speedMultiplier = speed;
    cfg.tiltMultiplier = tilt;

    CGFloat openDeg = Anim26ReadDouble(prefs, @"openTiltDegrees", 12.5);
    CGFloat closeDeg = Anim26ReadDouble(prefs, @"closeTiltDegrees", 11.5);
    CGFloat basePitchDeg = Anim26ReadDouble(prefs, @"basePitchDegrees", 4.8);
    CGFloat zDepth = Anim26ReadDouble(prefs, @"zDepthOffset", 24.0);
    CGFloat scalePct = Anim26ReadDouble(prefs, @"scaleBoostPercent", 2.4);

    cfg.perspectiveDistance = Anim26ReadDouble(prefs, @"perspectiveDistance", 900.0);
    cfg.openMaxPitchRadians = Anim26DegToRad(openDeg) * tilt;
    cfg.openMaxYawRadians = Anim26DegToRad(openDeg) * tilt;
    cfg.openBasePitchRadians = Anim26DegToRad(basePitchDeg) * tilt;
    cfg.openZDepthOffset = zDepth;
    cfg.openInitialScaleBoost = 1.0 + (scalePct / 100.0);
    cfg.openDuration = 0.52 / speed;

    cfg.closeMaxPitchRadians = Anim26DegToRad(closeDeg) * tilt;
    cfg.closeMaxYawRadians = Anim26DegToRad(closeDeg) * tilt;
    cfg.closeBasePitchRadians = Anim26DegToRad(basePitchDeg * 0.875) * tilt;
    cfg.closeZDepthOffset = -zDepth * 0.833;
    cfg.closeDuration = 0.46 / speed;

    cfg.splitViewTiltScale = Anim26ReadDouble(prefs, @"splitViewTiltScale", 0.45);

    return Anim26SanitizedConfig(cfg);
}

Anim26Config Anim26SanitizedConfig(Anim26Config cfg) {
    CGFloat maxTiltRad = Anim26DegToRad(36.0);
    cfg.perspectiveDistance = Anim26ClampCGFloat(cfg.perspectiveDistance, 400.0, 4000.0);
    cfg.speedMultiplier = Anim26ClampCGFloat(cfg.speedMultiplier, 0.20, 3.00);
    cfg.tiltMultiplier = Anim26ClampCGFloat(cfg.tiltMultiplier, 0.0, 2.50);

    cfg.openMaxPitchRadians = Anim26ClampCGFloat(cfg.openMaxPitchRadians, 0.0, maxTiltRad);
    cfg.openMaxYawRadians = Anim26ClampCGFloat(cfg.openMaxYawRadians, 0.0, maxTiltRad);
    cfg.openBasePitchRadians = Anim26ClampCGFloat(cfg.openBasePitchRadians, 0.0, maxTiltRad);
    cfg.openInitialScaleBoost = Anim26ClampCGFloat(cfg.openInitialScaleBoost, 0.95, 1.12);
    cfg.openZDepthOffset = Anim26ClampCGFloat(cfg.openZDepthOffset, -80.0, 80.0);
    cfg.openDuration = Anim26ClampCGFloat(cfg.openDuration, 0.12, 3.0);

    cfg.closeMaxPitchRadians = Anim26ClampCGFloat(cfg.closeMaxPitchRadians, 0.0, maxTiltRad);
    cfg.closeMaxYawRadians = Anim26ClampCGFloat(cfg.closeMaxYawRadians, 0.0, maxTiltRad);
    cfg.closeBasePitchRadians = Anim26ClampCGFloat(cfg.closeBasePitchRadians, 0.0, maxTiltRad);
    cfg.closeZDepthOffset = Anim26ClampCGFloat(cfg.closeZDepthOffset, -80.0, 80.0);
    cfg.closeDuration = Anim26ClampCGFloat(cfg.closeDuration, 0.12, 3.0);

    cfg.splitViewTiltScale = Anim26ClampCGFloat(cfg.splitViewTiltScale, 0.0, 1.0);
    return cfg;
}
