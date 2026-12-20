#import "Anim26LayerState.h"
#import "Anim26DeformationGeometry.h"
#if TARGET_OS_IPHONE
#import "Anim26SpringBoardInterfaces.h"
#endif
#import <math.h>
#import <objc/runtime.h>

NSString * const kAnim26LayerAnimationKeyPrefix = @"com.khushcodes.26anim.";
NSString * const kAnim26PitchAnimationKey = @"com.khushcodes.26anim.pitchX";
NSString * const kAnim26YawAnimationKey = @"com.khushcodes.26anim.yawY";
NSString * const kAnim26ZOffsetAnimationKey = @"com.khushcodes.26anim.zOffset";
NSString * const kAnim26ScaleAnimationKey = @"com.khushcodes.26anim.scale";
NSString * const kAnim26ScaleXAnimationKey = @"com.khushcodes.26anim.scaleX";
NSString * const kAnim26ScaleYAnimationKey = @"com.khushcodes.26anim.scaleY";
NSString * const kAnim26TranslateXAnimationKey = @"com.khushcodes.26anim.transX";
NSString * const kAnim26TranslateYAnimationKey = @"com.khushcodes.26anim.transY";
NSString * const kAnim26MeshAnimationKey = @"com.khushcodes.26anim.mesh";
NSString * const kAnim26IconOpacityAnimationKey = @"com.khushcodes.26anim.iconOpacity";
NSString * const kAnim26PageOpacityAnimationKey = @"com.khushcodes.26anim.pageOpacity";

static const void *kAnim26SavedSublayerTransformKey = &kAnim26SavedSublayerTransformKey;
static const void *kAnim26LayerGenerationKey = &kAnim26LayerGenerationKey;
static const void *kAnim26OverlayPlanKey = &kAnim26OverlayPlanKey;

@interface Anim26CleanupDelegate : NSObject <CAAnimationDelegate>
@property (nonatomic, weak) CALayer *targetLayer;
@property (nonatomic, assign) NSUInteger generation;
@end

@implementation Anim26CleanupDelegate

- (void)animationDidStop:(CAAnimation *)anim finished:(BOOL)flag {
    (void)anim;
    (void)flag;
    CALayer *layer = self.targetLayer;
    if (!layer) return;

    NSNumber *currentGen = objc_getAssociatedObject(layer, kAnim26LayerGenerationKey);
    if (!currentGen || currentGen.unsignedIntegerValue != self.generation) {
        return;
    }

    if (![layer animationForKey:kAnim26PitchAnimationKey] &&
        ![layer animationForKey:kAnim26ScaleXAnimationKey] &&
        ![layer animationForKey:kAnim26MeshAnimationKey]) {
        // Restore transform/mesh/sublayerTransform immediately when the motion completes,
        // while preserving any forwards-filled closing pageOpacity until container teardown/reuse.
        [layer removeAnimationForKey:kAnim26PitchAnimationKey];
        [layer removeAnimationForKey:kAnim26YawAnimationKey];
        [layer removeAnimationForKey:kAnim26ZOffsetAnimationKey];
        [layer removeAnimationForKey:kAnim26ScaleAnimationKey];
        [layer removeAnimationForKey:kAnim26ScaleXAnimationKey];
        [layer removeAnimationForKey:kAnim26ScaleYAnimationKey];
        [layer removeAnimationForKey:kAnim26TranslateXAnimationKey];
        [layer removeAnimationForKey:kAnim26TranslateYAnimationKey];
        [layer removeAnimationForKey:kAnim26MeshAnimationKey];
        if (Anim26SupportsMeshTransform()) {
            [layer setValue:nil forKey:@"meshTransform"];
        }
        CALayer *parent = layer.superlayer;
        if (parent) {
            NSValue *saved = objc_getAssociatedObject(parent, kAnim26SavedSublayerTransformKey);
            if (saved) {
                parent.sublayerTransform = [saved CATransform3DValue];
                objc_setAssociatedObject(parent, kAnim26SavedSublayerTransformKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        }
    }
}

@end

CGFloat Anim26SmoothStep(CGFloat t) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    return t * t * (3.0 - 2.0 * t);
}

CGFloat Anim26SmootherStep(CGFloat t) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
}

CAKeyframeAnimation *Anim26BuildAdditiveKeyframeAnimation(
    NSString *keyPath,
    CFTimeInterval duration,
    NSArray<NSNumber *> *values) {
    CAKeyframeAnimation *anim = [CAKeyframeAnimation animationWithKeyPath:keyPath];
    anim.values = values;
    anim.duration = duration;
    anim.additive = YES;
    anim.calculationMode = kCAAnimationLinear;
    anim.removedOnCompletion = YES;
    anim.fillMode = kCAFillModeRemoved;
    return anim;
}

CAKeyframeAnimation *Anim26BuildMeshKeyframeAnimation(
    CFTimeInterval duration,
    NSArray *meshValues) {
    CAKeyframeAnimation *anim = [CAKeyframeAnimation animationWithKeyPath:@"meshTransform"];
    anim.values = meshValues;
    anim.duration = duration;
    anim.additive = NO;
    anim.calculationMode = kCAAnimationLinear;
    anim.removedOnCompletion = YES;
    anim.fillMode = kCAFillModeRemoved;
    return anim;
}

void Anim26EnsurePerspectiveOnParentOfLayer(CALayer *pageLayer, CGFloat perspectiveDistance) {
    CALayer *parent = pageLayer.superlayer;
    if (!parent || perspectiveDistance <= 1.0) return;

    if (!objc_getAssociatedObject(parent, kAnim26SavedSublayerTransformKey)) {
        NSValue *saved = [NSValue valueWithCATransform3D:parent.sublayerTransform];
        objc_setAssociatedObject(parent, kAnim26SavedSublayerTransformKey, saved, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    CATransform3D perspective = parent.sublayerTransform;
    perspective.m34 = -1.0 / perspectiveDistance;
    parent.sublayerTransform = perspective;
}

void Anim26ClearAnimationsAndPerspectiveForLayer(CALayer *pageLayer) {
    if (!pageLayer) return;

    NSNumber *prevGen = objc_getAssociatedObject(pageLayer, kAnim26LayerGenerationKey);
    NSUInteger nextGen = (prevGen ? prevGen.unsignedIntegerValue : 0) + 1;
    objc_setAssociatedObject(pageLayer, kAnim26LayerGenerationKey, @(nextGen), OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    [pageLayer removeAnimationForKey:kAnim26PitchAnimationKey];
    [pageLayer removeAnimationForKey:kAnim26YawAnimationKey];
    [pageLayer removeAnimationForKey:kAnim26ZOffsetAnimationKey];
    [pageLayer removeAnimationForKey:kAnim26ScaleAnimationKey];
    [pageLayer removeAnimationForKey:kAnim26ScaleXAnimationKey];
    [pageLayer removeAnimationForKey:kAnim26ScaleYAnimationKey];
    [pageLayer removeAnimationForKey:kAnim26TranslateXAnimationKey];
    [pageLayer removeAnimationForKey:kAnim26TranslateYAnimationKey];
    [pageLayer removeAnimationForKey:kAnim26MeshAnimationKey];
    [pageLayer removeAnimationForKey:kAnim26IconOpacityAnimationKey];
    [pageLayer removeAnimationForKey:kAnim26PageOpacityAnimationKey];

    if (Anim26SupportsMeshTransform()) {
        [pageLayer setValue:nil forKey:@"meshTransform"];
    }

    CALayer *parent = pageLayer.superlayer;
    if (parent) {
        NSValue *saved = objc_getAssociatedObject(parent, kAnim26SavedSublayerTransformKey);
        if (saved) {
            parent.sublayerTransform = [saved CATransform3DValue];
            objc_setAssociatedObject(parent, kAnim26SavedSublayerTransformKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
}

NSArray<NSNumber *> *Anim26BuildIconRevealOpacityValues(
    BOOL isClosing,
    CGFloat revealTiming,
    NSUInteger steps) {
    NSUInteger n = (steps < 4) ? 4 : steps;
    CGFloat r = isnan(revealTiming) || isinf(revealTiming) ? 0.85 : fmax(0.0, fmin(1.0, revealTiming));
    NSMutableArray<NSNumber *> *values = [NSMutableArray arrayWithCapacity:n + 1];

    if (isClosing) {
        // Closing (App -> Icon):
        // Smooth 0.24 cross-dissolve window positioned by r in [0.0, 1.0].
        // r = 0.0 -> [0.00, 0.24], r = 0.5 -> [0.37, 0.61], r = 0.72 -> [0.533, 0.773], r = 1.0 -> [0.74, 0.98]
        CGFloat tStart = 0.74 * r;
        CGFloat tEnd = fmin(0.99, tStart + 0.24);
        CGFloat span = fmax(0.06, tEnd - tStart);
        for (NSUInteger i = 0; i <= n; i++) {
            CGFloat t = (CGFloat)i / (CGFloat)n;
            CGFloat alpha = 0.0;
            if (t >= tEnd) {
                alpha = 1.0;
            } else if (t > tStart || r <= 0.02) {
                CGFloat u = (t - tStart) / span;
                if (u < 0.0) u = 0.0;
                if (u > 1.0) u = 1.0;
                CGFloat base = (r <= 0.02 && i == 0) ? 0.15 : 0.0;
                alpha = base + (1.0 - base) * Anim26SmoothStep(u);
            }
            if (i == n) alpha = 1.0;
            [values addObject:@(alpha)];
        }
    } else {
        // Opening (Icon -> App):
        // r = 1.0 -> clears icon cleanly at launch start [0.00, 0.22]
        // r = 0.5 -> clears icon around midway [0.30, 0.52]
        // r = 0.0 -> keeps icon visible longest [0.60, 0.82]
        CGFloat clearEnd = 0.22 + 0.60 * (1.0 - r);
        CGFloat clearStart = fmax(0.0, clearEnd - 0.22);
        CGFloat span = fmax(0.06, clearEnd - clearStart);
        for (NSUInteger i = 0; i <= n; i++) {
            CGFloat t = (CGFloat)i / (CGFloat)n;
            CGFloat alpha = 0.0;
            if (t <= clearStart) {
                alpha = 1.0;
            } else if (t < clearEnd) {
                CGFloat u = (t - clearStart) / span;
                alpha = 1.0 - Anim26SmoothStep(u);
            } else {
                alpha = 0.0;
            }
            if (i == n) alpha = 0.0;
            [values addObject:@(alpha)];
        }
    }

    return values;
}

NSArray<NSNumber *> *Anim26BuildPageDissolveOpacityValues(
    BOOL isClosing,
    CGFloat revealTiming,
    NSUInteger steps) {
    NSUInteger n = (steps < 4) ? 4 : steps;
    CGFloat r = isnan(revealTiming) || isinf(revealTiming) ? 0.72 : fmax(0.0, fmin(1.0, revealTiming));
    NSMutableArray<NSNumber *> *values = [NSMutableArray arrayWithCapacity:n + 1];

    if (isClosing) {
        // Complementary fade-out of the app window as the icon dissolves in over [tStart, tEnd].
        // Uses pow(s, 1.35) so total perceived coverage remains solid mid-blend before hitting 0.0 cleanly.
        CGFloat tStart = 0.74 * r;
        CGFloat tEnd = fmin(0.99, tStart + 0.24);
        CGFloat span = fmax(0.06, tEnd - tStart);
        for (NSUInteger i = 0; i <= n; i++) {
            CGFloat t = (CGFloat)i / (CGFloat)n;
            CGFloat alpha = 1.0;
            if (t >= tEnd) {
                alpha = 0.0;
            } else if (t > tStart) {
                CGFloat u = fmax(0.0, fmin(1.0, (t - tStart) / span));
                CGFloat s = Anim26SmoothStep(u);
                alpha = 1.0 - pow(s, 1.35);
            }
            if (i == n) alpha = 0.0;
            [values addObject:@(alpha)];
        }
    } else {
        // Complementary bloom of the app window from 0.0 -> 1.0 across [clearStart, clearEnd].
        CGFloat clearEnd = 0.22 + 0.60 * (1.0 - r);
        CGFloat clearStart = fmax(0.0, clearEnd - 0.22);
        CGFloat span = fmax(0.06, clearEnd - clearStart);
        for (NSUInteger i = 0; i <= n; i++) {
            CGFloat t = (CGFloat)i / (CGFloat)n;
            CGFloat alpha = 1.0;
            if (t <= clearStart) {
                alpha = 0.0;
            } else if (t < clearEnd) {
                CGFloat u = fmax(0.0, fmin(1.0, (t - clearStart) / span));
                CGFloat s = Anim26SmoothStep(u);
                alpha = pow(s, 0.75);
            }
            if (i == n) alpha = 1.0;
            [values addObject:@(alpha)];
        }
    }

    return values;
}

void Anim26ApplyIconRevealOpacityToLayer(
    CALayer *iconLayer,
    BOOL isClosing,
    CFTimeInterval duration,
    CGFloat revealTiming) {
    if (!iconLayer || duration <= 0.02) return;
    [iconLayer removeAnimationForKey:kAnim26IconOpacityAnimationKey];

    NSArray<NSNumber *> *values = Anim26BuildIconRevealOpacityValues(isClosing, revealTiming, 16);
    CAKeyframeAnimation *opacityAnim = [CAKeyframeAnimation animationWithKeyPath:@"opacity"];
    opacityAnim.values = values;
    opacityAnim.duration = duration;
    opacityAnim.additive = NO;
    opacityAnim.calculationMode = kCAAnimationLinear;
    opacityAnim.removedOnCompletion = YES;
    opacityAnim.fillMode = kCAFillModeRemoved;
    [iconLayer addAnimation:opacityAnim forKey:kAnim26IconOpacityAnimationKey];
}

void Anim26ClearIconRevealOpacityFromLayer(CALayer *iconLayer) {
    if (!iconLayer) return;
    [iconLayer removeAnimationForKey:kAnim26IconOpacityAnimationKey];
}

void Anim26ApplyPageDissolveOpacityToLayer(
    CALayer *pageLayer,
    BOOL isClosing,
    CFTimeInterval duration,
    CGFloat revealTiming) {
    if (!pageLayer || duration <= 0.02) return;
    [pageLayer removeAnimationForKey:kAnim26PageOpacityAnimationKey];

    NSArray<NSNumber *> *values = Anim26BuildPageDissolveOpacityValues(isClosing, revealTiming, 16);
    CAKeyframeAnimation *opacityAnim = [CAKeyframeAnimation animationWithKeyPath:@"opacity"];
    opacityAnim.values = values;
    opacityAnim.duration = duration;
    opacityAnim.additive = NO;
    opacityAnim.calculationMode = kCAAnimationLinear;
    if (isClosing) {
        // Hold 0.0 through container teardown so pageView never flashes back at t=1.0.
        opacityAnim.removedOnCompletion = NO;
        opacityAnim.fillMode = kCAFillModeForwards;
    } else {
        opacityAnim.removedOnCompletion = YES;
        opacityAnim.fillMode = kCAFillModeRemoved;
    }
    [pageLayer addAnimation:opacityAnim forKey:kAnim26PageOpacityAnimationKey];
}

void Anim26AttachDeformationAnimationsToLayer(
    CALayer *pageLayer,
    CGFloat perspectiveDistance,
    CAKeyframeAnimation *pitchAnim,
    CAKeyframeAnimation *yawAnim,
    CAKeyframeAnimation *zAnim,
    CAKeyframeAnimation *scaleXAnim,
    CAKeyframeAnimation *scaleYAnim,
    CAKeyframeAnimation *transXAnim,
    CAKeyframeAnimation *transYAnim,
    CAKeyframeAnimation *meshAnim) {
    if (!pageLayer) return;

    Anim26ClearAnimationsAndPerspectiveForLayer(pageLayer);
    Anim26EnsurePerspectiveOnParentOfLayer(pageLayer, perspectiveDistance);

    NSNumber *genObj = objc_getAssociatedObject(pageLayer, kAnim26LayerGenerationKey);
    NSUInteger gen = genObj ? genObj.unsignedIntegerValue : 1;

    Anim26CleanupDelegate *delegate = [[Anim26CleanupDelegate alloc] init];
    delegate.targetLayer = pageLayer;
    delegate.generation = gen;
    pitchAnim.delegate = delegate;

    [pageLayer addAnimation:pitchAnim forKey:kAnim26PitchAnimationKey];
    [pageLayer addAnimation:yawAnim forKey:kAnim26YawAnimationKey];
    [pageLayer addAnimation:zAnim forKey:kAnim26ZOffsetAnimationKey];
    [pageLayer addAnimation:scaleXAnim forKey:kAnim26ScaleXAnimationKey];
    [pageLayer addAnimation:scaleYAnim forKey:kAnim26ScaleYAnimationKey];
    [pageLayer addAnimation:transXAnim forKey:kAnim26TranslateXAnimationKey];
    [pageLayer addAnimation:transYAnim forKey:kAnim26TranslateYAnimationKey];

    if (meshAnim && Anim26SupportsMeshTransform()) {
        [pageLayer addAnimation:meshAnim forKey:kAnim26MeshAnimationKey];
    }
}

static inline CGFloat Anim26BlendInterrupted(CGFloat t, CGFloat startVal, CGFloat targetVal) {
    CGFloat blend = 1.0 - Anim26SmoothStep(fmin(1.0, t / 0.25));
    return targetVal + (startVal - targetVal) * blend;
}

void Anim26ApplySampledDeformationToLayerWithReferenceSize(
    CALayer *targetLayer,
    CGSize referenceSize,
    Anim26TransitionDescriptor descriptor,
    Anim26Config config,
    CFTimeInterval duration,
    BOOL isClosing,
    CGFloat (^intensityCurve)(CGFloat t)) {
    if (!targetLayer || !config.enabled || !intensityCurve) return;

    static const NSUInteger kScalarSteps = 16;
    static const NSUInteger kMeshSteps = 8;

    Anim26PresentationSample sample = Anim26SamplePresentationState(targetLayer);
    CGSize layerSize = (referenceSize.width > 1.0 && referenceSize.height > 1.0)
                           ? referenceSize
                           : targetLayer.bounds.size;

    CGFloat multiAppFactor = descriptor.isSplitOrMultiApp ? config.splitViewTiltScale : 1.0;
    CGFloat switcherFactor = descriptor.isFromSwitcher ? 0.68 : 1.0;
    CGFloat meshScaleFactor = config.deformationStrength * multiAppFactor * switcherFactor;

    BOOL hasInterruptPitch = (fabs(sample.pitchX) > 1e-4);
    BOOL hasInterruptYaw = (fabs(sample.yawY) > 1e-4);
    BOOL hasInterruptZ = (fabs(sample.zOffset) > 0.1);
    BOOL hasInterruptX = (fabs(sample.translateX) > 0.5);
    BOOL hasInterruptY = (fabs(sample.translateY) > 0.5);

    NSMutableArray<NSNumber *> *pitchValues = [NSMutableArray arrayWithCapacity:kScalarSteps + 1];
    NSMutableArray<NSNumber *> *yawValues = [NSMutableArray arrayWithCapacity:kScalarSteps + 1];
    NSMutableArray<NSNumber *> *zValues = [NSMutableArray arrayWithCapacity:kScalarSteps + 1];
    NSMutableArray<NSNumber *> *scaleXValues = [NSMutableArray arrayWithCapacity:kScalarSteps + 1];
    NSMutableArray<NSNumber *> *scaleYValues = [NSMutableArray arrayWithCapacity:kScalarSteps + 1];
    NSMutableArray<NSNumber *> *transXValues = [NSMutableArray arrayWithCapacity:kScalarSteps + 1];
    NSMutableArray<NSNumber *> *transYValues = [NSMutableArray arrayWithCapacity:kScalarSteps + 1];

    for (NSUInteger i = 0; i <= kScalarSteps; i++) {
        CGFloat t = (CGFloat)i / (CGFloat)kScalarSteps;
        CGFloat k = intensityCurve(t);
        Anim26GeometryFrame frame = Anim26EvaluateGeometryFrame(k, descriptor, config, layerSize, isClosing);

        [pitchValues addObject:@(hasInterruptPitch ? Anim26BlendInterrupted(t, sample.pitchX, frame.pitchX) : frame.pitchX)];
        [yawValues addObject:@(hasInterruptYaw ? Anim26BlendInterrupted(t, sample.yawY, frame.yawY) : frame.yawY)];
        [zValues addObject:@(hasInterruptZ ? Anim26BlendInterrupted(t, sample.zOffset, frame.zOffset) : frame.zOffset)];
        [scaleXValues addObject:@(frame.scaleDeltaX)];
        [scaleYValues addObject:@(frame.scaleDeltaY)];
        [transXValues addObject:@(hasInterruptX ? Anim26BlendInterrupted(t, sample.translateX, frame.translateX) : frame.translateX)];
        [transYValues addObject:@(hasInterruptY ? Anim26BlendInterrupted(t, sample.translateY, frame.translateY) : frame.translateY)];
    }

    CAKeyframeAnimation *meshAnim = nil;
    // Only apply CAMeshTransform when an actual originating icon frame exists;
    // center/App-Library fallback launches can host backdrop layers during cold start
    // that would warp the Home Screen/Library behind black borders if mesh-warped.
    if (descriptor.hasValidIconFrame && Anim26SupportsMeshTransform() && meshScaleFactor > 1e-4) {
        NSMutableArray *meshValues = [NSMutableArray arrayWithCapacity:kMeshSteps + 1];
        for (NSUInteger i = 0; i <= kMeshSteps; i++) {
            CGFloat t = (CGFloat)i / (CGFloat)kMeshSteps;
            CGFloat k = intensityCurve(t);
            id mesh = Anim26CreateMeshTransform(descriptor.position, k * meshScaleFactor);
            if (mesh) [meshValues addObject:mesh];
        }
        if (meshValues.count == kMeshSteps + 1) {
            meshAnim = Anim26BuildMeshKeyframeAnimation(duration, meshValues);
        }
    }

    Anim26AttachDeformationAnimationsToLayer(
        targetLayer,
        config.perspectiveDistance,
        Anim26BuildAdditiveKeyframeAnimation(@"transform.rotation.x", duration, pitchValues),
        Anim26BuildAdditiveKeyframeAnimation(@"transform.rotation.y", duration, yawValues),
        Anim26BuildAdditiveKeyframeAnimation(@"transform.translation.z", duration, zValues),
        Anim26BuildAdditiveKeyframeAnimation(@"transform.scale.x", duration, scaleXValues),
        Anim26BuildAdditiveKeyframeAnimation(@"transform.scale.y", duration, scaleYValues),
        Anim26BuildAdditiveKeyframeAnimation(@"transform.translation.x", duration, transXValues),
        Anim26BuildAdditiveKeyframeAnimation(@"transform.translation.y", duration, transYValues),
        meshAnim);
}

void Anim26ApplySampledDeformationToLayer(
    CALayer *pageLayer,
    Anim26TransitionDescriptor descriptor,
    Anim26Config config,
    CFTimeInterval duration,
    BOOL isClosing,
    CGFloat (^intensityCurve)(CGFloat t)) {
    if (!pageLayer) return;
    Anim26ApplySampledDeformationToLayerWithReferenceSize(
        pageLayer,
        pageLayer.bounds.size,
        descriptor,
        config,
        duration,
        isClosing,
        intensityCurve);
}

Anim26PresentationSample Anim26SamplePresentationState(CALayer *pageLayer) {
    Anim26PresentationSample sample = {0.0, 0.0, 0.0, 0.0, 0.0, 1.0};
    if (!pageLayer) return sample;

    CALayer *pres = pageLayer.presentationLayer;
    if (!pres) return sample;

    CATransform3D t = pres.transform;
    CGFloat sx = sqrt(t.m11 * t.m11 + t.m12 * t.m12 + t.m13 * t.m13);
    CGFloat sy = sqrt(t.m21 * t.m21 + t.m22 * t.m22 + t.m23 * t.m23);
    if (sx > 0.05 && sy > 0.05) {
        sample.pitchX = atan2(t.m23, t.m33);
        sample.yawY = atan2(-t.m13, sqrt(t.m23 * t.m23 + t.m33 * t.m33));
        sample.scaleMultiplier = (sx + sy) * 0.5;
    }
    sample.translateX = t.m41;
    sample.translateY = t.m42;
    sample.zOffset = t.m43;
    return sample;
}

#if TARGET_OS_IPHONE
static UIView *Anim26FindSubviewOfClass(UIView *root, Class targetClass, int depth) {
    if (!root || !targetClass || depth > 4) return nil;
    if ([root isKindOfClass:targetClass]) return root;
    for (UIView *subview in root.subviews) {
        UIView *found = Anim26FindSubviewOfClass(subview, targetClass, depth + 1);
        if (found) return found;
    }
    return nil;
}

UIView *Anim26PageViewForItemContainer(SBFluidSwitcherItemContainer *container) {
    if (!container) return nil;
    static Class pageViewClass = Nil;
    static Ivar pageViewIvar = NULL;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        pageViewClass = NSClassFromString(@"SBAppSwitcherPageView");
        Class containerCls = NSClassFromString(@"SBFluidSwitcherItemContainer");
        if (containerCls) {
            pageViewIvar = class_getInstanceVariable(containerCls, "_pageView");
        }
    });
    if (!pageViewClass) return nil;

    if (pageViewIvar) {
        id candidate = object_getIvar(container, pageViewIvar);
        if (candidate && [candidate isKindOfClass:pageViewClass]) {
            return (UIView *)candidate;
        }
    }

    return Anim26FindSubviewOfClass(container, pageViewClass, 0);
}

static NSDictionary * _Nullable Anim26VisibleContainersDictionary(
    SBFluidSwitcherViewController *switcherVC) {
    if (!switcherVC) return nil;
    static Ivar containersIvar = NULL;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class vcCls = NSClassFromString(@"SBFluidSwitcherViewController");
        if (vcCls) {
            containersIvar = class_getInstanceVariable(vcCls, "_visibleItemContainers");
        }
    });

    NSDictionary *containers = nil;
    if ([switcherVC respondsToSelector:@selector(visibleItemContainers)]) {
        containers = switcherVC.visibleItemContainers;
    }
    if (![containers isKindOfClass:[NSDictionary class]] && containersIvar) {
        id candidate = object_getIvar(switcherVC, containersIvar);
        if ([candidate isKindOfClass:[NSDictionary class]]) {
            containers = (NSDictionary *)candidate;
        }
    }
    return [containers isKindOfClass:[NSDictionary class]] ? containers : nil;
}

static Class _Nullable Anim26ItemContainerClass(void) {
    static Class containerClass = Nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        containerClass = NSClassFromString(@"SBFluidSwitcherItemContainer");
    });
    return containerClass;
}

SBFluidSwitcherItemContainer *Anim26ItemContainerForAppLayout(
    SBFluidSwitcherViewController *switcherVC,
    id appLayout) {
    if (!switcherVC || !appLayout) return nil;
    NSDictionary *containers = Anim26VisibleContainersDictionary(switcherVC);
    if (!containers) return nil;

    Class containerClass = Anim26ItemContainerClass();
    id container = containers[appLayout];
    if (container && (!containerClass || [container isKindOfClass:containerClass])) {
        return (SBFluidSwitcherItemContainer *)container;
    }
    return nil;
}

void Anim26ClearAnimationsAndPerspectiveForPageView(UIView *pageView) {
    if (!pageView) return;
    Anim26ClearAnimationsAndPerspectiveForLayer(pageView.layer);
}

@interface Anim26OverlayRevealPlan : NSObject
@property (nonatomic, weak, nullable) UIView *pageView;
@property (nonatomic, assign) Anim26TransitionDescriptor descriptor;
@property (nonatomic, assign) Anim26Config config;
@property (nonatomic, assign) BOOL isClosing;
@property (nonatomic, assign) CFTimeInterval duration;
@property (nonatomic, assign) CFTimeInterval startTime;
@property (nonatomic, copy, nullable) Anim26IntensityCurveBlock intensityCurve;
@property (nonatomic, assign) BOOL applied;
@end

@implementation Anim26OverlayRevealPlan
@end

static UIView * _Nullable Anim26IconOverlayViewForContainer(SBFluidSwitcherItemContainer *container) {
    if (!container) return nil;
    static Class overlayClass = Nil;
    static Ivar overlayIvar = NULL;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        overlayClass = NSClassFromString(@"SBFluidSwitcherIconOverlayView");
        Class containerCls = NSClassFromString(@"SBFluidSwitcherItemContainer");
        if (containerCls) {
            overlayIvar = class_getInstanceVariable(containerCls, "_iconOverlayView");
        }
    });
    if (!overlayClass) return nil;
    if (overlayIvar) {
        id candidate = object_getIvar(container, overlayIvar);
        if (candidate && [candidate isKindOfClass:overlayClass]) {
            return (UIView *)candidate;
        }
    }
    return Anim26FindSubviewOfClass(container, overlayClass, 0);
}

static UIView * _Nullable Anim26InnerIconViewForOverlay(UIView *overlayView) {
    if (!overlayView) return nil;
    static Ivar innerIconIvar = NULL;
    static Ivar iconContainerIvar = NULL;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class overlayCls = NSClassFromString(@"SBFluidSwitcherIconOverlayView");
        if (overlayCls) {
            innerIconIvar = class_getInstanceVariable(overlayCls, "_iconOverlayView");
            iconContainerIvar = class_getInstanceVariable(overlayCls, "_iconOverlayContainerView");
        }
    });
    if (innerIconIvar) {
        id candidate = object_getIvar(overlayView, innerIconIvar);
        if ([candidate isKindOfClass:[UIView class]]) {
            return (UIView *)candidate;
        }
    }
    if (iconContainerIvar) {
        id candidate = object_getIvar(overlayView, iconContainerIvar);
        if ([candidate isKindOfClass:[UIView class]]) {
            return (UIView *)candidate;
        }
    }
    return nil;
}

static void Anim26ExecuteUnifiedOverlayMorph(
    UIView *overlayView,
    Anim26OverlayRevealPlan *plan,
    CFTimeInterval remainingDuration) {
    if (!overlayView || !plan || remainingDuration <= 0.02) return;

    UIView *pageView = plan.pageView;
    // Unify geometry: apply the identical spatial transform + mesh onto overlayView so
    // the app window and emerging icon move, tilt, and taper as one card (unless pageView is already inside overlayView).
    if (pageView && ![pageView isDescendantOfView:overlayView] && plan.intensityCurve) {
        Anim26ApplySampledDeformationToLayerWithReferenceSize(
            overlayView.layer,
            pageView.bounds.size,
            plan.descriptor,
            plan.config,
            remainingDuration,
            plan.isClosing,
            plan.intensityCurve);
    }

    // Cross-dissolve icon artwork in lockstep with app pageView opacity so the window turns into the icon.
    UIView *iconTarget = Anim26InnerIconViewForOverlay(overlayView);
    if (iconTarget) {
        Anim26ApplyIconRevealOpacityToLayer(iconTarget.layer, plan.isClosing, remainingDuration, plan.config.iconRevealTiming);
    }
    if (pageView && plan.config.unifiedIconMorph) {
        Anim26ApplyPageDissolveOpacityToLayer(pageView.layer, plan.isClosing, remainingDuration, plan.config.iconRevealTiming);
    }
    plan.applied = YES;
}

void Anim26SyncIconOverlayForContainer(
    SBFluidSwitcherItemContainer *container,
    UIView *pageView,
    Anim26TransitionDescriptor descriptor,
    Anim26Config config,
    BOOL isClosing,
    CFTimeInterval duration,
    Anim26IntensityCurveBlock _Nullable intensityCurve) {
    if (!container) return;

    Anim26OverlayRevealPlan *plan = [[Anim26OverlayRevealPlan alloc] init];
    plan.pageView = pageView;
    plan.descriptor = descriptor;
    plan.config = config;
    plan.isClosing = isClosing;
    plan.duration = duration;
    plan.startTime = CACurrentMediaTime();
    plan.intensityCurve = intensityCurve;
    plan.applied = NO;
    objc_setAssociatedObject(container, kAnim26OverlayPlanKey, plan, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    UIView *overlayView = Anim26IconOverlayViewForContainer(container);
    if (overlayView) {
        Anim26ExecuteUnifiedOverlayMorph(overlayView, plan, duration);
    }
}

void Anim26ApplyIconOverlayIfPlannedForOverlayView(UIView *overlayView) {
    if (!overlayView) return;
    static Class containerClass = Nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        containerClass = NSClassFromString(@"SBFluidSwitcherItemContainer");
    });
    if (!containerClass) return;

    UIView *cursor = overlayView.superview;
    int depth = 0;
    SBFluidSwitcherItemContainer *container = nil;
    while (cursor && depth < 4) {
        if ([cursor isKindOfClass:containerClass]) {
            container = (SBFluidSwitcherItemContainer *)cursor;
            break;
        }
        cursor = cursor.superview;
        depth++;
    }
    if (!container) return;

    Anim26OverlayRevealPlan *plan = objc_getAssociatedObject(container, kAnim26OverlayPlanKey);
    if (!plan || plan.applied) return;

    CFTimeInterval elapsed = CACurrentMediaTime() - plan.startTime;
    if (elapsed < 0.0 || elapsed > 0.28 || elapsed >= plan.duration * 0.5) {
        return;
    }

    CFTimeInterval remaining = fmax(0.08, plan.duration - elapsed);
    Anim26ExecuteUnifiedOverlayMorph(overlayView, plan, remaining);
}

void Anim26ClearAllAnimationsForItemContainer(SBFluidSwitcherItemContainer *container) {
    if (!container) return;
    objc_setAssociatedObject(container, kAnim26OverlayPlanKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    UIView *pageView = Anim26PageViewForItemContainer(container);
    if (pageView) {
        Anim26ClearAnimationsAndPerspectiveForPageView(pageView);
    }

    UIView *overlayView = Anim26IconOverlayViewForContainer(container);
    if (overlayView) {
        Anim26ClearAnimationsAndPerspectiveForLayer(overlayView.layer);
        UIView *iconTarget = Anim26InnerIconViewForOverlay(overlayView);
        if (iconTarget) {
            Anim26ClearIconRevealOpacityFromLayer(iconTarget.layer);
        }
    }
}

void Anim26ClearStaleSwitcherAnimationsExcept(
    SBFluidSwitcherViewController *switcherVC,
    id _Nullable activeAppLayout) {
    NSDictionary *containers = Anim26VisibleContainersDictionary(switcherVC);
    if (!containers.count) return;

    Class containerClass = Anim26ItemContainerClass();
    for (id appLayout in containers) {
        if (activeAppLayout && [appLayout isEqual:activeAppLayout]) {
            continue;
        }
        id container = containers[appLayout];
        if (container && (!containerClass || [container isKindOfClass:containerClass])) {
            Anim26ClearAllAnimationsForItemContainer((SBFluidSwitcherItemContainer *)container);
        }
    }
}

BOOL Anim26PageViewIsReadyForAnimation(UIView *pageView) {
    if (!pageView) return NO;
    CGSize sz = pageView.bounds.size;
    if (sz.width > 1.0 && sz.height > 1.0 && (sz.width <= 10.0 || sz.height <= 10.0)) {
        return NO;
    }
    return YES;
}
#endif
