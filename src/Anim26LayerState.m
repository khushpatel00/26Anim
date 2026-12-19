#import "Anim26LayerState.h"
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

    // Only restore parent perspective when no newer Anim26 animation has replaced this generation.
    if (![layer animationForKey:kAnim26PitchAnimationKey] &&
        ![layer animationForKey:kAnim26YawAnimationKey] &&
        ![layer animationForKey:kAnim26ZOffsetAnimationKey] &&
        ![layer animationForKey:kAnim26ScaleAnimationKey]) {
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

    CALayer *parent = pageLayer.superlayer;
    if (parent) {
        NSValue *saved = objc_getAssociatedObject(parent, kAnim26SavedSublayerTransformKey);
        if (saved) {
            parent.sublayerTransform = [saved CATransform3DValue];
            objc_setAssociatedObject(parent, kAnim26SavedSublayerTransformKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
}

void Anim26AttachAnimationsToLayer(
    CALayer *pageLayer,
    CGFloat perspectiveDistance,
    CAKeyframeAnimation *pitchAnim,
    CAKeyframeAnimation *yawAnim,
    CAKeyframeAnimation *zAnim,
    CAKeyframeAnimation *scaleAnim) {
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
    [pageLayer addAnimation:scaleAnim forKey:kAnim26ScaleAnimationKey];
}

Anim26PresentationSample Anim26SamplePresentationState(CALayer *pageLayer) {
    Anim26PresentationSample sample = {0.0, 0.0, 0.0, 1.0};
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
    Class pageViewClass = NSClassFromString(@"SBAppSwitcherPageView");
    if (!pageViewClass) return nil;

    Ivar pageViewIvar = class_getInstanceVariable([container class], "_pageView");
    if (pageViewIvar) {
        id candidate = object_getIvar(container, pageViewIvar);
        if (candidate && [candidate isKindOfClass:pageViewClass]) {
            return (UIView *)candidate;
        }
    }

    return Anim26FindSubviewOfClass(container, pageViewClass, 0);
}

SBFluidSwitcherItemContainer *Anim26ItemContainerForAppLayout(
    SBFluidSwitcherViewController *switcherVC,
    id appLayout) {
    if (!switcherVC || !appLayout) return nil;
    NSDictionary *containers = nil;
    if ([switcherVC respondsToSelector:@selector(visibleItemContainers)]) {
        containers = switcherVC.visibleItemContainers;
    }
    if (![containers isKindOfClass:[NSDictionary class]]) {
        Ivar ivar = class_getInstanceVariable([switcherVC class], "_visibleItemContainers");
        if (ivar) {
            id candidate = object_getIvar(switcherVC, ivar);
            if ([candidate isKindOfClass:[NSDictionary class]]) {
                containers = (NSDictionary *)candidate;
            }
        }
    }
    if (!containers) return nil;

    id container = containers[appLayout];
    Class containerClass = NSClassFromString(@"SBFluidSwitcherItemContainer");
    if (container && (!containerClass || [container isKindOfClass:containerClass])) {
        return (SBFluidSwitcherItemContainer *)container;
    }
    return nil;
}

void Anim26ClearAnimationsAndPerspectiveForPageView(UIView *pageView) {
    if (!pageView) return;
    Anim26ClearAnimationsAndPerspectiveForLayer(pageView.layer);
}
#endif
