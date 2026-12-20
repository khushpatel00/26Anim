#ifndef ANIM26_DEFORMATION_GEOMETRY_H
#define ANIM26_DEFORMATION_GEOMETRY_H

#import "Anim26Config.h"
#import "Anim26TransitionAnalyzer.h"
#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>

NS_ASSUME_NONNULL_BEGIN

extern const NSUInteger kAnim26MeshGridDivisions; // 4x4 quads = 25 vertices, 16 faces (subdivisionSteps=1)
extern const NSUInteger kAnim26MeshVertexCount;
extern const NSUInteger kAnim26MeshFaceCount;

typedef struct {
    CGPoint from;
    struct {
        CGFloat x;
        CGFloat y;
        CGFloat z;
    } to;
} Anim26MeshVertex;

typedef struct {
    unsigned int indices[4];
    float weights[4];
} Anim26MeshFace;

typedef struct {
    CGFloat pitchX;
    CGFloat yawY;
    CGFloat zOffset;
    CGFloat scaleDeltaX;
    CGFloat scaleDeltaY;
    CGFloat translateX;
    CGFloat translateY;
} Anim26GeometryFrame;

/// Evaluates the warped normalized vertex position in [0, 1]^2 for source uv in [0, 1]^2
/// at deformation intensity k in [0, 1.5]. Guarantees output stays in [0, 1]^2 (zero clipping).
CGPoint Anim26WarpVertexUV(
    CGPoint uv,
    Anim26PositionClassification pos,
    CGFloat intensity);

/// Evaluates the full complementary layer geometry (non-uniform scale, directional translation,
/// and complementary perspective tilt) at signed intensity k for Opening or Closing.
Anim26GeometryFrame Anim26EvaluateGeometryFrame(
    CGFloat intensity,
    Anim26TransitionDescriptor descriptor,
    Anim26Config config,
    CGSize layerSize,
    BOOL isClosing);

/// Returns YES if QuartzCore CAMeshTransform and CALayer.meshTransform are supported at runtime.
BOOL Anim26SupportsMeshTransform(void);

/// Builds a QuartzCore CAMeshTransform (or returns nil if unsupported) for the given intensity.
id _Nullable Anim26CreateMeshTransform(
    Anim26PositionClassification pos,
    CGFloat intensity);

/// Builds an identity QuartzCore CAMeshTransform matching the exact same 7x7 topology.
id _Nullable Anim26CreateIdentityMeshTransform(void);

NS_ASSUME_NONNULL_END

#endif /* ANIM26_DEFORMATION_GEOMETRY_H */
