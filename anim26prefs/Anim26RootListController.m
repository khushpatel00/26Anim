#import "Anim26RootListController.h"
#import "Anim26Config.h"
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

static void Anim26PostReloadNotification(void) {
    CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(),
        (__bridge CFStringRef)kAnim26ReloadNotification,
        NULL,
        NULL,
        YES);
}

@implementation Anim26RootListController

- (void)viewDidLoad {
    [super viewDidLoad];
    Anim26SeedDefaultsIfNeeded();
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
    Anim26PostReloadNotification();
}

- (void)resetDefaults:(id)sender {
    (void)sender;
    CFStringRef domain = (__bridge CFStringRef)kAnim26PrefsDomain;
    NSDictionary<NSString *, id> *defaults = Anim26DefaultPreferencesDictionary();
    for (NSString *key in defaults) {
        CFPreferencesSetAppValue((__bridge CFStringRef)key,
                                 (__bridge CFPropertyListRef)defaults[key],
                                 domain);
    }
    CFPreferencesAppSynchronize(domain);
    [self reloadSpecifiers];
    Anim26PostReloadNotification();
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
