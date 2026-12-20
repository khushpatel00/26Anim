#import "Anim26ClosingAnimator.h"
#import "Anim26Config.h"
#import "Anim26LayerState.h"
#import "Anim26OpeningAnimator.h"
#import "Anim26SpringBoardInterfaces.h"
#import "Anim26TransitionAnalyzer.h"
#import <CoreFoundation/CoreFoundation.h>
#import <objc/runtime.h>
#import <os/log.h>

static Anim26Config gConfig;
static os_log_t gLog;
static const void *kAnim26ArmedStateKey = &kAnim26ArmedStateKey;
static const void *kAnim26OriginalResponseKey = &kAnim26OriginalResponseKey;
static const void *kAnim26OriginalDampingKey = &kAnim26OriginalDampingKey;

@interface Anim26ArmedTransition : NSObject
@property (nonatomic, assign) BOOL prepared;
@property (nonatomic, assign) BOOL applied;
@property (nonatomic, strong, nullable) id transitionContext;
@property (nonatomic, assign) Anim26TransitionDescriptor descriptor;
@property (nonatomic, weak, nullable) SBAppLayout *targetLayout;
@end

@implementation Anim26ArmedTransition
@end

static void Anim26LoadPreferences(void) {
    CFStringRef domain = (__bridge CFStringRef)kAnim26PrefsDomain;
    CFPreferencesAppSynchronize(domain);
    NSDictionary *prefs = CFBridgingRelease(
        CFPreferencesCopyMultiple(NULL, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    gConfig = Anim26ConfigFromDictionary(prefs);
    if (gLog) {
        os_log_info(gLog, "[Anim26] Reloaded prefs: enabled=%{public}d speed=%{public}.2f deform=%{public}.2f iconReveal=%{public}.2f tilt=%{public}.2f persp=%{public}.0f mesh=%{public}d",
                    gConfig.enabled, (double)gConfig.speedMultiplier, (double)gConfig.deformationStrength,
                    (double)gConfig.iconRevealTiming, (double)gConfig.tiltMultiplier,
                    (double)gConfig.perspectiveDistance, Anim26SupportsMeshTransform());
    }
}

static void Anim26PrefsChangedCallback(CFNotificationCenterRef center,
                                       void *observer,
                                       CFStringRef name,
                                       const void *object,
                                       CFDictionaryRef userInfo) {
    (void)center;
    (void)observer;
    (void)name;
    (void)object;
    (void)userInfo;
    dispatch_async(dispatch_get_main_queue(), ^{
        Anim26LoadPreferences();
    });
}

static SBFFluidBehaviorSettings *Anim26ScaledFluidSettingsWithSpeedAndDamping(
    SBFFluidBehaviorSettings *settings,
    double speed,
    double dampingMultiplier) {
    if (!settings) return nil;
    if ([settings respondsToSelector:@selector(response)] &&
        [settings respondsToSelector:@selector(setResponse:)]) {
        NSNumber *orig = objc_getAssociatedObject(settings, kAnim26OriginalResponseKey);
        if (!orig) {
            double current = settings.response;
            if (current > 0.001) {
                orig = @(current);
                objc_setAssociatedObject(settings, kAnim26OriginalResponseKey, orig, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        }
        if (orig) {
            double baseResponse = orig.doubleValue;
            double safeSpeed = (speed < 0.20) ? 0.20 : speed;
            double targetResponse = baseResponse / safeSpeed;
            if (fabs(settings.response - targetResponse) > 1e-4) {
                settings.response = targetResponse;
            }
        }
    }

    if ([settings respondsToSelector:@selector(dampingRatio)] &&
        [settings respondsToSelector:@selector(setDampingRatio:)]) {
        NSNumber *origDamp = objc_getAssociatedObject(settings, kAnim26OriginalDampingKey);
        if (!origDamp) {
            double currentDamp = settings.dampingRatio;
            if (currentDamp > 0.05) {
                origDamp = @(currentDamp);
                objc_setAssociatedObject(settings, kAnim26OriginalDampingKey, origDamp, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        }
        if (origDamp) {
            double safeMult = (dampingMultiplier < 0.45) ? 0.45 : ((dampingMultiplier > 1.60) ? 1.60 : dampingMultiplier);
            double targetDamp = origDamp.doubleValue * safeMult;
            if (targetDamp < 0.35) targetDamp = 0.35;
            if (targetDamp > 1.80) targetDamp = 1.80;
            if (fabs(settings.dampingRatio - targetDamp) > 1e-4) {
                settings.dampingRatio = targetDamp;
            }
        }
    }
    return settings;
}

static SBFFluidBehaviorSettings *Anim26ScaledFluidSettingsWithSpeed(
    SBFFluidBehaviorSettings *settings,
    double speed) {
    return Anim26ScaledFluidSettingsWithSpeedAndDamping(settings, speed, 1.0);
}

static SBFFluidBehaviorSettings *Anim26ScaledFluidSettings(SBFFluidBehaviorSettings *settings) {
    double speed = gConfig.enabled ? (double)gConfig.speedMultiplier : 1.0;
    double damping = gConfig.enabled ? (double)gConfig.springDampingMultiplier : 1.0;
    return Anim26ScaledFluidSettingsWithSpeedAndDamping(settings, speed, damping);
}

static Anim26ArmedTransition *Anim26GetArmedTransition(SBFluidSwitcherViewController *switcherVC) {
    if (!switcherVC) return nil;
    return objc_getAssociatedObject(switcherVC, kAnim26ArmedStateKey);
}

static void Anim26ClearArmedTransition(SBFluidSwitcherViewController *switcherVC) {
    if (!switcherVC) return;
    objc_setAssociatedObject(switcherVC, kAnim26ArmedStateKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void Anim26BeginArming(SBFluidSwitcherViewController *switcherVC, id context) {
    if (!gConfig.enabled || !switcherVC) return;
    Anim26ArmedTransition *armed = [[Anim26ArmedTransition alloc] init];
    armed.prepared = NO;
    armed.applied = NO;
    armed.transitionContext = context;
    objc_setAssociatedObject(switcherVC, kAnim26ArmedStateKey, armed, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static SBMainDisplayLayoutState *Anim26ExtractFromState(SBFluidSwitcherLayoutContext *layoutContext, id context) {
    if (layoutContext && [layoutContext respondsToSelector:@selector(transitioningFromLayoutState)]) {
        SBMainDisplayLayoutState *s = layoutContext.transitioningFromLayoutState;
        if (s) return s;
    }
    if (context && [context respondsToSelector:@selector(previousLayoutState)]) {
        SBMainDisplayLayoutState *s = [context previousLayoutState];
        if (s) return s;
    }
    if (layoutContext && [layoutContext respondsToSelector:@selector(previousLayoutState)]) {
        return layoutContext.previousLayoutState;
    }
    return nil;
}

static SBMainDisplayLayoutState *Anim26ExtractToState(SBFluidSwitcherLayoutContext *layoutContext, id context) {
    if (layoutContext && [layoutContext respondsToSelector:@selector(transitioningToLayoutState)]) {
        SBMainDisplayLayoutState *s = layoutContext.transitioningToLayoutState;
        if (s) return s;
    }
    if (context && [context respondsToSelector:@selector(layoutState)]) {
        SBMainDisplayLayoutState *s = [context layoutState];
        if (s) return s;
    }
    if (layoutContext && [layoutContext respondsToSelector:@selector(currentLayoutState)]) {
        return layoutContext.currentLayoutState;
    }
    return nil;
}

static void Anim26PrepareArmedIfNeeded(SBFluidSwitcherViewController *switcherVC) {
    if (!gConfig.enabled || !switcherVC) return;
    Anim26ArmedTransition *armed = Anim26GetArmedTransition(switcherVC);
    if (!armed || armed.prepared) return;
    armed.prepared = YES;

    SBFluidSwitcherLayoutContext *layoutContext = [switcherVC respondsToSelector:@selector(layoutContext)]
                                                      ? switcherVC.layoutContext
                                                      : nil;
    id context = armed.transitionContext;

    SBMainDisplayLayoutState *fromState = Anim26ExtractFromState(layoutContext, context);
    SBMainDisplayLayoutState *toState = Anim26ExtractToState(layoutContext, context);

    long long fromMode = (fromState && [fromState respondsToSelector:@selector(unlockedEnvironmentMode)])
                             ? fromState.unlockedEnvironmentMode
                             : 0;
    long long toMode = (toState && [toState respondsToSelector:@selector(unlockedEnvironmentMode)])
                           ? toState.unlockedEnvironmentMode
                           : 0;

    SBAppLayout *targetLayout = nil;
    if (toMode == SBUnlockedEnvironmentModeApplication) {
        if (layoutContext && [layoutContext respondsToSelector:@selector(transitioningToAppLayout)]) {
            targetLayout = layoutContext.transitioningToAppLayout;
        }
        if (!targetLayout && toState && [toState respondsToSelector:@selector(appLayout)]) {
            targetLayout = [toState appLayout];
        }
    } else if (fromMode == SBUnlockedEnvironmentModeApplication) {
        if (layoutContext && [layoutContext respondsToSelector:@selector(transitioningFromAppLayout)]) {
            targetLayout = layoutContext.transitioningFromAppLayout;
        }
        if (!targetLayout && fromState && [fromState respondsToSelector:@selector(appLayout)]) {
            targetLayout = [fromState appLayout];
        }
    }

    if (!targetLayout) {
        Anim26ClearArmedTransition(switcherVC);
        return;
    }

    Anim26TransitionDescriptor desc = Anim26AnalyzeTransition(switcherVC, fromState, toState, targetLayout);
    if (desc.direction == Anim26TransitionDirectionNone) {
        Anim26ClearArmedTransition(switcherVC);
        return;
    }

    armed.descriptor = desc;
    armed.targetLayout = targetLayout;
}

static void Anim26ApplyIfArmed(SBFluidSwitcherViewController *switcherVC) {
    if (!gConfig.enabled || !switcherVC) return;
    Anim26PrepareArmedIfNeeded(switcherVC);

    Anim26ArmedTransition *armed = Anim26GetArmedTransition(switcherVC);
    if (!armed || armed.applied) return;

    SBAppLayout *targetLayout = armed.targetLayout;
    if (!targetLayout) {
        Anim26ClearArmedTransition(switcherVC);
        return;
    }

    SBFluidSwitcherItemContainer *container = Anim26ItemContainerForAppLayout(switcherVC, targetLayout);
    UIView *pageView = Anim26PageViewForItemContainer(container);
    if (!pageView || !Anim26PageViewIsReadyForAnimation(pageView)) return;

    Anim26ClearStaleSwitcherAnimationsExcept(switcherVC, targetLayout);
    armed.applied = YES;
    if (gLog) {
        os_log_info(gLog, "[Anim26] Applying dir=%{public}ld primary=%{public}ld origin=(%{public}.2f, %{public}.2f) validIcon=%{public}d",
                    (long)armed.descriptor.direction,
                    (long)armed.descriptor.position.primaryDirection,
                    (double)armed.descriptor.normalizedOrigin.x,
                    (double)armed.descriptor.normalizedOrigin.y,
                    armed.descriptor.hasValidIconFrame);
    }
    if (armed.descriptor.direction == Anim26TransitionDirectionOpening) {
        [Anim26OpeningAnimator animateOpeningForPageView:pageView descriptor:armed.descriptor config:gConfig];
        Anim26SyncIconOverlayForContainer(
            container,
            pageView,
            armed.descriptor,
            gConfig,
            NO,
            gConfig.openDuration,
            ^CGFloat(CGFloat t) {
                return [Anim26OpeningAnimator evaluateOpeningCurveAtProgress:t startValue:0.68 peakValue:1.0];
            });
    } else if (armed.descriptor.direction == Anim26TransitionDirectionClosing) {
        [Anim26ClosingAnimator animateClosingForPageView:pageView descriptor:armed.descriptor config:gConfig];
        Anim26SyncIconOverlayForContainer(
            container,
            pageView,
            armed.descriptor,
            gConfig,
            YES,
            gConfig.closeDuration,
            ^CGFloat(CGFloat t) {
                return [Anim26ClosingAnimator evaluateClosingCurveAtProgress:t startValue:0.0 peakValue:1.0];
            });
    }
}

%group SpringBoardCoreHooks

%hook SBFluidSwitcherViewController

- (void)_cancelInProcessAnimations {
    Anim26ClearArmedTransition(self);
    Anim26ClearStaleSwitcherAnimationsExcept(self, nil);
    %orig;
}

%end

%hook SBFluidSwitcherItemContainer

- (void)prepareForReuse {
    Anim26ClearAllAnimationsForItemContainer(self);
    %orig;
}

%end

%end // SpringBoardCoreHooks

%group SpringBoardPerformTransitionHooks

%hook SBFluidSwitcherViewController

- (void)performTransitionWithContext:(id)context
                            animated:(bool)animated
           alongsideAnimationHandler:(id)handler
                          completion:(id)completion {
    if (animated) {
        Anim26BeginArming(self, context);
    } else {
        Anim26ClearArmedTransition(self);
    }

    %orig;

    if (animated) {
        Anim26ApplyIfArmed(self);
        Anim26ArmedTransition *armed = Anim26GetArmedTransition(self);
        if (armed && armed.applied) {
            Anim26ClearArmedTransition(self);
        }
    } else {
        Anim26ClearArmedTransition(self);
    }
}

%end

%end // SpringBoardPerformTransitionHooks

%group SpringBoardCoordinatorHooks

%hook SBFluidSwitcherViewController

- (void)layoutStateTransitionCoordinator:(id)coordinator transitionDidBeginWithTransitionContext:(id)context {
    if (!Anim26GetArmedTransition(self)) {
        Anim26BeginArming(self, context);
    }
    %orig;
    Anim26ApplyIfArmed(self);
}

- (void)layoutStateTransitionCoordinator:(id)coordinator transitionDidEndWithTransitionContext:(id)context {
    Anim26ClearArmedTransition(self);
    Anim26ClearStaleSwitcherAnimationsExcept(self, nil);
    %orig;
}

%end

%end // SpringBoardCoordinatorHooks

%group SpringBoardLayoutModeHooks

%hook SBFluidSwitcherViewController

- (void)_layoutVisibleItemsWithBehaviorMode:(long long)mode completion:(id)completion {
    %orig;
    if (mode != 1) {
        Anim26ApplyIfArmed(self);
    }
}

%end

%end // SpringBoardLayoutModeHooks

%group SpringBoardUpdateLayoutModeHooks

%hook SBFluidSwitcherViewController

- (void)_updateVisibleItemsLayoutAndStyleWithBehaviorMode:(long long)mode completion:(id)completion {
    %orig;
    if (mode != 1) {
        Anim26ApplyIfArmed(self);
    }
}

%end

%end // SpringBoardUpdateLayoutModeHooks

%group SpringBoardLayoutAppHooks

%hook SBFluidSwitcherViewController

- (void)_layoutAppLayout:(id)appLayout behaviorMode:(long long)mode completion:(id)completion {
    %orig;
    if (mode != 1) {
        Anim26ApplyIfArmed(self);
    }
}

%end

%end // SpringBoardLayoutAppHooks

%group SpringBoardFluidSpeedHooks

%hook SBFluidSwitcherAnimationSettings

- (id)zoomUpSettings {
    return Anim26ScaledFluidSettings(%orig);
}

- (id)iconZoomDownSettings {
    return Anim26ScaledFluidSettings(%orig);
}

- (id)centerZoomSettings {
    return Anim26ScaledFluidSettings(%orig);
}

- (id)launchAppFromSwitcherSettings {
    return Anim26ScaledFluidSettings(%orig);
}

- (id)appToSwitcherCornerRadiusSettings {
    return Anim26ScaledFluidSettings(%orig);
}

- (id)iconFadeInSettings {
    if (!gConfig.enabled) return Anim26ScaledFluidSettings(%orig);
    // Speed up native icon fade-in when the user wants icon shown early (iconRevealTiming < 0.45),
    // otherwise keep native timing and let kAnim26IconOpacityAnimationKey hold until target reveal.
    double speed = (double)gConfig.speedMultiplier;
    if (gConfig.iconRevealTiming < 0.45) {
        speed = fmax(speed, speed * (1.0 + (0.45 - (double)gConfig.iconRevealTiming) * 2.4));
    }
    return Anim26ScaledFluidSettingsWithSpeed(%orig, speed);
}

- (id)switcherZoomDownIconFadeOutSettings {
    if (!gConfig.enabled) return Anim26ScaledFluidSettings(%orig);
    // Never let icon linger slowly over an opening window when iconRevealTiming is late.
    double speed = (gConfig.iconRevealTiming >= 0.5)
                       ? fmax(1.0, (double)gConfig.speedMultiplier)
                       : (double)gConfig.speedMultiplier;
    return Anim26ScaledFluidSettingsWithSpeed(%orig, speed);
}

- (id)floatingDockIconFadeSettings {
    return Anim26ScaledFluidSettings(%orig);
}

- (id)centerZoomOpacitySettings {
    return Anim26ScaledFluidSettings(%orig);
}

%end

%end // SpringBoardFluidSpeedHooks

%group SpringBoardBackgroundSettingsHooks

%hook SBFluidSwitcherAnimationSettings

- (double)homeScreenScaleInApplication {
    return gConfig.enabled ? (double)gConfig.homeScreenScale : %orig;
}

- (double)wallpaperScaleInApplication {
    return gConfig.enabled ? (double)gConfig.wallpaperScale : %orig;
}

- (double)homeScreenBlurInApplication {
    return gConfig.enabled ? (double)gConfig.homeScreenBlur : %orig;
}

%end

%end // SpringBoardBackgroundSettingsHooks

%group SpringBoardIconOverlayHooks

%hook SBFluidSwitcherIconOverlayView

- (void)didMoveToSuperview {
    %orig;
    if (gConfig.enabled) {
        Anim26ApplyIconOverlayIfPlannedForOverlayView(self);
    }
}

- (void)_setUpIconCrossfadeAnimatableProperty {
    %orig;
    if (gConfig.enabled) {
        Anim26ApplyIconOverlayIfPlannedForOverlayView(self);
    }
}

%end

%end // SpringBoardIconOverlayHooks

%ctor {
    NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier];
    if (![bundleID isEqualToString:@"com.apple.springboard"]) {
        return;
    }

    gLog = os_log_create("com.khushcodes.26anim", "SpringBoard");

    Class switcherVCClass = NSClassFromString(@"SBFluidSwitcherViewController");
    Class itemContainerClass = NSClassFromString(@"SBFluidSwitcherItemContainer");
    if (!switcherVCClass || !itemContainerClass) {
        os_log_error(gLog, "[Anim26] Missing required SpringBoard switcher classes");
        return;
    }

    Anim26LoadPreferences();
    CFNotificationCenterAddObserver(
        CFNotificationCenterGetDarwinNotifyCenter(),
        NULL,
        Anim26PrefsChangedCallback,
        (__bridge CFStringRef)kAnim26ReloadNotification,
        NULL,
        CFNotificationSuspensionBehaviorDeliverImmediately);

    %init(SpringBoardCoreHooks);

    if ([switcherVCClass instancesRespondToSelector:@selector(performTransitionWithContext:animated:alongsideAnimationHandler:completion:)]) {
        %init(SpringBoardPerformTransitionHooks);
    }
    if ([switcherVCClass instancesRespondToSelector:@selector(layoutStateTransitionCoordinator:transitionDidBeginWithTransitionContext:)]) {
        %init(SpringBoardCoordinatorHooks);
    }
    if ([switcherVCClass instancesRespondToSelector:@selector(_layoutVisibleItemsWithBehaviorMode:completion:)]) {
        %init(SpringBoardLayoutModeHooks);
    }
    if ([switcherVCClass instancesRespondToSelector:@selector(_updateVisibleItemsLayoutAndStyleWithBehaviorMode:completion:)]) {
        %init(SpringBoardUpdateLayoutModeHooks);
    }
    if ([switcherVCClass instancesRespondToSelector:@selector(_layoutAppLayout:behaviorMode:completion:)]) {
        %init(SpringBoardLayoutAppHooks);
    }

    Class animSettingsClass = NSClassFromString(@"SBFluidSwitcherAnimationSettings");
    if (animSettingsClass && [animSettingsClass instancesRespondToSelector:@selector(zoomUpSettings)]) {
        %init(SpringBoardFluidSpeedHooks);
    }
    if (animSettingsClass &&
        [animSettingsClass instancesRespondToSelector:@selector(homeScreenScaleInApplication)] &&
        [animSettingsClass instancesRespondToSelector:@selector(wallpaperScaleInApplication)] &&
        [animSettingsClass instancesRespondToSelector:@selector(homeScreenBlurInApplication)]) {
        %init(SpringBoardBackgroundSettingsHooks);
    }

    Class iconOverlayClass = NSClassFromString(@"SBFluidSwitcherIconOverlayView");
    if (iconOverlayClass) {
        %init(SpringBoardIconOverlayHooks);
    }
}
