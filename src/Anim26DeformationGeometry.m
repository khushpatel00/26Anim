#import "Anim26DeformationGeometry.h"
#import <dlfcn.h>
#import <math.h>
#import <objc/runtime.h>
#import <string.h>

const NSUInteger kAnim26MeshGridDivisions = 6;
const NSUInteger kAnim26MeshVertexCount = 49; // (6 + 1) * (6 + 1)
const NSUInteger kAnim26MeshFaceCount = 36;   // 6 * 6

@interface NSObject (Anim26PrivateCAMeshTransform)
+ (instancetype)meshTransformWithVertexCount:(NSUInteger)vertexCount
                                    vertices:(const Anim26MeshVertex *)vertices
                                   faceCount:(NSUInteger)faceCount
                                       faces:(const Anim26MeshFace *)faces
                          depthNormalization:(NSString *)depthNormalization;
@end

static inline CGFloat Anim26ClampRange(CGFloat v, CGFloat lo, CGFloat hi) {
    if (isnan(v) || isinf(v)) return lo;
    if (v < lo) return lo;
    if (v > hi) return hi;
    return v;
}

static NSString *Anim26DepthNormalizationNoneString(void) {
    static NSString *cached = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        void *qc = dlopen("/System/Library/Frameworks/QuartzCore.framework/QuartzCore", RTLD_LAZY);
        if (qc) {
            NSString * __strong *sym = (NSString * __strong *)dlsym(qc, "kCADepthNormalizationNone");
            if (sym && *sym) {
                cached = *sym;
            }
        }
        if (!cached) {
            cached = @"none";
        }
    });
    return cached;
}

BOOL Anim26SupportsMeshTransform(void) {
    static BOOL supported = NO;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class meshCls = NSClassFromString(@"CAMeshTransform");
        supported = (meshCls != Nil &&
                     [meshCls respondsToSelector:@selector(meshTransformWithVertexCount:vertices:faceCount:faces:depthNormalization:)] &&
                     [CALayer instancesRespondToSelector:NSSelectorFromString(@"setMeshTransform:")]);
    });
    return supported;
}

CGPoint Anim26WarpVertexUV(
    CGPoint uv,
    Anim26PositionClassification pos,
    CGFloat intensity) {
    CGFloat u = Anim26ClampRange(uv.x, 0.0, 1.0);
    CGFloat v = Anim26ClampRange(uv.y, 0.0, 1.0);
    CGFloat k = Anim26ClampRange(intensity, 0.0, 1.5);
    if (k <= 1e-5) {
        return CGPointMake(u, v);
    }

    CGPoint I = pos.hasValidIconFrame ? pos.normalizedPoint : CGPointMake(0.5, 0.5);
    CGFloat hx = pos.unitDirection.dx;
    CGFloat hy = pos.unitDirection.dy;
    CGFloat wDir = pos.hasValidIconFrame ? pos.directionalWeight : 0.0;

    // Continuous directional projection sProj in [0, 1] from trailing edge (0) to leading edge (1).
    CGFloat denom = fabs(hx) + fabs(hy);
    CGFloat sProj = (denom > 1e-5)
                        ? Anim26ClampRange(0.5 + ((u - 0.5) * hx + (v - 0.5) * hy) / denom, 0.0, 1.0)
                        : 0.5;
    CGFloat radial = 1.0 - fmin(1.0, hypot(u - 0.5, v - 0.5) / 0.70710678);
    CGFloat prox = wDir * sProj + (1.0 - wDir) * radial;

    // 1. Transverse funnel pinch: leading edge narrows sharply toward icon line I,
    // while opposite trailing edge remains broad and follows behind.
    CGFloat nx = -hy;
    CGFloat ny = hx;
    CGFloat perp = (u - I.x) * nx + (v - I.y) * ny;
    CGFloat leadProfile = pow(prox, 1.45);
    CGFloat pinchFraction = fmin(0.62, k * (0.04 + 0.44 * leadProfile * wDir + 0.14 * (1.0 - wDir) * prox));

    CGFloat duTrans = -pinchFraction * perp * nx;
    CGFloat dvTrans = -pinchFraction * perp * ny;

    // 2. Axial contraction wave along dHat: compresses interior toward the leading edge
    // while easing the trailing edge inward smoothly (strictly monotonic, no triangle folding).
    CGFloat axialShift = k * wDir * (0.105 * sin((CGFloat)M_PI * prox) + 0.075 * (1.0 - prox));
    // Clamp axialShift cleanly near [0, 1] bounds along travel direction.
    CGFloat duAxial = axialShift * hx;
    CGFloat dvAxial = axialShift * hy;

    // For center fallback (wDir == 0), apply smooth radial inward squeeze.
    CGFloat radialPull = k * (1.0 - wDir) * (0.06 + 0.14 * (1.0 - radial));
    CGFloat duCenter = radialPull * (0.5 - u);
    CGFloat dvCenter = radialPull * (0.5 - v);

    CGFloat outU = Anim26ClampRange(u + duTrans + duAxial + duCenter, 0.0, 1.0);
    CGFloat outV = Anim26ClampRange(v + dvTrans + dvAxial + dvCenter, 0.0, 1.0);
    return CGPointMake(outU, outV);
}

Anim26GeometryFrame Anim26EvaluateGeometryFrame(
    CGFloat intensity,
    Anim26TransitionDescriptor descriptor,
    Anim26Config config,
    CGSize layerSize,
    BOOL isClosing) {
    Anim26GeometryFrame frame;
    memset(&frame, 0, sizeof(frame));

    CGFloat k = Anim26ClampRange(intensity, 0.0, 1.5);
    if (k <= 1e-5) {
        return frame;
    }

    Anim26PositionClassification pos = descriptor.position;
    CGFloat dx = pos.centerDisplacement.x;
    CGFloat dy = pos.centerDisplacement.y;
    CGFloat hx = pos.unitDirection.dx;
    CGFloat hy = pos.unitDirection.dy;
    CGFloat wDir = pos.hasValidIconFrame ? pos.directionalWeight : 0.0;

    CGFloat multiAppFactor = descriptor.isSplitOrMultiApp ? config.splitViewTiltScale : 1.0;
    CGFloat switcherFactor = descriptor.isFromSwitcher ? 0.68 : 1.0;
    CGFloat deformFactor = config.deformationStrength * multiAppFactor * switcherFactor;

    // Non-uniform directional squeeze:
    // Vertical transitions (Top/Bottom) squeeze slightly horizontally while stretching/leading vertically;
    // Horizontal transitions (Left/Right in Landscape) squeeze vertically while leading horizontally;
    // Diagonal transitions (Corners) blend smoothly so both axes contract proportionally.
    CGFloat axisBalance = (fabs(hy) - fabs(hx)) * wDir; // +1 vertical, -1 horizontal, 0 diagonal
    CGFloat squeezeAmp = 0.075 * k * deformFactor;
    CGFloat stretchAmp = 0.025 * k * deformFactor;

    if (isClosing) {
        frame.scaleDeltaX = -squeezeAmp * fmax(0.0, axisBalance) + stretchAmp * fmax(0.0, -axisBalance) - 0.015 * k * deformFactor;
        frame.scaleDeltaY = -squeezeAmp * fmax(0.0, -axisBalance) + stretchAmp * fmax(0.0, axisBalance) - 0.015 * k * deformFactor;
    } else {
        CGFloat openPop = (config.openInitialScaleBoost - 1.0) * k * multiAppFactor * switcherFactor;
        frame.scaleDeltaX = -squeezeAmp * 0.85 * fmax(0.0, axisBalance) + openPop;
        frame.scaleDeltaY = -squeezeAmp * 0.85 * fmax(0.0, -axisBalance) + openPop;
    }

    // Directional translation pulls the leading edge toward the originating icon along dHat.
    CGFloat baseW = (layerSize.width > 1.0) ? layerSize.width : 1024.0;
    CGFloat baseH = (layerSize.height > 1.0) ? layerSize.height : 768.0;
    CGFloat leadFraction = 0.045 * k * deformFactor * wDir;
    frame.translateX = hx * baseW * leadFraction;
    frame.translateY = hy * baseH * leadFraction;

    // Complementary perspective tilt (subtle support rather than replacing deformation).
    CGFloat maxPitch = isClosing ? config.closeMaxPitchRadians : config.openMaxPitchRadians;
    CGFloat maxYaw = isClosing ? config.closeMaxYawRadians : config.openMaxYawRadians;
    CGFloat basePitch = isClosing ? config.closeBasePitchRadians : config.openBasePitchRadians;
    CGFloat zTarget = isClosing ? config.closeZDepthOffset : config.openZDepthOffset;

    CGFloat tiltFactor = k * multiAppFactor * switcherFactor;
    frame.pitchX = ((basePitch * (dy >= -0.15 ? 1.0 : -0.6)) + (dy * maxPitch)) * tiltFactor;
    frame.yawY = (-dx * maxYaw) * tiltFactor;
    frame.zOffset = zTarget * tiltFactor;

    return frame;
}

id Anim26CreateMeshTransform(Anim26PositionClassification pos, CGFloat intensity) {
    if (!Anim26SupportsMeshTransform()) return nil;

    const NSUInteger n = kAnim26MeshGridDivisions;
    const NSUInteger stride = n + 1;
    Anim26MeshVertex vertices[49];
    Anim26MeshFace faces[36];

    for (NSUInteger row = 0; row < stride; row++) {
        CGFloat v = (CGFloat)row / (CGFloat)n;
        for (NSUInteger col = 0; col < stride; col++) {
            CGFloat u = (CGFloat)col / (CGFloat)n;
            CGPoint warped = Anim26WarpVertexUV(CGPointMake(u, v), pos, intensity);
            NSUInteger idx = row * stride + col;
            vertices[idx].from = CGPointMake(u, v);
            vertices[idx].to.x = warped.x;
            vertices[idx].to.y = warped.y;
            vertices[idx].to.z = 0.0;
        }
    }

    NSUInteger faceIdx = 0;
    for (NSUInteger row = 0; row < n; row++) {
        for (NSUInteger col = 0; col < n; col++) {
            unsigned int tl = (unsigned int)(row * stride + col);
            unsigned int tr = (unsigned int)(row * stride + col + 1);
            unsigned int br = (unsigned int)((row + 1) * stride + col + 1);
            unsigned int bl = (unsigned int)((row + 1) * stride + col);
            faces[faceIdx].indices[0] = tl;
            faces[faceIdx].indices[1] = tr;
            faces[faceIdx].indices[2] = br;
            faces[faceIdx].indices[3] = bl;
            faces[faceIdx].weights[0] = 0.0f;
            faces[faceIdx].weights[1] = 0.0f;
            faces[faceIdx].weights[2] = 0.0f;
            faces[faceIdx].weights[3] = 0.0f;
            faceIdx++;
        }
    }

    Class meshCls = NSClassFromString(@"CAMeshTransform");
    return [meshCls meshTransformWithVertexCount:kAnim26MeshVertexCount
                                        vertices:vertices
                                       faceCount:kAnim26MeshFaceCount
                                           faces:faces
                              depthNormalization:Anim26DepthNormalizationNoneString()];
}

id Anim26CreateIdentityMeshTransform(void) {
    Anim26PositionClassification neutral = Anim26ClassifyIconPosition(CGRectZero, CGRectZero);
    return Anim26CreateMeshTransform(neutral, 0.0);
}
