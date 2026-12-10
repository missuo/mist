//
//  MSTPopoverViewController.m
//  Mist
//

#import "MSTPopoverViewController.h"
#import "MSTAppDelegate.h"
#import "MSTConfigManager.h"
#import "MSTConstants.h"
#import "MSTDesignSystem.h"
#import "MSTPreferencesWindowController.h"
#import "MSTS3HostConfig.h"
#import "MSTS3Region.h"
#import "MSTUploadHistoryItem.h"
#import "MSTUploadHistoryManager.h"
#import <QuartzCore/QuartzCore.h>

#pragma mark - Hoverable Host Switcher Button

@interface MSTPopoverHostButton : NSButton
@property(nonatomic, assign) BOOL hovered;
@end

@implementation MSTPopoverHostButton

- (instancetype)initWithFrame:(NSRect)frameRect {
  self = [super initWithFrame:frameRect];
  if (self) {
    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.bordered = NO;
    self.imagePosition = NSImageLeading;
    self.imageHugsTitle = YES;
    self.wantsLayer = YES;
    self.layer.cornerRadius = 6.0;
    self.layer.cornerCurve = kCACornerCurveContinuous;
  }
  return self;
}

- (NSSize)intrinsicContentSize {
  NSSize s = [super intrinsicContentSize];
  return NSMakeSize(s.width + 12.0, MAX(s.height + 6.0, 26.0));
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
  [super mouseEntered:event];
  self.hovered = YES;
  [self refreshHover];
}

- (void)mouseExited:(NSEvent *)event {
  [super mouseExited:event];
  self.hovered = NO;
  [self refreshHover];
}

- (void)refreshHover {
  [self.effectiveAppearance performAsCurrentDrawingAppearance:^{
    self.layer.backgroundColor =
        self.hovered ? [NSColor mst_surfaceHoverColor].CGColor : nil;
  }];
}

- (void)viewDidChangeEffectiveAppearance {
  [super viewDidChangeEffectiveAppearance];
  [self refreshHover];
}

@end

#pragma mark - Tactile Drop Zone View

@interface MSTPopoverDropZoneView : NSView

@property(nonatomic, assign) BOOL draggingOver;
@property(nonatomic, copy, nullable) void (^onDropFileURLs)(NSArray<NSURL *> *urls);
@property(nonatomic, copy, nullable) void (^onDropImageData)(NSData *data, NSString *filename);
@property(nonatomic, copy, nullable) void (^onDraggingStateChanged)(BOOL dragging);

@end

@implementation MSTPopoverDropZoneView

- (instancetype)initWithFrame:(NSRect)frameRect {
  self = [super initWithFrame:frameRect];
  if (self) {
    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.wantsLayer = YES;
    [self registerForDraggedTypes:@[
      NSPasteboardTypeFileURL, NSPasteboardTypePNG, NSPasteboardTypeTIFF
    ]];
  }
  return self;
}

- (void)drawRect:(NSRect)dirtyRect {
  NSRect inset = NSInsetRect(self.bounds, 1.0, 1.0);
  NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:inset
                                                       xRadius:10.0
                                                       yRadius:10.0];

  if (self.draggingOver) {
    [[NSColor mst_accentSubtleFillColor] setFill];
  } else {
    [[NSColor mst_pillBackgroundColor] setFill];
  }
  [path fill];

  path.lineWidth = self.draggingOver ? 1.5 : 1.0;
  if (self.draggingOver) {
    [[NSColor mst_accentColor] setStroke];
  } else {
    CGFloat pattern[2] = {4.0, 3.0};
    [path setLineDash:pattern count:2 phase:0.0];
    [[NSColor mst_hairlineBorderColor] setStroke];
  }
  [path stroke];
}

- (void)setDraggingOver:(BOOL)draggingOver {
  if (_draggingOver == draggingOver) {
    return;
  }
  _draggingOver = draggingOver;
  self.needsDisplay = YES;
  if (self.onDraggingStateChanged) {
    self.onDraggingStateChanged(draggingOver);
  }
}

- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)sender {
  self.draggingOver = YES;
  return NSDragOperationCopy;
}

- (void)draggingExited:(id<NSDraggingInfo>)sender {
  self.draggingOver = NO;
}

- (void)draggingEnded:(id<NSDraggingInfo>)sender {
  self.draggingOver = NO;
}

- (BOOL)performDragOperation:(id<NSDraggingInfo>)sender {
  self.draggingOver = NO;
  NSPasteboard *pb = sender.draggingPasteboard;

  NSArray<NSURL *> *urls = [pb
      readObjectsForClasses:@[ [NSURL class] ]
                    options:@{NSPasteboardURLReadingFileURLsOnlyKey : @YES}];
  if (urls.count > 0) {
    if (self.onDropFileURLs) {
      self.onDropFileURLs(urls);
    }
    return YES;
  }

  if ([pb canReadItemWithDataConformingToTypes:@[ NSPasteboardTypePNG ]]) {
    NSData *data = [pb dataForType:NSPasteboardTypePNG];
    if (data && self.onDropImageData) {
      NSString *name = [NSString
          stringWithFormat:@"drop_%ld.png",
                           (long)[[NSDate date] timeIntervalSince1970]];
      self.onDropImageData(data, name);
      return YES;
    }
  } else if ([pb canReadItemWithDataConformingToTypes:@[ NSPasteboardTypeTIFF ]]) {
    NSData *tiff = [pb dataForType:NSPasteboardTypeTIFF];
    NSBitmapImageRep *rep = [NSBitmapImageRep imageRepWithData:tiff];
    NSData *png = [rep representationUsingType:NSBitmapImageFileTypePNG
                                    properties:@{}];
    if (png && self.onDropImageData) {
      NSString *name = [NSString
          stringWithFormat:@"drop_%ld.png",
                           (long)[[NSDate date] timeIntervalSince1970]];
      self.onDropImageData(png, name);
      return YES;
    }
  }
  return NO;
}

- (void)viewDidChangeEffectiveAppearance {
  [super viewDidChangeEffectiveAppearance];
  self.needsDisplay = YES;
}

@end

#pragma mark - Recent Item Row

@interface MSTPopoverRecentRow : MSTHoverRowView

@property(nonatomic, strong) MSTUploadHistoryItem *historyItem;
@property(nonatomic, strong) NSTextField *sizeLabel;
@property(nonatomic, strong) NSImageView *trailingIcon;
@property(nonatomic, copy, nullable) void (^onSelect)(MSTPopoverRecentRow *row);

@end

@implementation MSTPopoverRecentRow

- (instancetype)initWithItem:(MSTUploadHistoryItem *)item {
  self = [super initWithFrame:NSZeroRect];
  if (self) {
    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.cornerRadius = 7.0;
    _historyItem = item;

    MSTSurfaceView *thumbBox = [[MSTSurfaceView alloc] init];
    thumbBox.translatesAutoresizingMaskIntoConstraints = NO;
    thumbBox.fillColor = [NSColor mst_pillBackgroundColor];
    thumbBox.borderColor = [NSColor mst_hairlineBorderColor];
    thumbBox.borderWidth = 1.0;
    thumbBox.cornerRadius = 6.0;
    [self addSubview:thumbBox];

    NSImageView *thumb = [[NSImageView alloc] init];
    thumb.translatesAutoresizingMaskIntoConstraints = NO;
    thumb.wantsLayer = YES;
    thumb.layer.cornerRadius = 5.0;
    thumb.layer.cornerCurve = kCACornerCurveContinuous;
    thumb.layer.masksToBounds = YES;
    if (item.thumbnailData) {
      thumb.image = [[NSImage alloc] initWithData:item.thumbnailData];
      thumb.imageScaling = NSImageScaleProportionallyUpOrDown;
    } else {
      thumb.image = MSTSymbolImage(@"doc", 14, NSFontWeightRegular);
      thumb.imageScaling = NSImageScaleNone;
      thumb.contentTintColor = [NSColor secondaryLabelColor];
    }
    [thumbBox addSubview:thumb];

    NSTextField *nameLabel =
        MSTMakeLabel(item.filename ?: @"Untitled",
                     [NSFont systemFontOfSize:12.5 weight:NSFontWeightMedium],
                     [NSColor labelColor]);
    [nameLabel
        setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                 forOrientation:NSLayoutConstraintOrientationHorizontal];
    [self addSubview:nameLabel];

    NSString *dateStr = MSTFormatRelativeDate(item.uploadDate);
    NSString *sizeStr = MSTFormatFileSize(item.fileSize);
    NSString *subText = dateStr;
    if (item.hostName.length > 0 && dateStr.length > 0) {
      subText = [NSString stringWithFormat:@"%@ · %@", item.hostName, dateStr];
    } else if (item.hostName.length > 0) {
      subText = item.hostName;
    }
    NSTextField *metaLabel =
        MSTMakeLabel(subText, [NSFont mst_smallCaptionFont],
                     [NSColor secondaryLabelColor]);
    [metaLabel
        setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                 forOrientation:NSLayoutConstraintOrientationHorizontal];
    [self addSubview:metaLabel];

    _sizeLabel =
        MSTMakeLabel(sizeStr,
                     [NSFont mst_tabularFontOfSize:10.5
                                            weight:NSFontWeightRegular],
                     [NSColor tertiaryLabelColor]);
    [self addSubview:_sizeLabel];

    _trailingIcon = [[NSImageView alloc] init];
    _trailingIcon.translatesAutoresizingMaskIntoConstraints = NO;
    _trailingIcon.image = MSTSymbolImage(@"doc.on.doc", 12, NSFontWeightMedium);
    _trailingIcon.contentTintColor = [NSColor secondaryLabelColor];
    _trailingIcon.alphaValue = 0.0;
    [self addSubview:_trailingIcon];

    __weak typeof(self) weakSelf = self;
    self.onHoverChanged = ^(BOOL hovered) {
      if (weakSelf.trailingIcon.tag == 0) {
        weakSelf.trailingIcon.alphaValue = hovered ? 1.0 : 0.0;
        weakSelf.sizeLabel.alphaValue = hovered ? 0.0 : 1.0;
      }
    };

    [NSLayoutConstraint activateConstraints:@[
      [self.heightAnchor constraintEqualToConstant:44.0],

      [thumbBox.leadingAnchor constraintEqualToAnchor:self.leadingAnchor
                                             constant:8.0],
      [thumbBox.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
      [thumbBox.widthAnchor constraintEqualToConstant:32.0],
      [thumbBox.heightAnchor constraintEqualToConstant:32.0],

      [thumb.topAnchor constraintEqualToAnchor:thumbBox.topAnchor constant:1.0],
      [thumb.bottomAnchor constraintEqualToAnchor:thumbBox.bottomAnchor
                                         constant:-1.0],
      [thumb.leadingAnchor constraintEqualToAnchor:thumbBox.leadingAnchor
                                          constant:1.0],
      [thumb.trailingAnchor constraintEqualToAnchor:thumbBox.trailingAnchor
                                           constant:-1.0],

      [nameLabel.leadingAnchor constraintEqualToAnchor:thumbBox.trailingAnchor
                                              constant:9.0],
      [nameLabel.topAnchor constraintEqualToAnchor:self.topAnchor constant:6.0],
      [nameLabel.trailingAnchor
          constraintLessThanOrEqualToAnchor:_sizeLabel.leadingAnchor
                                   constant:-8.0],

      [metaLabel.leadingAnchor constraintEqualToAnchor:nameLabel.leadingAnchor],
      [metaLabel.topAnchor constraintEqualToAnchor:nameLabel.bottomAnchor
                                          constant:2.0],
      [metaLabel.trailingAnchor
          constraintLessThanOrEqualToAnchor:_sizeLabel.leadingAnchor
                                   constant:-8.0],
      [metaLabel.trailingAnchor
          constraintLessThanOrEqualToAnchor:_trailingIcon.leadingAnchor
                                   constant:-8.0],

      [_trailingIcon.trailingAnchor constraintEqualToAnchor:self.trailingAnchor
                                                   constant:-10.0],
      [_trailingIcon.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
      [_trailingIcon.widthAnchor constraintEqualToConstant:15.0],
      [_trailingIcon.heightAnchor constraintEqualToConstant:15.0],

      [_sizeLabel.trailingAnchor constraintEqualToAnchor:self.trailingAnchor
                                                constant:-10.0],
      [_sizeLabel.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
    ]];

    // Context menu for raw URL / open in browser
    NSMenu *menu = [[NSMenu alloc] init];
    NSMenuItem *copyFmt =
        [[NSMenuItem alloc] initWithTitle:@"Copy Formatted Link"
                                   action:@selector(menuCopyFormatted:)
                            keyEquivalent:@""];
    copyFmt.target = self;
    [menu addItem:copyFmt];

    NSMenuItem *copyRaw =
        [[NSMenuItem alloc] initWithTitle:@"Copy Raw URL"
                                   action:@selector(menuCopyRaw:)
                            keyEquivalent:@""];
    copyRaw.target = self;
    [menu addItem:copyRaw];

    NSMenuItem *openItem =
        [[NSMenuItem alloc] initWithTitle:@"Open in Browser"
                                   action:@selector(menuOpenInBrowser:)
                            keyEquivalent:@""];
    openItem.target = self;
    [menu addItem:openItem];
    self.menu = menu;
  }
  return self;
}

- (void)mouseUp:(NSEvent *)event {
  NSPoint pt = [self convertPoint:event.locationInWindow fromView:nil];
  if (NSPointInRect(pt, self.bounds) && self.onSelect) {
    self.onSelect(self);
  }
}

- (void)flashCopiedCheckmark {
  self.trailingIcon.tag = 1;
  self.trailingIcon.image =
      MSTSymbolImage(@"checkmark", 12, NSFontWeightSemibold);
  self.trailingIcon.contentTintColor = [NSColor mst_successColor];
  self.trailingIcon.alphaValue = 1.0;
  self.sizeLabel.alphaValue = 0.0;

  __weak typeof(self) weakSelf = self;
  dispatch_after(
      dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.4 * NSEC_PER_SEC)),
      dispatch_get_main_queue(), ^{
        weakSelf.trailingIcon.tag = 0;
        weakSelf.trailingIcon.image =
            MSTSymbolImage(@"doc.on.doc", 12, NSFontWeightMedium);
        weakSelf.trailingIcon.contentTintColor = [NSColor secondaryLabelColor];
        weakSelf.trailingIcon.alphaValue = weakSelf.hovered ? 1.0 : 0.0;
        weakSelf.sizeLabel.alphaValue = weakSelf.hovered ? 0.0 : 1.0;
      });
}

- (void)menuCopyFormatted:(id)sender {
  if (self.onSelect) {
    self.onSelect(self);
  }
}

- (void)menuCopyRaw:(id)sender {
  if (self.historyItem.url.length > 0) {
    NSPasteboard *pb = [NSPasteboard generalPasteboard];
    [pb clearContents];
    [pb setString:self.historyItem.url forType:NSPasteboardTypeString];
    [self flashCopiedCheckmark];
  }
}

- (void)menuOpenInBrowser:(id)sender {
  NSURL *url = self.historyItem.url.length
                   ? [NSURL URLWithString:self.historyItem.url]
                   : nil;
  if (url) {
    [[NSWorkspace sharedWorkspace] openURL:url];
  }
}

@end

#pragma mark - Popover View Controller

@interface MSTPopoverViewController ()

@property(nonatomic, strong) NSStackView *rootStack;

// Header
@property(nonatomic, strong) MSTPopoverHostButton *hostPickerButton;
@property(nonatomic, strong) MSTIconButton *prefsButton;
@property(nonatomic, strong) MSTIconButton *quitButton;

// Drop & Upload Zone
@property(nonatomic, strong) MSTPopoverDropZoneView *dropZone;
@property(nonatomic, strong) NSImageView *dropIconView;
@property(nonatomic, strong) NSProgressIndicator *uploadSpinner;
@property(nonatomic, strong) NSTextField *dropPromptLabel;
@property(nonatomic, strong) NSStackView *uploadButtonsRow;
@property(nonatomic, strong) NSButton *clipboardButton;
@property(nonatomic, strong) NSButton *chooseFileButton;

// Transient status strip
@property(nonatomic, strong) MSTSurfaceView *statusStrip;
@property(nonatomic, strong) NSImageView *statusStripIcon;
@property(nonatomic, strong) NSTextField *statusStripLabel;

// Output format
@property(nonatomic, strong) NSSegmentedControl *formatSegmented;

// Recent uploads
@property(nonatomic, strong) NSStackView *recentListStack;
@property(nonatomic, strong) NSTextField *recentEmptyLabel;

@end

@implementation MSTPopoverViewController

- (void)loadView {
  self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 328, 380)];
}

- (void)viewDidLoad {
  [super viewDidLoad];
  [self setupUI];
  [self registerNotifications];
  [self reloadAll];
}

- (void)viewWillAppear {
  [super viewWillAppear];
  [self reloadAll];
}

- (void)dealloc {
  [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)registerNotifications {
  [[NSNotificationCenter defaultCenter]
      addObserver:self
         selector:@selector(handleDataChange:)
             name:MSTConfigDidChangeNotification
           object:nil];
  [[NSNotificationCenter defaultCenter]
      addObserver:self
         selector:@selector(handleDataChange:)
             name:MSTUploadHistoryDidChangeNotification
           object:nil];
}

- (void)handleDataChange:(NSNotification *)note {
  dispatch_async(dispatch_get_main_queue(), ^{
    [self reloadAll];
  });
}

#pragma mark - UI Construction

- (void)setupUI {
  self.rootStack = [[NSStackView alloc] init];
  self.rootStack.orientation = NSUserInterfaceLayoutOrientationVertical;
  self.rootStack.alignment = NSLayoutAttributeLeading;
  self.rootStack.spacing = 12.0;
  self.rootStack.translatesAutoresizingMaskIntoConstraints = NO;
  [self.view addSubview:self.rootStack];

  // 1. Header Bar
  NSView *headerBar = [[NSView alloc] init];
  headerBar.translatesAutoresizingMaskIntoConstraints = NO;

  self.hostPickerButton = [[MSTPopoverHostButton alloc] initWithFrame:NSZeroRect];
  self.hostPickerButton.font =
      [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
  self.hostPickerButton.target = self;
  self.hostPickerButton.action = @selector(showHostSwitcherMenu:);
  [headerBar addSubview:self.hostPickerButton];

  self.prefsButton =
      [MSTIconButton buttonWithSymbol:@"gearshape"
                            pointSize:14.0
                               weight:NSFontWeightRegular
                              tooltip:@"Preferences (⌘,)"
                               target:self
                               action:@selector(openPrefsClicked:)];

  self.quitButton =
      [MSTIconButton buttonWithSymbol:@"power"
                            pointSize:14.0
                               weight:NSFontWeightRegular
                              tooltip:@"Quit Mist (⌘Q)"
                               target:self
                               action:@selector(quitClicked:)];

  [headerBar addSubview:self.prefsButton];
  [headerBar addSubview:self.quitButton];

  [NSLayoutConstraint activateConstraints:@[
    [headerBar.heightAnchor constraintEqualToConstant:28.0],

    [self.hostPickerButton.leadingAnchor
        constraintEqualToAnchor:headerBar.leadingAnchor
                       constant:-4.0],
    [self.hostPickerButton.centerYAnchor
        constraintEqualToAnchor:headerBar.centerYAnchor],
    [self.hostPickerButton.trailingAnchor
        constraintLessThanOrEqualToAnchor:self.prefsButton.leadingAnchor
                                 constant:-8.0],

    [self.quitButton.trailingAnchor
        constraintEqualToAnchor:headerBar.trailingAnchor],
    [self.quitButton.centerYAnchor
        constraintEqualToAnchor:headerBar.centerYAnchor],
    [self.quitButton.widthAnchor constraintEqualToConstant:26.0],
    [self.quitButton.heightAnchor constraintEqualToConstant:26.0],

    [self.prefsButton.trailingAnchor
        constraintEqualToAnchor:self.quitButton.leadingAnchor
                       constant:-4.0],
    [self.prefsButton.centerYAnchor
        constraintEqualToAnchor:headerBar.centerYAnchor],
    [self.prefsButton.widthAnchor constraintEqualToConstant:26.0],
    [self.prefsButton.heightAnchor constraintEqualToConstant:26.0],
  ]];

  [self.rootStack addArrangedSubview:headerBar];
  [headerBar.widthAnchor constraintEqualToAnchor:self.rootStack.widthAnchor]
      .active = YES;

  // 2. Drop & Upload Zone
  self.dropZone = [[MSTPopoverDropZoneView alloc] init];
  __weak typeof(self) weakSelf = self;
  self.dropZone.onDraggingStateChanged = ^(BOOL dragging) {
    if (![MSTAppDelegate shared].isUploading) {
      weakSelf.dropPromptLabel.stringValue =
          dragging ? @"Release to upload" : @"Drop files here to upload";
      weakSelf.dropIconView.contentTintColor =
          dragging ? [NSColor mst_accentColor] : [NSColor secondaryLabelColor];
    }
  };
  self.dropZone.onDropFileURLs = ^(NSArray<NSURL *> *urls) {
    if (urls.count == 1) {
      [[MSTAppDelegate shared] uploadFileAtURL:urls.firstObject];
    } else if (urls.count > 1) {
      NSMutableArray<NSString *> *paths = [NSMutableArray array];
      for (NSURL *u in urls) {
        if (u.path) {
          [paths addObject:u.path];
        }
      }
      [[MSTAppDelegate shared] uploadFilesAtPaths:paths];
    }
  };
  self.dropZone.onDropImageData = ^(NSData *data, NSString *filename) {
    [[MSTAppDelegate shared] uploadData:data filename:filename];
  };

  self.dropIconView = [[NSImageView alloc] init];
  self.dropIconView.translatesAutoresizingMaskIntoConstraints = NO;
  self.dropIconView.image =
      MSTSymbolImage(@"icloud.and.arrow.up", 20, NSFontWeightRegular);
  self.dropIconView.contentTintColor = [NSColor secondaryLabelColor];
  [self.dropZone addSubview:self.dropIconView];

  self.uploadSpinner = [[NSProgressIndicator alloc] init];
  self.uploadSpinner.translatesAutoresizingMaskIntoConstraints = NO;
  self.uploadSpinner.style = NSProgressIndicatorStyleSpinning;
  self.uploadSpinner.controlSize = NSControlSizeSmall;
  self.uploadSpinner.displayedWhenStopped = NO;
  [self.dropZone addSubview:self.uploadSpinner];

  self.dropPromptLabel = MSTMakeLabel(
      @"Drop files here to upload",
      [NSFont systemFontOfSize:12 weight:NSFontWeightMedium],
      [NSColor secondaryLabelColor]);
  self.dropPromptLabel.alignment = NSTextAlignmentCenter;
  [self.dropZone addSubview:self.dropPromptLabel];

  self.clipboardButton =
      [NSButton buttonWithTitle:@"Upload Clipboard"
                         target:self
                         action:@selector(uploadClipboardClicked:)];
  self.clipboardButton.bezelStyle = NSBezelStyleRounded;
  self.clipboardButton.bezelColor = [NSColor mst_accentColor];
  self.clipboardButton.keyEquivalent = @"\r";
  self.clipboardButton.controlSize = NSControlSizeRegular;

  self.chooseFileButton =
      [NSButton buttonWithTitle:@"Choose File…"
                         target:self
                         action:@selector(chooseFileClicked:)];
  self.chooseFileButton.bezelStyle = NSBezelStyleRounded;
  self.chooseFileButton.controlSize = NSControlSizeRegular;

  self.uploadButtonsRow = [[NSStackView alloc] init];
  self.uploadButtonsRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
  self.uploadButtonsRow.spacing = 8.0;
  self.uploadButtonsRow.translatesAutoresizingMaskIntoConstraints = NO;
  [self.uploadButtonsRow addArrangedSubview:self.clipboardButton];
  [self.uploadButtonsRow addArrangedSubview:self.chooseFileButton];
  [self.dropZone addSubview:self.uploadButtonsRow];

  [NSLayoutConstraint activateConstraints:@[
    [self.dropIconView.topAnchor constraintEqualToAnchor:self.dropZone.topAnchor
                                                constant:14.0],
    [self.dropIconView.centerXAnchor
        constraintEqualToAnchor:self.dropZone.centerXAnchor],
    [self.dropIconView.heightAnchor constraintEqualToConstant:22.0],

    [self.uploadSpinner.centerXAnchor
        constraintEqualToAnchor:self.dropIconView.centerXAnchor],
    [self.uploadSpinner.centerYAnchor
        constraintEqualToAnchor:self.dropIconView.centerYAnchor],

    [self.dropPromptLabel.topAnchor
        constraintEqualToAnchor:self.dropIconView.bottomAnchor
                       constant:5.0],
    [self.dropPromptLabel.leadingAnchor
        constraintEqualToAnchor:self.dropZone.leadingAnchor
                       constant:12.0],
    [self.dropPromptLabel.trailingAnchor
        constraintEqualToAnchor:self.dropZone.trailingAnchor
                       constant:-12.0],

    [self.uploadButtonsRow.topAnchor
        constraintEqualToAnchor:self.dropPromptLabel.bottomAnchor
                       constant:11.0],
    [self.uploadButtonsRow.centerXAnchor
        constraintEqualToAnchor:self.dropZone.centerXAnchor],
    [self.uploadButtonsRow.bottomAnchor
        constraintEqualToAnchor:self.dropZone.bottomAnchor
                       constant:-14.0],
  ]];

  [self.rootStack addArrangedSubview:self.dropZone];
  [self.dropZone.widthAnchor constraintEqualToAnchor:self.rootStack.widthAnchor]
      .active = YES;

  // Transient status strip (hidden unless showing feedback)
  self.statusStrip = [[MSTSurfaceView alloc] init];
  self.statusStrip.translatesAutoresizingMaskIntoConstraints = NO;
  self.statusStrip.fillColor = [NSColor mst_pillBackgroundColor];
  self.statusStrip.cornerRadius = 7.0;
  self.statusStrip.hidden = YES;

  self.statusStripIcon = [[NSImageView alloc] init];
  self.statusStripIcon.translatesAutoresizingMaskIntoConstraints = NO;
  [self.statusStrip addSubview:self.statusStripIcon];

  self.statusStripLabel = MSTMakeLabel(@"", [NSFont mst_smallCaptionFont],
                                       [NSColor labelColor]);
  [self.statusStrip addSubview:self.statusStripLabel];

  [NSLayoutConstraint activateConstraints:@[
    [self.statusStrip.heightAnchor constraintEqualToConstant:28.0],
    [self.statusStripIcon.leadingAnchor
        constraintEqualToAnchor:self.statusStrip.leadingAnchor
                       constant:9.0],
    [self.statusStripIcon.centerYAnchor
        constraintEqualToAnchor:self.statusStrip.centerYAnchor],
    [self.statusStripIcon.widthAnchor constraintEqualToConstant:13.0],
    [self.statusStripIcon.heightAnchor constraintEqualToConstant:13.0],
    [self.statusStripLabel.leadingAnchor
        constraintEqualToAnchor:self.statusStripIcon.trailingAnchor
                       constant:6.0],
    [self.statusStripLabel.trailingAnchor
        constraintEqualToAnchor:self.statusStrip.trailingAnchor
                       constant:-9.0],
    [self.statusStripLabel.centerYAnchor
        constraintEqualToAnchor:self.statusStrip.centerYAnchor],
  ]];

  [self.rootStack addArrangedSubview:self.statusStrip];
  [self.statusStrip.widthAnchor
      constraintEqualToAnchor:self.rootStack.widthAnchor]
      .active = YES;

  // 3. Output Format Row
  NSView *formatRow = [[NSView alloc] init];
  formatRow.translatesAutoresizingMaskIntoConstraints = NO;

  NSTextField *formatLabel =
      MSTMakeLabel(@"Format",
                   [NSFont systemFontOfSize:12 weight:NSFontWeightMedium],
                   [NSColor secondaryLabelColor]);
  [formatRow addSubview:formatLabel];

  self.formatSegmented = [NSSegmentedControl
      segmentedControlWithLabels:@[ @"URL", @"MD", @"HTML", @"UBB" ]
                    trackingMode:NSSegmentSwitchTrackingSelectOne
                          target:self
                          action:@selector(formatChanged:)];
  self.formatSegmented.translatesAutoresizingMaskIntoConstraints = NO;
  self.formatSegmented.controlSize = NSControlSizeSmall;
  [formatRow addSubview:self.formatSegmented];

  [NSLayoutConstraint activateConstraints:@[
    [formatRow.heightAnchor constraintEqualToConstant:24.0],
    [formatLabel.leadingAnchor constraintEqualToAnchor:formatRow.leadingAnchor
                                              constant:2.0],
    [formatLabel.centerYAnchor constraintEqualToAnchor:formatRow.centerYAnchor],
    [self.formatSegmented.trailingAnchor
        constraintEqualToAnchor:formatRow.trailingAnchor],
    [self.formatSegmented.centerYAnchor
        constraintEqualToAnchor:formatRow.centerYAnchor],
  ]];

  [self.rootStack addArrangedSubview:formatRow];
  [formatRow.widthAnchor constraintEqualToAnchor:self.rootStack.widthAnchor]
      .active = YES;

  // Divider
  MSTDividerView *divider = [[MSTDividerView alloc] init];
  [self.rootStack addArrangedSubview:divider];
  [divider.widthAnchor constraintEqualToAnchor:self.rootStack.widthAnchor]
      .active = YES;

  // 4. Recent Uploads Header
  NSView *recentHeader = [[NSView alloc] init];
  recentHeader.translatesAutoresizingMaskIntoConstraints = NO;

  NSTextField *recentTitle = MSTMakeLabel(
      @"Recent Uploads",
      [NSFont systemFontOfSize:12 weight:NSFontWeightSemibold],
      [NSColor secondaryLabelColor]);
  [recentHeader addSubview:recentTitle];

  MSTLinkButton *showAllBtn =
      [MSTLinkButton linkWithTitle:@"Show All"
                              font:[NSFont systemFontOfSize:11.5
                                                     weight:NSFontWeightMedium]
                             color:[NSColor mst_accentColor]
                            target:self
                            action:@selector(showAllHistory:)];
  [recentHeader addSubview:showAllBtn];

  [NSLayoutConstraint activateConstraints:@[
    [recentHeader.heightAnchor constraintEqualToConstant:18.0],
    [recentTitle.leadingAnchor
        constraintEqualToAnchor:recentHeader.leadingAnchor
                       constant:2.0],
    [recentTitle.centerYAnchor
        constraintEqualToAnchor:recentHeader.centerYAnchor],
    [showAllBtn.trailingAnchor
        constraintEqualToAnchor:recentHeader.trailingAnchor],
    [showAllBtn.centerYAnchor
        constraintEqualToAnchor:recentHeader.centerYAnchor],
  ]];

  [self.rootStack addArrangedSubview:recentHeader];
  [recentHeader.widthAnchor constraintEqualToAnchor:self.rootStack.widthAnchor]
      .active = YES;
  [self.rootStack setCustomSpacing:6.0 afterView:recentHeader];

  // Recent Uploads List
  self.recentListStack = [[NSStackView alloc] init];
  self.recentListStack.orientation = NSUserInterfaceLayoutOrientationVertical;
  self.recentListStack.alignment = NSLayoutAttributeLeading;
  self.recentListStack.spacing = 2.0;
  self.recentListStack.translatesAutoresizingMaskIntoConstraints = NO;
  [self.rootStack addArrangedSubview:self.recentListStack];
  [self.recentListStack.widthAnchor
      constraintEqualToAnchor:self.rootStack.widthAnchor]
      .active = YES;

  self.recentEmptyLabel = MSTMakeLabel(
      @"Your recent uploads will appear here.", [NSFont mst_captionFont],
      [NSColor tertiaryLabelColor]);
  self.recentEmptyLabel.alignment = NSTextAlignmentCenter;
  self.recentEmptyLabel.hidden = YES;
  [self.rootStack addArrangedSubview:self.recentEmptyLabel];
  [self.recentEmptyLabel.widthAnchor
      constraintEqualToAnchor:self.rootStack.widthAnchor]
      .active = YES;

  [NSLayoutConstraint activateConstraints:@[
    [self.view.widthAnchor constraintEqualToConstant:328.0],

    [self.rootStack.topAnchor constraintEqualToAnchor:self.view.topAnchor
                                             constant:14.0],
    [self.rootStack.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor
                                                 constant:14.0],
    [self.rootStack.trailingAnchor
        constraintEqualToAnchor:self.view.trailingAnchor
                       constant:-14.0],
    [self.rootStack.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor
                                                constant:-14.0],
  ]];
}

#pragma mark - Reload State

- (void)reloadAll {
  [self reloadHostHeader];
  [self reloadFormatControl];
  [self reloadRecentUploads];
  [self setUploading:[MSTAppDelegate shared].isUploading statusMessage:nil];
}

- (void)reloadHostHeader {
  MSTS3HostConfig *host = [MSTConfigManager sharedManager].defaultHost;
  if (host) {
    NSImage *icon =
        [[NSImage imageNamed:[MSTS3Region iconNameForProvider:host.providerType]]
            copy];
    icon.size = NSMakeSize(16, 16);
    self.hostPickerButton.image = icon;

    NSMutableAttributedString *attr = [[NSMutableAttributedString alloc] init];
    [attr appendAttributedString:[[NSAttributedString alloc]
                                     initWithString:(host.name.length > 0
                                                         ? host.name
                                                         : @"Host")
                                         attributes:@{
                                           NSFontAttributeName :
                                               [NSFont systemFontOfSize:13
                                                                 weight:NSFontWeightSemibold],
                                           NSForegroundColorAttributeName :
                                               [NSColor labelColor],
                                         }]];
    [attr appendAttributedString:[[NSAttributedString alloc]
                                     initWithString:@" ▾"
                                         attributes:@{
                                           NSFontAttributeName :
                                               [NSFont systemFontOfSize:11
                                                                 weight:NSFontWeightRegular],
                                           NSForegroundColorAttributeName :
                                               [NSColor tertiaryLabelColor],
                                         }]];
    self.hostPickerButton.attributedTitle = attr;
  } else {
    self.hostPickerButton.image =
        MSTSymbolImage(@"plus.circle.fill", 15, NSFontWeightMedium);
    self.hostPickerButton.contentTintColor = [NSColor mst_accentColor];
    self.hostPickerButton.attributedTitle = [[NSAttributedString alloc]
        initWithString:@"Configure a Host"
            attributes:@{
              NSFontAttributeName :
                  [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold],
              NSForegroundColorAttributeName : [NSColor mst_accentColor],
            }];
  }
}

- (void)reloadFormatControl {
  MSTOutputFormat fmt = [MSTConfigManager sharedManager].outputFormat;
  if (fmt >= 0 && fmt < self.formatSegmented.segmentCount) {
    self.formatSegmented.selectedSegment = fmt;
  }
}

- (void)reloadRecentUploads {
  for (NSView *sub in [self.recentListStack.arrangedSubviews copy]) {
    [self.recentListStack removeArrangedSubview:sub];
    [sub removeFromSuperview];
  }

  NSArray<MSTUploadHistoryItem *> *items =
      [MSTUploadHistoryManager sharedManager].historyItems;
  BOOL isEmpty = (items.count == 0);
  self.recentListStack.hidden = isEmpty;
  self.recentEmptyLabel.hidden = !isEmpty;

  if (isEmpty) {
    return;
  }

  NSUInteger count = MIN(items.count, (NSUInteger)5);
  __weak typeof(self) weakSelf = self;
  for (NSUInteger i = 0; i < count; i++) {
    MSTPopoverRecentRow *row = [[MSTPopoverRecentRow alloc] initWithItem:items[i]];
    row.onSelect = ^(MSTPopoverRecentRow *selectedRow) {
      NSString *url = selectedRow.historyItem.url;
      if (url.length == 0) {
        return;
      }
      NSString *formatted = [[MSTConfigManager sharedManager] formatURL:url];
      NSPasteboard *pb = [NSPasteboard generalPasteboard];
      [pb clearContents];
      [pb setString:formatted forType:NSPasteboardTypeString];
      [selectedRow flashCopiedCheckmark];
      [weakSelf showTransientStatus:@"Link copied to clipboard" isError:NO];
    };
    [self.recentListStack addArrangedSubview:row];
    [row.widthAnchor constraintEqualToAnchor:self.recentListStack.widthAnchor]
        .active = YES;
  }
}

- (void)setUploading:(BOOL)uploading statusMessage:(NSString *)message {
  if (uploading) {
    self.dropIconView.hidden = YES;
    [self.uploadSpinner startAnimation:nil];
    self.dropPromptLabel.stringValue = message.length > 0 ? message : @"Uploading…";
    self.clipboardButton.enabled = NO;
    self.chooseFileButton.enabled = NO;
  } else {
    [self.uploadSpinner stopAnimation:nil];
    self.dropIconView.hidden = NO;
    self.dropPromptLabel.stringValue = @"Drop files here to upload";
    self.clipboardButton.enabled = YES;
    self.chooseFileButton.enabled = YES;
  }
}

- (void)showTransientStatus:(NSString *)message isError:(BOOL)isError {
  if (message.length == 0) {
    self.statusStrip.hidden = YES;
    return;
  }
  self.statusStripIcon.image = MSTSymbolImage(
      isError ? @"exclamationmark.triangle.fill" : @"checkmark.circle.fill",
      12.5, NSFontWeightMedium);
  self.statusStripIcon.contentTintColor =
      isError ? [NSColor mst_dangerColor] : [NSColor mst_successColor];
  self.statusStripLabel.stringValue = message;
  self.statusStrip.hidden = NO;

  NSString *captured = [message copy];
  __weak typeof(self) weakSelf = self;
  dispatch_after(
      dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.5 * NSEC_PER_SEC)),
      dispatch_get_main_queue(), ^{
        if ([weakSelf.statusStripLabel.stringValue isEqualToString:captured]) {
          weakSelf.statusStrip.hidden = YES;
        }
      });
}

#pragma mark - Actions

- (void)showHostSwitcherMenu:(NSView *)sender {
  NSArray<MSTS3HostConfig *> *configs =
      [MSTConfigManager sharedManager].hostConfigs;
  if (configs.count == 0) {
    [[MSTAppDelegate shared] closePopover];
    [[MSTAppDelegate shared] openPreferences];
    return;
  }

  NSMenu *menu = [[NSMenu alloc] init];
  for (MSTS3HostConfig *config in configs) {
    NSMenuItem *item = [[NSMenuItem alloc]
        initWithTitle:(config.name.length > 0 ? config.name : @"Untitled Host")
               action:@selector(selectHostFromMenu:)
        keyEquivalent:@""];
    item.target = self;
    item.representedObject = config.identifier;
    NSImage *icon = [[NSImage
        imageNamed:[MSTS3Region iconNameForProvider:config.providerType]] copy];
    icon.size = NSMakeSize(16, 16);
    item.image = icon;
    if (config.isDefault) {
      item.state = NSControlStateValueOn;
    }
    [menu addItem:item];
  }
  [menu addItem:[NSMenuItem separatorItem]];
  NSMenuItem *manage =
      [[NSMenuItem alloc] initWithTitle:@"Manage Hosts…"
                                 action:@selector(openPrefsClicked:)
                          keyEquivalent:@""];
  manage.target = self;
  [menu addItem:manage];

  [menu popUpMenuPositioningItem:nil
                      atLocation:NSMakePoint(0, sender.bounds.size.height + 4)
                          inView:sender];
}

- (void)selectHostFromMenu:(NSMenuItem *)sender {
  NSString *identifier = sender.representedObject;
  if (identifier) {
    [[MSTConfigManager sharedManager] setDefaultHostWithIdentifier:identifier];
    [self reloadHostHeader];
  }
}

- (void)uploadClipboardClicked:(id)sender {
  [[MSTAppDelegate shared] uploadFromClipboard];
}

- (void)chooseFileClicked:(id)sender {
  [[MSTAppDelegate shared] closePopover];
  [[MSTAppDelegate shared] selectFileToUpload];
}

- (void)formatChanged:(NSSegmentedControl *)sender {
  [MSTConfigManager sharedManager].outputFormat =
      (MSTOutputFormat)sender.selectedSegment;
  [[MSTConfigManager sharedManager] saveConfigs];
}

- (void)openPrefsClicked:(id)sender {
  [[MSTAppDelegate shared] closePopover];
  [[MSTAppDelegate shared] openPreferences];
}

- (void)showAllHistory:(id)sender {
  [[MSTAppDelegate shared] closePopover];
  [[MSTAppDelegate shared] showUploadHistory];
}

- (void)quitClicked:(id)sender {
  [NSApp terminate:nil];
}

@end
