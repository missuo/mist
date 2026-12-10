//
//  MSTHistoryViewController.m
//  Mist
//

#import "MSTHistoryViewController.h"
#import "MSTConfigManager.h"
#import "MSTDesignSystem.h"
#import "MSTUploadHistoryItem.h"
#import "MSTUploadHistoryManager.h"
#import <QuartzCore/QuartzCore.h>

#pragma mark - History Table Row View

@interface MSTHistoryTableRowView : NSTableRowView
@property(nonatomic, assign) BOOL hovered;
@end

@implementation MSTHistoryTableRowView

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
    NSRect rect = NSInsetRect(self.bounds, 6.0, 2.0);
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:rect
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
  NSRect rect = NSInsetRect(self.bounds, 6.0, 2.0);
  NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:rect
                                                       xRadius:7.0
                                                       yRadius:7.0];
  [[NSColor mst_accentSubtleFillColor] setFill];
  [path fill];
}

- (void)drawSeparatorInRect:(NSRect)dirtyRect {
  if (self.selected || self.nextRowSelected || self.hovered ||
      [self isContextMenuTarget]) {
    return;
  }
  NSRect sep = NSMakeRect(66.0, self.bounds.size.height - 1.0,
                          self.bounds.size.width - 78.0, 1.0);
  [[NSColor mst_rowSeparatorColor] setFill];
  NSRectFillUsingOperation(sep, NSCompositingOperationSourceOver);
}

- (NSBackgroundStyle)interiorBackgroundStyle {
  return NSBackgroundStyleNormal;
}

@end

#pragma mark - History Cell View

@interface MSTHistoryCellView : NSTableCellView

@property(nonatomic, strong) MSTSurfaceView *thumbFrame;
@property(nonatomic, strong) NSImageView *thumbImageView;
@property(nonatomic, strong) NSTextField *filenameLabel;
@property(nonatomic, strong) MSTSurfaceView *hostPill;
@property(nonatomic, strong) NSTextField *hostPillLabel;
@property(nonatomic, strong) NSTextField *urlLabel;
@property(nonatomic, strong) NSTextField *metaDateLabel;
@property(nonatomic, strong) NSTextField *metaSizeLabel;
@property(nonatomic, strong) MSTIconButton *linkCopyButton;
@property(nonatomic, strong) MSTIconButton *linkOpenButton;
@property(nonatomic, strong) MSTIconButton *rowDeleteButton;

@property(nonatomic, copy, nullable) NSString *itemIdentifier;

@end

@implementation MSTHistoryCellView

- (instancetype)initWithFrame:(NSRect)frameRect {
  self = [super initWithFrame:frameRect];
  if (self) {
    _thumbFrame = [[MSTSurfaceView alloc] init];
    _thumbFrame.translatesAutoresizingMaskIntoConstraints = NO;
    _thumbFrame.fillColor = [NSColor mst_pillBackgroundColor];
    _thumbFrame.borderColor = [NSColor mst_hairlineBorderColor];
    _thumbFrame.borderWidth = 1.0;
    _thumbFrame.cornerRadius = 7.0;
    [self addSubview:_thumbFrame];

    _thumbImageView = [[NSImageView alloc] init];
    _thumbImageView.translatesAutoresizingMaskIntoConstraints = NO;
    _thumbImageView.imageScaling = NSImageScaleProportionallyUpOrDown;
    _thumbImageView.wantsLayer = YES;
    _thumbImageView.layer.cornerRadius = 6.0;
    _thumbImageView.layer.cornerCurve = kCACornerCurveContinuous;
    _thumbImageView.layer.masksToBounds = YES;
    [_thumbFrame addSubview:_thumbImageView];

    _filenameLabel = MSTMakeLabel(@"", [NSFont mst_rowTitleFont],
                                  [NSColor labelColor]);
    [_filenameLabel
        setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                 forOrientation:NSLayoutConstraintOrientationHorizontal];
    [self addSubview:_filenameLabel];

    _hostPill = [[MSTSurfaceView alloc] init];
    _hostPill.translatesAutoresizingMaskIntoConstraints = NO;
    _hostPill.fillColor = [NSColor mst_pillBackgroundColor];
    _hostPill.cornerRadius = 4.0;
    [self addSubview:_hostPill];

    _hostPillLabel = MSTMakeLabel(@"",
                                  [NSFont systemFontOfSize:10.5
                                                    weight:NSFontWeightMedium],
                                  [NSColor secondaryLabelColor]);
    [_hostPill addSubview:_hostPillLabel];

    _urlLabel = MSTMakeLabel(@"", [NSFont monospacedSystemFontOfSize:11
                                                              weight:NSFontWeightRegular],
                             [NSColor secondaryLabelColor]);
    _urlLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [_urlLabel
        setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                 forOrientation:NSLayoutConstraintOrientationHorizontal];
    [self addSubview:_urlLabel];

    _metaDateLabel = MSTMakeLabel(
        @"", [NSFont mst_tabularFontOfSize:11 weight:NSFontWeightRegular],
        [NSColor secondaryLabelColor]);
    _metaDateLabel.alignment = NSTextAlignmentRight;

    _metaSizeLabel = MSTMakeLabel(
        @"", [NSFont mst_tabularFontOfSize:10.5 weight:NSFontWeightRegular],
        [NSColor tertiaryLabelColor]);
    _metaSizeLabel.alignment = NSTextAlignmentRight;

    NSStackView *metaStack = [[NSStackView alloc] init];
    metaStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    metaStack.alignment = NSLayoutAttributeTrailing;
    metaStack.spacing = 3.0;
    metaStack.translatesAutoresizingMaskIntoConstraints = NO;
    [metaStack addArrangedSubview:_metaDateLabel];
    [metaStack addArrangedSubview:_metaSizeLabel];
    [self addSubview:metaStack];

    _linkCopyButton = [MSTIconButton buttonWithSymbol:@"doc.on.doc"
                                            pointSize:12.5
                                              tooltip:@"Copy Formatted Link"
                                               target:nil
                                               action:nil];
    _linkOpenButton = [MSTIconButton buttonWithSymbol:@"arrow.up.right.square"
                                            pointSize:12.5
                                              tooltip:@"Open in Browser"
                                               target:nil
                                               action:nil];
    _rowDeleteButton = [MSTIconButton buttonWithSymbol:@"trash"
                                             pointSize:12.5
                                               tooltip:@"Delete Entry"
                                                target:nil
                                                action:nil];
    _rowDeleteButton.hoverSymbolTintColor = [NSColor mst_dangerColor];

    [self addSubview:_linkCopyButton];
    [self addSubview:_linkOpenButton];
    [self addSubview:_rowDeleteButton];

    [NSLayoutConstraint activateConstraints:@[
      [_thumbFrame.leadingAnchor constraintEqualToAnchor:self.leadingAnchor
                                                constant:14.0],
      [_thumbFrame.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
      [_thumbFrame.widthAnchor constraintEqualToConstant:40.0],
      [_thumbFrame.heightAnchor constraintEqualToConstant:40.0],

      [_thumbImageView.topAnchor constraintEqualToAnchor:_thumbFrame.topAnchor
                                                constant:1.0],
      [_thumbImageView.bottomAnchor
          constraintEqualToAnchor:_thumbFrame.bottomAnchor
                         constant:-1.0],
      [_thumbImageView.leadingAnchor
          constraintEqualToAnchor:_thumbFrame.leadingAnchor
                         constant:1.0],
      [_thumbImageView.trailingAnchor
          constraintEqualToAnchor:_thumbFrame.trailingAnchor
                         constant:-1.0],

      [_filenameLabel.leadingAnchor
          constraintEqualToAnchor:_thumbFrame.trailingAnchor
                         constant:12.0],
      [_filenameLabel.topAnchor constraintEqualToAnchor:self.topAnchor
                                               constant:11.0],

      [_hostPill.leadingAnchor
          constraintEqualToAnchor:_filenameLabel.trailingAnchor
                         constant:8.0],
      [_hostPill.centerYAnchor
          constraintEqualToAnchor:_filenameLabel.centerYAnchor],
      [_hostPill.heightAnchor constraintEqualToConstant:17.0],
      [_hostPill.trailingAnchor
          constraintLessThanOrEqualToAnchor:metaStack.leadingAnchor
                                   constant:-12.0],

      [_hostPillLabel.leadingAnchor
          constraintEqualToAnchor:_hostPill.leadingAnchor
                         constant:6.0],
      [_hostPillLabel.trailingAnchor
          constraintEqualToAnchor:_hostPill.trailingAnchor
                         constant:-6.0],
      [_hostPillLabel.centerYAnchor
          constraintEqualToAnchor:_hostPill.centerYAnchor],

      [_urlLabel.leadingAnchor
          constraintEqualToAnchor:_filenameLabel.leadingAnchor],
      [_urlLabel.topAnchor constraintEqualToAnchor:_filenameLabel.bottomAnchor
                                          constant:3.0],
      [_urlLabel.trailingAnchor
          constraintLessThanOrEqualToAnchor:metaStack.leadingAnchor
                                   constant:-12.0],

      [_rowDeleteButton.trailingAnchor
          constraintEqualToAnchor:self.trailingAnchor
                         constant:-12.0],
      [_rowDeleteButton.centerYAnchor
          constraintEqualToAnchor:self.centerYAnchor],
      [_rowDeleteButton.widthAnchor constraintEqualToConstant:26.0],
      [_rowDeleteButton.heightAnchor constraintEqualToConstant:26.0],

      [_linkOpenButton.trailingAnchor
          constraintEqualToAnchor:_rowDeleteButton.leadingAnchor
                         constant:-2.0],
      [_linkOpenButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
      [_linkOpenButton.widthAnchor constraintEqualToConstant:26.0],
      [_linkOpenButton.heightAnchor constraintEqualToConstant:26.0],

      [_linkCopyButton.trailingAnchor
          constraintEqualToAnchor:_linkOpenButton.leadingAnchor
                         constant:-2.0],
      [_linkCopyButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
      [_linkCopyButton.widthAnchor constraintEqualToConstant:26.0],
      [_linkCopyButton.heightAnchor constraintEqualToConstant:26.0],

      [metaStack.trailingAnchor
          constraintEqualToAnchor:_linkCopyButton.leadingAnchor
                         constant:-12.0],
      [metaStack.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
      [metaStack.widthAnchor constraintGreaterThanOrEqualToConstant:66.0],
    ]];
  }
  return self;
}

@end

#pragma mark - History View Controller

@interface MSTHistoryViewController () <NSTableViewDataSource,
                                        NSTableViewDelegate,
                                        NSSearchFieldDelegate,
                                        NSMenuItemValidation>

@property(nonatomic, copy, readwrite) NSString *summarySubtitle;
@property(nonatomic, assign, readwrite) BOOL canClearHistory;

@property(nonatomic, strong) NSSearchField *searchField;
@property(nonatomic, strong) NSPopUpButton *hostFilterPopup;

@property(nonatomic, strong) MSTSurfaceView *listContainer;
@property(nonatomic, strong) NSScrollView *scrollView;
@property(nonatomic, strong) MSTTableView *tableView;

@property(nonatomic, strong) NSView *emptyStateView;
@property(nonatomic, strong) NSImageView *emptyIconView;
@property(nonatomic, strong) NSTextField *emptyTitleLabel;
@property(nonatomic, strong) NSTextField *emptySubtitleLabel;

@property(nonatomic, strong) MSTSurfaceView *toastView;
@property(nonatomic, strong) NSTextField *toastLabel;

@property(nonatomic, strong) NSArray<MSTUploadHistoryItem *> *allItems;
@property(nonatomic, strong) NSArray<MSTUploadHistoryItem *> *filteredItems;
@property(nonatomic, copy) NSString *selectedHostFilter;

// Hover image preview
@property(nonatomic, strong) NSPopover *previewPopover;
@property(nonatomic, strong) NSImageView *previewImageView;
@property(nonatomic, strong) NSTextField *previewCaptionLabel;
@property(nonatomic, assign) NSInteger previewRow;
@property(nonatomic, strong, nullable) NSURLSessionDataTask *previewTask;
@property(nonatomic, strong) NSCache<NSString *, NSImage *> *previewCache;

@end

@implementation MSTHistoryViewController

- (void)loadView {
  self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 620, 560)];
}

- (void)viewDidLoad {
  [super viewDidLoad];
  self.selectedHostFilter = @"__ALL__";
  [self setupUI];
  [self loadHistory];
  [self registerNotifications];
}

- (void)dealloc {
  [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)setupUI {
  // Search & Host Filter row (pinned cleanly below unified toolbar)
  self.searchField = [[NSSearchField alloc] init];
  self.searchField.translatesAutoresizingMaskIntoConstraints = NO;
  self.searchField.placeholderString = @"Search filename, URL, or host";
  self.searchField.delegate = self;
  self.searchField.sendsSearchStringImmediately = YES;
  [self.view addSubview:self.searchField];

  self.hostFilterPopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect
                                                    pullsDown:NO];
  self.hostFilterPopup.translatesAutoresizingMaskIntoConstraints = NO;
  self.hostFilterPopup.target = self;
  self.hostFilterPopup.action = @selector(hostFilterChanged:);
  [self.view addSubview:self.hostFilterPopup];

  // Grouped inset list container
  self.listContainer = [[MSTSurfaceView alloc] init];
  self.listContainer.translatesAutoresizingMaskIntoConstraints = NO;
  self.listContainer.fillColor = [NSColor mst_surfaceColor];
  self.listContainer.borderColor = [NSColor mst_hairlineBorderColor];
  self.listContainer.borderWidth = 1.0;
  self.listContainer.cornerRadius = 10.0;
  [self.view addSubview:self.listContainer];

  self.tableView = [[MSTTableView alloc] initWithFrame:NSZeroRect];
  self.tableView.dataSource = self;
  self.tableView.delegate = self;
  self.tableView.headerView = nil;
  self.tableView.rowHeight = 60.0;
  self.tableView.backgroundColor = [NSColor clearColor];
  self.tableView.intercellSpacing = NSMakeSize(0, 0);
  self.tableView.allowsMultipleSelection = NO;
  self.tableView.gridStyleMask = NSTableViewSolidHorizontalGridLineMask;
  self.tableView.gridColor = [NSColor clearColor];
  self.tableView.doubleAction = @selector(tableViewDoubleClicked:);
  self.tableView.target = self;

  NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier:@"item"];
  col.resizingMask = NSTableColumnAutoresizingMask;
  [self.tableView addTableColumn:col];

  __weak typeof(self) weakSelf = self;
  self.tableView.contextMenuProvider = ^NSMenu *(NSInteger row) {
    return [weakSelf contextMenuForHistoryRow:row];
  };

  self.scrollView = [[NSScrollView alloc] init];
  self.scrollView.translatesAutoresizingMaskIntoConstraints = NO;
  self.scrollView.documentView = self.tableView;
  self.scrollView.drawsBackground = NO;
  self.scrollView.borderType = NSNoBorder;
  self.scrollView.hasVerticalScroller = YES;
  self.scrollView.autohidesScrollers = YES;
  [self.listContainer addSubview:self.scrollView];

  // Empty state
  self.emptyStateView = [[NSView alloc] init];
  self.emptyStateView.translatesAutoresizingMaskIntoConstraints = NO;
  self.emptyStateView.hidden = YES;
  [self.view addSubview:self.emptyStateView];

  self.emptyIconView = [[NSImageView alloc] init];
  self.emptyIconView.translatesAutoresizingMaskIntoConstraints = NO;
  self.emptyIconView.image =
      MSTSymbolImage(@"clock", 34, NSFontWeightLight);
  self.emptyIconView.contentTintColor = [NSColor tertiaryLabelColor];
  [self.emptyStateView addSubview:self.emptyIconView];

  self.emptyTitleLabel = MSTMakeLabel(
      @"No uploads yet",
      [NSFont systemFontOfSize:15 weight:NSFontWeightMedium],
      [NSColor labelColor]);
  self.emptyTitleLabel.alignment = NSTextAlignmentCenter;
  [self.emptyStateView addSubview:self.emptyTitleLabel];

  self.emptySubtitleLabel = MSTMakeLabel(
      @"Drop a file on the menu bar icon or right-click in Finder to upload.",
      [NSFont mst_captionFont], [NSColor secondaryLabelColor]);
  self.emptySubtitleLabel.alignment = NSTextAlignmentCenter;
  [self.emptyStateView addSubview:self.emptySubtitleLabel];

  // Floating subtle copied toast
  self.toastView = [[MSTSurfaceView alloc] init];
  self.toastView.translatesAutoresizingMaskIntoConstraints = NO;
  self.toastView.fillColor = [NSColor mst_surfaceColor];
  self.toastView.borderColor = [NSColor mst_hairlineBorderColor];
  self.toastView.borderWidth = 1.0;
  self.toastView.cornerRadius = 15.0;
  self.toastView.alphaValue = 0.0;
  self.toastView.hidden = YES;
  self.toastView.shadow = [[NSShadow alloc] init];
  self.toastView.layer.shadowColor = [NSColor blackColor].CGColor;
  self.toastView.layer.shadowOpacity = 0.16;
  self.toastView.layer.shadowRadius = 10.0;
  self.toastView.layer.shadowOffset = NSMakeSize(0, -3);

  NSImageView *toastCheck = [[NSImageView alloc] init];
  toastCheck.translatesAutoresizingMaskIntoConstraints = NO;
  toastCheck.image = MSTSymbolImage(@"checkmark.circle.fill", 13, NSFontWeightMedium);
  toastCheck.contentTintColor = [NSColor mst_successColor];
  [self.toastView addSubview:toastCheck];

  self.toastLabel = MSTMakeLabel(
      @"Copied to clipboard",
      [NSFont systemFontOfSize:12 weight:NSFontWeightMedium],
      [NSColor labelColor]);
  [self.toastView addSubview:self.toastLabel];
  [self.view addSubview:self.toastView];

  [NSLayoutConstraint activateConstraints:@[
    // Filter bar pinned cleanly beneath unified toolbar
    [self.searchField.topAnchor
        constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor
                       constant:12.0],
    [self.searchField.leadingAnchor
        constraintEqualToAnchor:self.view.leadingAnchor
                       constant:24.0],
    [self.searchField.trailingAnchor
        constraintEqualToAnchor:self.hostFilterPopup.leadingAnchor
                       constant:-10.0],

    [self.hostFilterPopup.centerYAnchor
        constraintEqualToAnchor:self.searchField.centerYAnchor],
    [self.hostFilterPopup.trailingAnchor
        constraintEqualToAnchor:self.view.trailingAnchor
                       constant:-24.0],
    [self.hostFilterPopup.widthAnchor constraintGreaterThanOrEqualToConstant:130.0],

    // List container
    [self.listContainer.topAnchor
        constraintEqualToAnchor:self.searchField.bottomAnchor
                       constant:14.0],
    [self.listContainer.leadingAnchor
        constraintEqualToAnchor:self.view.leadingAnchor
                       constant:24.0],
    [self.listContainer.trailingAnchor
        constraintEqualToAnchor:self.view.trailingAnchor
                       constant:-24.0],
    [self.listContainer.bottomAnchor
        constraintEqualToAnchor:self.view.bottomAnchor
                       constant:-22.0],

    [self.scrollView.topAnchor
        constraintEqualToAnchor:self.listContainer.topAnchor
                       constant:4.0],
    [self.scrollView.bottomAnchor
        constraintEqualToAnchor:self.listContainer.bottomAnchor
                       constant:-4.0],
    [self.scrollView.leadingAnchor
        constraintEqualToAnchor:self.listContainer.leadingAnchor],
    [self.scrollView.trailingAnchor
        constraintEqualToAnchor:self.listContainer.trailingAnchor],

    // Empty state
    [self.emptyStateView.centerXAnchor
        constraintEqualToAnchor:self.listContainer.centerXAnchor],
    [self.emptyStateView.centerYAnchor
        constraintEqualToAnchor:self.listContainer.centerYAnchor],

    [self.emptyIconView.topAnchor
        constraintEqualToAnchor:self.emptyStateView.topAnchor],
    [self.emptyIconView.centerXAnchor
        constraintEqualToAnchor:self.emptyStateView.centerXAnchor],

    [self.emptyTitleLabel.topAnchor
        constraintEqualToAnchor:self.emptyIconView.bottomAnchor
                       constant:10.0],
    [self.emptyTitleLabel.centerXAnchor
        constraintEqualToAnchor:self.emptyStateView.centerXAnchor],

    [self.emptySubtitleLabel.topAnchor
        constraintEqualToAnchor:self.emptyTitleLabel.bottomAnchor
                       constant:4.0],
    [self.emptySubtitleLabel.leadingAnchor
        constraintEqualToAnchor:self.emptyStateView.leadingAnchor],
    [self.emptySubtitleLabel.trailingAnchor
        constraintEqualToAnchor:self.emptyStateView.trailingAnchor],
    [self.emptySubtitleLabel.bottomAnchor
        constraintEqualToAnchor:self.emptyStateView.bottomAnchor],

    // Toast pill
    [self.toastView.centerXAnchor
        constraintEqualToAnchor:self.view.centerXAnchor],
    [self.toastView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor
                                                constant:-36.0],
    [self.toastView.heightAnchor constraintEqualToConstant:30.0],

    [toastCheck.leadingAnchor constraintEqualToAnchor:self.toastView.leadingAnchor
                                             constant:10.0],
    [toastCheck.centerYAnchor constraintEqualToAnchor:self.toastView.centerYAnchor],

    [self.toastLabel.leadingAnchor
        constraintEqualToAnchor:toastCheck.trailingAnchor
                       constant:6.0],
    [self.toastLabel.trailingAnchor
        constraintEqualToAnchor:self.toastView.trailingAnchor
                       constant:-12.0],
    [self.toastLabel.centerYAnchor
        constraintEqualToAnchor:self.toastView.centerYAnchor],
  ]];
}

#pragma mark - Data & Filtering

- (void)registerNotifications {
  [[NSNotificationCenter defaultCenter]
      addObserver:self
         selector:@selector(historyDidChange:)
             name:MSTUploadHistoryDidChangeNotification
           object:nil];
}

- (void)historyDidChange:(NSNotification *)notification {
  dispatch_async(dispatch_get_main_queue(), ^{
    [self loadHistory];
  });
}

- (void)loadHistory {
  self.allItems = [MSTUploadHistoryManager sharedManager].historyItems ?: @[];
  [self rebuildHostFilterMenu];
  [self applyFilters];
}

- (void)rebuildHostFilterMenu {
  NSMutableOrderedSet<NSString *> *hostNames = [NSMutableOrderedSet orderedSet];
  for (MSTUploadHistoryItem *item in self.allItems) {
    if (item.hostName.length > 0) {
      [hostNames addObject:item.hostName];
    }
  }

  [self.hostFilterPopup removeAllItems];
  [self.hostFilterPopup addItemWithTitle:@"All Hosts"];
  self.hostFilterPopup.lastItem.representedObject = @"__ALL__";

  for (NSString *host in hostNames) {
    [self.hostFilterPopup addItemWithTitle:host];
    self.hostFilterPopup.lastItem.representedObject = host;
  }

  BOOL found = NO;
  for (NSMenuItem *item in self.hostFilterPopup.itemArray) {
    if ([item.representedObject isEqualToString:self.selectedHostFilter]) {
      [self.hostFilterPopup selectItem:item];
      found = YES;
      break;
    }
  }
  if (!found) {
    self.selectedHostFilter = @"__ALL__";
    [self.hostFilterPopup selectItemAtIndex:0];
  }
}

- (void)applyFilters {
  NSString *query = [[self.searchField.stringValue ?: @""
      stringByTrimmingCharactersInSet:[NSCharacterSet
                                          whitespaceAndNewlineCharacterSet]]
      lowercaseString];
  BOOL filterByHost = ![self.selectedHostFilter isEqualToString:@"__ALL__"];

  NSMutableArray<MSTUploadHistoryItem *> *result = [NSMutableArray array];
  for (MSTUploadHistoryItem *item in self.allItems) {
    if (filterByHost && ![item.hostName isEqualToString:self.selectedHostFilter]) {
      continue;
    }
    if (query.length > 0) {
      BOOL matchesName =
          item.filename &&
          [[item.filename lowercaseString] containsString:query];
      BOOL matchesURL =
          item.url && [[item.url lowercaseString] containsString:query];
      BOOL matchesHost =
          item.hostName &&
          [[item.hostName lowercaseString] containsString:query];
      if (!matchesName && !matchesURL && !matchesHost) {
        continue;
      }
    }
    [result addObject:item];
  }

  self.filteredItems = result;
  [self.tableView reloadData];
  [self updateEmptyAndCounts];
}

- (void)updateEmptyAndCounts {
  NSUInteger total = self.allItems.count;
  NSUInteger shown = self.filteredItems.count;
  self.canClearHistory = (total > 0);

  if (total == 0) {
    self.summarySubtitle = @"No uploads recorded yet";
  } else if (shown == total) {
    self.summarySubtitle =
        [NSString stringWithFormat:@"%lu %@", (unsigned long)total,
                                   total == 1 ? @"upload" : @"uploads"];
  } else {
    self.summarySubtitle = [NSString
        stringWithFormat:@"Showing %lu of %lu uploads", (unsigned long)shown,
                         (unsigned long)total];
  }

  if ([self.delegate respondsToSelector:@selector
                     (historyViewControllerDidUpdateSummary:)]) {
    [self.delegate historyViewControllerDidUpdateSummary:self];
  }

  BOOL isEmpty = (shown == 0);
  self.emptyStateView.hidden = !isEmpty;
  self.scrollView.hidden = isEmpty;

  if (total == 0) {
    self.emptyIconView.image =
        MSTSymbolImage(@"clock", 34, NSFontWeightLight);
    self.emptyTitleLabel.stringValue = @"No uploads yet";
    self.emptySubtitleLabel.stringValue =
        @"Drop a file on the menu bar icon or right-click in Finder to upload.";
  } else if (isEmpty) {
    self.emptyIconView.image =
        MSTSymbolImage(@"magnifyingglass", 32, NSFontWeightLight);
    self.emptyTitleLabel.stringValue = @"No matching uploads";
    self.emptySubtitleLabel.stringValue =
        @"Try a different filename, URL, or host filter.";
  }
}

#pragma mark - Search & Filter Actions

- (void)controlTextDidChange:(NSNotification *)obj {
  if (obj.object == self.searchField) {
    [self applyFilters];
  }
}

- (void)hostFilterChanged:(NSPopUpButton *)sender {
  self.selectedHostFilter = sender.selectedItem.representedObject ?: @"__ALL__";
  [self applyFilters];
}

#pragma mark - Item Actions

- (nullable NSMenu *)contextMenuForHistoryRow:(NSInteger)row {
  if (row < 0 || row >= (NSInteger)self.filteredItems.count) {
    return nil;
  }
  MSTUploadHistoryItem *item = self.filteredItems[(NSUInteger)row];
  NSMenu *ctx = [[NSMenu alloc] init];

  NSMenuItem *copyFmt =
      [[NSMenuItem alloc] initWithTitle:@"Copy Formatted Link"
                                 action:@selector(copyFormattedFromMenu:)
                          keyEquivalent:@""];
  copyFmt.target = self;
  copyFmt.representedObject = item;
  [ctx addItem:copyFmt];

  NSMenuItem *copyRaw =
      [[NSMenuItem alloc] initWithTitle:@"Copy Raw URL"
                                 action:@selector(copyRawFromMenu:)
                          keyEquivalent:@""];
  copyRaw.target = self;
  copyRaw.representedObject = item;
  [ctx addItem:copyRaw];

  NSMenuItem *openItem =
      [[NSMenuItem alloc] initWithTitle:@"Open in Browser"
                                 action:@selector(openInBrowserFromMenu:)
                          keyEquivalent:@""];
  openItem.target = self;
  openItem.representedObject = item;
  [ctx addItem:openItem];

  [ctx addItem:[NSMenuItem separatorItem]];

  NSMenuItem *delItem =
      [[NSMenuItem alloc] initWithTitle:@"Delete"
                                 action:@selector(deleteFromMenu:)
                          keyEquivalent:@""];
  delItem.target = self;
  delItem.representedObject = item;
  [ctx addItem:delItem];

  return ctx;
}

- (nullable MSTUploadHistoryItem *)itemForSender:(id)sender {
  if ([sender isKindOfClass:[NSMenuItem class]]) {
    id obj = ((NSMenuItem *)sender).representedObject;
    if ([obj isKindOfClass:[MSTUploadHistoryItem class]]) {
      return obj;
    }
  }
  if ([sender isKindOfClass:[NSView class]]) {
    NSInteger row = [self.tableView rowForView:sender];
    if (row >= 0 && row < (NSInteger)self.filteredItems.count) {
      return self.filteredItems[(NSUInteger)row];
    }
  }
  NSInteger row = self.tableView.contextMenuRow;
  if (row < 0) {
    row = self.tableView.clickedRow;
  }
  if (row < 0) {
    row = self.tableView.selectedRow;
  }
  if (row >= 0 && row < (NSInteger)self.filteredItems.count) {
    return self.filteredItems[(NSUInteger)row];
  }
  return nil;
}

- (void)copyButtonClicked:(MSTIconButton *)sender {
  MSTUploadHistoryItem *item = [self itemForSender:sender];
  if (!item || item.url.length == 0) {
    return;
  }
  NSString *formatted = [[MSTConfigManager sharedManager] formatURL:item.url];
  [self copyStringToPasteboard:formatted];
  [self showToast:@"Copied formatted link"];

  sender.image = MSTSymbolImage(@"checkmark", 12.5, NSFontWeightSemibold);
  sender.symbolTintColor = [NSColor mst_successColor];
  sender.contentTintColor = [NSColor mst_successColor];
  dispatch_after(
      dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.4 * NSEC_PER_SEC)),
      dispatch_get_main_queue(), ^{
        sender.image = MSTSymbolImage(@"doc.on.doc", 12.5, NSFontWeightMedium);
        sender.symbolTintColor = [NSColor secondaryLabelColor];
        sender.contentTintColor = [NSColor secondaryLabelColor];
      });
}

- (void)openButtonClicked:(id)sender {
  MSTUploadHistoryItem *item = [self itemForSender:sender];
  if (item.url.length > 0) {
    NSURL *url = [NSURL URLWithString:item.url];
    if (url) {
      [[NSWorkspace sharedWorkspace] openURL:url];
    }
  }
}

- (void)deleteButtonClicked:(id)sender {
  MSTUploadHistoryItem *item = [self itemForSender:sender];
  if (item) {
    [self hidePreview];
    [[MSTUploadHistoryManager sharedManager] removeHistoryItem:item];
  }
}

- (void)tableViewDoubleClicked:(id)sender {
  MSTUploadHistoryItem *item = [self itemForSender:nil];
  if (item.url.length > 0) {
    NSString *formatted = [[MSTConfigManager sharedManager] formatURL:item.url];
    [self copyStringToPasteboard:formatted];
    [self showToast:@"Copied formatted link"];
  }
}

- (void)copyFormattedFromMenu:(id)sender {
  MSTUploadHistoryItem *item = [self itemForSender:sender];
  if (item.url.length > 0) {
    NSString *formatted = [[MSTConfigManager sharedManager] formatURL:item.url];
    [self copyStringToPasteboard:formatted];
    [self showToast:@"Copied formatted link"];
  }
}

- (void)copyRawFromMenu:(id)sender {
  MSTUploadHistoryItem *item = [self itemForSender:sender];
  if (item.url.length > 0) {
    [self copyStringToPasteboard:item.url];
    [self showToast:@"Copied raw URL"];
  }
}

- (void)openInBrowserFromMenu:(id)sender {
  [self openButtonClicked:sender];
}

- (void)deleteFromMenu:(id)sender {
  [self deleteButtonClicked:sender];
}

- (void)copy:(id)sender {
  [self copyFormattedFromMenu:sender];
}

- (void)clearAllHistory:(id)sender {
  NSAlert *alert = [[NSAlert alloc] init];
  alert.messageText = @"Clear Upload History?";
  alert.informativeText =
      @"All recorded upload entries will be removed. Uploaded files on your "
      @"storage hosts are not affected.";
  NSButton *clearBtn = [alert addButtonWithTitle:@"Clear All"];
  clearBtn.hasDestructiveAction = YES;
  [alert addButtonWithTitle:@"Cancel"];
  alert.alertStyle = NSAlertStyleWarning;

  [alert beginSheetModalForWindow:self.view.window
                completionHandler:^(NSModalResponse returnCode) {
                  if (returnCode == NSAlertFirstButtonReturn) {
                    [[MSTUploadHistoryManager sharedManager] clearAllHistory];
                  }
                }];
}

- (void)copyStringToPasteboard:(NSString *)string {
  NSPasteboard *pasteboard = [NSPasteboard generalPasteboard];
  [pasteboard clearContents];
  [pasteboard setString:string forType:NSPasteboardTypeString];
}

- (void)showToast:(NSString *)message {
  self.toastLabel.stringValue = message;
  self.toastView.hidden = NO;
  [NSAnimationContext
      runAnimationGroup:^(NSAnimationContext *ctx) {
        ctx.duration = 0.16;
        self.toastView.animator.alphaValue = 1.0;
      }
      completionHandler:nil];

  NSString *captured = [message copy];
  __weak typeof(self) weakSelf = self;
  dispatch_after(
      dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.8 * NSEC_PER_SEC)),
      dispatch_get_main_queue(), ^{
        if (![weakSelf.toastLabel.stringValue isEqualToString:captured]) {
          return;
        }
        [NSAnimationContext
            runAnimationGroup:^(NSAnimationContext *ctx) {
              ctx.duration = 0.22;
              weakSelf.toastView.animator.alphaValue = 0.0;
            }
            completionHandler:^{
              if (weakSelf.toastView.alphaValue <= 0.01) {
                weakSelf.toastView.hidden = YES;
              }
            }];
      });
}

- (BOOL)validateMenuItem:(NSMenuItem *)menuItem {
  if ([menuItem.representedObject isKindOfClass:[MSTUploadHistoryItem class]]) {
    return YES;
  }
  NSInteger row = self.tableView.contextMenuRow;
  if (row < 0) {
    row = self.tableView.clickedRow;
  }
  if (row < 0) {
    row = self.tableView.selectedRow;
  }
  return (row >= 0 && row < (NSInteger)self.filteredItems.count);
}

#pragma mark - Hover Image Preview

- (void)mouseEntered:(NSEvent *)event {
  NSPoint point = [self.tableView convertPoint:event.locationInWindow
                                      fromView:nil];
  NSInteger row = [self.tableView rowAtPoint:point];
  if (row < 0 || row >= (NSInteger)self.filteredItems.count) {
    return;
  }
  MSTUploadHistoryItem *item = self.filteredItems[(NSUInteger)row];
  if (!item.thumbnailData) {
    return;
  }
  [self showPreviewForItem:item row:row];
}

- (void)mouseExited:(NSEvent *)event {
  [self hidePreview];
}

- (void)showPreviewForItem:(MSTUploadHistoryItem *)item row:(NSInteger)row {
  [self.previewTask cancel];

  if (!self.previewPopover) {
    NSView *container = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 300, 326)];

    self.previewImageView = [[NSImageView alloc] init];
    self.previewImageView.translatesAutoresizingMaskIntoConstraints = NO;
    self.previewImageView.imageScaling = NSImageScaleProportionallyDown;
    self.previewImageView.wantsLayer = YES;
    self.previewImageView.layer.cornerRadius = 6.0;
    self.previewImageView.layer.cornerCurve = kCACornerCurveContinuous;
    self.previewImageView.layer.masksToBounds = YES;
    [container addSubview:self.previewImageView];

    self.previewCaptionLabel =
        MSTMakeLabel(@"", [NSFont mst_smallCaptionFont],
                     [NSColor secondaryLabelColor]);
    self.previewCaptionLabel.alignment = NSTextAlignmentCenter;
    [container addSubview:self.previewCaptionLabel];

    [NSLayoutConstraint activateConstraints:@[
      [self.previewImageView.topAnchor constraintEqualToAnchor:container.topAnchor
                                                      constant:10.0],
      [self.previewImageView.leadingAnchor
          constraintEqualToAnchor:container.leadingAnchor
                         constant:10.0],
      [self.previewImageView.trailingAnchor
          constraintEqualToAnchor:container.trailingAnchor
                         constant:-10.0],
      [self.previewImageView.bottomAnchor
          constraintEqualToAnchor:self.previewCaptionLabel.topAnchor
                         constant:-8.0],

      [self.previewCaptionLabel.leadingAnchor
          constraintEqualToAnchor:container.leadingAnchor
                         constant:10.0],
      [self.previewCaptionLabel.trailingAnchor
          constraintEqualToAnchor:container.trailingAnchor
                         constant:-10.0],
      [self.previewCaptionLabel.bottomAnchor
          constraintEqualToAnchor:container.bottomAnchor
                         constant:-8.0],
    ]];

    NSViewController *contentVC = [[NSViewController alloc] init];
    contentVC.view = container;

    self.previewPopover = [[NSPopover alloc] init];
    self.previewPopover.behavior = NSPopoverBehaviorApplicationDefined;
    self.previewPopover.contentViewController = contentVC;
    self.previewPopover.contentSize = NSMakeSize(300, 326);

    self.previewCache = [[NSCache alloc] init];
    self.previewCache.countLimit = 20;
  }

  self.previewRow = row;
  NSImage *cached = item.url ? [self.previewCache objectForKey:item.url] : nil;
  self.previewImageView.image =
      cached ?: [[NSImage alloc] initWithData:item.thumbnailData];
  self.previewCaptionLabel.stringValue = item.filename ?: @"";

  NSRect rowRect = [self.tableView rectOfRow:row];
  NSRect thumbAnchor = NSMakeRect(14.0, rowRect.origin.y + 10.0, 40.0, 40.0);
  [self.previewPopover showRelativeToRect:thumbAnchor
                                   ofView:self.tableView
                            preferredEdge:NSRectEdgeMaxX];

  NSURL *url = item.url.length ? [NSURL URLWithString:item.url] : nil;
  if (cached || !url) {
    return;
  }
  __weak typeof(self) weakSelf = self;
  self.previewTask = [[NSURLSession sharedSession]
        dataTaskWithURL:url
      completionHandler:^(NSData *data, NSURLResponse *response,
                          NSError *error) {
        if (!data || error) {
          return;
        }
        NSImage *fullImage = [[NSImage alloc] initWithData:data];
        if (!fullImage) {
          return;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
          typeof(self) strongSelf = weakSelf;
          if (!strongSelf) {
            return;
          }
          [strongSelf.previewCache setObject:fullImage forKey:item.url];
          if (strongSelf.previewRow == row &&
              strongSelf.previewPopover.isShown) {
            strongSelf.previewImageView.image = fullImage;
          }
        });
      }];
  [self.previewTask resume];
}

- (void)hidePreview {
  [self.previewTask cancel];
  self.previewTask = nil;
  [self.previewPopover close];
}

#pragma mark - NSTableViewDataSource & Delegate

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView {
  return (NSInteger)self.filteredItems.count;
}

- (NSTableRowView *)tableView:(NSTableView *)tableView
                rowViewForRow:(NSInteger)row {
  MSTHistoryTableRowView *rowView =
      [tableView makeViewWithIdentifier:@"HistoryRowView" owner:self];
  if (!rowView) {
    rowView = [[MSTHistoryTableRowView alloc] initWithFrame:NSZeroRect];
    rowView.identifier = @"HistoryRowView";
  }
  return rowView;
}

- (NSView *)tableView:(NSTableView *)tableView
    viewForTableColumn:(NSTableColumn *)tableColumn
                   row:(NSInteger)row {
  if (row < 0 || row >= (NSInteger)self.filteredItems.count) {
    return nil;
  }
  MSTUploadHistoryItem *item = self.filteredItems[(NSUInteger)row];

  MSTHistoryCellView *cell = [tableView makeViewWithIdentifier:@"HistoryCell"
                                                         owner:self];
  if (!cell) {
    cell = [[MSTHistoryCellView alloc] initWithFrame:NSZeroRect];
    cell.identifier = @"HistoryCell";
    cell.linkCopyButton.target = self;
    cell.linkCopyButton.action = @selector(copyButtonClicked:);
    cell.linkOpenButton.target = self;
    cell.linkOpenButton.action = @selector(openButtonClicked:);
    cell.rowDeleteButton.target = self;
    cell.rowDeleteButton.action = @selector(deleteButtonClicked:);

    NSTrackingArea *tracking = [[NSTrackingArea alloc]
        initWithRect:NSZeroRect
             options:(NSTrackingMouseEnteredAndExited |
                      NSTrackingActiveInKeyWindow | NSTrackingInVisibleRect)
               owner:self
            userInfo:nil];
    [cell.thumbFrame addTrackingArea:tracking];
  }

  cell.itemIdentifier = item.identifier;
  cell.linkCopyButton.image =
      MSTSymbolImage(@"doc.on.doc", 12.5, NSFontWeightMedium);
  cell.linkCopyButton.symbolTintColor = [NSColor secondaryLabelColor];
  cell.linkCopyButton.contentTintColor = [NSColor secondaryLabelColor];
  cell.filenameLabel.stringValue = item.filename ?: @"Untitled";
  cell.urlLabel.stringValue = item.url ?: @"";

  if (item.hostName.length > 0) {
    cell.hostPill.hidden = NO;
    cell.hostPillLabel.stringValue = item.hostName;
  } else {
    cell.hostPill.hidden = YES;
  }

  cell.metaDateLabel.stringValue = MSTFormatRelativeDate(item.uploadDate);
  cell.metaSizeLabel.stringValue = MSTFormatFileSize(item.fileSize);

  if (item.thumbnailData) {
    cell.thumbImageView.image =
        [[NSImage alloc] initWithData:item.thumbnailData];
    cell.thumbImageView.imageScaling = NSImageScaleProportionallyUpOrDown;
    cell.thumbImageView.contentTintColor = nil;
  } else {
    cell.thumbImageView.image = MSTSymbolImage(@"doc", 17, NSFontWeightRegular);
    cell.thumbImageView.imageScaling = NSImageScaleNone;
    cell.thumbImageView.contentTintColor = [NSColor secondaryLabelColor];
  }

  return cell;
}

@end
