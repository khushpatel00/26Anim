#import "Anim26PreviewView.h"
#import "Anim26ClosingAnimator.h"
#import "Anim26DeformationGeometry.h"
#import "Anim26LayerState.h"
#import "Anim26OpeningAnimator.h"
#import "Anim26PositionClassifier.h"
#import "Anim26TransitionAnalyzer.h"
#import <QuartzCore/QuartzCore.h>
#import <math.h>

@interface Anim26PreviewIconButton : UIButton
@property (nonatomic, copy) NSString *positionTitle;
@property (nonatomic, strong) UIColor *iconTint;
@property (nonatomic, copy) NSString *symbolTitle;
@end

@implementation Anim26PreviewIconButton
@end

@interface Anim26PreviewView ()
@property (nonatomic, strong) UIView *cardContainer;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIButton *autoLoopButton;
@property (nonatomic, strong) UISegmentedControl *presetControl;
@property (nonatomic, strong) UILabel *hintLabel;

@property (nonatomic, strong) UIView *ipadBezelView;
@property (nonatomic, strong) UIView *screenView;
@property (nonatomic, strong) UIButton *homeButton;

@property (nonatomic, strong) UIView *wallpaperView;
@property (nonatomic, strong) CAGradientLayer *wallpaperGradient;
@property (nonatomic, strong) UIVisualEffectView *blurOverlayView;
@property (nonatomic, strong) UIView *homeGridView;
@property (nonatomic, strong) UIView *dockView;
@property (nonatomic, strong) NSArray<Anim26PreviewIconButton *> *iconButtons;
@property (nonatomic, strong) Anim26PreviewIconButton *dockPrimaryButton;

@property (nonatomic, strong) UIView *demoCardHost;
@property (nonatomic, strong) UIView *demoPageView;
@property (nonatomic, strong) UIView *demoAppHeaderView;
@property (nonatomic, strong) UILabel *demoAppTitleLabel;
@property (nonatomic, strong) UIView *demoOverlayView;
@property (nonatomic, strong) UIView *demoOverlayIconBox;
@property (nonatomic, strong) UILabel *demoOverlayGlyphLabel;

@property (nonatomic, weak, nullable) Anim26PreviewIconButton *activeIconButton;
@property (nonatomic, assign, readwrite) BOOL isAppOpen;
@property (nonatomic, assign) BOOL autoLoopEnabled;
@property (nonatomic, assign) NSUInteger animGeneration;
@end

@implementation Anim26PreviewView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _config = Anim26DefaultConfig();
        [self buildHierarchy];
        [self updateStatusText:@"Tap any icon to open"];
    }
    return self;
}

- (void)buildHierarchy {
    self.backgroundColor = [UIColor clearColor];

    _cardContainer = [[UIView alloc] initWithFrame:CGRectZero];
    _cardContainer.backgroundColor = [UIColor secondarySystemGroupedBackgroundColor];
    _cardContainer.layer.cornerRadius = 16.0;
    _cardContainer.layer.cornerCurve = kCACornerCurveContinuous;
    [self addSubview:_cardContainer];

    _statusLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _statusLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
    _statusLabel.textColor = [UIColor labelColor];
    [_cardContainer addSubview:_statusLabel];

    _autoLoopButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _autoLoopButton.titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
    [_autoLoopButton setTitle:@"Loop: Off" forState:UIControlStateNormal];
    _autoLoopButton.layer.cornerRadius = 11.0;
    _autoLoopButton.backgroundColor = [UIColor tertiarySystemFillColor];
    [_autoLoopButton setTitleColor:[UIColor secondaryLabelColor] forState:UIControlStateNormal];
    [_autoLoopButton addTarget:self action:@selector(toggleAutoLoop:) forControlEvents:UIControlEventTouchUpInside];
    [_cardContainer addSubview:_autoLoopButton];

    // Miniature iPad Landscape Bezel + Physical Home Button (no drag gesture to dismiss)
    _ipadBezelView = [[UIView alloc] initWithFrame:CGRectZero];
    _ipadBezelView.backgroundColor = [UIColor colorWithRed:0.09 green:0.10 blue:0.12 alpha:1.0];
    _ipadBezelView.layer.cornerRadius = 18.0;
    _ipadBezelView.layer.cornerCurve = kCACornerCurveContinuous;
    _ipadBezelView.layer.borderWidth = 1.5;
    _ipadBezelView.layer.borderColor = [UIColor colorWithWhite:0.35 alpha:0.65].CGColor;
    [_cardContainer addSubview:_ipadBezelView];

    _screenView = [[UIView alloc] initWithFrame:CGRectZero];
    _screenView.backgroundColor = [UIColor blackColor];
    _screenView.clipsToBounds = YES;
    _screenView.layer.cornerRadius = 8.0;
    _screenView.layer.cornerCurve = kCACornerCurveContinuous;
    [_ipadBezelView addSubview:_screenView];

    _homeButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _homeButton.backgroundColor = [UIColor colorWithWhite:0.06 alpha:1.0];
    _homeButton.layer.cornerRadius = 12.0;
    _homeButton.layer.borderWidth = 1.5;
    _homeButton.layer.borderColor = [UIColor colorWithWhite:0.45 alpha:0.8].CGColor;
    _homeButton.accessibilityLabel = @"Preview Home Button";
    [_homeButton addTarget:self action:@selector(homeButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
    UIView *homeGlyph = [[UIView alloc] initWithFrame:CGRectMake(7.5, 7.5, 9.0, 9.0)];
    homeGlyph.userInteractionEnabled = NO;
    homeGlyph.layer.cornerRadius = 2.2;
    homeGlyph.layer.borderWidth = 1.1;
    homeGlyph.layer.borderColor = [UIColor colorWithWhite:0.62 alpha:0.9].CGColor;
    [_homeButton addSubview:homeGlyph];
    [_ipadBezelView addSubview:_homeButton];

    // Mini Wallpaper + Blur + Home Grid
    _wallpaperView = [[UIView alloc] initWithFrame:CGRectZero];
    _wallpaperGradient = [CAGradientLayer layer];
    _wallpaperGradient.colors = @[
        (id)[UIColor colorWithRed:0.14 green:0.30 blue:0.66 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.33 green:0.20 blue:0.58 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.82 green:0.35 blue:0.48 alpha:1.0].CGColor,
    ];
    _wallpaperGradient.startPoint = CGPointMake(0.0, 0.0);
    _wallpaperGradient.endPoint = CGPointMake(1.0, 1.0);
    [_wallpaperView.layer addSublayer:_wallpaperGradient];
    [_screenView addSubview:_wallpaperView];

    _blurOverlayView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleDark]];
    _blurOverlayView.alpha = 0.0;
    _blurOverlayView.userInteractionEnabled = NO;
    [_screenView addSubview:_blurOverlayView];

    _homeGridView = [[UIView alloc] initWithFrame:CGRectZero];
    [_screenView addSubview:_homeGridView];

    _dockView = [[UIView alloc] initWithFrame:CGRectZero];
    _dockView.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.22];
    _dockView.layer.cornerRadius = 9.0;
    _dockView.layer.cornerCurve = kCACornerCurveContinuous;
    [_homeGridView addSubview:_dockView];

    NSArray *defs = @[
        @{@"title": @"Top-Left",   @"glyph": @"N",  @"r": @0.96, @"g": @0.37, @"b": @0.36},
        @{@"title": @"Top-Right",  @"glyph": @"S",  @"r": @0.18, @"g": @0.56, @"b": @0.98},
        @{@"title": @"Left Edge",  @"glyph": @"M",  @"r": @0.20, @"g": @0.78, @"b": @0.42},
        @{@"title": @"Right Edge", @"glyph": @"TV", @"r": @0.68, @"g": @0.34, @"b": @0.86},
        @{@"title": @"Bottom Dock",@"glyph": @"26", @"r": @0.35, @"g": @0.34, @"b": @0.84},
    ];
    NSMutableArray<Anim26PreviewIconButton *> *btns = [NSMutableArray arrayWithCapacity:defs.count];
    for (NSUInteger i = 0; i < defs.count; i++) {
        NSDictionary *d = defs[i];
        Anim26PreviewIconButton *btn = [Anim26PreviewIconButton buttonWithType:UIButtonTypeCustom];
        btn.positionTitle = d[@"title"];
        btn.symbolTitle = d[@"glyph"];
        btn.iconTint = [UIColor colorWithRed:[d[@"r"] doubleValue]
                                       green:[d[@"g"] doubleValue]
                                        blue:[d[@"b"] doubleValue]
                                       alpha:1.0];
        btn.backgroundColor = btn.iconTint;
        btn.layer.cornerRadius = 7.0;
        btn.layer.cornerCurve = kCACornerCurveContinuous;
        [btn setTitle:btn.symbolTitle forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont systemFontOfSize:10.0 weight:UIFontWeightBold];
        [btn addTarget:self action:@selector(iconButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
        if (i == defs.count - 1) {
            [_dockView addSubview:btn];
            _dockPrimaryButton = btn;
        } else {
            [_homeGridView addSubview:btn];
        }
        [btns addObject:btn];
    }
    _iconButtons = [btns copy];

    // Simulated Transition Card (pageView + iconOverlay unified inside demoCardHost)
    _demoCardHost = [[UIView alloc] initWithFrame:CGRectZero];
    _demoCardHost.hidden = YES;
    _demoCardHost.clipsToBounds = NO;
    [_screenView addSubview:_demoCardHost];

    _demoPageView = [[UIView alloc] initWithFrame:CGRectZero];
    _demoPageView.backgroundColor = [UIColor systemBackgroundColor];
    _demoPageView.layer.cornerRadius = 8.0;
    _demoPageView.layer.cornerCurve = kCACornerCurveContinuous;
    _demoPageView.clipsToBounds = YES;
    _demoPageView.userInteractionEnabled = NO;
    [_demoCardHost addSubview:_demoPageView];

    _demoAppHeaderView = [[UIView alloc] initWithFrame:CGRectZero];
    [_demoPageView addSubview:_demoAppHeaderView];

    _demoAppTitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _demoAppTitleLabel.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightBold];
    _demoAppTitleLabel.textColor = [UIColor whiteColor];
    [_demoAppHeaderView addSubview:_demoAppTitleLabel];

    // Simulated app body lines so window deformation is clearly visible
    for (int row = 0; row < 3; row++) {
        UIView *cardRow = [[UIView alloc] initWithFrame:CGRectMake(12.0, 44.0 + row * 38.0, 200.0, 28.0)];
        cardRow.tag = 900 + row;
        cardRow.backgroundColor = [UIColor secondarySystemBackgroundColor];
        cardRow.layer.cornerRadius = 6.0;
        [_demoPageView addSubview:cardRow];
    }

    _demoOverlayView = [[UIView alloc] initWithFrame:CGRectZero];
    _demoOverlayView.userInteractionEnabled = NO;
    _demoOverlayView.clipsToBounds = NO;
    [_demoCardHost addSubview:_demoOverlayView];

    _demoOverlayIconBox = [[UIView alloc] initWithFrame:CGRectZero];
    _demoOverlayIconBox.layer.cornerRadius = 18.0;
    _demoOverlayIconBox.layer.cornerCurve = kCACornerCurveContinuous;
    _demoOverlayIconBox.clipsToBounds = YES;
    [_demoOverlayView addSubview:_demoOverlayIconBox];

    _demoOverlayGlyphLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _demoOverlayGlyphLabel.textAlignment = NSTextAlignmentCenter;
    _demoOverlayGlyphLabel.font = [UIFont systemFontOfSize:26.0 weight:UIFontWeightBold];
    _demoOverlayGlyphLabel.textColor = [UIColor whiteColor];
    [_demoOverlayIconBox addSubview:_demoOverlayGlyphLabel];

    // Home Up style quick presets
    _presetControl = [[UISegmentedControl alloc] initWithItems:@[@"Classic", @"iPadOS 26", @"Bouncy", @"Snappy"]];
    _presetControl.selectedSegmentIndex = 1;
    [_presetControl addTarget:self action:@selector(presetChanged:) forControlEvents:UIControlEventValueChanged];
    [_cardContainer addSubview:_presetControl];

    _hintLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _hintLabel.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightRegular];
    _hintLabel.textColor = [UIColor secondaryLabelColor];
    _hintLabel.textAlignment = NSTextAlignmentCenter;
    _hintLabel.text = @"Tap any mini icon to open  •  Press Home button (right bezel) to close";
    [_cardContainer addSubview:_hintLabel];
}

- (CGSize)sizeThatFits:(CGSize)size {
    (void)size;
    return CGSizeMake(size.width, 286.0);
}

- (void)layoutSubviews {
    [super layoutSubviews];

    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    if (w < 100.0 || h < 100.0) return;

    CGFloat sideInset = (w > 540.0) ? 20.0 : 14.0;
    _cardContainer.frame = CGRectMake(sideInset, 10.0, w - 2.0 * sideInset, h - 18.0);
    CGFloat cw = _cardContainer.bounds.size.width;

    _statusLabel.frame = CGRectMake(14.0, 10.0, cw - 110.0, 20.0);
    _autoLoopButton.frame = CGRectMake(cw - 88.0, 9.0, 74.0, 22.0);

    // 4:3 iPad landscape bezel
    CGFloat bezelH = 166.0;
    CGFloat bezelW = 248.0;
    _ipadBezelView.frame = CGRectMake((cw - bezelW) * 0.5, 36.0, bezelW, bezelH);

    CGFloat screenW = 204.0;
    CGFloat screenH = 153.0; // exact 4:3 ratio
    _screenView.frame = CGRectMake(10.0, (bezelH - screenH) * 0.5, screenW, screenH);
    _homeButton.frame = CGRectMake(bezelW - 29.0, (bezelH - 24.0) * 0.5, 24.0, 24.0);

    CGRect sb = _screenView.bounds;
    _wallpaperView.frame = sb;
    _wallpaperGradient.frame = sb;
    _blurOverlayView.frame = sb;
    _homeGridView.frame = sb;

    // Place 4 grid icons + centered bottom dock
    CGFloat iconSz = 26.0;
    if (_iconButtons.count >= 5) {
        _iconButtons[0].frame = CGRectMake(16.0, 14.0, iconSz, iconSz);
        _iconButtons[1].frame = CGRectMake(screenW - 16.0 - iconSz, 14.0, iconSz, iconSz);
        _iconButtons[2].frame = CGRectMake(16.0, 56.0, iconSz, iconSz);
        _iconButtons[3].frame = CGRectMake(screenW - 16.0 - iconSz, 56.0, iconSz, iconSz);

        CGFloat dockW = 78.0;
        CGFloat dockH = 34.0;
        _dockView.frame = CGRectMake((screenW - dockW) * 0.5, screenH - dockH - 8.0, dockW, dockH);
        _iconButtons[4].frame = CGRectMake((dockW - iconSz) * 0.5, (dockH - iconSz) * 0.5, iconSz, iconSz);
    }

    if (_demoCardHost.hidden && !_isAppOpen) {
        _demoCardHost.frame = sb;
    }
    _demoPageView.frame = sb;
    _demoAppHeaderView.frame = CGRectMake(0.0, 0.0, screenW, 30.0);
    _demoAppTitleLabel.frame = CGRectMake(10.0, 5.0, screenW - 20.0, 20.0);
    for (UIView *sub in _demoPageView.subviews) {
        if (sub.tag >= 900) {
            int row = (int)(sub.tag - 900);
            sub.frame = CGRectMake(10.0, 38.0 + row * 34.0, screenW - 20.0, 26.0);
        }
    }

    _demoOverlayView.frame = sb;
    CGFloat overlayBoxSz = 88.0;
    _demoOverlayIconBox.frame = CGRectMake((screenW - overlayBoxSz) * 0.5, (screenH - overlayBoxSz) * 0.5, overlayBoxSz, overlayBoxSz);
    _demoOverlayGlyphLabel.frame = _demoOverlayIconBox.bounds;

    _presetControl.frame = CGRectMake(14.0, bezelH + 44.0, cw - 28.0, 28.0);
    _hintLabel.frame = CGRectMake(12.0, bezelH + 76.0, cw - 24.0, 16.0);
}

- (void)updateStatusText:(NSString *)text {
    _statusLabel.text = text;
}

- (void)updateWithConfig:(Anim26Config)config activePresetName:(NSString *)presetName {
    _config = Anim26SanitizedConfig(config);
    if (presetName) {
        NSString *lower = presetName.lowercaseString;
        if ([lower isEqualToString:@"classic"]) _presetControl.selectedSegmentIndex = 0;
        else if ([lower isEqualToString:@"ipados26"]) _presetControl.selectedSegmentIndex = 1;
        else if ([lower isEqualToString:@"bouncy"]) _presetControl.selectedSegmentIndex = 2;
        else if ([lower isEqualToString:@"snappy"]) _presetControl.selectedSegmentIndex = 3;
        else _presetControl.selectedSegmentIndex = UISegmentedControlNoSegment;
    }

    if (_isAppOpen) {
        [UIView animateWithDuration:0.15 animations:^{
            self.wallpaperView.layer.transform = CATransform3DMakeScale(self.config.wallpaperScale, self.config.wallpaperScale, 1.0);
            self.homeGridView.layer.transform = CATransform3DMakeScale(self.config.homeScreenScale, self.config.homeScreenScale, 1.0);
            self.blurOverlayView.alpha = self.config.homeScreenBlur * 0.65;
        }];
    }
}

- (void)presetChanged:(UISegmentedControl *)sender {
    NSArray<NSString *> *names = @[@"classic", @"ipados26", @"bouncy", @"snappy"];
    NSInteger idx = sender.selectedSegmentIndex;
    if (idx < 0 || (NSUInteger)idx >= names.count) return;
    NSString *chosen = names[(NSUInteger)idx];
    if ([self.delegate respondsToSelector:@selector(previewView:didSelectPresetName:)]) {
        [self.delegate previewView:self didSelectPresetName:chosen];
    }
    if (!_isAppOpen) {
        [self triggerOpenFromDock];
    }
}

- (void)toggleAutoLoop:(id)sender {
    (void)sender;
    _autoLoopEnabled = !_autoLoopEnabled;
    [_autoLoopButton setTitle:(_autoLoopEnabled ? @"Loop: On" : @"Loop: Off") forState:UIControlStateNormal];
    _autoLoopButton.backgroundColor = _autoLoopEnabled ? [UIColor systemBlueColor] : [UIColor tertiarySystemFillColor];
    [_autoLoopButton setTitleColor:(_autoLoopEnabled ? [UIColor whiteColor] : [UIColor secondaryLabelColor])
                          forState:UIControlStateNormal];
    if (_autoLoopEnabled) {
        if (_isAppOpen) {
            [self triggerCloseViaHomeButton];
        } else {
            [self triggerOpenFromDock];
        }
    }
}

- (void)iconButtonTapped:(Anim26PreviewIconButton *)sender {
    [self openDemoFromButton:sender];
}

- (void)homeButtonTapped:(id)sender {
    (void)sender;
    if (_isAppOpen) {
        [self triggerCloseViaHomeButton];
    } else {
        // Quick tactile feedback & launch active/dock icon when pressing Home from idle grid
        [self triggerOpenFromButton:(_activeIconButton ?: _dockPrimaryButton)];
    }
}

- (void)triggerOpenFromDock {
    [self triggerOpenFromButton:(_activeIconButton ?: _dockPrimaryButton)];
}

- (void)triggerOpenFromButton:(Anim26PreviewIconButton *)button {
    if (!button) return;
    if (_isAppOpen) {
        // Snap clean before reopening from another icon
        [self resetPreviewToHomeInstant];
    }
    [self openDemoFromButton:button];
}

- (void)resetPreviewToHomeInstant {
    _animGeneration++;
    [_demoCardHost.layer removeAllAnimations];
    Anim26ClearAnimationsAndPerspectiveForLayer(_demoPageView.layer);
    Anim26ClearAnimationsAndPerspectiveForLayer(_demoOverlayView.layer);
    Anim26ClearIconRevealOpacityFromLayer(_demoOverlayIconBox.layer);
    _demoCardHost.hidden = YES;
    _demoCardHost.transform = CGAffineTransformIdentity;
    _wallpaperView.layer.transform = CATransform3DIdentity;
    _homeGridView.layer.transform = CATransform3DIdentity;
    _blurOverlayView.alpha = 0.0;
    for (Anim26PreviewIconButton *btn in _iconButtons) {
        btn.alpha = 1.0;
    }
    _isAppOpen = NO;
}

- (void)openDemoFromButton:(Anim26PreviewIconButton *)button {
    if (!button) return;
    [self layoutIfNeeded];
    CGRect sb = _screenView.bounds;
    if (sb.size.width <= 10.0 || sb.size.height <= 10.0) return;

    _animGeneration++;
    NSUInteger gen = _animGeneration;

    for (Anim26PreviewIconButton *btn in _iconButtons) {
        btn.alpha = 1.0;
    }
    _activeIconButton = button;
    button.alpha = 0.0;

    _demoAppHeaderView.backgroundColor = button.iconTint;
    _demoAppTitleLabel.text = [NSString stringWithFormat:@"Demo • %@", button.positionTitle];
    _demoOverlayIconBox.backgroundColor = button.iconTint;
    _demoOverlayGlyphLabel.text = button.symbolTitle;

    Anim26ClearAnimationsAndPerspectiveForLayer(_demoPageView.layer);
    Anim26ClearAnimationsAndPerspectiveForLayer(_demoOverlayView.layer);
    Anim26ClearIconRevealOpacityFromLayer(_demoOverlayIconBox.layer);

    CGRect iconFrame = [button convertRect:button.bounds toView:_screenView];
    CGPoint iconCenter = CGPointMake(CGRectGetMidX(iconFrame), CGRectGetMidY(iconFrame));
    CGPoint screenCenter = CGPointMake(CGRectGetMidX(sb), CGRectGetMidY(sb));
    CGFloat sx = iconFrame.size.width / sb.size.width;
    CGFloat sy = iconFrame.size.height / sb.size.height;

    _demoCardHost.bounds = sb;
    _demoCardHost.center = iconCenter;
    _demoCardHost.transform = CGAffineTransformMakeScale(sx, sy);
    _demoCardHost.hidden = NO;

    Anim26PositionClassification pos = Anim26ClassifyIconPosition(iconFrame, sb);
    Anim26TransitionDescriptor desc = {
        .direction = Anim26TransitionDirectionOpening,
        .position = pos,
        .normalizedOrigin = pos.centerDisplacement,
        .isFromSwitcher = NO,
        .isSplitOrMultiApp = NO,
        .hasValidIconFrame = YES,
    };

    Anim26Config cfg = _config;
    CFTimeInterval dur = cfg.enabled ? cfg.openDuration : 0.42;
    CGFloat springDamping = cfg.enabled ? fmax(0.40, fmin(1.0, 0.88 * cfg.springDampingMultiplier)) : 0.90;

    _isAppOpen = YES;
    [self updateStatusText:[NSString stringWithFormat:@"Opening from %@ (morph %.2f • speed %.2fx)",
                            button.positionTitle, (double)cfg.iconRevealTiming, (double)cfg.speedMultiplier]];

    if (cfg.enabled) {
        [Anim26OpeningAnimator animateOpeningForLayer:_demoPageView.layer descriptor:desc config:cfg];
        [Anim26OpeningAnimator animateOpeningForLayer:_demoOverlayView.layer descriptor:desc config:cfg];
        Anim26ApplyIconRevealOpacityToLayer(_demoOverlayIconBox.layer, NO, dur, cfg.iconRevealTiming);
        if (cfg.unifiedIconMorph) {
            Anim26ApplyPageDissolveOpacityToLayer(_demoPageView.layer, NO, dur, cfg.iconRevealTiming);
        }
    } else {
        Anim26ApplyIconRevealOpacityToLayer(_demoOverlayIconBox.layer, NO, dur, 0.5);
    }

    _demoPageView.layer.cornerRadius = 24.0;
    [UIView animateWithDuration:dur
                          delay:0.0
         usingSpringWithDamping:springDamping
          initialSpringVelocity:0.0
                        options:(UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState)
                     animations:^{
        self.demoCardHost.center = screenCenter;
        self.demoCardHost.transform = CGAffineTransformIdentity;
        self.demoPageView.layer.cornerRadius = 8.0;
        self.wallpaperView.layer.transform = cfg.enabled
            ? CATransform3DMakeScale(cfg.wallpaperScale, cfg.wallpaperScale, 1.0)
            : CATransform3DMakeScale(1.10, 1.10, 1.0);
        self.homeGridView.layer.transform = cfg.enabled
            ? CATransform3DMakeScale(cfg.homeScreenScale, cfg.homeScreenScale, 1.0)
            : CATransform3DMakeScale(0.90, 0.90, 1.0);
        self.blurOverlayView.alpha = cfg.enabled ? (cfg.homeScreenBlur * 0.65) : 0.65;
    } completion:^(BOOL finished) {
        (void)finished;
        if (gen != self.animGeneration) return;
        [self updateStatusText:@"App Open — press Home button on bezel to close"];
        if (self.autoLoopEnabled) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.55 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                if (gen == self.animGeneration && self.autoLoopEnabled && self.isAppOpen) {
                    [self triggerCloseViaHomeButton];
                }
            });
        }
    }];
}

- (void)triggerCloseViaHomeButton {
    if (!_isAppOpen) return;
    [self layoutIfNeeded];
    CGRect sb = _screenView.bounds;
    Anim26PreviewIconButton *button = _activeIconButton ?: _dockPrimaryButton;
    if (!button || sb.size.width <= 10.0) return;

    _animGeneration++;
    NSUInteger gen = _animGeneration;

    CGRect iconFrame = [button convertRect:button.bounds toView:_screenView];
    CGPoint iconCenter = CGPointMake(CGRectGetMidX(iconFrame), CGRectGetMidY(iconFrame));
    CGFloat sx = iconFrame.size.width / sb.size.width;
    CGFloat sy = iconFrame.size.height / sb.size.height;

    Anim26PositionClassification pos = Anim26ClassifyIconPosition(iconFrame, sb);
    Anim26TransitionDescriptor desc = {
        .direction = Anim26TransitionDirectionClosing,
        .position = pos,
        .normalizedOrigin = pos.centerDisplacement,
        .isFromSwitcher = NO,
        .isSplitOrMultiApp = NO,
        .hasValidIconFrame = YES,
    };

    Anim26Config cfg = _config;
    CFTimeInterval dur = cfg.enabled ? cfg.closeDuration : 0.44;
    CGFloat springDamping = cfg.enabled ? fmax(0.40, fmin(1.0, 0.90 * cfg.springDampingMultiplier)) : 0.92;

    [self updateStatusText:[NSString stringWithFormat:@"Closing to %@ via Home button...", button.positionTitle]];

    if (cfg.enabled) {
        [Anim26ClosingAnimator animateClosingForLayer:_demoPageView.layer descriptor:desc config:cfg];
        [Anim26ClosingAnimator animateClosingForLayer:_demoOverlayView.layer descriptor:desc config:cfg];
        Anim26ApplyIconRevealOpacityToLayer(_demoOverlayIconBox.layer, YES, dur, cfg.iconRevealTiming);
        if (cfg.unifiedIconMorph) {
            Anim26ApplyPageDissolveOpacityToLayer(_demoPageView.layer, YES, dur, cfg.iconRevealTiming);
        }
    } else {
        Anim26ApplyIconRevealOpacityToLayer(_demoOverlayIconBox.layer, YES, dur, 0.5);
    }

    _isAppOpen = NO;
    [UIView animateWithDuration:dur
                          delay:0.0
         usingSpringWithDamping:springDamping
          initialSpringVelocity:0.0
                        options:(UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState)
                     animations:^{
        self.demoCardHost.center = iconCenter;
        self.demoCardHost.transform = CGAffineTransformMakeScale(sx, sy);
        self.demoPageView.layer.cornerRadius = 28.0;
        self.wallpaperView.layer.transform = CATransform3DIdentity;
        self.homeGridView.layer.transform = CATransform3DIdentity;
        self.blurOverlayView.alpha = 0.0;
    } completion:^(BOOL finished) {
        (void)finished;
        if (gen != self.animGeneration) return;
        Anim26ClearAnimationsAndPerspectiveForLayer(self.demoPageView.layer);
        Anim26ClearAnimationsAndPerspectiveForLayer(self.demoOverlayView.layer);
        Anim26ClearIconRevealOpacityFromLayer(self.demoOverlayIconBox.layer);
        self.demoCardHost.hidden = YES;
        self.demoCardHost.transform = CGAffineTransformIdentity;
        button.alpha = 1.0;
        [self updateStatusText:@"Tap any icon to open"];
        if (self.autoLoopEnabled) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.55 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                if (gen == self.animGeneration && self.autoLoopEnabled && !self.isAppOpen) {
                    NSArray<Anim26PreviewIconButton *> *all = self.iconButtons;
                    NSUInteger nextIdx = (all.count > 0 && self.activeIconButton)
                                             ? (([all indexOfObject:self.activeIconButton] + 1) % all.count)
                                             : 0;
                    Anim26PreviewIconButton *nextBtn = (all.count > nextIdx) ? all[nextIdx] : button;
                    [self triggerOpenFromButton:nextBtn];
                }
            });
        }
    }];
}

@end
