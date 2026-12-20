#import "Anim26RootListController.h"
#import "Anim26Config.h"
#import "Anim26PreviewView.h"
#import <CoreFoundation/CoreFoundation.h>
#import <Preferences/PSSpecifier.h>
#import <spawn.h>
#import <unistd.h>

extern char **environ;

static void Anim26SeedDefaultsIfNeeded(void) {
    CFStringRef domain = (__bridge CFStringRef)kAnim26PrefsDomain;
    CFPreferencesAppSynchronize(domain);
    NSDictionary<NSString *, id> *defaults = Anim26DefaultPreferencesDictionary();
    for (NSString *key in defaults) {
        CFTypeRef existing = CFPreferencesCopyAppValue((__bridge CFStringRef)key, domain);
        if (!existing) {
            CFPreferencesSetAppValue((__bridge CFStringRef)key,
                                     (__bridge CFPropertyListRef)defaults[key],
                                     domain);
        } else {
            CFRelease(existing);
        }
    }
    CFPreferencesAppSynchronize(domain);
}

static NSDictionary *Anim26CopyCurrentPrefsDictionary(void) {
    CFStringRef domain = (__bridge CFStringRef)kAnim26PrefsDomain;
    CFPreferencesAppSynchronize(domain);
    return CFBridgingRelease(
        CFPreferencesCopyMultiple(NULL, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
}

static void Anim26PostReloadNotification(void) {
    CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(),
        (__bridge CFStringRef)kAnim26ReloadNotification,
        NULL,
        NULL,
        YES);
}

@interface Anim26RootListController () <Anim26PreviewViewDelegate>
@property (nonatomic, strong) Anim26PreviewView *previewView;
@property (nonatomic, copy, nullable) NSString *activePresetName;
@end

@implementation Anim26RootListController

- (void)viewDidLoad {
    [super viewDidLoad];
    Anim26SeedDefaultsIfNeeded();

    _activePresetName = @"ipados26";
    _previewView = [[Anim26PreviewView alloc] initWithFrame:CGRectMake(0.0, 0.0, self.view.bounds.size.width, 286.0)];
    _previewView.delegate = self;
    [self syncPreviewWithPresetName:_activePresetName];
    self.table.tableHeaderView = _previewView;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (_previewView && self.table) {
        CGFloat tableW = self.table.bounds.size.width;
        if (tableW > 100.0 && fabs(_previewView.frame.size.width - tableW) > 1.0) {
            CGSize fit = [_previewView sizeThatFits:CGSizeMake(tableW, 286.0)];
            _previewView.frame = CGRectMake(0.0, 0.0, tableW, fit.height);
            self.table.tableHeaderView = _previewView;
        }
    }
}

- (void)syncPreviewWithPresetName:(nullable NSString *)presetName {
    NSDictionary *prefs = Anim26CopyCurrentPrefsDictionary();
    Anim26Config cfg = Anim26ConfigFromDictionary(prefs);
    [_previewView updateWithConfig:cfg activePresetName:presetName];
}

- (NSArray *)specifiers {
    if (!_specifiers) {
        Anim26SeedDefaultsIfNeeded();
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (id)readPreferenceValue:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    if (key.length > 0) {
        CFStringRef domain = (__bridge CFStringRef)kAnim26PrefsDomain;
        CFTypeRef val = CFPreferencesCopyAppValue((__bridge CFStringRef)key, domain);
        if (val) {
            return CFBridgingRelease(val);
        }
    }
    return [super readPreferenceValue:specifier];
}

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    [super setPreferenceValue:value specifier:specifier];
    NSString *key = [specifier propertyForKey:@"key"];
    if (key.length > 0) {
        CFStringRef domain = (__bridge CFStringRef)kAnim26PrefsDomain;
        CFPreferencesSetAppValue((__bridge CFStringRef)key,
                                 (__bridge CFPropertyListRef)value,
                                 domain);
        CFPreferencesAppSynchronize(domain);
    }
    _activePresetName = @"custom";
    [self syncPreviewWithPresetName:@"custom"];
    Anim26PostReloadNotification();
}

- (void)applyPreferencesDictionary:(NSDictionary<NSString *, id> *)prefs presetName:(nullable NSString *)presetName {
    CFStringRef domain = (__bridge CFStringRef)kAnim26PrefsDomain;
    for (NSString *key in prefs) {
        CFPreferencesSetAppValue((__bridge CFStringRef)key,
                                 (__bridge CFPropertyListRef)prefs[key],
                                 domain);
    }
    CFPreferencesAppSynchronize(domain);
    _activePresetName = presetName;
    [self reloadSpecifiers];
    [self syncPreviewWithPresetName:presetName];
    Anim26PostReloadNotification();
}

- (void)previewView:(Anim26PreviewView *)previewView didSelectPresetName:(NSString *)presetName {
    (void)previewView;
    NSDictionary<NSString *, id> *preset = Anim26PresetDictionary(presetName);
    [self applyPreferencesDictionary:preset presetName:presetName];
}

- (void)resetDefaults:(id)sender {
    (void)sender;
    [self applyPreferencesDictionary:Anim26DefaultPreferencesDictionary() presetName:@"ipados26"];
}

- (void)respring:(id)sender {
    (void)sender;
    pid_t pid = 0;
    if (access("/var/jb/usr/bin/sbreload", X_OK) == 0) {
        char *argv[] = {"sbreload", NULL};
        posix_spawn(&pid, "/var/jb/usr/bin/sbreload", NULL, NULL, argv, environ);
        return;
    }
    const char *killallPath = (access("/var/jb/usr/bin/killall", X_OK) == 0)
                                  ? "/var/jb/usr/bin/killall"
                                  : "/usr/bin/killall";
    char *argv[] = {"killall", "-9", "SpringBoard", NULL};
    posix_spawn(&pid, killallPath, NULL, NULL, argv, environ);
}

@end
