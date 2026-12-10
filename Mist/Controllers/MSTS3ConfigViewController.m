//
//  MSTS3ConfigViewController.m
//  Mist
//

#import "MSTS3ConfigViewController.h"
#import "MSTConfigManager.h"
#import "MSTDesignSystem.h"
#import "MSTS3HostConfig.h"
#import "MSTS3Region.h"
#import "MSTS3Uploader.h"
#import <QuartzCore/QuartzCore.h>

static NSString *MSTStripWhitespaceAndNewlines(NSString *value) {
  if (!value) {
    return @"";
  }
  NSCharacterSet *set = [NSCharacterSet whitespaceAndNewlineCharacterSet];
  NSArray<NSString *> *components =
      [value componentsSeparatedByCharactersInSet:set];
  NSMutableArray<NSString *> *filtered = [NSMutableArray array];
  for (NSString *part in components) {
    if (part.length > 0) {
      [filtered addObject:part];
    }
  }
  return [filtered componentsJoinedByString:@""];
}

#pragma mark - Clickable Provider Tile (Empty State)

@interface MSTProviderTileButton : NSControl
@property(nonatomic, assign) MSTS3ProviderType providerType;
@property(nonatomic, assign) BOOL hovered;
@property(nonatomic, strong) MSTSurfaceView *surface;
@end

@implementation MSTProviderTileButton

- (instancetype)initWithProvider:(MSTS3ProviderType)provider {
  self = [super initWithFrame:NSZeroRect];
  if (self) {
    self.translatesAutoresizingMaskIntoConstraints = NO;
    _providerType = provider;

    _surface = [[MSTSurfaceView alloc] init];
    _surface.translatesAutoresizingMaskIntoConstraints = NO;
    _surface.fillColor = [NSColor mst_surfaceColor];
    _surface.borderColor = [NSColor mst_hairlineBorderColor];
    _surface.borderWidth = 1.0;
    _surface.cornerRadius = 10.0;
    [self addSubview:_surface];

    NSImageView *iconView = [[NSImageView alloc] init];
    iconView.translatesAutoresizingMaskIntoConstraints = NO;
    iconView.image =
        [NSImage imageNamed:[MSTS3Region iconNameForProvider:provider]];
    iconView.imageScaling = NSImageScaleProportionallyDown;
    [_surface addSubview:iconView];

    NSTextField *title =
        MSTMakeLabel([MSTS3Region displayNameForProvider:provider],
                     [NSFont mst_rowTitleFont], [NSColor labelColor]);
    title.alignment = NSTextAlignmentCenter;
    [_surface addSubview:title];

    [NSLayoutConstraint activateConstraints:@[
      [self.widthAnchor constraintEqualToConstant:124.0],
      [self.heightAnchor constraintEqualToConstant:78.0],

      [_surface.topAnchor constraintEqualToAnchor:self.topAnchor],
      [_surface.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
      [_surface.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
      [_surface.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],

      [iconView.topAnchor constraintEqualToAnchor:_surface.topAnchor
                                         constant:14.0],
      [iconView.centerXAnchor constraintEqualToAnchor:_surface.centerXAnchor],
      [iconView.widthAnchor constraintEqualToConstant:26.0],
      [iconView.heightAnchor constraintEqualToConstant:26.0],

      [title.topAnchor constraintEqualToAnchor:iconView.bottomAnchor
                                      constant:8.0],
      [title.leadingAnchor constraintEqualToAnchor:_surface.leadingAnchor
                                          constant:8.0],
      [title.trailingAnchor constraintEqualToAnchor:_surface.trailingAnchor
                                           constant:-8.0],
    ]];
  }
  return self;
}

- (void)updateTrackingAreas {
  [super updateTrackingAreas];
  for (NSTrackingArea *area in self.trackingAreas) {
    [self removeTrackingArea:area];
  }
  NSTrackingArea *area = [[NSTrackingArea alloc]
      initWithRect:NSZeroRect
           options:(NSTrackingMouseEnteredAndExited |
                    NSTrackingActiveAlways | NSTrackingInVisibleRect)
             owner:self
          userInfo:nil];
  [self addTrackingArea:area];
}

- (void)mouseEntered:(NSEvent *)event {
  self.hovered = YES;
  self.surface.borderColor = [NSColor mst_accentColor];
  self.surface.fillColor = [NSColor mst_accentSubtleFillColor];
}

- (void)mouseExited:(NSEvent *)event {
  self.hovered = NO;
  self.surface.borderColor = [NSColor mst_hairlineBorderColor];
  self.surface.fillColor = [NSColor mst_surfaceColor];
}

- (void)mouseUp:(NSEvent *)event {
  NSPoint local = [self convertPoint:event.locationInWindow fromView:nil];
  if (NSPointInRect(local, self.bounds) && self.target && self.action) {
    [NSApp sendAction:self.action to:self.target from:self];
  }
}

@end

#pragma mark - Config View Controller

@interface MSTS3ConfigViewController () <NSTextFieldDelegate>

// Empty / Onboarding view
@property(nonatomic, strong) NSView *emptyView;

// Editor container
@property(nonatomic, strong) NSView *editorContainer;
@property(nonatomic, strong) NSImageView *headerIconView;
@property(nonatomic, strong) NSTextField *headerTitleLabel;
@property(nonatomic, strong) NSTextField *headerSubtitleLabel;
@property(nonatomic, strong) MSTSurfaceView *defaultBadgeView;
@property(nonatomic, strong) NSButton *setDefaultButton;
@property(nonatomic, strong) NSButton *validateButton;
@property(nonatomic, strong) NSProgressIndicator *validateSpinner;
@property(nonatomic, strong) NSButton *saveButton;
@property(nonatomic, strong) MSTIconButton *moreActionsButton;

// Inline feedback banner
@property(nonatomic, strong) MSTSurfaceView *feedbackBanner;
@property(nonatomic, strong) NSImageView *feedbackIcon;
@property(nonatomic, strong) NSTextField *feedbackLabel;

// Scrollable form
@property(nonatomic, strong) NSScrollView *scrollView;
@property(nonatomic, strong) NSStackView *sectionsStack;

// Section containers (for clean collapse on S.EE)
@property(nonatomic, strong) MSTGroupedContainerView *connectionGroup;
@property(nonatomic, strong) NSView *credentialsSection;
@property(nonatomic, strong) MSTGroupedContainerView *credentialsGroup;
@property(nonatomic, strong) NSView *seeTokenSection;
@property(nonatomic, strong) MSTGroupedContainerView *seeTokenGroup;
@property(nonatomic, strong) NSView *deliverySection;
@property(nonatomic, strong) MSTGroupedContainerView *deliveryGroup;

// Rows that show/hide dynamically
@property(nonatomic, strong) NSView *regionRow;
@property(nonatomic, strong) NSView *endpointRow;
@property(nonatomic, strong) NSView *bucketRow;

// Form fields
@property(nonatomic, strong) NSTextField *nameField;
@property(nonatomic, strong) NSPopUpButton *providerPopup;
@property(nonatomic, strong) NSPopUpButton *regionPopup;
@property(nonatomic, strong) NSTextField *endpointField;
@property(nonatomic, strong) NSTextField *bucketField;

@property(nonatomic, strong) NSView *accessKeyFieldHost;
@property(nonatomic, strong) NSTextField *accessKeyField;
@property(nonatomic, strong) MSTIconButton *showAccessKeyButton;
@property(nonatomic, assign) BOOL showingAccessKey;

@property(nonatomic, strong) NSView *secretKeyFieldHost;
@property(nonatomic, strong) NSTextField *secretKeyField;
@property(nonatomic, strong) MSTIconButton *showSecretKeyButton;
@property(nonatomic, assign) BOOL showingSecretKey;

@property(nonatomic, strong) NSView *tokenFieldHost;
@property(nonatomic, strong) NSTextField *tokenField;
@property(nonatomic, strong) MSTIconButton *showTokenButton;
@property(nonatomic, assign) BOOL showingToken;

@property(nonatomic, strong) NSPopUpButton *aclPopup;
@property(nonatomic, strong) NSTextField *urlPrefixField;
@property(nonatomic, strong) NSSwitch *useHTTPSSwitch;
@property(nonatomic, strong) NSTextField *saveKeyPathField;

@property(nonatomic, assign) BOOL hasUnsavedChanges;

@end

@implementation MSTS3ConfigViewController

- (void)loadView {
  self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 620, 560)];
}

- (void)viewDidLoad {
  [super viewDidLoad];
  [self setupEmptyState];
  [self setupEditorUI];
  [self updateRootVisibility];
  if (self.config) {
    [self loadConfigToUI];
  }
}

- (void)viewWillAppear {
  [super viewWillAppear];
  [self updateRootVisibility];
  if (self.config) {
    [self updateHeaderMetadata];
  }
}

#pragma mark - Empty State (Provider Picker)

- (void)setupEmptyState {
  self.emptyView = [[NSView alloc] init];
  self.emptyView.translatesAutoresizingMaskIntoConstraints = NO;
  [self.view addSubview:self.emptyView];

  NSStackView *centerStack = [[NSStackView alloc] init];
  centerStack.orientation = NSUserInterfaceLayoutOrientationVertical;
  centerStack.alignment = NSLayoutAttributeCenterX;
  centerStack.spacing = 10.0;
  centerStack.translatesAutoresizingMaskIntoConstraints = NO;
  [self.emptyView addSubview:centerStack];

  NSTextField *title = MSTMakeLabel(@"Add a Storage Host",
                                    [NSFont mst_pageTitleFont],
                                    [NSColor labelColor]);
  title.alignment = NSTextAlignmentCenter;

  NSTextField *subtitle = MSTMakeLabel(
      @"Choose a provider to connect your bucket or S.EE account.",
      [NSFont mst_bodyFont], [NSColor secondaryLabelColor]);
  subtitle.alignment = NSTextAlignmentCenter;

  // Two balanced rows of provider tiles (4 + 3)
  NSArray<NSNumber *> *row1Providers = @[
    @(MSTS3ProviderTypeAmazonS3), @(MSTS3ProviderTypeCloudflareR2),
    @(MSTS3ProviderTypeSEE), @(MSTS3ProviderTypeBackblazeB2)
  ];
  NSArray<NSNumber *> *row2Providers = @[
    @(MSTS3ProviderTypeWasabi), @(MSTS3ProviderTypeMinIO),
    @(MSTS3ProviderTypeCustom)
  ];

  NSStackView *row1 = [self tileRowForProviders:row1Providers];
  NSStackView *row2 = [self tileRowForProviders:row2Providers];

  NSStackView *gridStack = [[NSStackView alloc] init];
  gridStack.orientation = NSUserInterfaceLayoutOrientationVertical;
  gridStack.alignment = NSLayoutAttributeCenterX;
  gridStack.spacing = 10.0;
  [gridStack addArrangedSubview:row1];
  [gridStack addArrangedSubview:row2];

  [centerStack addArrangedSubview:title];
  [centerStack addArrangedSubview:subtitle];
  [centerStack setCustomSpacing:24.0 afterView:subtitle];
  [centerStack addArrangedSubview:gridStack];

  [NSLayoutConstraint activateConstraints:@[
    [self.emptyView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
    [self.emptyView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    [self.emptyView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
    [self.emptyView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],

    [centerStack.centerXAnchor constraintEqualToAnchor:self.emptyView.centerXAnchor],
    [centerStack.centerYAnchor constraintEqualToAnchor:self.emptyView.centerYAnchor
                                              constant:-18.0],
  ]];
}

- (NSStackView *)tileRowForProviders:(NSArray<NSNumber *> *)providers {
  NSStackView *row = [[NSStackView alloc] init];
  row.orientation = NSUserInterfaceLayoutOrientationHorizontal;
  row.spacing = 10.0;
  for (NSNumber *num in providers) {
    MSTProviderTileButton *tile =
        [[MSTProviderTileButton alloc] initWithProvider:num.integerValue];
    tile.target = self;
    tile.action = @selector(providerTileClicked:);
    [row addArrangedSubview:tile];
  }
  return row;
}

- (void)providerTileClicked:(MSTProviderTileButton *)sender {
  if ([self.delegate respondsToSelector:@selector
                     (configViewController:didRequestCreateHostWithProvider:)]) {
    [self.delegate configViewController:self
       didRequestCreateHostWithProvider:sender.providerType];
  }
}

#pragma mark - Editor UI

- (void)setupEditorUI {
  self.editorContainer = [[NSView alloc] init];
  self.editorContainer.translatesAutoresizingMaskIntoConstraints = NO;
  [self.view addSubview:self.editorContainer];

  // Top Header Bar
  NSView *headerBar = [[NSView alloc] init];
  headerBar.translatesAutoresizingMaskIntoConstraints = NO;
  [self.editorContainer addSubview:headerBar];

  MSTSurfaceView *iconTile = [[MSTSurfaceView alloc] init];
  iconTile.translatesAutoresizingMaskIntoConstraints = NO;
  iconTile.fillColor = [NSColor mst_surfaceColor];
  iconTile.borderColor = [NSColor mst_hairlineBorderColor];
  iconTile.borderWidth = 1.0;
  iconTile.cornerRadius = 9.0;
  [headerBar addSubview:iconTile];

  self.headerIconView = [[NSImageView alloc] init];
  self.headerIconView.translatesAutoresizingMaskIntoConstraints = NO;
  self.headerIconView.imageScaling = NSImageScaleProportionallyDown;
  [iconTile addSubview:self.headerIconView];

  self.headerTitleLabel =
      MSTMakeLabel(@"Host", [NSFont systemFontOfSize:17 weight:NSFontWeightSemibold],
                   [NSColor labelColor]);
  [self.headerTitleLabel
      setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                               forOrientation:NSLayoutConstraintOrientationHorizontal];
  [headerBar addSubview:self.headerTitleLabel];

  self.headerSubtitleLabel = MSTMakeLabel(@"", [NSFont mst_captionFont],
                                          [NSColor secondaryLabelColor]);
  [self.headerSubtitleLabel
      setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                               forOrientation:NSLayoutConstraintOrientationHorizontal];
  [headerBar addSubview:self.headerSubtitleLabel];

  // Default badge (shown when this host is default)
  self.defaultBadgeView = [[MSTSurfaceView alloc] init];
  self.defaultBadgeView.translatesAutoresizingMaskIntoConstraints = NO;
  self.defaultBadgeView.fillColor = [NSColor mst_pillBackgroundColor];
  self.defaultBadgeView.borderColor = [NSColor mst_hairlineBorderColor];
  self.defaultBadgeView.borderWidth = 1.0;
  self.defaultBadgeView.cornerRadius = 6.0;

  NSImageView *badgeStar = [[NSImageView alloc] init];
  badgeStar.translatesAutoresizingMaskIntoConstraints = NO;
  badgeStar.image = MSTSymbolImage(@"star.fill", 10, NSFontWeightMedium);
  badgeStar.contentTintColor = [NSColor mst_defaultStarColor];
  [self.defaultBadgeView addSubview:badgeStar];

  NSTextField *badgeText =
      MSTMakeLabel(@"Default", [NSFont systemFontOfSize:11 weight:NSFontWeightMedium],
                   [NSColor secondaryLabelColor]);
  [self.defaultBadgeView addSubview:badgeText];

  [NSLayoutConstraint activateConstraints:@[
    [self.defaultBadgeView.heightAnchor constraintEqualToConstant:22.0],
    [badgeStar.leadingAnchor
        constraintEqualToAnchor:self.defaultBadgeView.leadingAnchor
                       constant:7.0],
    [badgeStar.centerYAnchor
        constraintEqualToAnchor:self.defaultBadgeView.centerYAnchor],
    [badgeText.leadingAnchor constraintEqualToAnchor:badgeStar.trailingAnchor
                                            constant:4.0],
    [badgeText.trailingAnchor
        constraintEqualToAnchor:self.defaultBadgeView.trailingAnchor
                       constant:-8.0],
    [badgeText.centerYAnchor
        constraintEqualToAnchor:self.defaultBadgeView.centerYAnchor],
  ]];

  self.setDefaultButton = [NSButton buttonWithTitle:@"Set Default"
                                             target:self
                                             action:@selector(setDefaultClicked:)];
  self.setDefaultButton.translatesAutoresizingMaskIntoConstraints = NO;
  self.setDefaultButton.bezelStyle = NSBezelStyleRounded;
  self.setDefaultButton.controlSize = NSControlSizeRegular;

  self.validateSpinner = [[NSProgressIndicator alloc] init];
  self.validateSpinner.translatesAutoresizingMaskIntoConstraints = NO;
  self.validateSpinner.style = NSProgressIndicatorStyleSpinning;
  self.validateSpinner.controlSize = NSControlSizeSmall;
  self.validateSpinner.displayedWhenStopped = NO;

  self.validateButton = [NSButton buttonWithTitle:@"Test"
                                           target:self
                                           action:@selector(validateConfig:)];
  self.validateButton.translatesAutoresizingMaskIntoConstraints = NO;
  self.validateButton.bezelStyle = NSBezelStyleRounded;
  self.validateButton.toolTip = @"Upload a 1×1 test image to verify credentials";

  self.saveButton = [NSButton buttonWithTitle:@"Save"
                                       target:self
                                       action:@selector(saveConfig:)];
  self.saveButton.translatesAutoresizingMaskIntoConstraints = NO;
  self.saveButton.bezelStyle = NSBezelStyleRounded;
  self.saveButton.bezelColor = [NSColor mst_accentColor];
  self.saveButton.keyEquivalent = @"s";
  self.saveButton.keyEquivalentModifierMask = NSEventModifierFlagCommand;

  self.moreActionsButton =
      [MSTIconButton buttonWithSymbol:@"ellipsis"
                            pointSize:13
                              tooltip:@"More Actions"
                               target:self
                               action:@selector(showMoreActionsMenu:)];

  NSStackView *actionsStack = [[NSStackView alloc] init];
  actionsStack.orientation = NSUserInterfaceLayoutOrientationHorizontal;
  actionsStack.alignment = NSLayoutAttributeCenterY;
  actionsStack.spacing = 8.0;
  actionsStack.translatesAutoresizingMaskIntoConstraints = NO;
  [actionsStack addArrangedSubview:self.defaultBadgeView];
  [actionsStack addArrangedSubview:self.setDefaultButton];
  [actionsStack addArrangedSubview:self.validateSpinner];
  [actionsStack addArrangedSubview:self.validateButton];
  [actionsStack addArrangedSubview:self.saveButton];
  [actionsStack addArrangedSubview:self.moreActionsButton];
  [headerBar addSubview:actionsStack];

  MSTDividerView *headerDivider = [[MSTDividerView alloc] init];
  [self.editorContainer addSubview:headerDivider];

  // Scrollable body
  self.scrollView = [[NSScrollView alloc] init];
  self.scrollView.translatesAutoresizingMaskIntoConstraints = NO;
  self.scrollView.drawsBackground = NO;
  self.scrollView.borderType = NSNoBorder;
  self.scrollView.hasVerticalScroller = YES;
  self.scrollView.autohidesScrollers = YES;

  MSTFlippedView *docView = [[MSTFlippedView alloc] init];
  docView.translatesAutoresizingMaskIntoConstraints = NO;
  self.scrollView.documentView = docView;
  [self.editorContainer addSubview:self.scrollView];

  self.sectionsStack = [[NSStackView alloc] init];
  self.sectionsStack.orientation = NSUserInterfaceLayoutOrientationVertical;
  self.sectionsStack.alignment = NSLayoutAttributeLeading;
  self.sectionsStack.spacing = 18.0;
  self.sectionsStack.translatesAutoresizingMaskIntoConstraints = NO;
  [docView addSubview:self.sectionsStack];

  // Feedback banner (hidden until active)
  [self setupFeedbackBanner];
  [self.sectionsStack addArrangedSubview:self.feedbackBanner];
  [self.feedbackBanner.widthAnchor
      constraintEqualToAnchor:self.sectionsStack.widthAnchor]
      .active = YES;

  // Build grouped form sections
  [self buildConnectionSection];
  [self buildCredentialsSection];
  [self buildSEETokenSection];
  [self buildDeliverySection];

  [NSLayoutConstraint activateConstraints:@[
    [self.editorContainer.topAnchor constraintEqualToAnchor:self.view.topAnchor],
    [self.editorContainer.bottomAnchor
        constraintEqualToAnchor:self.view.bottomAnchor],
    [self.editorContainer.leadingAnchor
        constraintEqualToAnchor:self.view.leadingAnchor],
    [self.editorContainer.trailingAnchor
        constraintEqualToAnchor:self.view.trailingAnchor],

    // Header bar
    [headerBar.topAnchor
        constraintEqualToAnchor:self.editorContainer.topAnchor
                       constant:14.0],
    [headerBar.leadingAnchor
        constraintEqualToAnchor:self.editorContainer.leadingAnchor
                       constant:24.0],
    [headerBar.trailingAnchor
        constraintEqualToAnchor:self.editorContainer.trailingAnchor
                       constant:-24.0],
    [headerBar.heightAnchor constraintEqualToConstant:52.0],

    [iconTile.leadingAnchor constraintEqualToAnchor:headerBar.leadingAnchor],
    [iconTile.centerYAnchor constraintEqualToAnchor:headerBar.centerYAnchor],
    [iconTile.widthAnchor constraintEqualToConstant:38.0],
    [iconTile.heightAnchor constraintEqualToConstant:38.0],

    [self.headerIconView.centerXAnchor
        constraintEqualToAnchor:iconTile.centerXAnchor],
    [self.headerIconView.centerYAnchor
        constraintEqualToAnchor:iconTile.centerYAnchor],
    [self.headerIconView.widthAnchor constraintEqualToConstant:24.0],
    [self.headerIconView.heightAnchor constraintEqualToConstant:24.0],

    [self.headerTitleLabel.leadingAnchor
        constraintEqualToAnchor:iconTile.trailingAnchor
                       constant:12.0],
    [self.headerTitleLabel.topAnchor constraintEqualToAnchor:iconTile.topAnchor
                                                    constant:1.0],
    [self.headerTitleLabel.trailingAnchor
        constraintLessThanOrEqualToAnchor:actionsStack.leadingAnchor
                                 constant:-12.0],

    [self.headerSubtitleLabel.leadingAnchor
        constraintEqualToAnchor:self.headerTitleLabel.leadingAnchor],
    [self.headerSubtitleLabel.topAnchor
        constraintEqualToAnchor:self.headerTitleLabel.bottomAnchor
                       constant:1.0],
    [self.headerSubtitleLabel.trailingAnchor
        constraintLessThanOrEqualToAnchor:actionsStack.leadingAnchor
                                 constant:-12.0],

    [actionsStack.trailingAnchor
        constraintEqualToAnchor:headerBar.trailingAnchor],
    [actionsStack.centerYAnchor constraintEqualToAnchor:headerBar.centerYAnchor],
    [self.moreActionsButton.widthAnchor constraintEqualToConstant:26.0],
    [self.moreActionsButton.heightAnchor constraintEqualToConstant:26.0],

    [headerDivider.topAnchor constraintEqualToAnchor:headerBar.bottomAnchor
                                            constant:10.0],
    [headerDivider.leadingAnchor
        constraintEqualToAnchor:self.editorContainer.leadingAnchor],
    [headerDivider.trailingAnchor
        constraintEqualToAnchor:self.editorContainer.trailingAnchor],

    // Scroll view
    [self.scrollView.topAnchor
        constraintEqualToAnchor:headerDivider.bottomAnchor],
    [self.scrollView.bottomAnchor
        constraintEqualToAnchor:self.editorContainer.bottomAnchor],
    [self.scrollView.leadingAnchor
        constraintEqualToAnchor:self.editorContainer.leadingAnchor],
    [self.scrollView.trailingAnchor
        constraintEqualToAnchor:self.editorContainer.trailingAnchor],

    // Document width matches clip view width
    [docView.widthAnchor
        constraintEqualToAnchor:self.scrollView.contentView.widthAnchor],

    [self.sectionsStack.topAnchor constraintEqualToAnchor:docView.topAnchor
                                                 constant:20.0],
    [self.sectionsStack.leadingAnchor
        constraintEqualToAnchor:docView.leadingAnchor
                       constant:24.0],
    [self.sectionsStack.trailingAnchor
        constraintEqualToAnchor:docView.trailingAnchor
                       constant:-24.0],
    [self.sectionsStack.bottomAnchor constraintEqualToAnchor:docView.bottomAnchor
                                                    constant:-28.0],
  ]];
}

- (void)setupFeedbackBanner {
  self.feedbackBanner = [[MSTSurfaceView alloc] init];
  self.feedbackBanner.translatesAutoresizingMaskIntoConstraints = NO;
  self.feedbackBanner.cornerRadius = 8.0;
  self.feedbackBanner.borderWidth = 1.0;
  self.feedbackBanner.hidden = YES;

  self.feedbackIcon = [[NSImageView alloc] init];
  self.feedbackIcon.translatesAutoresizingMaskIntoConstraints = NO;
  [self.feedbackBanner addSubview:self.feedbackIcon];

  self.feedbackLabel = MSTMakeLabel(@"", [NSFont mst_captionFont],
                                    [NSColor labelColor]);
  self.feedbackLabel.maximumNumberOfLines = 3;
  self.feedbackLabel.lineBreakMode = NSLineBreakByWordWrapping;
  [self.feedbackBanner addSubview:self.feedbackLabel];

  [NSLayoutConstraint activateConstraints:@[
    [self.feedbackIcon.leadingAnchor
        constraintEqualToAnchor:self.feedbackBanner.leadingAnchor
                       constant:12.0],
    [self.feedbackIcon.topAnchor
        constraintEqualToAnchor:self.feedbackBanner.topAnchor
                       constant:9.0],
    [self.feedbackIcon.widthAnchor constraintEqualToConstant:15.0],
    [self.feedbackIcon.heightAnchor constraintEqualToConstant:15.0],

    [self.feedbackLabel.leadingAnchor
        constraintEqualToAnchor:self.feedbackIcon.trailingAnchor
                       constant:8.0],
    [self.feedbackLabel.trailingAnchor
        constraintEqualToAnchor:self.feedbackBanner.trailingAnchor
                       constant:-12.0],
    [self.feedbackLabel.topAnchor
        constraintEqualToAnchor:self.feedbackBanner.topAnchor
                       constant:8.0],
    [self.feedbackLabel.bottomAnchor
        constraintEqualToAnchor:self.feedbackBanner.bottomAnchor
                       constant:-8.0],
  ]];
}

#pragma mark - Form Row Builders

- (NSView *)makeSectionWithTitle:(NSString *)title
                       container:(MSTGroupedContainerView *)container {
  NSStackView *wrapper = [[NSStackView alloc] init];
  wrapper.orientation = NSUserInterfaceLayoutOrientationVertical;
  wrapper.alignment = NSLayoutAttributeLeading;
  wrapper.spacing = 7.0;
  wrapper.translatesAutoresizingMaskIntoConstraints = NO;

  NSTextField *heading =
      MSTMakeLabel(title, [NSFont mst_sectionTitleFont], [NSColor labelColor]);
  [wrapper addArrangedSubview:heading];
  [wrapper addArrangedSubview:container];

  [container.widthAnchor constraintEqualToAnchor:wrapper.widthAnchor].active = YES;
  return wrapper;
}

- (NSView *)makeFieldRowWithLabel:(NSString *)labelText
                          control:(NSView *)control {
  NSView *row = [[NSView alloc] init];
  row.translatesAutoresizingMaskIntoConstraints = NO;

  NSTextField *label =
      MSTMakeLabel(labelText, [NSFont mst_bodyFont], [NSColor labelColor]);
  [row addSubview:label];

  control.translatesAutoresizingMaskIntoConstraints = NO;
  [row addSubview:control];

  [NSLayoutConstraint activateConstraints:@[
    [row.heightAnchor constraintGreaterThanOrEqualToConstant:40.0],
    [label.leadingAnchor constraintEqualToAnchor:row.leadingAnchor
                                        constant:16.0],
    [label.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
    [label.widthAnchor constraintEqualToConstant:124.0],

    [control.leadingAnchor constraintEqualToAnchor:label.trailingAnchor
                                          constant:12.0],
    [control.trailingAnchor constraintEqualToAnchor:row.trailingAnchor
                                           constant:-14.0],
    [control.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
  ]];
  return row;
}

- (NSTextField *)makeTextFieldWithPlaceholder:(NSString *)placeholder
                                    monospaced:(BOOL)monospaced {
  NSTextField *field = [[NSTextField alloc] init];
  field.translatesAutoresizingMaskIntoConstraints = NO;
  field.bezelStyle = NSTextFieldRoundedBezel;
  field.placeholderString = placeholder;
  field.font = monospaced ? [NSFont mst_monoFont] : [NSFont mst_bodyFont];
  field.cell.lineBreakMode = NSLineBreakByTruncatingTail;
  field.cell.scrollable = YES;
  field.delegate = self;
  return field;
}

- (NSView *)makeSecretFieldRowWithLabel:(NSString *)labelText
                            placeholder:(NSString *)placeholder
                               hostView:(NSView *_Nonnull *_Nonnull)outHost
                              textField:(NSTextField *_Nonnull *_Nonnull)outField
                              eyeButton:(MSTIconButton *_Nonnull *_Nonnull)outEye
                                 action:(SEL)toggleAction {
  NSView *controlGroup = [[NSView alloc] init];
  controlGroup.translatesAutoresizingMaskIntoConstraints = NO;

  NSView *fieldHost = [[NSView alloc] init];
  fieldHost.translatesAutoresizingMaskIntoConstraints = NO;
  [controlGroup addSubview:fieldHost];

  NSSecureTextField *secure = [[NSSecureTextField alloc] init];
  secure.translatesAutoresizingMaskIntoConstraints = NO;
  secure.bezelStyle = NSTextFieldRoundedBezel;
  secure.placeholderString = placeholder;
  secure.font = [NSFont mst_monoFont];
  secure.delegate = self;
  [fieldHost addSubview:secure];

  MSTIconButton *eye = [MSTIconButton buttonWithSymbol:@"eye"
                                             pointSize:12.5
                                               tooltip:@"Show or hide value"
                                                target:self
                                                action:toggleAction];
  [controlGroup addSubview:eye];

  [NSLayoutConstraint activateConstraints:@[
    [controlGroup.heightAnchor constraintEqualToConstant:26.0],

    [fieldHost.leadingAnchor constraintEqualToAnchor:controlGroup.leadingAnchor],
    [fieldHost.centerYAnchor constraintEqualToAnchor:controlGroup.centerYAnchor],
    [fieldHost.trailingAnchor constraintEqualToAnchor:eye.leadingAnchor
                                             constant:-6.0],
    [fieldHost.heightAnchor constraintEqualToConstant:24.0],

    [secure.topAnchor constraintEqualToAnchor:fieldHost.topAnchor],
    [secure.bottomAnchor constraintEqualToAnchor:fieldHost.bottomAnchor],
    [secure.leadingAnchor constraintEqualToAnchor:fieldHost.leadingAnchor],
    [secure.trailingAnchor constraintEqualToAnchor:fieldHost.trailingAnchor],

    [eye.trailingAnchor constraintEqualToAnchor:controlGroup.trailingAnchor],
    [eye.centerYAnchor constraintEqualToAnchor:controlGroup.centerYAnchor],
    [eye.widthAnchor constraintEqualToConstant:26.0],
    [eye.heightAnchor constraintEqualToConstant:24.0],
  ]];

  *outHost = fieldHost;
  *outField = secure;
  *outEye = eye;
  return [self makeFieldRowWithLabel:labelText control:controlGroup];
}

#pragma mark - Build Sections

- (void)buildConnectionSection {
  self.connectionGroup = [[MSTGroupedContainerView alloc] init];

  self.nameField = [self makeTextFieldWithPlaceholder:@"My Storage Host"
                                           monospaced:NO];
  NSView *nameRow = [self makeFieldRowWithLabel:@"Name" control:self.nameField];

  self.providerPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect
                                                  pullsDown:NO];
  for (MSTS3ProviderType type = MSTS3ProviderTypeAmazonS3;
       type <= MSTS3ProviderTypeSEE; type++) {
    [self.providerPopup
        addItemWithTitle:[MSTS3Region displayNameForProvider:type]];
    self.providerPopup.lastItem.tag = type;
    NSImage *icon =
        [[NSImage imageNamed:[MSTS3Region iconNameForProvider:type]] copy];
    icon.size = NSMakeSize(16, 16);
    self.providerPopup.lastItem.image = icon;
  }
  self.providerPopup.target = self;
  self.providerPopup.action = @selector(providerChanged:);
  NSView *providerRow = [self makeFieldRowWithLabel:@"Provider"
                                            control:self.providerPopup];

  self.regionPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect
                                                pullsDown:NO];
  self.regionPopup.target = self;
  self.regionPopup.action = @selector(fieldControlDidChange:);
  [self updateRegionsForProvider:MSTS3ProviderTypeAmazonS3];
  self.regionRow = [self makeFieldRowWithLabel:@"Region"
                                       control:self.regionPopup];

  self.endpointField =
      [self makeTextFieldWithPlaceholder:@"s3.us-west-004.backblazeb2.com"
                              monospaced:YES];
  self.endpointRow = [self makeFieldRowWithLabel:@"Endpoint"
                                         control:self.endpointField];

  self.bucketField = [self makeTextFieldWithPlaceholder:@"my-bucket"
                                             monospaced:YES];
  self.bucketRow = [self makeFieldRowWithLabel:@"Bucket"
                                       control:self.bucketField];

  [self.connectionGroup addRowViews:@[
    nameRow, providerRow, self.regionRow, self.endpointRow, self.bucketRow
  ]];

  NSView *section = [self makeSectionWithTitle:@"Connection"
                                     container:self.connectionGroup];
  [self.sectionsStack addArrangedSubview:section];
  [section.widthAnchor constraintEqualToAnchor:self.sectionsStack.widthAnchor]
      .active = YES;
}

- (void)buildCredentialsSection {
  self.credentialsGroup = [[MSTGroupedContainerView alloc] init];

  NSView *akHost = nil;
  NSTextField *akField = nil;
  MSTIconButton *akEye = nil;
  NSView *akRow =
      [self makeSecretFieldRowWithLabel:@"Access Key"
                            placeholder:@"AKIAIOSFODNN7EXAMPLE"
                               hostView:&akHost
                              textField:&akField
                              eyeButton:&akEye
                                 action:@selector(toggleAccessKeyVisibility:)];
  self.accessKeyFieldHost = akHost;
  self.accessKeyField = akField;
  self.showAccessKeyButton = akEye;

  NSView *skHost = nil;
  NSTextField *skField = nil;
  MSTIconButton *skEye = nil;
  NSView *skRow =
      [self makeSecretFieldRowWithLabel:@"Secret Key"
                            placeholder:@"wJalrXUtnFEMI/K7MDENG/bPxRfi..."
                               hostView:&skHost
                              textField:&skField
                              eyeButton:&skEye
                                 action:@selector(toggleSecretKeyVisibility:)];
  self.secretKeyFieldHost = skHost;
  self.secretKeyField = skField;
  self.showSecretKeyButton = skEye;

  [self.credentialsGroup addRowViews:@[ akRow, skRow ]];
  self.credentialsSection = [self makeSectionWithTitle:@"Credentials"
                                             container:self.credentialsGroup];
  [self.sectionsStack addArrangedSubview:self.credentialsSection];
  [self.credentialsSection.widthAnchor
      constraintEqualToAnchor:self.sectionsStack.widthAnchor]
      .active = YES;
}

- (void)buildSEETokenSection {
  self.seeTokenGroup = [[MSTGroupedContainerView alloc] init];

  NSView *tkHost = nil;
  NSTextField *tkField = nil;
  MSTIconButton *tkEye = nil;
  NSView *tkRow =
      [self makeSecretFieldRowWithLabel:@"API Token"
                            placeholder:@"Paste your S.EE API token"
                               hostView:&tkHost
                              textField:&tkField
                              eyeButton:&tkEye
                                 action:@selector(toggleTokenVisibility:)];
  self.tokenFieldHost = tkHost;
  self.tokenField = tkField;
  self.showTokenButton = tkEye;

  // Helper link row
  NSView *hintRow = [[NSView alloc] init];
  hintRow.translatesAutoresizingMaskIntoConstraints = NO;
  NSTextField *hintDesc = MSTMakeLabel(
      @"Generate a token from your S.EE developer dashboard.",
      [NSFont mst_captionFont], [NSColor secondaryLabelColor]);
  [hintRow addSubview:hintDesc];

  NSButton *devLink = [NSButton buttonWithTitle:@"Open s.ee/user/developers"
                                         target:self
                                         action:@selector(openSEEDeveloperPage:)];
  devLink.translatesAutoresizingMaskIntoConstraints = NO;
  devLink.bordered = NO;
  devLink.attributedTitle = [[NSAttributedString alloc]
      initWithString:devLink.title
          attributes:@{
            NSFontAttributeName :
                [NSFont systemFontOfSize:11.5 weight:NSFontWeightMedium],
            NSForegroundColorAttributeName : [NSColor mst_accentColor],
          }];
  [hintRow addSubview:devLink];

  [NSLayoutConstraint activateConstraints:@[
    [hintRow.heightAnchor constraintEqualToConstant:40.0],
    [hintDesc.leadingAnchor constraintEqualToAnchor:hintRow.leadingAnchor
                                           constant:16.0],
    [hintDesc.centerYAnchor constraintEqualToAnchor:hintRow.centerYAnchor],
    [devLink.trailingAnchor constraintEqualToAnchor:hintRow.trailingAnchor
                                           constant:-14.0],
    [devLink.centerYAnchor constraintEqualToAnchor:hintRow.centerYAnchor],
  ]];

  [self.seeTokenGroup addRowViews:@[ tkRow, hintRow ]];
  self.seeTokenSection = [self makeSectionWithTitle:@"Authentication"
                                          container:self.seeTokenGroup];
  [self.sectionsStack addArrangedSubview:self.seeTokenSection];
  [self.seeTokenSection.widthAnchor
      constraintEqualToAnchor:self.sectionsStack.widthAnchor]
      .active = YES;
}

- (void)buildDeliverySection {
  self.deliveryGroup = [[MSTGroupedContainerView alloc] init];

  // ACL
  self.aclPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
  [self.aclPopup addItemWithTitle:@"Private"];
  self.aclPopup.lastItem.representedObject = @"private";
  [self.aclPopup addItemWithTitle:@"Public Read"];
  self.aclPopup.lastItem.representedObject = @"public-read";
  [self.aclPopup addItemWithTitle:@"Public Read Write"];
  self.aclPopup.lastItem.representedObject = @"public-read-write";
  [self.aclPopup addItemWithTitle:@"Authenticated Read"];
  self.aclPopup.lastItem.representedObject = @"authenticated-read";
  self.aclPopup.target = self;
  self.aclPopup.action = @selector(fieldControlDidChange:);
  NSView *aclRow = [self makeFieldRowWithLabel:@"ACL" control:self.aclPopup];

  // URL Prefix / Custom Domain
  self.urlPrefixField =
      [self makeTextFieldWithPlaceholder:@"cdn.example.com (optional)"
                              monospaced:YES];
  NSView *urlPrefixRow = [self makeFieldRowWithLabel:@"URL Prefix"
                                             control:self.urlPrefixField];

  // Use HTTPS switch row
  NSView *httpsRow = [[NSView alloc] init];
  httpsRow.translatesAutoresizingMaskIntoConstraints = NO;
  NSTextField *httpsLabel =
      MSTMakeLabel(@"Use HTTPS", [NSFont mst_bodyFont], [NSColor labelColor]);
  NSTextField *httpsSub =
      MSTMakeLabel(@"Serve uploaded URLs over TLS", [NSFont mst_captionFont],
                   [NSColor secondaryLabelColor]);
  self.useHTTPSSwitch = [[NSSwitch alloc] init];
  self.useHTTPSSwitch.translatesAutoresizingMaskIntoConstraints = NO;
  self.useHTTPSSwitch.controlSize = NSControlSizeSmall;
  self.useHTTPSSwitch.state = NSControlStateValueOn;
  self.useHTTPSSwitch.target = self;
  self.useHTTPSSwitch.action = @selector(fieldControlDidChange:);

  [httpsRow addSubview:httpsLabel];
  [httpsRow addSubview:httpsSub];
  [httpsRow addSubview:self.useHTTPSSwitch];

  [NSLayoutConstraint activateConstraints:@[
    [httpsRow.heightAnchor constraintEqualToConstant:52.0],
    [httpsLabel.leadingAnchor constraintEqualToAnchor:httpsRow.leadingAnchor
                                             constant:16.0],
    [httpsLabel.topAnchor constraintEqualToAnchor:httpsRow.topAnchor
                                         constant:9.0],
    [httpsSub.leadingAnchor constraintEqualToAnchor:httpsLabel.leadingAnchor],
    [httpsSub.topAnchor constraintEqualToAnchor:httpsLabel.bottomAnchor
                                       constant:2.0],
    [self.useHTTPSSwitch.trailingAnchor
        constraintEqualToAnchor:httpsRow.trailingAnchor
                       constant:-16.0],
    [self.useHTTPSSwitch.centerYAnchor
        constraintEqualToAnchor:httpsRow.centerYAnchor],
  ]];

  // Save Path + Clickable variable token chips
  NSView *savePathRow = [[NSView alloc] init];
  savePathRow.translatesAutoresizingMaskIntoConstraints = NO;

  NSTextField *spLabel =
      MSTMakeLabel(@"Save Path", [NSFont mst_bodyFont], [NSColor labelColor]);
  [savePathRow addSubview:spLabel];

  self.saveKeyPathField =
      [self makeTextFieldWithPlaceholder:@"{year}/{month}/{day}/{filename}.{ext}"
                              monospaced:YES];
  [savePathRow addSubview:self.saveKeyPathField];

  NSArray<NSString *> *tokens = @[
    @"{year}", @"{month}", @"{day}", @"{timestamp}", @"{filename}", @"{ext}",
    @"{random}", @"{uuid}"
  ];
  NSStackView *tokenRow1 = [[NSStackView alloc] init];
  tokenRow1.orientation = NSUserInterfaceLayoutOrientationHorizontal;
  tokenRow1.spacing = 5.0;
  tokenRow1.translatesAutoresizingMaskIntoConstraints = NO;

  NSStackView *tokenRow2 = [[NSStackView alloc] init];
  tokenRow2.orientation = NSUserInterfaceLayoutOrientationHorizontal;
  tokenRow2.spacing = 5.0;
  tokenRow2.translatesAutoresizingMaskIntoConstraints = NO;

  for (NSUInteger i = 0; i < tokens.count; i++) {
    MSTPillButton *pill =
        [MSTPillButton pillWithTitle:tokens[i]
                                font:[NSFont monospacedSystemFontOfSize:10.5
                                                                 weight:NSFontWeightRegular]
                              target:self
                              action:@selector(insertPathToken:)];
    pill.toolTip = [NSString stringWithFormat:@"Insert %@", tokens[i]];
    if (i < 4) {
      [tokenRow1 addArrangedSubview:pill];
    } else {
      [tokenRow2 addArrangedSubview:pill];
    }
  }
  [savePathRow addSubview:tokenRow1];
  [savePathRow addSubview:tokenRow2];

  [NSLayoutConstraint activateConstraints:@[
    [spLabel.leadingAnchor constraintEqualToAnchor:savePathRow.leadingAnchor
                                          constant:16.0],
    [spLabel.topAnchor constraintEqualToAnchor:savePathRow.topAnchor
                                      constant:14.0],
    [spLabel.widthAnchor constraintEqualToConstant:124.0],

    [self.saveKeyPathField.leadingAnchor
        constraintEqualToAnchor:spLabel.trailingAnchor
                       constant:12.0],
    [self.saveKeyPathField.trailingAnchor
        constraintEqualToAnchor:savePathRow.trailingAnchor
                       constant:-14.0],
    [self.saveKeyPathField.centerYAnchor
        constraintEqualToAnchor:spLabel.centerYAnchor],

    [tokenRow1.leadingAnchor
        constraintEqualToAnchor:self.saveKeyPathField.leadingAnchor],
    [tokenRow1.topAnchor
        constraintEqualToAnchor:self.saveKeyPathField.bottomAnchor
                       constant:8.0],

    [tokenRow2.leadingAnchor
        constraintEqualToAnchor:self.saveKeyPathField.leadingAnchor],
    [tokenRow2.topAnchor constraintEqualToAnchor:tokenRow1.bottomAnchor
                                        constant:5.0],
    [tokenRow2.bottomAnchor constraintEqualToAnchor:savePathRow.bottomAnchor
                                           constant:-12.0],
  ]];

  [self.deliveryGroup
      addRowViews:@[ aclRow, urlPrefixRow, httpsRow, savePathRow ]];

  self.deliverySection = [self makeSectionWithTitle:@"Delivery & Path"
                                          container:self.deliveryGroup];
  [self.sectionsStack addArrangedSubview:self.deliverySection];
  [self.deliverySection.widthAnchor
      constraintEqualToAnchor:self.sectionsStack.widthAnchor]
      .active = YES;
}

#pragma mark - Config Binding

- (void)setConfig:(MSTS3HostConfig *)config {
  _config = config;
  if (!self.isViewLoaded) {
    return;
  }
  [self updateRootVisibility];
  if (config) {
    [self loadConfigToUI];
  }
}

- (void)updateRootVisibility {
  BOOL hasConfig = (self.config != nil);
  self.emptyView.hidden = hasConfig;
  self.editorContainer.hidden = !hasConfig;
}

- (void)loadConfigToUI {
  if (!self.config) {
    return;
  }

  // Reset visibility toggles back to masked when switching hosts
  if (self.showingAccessKey) {
    [self toggleAccessKeyVisibility:nil];
  }
  if (self.showingSecretKey) {
    [self toggleSecretKeyVisibility:nil];
  }
  if (self.showingToken) {
    [self toggleTokenVisibility:nil];
  }

  self.nameField.stringValue = self.config.name ?: @"";
  [self.providerPopup selectItemWithTag:self.config.providerType];
  [self updateRegionsForProvider:self.config.providerType];

  self.endpointField.stringValue = self.config.endpoint ?: @"";
  self.bucketField.stringValue = self.config.bucket ?: @"";
  self.accessKeyField.stringValue = self.config.accessKey ?: @"";
  self.secretKeyField.stringValue = self.config.secretKey ?: @"";
  self.tokenField.stringValue = self.config.seeToken ?: @"";
  self.urlPrefixField.stringValue = self.config.urlPrefix ?: @"";
  self.saveKeyPathField.stringValue =
      self.config.saveKeyPath ?: @"{year}/{month}/{day}/{filename}.{ext}";
  self.useHTTPSSwitch.state =
      self.config.useHTTPS ? NSControlStateValueOn : NSControlStateValueOff;

  for (NSMenuItem *item in self.regionPopup.itemArray) {
    if ([item.representedObject isEqualToString:self.config.region]) {
      [self.regionPopup selectItem:item];
      break;
    }
  }

  for (NSMenuItem *item in self.aclPopup.itemArray) {
    if ([item.representedObject isEqualToString:self.config.acl]) {
      [self.aclPopup selectItem:item];
      break;
    }
  }

  [self updateHeaderMetadata];
  [self updateFieldVisibility];
  [self updateEndpointPlaceholder:self.config.providerType];
  [self hideFeedbackBanner];
  self.hasUnsavedChanges = NO;
  self.saveButton.title = @"Save";

  [self.scrollView.documentView scrollPoint:NSZeroPoint];
}

- (void)updateHeaderMetadata {
  if (!self.config) {
    return;
  }
  MSTS3ProviderType provider =
      (MSTS3ProviderType)self.providerPopup.selectedItem.tag;
  self.headerIconView.image =
      [NSImage imageNamed:[MSTS3Region iconNameForProvider:provider]];

  NSString *displayName = self.nameField.stringValue.length > 0
                              ? self.nameField.stringValue
                              : @"Untitled Host";
  self.headerTitleLabel.stringValue = displayName;

  if (provider == MSTS3ProviderTypeSEE) {
    self.headerSubtitleLabel.stringValue = @"S.EE File Hosting";
  } else if (self.bucketField.stringValue.length > 0) {
    self.headerSubtitleLabel.stringValue =
        [NSString stringWithFormat:@"%@ (%@)",
                                   self.bucketField.stringValue,
                                   [MSTS3Region displayNameForProvider:provider]];
  } else {
    self.headerSubtitleLabel.stringValue =
        [MSTS3Region displayNameForProvider:provider];
  }

  self.defaultBadgeView.hidden = !self.config.isDefault;
  self.setDefaultButton.hidden = self.config.isDefault;
}

- (void)updateRegionsForProvider:(MSTS3ProviderType)provider {
  [self.regionPopup removeAllItems];
  NSArray<MSTS3Region *> *regions = [MSTS3Region regionsForProvider:provider];
  for (MSTS3Region *region in regions) {
    [self.regionPopup addItemWithTitle:region.displayName];
    self.regionPopup.lastItem.representedObject = region.identifier;
  }
  if (regions.count == 0) {
    [self.regionPopup addItemWithTitle:@"N/A"];
    self.regionPopup.lastItem.representedObject = @"";
  }
}

- (void)updateEndpointPlaceholder:(MSTS3ProviderType)provider {
  NSString *placeholder = @"";
  switch (provider) {
  case MSTS3ProviderTypeWasabi:
    placeholder = @"s3.us-east-1.wasabisys.com";
    break;
  case MSTS3ProviderTypeCloudflareR2:
    placeholder = @"<account-id>.r2.cloudflarestorage.com";
    break;
  case MSTS3ProviderTypeBackblazeB2:
    placeholder = @"s3.us-west-004.backblazeb2.com";
    break;
  case MSTS3ProviderTypeMinIO:
    placeholder = @"minio.example.com:9000";
    break;
  case MSTS3ProviderTypeCustom:
    placeholder = @"s3.example.com";
    break;
  default:
    placeholder = @"";
    break;
  }
  self.endpointField.placeholderString = placeholder;
}

- (void)updateFieldVisibility {
  MSTS3ProviderType provider =
      (MSTS3ProviderType)self.providerPopup.selectedItem.tag;
  BOOL isSEE = (provider == MSTS3ProviderTypeSEE);
  BOOL needsRegion = (provider == MSTS3ProviderTypeAmazonS3);
  BOOL needsEndpoint =
      (provider != MSTS3ProviderTypeAmazonS3 && provider != MSTS3ProviderTypeSEE);

  self.regionRow.hidden = !needsRegion;
  self.endpointRow.hidden = !needsEndpoint;
  self.bucketRow.hidden = isSEE;
  [self.connectionGroup refreshDividers];

  self.credentialsSection.hidden = isSEE;
  self.seeTokenSection.hidden = !isSEE;
  self.deliverySection.hidden = isSEE;
}

#pragma mark - Secret Visibility Toggles

- (NSTextField *)swapFieldInHost:(NSView *)host
                    currentField:(NSTextField *)current
                       makePlain:(BOOL)plain
                       eyeButton:(MSTIconButton *)eyeButton {
  NSString *value = current.stringValue ?: @"";
  NSString *placeholder = current.placeholderString ?: @"";

  NSTextField *replacement =
      plain ? [[NSTextField alloc] init] : [[NSSecureTextField alloc] init];
  replacement.translatesAutoresizingMaskIntoConstraints = NO;
  replacement.bezelStyle = NSTextFieldRoundedBezel;
  replacement.font = [NSFont mst_monoFont];
  replacement.placeholderString = placeholder;
  replacement.stringValue = value;
  replacement.delegate = self;

  [current removeFromSuperview];
  [host addSubview:replacement];
  [NSLayoutConstraint activateConstraints:@[
    [replacement.topAnchor constraintEqualToAnchor:host.topAnchor],
    [replacement.bottomAnchor constraintEqualToAnchor:host.bottomAnchor],
    [replacement.leadingAnchor constraintEqualToAnchor:host.leadingAnchor],
    [replacement.trailingAnchor constraintEqualToAnchor:host.trailingAnchor],
  ]];

  eyeButton.image =
      MSTSymbolImage(plain ? @"eye.slash" : @"eye", 12.5, NSFontWeightMedium);
  return replacement;
}

- (void)toggleAccessKeyVisibility:(id)sender {
  self.showingAccessKey = !self.showingAccessKey;
  self.accessKeyField = [self swapFieldInHost:self.accessKeyFieldHost
                                 currentField:self.accessKeyField
                                    makePlain:self.showingAccessKey
                                    eyeButton:self.showAccessKeyButton];
}

- (void)toggleSecretKeyVisibility:(id)sender {
  self.showingSecretKey = !self.showingSecretKey;
  self.secretKeyField = [self swapFieldInHost:self.secretKeyFieldHost
                                 currentField:self.secretKeyField
                                    makePlain:self.showingSecretKey
                                    eyeButton:self.showSecretKeyButton];
}

- (void)toggleTokenVisibility:(id)sender {
  self.showingToken = !self.showingToken;
  self.tokenField = [self swapFieldInHost:self.tokenFieldHost
                             currentField:self.tokenField
                                makePlain:self.showingToken
                                eyeButton:self.showTokenButton];
}

#pragma mark - Actions & Events

- (void)providerChanged:(NSPopUpButton *)sender {
  MSTS3ProviderType provider = (MSTS3ProviderType)sender.selectedItem.tag;
  [self updateRegionsForProvider:provider];
  [self updateFieldVisibility];
  [self updateEndpointPlaceholder:provider];
  if (provider == MSTS3ProviderTypeWasabi ||
      provider == MSTS3ProviderTypeCloudflareR2) {
    [self.regionPopup selectItemAtIndex:0];
  }
  [self updateHeaderMetadata];
  [self markDirty];
}

- (void)fieldControlDidChange:(id)sender {
  [self markDirty];
}

- (void)controlTextDidChange:(NSNotification *)obj {
  [self updateHeaderMetadata];
  [self markDirty];
}

- (void)markDirty {
  if (!self.hasUnsavedChanges) {
    self.hasUnsavedChanges = YES;
    self.saveButton.title = @"Save";
  }
}

- (void)insertPathToken:(NSButton *)sender {
  NSString *token = sender.title;
  if (token.length == 0) {
    return;
  }
  NSString *current = self.saveKeyPathField.stringValue ?: @"";
  if (current.length == 0) {
    self.saveKeyPathField.stringValue = token;
  } else if ([token isEqualToString:@"{ext}"] && ![current hasSuffix:@"."]) {
    self.saveKeyPathField.stringValue =
        [current stringByAppendingFormat:@".%@", token];
  } else if ([current hasSuffix:@"/"] || [current hasSuffix:@"."] ||
             [current hasSuffix:@"-"] || [current hasSuffix:@"_"]) {
    self.saveKeyPathField.stringValue = [current stringByAppendingString:token];
  } else {
    self.saveKeyPathField.stringValue =
        [current stringByAppendingFormat:@"/%@", token];
  }
  [self markDirty];
}

- (void)openSEEDeveloperPage:(id)sender {
  [[NSWorkspace sharedWorkspace]
      openURL:[NSURL URLWithString:@"https://s.ee/user/developers"]];
}

- (void)setDefaultClicked:(id)sender {
  if (self.config &&
      [self.delegate respondsToSelector:@selector
                     (configViewController:didRequestSetDefaultHost:)]) {
    [self.delegate configViewController:self
               didRequestSetDefaultHost:self.config];
  }
}

- (void)showMoreActionsMenu:(NSView *)sender {
  if (!self.config) {
    return;
  }
  NSMenu *menu = [[NSMenu alloc] init];

  NSMenuItem *dupItem =
      [[NSMenuItem alloc] initWithTitle:@"Duplicate Host"
                                 action:@selector(duplicateHostClicked:)
                          keyEquivalent:@""];
  dupItem.target = self;
  dupItem.image = MSTSymbolImage(@"doc.on.doc", 13, NSFontWeightRegular);
  [menu addItem:dupItem];

  [menu addItem:[NSMenuItem separatorItem]];

  NSMenuItem *delItem =
      [[NSMenuItem alloc] initWithTitle:@"Delete Host…"
                                 action:@selector(deleteHostClicked:)
                          keyEquivalent:@""];
  delItem.target = self;
  delItem.image = MSTSymbolImage(@"trash", 13, NSFontWeightRegular);
  [menu addItem:delItem];

  [menu popUpMenuPositioningItem:nil
                      atLocation:NSMakePoint(0, sender.bounds.size.height + 4)
                          inView:sender];
}

- (void)duplicateHostClicked:(id)sender {
  if (self.config &&
      [self.delegate respondsToSelector:@selector
                     (configViewController:didRequestDuplicateHost:)]) {
    [self.delegate configViewController:self
                didRequestDuplicateHost:self.config];
  }
}

- (void)deleteHostClicked:(id)sender {
  if (self.config &&
      [self.delegate respondsToSelector:@selector
                     (configViewController:didRequestDeleteHost:)]) {
    [self.delegate configViewController:self didRequestDeleteHost:self.config];
  }
}

- (void)saveCurrentConfig {
  [self saveConfig:nil];
}

- (void)saveConfig:(id)sender {
  if (!self.config) {
    return;
  }

  self.config.name = self.nameField.stringValue;
  self.config.providerType =
      (MSTS3ProviderType)self.providerPopup.selectedItem.tag;

  NSString *savePath = self.saveKeyPathField.stringValue;
  self.config.saveKeyPath =
      savePath.length > 0 ? savePath : @"{filename}.{ext}";

  if (self.config.providerType == MSTS3ProviderTypeSEE) {
    self.config.seeToken = self.tokenField.stringValue;
  } else {
    NSMenuItem *regionItem = self.regionPopup.selectedItem;
    NSString *regionValue =
        regionItem ? (regionItem.representedObject ?: @"") : @"";
    self.config.region = regionValue;
    self.config.endpoint =
        MSTStripWhitespaceAndNewlines(self.endpointField.stringValue);
    self.config.bucket = self.bucketField.stringValue;
    self.config.accessKey =
        MSTStripWhitespaceAndNewlines(self.accessKeyField.stringValue);
    self.config.secretKey =
        MSTStripWhitespaceAndNewlines(self.secretKeyField.stringValue);
    self.config.acl = self.aclPopup.selectedItem.representedObject;
    self.config.urlPrefix =
        MSTStripWhitespaceAndNewlines(self.urlPrefixField.stringValue);
    self.config.useHTTPS = (self.useHTTPSSwitch.state == NSControlStateValueOn);
    self.config.seeToken = @"";
  }

  [[MSTConfigManager sharedManager] updateHostConfig:self.config];
  self.hasUnsavedChanges = NO;
  [self updateHeaderMetadata];
  [self showFeedbackMessage:@"Host settings saved."
                     symbol:@"checkmark.circle.fill"
                      color:[NSColor mst_successColor]
                  autoClear:YES];
}

- (void)validateConfig:(id)sender {
  self.validateButton.enabled = NO;
  [self.validateSpinner startAnimation:nil];
  [self showFeedbackMessage:@"Testing connection by uploading a 1×1 PNG…"
                     symbol:@"arrow.triangle.2.circlepath"
                      color:[NSColor mst_accentColor]
                  autoClear:NO];

  MSTS3HostConfig *testConfig = [[MSTS3HostConfig alloc] init];
  testConfig.providerType =
      (MSTS3ProviderType)self.providerPopup.selectedItem.tag;
  if (testConfig.providerType == MSTS3ProviderTypeSEE) {
    testConfig.seeToken = self.tokenField.stringValue;
  } else {
    NSMenuItem *regionItem = self.regionPopup.selectedItem;
    NSString *regionValue =
        regionItem ? (regionItem.representedObject ?: @"") : @"";
    testConfig.region = regionValue;
    testConfig.endpoint =
        MSTStripWhitespaceAndNewlines(self.endpointField.stringValue);
    testConfig.bucket = self.bucketField.stringValue;
    testConfig.accessKey =
        MSTStripWhitespaceAndNewlines(self.accessKeyField.stringValue);
    testConfig.secretKey =
        MSTStripWhitespaceAndNewlines(self.secretKeyField.stringValue);
    testConfig.acl = self.aclPopup.selectedItem.representedObject;
    testConfig.urlPrefix =
        MSTStripWhitespaceAndNewlines(self.urlPrefixField.stringValue);
    testConfig.useHTTPS = (self.useHTTPSSwitch.state == NSControlStateValueOn);
  }

  static const unsigned char pngData[] = {
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
      0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53, 0xDE, 0x00, 0x00, 0x00,
      0x0C, 0x49, 0x44, 0x41, 0x54, 0x08, 0xD7, 0x63, 0xF8, 0xCF, 0xC0, 0x00,
      0x00, 0x00, 0x03, 0x00, 0x01, 0x00, 0x18, 0xDD, 0x8D, 0xB4, 0x00, 0x00,
      0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82};
  NSData *testData = [NSData dataWithBytes:pngData length:sizeof(pngData)];
  NSString *testFilename = [NSString
      stringWithFormat:@"_mist_test_%ld.png",
                       (long)[[NSDate date] timeIntervalSince1970]];

  __weak typeof(self) weakSelf = self;
  [[MSTS3Uploader sharedUploader]
      uploadData:testData
        filename:testFilename
      withConfig:testConfig
        progress:nil
      completion:^(NSString *url, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
          typeof(self) strongSelf = weakSelf;
          if (!strongSelf) {
            return;
          }
          strongSelf.validateButton.enabled = YES;
          [strongSelf.validateSpinner stopAnimation:nil];
          if (error) {
            NSString *msg = error.localizedDescription ?: @"Unknown error";
            [strongSelf
                showFeedbackMessage:
                    [NSString stringWithFormat:@"Connection failed: %@", msg]
                             symbol:@"exclamationmark.triangle.fill"
                              color:[NSColor mst_dangerColor]
                          autoClear:NO];
          } else {
            [strongSelf showFeedbackMessage:@"Connection verified. Ready to upload."
                                     symbol:@"checkmark.circle.fill"
                                      color:[NSColor mst_successColor]
                                  autoClear:YES];
          }
        });
      }];
}

#pragma mark - Feedback Banner

- (void)showFeedbackMessage:(NSString *)message
                     symbol:(NSString *)symbolName
                      color:(NSColor *)color
                  autoClear:(BOOL)autoClear {
  self.feedbackIcon.image = MSTSymbolImage(symbolName, 13.5, NSFontWeightMedium);
  self.feedbackIcon.contentTintColor = color;
  self.feedbackLabel.stringValue = message;
  self.feedbackLabel.textColor = [NSColor labelColor];
  self.feedbackBanner.fillColor = [NSColor mst_surfaceColor];
  self.feedbackBanner.borderColor = [color colorWithAlphaComponent:0.45];
  self.feedbackBanner.hidden = NO;

  if (autoClear) {
    NSString *captured = [message copy];
    __weak typeof(self) weakSelf = self;
    dispatch_after(
        dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)),
        dispatch_get_main_queue(), ^{
          if ([weakSelf.feedbackLabel.stringValue isEqualToString:captured]) {
            [weakSelf hideFeedbackBanner];
          }
        });
  }
}

- (void)hideFeedbackBanner {
  self.feedbackBanner.hidden = YES;
  self.feedbackLabel.stringValue = @"";
}

@end
