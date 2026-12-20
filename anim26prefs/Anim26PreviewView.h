#import "Anim26Config.h"
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@class Anim26PreviewView;

@protocol Anim26PreviewViewDelegate <NSObject>
@optional
- (void)previewView:(Anim26PreviewView *)previewView didSelectPresetName:(NSString *)presetName;
@end

/// Interactive iPad mini-screen animation demo placed above Settings controls.
/// Tapping any mini app icon opens the simulated app window; pressing the mini
/// physical Home button closes it back into its icon (no drag-to-dismiss).
@interface Anim26PreviewView : UIView

@property (nonatomic, weak, nullable) id<Anim26PreviewViewDelegate> delegate;
@property (nonatomic, assign) Anim26Config config;
@property (nonatomic, assign, readonly) BOOL isAppOpen;

/// Updates live config values used for the next transition and syncs Home/Wallpaper visuals immediately.
- (void)updateWithConfig:(Anim26Config)config activePresetName:(nullable NSString *)presetName;

/// Triggers a demo open or Home-button close depending on current state.
- (void)triggerOpenFromDock;
- (void)triggerCloseViaHomeButton;

@end

NS_ASSUME_NONNULL_END
