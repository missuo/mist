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

static NSToolbarItemIdentifier const MSTToolbarItemTest = @"MSTToolbarItemTest";
static NSToolbarItemIdentifier const MSTToolbarItemSave = @"MSTToolbarItemSave";
static NSToolbarItemIdentifier const MSTToolbarItemClearHistory =
    @"MSTToolbarItemClearHistory";

#pragma mark - Sidebar Navigation Button

@interface MSTSidebarNavItemView : NSControl

@property(nonatomic, copy) NSString *titleText;
@property(nonatomic, copy) NSString *symbolName;
@property(nonatomic, copy) NSString *selectedSymbolName;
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
                   symbolName:(NSString *)symbolName
           selectedSymbolName:(NSString *)selectedSymbolName {
  self = [super initWithFrame:NSZeroRect];
  if (self) {
    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.wantsLayer = YES;
    _titleText = [title copy];
    _symbolName = [symbolName copy];
    _selectedSymbolName = [selectedSymbolName copy];

    _iconView = [[NSImageView alloc] init];
    _iconView.translatesAutoresizingMaskIntoConstraints = NO;
    _iconView.imageScaling = NSImageScaleNone;
    [self addSubview:_iconView];

    _titleLabel =
        MSTMakeLabel(title, [NSFont mst_rowTitleFont], [NSColor labelColor]);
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
                                              constant:9.0],
      [_iconView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
      [_iconView.widthAnchor constraintEqualToConstant:20.0],
      [_iconView.heightAnchor constraintEqualToConstant:20.0],

      [_titleLabel.leadingAnchor
          constraintEqualToAnchor:_iconView.trailingAnchor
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
      [_badgeLabel.trailingAnchor
          constraintEqualToAnchor:_badgeView.trailingAnchor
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
           options:(NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways |
                    NSTrackingInVisibleRect)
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
  [self.effectiveAppearance performAsCurrentDrawingAppearance:^{
    if (self.selectedItem) {
      self.layer.backgroundColor = [NSColor mst_accentSubtleFillColor].CGColor;
    } else {
      self.layer.backgroundColor =
          self.hovered ? [NSColor mst_surfaceHoverColor].CGColor : nil;
    }
  }];

  if (self.selectedItem) {
    self.iconView.image =
        MSTSymbolImage(self.selectedSymbolName, 14.0, NSFontWeightMedium);
    self.iconView.contentTintColor = [NSColor mst_accentColor];
    self.titleLabel.textColor = [NSColor mst_accentColor];
    self.titleLabel.font =
        [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
    self.badgeView.fillColor = [NSColor mst_accentSubtleFillColor];
    self.badgeLabel.textColor = [NSColor mst_accentColor];
  } else {
    self.iconView.image =
        MSTSymbolImage(self.symbolName, 14.0, NSFontWeightRegular);
    self.iconView.contentTintColor =
        self.hovered ? [NSColor labelColor] : [NSColor secondaryLabelColor];
    self.titleLabel.textColor = [NSColor labelColor];
    self.titleLabel.font = [NSFont mst_rowTitleFont];
    self.badgeView.fillColor = [NSColor mst_pillBackgroundColor];
    self.badgeLabel.textColor = [NSColor secondaryLabelColor];
  }
}

- (void)viewDidChangeEffectiveAppearance {
  [super viewDidChangeEffectiveAppearance];
  [self refreshStyle];
}

@end

#pragma mark - Host Table Row View

@interface MSTSidebarHostRowView : NSTableRowView
@property(nonatomic, assign) BOOL hovered;
@end

@implementation MSTSidebarHostRowView

- (void)updateTrackingAreas {
  [super updateTrackingAreas];
  for (NSTrackingArea *area in self.trackingAreas) {
    [self removeTrackingArea:area];
  }
  NSTrackingArea *area = [[NSTrackingArea alloc]
      initWithRect:NSZeroRect
           options:(NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways |
                    NSTrackingInVisibleRect)
             owner:self
          userInfo:nil];
  [self addTrackingArea:area];
}

- (void)mouseEntered:(NSEvent *)event {
  [super mouseEntered:event];
  self.hovered = YES;
  self.needsDisplay = YES;
}

- (void)mouseExited:(NSEvent *)event {
  [super mouseExited:event];
  self.hovered = NO;
  self.needsDisplay = YES;
}

- (void)setSelected:(BOOL)selected {
  [super setSelected:selected];
  [self updateCellSelectionStyle];
}

- (void)didAddSubview:(NSView *)subview {
  [super didAddSubview:subview];
  [self updateCellSelectionStyle];
}

- (void)updateCellSelectionStyle {
  for (NSView *sub in self.subviews) {
    NSTextField *nameLabel = [sub viewWithTag:102];
    if ([nameLabel isKindOfClass:[NSTextField class]]) {
      nameLabel.textColor =
          self.selected ? [NSColor mst_accentColor] : [NSColor labelColor];
      nameLabel.font = self.selected
                           ? [NSFont systemFontOfSize:13
                                               weight:NSFontWeightSemibold]
                           : [NSFont mst_rowTitleFont];
    }
  }
}

- (BOOL)isContextMenuTarget {
  if ([self.superview isKindOfClass:[MSTTableView class]]) {
    MSTTableView *tv = (MSTTableView *)self.superview;
    NSInteger row = [tv rowForView:self];
    return (row >= 0 && row == tv.contextMenuRow);
  }
  return NO;
}

- (void)drawBackgroundInRect:(NSRect)dirtyRect {
  BOOL contextTarget = [self isContextMenuTarget];
  if (!self.selected && (self.hovered || contextTarget)) {
    NSRect pillRect = NSInsetRect(self.bounds, 10.0, 2.0);
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:pillRect
                                                         xRadius:7.0
                                                         yRadius:7.0];
    [[NSColor mst_surfaceHoverColor] setFill];
    [path fill];
    if (contextTarget) {
      path.lineWidth = 1.0;
      [[NSColor mst_hairlineBorderColor] setStroke];
      [path stroke];
    }
  }
}

- (void)drawSelectionInRect:(NSRect)dirtyRect {
  if (self.selectionHighlightStyle == NSTableViewSelectionHighlightStyleNone) {
    return;
  }
  NSRect pillRect = NSInsetRect(self.bounds, 10.0, 2.0);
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
    NSTableViewDataSource, NSTableViewDelegate,
    NSToolbarDelegate, NSToolbarItemValidation,
    MSTS3ConfigViewControllerDelegate, MSTHistoryViewControllerDelegate>

@property(nonatomic, strong) NSSplitViewController *splitVC;
@property(nonatomic, strong) NSViewController *sidebarVC;
@property(nonatomic, strong) NSViewController *detailHostVC;
@property(nonatomic, strong) NSSplitViewItem *sidebarItem;
@property(nonatomic, strong) NSSplitViewItem *detailItem;

@property(nonatomic, strong) NSView *sidebarView;
@property(nonatomic, strong) MSTSurfaceView *detailContainer;

@property(nonatomic, strong) NSToolbar *toolbar;
@property(nonatomic, copy) NSArray<NSToolbarItemIdentifier> *activeToolbarIds;

@property(nonatomic, strong) MSTTableView *hostsTableView;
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
  NSWindow *window =
      [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 880, 640)
                                  styleMask:mask
                                    backing:NSBackingStoreBuffered
                                      defer:NO];
  window.title = @"Mist";
  window.toolbarStyle = NSWindowToolbarStyleUnified;
  window.titleVisibility = NSWindowTitleVisible;
  window.titlebarAppearsTransparent = NO;
  window.movableByWindowBackground = NO;
  window.minSize = NSMakeSize(780, 520);

  self = [super initWithWindow:window];
  if (self) {
    _activeToolbarIds = @[ NSToolbarSidebarTrackingSeparatorItemIdentifier ];
    [self setupViewControllers];
    [self setupSplitViewAndToolbar];
    [self registerNotifications];

    // Apply default size & autosave AFTER contentViewController is attached so
    // the initial window dimensions aren't overridden by the VC's default frame.
    [window setContentSize:NSMakeSize(880, 640)];
    [window center];
    [window setFrameAutosaveName:@"MistPreferencesWindow"];

    [self reloadHostsPreservingSelection:NO];
    [self updateHistoryBadge];
    [self refreshWindowChrome];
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
  self.historyVC.delegate = self;

  self.generalVC = [[MSTGeneralViewController alloc] init];
  self.agentsVC = [[MSTAgentsViewController alloc] init];
  self.aboutVC = [[MSTAboutViewController alloc] init];
}

- (void)setupSplitViewAndToolbar {
  // Sidebar controller (native vibrancy / macOS 26 floating glass via NSSplitViewItem)
  self.sidebarVC = [[NSViewController alloc] init];
  self.sidebarView = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 234, 640)];
  self.sidebarVC.view = self.sidebarView;
  [self setupSidebarContents];

  // Detail host controller
  self.detailHostVC = [[NSViewController alloc] init];
  self.detailContainer =
      [[MSTSurfaceView alloc] initWithFrame:NSMakeRect(0, 0, 646, 640)];
  self.detailContainer.fillColor = [NSColor mst_canvasBackgroundColor];
  self.detailHostVC.view = self.detailContainer;

  self.splitVC = [[NSSplitViewController alloc] init];
  self.splitVC.view.frame = NSMakeRect(0, 0, 880, 640);

  self.sidebarItem =
      [NSSplitViewItem sidebarWithViewController:self.sidebarVC];
  self.sidebarItem.canCollapse = NO;
  self.sidebarItem.minimumThickness = 224.0;
  self.sidebarItem.maximumThickness = 268.0;
  self.sidebarItem.holdingPriority = NSLayoutPriorityDefaultHigh;
  self.sidebarItem.titlebarSeparatorStyle = NSTitlebarSeparatorStyleNone;

  self.detailItem =
      [NSSplitViewItem splitViewItemWithViewController:self.detailHostVC];
  self.detailItem.minimumThickness = 540.0;
  self.detailItem.titlebarSeparatorStyle = NSTitlebarSeparatorStyleAutomatic;

  self.splitVC.splitViewItems = @[ self.sidebarItem, self.detailItem ];
  self.window.contentViewController = self.splitVC;

  // Unified native toolbar
  self.toolbar = [[NSToolbar alloc] initWithIdentifier:@"MistPreferencesToolbar"];
  self.toolbar.delegate = self;
  self.toolbar.displayMode = NSToolbarDisplayModeIconOnly;
  self.toolbar.allowsUserCustomization = NO;
  self.window.toolbar = self.toolbar;
}

- (void)setupSidebarContents {
  // Hosts section header (pinned to safeAreaLayoutGuide below traffic lights)
  NSTextField *hostsHeader =
      MSTMakeLabel(@"Hosts",
                   [NSFont systemFontOfSize:11.5 weight:NSFontWeightSemibold],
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
  self.hostsTableView = [[MSTTableView alloc] initWithFrame:NSZeroRect];
  self.hostsTableView.delegate = self;
  self.hostsTableView.dataSource = self;
  self.hostsTableView.headerView = nil;
  self.hostsTableView.backgroundColor = [NSColor clearColor];
  self.hostsTableView.style = NSTableViewStylePlain;
  self.hostsTableView.rowHeight = 46.0;
  self.hostsTableView.intercellSpacing = NSMakeSize(0, 2);
  self.hostsTableView.allowsEmptySelection = YES;
  self.hostsTableView.focusRingType = NSFocusRingTypeNone;

  NSTableColumn *hostCol = [[NSTableColumn alloc] initWithIdentifier:@"host"];
  hostCol.resizingMask = NSTableColumnAutoresizingMask;
  [self.hostsTableView addTableColumn:hostCol];

  __weak typeof(self) weakSelf = self;
  self.hostsTableView.contextMenuProvider = ^NSMenu *(NSInteger row) {
    return [weakSelf contextMenuForHostAtRow:row];
  };

  self.hostsScrollView = [[NSScrollView alloc] initWithFrame:NSZeroRect];
  self.hostsScrollView.translatesAutoresizingMaskIntoConstraints = NO;
  self.hostsScrollView.documentView = self.hostsTableView;
  self.hostsScrollView.drawsBackground = NO;
  self.hostsScrollView.borderType = NSNoBorder;
  self.hostsScrollView.hasVerticalScroller = YES;
  self.hostsScrollView.autohidesScrollers = YES;
  self.hostsScrollView.automaticallyAdjustsContentInsets = NO;
  [self.sidebarView addSubview:self.hostsScrollView];

  // Empty prompt in sidebar when zero hosts
  self.emptyHostNavItem =
      [[MSTSidebarNavItemView alloc] initWithTitle:@"Add a Host"
                                        symbolName:@"plus.circle"
                                selectedSymbolName:@"plus.circle.fill"];
  self.emptyHostNavItem.target = self;
  self.emptyHostNavItem.action = @selector(selectEmptyHostOnboarding:);
  self.emptyHostNavItem.hidden = YES;
  [self.sidebarView addSubview:self.emptyHostNavItem];

  // Bottom separator + app navigation items (unified monochrome SF Symbols)
  MSTDividerView *bottomDivider = [[MSTDividerView alloc] init];
  [self.sidebarView addSubview:bottomDivider];

  self.historyNavItem =
      [[MSTSidebarNavItemView alloc] initWithTitle:@"History"
                                        symbolName:@"clock"
                                selectedSymbolName:@"clock.fill"];
  self.historyNavItem.target = self;
  self.historyNavItem.action = @selector(selectHistoryNav:);
  [self.sidebarView addSubview:self.historyNavItem];

  self.generalNavItem =
      [[MSTSidebarNavItemView alloc] initWithTitle:@"General"
                                        symbolName:@"gearshape"
                                selectedSymbolName:@"gearshape.fill"];
  self.generalNavItem.target = self;
  self.generalNavItem.action = @selector(selectGeneralNav:);
  [self.sidebarView addSubview:self.generalNavItem];

  self.agentsNavItem =
      [[MSTSidebarNavItemView alloc] initWithTitle:@"AI Agents"
                                        symbolName:@"cpu"
                                selectedSymbolName:@"cpu.fill"];
  self.agentsNavItem.target = self;
  self.agentsNavItem.action = @selector(selectAgentsNav:);
  [self.sidebarView addSubview:self.agentsNavItem];

  self.aboutNavItem =
      [[MSTSidebarNavItemView alloc] initWithTitle:@"About"
                                        symbolName:@"info.circle"
                                selectedSymbolName:@"info.circle.fill"];
  self.aboutNavItem.target = self;
  self.aboutNavItem.action = @selector(selectAboutNav:);
  [self.sidebarView addSubview:self.aboutNavItem];

  [NSLayoutConstraint activateConstraints:@[
    // Hosts header row sits cleanly below native traffic lights via safe area
    [hostsHeader.topAnchor
        constraintEqualToAnchor:self.sidebarView.safeAreaLayoutGuide.topAnchor
                       constant:8.0],
    [hostsHeader.leadingAnchor
        constraintEqualToAnchor:self.sidebarView.leadingAnchor
                       constant:18.0],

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
                       constant:16.0],
    [bottomDivider.trailingAnchor
        constraintEqualToAnchor:self.sidebarView.trailingAnchor
                       constant:-16.0],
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

#pragma mark - Unified Toolbar & Window Title

- (void)refreshWindowChrome {
  NSString *title = @"Mist";
  NSString *subtitle = @"";
  NSTitlebarSeparatorStyle separatorStyle = NSTitlebarSeparatorStyleAutomatic;
  NSArray<NSToolbarItemIdentifier> *desiredIds =
      @[ NSToolbarSidebarTrackingSeparatorItemIdentifier ];

  switch (self.destination) {
  case MSTSidebarDestinationHost: {
    if (self.configVC.config) {
      title = self.configVC.headerTitle.length > 0 ? self.configVC.headerTitle
                                                   : @"Host";
      subtitle = self.configVC.headerSubtitle ?: @"";
      desiredIds = @[
        NSToolbarSidebarTrackingSeparatorItemIdentifier,
        NSToolbarFlexibleSpaceItemIdentifier,
        MSTToolbarItemTest,
        MSTToolbarItemSave,
      ];
    } else {
      title = @"Hosts";
      subtitle = @"";
      separatorStyle = NSTitlebarSeparatorStyleNone;
    }
    break;
  }
  case MSTSidebarDestinationHistory: {
    title = @"History";
    subtitle = self.historyVC.summarySubtitle ?: @"";
    desiredIds = @[
      NSToolbarSidebarTrackingSeparatorItemIdentifier,
      NSToolbarFlexibleSpaceItemIdentifier,
      MSTToolbarItemClearHistory,
    ];
    break;
  }
  case MSTSidebarDestinationGeneral:
    title = @"General";
    subtitle = @"Startup, link format, iCloud sync, and image handling";
    break;
  case MSTSidebarDestinationAgents:
    title = @"AI Agents";
    subtitle = @"Connect Claude Code, Codex, and MCP clients";
    break;
  case MSTSidebarDestinationAbout:
    title = @"About";
    subtitle = @"";
    separatorStyle = NSTitlebarSeparatorStyleNone;
    break;
  }

  self.window.title = title;
  self.window.subtitle = subtitle;
  self.detailItem.titlebarSeparatorStyle = separatorStyle;

  [self syncToolbarItemsToIdentifiers:desiredIds];
  [self updateDynamicToolbarItemStates];
}

- (void)syncToolbarItemsToIdentifiers:
    (NSArray<NSToolbarItemIdentifier> *)desiredIds {
  if ([self.activeToolbarIds isEqualToArray:desiredIds]) {
    return;
  }
  self.activeToolbarIds = [desiredIds copy];

  // Keep NSToolbarSidebarTrackingSeparatorItemIdentifier anchored at index 0
  // so the window title & sidebar divider never jitter when switching sections.
  NSUInteger startIndex =
      (self.toolbar.items.count > 0 &&
       [self.toolbar.items[0].itemIdentifier
           isEqualToString:NSToolbarSidebarTrackingSeparatorItemIdentifier] &&
       desiredIds.count > 0 &&
       [desiredIds[0]
           isEqualToString:NSToolbarSidebarTrackingSeparatorItemIdentifier])
          ? 1
          : 0;

  while (self.toolbar.items.count > startIndex) {
    [self.toolbar removeItemAtIndex:(NSInteger)self.toolbar.items.count - 1];
  }
  for (NSUInteger i = startIndex; i < desiredIds.count; i++) {
    [self.toolbar insertItemWithItemIdentifier:desiredIds[i]
                                       atIndex:(NSInteger)i];
  }
}

- (void)updateDynamicToolbarItemStates {
  for (NSToolbarItem *item in self.toolbar.items) {
    if ([item.itemIdentifier isEqualToString:MSTToolbarItemTest]) {
      BOOL testing = self.configVC.isValidating;
      item.title = testing ? @"Testing…" : @"Test";
      item.enabled = !testing;
    } else if ([item.itemIdentifier isEqualToString:MSTToolbarItemSave]) {
      BOOL dirty = self.configVC.hasUnsavedChanges;
      item.title = dirty ? @"Save •" : @"Save";
      if ([item.view isKindOfClass:[NSButton class]]) {
        ((NSButton *)item.view).title = item.title;
      }
    } else if ([item.itemIdentifier isEqualToString:MSTToolbarItemClearHistory]) {
      item.enabled = self.historyVC.canClearHistory;
    }
  }
}

#pragma mark - NSToolbarDelegate

- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers:
    (NSToolbar *)toolbar {
  return self.activeToolbarIds;
}

- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers:
    (NSToolbar *)toolbar {
  return @[
    NSToolbarSidebarTrackingSeparatorItemIdentifier,
    NSToolbarFlexibleSpaceItemIdentifier,
    MSTToolbarItemTest,
    MSTToolbarItemSave,
    MSTToolbarItemClearHistory,
  ];
}

- (NSToolbarItem *)toolbar:(NSToolbar *)toolbar
        itemForItemIdentifier:(NSToolbarItemIdentifier)itemIdentifier
    willBeInsertedIntoToolbar:(BOOL)flag {
  if ([itemIdentifier isEqualToString:MSTToolbarItemTest]) {
    NSToolbarItem *item =
        [[NSToolbarItem alloc] initWithItemIdentifier:itemIdentifier];
    item.label = @"Test";
    item.title = @"Test";
    item.toolTip = @"Upload a 1×1 test image to verify credentials";
    item.bordered = YES;
    item.autovalidates = NO;
    item.target = self;
    item.action = @selector(toolbarTestClicked:);
    return item;
  }

  if ([itemIdentifier isEqualToString:MSTToolbarItemSave]) {
    NSToolbarItem *item =
        [[NSToolbarItem alloc] initWithItemIdentifier:itemIdentifier];
    item.label = @"Save";
    item.toolTip = @"Save Host Settings (⌘S)";
    item.autovalidates = NO;
    if (@available(macOS 26.0, *)) {
      item.title = @"Save";
      item.bordered = YES;
      item.style = NSToolbarItemStyleProminent;
      item.backgroundTintColor = [NSColor mst_accentColor];
      item.target = self;
      item.action = @selector(toolbarSaveClicked:);
    } else {
      NSButton *btn = [NSButton buttonWithTitle:@"Save"
                                         target:self
                                         action:@selector(toolbarSaveClicked:)];
      btn.bezelStyle = NSBezelStyleRounded;
      btn.bezelColor = [NSColor mst_accentColor];
      item.view = btn;
    }
    return item;
  }

  if ([itemIdentifier isEqualToString:MSTToolbarItemClearHistory]) {
    NSToolbarItem *item =
        [[NSToolbarItem alloc] initWithItemIdentifier:itemIdentifier];
    item.label = @"Clear All";
    item.title = @"Clear All";
    item.toolTip = @"Clear all recorded upload history";
    item.bordered = YES;
    item.autovalidates = NO;
    item.target = self;
    item.action = @selector(toolbarClearHistoryClicked:);
    return item;
  }

  return nil;
}

- (BOOL)validateToolbarItem:(NSToolbarItem *)item {
  if ([item.itemIdentifier isEqualToString:MSTToolbarItemTest]) {
    return !self.configVC.isValidating;
  }
  if ([item.itemIdentifier isEqualToString:MSTToolbarItemClearHistory]) {
    return self.historyVC.canClearHistory;
  }
  return YES;
}

#pragma mark - Toolbar Actions

- (void)toolbarTestClicked:(id)sender {
  [self.configVC validateCurrentConfig];
}

- (void)toolbarSaveClicked:(id)sender {
  [self.configVC saveCurrentConfig];
}

- (void)toolbarClearHistoryClicked:(id)sender {
  [self.historyVC clearAllHistory:sender];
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

- (void)promptAddNewHost {
  [self showWindow];
  [self addHostClicked:self.addHostButton];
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
  self.agentsNavItem.selectedItem =
      (destination == MSTSidebarDestinationAgents);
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
    if (self.activeVC) {
      [self.activeVC.view removeFromSuperview];
      [self.activeVC removeFromParentViewController];
    }
    self.activeVC = targetVC;
    [self.detailHostVC addChildViewController:targetVC];

    NSView *v = targetVC.view;
    v.translatesAutoresizingMaskIntoConstraints = NO;
    [self.detailContainer addSubview:v];
    [NSLayoutConstraint activateConstraints:@[
      [v.topAnchor constraintEqualToAnchor:self.detailContainer.topAnchor],
      [v.bottomAnchor constraintEqualToAnchor:self.detailContainer.bottomAnchor],
      [v.leadingAnchor
          constraintEqualToAnchor:self.detailContainer.leadingAnchor],
      [v.trailingAnchor
          constraintEqualToAnchor:self.detailContainer.trailingAnchor],
    ]];
  }

  [self refreshWindowChrome];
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
      target =
          [MSTConfigManager sharedManager].defaultHost ?: configs.firstObject;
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
  NSView *anchor =
      [sender isKindOfClass:[NSView class]] ? sender : self.addHostButton;
  [menu popUpMenuPositioningItem:nil
                      atLocation:NSMakePoint(0, anchor.bounds.size.height + 4)
                          inView:anchor];
}

- (void)addHostWithProviderMenuItem:(NSMenuItem *)item {
  [self createNewHostWithProvider:(MSTS3ProviderType)item.tag];
}

- (void)showImportExportMenu:(NSView *)sender {
  NSMenu *menu = [[NSMenu alloc] init];
  NSMenuItem *importItem =
      [[NSMenuItem alloc] initWithTitle:@"Import Configs…"
                                 action:@selector(importConfigs:)
                          keyEquivalent:@""];
  importItem.target = self;
  importItem.image =
      MSTSymbolImage(@"square.and.arrow.down", 13, NSFontWeightRegular);
  [menu addItem:importItem];

  NSMenuItem *exportItem =
      [[NSMenuItem alloc] initWithTitle:@"Export Configs…"
                                 action:@selector(exportConfigs:)
                          keyEquivalent:@""];
  exportItem.target = self;
  exportItem.image =
      MSTSymbolImage(@"square.and.arrow.up", 13, NSFontWeightRegular);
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

- (nullable NSMenu *)contextMenuForHostAtRow:(NSInteger)row {
  NSArray<MSTS3HostConfig *> *configs =
      [MSTConfigManager sharedManager].hostConfigs;
  if (row < 0 || row >= (NSInteger)configs.count) {
    return nil;
  }
  MSTS3HostConfig *config = configs[(NSUInteger)row];
  NSMenu *menu = [[NSMenu alloc] init];
  menu.autoenablesItems = NO;

  NSMenuItem *defaultItem =
      [[NSMenuItem alloc] initWithTitle:@"Set as Default"
                                 action:@selector(contextSetDefaultHost:)
                          keyEquivalent:@""];
  defaultItem.target = self;
  defaultItem.representedObject = config;
  defaultItem.image = MSTSymbolImage(@"star", 13, NSFontWeightRegular);
  defaultItem.enabled = !config.isDefault;
  [menu addItem:defaultItem];

  NSMenuItem *dupItem =
      [[NSMenuItem alloc] initWithTitle:@"Duplicate"
                                 action:@selector(contextDuplicateHost:)
                          keyEquivalent:@""];
  dupItem.target = self;
  dupItem.representedObject = config;
  dupItem.image = MSTSymbolImage(@"doc.on.doc", 13, NSFontWeightRegular);
  [menu addItem:dupItem];

  [menu addItem:[NSMenuItem separatorItem]];

  NSMenuItem *delItem =
      [[NSMenuItem alloc] initWithTitle:@"Delete…"
                                 action:@selector(contextDeleteHost:)
                          keyEquivalent:@""];
  delItem.target = self;
  delItem.representedObject = config;
  delItem.image = MSTSymbolImage(@"trash", 13, NSFontWeightRegular);
  [menu addItem:delItem];
  return menu;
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

#pragma mark - Child Controller Delegates

- (void)configViewController:(NSViewController *)controller
    didRequestCreateHostWithProvider:(MSTS3ProviderType)provider {
  [self createNewHostWithProvider:provider];
}

- (void)configViewControllerDidUpdateToolbarState:(NSViewController *)controller {
  if (self.destination == MSTSidebarDestinationHost) {
    [self refreshWindowChrome];
  }
}

- (void)historyViewControllerDidUpdateSummary:(NSViewController *)controller {
  if (self.destination == MSTSidebarDestinationHistory) {
    [self refreshWindowChrome];
  }
}

#pragma mark - Responder Actions (⌘S / ⌘N)

- (void)saveDocument:(id)sender {
  if (self.destination == MSTSidebarDestinationHost && self.configVC.config) {
    [self.configVC saveCurrentConfig];
  }
}

- (void)newDocument:(id)sender {
  [self promptAddNewHost];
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

    NSTextField *nameLabel =
        MSTMakeLabel(@"", [NSFont mst_rowTitleFont], [NSColor labelColor]);
    nameLabel.tag = 102;
    [cell addSubview:nameLabel];

    NSTextField *subLabel = MSTMakeLabel(@"", [NSFont mst_smallCaptionFont],
                                         [NSColor secondaryLabelColor]);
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
                                             constant:18.0],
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
                                              constant:-16.0],

      [starView.trailingAnchor constraintEqualToAnchor:cell.trailingAnchor
                                              constant:-17.0],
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

  BOOL isSelectedRow =
      (self.destination == MSTSidebarDestinationHost &&
       [config.identifier isEqualToString:self.selectedHostIdentifier]);
  nameLabel.textColor =
      isSelectedRow ? [NSColor mst_accentColor] : [NSColor labelColor];
  nameLabel.font = isSelectedRow
                       ? [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold]
                       : [NSFont mst_rowTitleFont];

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
