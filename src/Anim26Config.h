#ifndef ANIM26_CONFIG_H
#define ANIM26_CONFIG_H

#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

extern NSString * const kAnim26PrefsDomain;
extern NSString * const kAnim26ReloadNotification;

typedef struct {
    BOOL enabled;

    // 3D perspective focal distance in points (m34 = -1.0 / perspectiveDistance).
    CGFloat perspectiveDistance;

    // Global multipliers controlled from Settings sliders.
    CGFloat speedMultiplier;           // 1.0 = default, < 1.0 = slower, > 1.0 = faster
    CGFloat tiltMultiplier;            // 1.0 = default, 0.0 = flat, > 1.0 = stronger tilt
    CGFloat deformationStrength;       // 1.0 = default, 0.0 = no mesh/edge squeeze, > 1.0 = stronger squeeze
    CGFloat iconRevealTiming;          // 0.0 = show icon right at start, 0.5 = midway, 1.0 = after animation finishes

    // Opening animation spatial tilt & timing parameters.
    CGFloat openMaxPitchRadians;
    CGFloat openMaxYawRadians;
    CGFloat openBasePitchRadians;
    CGFloat openInitialScaleBoost;
    CGFloat openZDepthOffset;
    CGFloat openDuration;

    // Closing animation spatial tilt & timing parameters (symmetric reverse).
    CGFloat closeMaxPitchRadians;
    CGFloat closeMaxYawRadians;
    CGFloat closeBasePitchRadians;
    CGFloat closeZDepthOffset;
    CGFloat closeDuration;

    // Multi-window / Split View dampening factor (0.0 - 1.0).
    CGFloat splitViewTiltScale;
} Anim26Config;

/// Returns the default tuned configuration for iPad Air 2 (1024x768, 60Hz).
Anim26Config Anim26DefaultConfig(void);

/// Returns default user-facing preference values matching Root.plist.
NSDictionary<NSString *, id> *Anim26DefaultPreferencesDictionary(void);

/// Builds a sanitized Anim26Config from a preferences dictionary.
Anim26Config Anim26ConfigFromDictionary(NSDictionary * _Nullable prefs);

/// Clamps configuration fields into safe visual bounds.
Anim26Config Anim26SanitizedConfig(Anim26Config config);

NS_ASSUME_NONNULL_END

#endif /* ANIM26_CONFIG_H */
