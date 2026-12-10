//
//  MSTGeneralViewController.m
//  Mist
//

#import "MSTGeneralViewController.h"
#import "MSTAppDelegate.h"
#import "MSTConfigManager.h"
#import "MSTConstants.h"
#import "MSTDesignSystem.h"
#import "MSTiCloudSyncManager.h"
#import <FinderSync/FinderSync.h>
#import <ServiceManagement/ServiceManagement.h>

@interface MSTGeneralViewController ()

@property(nonatomic, strong) NSSwitch *launchAtLoginSwitch;
@property(nonatomic, strong) NSTextField *finderStatusLabel;
@property(nonatomic, strong) MSTSurfaceView *finderStatusDot;

@property(nonatomic, strong) NSSegmentedControl *outputFormatControl;
@property(nonatomic, strong) NSTextField *formatPreviewLabel;

@property(nonatomic, strong) NSSwitch *iCloudSyncSwitch;
@property(nonatomic, strong) NSTextField *lastSyncLabel;

@property(nonatomic, strong) NSSlider *compressionSlider;
@property(nonatomic, strong) MSTSurfaceView *compressionBadge;
@property(nonatomic, strong) NSTextField *compressionLabel;
@property(nonatomic, strong) NSSwitch *removeEXIFSwitch;

@end

@implementation MSTGeneralViewController

- (void)loadView {
  self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 620, 560)];
}

- (void)viewDidLoad {
  [super viewDidLoad];
  [self setupUI];
  [self loadSettings];
  [self registerNotifications];
}

- (void)viewWillAppear {
  [super viewWillAppear];
  [self loadSettings];
}

- (void)dealloc {
  [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)registerNotifications {
  [[NSNotificationCenter defaultCenter]
      addObserver:self
         selector:@selector(iCloudDataDidChange:)
             name:MSTiCloudDataDidChangeNotification
           object:nil];
  [[NSNotificationCenter defaultCenter]
      addObserver:self
         selector:@selector(iCloudDataDidChange:)
             name:MSTiCloudSyncDateDidChangeNotification
           object:nil];
  [[NSNotificationCenter defaultCenter]
      addObserver:self
         selector:@selector(configDidChange:)
             name:MSTConfigDidChangeNotification
           object:nil];
}

#pragma mark - UI Construction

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

- (NSView *)makeSwitchRowWithTitle:(NSString *)title
                          subtitle:(NSString *)subtitle
                     switchControl:(NSSwitch *_Nonnull *_Nonnull)outSwitch
                            action:(SEL)action
                     subtitleLabel:(NSTextField *_Nullable *_Nullable)outSub {
  NSView *row = [[NSView alloc] init];
  row.translatesAutoresizingMaskIntoConstraints = NO;

  NSTextField *titleField =
      MSTMakeLabel(title, [NSFont mst_bodyFont], [NSColor labelColor]);
  NSTextField *subField = MSTMakeLabel(subtitle, [NSFont mst_captionFont],
                                       [NSColor secondaryLabelColor]);
  subField.maximumNumberOfLines = 2;
  subField.lineBreakMode = NSLineBreakByWordWrapping;

  NSSwitch *sw = [[NSSwitch alloc] init];
  sw.translatesAutoresizingMaskIntoConstraints = NO;
  sw.controlSize = NSControlSizeSmall;
  sw.target = self;
  sw.action = action;

  [row addSubview:titleField];
  [row addSubview:subField];
  [row addSubview:sw];

  [NSLayoutConstraint activateConstraints:@[
    [titleField.leadingAnchor constraintEqualToAnchor:row.leadingAnchor
                                             constant:16.0],
    [titleField.topAnchor constraintEqualToAnchor:row.topAnchor constant:11.0],
    [titleField.trailingAnchor constraintLessThanOrEqualToAnchor:sw.leadingAnchor
                                                        constant:-14.0],

    [subField.leadingAnchor constraintEqualToAnchor:titleField.leadingAnchor],
    [subField.topAnchor constraintEqualToAnchor:titleField.bottomAnchor
                                       constant:2.0],
    [subField.trailingAnchor constraintLessThanOrEqualToAnchor:sw.leadingAnchor
                                                      constant:-14.0],
    [subField.bottomAnchor constraintEqualToAnchor:row.bottomAnchor
                                          constant:-11.0],

    [sw.trailingAnchor constraintEqualToAnchor:row.trailingAnchor
                                      constant:-16.0],
    [sw.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
  ]];

  *outSwitch = sw;
  if (outSub) {
    *outSub = subField;
  }
  return row;
}

- (void)setupUI {
  // Header
  NSTextField *titleLabel =
      MSTMakeLabel(@"General", [NSFont mst_pageTitleFont], [NSColor labelColor]);
  [self.view addSubview:titleLabel];

  NSTextField *subtitleLabel = MSTMakeLabel(
      @"Startup behavior, link format, iCloud sync, image handling, and updates.",
      [NSFont mst_captionFont], [NSColor secondaryLabelColor]);
  [self.view addSubview:subtitleLabel];

  MSTDividerView *headerDivider = [[MSTDividerView alloc] init];
  [self.view addSubview:headerDivider];

  // Scroll container
  NSScrollView *scrollView = [[NSScrollView alloc] init];
  scrollView.translatesAutoresizingMaskIntoConstraints = NO;
  scrollView.drawsBackground = NO;
  scrollView.borderType = NSNoBorder;
  scrollView.hasVerticalScroller = YES;
  scrollView.autohidesScrollers = YES;

  MSTFlippedView *docView = [[MSTFlippedView alloc] init];
  docView.translatesAutoresizingMaskIntoConstraints = NO;
  scrollView.documentView = docView;
  [self.view addSubview:scrollView];

  NSStackView *stack = [[NSStackView alloc] init];
  stack.orientation = NSUserInterfaceLayoutOrientationVertical;
  stack.alignment = NSLayoutAttributeLeading;
  stack.spacing = 16.0;
  stack.translatesAutoresizingMaskIntoConstraints = NO;
  [docView addSubview:stack];

  // 1. Startup & Integration
  MSTGroupedContainerView *startupGroup = [[MSTGroupedContainerView alloc] init];

  NSSwitch *loginSwitch = nil;
  NSView *loginRow =
      [self makeSwitchRowWithTitle:@"Launch Mist at Login"
                          subtitle:@"Keep Mist ready in your menu bar after signing in."
                     switchControl:&loginSwitch
                            action:@selector(launchAtLoginChanged:)
                     subtitleLabel:nil];
  self.launchAtLoginSwitch = loginSwitch;

  // Finder Extension row
  NSView *finderRow = [[NSView alloc] init];
  finderRow.translatesAutoresizingMaskIntoConstraints = NO;
  NSTextField *finderTitle =
      MSTMakeLabel(@"Finder Extension", [NSFont mst_bodyFont],
                   [NSColor labelColor]);
  self.finderStatusDot = [[MSTSurfaceView alloc] init];
  self.finderStatusDot.translatesAutoresizingMaskIntoConstraints = NO;
  self.finderStatusDot.cornerRadius = 3.5;

  self.finderStatusLabel = MSTMakeLabel(
      @"Checking status…", [NSFont mst_captionFont],
      [NSColor secondaryLabelColor]);

  NSButton *finderBtn =
      [NSButton buttonWithTitle:@"Extension Settings…"
                         target:self
                         action:@selector(openFinderSettings:)];
  finderBtn.translatesAutoresizingMaskIntoConstraints = NO;
  finderBtn.bezelStyle = NSBezelStyleRounded;

  [finderRow addSubview:finderTitle];
  [finderRow addSubview:self.finderStatusDot];
  [finderRow addSubview:self.finderStatusLabel];
  [finderRow addSubview:finderBtn];

  [NSLayoutConstraint activateConstraints:@[
    [finderTitle.leadingAnchor constraintEqualToAnchor:finderRow.leadingAnchor
                                              constant:16.0],
    [finderTitle.topAnchor constraintEqualToAnchor:finderRow.topAnchor
                                          constant:11.0],

    [self.finderStatusDot.leadingAnchor
        constraintEqualToAnchor:finderTitle.leadingAnchor],
    [self.finderStatusDot.centerYAnchor
        constraintEqualToAnchor:self.finderStatusLabel.centerYAnchor],
    [self.finderStatusDot.widthAnchor constraintEqualToConstant:7.0],
    [self.finderStatusDot.heightAnchor constraintEqualToConstant:7.0],

    [self.finderStatusLabel.leadingAnchor
        constraintEqualToAnchor:self.finderStatusDot.trailingAnchor
                       constant:6.0],
    [self.finderStatusLabel.topAnchor
        constraintEqualToAnchor:finderTitle.bottomAnchor
                       constant:3.0],
    [self.finderStatusLabel.bottomAnchor
        constraintEqualToAnchor:finderRow.bottomAnchor
                       constant:-11.0],

    [finderBtn.trailingAnchor constraintEqualToAnchor:finderRow.trailingAnchor
                                             constant:-16.0],
    [finderBtn.centerYAnchor constraintEqualToAnchor:finderRow.centerYAnchor],
  ]];

  [startupGroup addRowViews:@[ loginRow, finderRow ]];
  NSView *startupSec = [self makeSectionWithTitle:@"Startup & Integration"
                                        container:startupGroup];
  [stack addArrangedSubview:startupSec];
  [startupSec.widthAnchor constraintEqualToAnchor:stack.widthAnchor].active = YES;

  // 2. Clipboard Output Format
  MSTGroupedContainerView *outputGroup = [[MSTGroupedContainerView alloc] init];
  NSView *outputRow = [[NSView alloc] init];
  outputRow.translatesAutoresizingMaskIntoConstraints = NO;

  NSTextField *fmtTitle = MSTMakeLabel(@"Copied Link Format",
                                       [NSFont mst_bodyFont],
                                       [NSColor labelColor]);
  self.outputFormatControl = [NSSegmentedControl
      segmentedControlWithLabels:@[ @"URL", @"Markdown", @"HTML", @"UBB" ]
                    trackingMode:NSSegmentSwitchTrackingSelectOne
                          target:self
                          action:@selector(outputFormatChanged:)];
  self.outputFormatControl.translatesAutoresizingMaskIntoConstraints = NO;
  self.outputFormatControl.segmentStyle = NSSegmentStyleAutomatic;

  MSTSurfaceView *previewBox = [[MSTSurfaceView alloc] init];
  previewBox.translatesAutoresizingMaskIntoConstraints = NO;
  previewBox.fillColor = [NSColor mst_pillBackgroundColor];
  previewBox.cornerRadius = 6.0;

  self.formatPreviewLabel = MSTMakeLabel(
      @"", [NSFont mst_monoFont], [NSColor secondaryLabelColor]);
  self.formatPreviewLabel.lineBreakMode = NSLineBreakByTruncatingTail;
  [previewBox addSubview:self.formatPreviewLabel];

  [outputRow addSubview:fmtTitle];
  [outputRow addSubview:self.outputFormatControl];
  [outputRow addSubview:previewBox];

  [NSLayoutConstraint activateConstraints:@[
    [fmtTitle.leadingAnchor constraintEqualToAnchor:outputRow.leadingAnchor
                                           constant:16.0],
    [fmtTitle.topAnchor constraintEqualToAnchor:outputRow.topAnchor
                                       constant:14.0],

    [self.outputFormatControl.trailingAnchor
        constraintEqualToAnchor:outputRow.trailingAnchor
                       constant:-16.0],
    [self.outputFormatControl.centerYAnchor
        constraintEqualToAnchor:fmtTitle.centerYAnchor],

    [previewBox.topAnchor constraintEqualToAnchor:fmtTitle.bottomAnchor
                                         constant:12.0],
    [previewBox.leadingAnchor constraintEqualToAnchor:outputRow.leadingAnchor
                                             constant:16.0],
    [previewBox.trailingAnchor constraintEqualToAnchor:outputRow.trailingAnchor
                                              constant:-16.0],
    [previewBox.bottomAnchor constraintEqualToAnchor:outputRow.bottomAnchor
                                            constant:-12.0],

    [self.formatPreviewLabel.topAnchor
        constraintEqualToAnchor:previewBox.topAnchor
                       constant:7.0],
    [self.formatPreviewLabel.bottomAnchor
        constraintEqualToAnchor:previewBox.bottomAnchor
                       constant:-7.0],
    [self.formatPreviewLabel.leadingAnchor
        constraintEqualToAnchor:previewBox.leadingAnchor
                       constant:10.0],
    [self.formatPreviewLabel.trailingAnchor
        constraintEqualToAnchor:previewBox.trailingAnchor
                       constant:-10.0],
  ]];

  [outputGroup addRowView:outputRow];
  NSView *outputSec = [self makeSectionWithTitle:@"Clipboard Output"
                                       container:outputGroup];
  [stack addArrangedSubview:outputSec];
  [outputSec.widthAnchor constraintEqualToAnchor:stack.widthAnchor].active = YES;

  // 3. iCloud Sync
  MSTGroupedContainerView *iCloudGroup = [[MSTGroupedContainerView alloc] init];
  NSSwitch *syncSwitch = nil;
  NSTextField *syncSub = nil;
  NSView *syncRow = [self
      makeSwitchRowWithTitle:@"Sync Hosts with iCloud"
                    subtitle:@"Keep your storage hosts synchronized across Macs."
               switchControl:&syncSwitch
                      action:@selector(iCloudSyncChanged:)
               subtitleLabel:&syncSub];
  self.iCloudSyncSwitch = syncSwitch;
  self.lastSyncLabel = syncSub;

  [iCloudGroup addRowView:syncRow];
  NSView *iCloudSec = [self makeSectionWithTitle:@"iCloud"
                                       container:iCloudGroup];
  [stack addArrangedSubview:iCloudSec];
  [iCloudSec.widthAnchor constraintEqualToAnchor:stack.widthAnchor].active = YES;

  // 4. Image Processing
  MSTGroupedContainerView *imageGroup = [[MSTGroupedContainerView alloc] init];

  NSView *compRow = [[NSView alloc] init];
  compRow.translatesAutoresizingMaskIntoConstraints = NO;

  NSTextField *compTitle = MSTMakeLabel(@"Compression Quality",
                                        [NSFont mst_bodyFont],
                                        [NSColor labelColor]);

  self.compressionBadge = [[MSTSurfaceView alloc] init];
  self.compressionBadge.translatesAutoresizingMaskIntoConstraints = NO;
  self.compressionBadge.fillColor = [NSColor mst_pillBackgroundColor];
  self.compressionBadge.cornerRadius = 5.0;

  self.compressionLabel = MSTMakeLabel(
      @"Off",
      [NSFont mst_tabularFontOfSize:11.5 weight:NSFontWeightMedium],
      [NSColor labelColor]);
  [self.compressionBadge addSubview:self.compressionLabel];

  self.compressionSlider = [[NSSlider alloc] init];
  self.compressionSlider.translatesAutoresizingMaskIntoConstraints = NO;
  self.compressionSlider.minValue = 0;
  self.compressionSlider.maxValue = 90;
  self.compressionSlider.numberOfTickMarks = 10;
  self.compressionSlider.allowsTickMarkValuesOnly = YES;
  self.compressionSlider.target = self;
  self.compressionSlider.action = @selector(compressionChanged:);

  NSTextField *compHelp = MSTMakeLabel(
      @"Off keeps original files untouched. Values 10–90% re-encode images "
      @"before upload.",
      [NSFont mst_smallCaptionFont], [NSColor secondaryLabelColor]);

  [compRow addSubview:compTitle];
  [compRow addSubview:self.compressionBadge];
  [compRow addSubview:self.compressionSlider];
  [compRow addSubview:compHelp];

  [NSLayoutConstraint activateConstraints:@[
    [compTitle.leadingAnchor constraintEqualToAnchor:compRow.leadingAnchor
                                            constant:16.0],
    [compTitle.topAnchor constraintEqualToAnchor:compRow.topAnchor
                                        constant:12.0],

    [self.compressionBadge.trailingAnchor
        constraintEqualToAnchor:compRow.trailingAnchor
                       constant:-16.0],
    [self.compressionBadge.centerYAnchor
        constraintEqualToAnchor:compTitle.centerYAnchor],
    [self.compressionBadge.heightAnchor constraintEqualToConstant:20.0],

    [self.compressionLabel.leadingAnchor
        constraintEqualToAnchor:self.compressionBadge.leadingAnchor
                       constant:8.0],
    [self.compressionLabel.trailingAnchor
        constraintEqualToAnchor:self.compressionBadge.trailingAnchor
                       constant:-8.0],
    [self.compressionLabel.centerYAnchor
        constraintEqualToAnchor:self.compressionBadge.centerYAnchor],

    [self.compressionSlider.topAnchor
        constraintEqualToAnchor:compTitle.bottomAnchor
                       constant:10.0],
    [self.compressionSlider.leadingAnchor
        constraintEqualToAnchor:compRow.leadingAnchor
                       constant:16.0],
    [self.compressionSlider.trailingAnchor
        constraintEqualToAnchor:compRow.trailingAnchor
                       constant:-16.0],

    [compHelp.topAnchor
        constraintEqualToAnchor:self.compressionSlider.bottomAnchor
                       constant:6.0],
    [compHelp.leadingAnchor constraintEqualToAnchor:compRow.leadingAnchor
                                           constant:16.0],
    [compHelp.trailingAnchor constraintEqualToAnchor:compRow.trailingAnchor
                                            constant:-16.0],
    [compHelp.bottomAnchor constraintEqualToAnchor:compRow.bottomAnchor
                                          constant:-12.0],
  ]];

  NSSwitch *exifSwitch = nil;
  NSView *exifRow = [self
      makeSwitchRowWithTitle:@"Remove EXIF Metadata"
                    subtitle:@"Strip GPS location and camera details from uploaded images."
               switchControl:&exifSwitch
                      action:@selector(removeEXIFChanged:)
               subtitleLabel:nil];
  self.removeEXIFSwitch = exifSwitch;

  [imageGroup addRowViews:@[ compRow, exifRow ]];
  NSView *imageSec = [self makeSectionWithTitle:@"Image Processing"
                                      container:imageGroup];
  [stack addArrangedSubview:imageSec];
  [imageSec.widthAnchor constraintEqualToAnchor:stack.widthAnchor].active = YES;

  // 5. Updates
  MSTGroupedContainerView *updatesGroup = [[MSTGroupedContainerView alloc] init];
  NSView *updatesRow = [[NSView alloc] init];
  updatesRow.translatesAutoresizingMaskIntoConstraints = NO;

  NSString *version = [[NSBundle mainBundle]
      objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"";
  NSTextField *updatesTitle =
      MSTMakeLabel([NSString stringWithFormat:@"Mist %@", version],
                   [NSFont mst_bodyFont], [NSColor labelColor]);
  NSTextField *updatesSub = MSTMakeLabel(
      @"Mist checks for updates automatically every 6 hours.",
      [NSFont mst_captionFont], [NSColor secondaryLabelColor]);

  NSButton *updatesBtn =
      [NSButton buttonWithTitle:@"Check for Updates…"
                         target:self
                         action:@selector(checkForUpdates:)];
  updatesBtn.translatesAutoresizingMaskIntoConstraints = NO;
  updatesBtn.bezelStyle = NSBezelStyleRounded;

  [updatesRow addSubview:updatesTitle];
  [updatesRow addSubview:updatesSub];
  [updatesRow addSubview:updatesBtn];

  [NSLayoutConstraint activateConstraints:@[
    [updatesTitle.leadingAnchor constraintEqualToAnchor:updatesRow.leadingAnchor
                                               constant:16.0],
    [updatesTitle.topAnchor constraintEqualToAnchor:updatesRow.topAnchor
                                           constant:11.0],
    [updatesTitle.trailingAnchor
        constraintLessThanOrEqualToAnchor:updatesBtn.leadingAnchor
                                 constant:-14.0],

    [updatesSub.leadingAnchor constraintEqualToAnchor:updatesTitle.leadingAnchor],
    [updatesSub.topAnchor constraintEqualToAnchor:updatesTitle.bottomAnchor
                                         constant:2.0],
    [updatesSub.trailingAnchor
        constraintLessThanOrEqualToAnchor:updatesBtn.leadingAnchor
                                 constant:-14.0],
    [updatesSub.bottomAnchor constraintEqualToAnchor:updatesRow.bottomAnchor
                                            constant:-11.0],

    [updatesBtn.trailingAnchor constraintEqualToAnchor:updatesRow.trailingAnchor
                                              constant:-16.0],
    [updatesBtn.centerYAnchor constraintEqualToAnchor:updatesRow.centerYAnchor],
  ]];

  [updatesGroup addRowView:updatesRow];
  NSView *updatesSec = [self makeSectionWithTitle:@"Updates"
                                        container:updatesGroup];
  [stack addArrangedSubview:updatesSec];
  [updatesSec.widthAnchor constraintEqualToAnchor:stack.widthAnchor].active = YES;

  [NSLayoutConstraint activateConstraints:@[
    [titleLabel.topAnchor constraintEqualToAnchor:self.view.topAnchor
                                         constant:22.0],
    [titleLabel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor
                                             constant:24.0],

    [subtitleLabel.topAnchor constraintEqualToAnchor:titleLabel.bottomAnchor
                                            constant:2.0],
    [subtitleLabel.leadingAnchor
        constraintEqualToAnchor:titleLabel.leadingAnchor],

    [headerDivider.topAnchor constraintEqualToAnchor:subtitleLabel.bottomAnchor
                                            constant:14.0],
    [headerDivider.leadingAnchor
        constraintEqualToAnchor:self.view.leadingAnchor],
    [headerDivider.trailingAnchor
        constraintEqualToAnchor:self.view.trailingAnchor],

    [scrollView.topAnchor constraintEqualToAnchor:headerDivider.bottomAnchor],
    [scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    [scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
    [scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],

    [docView.widthAnchor
        constraintEqualToAnchor:scrollView.contentView.widthAnchor],

    [stack.topAnchor constraintEqualToAnchor:docView.topAnchor constant:20.0],
    [stack.leadingAnchor constraintEqualToAnchor:docView.leadingAnchor
                                        constant:24.0],
    [stack.trailingAnchor constraintEqualToAnchor:docView.trailingAnchor
                                         constant:-24.0],
    [stack.bottomAnchor constraintEqualToAnchor:docView.bottomAnchor
                                       constant:-28.0],
  ]];
}

#pragma mark - Load State

- (void)loadSettings {
  SMAppService *service = [SMAppService mainAppService];
  self.launchAtLoginSwitch.state =
      (service.status == SMAppServiceStatusEnabled) ? NSControlStateValueOn
                                                    : NSControlStateValueOff;

  [self refreshFinderExtensionStatus];

  MSTOutputFormat fmt = [MSTConfigManager sharedManager].outputFormat;
  if (fmt >= 0 && fmt < self.outputFormatControl.segmentCount) {
    self.outputFormatControl.selectedSegment = fmt;
  }
  [self updateFormatPreview];

  NSInteger compression = [MSTConfigManager sharedManager].compressFactor;
  self.compressionSlider.integerValue = compression;
  [self updateCompressionLabel];

  self.removeEXIFSwitch.state = [MSTConfigManager sharedManager].removeEXIF
                                    ? NSControlStateValueOn
                                    : NSControlStateValueOff;

  BOOL iCloudAvailable = [MSTConfigManager sharedManager].iCloudAvailable;
  BOOL iCloudEnabled = [MSTConfigManager sharedManager].iCloudSyncEnabled;
  self.iCloudSyncSwitch.enabled = iCloudAvailable;
  self.iCloudSyncSwitch.state =
      iCloudEnabled ? NSControlStateValueOn : NSControlStateValueOff;
  [self updateLastSyncLabel];
}

- (void)refreshFinderExtensionStatus {
  dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
    NSTask *task = [[NSTask alloc] init];
    task.executableURL = [NSURL fileURLWithPath:@"/usr/bin/pluginkit"];
    task.arguments = @[ @"-m", @"-i", @"nz.owo.Mist.MistFinder" ];
    NSPipe *pipe = [NSPipe pipe];
    task.standardOutput = pipe;
    task.standardError = [NSPipe pipe];

    BOOL enabled = NO;
    if ([task launchAndReturnError:nil]) {
      [task waitUntilExit];
      NSData *data = [pipe.fileHandleForReading readDataToEndOfFile];
      NSString *out = [[NSString alloc] initWithData:data
                                            encoding:NSUTF8StringEncoding];
      enabled = [[out stringByTrimmingCharactersInSet:
                          [NSCharacterSet whitespaceAndNewlineCharacterSet]]
          hasPrefix:@"+"];
    }

    dispatch_async(dispatch_get_main_queue(), ^{
      if (enabled) {
        self.finderStatusDot.fillColor = [NSColor mst_successColor];
        self.finderStatusLabel.stringValue =
            @"Enabled. \"Upload via Mist\" is active in Finder.";
      } else {
        self.finderStatusDot.fillColor = [NSColor mst_warningColor];
        self.finderStatusLabel.stringValue =
            @"Disabled. Turn on MistFinder to upload from Finder's menu.";
      }
    });
  });
}

#pragma mark - Actions

- (void)launchAtLoginChanged:(NSSwitch *)sender {
  SMAppService *service = [SMAppService mainAppService];
  NSError *error = nil;
  if (sender.state == NSControlStateValueOn) {
    [service registerAndReturnError:&error];
  } else {
    [service unregisterAndReturnError:&error];
  }
  if (error) {
    NSLog(@"Launch at login error: %@", error.localizedDescription);
    sender.state = (service.status == SMAppServiceStatusEnabled)
                       ? NSControlStateValueOn
                       : NSControlStateValueOff;
  }
}

- (void)checkForUpdates:(id)sender {
  [[MSTAppDelegate shared] checkForUpdates:sender];
}

- (void)openFinderSettings:(id)sender {
  [FIFinderSyncController showExtensionManagementInterface];
}

- (void)outputFormatChanged:(NSSegmentedControl *)sender {
  [MSTConfigManager sharedManager].outputFormat =
      (MSTOutputFormat)sender.selectedSegment;
  [[MSTConfigManager sharedManager] saveConfigs];
  [self updateFormatPreview];
}

- (void)updateFormatPreview {
  NSString *sample = @"https://cdn.example.com/2026/screenshot.png";
  self.formatPreviewLabel.stringValue =
      [[MSTConfigManager sharedManager] formatURL:sample];
}

- (void)compressionChanged:(NSSlider *)sender {
  [MSTConfigManager sharedManager].compressFactor = sender.integerValue;
  [[MSTConfigManager sharedManager] saveConfigs];
  [self updateCompressionLabel];
}

- (void)updateCompressionLabel {
  NSInteger value = self.compressionSlider.integerValue;
  if (value == 0) {
    self.compressionLabel.stringValue = @"Off";
    self.compressionLabel.textColor = [NSColor secondaryLabelColor];
  } else {
    self.compressionLabel.stringValue =
        [NSString stringWithFormat:@"%ld%%", (long)value];
    self.compressionLabel.textColor = [NSColor mst_accentColor];
  }
}

- (void)removeEXIFChanged:(NSSwitch *)sender {
  [MSTConfigManager sharedManager].removeEXIF =
      (sender.state == NSControlStateValueOn);
  [[MSTConfigManager sharedManager] saveConfigs];
}

- (void)iCloudSyncChanged:(NSSwitch *)sender {
  [MSTConfigManager sharedManager].iCloudSyncEnabled =
      (sender.state == NSControlStateValueOn);
  [self updateLastSyncLabel];
}

- (void)updateLastSyncLabel {
  MSTConfigManager *manager = [MSTConfigManager sharedManager];

  if (!manager.iCloudAvailable) {
    self.lastSyncLabel.stringValue =
        @"iCloud is not available. Sign in to iCloud in System Settings.";
    self.lastSyncLabel.textColor = [NSColor mst_warningColor];
    return;
  }

  if (!manager.iCloudSyncEnabled) {
    self.lastSyncLabel.stringValue =
        @"Keep your storage hosts synchronized across Macs.";
    self.lastSyncLabel.textColor = [NSColor secondaryLabelColor];
    return;
  }

  NSDate *lastSync = manager.iCloudSyncManager.lastSyncDate;
  if (lastSync) {
    NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
    formatter.dateStyle = NSDateFormatterShortStyle;
    formatter.timeStyle = NSDateFormatterShortStyle;
    formatter.doesRelativeDateFormatting = YES;
    self.lastSyncLabel.stringValue =
        [NSString stringWithFormat:@"Last synced %@",
                                   [formatter stringFromDate:lastSync]];
    self.lastSyncLabel.textColor = [NSColor mst_successColor];
  } else {
    self.lastSyncLabel.stringValue = @"Waiting for initial sync…";
    self.lastSyncLabel.textColor = [NSColor secondaryLabelColor];
  }
}

- (void)iCloudDataDidChange:(NSNotification *)notification {
  dispatch_async(dispatch_get_main_queue(), ^{
    [self updateLastSyncLabel];
  });
}

- (void)configDidChange:(NSNotification *)notification {
  dispatch_async(dispatch_get_main_queue(), ^{
    MSTOutputFormat fmt = [MSTConfigManager sharedManager].outputFormat;
    if (fmt >= 0 && fmt < self.outputFormatControl.segmentCount) {
      self.outputFormatControl.selectedSegment = fmt;
    }
    [self updateFormatPreview];
  });
}

@end
