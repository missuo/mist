//
//  MSTAboutViewController.m
//  Mist
//

#import "MSTAboutViewController.h"
#import "MSTAppDelegate.h"
#import "MSTDesignSystem.h"
#import "MSTS3Region.h"
#import <QuartzCore/QuartzCore.h>

@interface MSTAboutViewController ()
@property(nonatomic, strong) MSTPillButton *versionPill;
@property(nonatomic, copy) NSString *versionDisplayString;
@end

@implementation MSTAboutViewController

- (void)loadView {
  self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 620, 560)];
}

- (void)viewDidLoad {
  [super viewDidLoad];
  [self setupUI];
}

- (void)setupUI {
  NSStackView *rootStack = [[NSStackView alloc] init];
  rootStack.orientation = NSUserInterfaceLayoutOrientationVertical;
  rootStack.alignment = NSLayoutAttributeCenterX;
  rootStack.spacing = 10.0;
  rootStack.translatesAutoresizingMaskIntoConstraints = NO;
  [self.view addSubview:rootStack];

  // App Icon with subtle native shadow
  NSView *iconShadowHost = [[NSView alloc] init];
  iconShadowHost.translatesAutoresizingMaskIntoConstraints = NO;
  iconShadowHost.wantsLayer = YES;
  iconShadowHost.layer.shadowColor = [NSColor blackColor].CGColor;
  iconShadowHost.layer.shadowOpacity = 0.14;
  iconShadowHost.layer.shadowRadius = 14.0;
  iconShadowHost.layer.shadowOffset = NSMakeSize(0, -5);

  NSImageView *iconView = [[NSImageView alloc] init];
  iconView.translatesAutoresizingMaskIntoConstraints = NO;
  iconView.image = [NSImage imageNamed:@"AppIcon"] ?: [NSApp applicationIconImage];
  iconView.imageScaling = NSImageScaleProportionallyUpOrDown;
  [iconShadowHost addSubview:iconView];

  [NSLayoutConstraint activateConstraints:@[
    [iconShadowHost.widthAnchor constraintEqualToConstant:92.0],
    [iconShadowHost.heightAnchor constraintEqualToConstant:92.0],
    [iconView.topAnchor constraintEqualToAnchor:iconShadowHost.topAnchor],
    [iconView.bottomAnchor constraintEqualToAnchor:iconShadowHost.bottomAnchor],
    [iconView.leadingAnchor constraintEqualToAnchor:iconShadowHost.leadingAnchor],
    [iconView.trailingAnchor
        constraintEqualToAnchor:iconShadowHost.trailingAnchor],
  ]];

  // App Name
  NSTextField *nameLabel = MSTMakeLabel(
      @"Mist", [NSFont systemFontOfSize:24 weight:NSFontWeightSemibold],
      [NSColor labelColor]);

  // Version pill (click to copy)
  NSString *version =
      [[NSBundle mainBundle]
          objectForInfoDictionaryKey:@"CFBundleShortVersionString"]
          ?: @"1.0";
  // CFBundleVersion is derived from the version in release builds
  // (1.1.0 -> 10100, so Sparkle can compare it), so it adds nothing here.
  self.versionDisplayString = [NSString stringWithFormat:@"Version %@", version];

  self.versionPill =
      [MSTPillButton pillWithTitle:self.versionDisplayString
                              font:[NSFont mst_tabularFontOfSize:11.5
                                                          weight:NSFontWeightMedium]
                            target:self
                            action:@selector(copyVersion:)];
  self.versionPill.toolTip = @"Click to copy version info";

  // Tagline
  NSTextField *tagline = MSTMakeLabel(
      @"A native macOS menu bar uploader for S3-compatible storage and S.EE.",
      [NSFont mst_bodyFont], [NSColor secondaryLabelColor]);
  tagline.alignment = NSTextAlignmentCenter;
  tagline.maximumNumberOfLines = 2;
  tagline.lineBreakMode = NSLineBreakByWordWrapping;

  // Supported Providers Row
  NSArray<NSNumber *> *providers = @[
    @(MSTS3ProviderTypeAmazonS3), @(MSTS3ProviderTypeCloudflareR2),
    @(MSTS3ProviderTypeWasabi), @(MSTS3ProviderTypeBackblazeB2),
    @(MSTS3ProviderTypeMinIO), @(MSTS3ProviderTypeSEE)
  ];
  NSStackView *providersRow = [[NSStackView alloc] init];
  providersRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
  providersRow.spacing = 10.0;
  for (NSNumber *num in providers) {
    MSTS3ProviderType type = num.integerValue;
    MSTSurfaceView *tile = [[MSTSurfaceView alloc] init];
    tile.translatesAutoresizingMaskIntoConstraints = NO;
    tile.fillColor = [NSColor mst_surfaceColor];
    tile.borderColor = [NSColor mst_hairlineBorderColor];
    tile.borderWidth = 1.0;
    tile.cornerRadius = 9.0;
    tile.toolTip = [MSTS3Region displayNameForProvider:type];

    NSImageView *img = [[NSImageView alloc] init];
    img.translatesAutoresizingMaskIntoConstraints = NO;
    img.image = [NSImage imageNamed:[MSTS3Region iconNameForProvider:type]];
    img.imageScaling = NSImageScaleProportionallyDown;
    [tile addSubview:img];

    [NSLayoutConstraint activateConstraints:@[
      [tile.widthAnchor constraintEqualToConstant:40.0],
      [tile.heightAnchor constraintEqualToConstant:40.0],
      [img.centerXAnchor constraintEqualToAnchor:tile.centerXAnchor],
      [img.centerYAnchor constraintEqualToAnchor:tile.centerYAnchor],
      [img.widthAnchor constraintEqualToConstant:22.0],
      [img.heightAnchor constraintEqualToConstant:22.0],
    ]];
    [providersRow addArrangedSubview:tile];
  }

  // Action Buttons
  NSButton *websiteBtn = [NSButton buttonWithTitle:@"Website"
                                            target:self
                                            action:@selector(openWebsite:)];
  websiteBtn.bezelStyle = NSBezelStyleRounded;

  NSButton *githubBtn = [NSButton buttonWithTitle:@"GitHub"
                                           target:self
                                           action:@selector(openGitHub:)];
  githubBtn.bezelStyle = NSBezelStyleRounded;

  NSButton *updatesBtn =
      [NSButton buttonWithTitle:@"Check for Updates"
                         target:self
                         action:@selector(checkForUpdates:)];
  updatesBtn.bezelStyle = NSBezelStyleRounded;

  NSStackView *buttonsRow = [[NSStackView alloc] init];
  buttonsRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
  buttonsRow.spacing = 10.0;
  [buttonsRow addArrangedSubview:websiteBtn];
  [buttonsRow addArrangedSubview:githubBtn];
  [buttonsRow addArrangedSubview:updatesBtn];

  [rootStack addArrangedSubview:iconShadowHost];
  [rootStack setCustomSpacing:12.0 afterView:iconShadowHost];
  [rootStack addArrangedSubview:nameLabel];
  [rootStack setCustomSpacing:6.0 afterView:nameLabel];
  [rootStack addArrangedSubview:self.versionPill];
  [rootStack setCustomSpacing:14.0 afterView:self.versionPill];
  [rootStack addArrangedSubview:tagline];
  [rootStack setCustomSpacing:22.0 afterView:tagline];
  [rootStack addArrangedSubview:providersRow];
  [rootStack setCustomSpacing:22.0 afterView:providersRow];
  [rootStack addArrangedSubview:buttonsRow];

  // Footer credits pinned at bottom
  NSStackView *footerStack = [[NSStackView alloc] init];
  footerStack.orientation = NSUserInterfaceLayoutOrientationVertical;
  footerStack.alignment = NSLayoutAttributeCenterX;
  footerStack.spacing = 4.0;
  footerStack.translatesAutoresizingMaskIntoConstraints = NO;
  [self.view addSubview:footerStack];

  MSTLinkButton *upicLink =
      [MSTLinkButton linkWithTitle:@"Built upon the great work of uPic ❤️"
                              font:[NSFont mst_smallCaptionFont]
                             color:[NSColor secondaryLabelColor]
                            target:self
                            action:@selector(openUPic:)];

  NSTextField *madeInSF = MSTMakeLabel(@"Made with 💙 in SF",
                                       [NSFont mst_smallCaptionFont],
                                       [NSColor tertiaryLabelColor]);
  NSTextField *copyright = MSTMakeLabel(@"© 2025 OwO Network, LLC",
                                        [NSFont mst_smallCaptionFont],
                                        [NSColor tertiaryLabelColor]);

  [footerStack addArrangedSubview:upicLink];
  [footerStack addArrangedSubview:madeInSF];
  [footerStack addArrangedSubview:copyright];

  NSLayoutConstraint *centerY =
      [rootStack.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor
                                              constant:-24.0];
  centerY.priority = NSLayoutPriorityDefaultHigh;

  [NSLayoutConstraint activateConstraints:@[
    [rootStack.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
    centerY,
    [rootStack.topAnchor
        constraintGreaterThanOrEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor
                                    constant:16.0],
    [rootStack.leadingAnchor
        constraintGreaterThanOrEqualToAnchor:self.view.leadingAnchor
                                    constant:24.0],
    [rootStack.trailingAnchor
        constraintLessThanOrEqualToAnchor:self.view.trailingAnchor
                                 constant:-24.0],
    [rootStack.bottomAnchor
        constraintLessThanOrEqualToAnchor:footerStack.topAnchor
                                 constant:-16.0],

    [footerStack.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
    [footerStack.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor
                                             constant:-22.0],
  ]];
}

#pragma mark - Actions

- (void)copyVersion:(id)sender {
  NSString *text =
      [NSString stringWithFormat:@"Mist %@", self.versionDisplayString];
  NSPasteboard *pb = [NSPasteboard generalPasteboard];
  [pb clearContents];
  [pb setString:text forType:NSPasteboardTypeString];

  self.versionPill.title = @"Copied Version";
  [self.versionPill setNeedsDisplay:YES];
  dispatch_after(
      dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.4 * NSEC_PER_SEC)),
      dispatch_get_main_queue(), ^{
        self.versionPill.title = self.versionDisplayString;
        [self.versionPill setNeedsDisplay:YES];
      });
}

- (void)openWebsite:(id)sender {
  [[NSWorkspace sharedWorkspace]
      openURL:[NSURL URLWithString:@"https://mist.ws"]];
}

- (void)openGitHub:(id)sender {
  [[NSWorkspace sharedWorkspace]
      openURL:[NSURL URLWithString:@"https://github.com/missuo/Mist"]];
}

- (void)checkForUpdates:(id)sender {
  [[MSTAppDelegate shared] checkForUpdates:sender];
}

- (void)openUPic:(id)sender {
  [[NSWorkspace sharedWorkspace]
      openURL:[NSURL URLWithString:@"https://github.com/gee1k/uPic"]];
}

@end
