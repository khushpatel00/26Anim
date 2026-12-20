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
        .perspectiveDistance = 1050.0,
        .speedMultiplier = 1.0,
        .springDampingMultiplier = 1.0,
        .tiltMultiplier = 1.0,
        .deformationStrength = 1.0,
        .iconRevealTiming = 0.72,
        .unifiedIconMorph = YES,

        // Complementary perspective tilt (secondary to directional deformation).
        .openMaxPitchRadians = Anim26DegToRad(9.0),
        .openMaxYawRadians = Anim26DegToRad(9.0),
        .openBasePitchRadians = Anim26DegToRad(3.2),
        .openInitialScaleBoost = 1.024,
        .openZDepthOffset = 22.0,
        .openDuration = 0.56,

        .closeMaxPitchRadians = Anim26DegToRad(9.0),
        .closeMaxYawRadians = Anim26DegToRad(9.0),
        .closeBasePitchRadians = Anim26DegToRad(3.2),
        .closeZDepthOffset = -22.0,
        .closeDuration = 0.58,

        .splitViewTiltScale = 0.45,
        .homeScreenScale = 0.90,
        .wallpaperScale = 1.10,
        .homeScreenBlur = 1.00,
    };
    return cfg;
}

NSDictionary<NSString *, id> *Anim26DefaultPreferencesDictionary(void) {
    return @{
        @"enabled": @YES,
        @"speedMultiplier": @1.0,
        @"springDampingMultiplier": @1.0,
        @"tiltMultiplier": @1.0,
        @"deformationStrength": @1.0,
        @"iconRevealTiming": @0.72,
        @"unifiedIconMorph": @YES,
        @"openTiltDegrees": @9.0,
        @"closeTiltDegrees": @9.0,
        @"basePitchDegrees": @3.2,
        @"perspectiveDistance": @1050.0,
        @"zDepthOffset": @22.0,
        @"scaleBoostPercent": @2.4,
        @"splitViewTiltScale": @0.45,
        @"homeScreenScale": @0.90,
        @"wallpaperScale": @1.10,
        @"homeScreenBlur": @1.00,
    };
}

NSDictionary<NSString *, id> *Anim26PresetDictionary(NSString *presetName) {
    NSMutableDictionary<NSString *, id> *merged = [Anim26DefaultPreferencesDictionary() mutableCopy];
    NSString *key = [presetName isKindOfClass:[NSString class]] ? presetName.lowercaseString : @"";

    if ([key isEqualToString:@"classic"]) {
        merged[@"speedMultiplier"] = @1.05;
        merged[@"springDampingMultiplier"] = @1.05;
        merged[@"deformationStrength"] = @0.35;
        merged[@"tiltMultiplier"] = @0.45;
        merged[@"iconRevealTiming"] = @0.60;
        merged[@"unifiedIconMorph"] = @YES;
        merged[@"scaleBoostPercent"] = @1.2;
        merged[@"homeScreenScale"] = @0.92;
        merged[@"wallpaperScale"] = @1.08;
        merged[@"homeScreenBlur"] = @1.00;
    } else if ([key isEqualToString:@"bouncy"]) {
        merged[@"speedMultiplier"] = @0.92;
        merged[@"springDampingMultiplier"] = @0.62;
        merged[@"deformationStrength"] = @1.35;
        merged[@"tiltMultiplier"] = @1.30;
        merged[@"iconRevealTiming"] = @0.78;
        merged[@"unifiedIconMorph"] = @YES;
        merged[@"scaleBoostPercent"] = @4.2;
        merged[@"homeScreenScale"] = @0.84;
        merged[@"wallpaperScale"] = @1.18;
        merged[@"homeScreenBlur"] = @0.70;
    } else if ([key isEqualToString:@"snappy"]) {
        merged[@"speedMultiplier"] = @1.65;
        merged[@"springDampingMultiplier"] = @1.15;
        merged[@"deformationStrength"] = @0.85;
        merged[@"tiltMultiplier"] = @0.90;
        merged[@"iconRevealTiming"] = @0.68;
        merged[@"unifiedIconMorph"] = @YES;
        merged[@"scaleBoostPercent"] = @1.8;
        merged[@"homeScreenScale"] = @0.93;
        merged[@"wallpaperScale"] = @1.06;
        merged[@"homeScreenBlur"] = @0.50;
    }
    return [merged copy];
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
    CGFloat damping = Anim26ClampCGFloat(Anim26ReadDouble(prefs, @"springDampingMultiplier", 1.0), 0.50, 1.50);
    CGFloat tilt = Anim26ClampCGFloat(Anim26ReadDouble(prefs, @"tiltMultiplier", 1.0), 0.0, 2.50);
    CGFloat deform = Anim26ClampCGFloat(Anim26ReadDouble(prefs, @"deformationStrength", 1.0), 0.0, 2.00);
    CGFloat iconReveal = Anim26ClampCGFloat(Anim26ReadDouble(prefs, @"iconRevealTiming", 0.72), 0.0, 1.00);
    cfg.speedMultiplier = speed;
    cfg.springDampingMultiplier = damping;
    cfg.tiltMultiplier = tilt;
    cfg.deformationStrength = deform;
    cfg.iconRevealTiming = iconReveal;

    id unifiedVal = prefs[@"unifiedIconMorph"];
    if ([unifiedVal isKindOfClass:[NSNumber class]] || [unifiedVal isKindOfClass:[NSString class]]) {
        cfg.unifiedIconMorph = [unifiedVal boolValue];
    }

    CGFloat openDeg = Anim26ReadDouble(prefs, @"openTiltDegrees", 9.0);
    CGFloat closeDeg = Anim26ReadDouble(prefs, @"closeTiltDegrees", 9.0);
    CGFloat basePitchDeg = Anim26ReadDouble(prefs, @"basePitchDegrees", 3.2);
    CGFloat zDepth = Anim26ReadDouble(prefs, @"zDepthOffset", 22.0);
    CGFloat scalePct = Anim26ReadDouble(prefs, @"scaleBoostPercent", 2.4);

    cfg.perspectiveDistance = Anim26ReadDouble(prefs, @"perspectiveDistance", 1050.0);
    cfg.openMaxPitchRadians = Anim26DegToRad(openDeg) * tilt;
    cfg.openMaxYawRadians = Anim26DegToRad(openDeg) * tilt;
    cfg.openBasePitchRadians = Anim26DegToRad(basePitchDeg) * tilt;
    cfg.openZDepthOffset = zDepth;
    cfg.openInitialScaleBoost = 1.0 + (scalePct / 100.0);
    cfg.openDuration = 0.56 / speed;

    cfg.closeMaxPitchRadians = Anim26DegToRad(closeDeg) * tilt;
    cfg.closeMaxYawRadians = Anim26DegToRad(closeDeg) * tilt;
    cfg.closeBasePitchRadians = Anim26DegToRad(basePitchDeg) * tilt;
    cfg.closeZDepthOffset = -zDepth;
    cfg.closeDuration = 0.58 / speed;

    cfg.splitViewTiltScale = Anim26ReadDouble(prefs, @"splitViewTiltScale", 0.45);
    cfg.homeScreenScale = Anim26ReadDouble(prefs, @"homeScreenScale", 0.90);
    cfg.wallpaperScale = Anim26ReadDouble(prefs, @"wallpaperScale", 1.10);
    cfg.homeScreenBlur = Anim26ReadDouble(prefs, @"homeScreenBlur", 1.00);

    return Anim26SanitizedConfig(cfg);
}

Anim26Config Anim26SanitizedConfig(Anim26Config cfg) {
    CGFloat maxTiltRad = Anim26DegToRad(36.0);
    cfg.perspectiveDistance = Anim26ClampCGFloat(cfg.perspectiveDistance, 400.0, 4000.0);
    cfg.speedMultiplier = Anim26ClampCGFloat(cfg.speedMultiplier, 0.20, 3.00);
    cfg.springDampingMultiplier = Anim26ClampCGFloat(cfg.springDampingMultiplier, 0.50, 1.50);
    cfg.tiltMultiplier = Anim26ClampCGFloat(cfg.tiltMultiplier, 0.0, 2.50);
    cfg.deformationStrength = Anim26ClampCGFloat(cfg.deformationStrength, 0.0, 2.00);
    cfg.iconRevealTiming = Anim26ClampCGFloat(cfg.iconRevealTiming, 0.0, 1.00);

    cfg.openMaxPitchRadians = Anim26ClampCGFloat(cfg.openMaxPitchRadians, 0.0, maxTiltRad);
    cfg.openMaxYawRadians = Anim26ClampCGFloat(cfg.openMaxYawRadians, 0.0, maxTiltRad);
    cfg.openBasePitchRadians = Anim26ClampCGFloat(cfg.openBasePitchRadians, 0.0, maxTiltRad);
    cfg.openInitialScaleBoost = Anim26ClampCGFloat(cfg.openInitialScaleBoost, 0.95, 1.12);
    cfg.openZDepthOffset = Anim26ClampCGFloat(cfg.openZDepthOffset, -80.0, 80.0);
    cfg.openDuration = Anim26ClampCGFloat(cfg.openDuration, 0.12, 5.0);

    cfg.closeMaxPitchRadians = Anim26ClampCGFloat(cfg.closeMaxPitchRadians, 0.0, maxTiltRad);
    cfg.closeMaxYawRadians = Anim26ClampCGFloat(cfg.closeMaxYawRadians, 0.0, maxTiltRad);
    cfg.closeBasePitchRadians = Anim26ClampCGFloat(cfg.closeBasePitchRadians, 0.0, maxTiltRad);
    cfg.closeZDepthOffset = Anim26ClampCGFloat(cfg.closeZDepthOffset, -80.0, 80.0);
    cfg.closeDuration = Anim26ClampCGFloat(cfg.closeDuration, 0.12, 5.0);

    cfg.splitViewTiltScale = Anim26ClampCGFloat(cfg.splitViewTiltScale, 0.0, 1.0);
    cfg.homeScreenScale = Anim26ClampCGFloat(cfg.homeScreenScale, 0.75, 1.00);
    cfg.wallpaperScale = Anim26ClampCGFloat(cfg.wallpaperScale, 0.95, 1.25);
    cfg.homeScreenBlur = Anim26ClampCGFloat(cfg.homeScreenBlur, 0.0, 1.00);
    return cfg;
}
