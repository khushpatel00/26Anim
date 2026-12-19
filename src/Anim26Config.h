#ifndef ANIM26_CONFIG_H
#define ANIM26_CONFIG_H

#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef struct {
    BOOL enabled;

    // 3D perspective focal distance in points (m34 = -1.0 / perspectiveDistance).
    CGFloat perspectiveDistance;

    // Opening animation spatial tilt & spring parameters.
    CGFloat openMaxPitchRadians;       // X-axis tilt from vertical icon offset / Dock rise.
    CGFloat openMaxYawRadians;         // Y-axis bank from horizontal icon offset.
    CGFloat openBasePitchRadians;      // Subtle baseline lift pitch even from screen center.
    CGFloat openInitialScaleBoost;     // Subtle intermediate scale factor during unfold.
    CGFloat openZDepthOffset;          // Slight forward Z-lift in points during transition.
    CGFloat openDuration;              // Base timing horizon for keyframe/spring curves.
    CGFloat openSpringMass;
    CGFloat openSpringStiffness;
    CGFloat openSpringDamping;
    CGFloat openSpringInitialVelocity;

    // Closing animation spatial tilt & spring parameters (symmetric reverse).
    CGFloat closeMaxPitchRadians;
    CGFloat closeMaxYawRadians;
    CGFloat closeBasePitchRadians;
    CGFloat closeZDepthOffset;
    CGFloat closeDuration;
    CGFloat closeSpringMass;
    CGFloat closeSpringStiffness;
    CGFloat closeSpringDamping;
    CGFloat closeSpringInitialVelocity;

    // Multi-window / Split View dampening factor (0.0 - 1.0).
    CGFloat splitViewTiltScale;
} Anim26Config;

/// Returns the default tuned configuration for iPad Air 2 (1024x768, 60Hz).
Anim26Config Anim26DefaultConfig(void);

/// Clamps configuration fields into safe visual bounds.
Anim26Config Anim26SanitizedConfig(Anim26Config config);

NS_ASSUME_NONNULL_END

#endif /* ANIM26_CONFIG_H */
