//
//  MSTPreferencesWindowController.m
//  Mist
//

#import "MSTPreferencesWindowController.h"
#import "MSTAboutViewController.h"
#import "MSTAgentsViewController.h"
#import "MSTConfigManager.h"
#import "MSTConstants.h"
#import "MSTDesignSystem.h"
#import "MSTGeneralViewController.h"
#import "MSTHistoryViewController.h"
#import "MSTS3ConfigViewController.h"
#import "MSTS3HostConfig.h"
#import "MSTS3Region.h"
#import "MSTUploadHistoryManager.h"
#import <QuartzCore/QuartzCore.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

typedef NS_ENUM(NSInteger, MSTSidebarDestination) {
  MSTSidebarDestinationHost = 0,
  MSTSidebarDestinationHistory,
  MSTSidebarDestinationGeneral,
  MSTSidebarDestinationAgents,
  MSTSidebarDestinationAbout
};

#pragma mark - Sidebar Navigation Button

@interface MSTSidebarNavItemView : NSControl

@property(nonatomic, copy) NSString *titleText;
@property(nonatomic, copy) NSString *symbolName;
@property(nonatomic, copy, nullable) NSString *badgeText;
@property(nonatomic, assign) BOOL selectedItem;
@property(nonatomic, assign) BOOL hovered;

@property(nonatomic, strong) NSImageView *iconView;
@property(nonatomic, strong) NSTextField *titleLabel;
@property(nonatomic, strong) MSTSurfaceView *badgeView;
@property(nonatomic, strong) NSTextField *badgeLabel;

@end

@implementation MSTSidebarNavItemView

- (instancetype)initWithTitle:(NSString *)title
                   symbolName:(NSString *)symbolName {
  self = [super initWithFrame:NSZeroRect];
  if (self) {
    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.wantsLayer = YES;
    _titleText = [title copy];
    _symbolName = [symbolName copy];

    _iconView = [[NSImageView alloc] init];
    _iconView.translatesAutoresizingMaskIntoConstraints = NO;
    _iconView.image = MSTSymbolImage(symbolName, 14, NSFontWeightMedium);
    _iconView.imageScaling = NSImageScaleProportionallyDown;
    [self addSubview:_iconView];

    _titleLabel = MSTMakeLabel(title, [NSFont mst_rowTitleFont],
                               [NSColor labelColor]);
    [self addSubview:_titleLabel];

    _badgeView = [[MSTSurfaceView alloc] init];
    _badgeView.translatesAutoresizingMaskIntoConstraints = NO;
    _badgeView.fillColor = [NSColor mst_pillBackgroundColor];
    _badgeView.cornerRadius = 8.0;
    _badgeView.hidden = YES;

    _badgeLabel = MSTMakeLabel(@"",
                               [NSFont mst_tabularFontOfSize:10.5
                                                      weight:NSFontWeightMedium],
                               [NSColor secondaryLabelColor]);
    [_badgeView addSubview:_badgeLabel];
    [self addSubview:_badgeView];

    [NSLayoutConstraint activateConstraints:@[
      [self.heightAnchor constraintEqualToConstant:32.0],

      [_iconView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor
                                              constant:10.0],
      [_iconView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
      [_iconView.widthAnchor constraintEqualToConstant:18.0],
      [_iconView.heightAnchor constraintEqualToConstant:18.0],

      [_titleLabel.leadingAnchor constraintEqualToAnchor:_iconView.trailingAnchor
                                                constant:8.0],
      [_titleLabel.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
      [_titleLabel.trailingAnchor
          constraintLessThanOrEqualToAnchor:_badgeView.leadingAnchor
                                   constant:-6.0],

      [_badgeView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor
                                                constant:-8.0],
      [_badgeView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
      [_badgeView.heightAnchor constraintEqualToConstant:17.0],

      [_badgeLabel.leadingAnchor constraintEqualToAnchor:_badgeView.leadingAnchor
                                                constant:6.0],
      [_badgeLabel.trailingAnchor constraintEqualToAnchor:_badgeView.trailingAnchor
                                                 constant:-6.0],
      [_badgeLabel.centerYAnchor constraintEqualToAnchor:_badgeView.centerYAnchor],
    ]];

    [self refreshStyle];
  }
  return self;
}

- (void)setBadgeText:(NSString *)badgeText {
  _badgeText = [badgeText copy];
  BOOL show = (badgeText.length > 0);
  self.badgeView.hidden = !show;
  self.badgeLabel.stringValue = badgeText ?: @"";
}

- (void)setSelectedItem:(BOOL)selectedItem {
  if (_selectedItem == selectedItem) {
    return;
  }
  _selectedItem = selectedItem;
  [self refreshStyle];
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
  [self refreshStyle];
}

- (void)mouseExited:(NSEvent *)event {
  self.hovered = NO;
  [self refreshStyle];
}

- (void)mouseUp:(NSEvent *)event {
  NSPoint local = [self convertPoint:event.locationInWindow fromView:nil];
  if (NSPointInRect(local, self.bounds) && self.target && self.action) {
    [NSApp sendAction:self.action to:self.target from:self];
  }
}

- (void)refreshStyle {
  self.layer.cornerRadius = 7.0;
  self.layer.cornerCurve = kCACornerCurveContinuous;
  if (self.selectedItem) {
    self.layer.backgroundColor = [NSColor mst_accentSubtleFillColor].CGColor;
    self.iconView.contentTintColor = [NSColor mst_accentColor];
    self.titleLabel.textColor = [NSColor mst_accentColor];
    self.titleLabel.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
  } else {
    self.layer.backgroundColor =
        self.hovered ? [NSColor mst_surfaceHoverColor].CGColor : nil;
    self.iconView.contentTintColor = [NSColor secondaryLabelColor];
    self.titleLabel.textColor = [NSColor labelColor];
    self.titleLabel.font = [NSFont mst_rowTitleFont];
  }
}

- (void)viewDidChangeEffectiveAppearance {
  [super viewDidChangeEffectiveAppearance];
  [self refreshStyle];
}

@end

#pragma mark - Host Table Row View

@interface MSTSidebarHostRowView : NSTableRowView
@end

@implementation MSTSidebarHostRowView

- (void)drawSelectionInRect:(NSRect)dirtyRect {
  if (self.selectionHighlightStyle == NSTableViewSelectionHighlightStyleNone) {
    return;
  }
  NSRect pillRect = NSInsetRect(self.bounds, 8.0, 2.0);
  NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:pillRect
                                                       xRadius:7.0
                                                       yRadius:7.0];
  [[NSColor mst_accentSubtleFillColor] setFill];
  [path fill];
}

- (NSBackgroundStyle)interiorBackgroundStyle {
  return NSBackgroundStyleNormal;
}

@end

#pragma mark - Preferences Window Controller

@interface MSTPreferencesWindowController () <
    NSTableViewDataSource, NSTableViewDelegate, NSMenuDelegate,
    MSTS3ConfigViewControllerDelegate>

@property(nonatomic, strong) NSVisualEffectView *sidebarView;
@property(nonatomic, strong) MSTSurfaceView *detailContainer;

@property(nonatomic, strong) NSTableView *hostsTableView;
@property(nonatomic, strong) NSScrollView *hostsScrollView;
@property(nonatomic, strong) MSTSidebarNavItemView *emptyHostNavItem;
@property(nonatomic, strong) MSTIconButton *addHostButton;
@property(nonatomic, strong) MSTIconButton *hostsMoreButton;

@property(nonatomic, strong) MSTSidebarNavItemView *historyNavItem;
@property(nonatomic, strong) MSTSidebarNavItemView *generalNavItem;
@property(nonatomic, strong) MSTSidebarNavItemView *agentsNavItem;
@property(nonatomic, strong) MSTSidebarNavItemView *aboutNavItem;

@property(nonatomic, strong) MSTS3ConfigViewController *configVC;
@property(nonatomic, strong) MSTHistoryViewController *historyVC;
@property(nonatomic, strong) MSTGeneralViewController *generalVC;
@property(nonatomic, strong) MSTAgentsViewController *agentsVC;
@property(nonatomic, strong) MSTAboutViewController *aboutVC;

@property(nonatomic, strong, nullable) NSViewController *activeVC;
@property(nonatomic, assign) MSTSidebarDestination destination;
@property(nonatomic, copy, nullable) NSString *selectedHostIdentifier;
@property(nonatomic, assign) BOOL suppressTableSelection;

@end

@implementation MSTPreferencesWindowController

static MSTPreferencesWindowController *_sharedController = nil;

+ (MSTPreferencesWindowController *)sharedController {
  static dispatch_once_t onceToken;
  dispatch_once(&onceToken, ^{
    _sharedController = [[MSTPreferencesWindowController alloc] init];
  });
  return _sharedController;
}

- (instancetype)init {
  NSWindowStyleMask mask =
      NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
      NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable |
      NSWindowStyleMaskFullSizeContentView;
  NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 880, 640)
                                                 styleMask:mask
                                                   backing:NSBackingStoreBuffered
                                                     defer:NO];
  window.title = @"Mist";
  window.titlebarAppearsTransparent = YES;
  window.titleVisibility = NSWindowTitleHidden;
  window.movableByWindowBackground = YES;
  window.minSize = NSMakeSize(760, 520);
  [window setFrameAutosaveName:@"MistPreferencesWindow"];
  [window center];

  self = [super initWithWindow:window];
  if (self) {
    [self setupViewControllers];
    [self setupLayout];
    [self registerNotifications];
    [self reloadHostsPreservingSelection:NO];
    [self updateHistoryBadge];
  }
  return self;
}

- (void)dealloc {
  [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)setupViewControllers {
  self.configVC = [[MSTS3ConfigViewController alloc] init];
  self.configVC.delegate = self;
  self.historyVC = [[MSTHistoryViewController alloc] init];
  self.generalVC = [[MSTGeneralViewController alloc] init];
  self.agentsVC = [[MSTAgentsViewController alloc] init];
  self.aboutVC = [[MSTAboutViewController alloc] init];
}

- (void)setupLayout {
  NSView *root = self.window.contentView;
  root.wantsLayer = YES;

  // Translucent macOS sidebar
  self.sidebarView = [[NSVisualEffectView alloc] initWithFrame:NSZeroRect];
  self.sidebarView.translatesAutoresizingMaskIntoConstraints = NO;
  self.sidebarView.material = NSVisualEffectMaterialSidebar;
  self.sidebarView.blendingMode = NSVisualEffectBlendingModeBehindWindow;
  self.sidebarView.state = NSVisualEffectStateFollowsWindowActiveState;
  [root addSubview:self.sidebarView];

  // Vertical hairline divider between sidebar and detail
  MSTDividerView *vertDivider = [[MSTDividerView alloc] init];
  vertDivider.dividerColor = [NSColor mst_hairlineBorderColor];
  [root addSubview:vertDivider];

  // Detail canvas
  self.detailContainer = [[MSTSurfaceView alloc] initWithFrame:NSZeroRect];
  self.detailContainer.translatesAutoresizingMaskIntoConstraints = NO;
  self.detailContainer.fillColor = [NSColor mst_canvasBackgroundColor];
  [root addSubview:self.detailContainer];

  [NSLayoutConstraint activateConstraints:@[
    [self.sidebarView.topAnchor constraintEqualToAnchor:root.topAnchor],
    [self.sidebarView.bottomAnchor constraintEqualToAnchor:root.bottomAnchor],
    [self.sidebarView.leadingAnchor constraintEqualToAnchor:root.leadingAnchor],
    [self.sidebarView.widthAnchor constraintEqualToConstant:232.0],

    [vertDivider.topAnchor constraintEqualToAnchor:root.topAnchor],
    [vertDivider.bottomAnchor constraintEqualToAnchor:root.bottomAnchor],
    [vertDivider.leadingAnchor
        constraintEqualToAnchor:self.sidebarView.trailingAnchor],
    [vertDivider.widthAnchor constraintEqualToConstant:1.0],

    [self.detailContainer.topAnchor constraintEqualToAnchor:root.topAnchor],
    [self.detailContainer.bottomAnchor constraintEqualToAnchor:root.bottomAnchor],
    [self.detailContainer.leadingAnchor
        constraintEqualToAnchor:vertDivider.trailingAnchor],
    [self.detailContainer.trailingAnchor
        constraintEqualToAnchor:root.trailingAnchor],
  ]];

  [self setupSidebarContents];
}

- (void)setupSidebarContents {
  // Hosts section header (sits cleanly below traffic lights)
  NSTextField *hostsHeader =
      MSTMakeLabel(@"Hosts", [NSFont systemFontOfSize:11.5 weight:NSFontWeightSemibold],
                   [NSColor secondaryLabelColor]);
  [self.sidebarView addSubview:hostsHeader];

  self.addHostButton =
      [MSTIconButton buttonWithSymbol:@"plus"
                            pointSize:12.5
                              tooltip:@"Add Host (⌘N)"
                               target:self
                               action:@selector(addHostClicked:)];
  [self.sidebarView addSubview:self.addHostButton];

  self.hostsMoreButton =
      [MSTIconButton buttonWithSymbol:@"ellipsis"
                            pointSize:12.5
                              tooltip:@"Import or Export Configs"
                               target:self
                               action:@selector(showImportExportMenu:)];
  [self.sidebarView addSubview:self.hostsMoreButton];

  // Hosts source list table view
  self.hostsTableView = [[NSTableView alloc] initWithFrame:NSZeroRect];
  self.hostsTableView.delegate = self;
  self.hostsTableView.dataSource = self;
  self.hostsTableView.headerView = nil;
  self.hostsTableView.backgroundColor = [NSColor clearColor];
  self.hostsTableView.rowHeight = 46.0;
  self.hostsTableView.intercellSpacing = NSMakeSize(0, 2);
  self.hostsTableView.allowsEmptySelection = YES;
  self.hostsTableView.focusRingType = NSFocusRingTypeNone;

  NSTableColumn *hostCol = [[NSTableColumn alloc] initWithIdentifier:@"host"];
  hostCol.resizingMask = NSTableColumnAutoresizingMask;
  [self.hostsTableView addTableColumn:hostCol];

  NSMenu *hostContextMenu = [[NSMenu alloc] init];
  hostContextMenu.delegate = self;
  self.hostsTableView.menu = hostContextMenu;

  self.hostsScrollView = [[NSScrollView alloc] initWithFrame:NSZeroRect];
  self.hostsScrollView.translatesAutoresizingMaskIntoConstraints = NO;
  self.hostsScrollView.documentView = self.hostsTableView;
  self.hostsScrollView.drawsBackground = NO;
  self.hostsScrollView.borderType = NSNoBorder;
  self.hostsScrollView.hasVerticalScroller = YES;
  self.hostsScrollView.autohidesScrollers = YES;
  [self.sidebarView addSubview:self.hostsScrollView];

  // Empty prompt in sidebar when zero hosts
  self.emptyHostNavItem =
      [[MSTSidebarNavItemView alloc] initWithTitle:@"Add a Host"
                                        symbolName:@"plus.circle"];
  self.emptyHostNavItem.target = self;
  self.emptyHostNavItem.action = @selector(selectEmptyHostOnboarding:);
  self.emptyHostNavItem.hidden = YES;
  [self.sidebarView addSubview:self.emptyHostNavItem];

  // Bottom separator + app navigation items
  MSTDividerView *bottomDivider = [[MSTDividerView alloc] init];
  [self.sidebarView addSubview:bottomDivider];

  self.historyNavItem =
      [[MSTSidebarNavItemView alloc] initWithTitle:@"History"
                                        symbolName:@"clock.arrow.circlepath"];
  self.historyNavItem.target = self;
  self.historyNavItem.action = @selector(selectHistoryNav:);
  [self.sidebarView addSubview:self.historyNavItem];

  self.generalNavItem =
      [[MSTSidebarNavItemView alloc] initWithTitle:@"General"
                                        symbolName:@"slider.horizontal.3"];
  self.generalNavItem.target = self;
  self.generalNavItem.action = @selector(selectGeneralNav:);
  [self.sidebarView addSubview:self.generalNavItem];

  self.agentsNavItem =
      [[MSTSidebarNavItemView alloc] initWithTitle:@"AI Agents"
                                        symbolName:@"sparkles"];
  self.agentsNavItem.target = self;
  self.agentsNavItem.action = @selector(selectAgentsNav:);
  [self.sidebarView addSubview:self.agentsNavItem];

  self.aboutNavItem =
      [[MSTSidebarNavItemView alloc] initWithTitle:@"About"
                                        symbolName:@"info.circle"];
  self.aboutNavItem.target = self;
  self.aboutNavItem.action = @selector(selectAboutNav:);
  [self.sidebarView addSubview:self.aboutNavItem];

  [NSLayoutConstraint activateConstraints:@[
    // Hosts header row (below traffic lights)
    [hostsHeader.topAnchor constraintEqualToAnchor:self.sidebarView.topAnchor
                                          constant:52.0],
    [hostsHeader.leadingAnchor
        constraintEqualToAnchor:self.sidebarView.leadingAnchor
                       constant:16.0],

    [self.hostsMoreButton.centerYAnchor
        constraintEqualToAnchor:hostsHeader.centerYAnchor],
    [self.hostsMoreButton.trailingAnchor
        constraintEqualToAnchor:self.sidebarView.trailingAnchor
                       constant:-10.0],
    [self.hostsMoreButton.widthAnchor constraintEqualToConstant:24.0],
    [self.hostsMoreButton.heightAnchor constraintEqualToConstant:24.0],

    [self.addHostButton.centerYAnchor
        constraintEqualToAnchor:hostsHeader.centerYAnchor],
    [self.addHostButton.trailingAnchor
        constraintEqualToAnchor:self.hostsMoreButton.leadingAnchor
                       constant:-2.0],
    [self.addHostButton.widthAnchor constraintEqualToConstant:24.0],
    [self.addHostButton.heightAnchor constraintEqualToConstant:24.0],

    // Hosts list
    [self.hostsScrollView.topAnchor
        constraintEqualToAnchor:hostsHeader.bottomAnchor
                       constant:8.0],
    [self.hostsScrollView.leadingAnchor
        constraintEqualToAnchor:self.sidebarView.leadingAnchor],
    [self.hostsScrollView.trailingAnchor
        constraintEqualToAnchor:self.sidebarView.trailingAnchor],
    [self.hostsScrollView.bottomAnchor
        constraintEqualToAnchor:bottomDivider.topAnchor
                       constant:-8.0],

    [self.emptyHostNavItem.topAnchor
        constraintEqualToAnchor:hostsHeader.bottomAnchor
                       constant:8.0],
    [self.emptyHostNavItem.leadingAnchor
        constraintEqualToAnchor:self.sidebarView.leadingAnchor
                       constant:10.0],
    [self.emptyHostNavItem.trailingAnchor
        constraintEqualToAnchor:self.sidebarView.trailingAnchor
                       constant:-10.0],

    // Divider above app section
    [bottomDivider.leadingAnchor
        constraintEqualToAnchor:self.sidebarView.leadingAnchor
                       constant:14.0],
    [bottomDivider.trailingAnchor
        constraintEqualToAnchor:self.sidebarView.trailingAnchor
                       constant:-14.0],
    [bottomDivider.bottomAnchor
        constraintEqualToAnchor:self.historyNavItem.topAnchor
                       constant:-10.0],

    // App navigation items pinned at bottom of sidebar
    [self.historyNavItem.leadingAnchor
        constraintEqualToAnchor:self.sidebarView.leadingAnchor
                       constant:10.0],
    [self.historyNavItem.trailingAnchor
        constraintEqualToAnchor:self.sidebarView.trailingAnchor
                       constant:-10.0],
    [self.historyNavItem.bottomAnchor
        constraintEqualToAnchor:self.generalNavItem.topAnchor
                       constant:-3.0],

    [self.generalNavItem.leadingAnchor
        constraintEqualToAnchor:self.sidebarView.leadingAnchor
                       constant:10.0],
    [self.generalNavItem.trailingAnchor
        constraintEqualToAnchor:self.sidebarView.trailingAnchor
                       constant:-10.0],
    [self.generalNavItem.bottomAnchor
        constraintEqualToAnchor:self.agentsNavItem.topAnchor
                       constant:-3.0],

    [self.agentsNavItem.leadingAnchor
        constraintEqualToAnchor:self.sidebarView.leadingAnchor
                       constant:10.0],
    [self.agentsNavItem.trailingAnchor
        constraintEqualToAnchor:self.sidebarView.trailingAnchor
                       constant:-10.0],
    [self.agentsNavItem.bottomAnchor
        constraintEqualToAnchor:self.aboutNavItem.topAnchor
                       constant:-3.0],

    [self.aboutNavItem.leadingAnchor
        constraintEqualToAnchor:self.sidebarView.leadingAnchor
                       constant:10.0],
    [self.aboutNavItem.trailingAnchor
        constraintEqualToAnchor:self.sidebarView.trailingAnchor
                       constant:-10.0],
    [self.aboutNavItem.bottomAnchor
        constraintEqualToAnchor:self.sidebarView.bottomAnchor
                       constant:-14.0],
  ]];
}

#pragma mark - Notifications

- (void)registerNotifications {
  [[NSNotificationCenter defaultCenter]
      addObserver:self
         selector:@selector(configDidChange:)
             name:MSTConfigDidChangeNotification
           object:nil];
  [[NSNotificationCenter defaultCenter]
      addObserver:self
         selector:@selector(historyDidChange:)
             name:MSTUploadHistoryDidChangeNotification
           object:nil];
}

- (void)configDidChange:(NSNotification *)notification {
  dispatch_async(dispatch_get_main_queue(), ^{
    [self reloadHostsPreservingSelection:YES];
  });
}

- (void)historyDidChange:(NSNotification *)notification {
  dispatch_async(dispatch_get_main_queue(), ^{
    [self updateHistoryBadge];
  });
}

- (void)updateHistoryBadge {
  NSUInteger count = [MSTUploadHistoryManager sharedManager].historyItems.count;
  self.historyNavItem.badgeText =
      count > 0 ? [NSString stringWithFormat:@"%lu", (unsigned long)count] : nil;
}

#pragma mark - Public Navigation

- (void)showWindow {
  [self.window makeKeyAndOrderFront:nil];
  [NSApp activateIgnoringOtherApps:YES];
}

- (void)showHistory {
  [self showWindow];
  [self switchToDestination:MSTSidebarDestinationHistory host:nil];
}

- (void)showGeneral {
  [self showWindow];
  [self switchToDestination:MSTSidebarDestinationGeneral host:nil];
}

- (void)showAbout {
  [self showWindow];
  [self switchToDestination:MSTSidebarDestinationAbout host:nil];
}

- (void)showHostWithIdentifier:(NSString *)identifier {
  [self showWindow];
  MSTS3HostConfig *host =
      [[MSTConfigManager sharedManager] hostConfigWithIdentifier:identifier];
  if (host) {
    [self switchToDestination:MSTSidebarDestinationHost host:host];
  }
}

- (void)createNewHostWithProvider:(MSTS3ProviderType)provider {
  MSTS3HostConfig *newHost = [[MSTS3HostConfig alloc] init];
  newHost.providerType = provider;
  newHost.name = [MSTS3Region displayNameForProvider:provider];
  newHost.region = [MSTS3Region defaultRegionForProvider:provider];
  [[MSTConfigManager sharedManager] addHostConfig:newHost];
  [self reloadHostsPreservingSelection:NO];
  [self switchToDestination:MSTSidebarDestinationHost host:newHost];
}

#pragma mark - Content Switching

- (void)switchToDestination:(MSTSidebarDestination)destination
                       host:(nullable MSTS3HostConfig *)host {
  self.destination = destination;

  self.emptyHostNavItem.selectedItem =
      (destination == MSTSidebarDestinationHost && host == nil);
  self.historyNavItem.selectedItem =
      (destination == MSTSidebarDestinationHistory);
  self.generalNavItem.selectedItem =
      (destination == MSTSidebarDestinationGeneral);
  self.agentsNavItem.selectedItem = (destination == MSTSidebarDestinationAgents);
  self.aboutNavItem.selectedItem = (destination == MSTSidebarDestinationAbout);

  NSViewController *targetVC = nil;
  switch (destination) {
  case MSTSidebarDestinationHost: {
    self.selectedHostIdentifier = host.identifier;
    targetVC = self.configVC;
    [self.configVC setConfig:host];
    [self syncHostTableSelectionToIdentifier:host.identifier];
    break;
  }
  case MSTSidebarDestinationHistory:
    self.selectedHostIdentifier = nil;
    [self syncHostTableSelectionToIdentifier:nil];
    targetVC = self.historyVC;
    break;
  case MSTSidebarDestinationGeneral:
    self.selectedHostIdentifier = nil;
    [self syncHostTableSelectionToIdentifier:nil];
    targetVC = self.generalVC;
    break;
  case MSTSidebarDestinationAgents:
    self.selectedHostIdentifier = nil;
    [self syncHostTableSelectionToIdentifier:nil];
    targetVC = self.agentsVC;
    break;
  case MSTSidebarDestinationAbout:
    self.selectedHostIdentifier = nil;
    [self syncHostTableSelectionToIdentifier:nil];
    targetVC = self.aboutVC;
    break;
  }

  if (targetVC && targetVC != self.activeVC) {
    [self.activeVC.view removeFromSuperview];
    self.activeVC = targetVC;

    NSView *v = targetVC.view;
    v.translatesAutoresizingMaskIntoConstraints = NO;
    [self.detailContainer addSubview:v];
    [NSLayoutConstraint activateConstraints:@[
      [v.topAnchor constraintEqualToAnchor:self.detailContainer.topAnchor],
      [v.bottomAnchor constraintEqualToAnchor:self.detailContainer.bottomAnchor],
      [v.leadingAnchor constraintEqualToAnchor:self.detailContainer.leadingAnchor],
      [v.trailingAnchor constraintEqualToAnchor:self.detailContainer.trailingAnchor],
    ]];
  }
}

- (void)syncHostTableSelectionToIdentifier:(nullable NSString *)identifier {
  self.suppressTableSelection = YES;
  if (!identifier) {
    [self.hostsTableView deselectAll:nil];
    self.suppressTableSelection = NO;
    return;
  }
  NSArray<MSTS3HostConfig *> *configs =
      [MSTConfigManager sharedManager].hostConfigs;
  NSInteger targetRow = -1;
  for (NSUInteger i = 0; i < configs.count; i++) {
    if ([configs[i].identifier isEqualToString:identifier]) {
      targetRow = (NSInteger)i;
      break;
    }
  }
  if (targetRow >= 0) {
    [self.hostsTableView
            selectRowIndexes:[NSIndexSet indexSetWithIndex:(NSUInteger)targetRow]
        byExtendingSelection:NO];
  } else {
    [self.hostsTableView deselectAll:nil];
  }
  self.suppressTableSelection = NO;
}

- (void)reloadHostsPreservingSelection:(BOOL)preserve {
  NSArray<MSTS3HostConfig *> *configs =
      [MSTConfigManager sharedManager].hostConfigs;
  self.emptyHostNavItem.hidden = (configs.count > 0);
  self.hostsScrollView.hidden = (configs.count == 0);

  self.suppressTableSelection = YES;
  [self.hostsTableView reloadData];
  self.suppressTableSelection = NO;

  if (self.destination == MSTSidebarDestinationHost) {
    MSTS3HostConfig *target = nil;
    if (preserve && self.selectedHostIdentifier) {
      target = [[MSTConfigManager sharedManager]
          hostConfigWithIdentifier:self.selectedHostIdentifier];
    }
    if (!target) {
      target = [MSTConfigManager sharedManager].defaultHost ?: configs.firstObject;
    }
    [self switchToDestination:MSTSidebarDestinationHost host:target];
  }
}

#pragma mark - Navigation Actions

- (void)selectEmptyHostOnboarding:(id)sender {
  [self switchToDestination:MSTSidebarDestinationHost host:nil];
}

- (void)selectHistoryNav:(id)sender {
  [self switchToDestination:MSTSidebarDestinationHistory host:nil];
}

- (void)selectGeneralNav:(id)sender {
  [self switchToDestination:MSTSidebarDestinationGeneral host:nil];
}

- (void)selectAgentsNav:(id)sender {
  [self switchToDestination:MSTSidebarDestinationAgents host:nil];
}

- (void)selectAboutNav:(id)sender {
  [self switchToDestination:MSTSidebarDestinationAbout host:nil];
}

- (void)addHostClicked:(id)sender {
  // Show provider picker empty state if user clicks "+" while already on a host,
  // or directly create a new host. Showing a compact popover menu of providers
  // lets users pick AWS / R2 / S.EE / etc. in one crisp step.
  NSMenu *menu = [[NSMenu alloc] initWithTitle:@"Add Host"];
  for (MSTS3ProviderType type = MSTS3ProviderTypeAmazonS3;
       type <= MSTS3ProviderTypeSEE; type++) {
    NSMenuItem *item = [[NSMenuItem alloc]
        initWithTitle:[MSTS3Region displayNameForProvider:type]
               action:@selector(addHostWithProviderMenuItem:)
        keyEquivalent:@""];
    item.target = self;
    item.tag = type;
    NSImage *icon =
        [[NSImage imageNamed:[MSTS3Region iconNameForProvider:type]] copy];
    icon.size = NSMakeSize(16, 16);
    item.image = icon;
    [menu addItem:item];
  }
  NSView *anchor = [sender isKindOfClass:[NSView class]] ? sender : self.addHostButton;
  [menu popUpMenuPositioningItem:nil
                      atLocation:NSMakePoint(0, anchor.bounds.size.height + 4)
                          inView:anchor];
}

- (void)addHostWithProviderMenuItem:(NSMenuItem *)item {
  [self createNewHostWithProvider:(MSTS3ProviderType)item.tag];
}

- (void)showImportExportMenu:(NSView *)sender {
  NSMenu *menu = [[NSMenu alloc] init];
  NSMenuItem *importItem = [[NSMenuItem alloc] initWithTitle:@"Import Configs…"
                                                      action:@selector(importConfigs:)
                                               keyEquivalent:@""];
  importItem.target = self;
  importItem.image = MSTSymbolImage(@"square.and.arrow.down", 13, NSFontWeightRegular);
  [menu addItem:importItem];

  NSMenuItem *exportItem = [[NSMenuItem alloc] initWithTitle:@"Export Configs…"
                                                      action:@selector(exportConfigs:)
                                               keyEquivalent:@""];
  exportItem.target = self;
  exportItem.image = MSTSymbolImage(@"square.and.arrow.up", 13, NSFontWeightRegular);
  exportItem.enabled = [MSTConfigManager sharedManager].hostConfigs.count > 0;
  [menu addItem:exportItem];

  [menu popUpMenuPositioningItem:nil
                      atLocation:NSMakePoint(0, sender.bounds.size.height + 4)
                          inView:sender];
}

#pragma mark - Import / Export

- (void)exportConfigs:(id)sender {
  NSSavePanel *panel = [NSSavePanel savePanel];
  panel.title = @"Export Host Configs";
  panel.nameFieldStringValue = @"mist-config.json";
  panel.allowedContentTypes = @[ [UTType typeWithFilenameExtension:@"json"] ];
  panel.canCreateDirectories = YES;

  [panel beginSheetModalForWindow:self.window
                completionHandler:^(NSModalResponse result) {
                  if (result == NSModalResponseOK && panel.URL) {
                    NSError *error = nil;
                    BOOL ok = [[MSTConfigManager sharedManager]
                        exportConfigsToURL:panel.URL
                                     error:&error];
                    if (!ok) {
                      NSAlert *alert = [[NSAlert alloc] init];
                      alert.messageText = @"Export Failed";
                      alert.informativeText =
                          error.localizedDescription ?: @"Unknown error";
                      alert.alertStyle = NSAlertStyleWarning;
                      [alert addButtonWithTitle:@"OK"];
                      [alert beginSheetModalForWindow:self.window
                                    completionHandler:nil];
                    }
                  }
                }];
}

- (void)importConfigs:(id)sender {
  NSOpenPanel *panel = [NSOpenPanel openPanel];
  panel.title = @"Import Host Configs";
  panel.allowedContentTypes = @[ [UTType typeWithFilenameExtension:@"json"] ];
  panel.allowsMultipleSelection = NO;
  panel.canChooseDirectories = NO;

  [panel beginSheetModalForWindow:self.window
                completionHandler:^(NSModalResponse result) {
                  if (result != NSModalResponseOK || !panel.URL) {
                    return;
                  }
                  NSURL *fileURL = panel.URL;
                  NSAlert *confirm = [[NSAlert alloc] init];
                  confirm.messageText = @"Replace Existing Hosts?";
                  confirm.informativeText =
                      @"Importing replaces all existing host configurations.";
                  confirm.alertStyle = NSAlertStyleWarning;
                  [confirm addButtonWithTitle:@"Import"];
                  [confirm addButtonWithTitle:@"Cancel"];
                  [confirm
                      beginSheetModalForWindow:self.window
                             completionHandler:^(NSModalResponse resp) {
                               if (resp != NSAlertFirstButtonReturn) {
                                 return;
                               }
                               NSError *error = nil;
                               BOOL ok = [[MSTConfigManager sharedManager]
                                   importConfigsFromURL:fileURL
                                                  error:&error];
                               if (!ok) {
                                 NSAlert *err = [[NSAlert alloc] init];
                                 err.messageText = @"Import Failed";
                                 err.informativeText =
                                     error.localizedDescription ?: @"Unknown error";
                                 err.alertStyle = NSAlertStyleWarning;
                                 [err addButtonWithTitle:@"OK"];
                                 [err beginSheetModalForWindow:self.window
                                             completionHandler:nil];
                               } else {
                                 [self reloadHostsPreservingSelection:NO];
                               }
                             }];
                }];
}

#pragma mark - Host Context Menu & CRUD

- (void)menuNeedsUpdate:(NSMenu *)menu {
  if (menu != self.hostsTableView.menu) {
    return;
  }
  [menu removeAllItems];
  NSInteger row = self.hostsTableView.clickedRow;
  NSArray<MSTS3HostConfig *> *configs =
      [MSTConfigManager sharedManager].hostConfigs;
  if (row < 0 || row >= (NSInteger)configs.count) {
    return;
  }
  MSTS3HostConfig *config = configs[(NSUInteger)row];

  NSMenuItem *defaultItem =
      [[NSMenuItem alloc] initWithTitle:@"Set as Default"
                                 action:@selector(contextSetDefaultHost:)
                          keyEquivalent:@""];
  defaultItem.target = self;
  defaultItem.representedObject = config;
  defaultItem.enabled = !config.isDefault;
  [menu addItem:defaultItem];

  NSMenuItem *dupItem =
      [[NSMenuItem alloc] initWithTitle:@"Duplicate"
                                 action:@selector(contextDuplicateHost:)
                          keyEquivalent:@""];
  dupItem.target = self;
  dupItem.representedObject = config;
  [menu addItem:dupItem];

  [menu addItem:[NSMenuItem separatorItem]];

  NSMenuItem *delItem =
      [[NSMenuItem alloc] initWithTitle:@"Delete…"
                                 action:@selector(contextDeleteHost:)
                          keyEquivalent:@""];
  delItem.target = self;
  delItem.representedObject = config;
  [menu addItem:delItem];
}

- (void)contextSetDefaultHost:(NSMenuItem *)item {
  MSTS3HostConfig *config = item.representedObject;
  if (config) {
    [self setDefaultHost:config];
  }
}

- (void)contextDuplicateHost:(NSMenuItem *)item {
  MSTS3HostConfig *config = item.representedObject;
  if (config) {
    [self duplicateHost:config];
  }
}

- (void)contextDeleteHost:(NSMenuItem *)item {
  MSTS3HostConfig *config = item.representedObject;
  if (config) {
    [self confirmAndDeleteHost:config];
  }
}

- (void)setDefaultHost:(MSTS3HostConfig *)config {
  [[MSTConfigManager sharedManager]
      setDefaultHostWithIdentifier:config.identifier];
  [self reloadHostsPreservingSelection:YES];
}

- (void)duplicateHost:(MSTS3HostConfig *)config {
  MSTS3HostConfig *copy = [config copyWithNewIdentifier];
  [[MSTConfigManager sharedManager] addHostConfig:copy];
  [self reloadHostsPreservingSelection:NO];
  [self switchToDestination:MSTSidebarDestinationHost host:copy];
}

- (void)confirmAndDeleteHost:(MSTS3HostConfig *)config {
  NSAlert *alert = [[NSAlert alloc] init];
  alert.messageText =
      [NSString stringWithFormat:@"Delete \"%@\"?",
                                 config.name.length > 0 ? config.name : @"Host"];
  alert.informativeText =
      @"This host configuration will be removed from Mist.";
  alert.alertStyle = NSAlertStyleWarning;
  NSButton *delBtn = [alert addButtonWithTitle:@"Delete"];
  delBtn.hasDestructiveAction = YES;
  [alert addButtonWithTitle:@"Cancel"];

  [alert beginSheetModalForWindow:self.window
                completionHandler:^(NSModalResponse resp) {
                  if (resp != NSAlertFirstButtonReturn) {
                    return;
                  }
                  [[MSTConfigManager sharedManager] removeHostConfig:config];
                  [self reloadHostsPreservingSelection:NO];
                }];
}

#pragma mark - MSTS3ConfigViewControllerDelegate

- (void)configViewController:(NSViewController *)controller
    didRequestCreateHostWithProvider:(MSTS3ProviderType)provider {
  [self createNewHostWithProvider:provider];
}

- (void)configViewController:(NSViewController *)controller
    didRequestSetDefaultHost:(MSTS3HostConfig *)config {
  [self setDefaultHost:config];
}

- (void)configViewController:(NSViewController *)controller
     didRequestDuplicateHost:(MSTS3HostConfig *)config {
  [self duplicateHost:config];
}

- (void)configViewController:(NSViewController *)controller
        didRequestDeleteHost:(MSTS3HostConfig *)config {
  [self confirmAndDeleteHost:config];
}

#pragma mark - NSTableViewDataSource & Delegate

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView {
  return (NSInteger)[MSTConfigManager sharedManager].hostConfigs.count;
}

- (NSTableRowView *)tableView:(NSTableView *)tableView
                rowViewForRow:(NSInteger)row {
  MSTSidebarHostRowView *rowView =
      [tableView makeViewWithIdentifier:@"HostRowView" owner:self];
  if (!rowView) {
    rowView = [[MSTSidebarHostRowView alloc] initWithFrame:NSZeroRect];
    rowView.identifier = @"HostRowView";
  }
  return rowView;
}

- (NSView *)tableView:(NSTableView *)tableView
    viewForTableColumn:(NSTableColumn *)tableColumn
                   row:(NSInteger)row {
  NSArray<MSTS3HostConfig *> *configs =
      [MSTConfigManager sharedManager].hostConfigs;
  if (row < 0 || row >= (NSInteger)configs.count) {
    return nil;
  }
  MSTS3HostConfig *config = configs[(NSUInteger)row];

  NSTableCellView *cell = [tableView makeViewWithIdentifier:@"HostCell"
                                                      owner:self];
  if (!cell) {
    cell = [[NSTableCellView alloc] initWithFrame:NSZeroRect];
    cell.identifier = @"HostCell";

    MSTSurfaceView *iconTile = [[MSTSurfaceView alloc] init];
    iconTile.translatesAutoresizingMaskIntoConstraints = NO;
    iconTile.fillColor = [NSColor mst_surfaceColor];
    iconTile.borderColor = [NSColor mst_hairlineBorderColor];
    iconTile.borderWidth = 1.0;
    iconTile.cornerRadius = 7.0;
    [cell addSubview:iconTile];

    NSImageView *iconView = [[NSImageView alloc] init];
    iconView.translatesAutoresizingMaskIntoConstraints = NO;
    iconView.imageScaling = NSImageScaleProportionallyDown;
    iconView.tag = 101;
    [iconTile addSubview:iconView];

    NSTextField *nameLabel = MSTMakeLabel(
        @"", [NSFont mst_rowTitleFont], [NSColor labelColor]);
    nameLabel.tag = 102;
    [cell addSubview:nameLabel];

    NSTextField *subLabel = MSTMakeLabel(
        @"", [NSFont mst_smallCaptionFont], [NSColor secondaryLabelColor]);
    subLabel.tag = 103;
    [cell addSubview:subLabel];

    NSImageView *starView = [[NSImageView alloc] init];
    starView.translatesAutoresizingMaskIntoConstraints = NO;
    starView.image = MSTSymbolImage(@"star.fill", 10.5, NSFontWeightMedium);
    starView.contentTintColor = [NSColor mst_defaultStarColor];
    starView.toolTip = @"Default Host";
    starView.tag = 104;
    [cell addSubview:starView];

    [NSLayoutConstraint activateConstraints:@[
      [iconTile.leadingAnchor constraintEqualToAnchor:cell.leadingAnchor
                                             constant:14.0],
      [iconTile.centerYAnchor constraintEqualToAnchor:cell.centerYAnchor],
      [iconTile.widthAnchor constraintEqualToConstant:28.0],
      [iconTile.heightAnchor constraintEqualToConstant:28.0],

      [iconView.centerXAnchor constraintEqualToAnchor:iconTile.centerXAnchor],
      [iconView.centerYAnchor constraintEqualToAnchor:iconTile.centerYAnchor],
      [iconView.widthAnchor constraintEqualToConstant:18.0],
      [iconView.heightAnchor constraintEqualToConstant:18.0],

      [nameLabel.leadingAnchor constraintEqualToAnchor:iconTile.trailingAnchor
                                              constant:9.0],
      [nameLabel.topAnchor constraintEqualToAnchor:cell.topAnchor constant:7.0],
      [nameLabel.trailingAnchor
          constraintLessThanOrEqualToAnchor:starView.leadingAnchor
                                   constant:-6.0],

      [subLabel.leadingAnchor constraintEqualToAnchor:nameLabel.leadingAnchor],
      [subLabel.topAnchor constraintEqualToAnchor:nameLabel.bottomAnchor
                                         constant:1.0],
      [subLabel.trailingAnchor constraintEqualToAnchor:cell.trailingAnchor
                                              constant:-14.0],

      [starView.trailingAnchor constraintEqualToAnchor:cell.trailingAnchor
                                              constant:-15.0],
      [starView.centerYAnchor constraintEqualToAnchor:nameLabel.centerYAnchor],
      [starView.widthAnchor constraintEqualToConstant:13.0],
      [starView.heightAnchor constraintEqualToConstant:13.0],
    ]];
  }

  NSImageView *iconView = [cell viewWithTag:101];
  NSTextField *nameLabel = [cell viewWithTag:102];
  NSTextField *subLabel = [cell viewWithTag:103];
  NSImageView *starView = [cell viewWithTag:104];

  NSString *iconName = [MSTS3Region iconNameForProvider:config.providerType];
  iconView.image = [NSImage imageNamed:iconName];
  nameLabel.stringValue =
      config.name.length > 0 ? config.name : @"Untitled Host";
  if (config.providerType == MSTS3ProviderTypeSEE) {
    subLabel.stringValue = @"S.EE";
  } else if (config.bucket.length > 0) {
    subLabel.stringValue = config.bucket;
  } else {
    subLabel.stringValue =
        [MSTS3Region displayNameForProvider:config.providerType];
  }
  starView.hidden = !config.isDefault;

  return cell;
}

- (void)tableViewSelectionDidChange:(NSNotification *)notification {
  if (self.suppressTableSelection) {
    return;
  }
  NSInteger row = self.hostsTableView.selectedRow;
  NSArray<MSTS3HostConfig *> *configs =
      [MSTConfigManager sharedManager].hostConfigs;
  if (row >= 0 && row < (NSInteger)configs.count) {
    [self switchToDestination:MSTSidebarDestinationHost
                         host:configs[(NSUInteger)row]];
  }
}

@end
