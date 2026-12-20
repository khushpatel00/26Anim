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

static const void *kAnim26SavedSublayerTransformKey = &kAnim26SavedSublayerTransformKey;
static const void *kAnim26LayerGenerationKey = &kAnim26LayerGenerationKey;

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
        Anim26ClearAnimationsAndPerspectiveForLayer(layer);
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

void Anim26ApplySampledDeformationToLayer(
    CALayer *pageLayer,
    Anim26TransitionDescriptor descriptor,
    Anim26Config config,
    CFTimeInterval duration,
    BOOL isClosing,
    CGFloat (^intensityCurve)(CGFloat t)) {
    if (!pageLayer || !config.enabled || !intensityCurve) return;

    static const NSUInteger kScalarSteps = 16;
    static const NSUInteger kMeshSteps = 8;

    Anim26PresentationSample sample = Anim26SamplePresentationState(pageLayer);
    CGSize layerSize = pageLayer.bounds.size;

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
        pageLayer,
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
            UIView *pageView = Anim26PageViewForItemContainer((SBFluidSwitcherItemContainer *)container);
            if (pageView) {
                Anim26ClearAnimationsAndPerspectiveForPageView(pageView);
            }
        }
    }
}

BOOL Anim26PageViewIsReadyForAnimation(UIView *pageView) {
    if (!pageView || pageView.hidden || pageView.alpha <= 0.05) return NO;
    CGSize sz = pageView.bounds.size;
    if (sz.width <= 10.0 || sz.height <= 10.0) return NO;
    if ([pageView respondsToSelector:@selector(contentAlpha)]) {
        if ([(SBAppSwitcherPageView *)pageView contentAlpha] <= 0.05) {
            return NO;
        }
    }
    return YES;
}
#endif
