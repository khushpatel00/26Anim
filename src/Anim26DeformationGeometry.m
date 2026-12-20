#import "Anim26DeformationGeometry.h"
#import <dlfcn.h>
#import <math.h>
#import <objc/runtime.h>
#import <string.h>

const NSUInteger kAnim26MeshGridDivisions = 4;
const NSUInteger kAnim26MeshVertexCount = 25; // (4 + 1) * (4 + 1)
const NSUInteger kAnim26MeshFaceCount = 16;   // 4 * 4

@interface NSObject (Anim26PrivateCAMeshTransform)
+ (instancetype)meshTransformWithVertexCount:(NSUInteger)vertexCount
                                    vertices:(const Anim26MeshVertex *)vertices
                                   faceCount:(NSUInteger)faceCount
                                       faces:(const Anim26MeshFace *)faces
                          depthNormalization:(NSString *)depthNormalization;
- (void)setSubdivisionSteps:(int)steps;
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

    // 1. Taut transverse funnel taper: leading edge narrows strongly toward icon line I
    // while opposite trailing edge remains broad; capped at <= 54% to avoid triangle foldover.
    CGFloat nx = -hy;
    CGFloat ny = hx;
    CGFloat perp = (u - I.x) * nx + (v - I.y) * ny;
    CGFloat leadProfile = pow(prox, 1.35);
    CGFloat pinchFraction = fmin(0.54, k * (0.04 + 0.42 * leadProfile * wDir + 0.12 * (1.0 - wDir) * prox));

    CGFloat duTrans = -pinchFraction * perp * nx;
    CGFloat dvTrans = -pinchFraction * perp * ny;

    // 2. Crisp monotonic axial leading-edge contraction without U-bowl bowing.
    CGFloat axialShift = k * wDir * (0.068 * prox * (1.0 - 0.55 * prox) + 0.048 * (1.0 - prox));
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
    CGFloat squeezeAmp = 0.135 * k * deformFactor;
    CGFloat stretchAmp = 0.045 * k * deformFactor;

    if (isClosing) {
        frame.scaleDeltaX = -squeezeAmp * fmax(0.0, axisBalance) + stretchAmp * fmax(0.0, -axisBalance) - 0.022 * k * deformFactor;
        frame.scaleDeltaY = -squeezeAmp * fmax(0.0, -axisBalance) + stretchAmp * fmax(0.0, axisBalance) - 0.022 * k * deformFactor;
    } else {
        CGFloat openPop = (config.openInitialScaleBoost - 1.0) * k * multiAppFactor * switcherFactor;
        frame.scaleDeltaX = -squeezeAmp * 0.85 * fmax(0.0, axisBalance) + openPop;
        frame.scaleDeltaY = -squeezeAmp * 0.85 * fmax(0.0, -axisBalance) + openPop;
    }

    // Directional translation pulls the leading edge toward the originating icon along dHat.
    CGFloat baseW = (layerSize.width > 1.0) ? layerSize.width : 1024.0;
    CGFloat baseH = (layerSize.height > 1.0) ? layerSize.height : 768.0;
    CGFloat leadFraction = 0.082 * k * deformFactor * wDir;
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

    static Anim26MeshFace sFaces[16];
    static CGPoint sBaseUV[25];
    static dispatch_once_t topoOnce;
    dispatch_once(&topoOnce, ^{
        const NSUInteger n = 4;
        const NSUInteger stride = 5;
        for (NSUInteger row = 0; row < stride; row++) {
            CGFloat v = (CGFloat)row / (CGFloat)n;
            for (NSUInteger col = 0; col < stride; col++) {
                sBaseUV[row * stride + col] = CGPointMake((CGFloat)col / (CGFloat)n, v);
            }
        }
        NSUInteger fIdx = 0;
        for (NSUInteger row = 0; row < n; row++) {
            for (NSUInteger col = 0; col < n; col++) {
                sFaces[fIdx].indices[0] = (unsigned int)(row * stride + col);
                sFaces[fIdx].indices[1] = (unsigned int)(row * stride + col + 1);
                sFaces[fIdx].indices[2] = (unsigned int)((row + 1) * stride + col + 1);
                sFaces[fIdx].indices[3] = (unsigned int)((row + 1) * stride + col);
                sFaces[fIdx].weights[0] = 0.0f;
                sFaces[fIdx].weights[1] = 0.0f;
                sFaces[fIdx].weights[2] = 0.0f;
                sFaces[fIdx].weights[3] = 0.0f;
                fIdx++;
            }
        }
    });

    Anim26MeshVertex vertices[25];
    for (NSUInteger i = 0; i < 25; i++) {
        CGPoint uv = sBaseUV[i];
        CGPoint warped = Anim26WarpVertexUV(uv, pos, intensity);
        vertices[i].from = uv;
        vertices[i].to.x = warped.x;
        vertices[i].to.y = warped.y;
        vertices[i].to.z = 0.0;
    }

    Class meshCls = NSClassFromString(@"CAMeshTransform");
    id mesh = [meshCls meshTransformWithVertexCount:kAnim26MeshVertexCount
                                           vertices:vertices
                                          faceCount:kAnim26MeshFaceCount
                                              faces:sFaces
                                 depthNormalization:Anim26DepthNormalizationNoneString()];
    if (!mesh) return nil;

    // Override QuartzCore's default subdivisionSteps=-1 (recursive tessellation) with
    // fixed 1-level subdivision (64 smooth quads) to keep A8X GPU frame times near 16.7ms.
    if ([mesh respondsToSelector:@selector(mutableCopyWithZone:)]) {
        id mut = [mesh mutableCopy];
        if (mut && [mut respondsToSelector:@selector(setSubdivisionSteps:)]) {
            [mut setSubdivisionSteps:1];
            id frozen = [mut copy];
            if (frozen) return frozen;
        }
    }
    return mesh;
}

id Anim26CreateIdentityMeshTransform(void) {
    Anim26PositionClassification neutral = Anim26ClassifyIconPosition(CGRectZero, CGRectZero);
    return Anim26CreateMeshTransform(neutral, 0.0);
}
