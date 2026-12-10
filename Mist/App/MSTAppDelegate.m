//
//  MSTAppDelegate.m
//  Mist
//
//  Created by Vincent Yang on 12/13/25.
//

#import "MSTAppDelegate.h"
#import "MSTConfigManager.h"
#import "MSTConstants.h"
#import "MSTPopoverViewController.h"
#import "MSTPreferencesWindowController.h"
#import "MSTS3HostConfig.h"
#import "MSTS3Uploader.h"
#import "MSTUploadHistoryItem.h"
#import "MSTUploadHistoryManager.h"
#import <FinderSync/FinderSync.h>
#import <Sparkle/Sparkle.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <UserNotifications/UserNotifications.h>

@interface MSTAppDelegate () <NSDraggingDestination, NSPopoverDelegate,
                              UNUserNotificationCenterDelegate>

@property(nonatomic, strong) SPUStandardUpdaterController *updaterController;
@property(nonatomic, strong) NSStatusItem *statusItem;
@property(nonatomic, strong) NSPopover *popover;
@property(nonatomic, strong) MSTPopoverViewController *popoverVC;
@property(nonatomic, strong) NSMenu *quickContextMenu;
@property(nonatomic, strong) NSProgressIndicator *progressIndicator;
@property(nonatomic, assign) BOOL isUploading;
@property(nonatomic, copy, nullable) NSString *lastStatusMessage;
@property(nonatomic, assign) BOOL lastStatusIsError;

// Batch upload tracking
@property(nonatomic, strong, nullable) NSMutableArray<NSString *> *batchUploadURLs;
@property(nonatomic, assign) NSInteger batchUploadTotal;
@property(nonatomic, assign) NSInteger batchUploadCompleted;

@end

@implementation MSTAppDelegate

static NSImage *MSTMenuSymbol(NSString *symbolName) {
  NSImage *symbol = [NSImage imageWithSystemSymbolName:symbolName
                              accessibilityDescription:nil];
  NSImageSymbolConfiguration *config = [NSImageSymbolConfiguration
      configurationWithPointSize:13
                          weight:NSFontWeightRegular
                           scale:NSImageSymbolScaleMedium];
  symbol = [symbol imageWithSymbolConfiguration:config];

  NSImage *bitmap = [NSImage imageWithSize:NSMakeSize(16, 16)
                                   flipped:NO
                            drawingHandler:^BOOL(NSRect dstRect) {
                              NSSize size = symbol.size;
                              NSRect rect = NSMakeRect(
                                  NSMidX(dstRect) - size.width / 2,
                                  NSMidY(dstRect) - size.height / 2,
                                  size.width, size.height);
                              [symbol drawInRect:rect];
                              return YES;
                            }];
  bitmap.template = YES;
  return bitmap;
}

static NSImage *MSTStatusBarCloudImage(void) {
  NSImage *icon = [NSImage imageWithSystemSymbolName:@"cloud.fill"
                            accessibilityDescription:@"Mist"];
  NSImageSymbolConfiguration *config = [NSImageSymbolConfiguration
      configurationWithPointSize:15.5
                          weight:NSFontWeightRegular
                           scale:NSImageSymbolScaleMedium];
  icon = [icon imageWithSymbolConfiguration:config];
  icon.template = YES;
  return icon;
}

static MSTAppDelegate *_shared = nil;

+ (MSTAppDelegate *)shared {
  return _shared;
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
  _shared = self;

  NSLog(@"[Mist] Application did finish launching");
  NSLog(@"[Mist] Bundle identifier: %@", [[NSBundle mainBundle] bundleIdentifier]);

  self.updaterController =
      [[SPUStandardUpdaterController alloc] initWithStartingUpdater:YES
                                                    updaterDelegate:nil
                                                 userDriverDelegate:nil];

  [self setupMainMenu];
  [self setupStatusBar];
  [self setupPopover];
  [self setupQuickContextMenu];
  [self registerNotifications];
  [self requestNotificationPermission];

  [[NSAppleEventManager sharedAppleEventManager]
      setEventHandler:self
          andSelector:@selector(handleURLEvent:withReplyEvent:)
        forEventClass:kInternetEventClass
           andEventID:kAEGetURL];

  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)),
                 dispatch_get_main_queue(), ^{
                   [self promptToEnableFinderExtensionIfNeeded];
                 });
}

#pragma mark - URL Scheme Handler

- (void)handleURLEvent:(NSAppleEventDescriptor *)event
        withReplyEvent:(NSAppleEventDescriptor *)replyEvent {
  NSString *urlString =
      [[event paramDescriptorForKeyword:keyDirectObject] stringValue];
  NSLog(@"[Mist] Received URL: %@", urlString);

  NSURL *url = [NSURL URLWithString:urlString];
  if (!url || ![url.scheme isEqualToString:@"mist"]) {
    return;
  }

  if ([url.host isEqualToString:@"files"]) {
    NSString *query = url.query;
    if (query.length > 0) {
      NSString *decodedQuery = [query stringByRemovingPercentEncoding];
      NSArray<NSString *> *paths =
          [decodedQuery componentsSeparatedByString:@","];
      [self uploadFilesAtPaths:paths];
    }
  }
}

- (void)uploadFilesAtPaths:(NSArray<NSString *> *)paths {
  if (paths.count == 0) {
    return;
  }

  self.batchUploadURLs = [NSMutableArray array];
  self.batchUploadTotal = (NSInteger)paths.count;
  self.batchUploadCompleted = 0;

  for (NSString *path in paths) {
    NSString *decodedPath = [path stringByRemovingPercentEncoding];
    NSURL *fileURL = [NSURL fileURLWithPath:decodedPath];
    if ([[NSFileManager defaultManager] fileExistsAtPath:decodedPath]) {
      [self uploadFileAtURLInBatch:fileURL];
    } else {
      [self showNotificationWithTitle:@"File Not Found"
                              message:[NSString stringWithFormat:@"Cannot access: %@",
                                                                 decodedPath]];
      self.batchUploadCompleted++;
      [self checkBatchUploadCompletion];
    }
  }
}

- (void)uploadFileAtURLInBatch:(NSURL *)url {
  MSTS3HostConfig *config = [MSTConfigManager sharedManager].defaultHost;
  if (!config) {
    [self showNotificationWithTitle:@"No Host"
                            message:@"Please configure a host first"];
    [self reportStatus:@"No host configured" isError:YES];
    self.batchUploadCompleted++;
    [self checkBatchUploadCompletion];
    return;
  }

  [[MSTS3Uploader sharedUploader]
      uploadFileAtURL:url
           withConfig:config
             progress:nil
           completion:^(NSString *resultURL, NSError *error) {
             dispatch_async(dispatch_get_main_queue(), ^{
               if (resultURL) {
                 [self.batchUploadURLs addObject:resultURL];
               }
               self.batchUploadCompleted++;
               [self checkBatchUploadCompletion];
             });
           }];
}

- (void)checkBatchUploadCompletion {
  if (self.batchUploadCompleted >= self.batchUploadTotal) {
    NSInteger successCount = (NSInteger)self.batchUploadURLs.count;
    NSInteger failedCount = self.batchUploadTotal - successCount;

    if (successCount > 0) {
      NSMutableArray *formattedURLs = [NSMutableArray array];
      for (NSString *url in self.batchUploadURLs) {
        NSString *formatted = [[MSTConfigManager sharedManager] formatURL:url];
        [formattedURLs addObject:formatted];
      }
      NSString *allURLs = [formattedURLs componentsJoinedByString:@"\n"];
      [self copyToClipboard:allURLs];

      NSString *message;
      if (self.batchUploadTotal == 1) {
        message = self.batchUploadURLs.firstObject;
      } else if (failedCount > 0) {
        message = [NSString stringWithFormat:@"Uploaded %ld/%ld files",
                                             (long)successCount,
                                             (long)self.batchUploadTotal];
      } else {
        message =
            [NSString stringWithFormat:@"Uploaded %ld files", (long)successCount];
      }
      [self showNotificationWithTitle:@"Upload Successful" message:message];
      [self reportStatus:[NSString stringWithFormat:@"Uploaded %ld/%ld files",
                                                    (long)successCount,
                                                    (long)self.batchUploadTotal]
                 isError:NO];
    } else {
      [self showNotificationWithTitle:@"Upload Failed"
                              message:@"All uploads failed"];
      [self reportStatus:@"All uploads failed" isError:YES];
    }

    self.batchUploadURLs = nil;
    self.batchUploadTotal = 0;
    self.batchUploadCompleted = 0;
  }
}

#pragma mark - Main Menu

- (void)setupMainMenu {
  NSMenu *mainMenu = [[NSMenu alloc] init];

  // App menu
  NSMenuItem *appMenuItem = [[NSMenuItem alloc] init];
  NSMenu *appMenu = [[NSMenu alloc] init];
  [appMenu addItemWithTitle:@"About Mist"
                     action:@selector(openAbout)
              keyEquivalent:@""];
  NSMenuItem *prefsItem =
      [[NSMenuItem alloc] initWithTitle:@"Preferences…"
                                 action:@selector(openPreferences)
                          keyEquivalent:@","];
  prefsItem.target = self;
  [appMenu addItem:prefsItem];

  NSMenuItem *appUpdateItem =
      [[NSMenuItem alloc] initWithTitle:@"Check for Updates…"
                                 action:@selector(checkForUpdates:)
                          keyEquivalent:@""];
  appUpdateItem.target = self.updaterController;
  [appMenu addItem:appUpdateItem];
  [appMenu addItem:[NSMenuItem separatorItem]];
  [appMenu addItemWithTitle:@"Hide Mist"
                     action:@selector(hide:)
              keyEquivalent:@"h"];
  NSMenuItem *hideOthers =
      [appMenu addItemWithTitle:@"Hide Others"
                         action:@selector(hideOtherApplications:)
                  keyEquivalent:@"h"];
  hideOthers.keyEquivalentModifierMask =
      NSEventModifierFlagCommand | NSEventModifierFlagOption;
  [appMenu addItemWithTitle:@"Show All"
                     action:@selector(unhideAllApplications:)
              keyEquivalent:@""];
  [appMenu addItem:[NSMenuItem separatorItem]];
  [appMenu addItemWithTitle:@"Quit Mist"
                     action:@selector(terminate:)
              keyEquivalent:@"q"];
  appMenuItem.submenu = appMenu;
  [mainMenu addItem:appMenuItem];

  // File menu (enables ⌘N and ⌘S in preferences window)
  NSMenuItem *fileMenuItem = [[NSMenuItem alloc] init];
  NSMenu *fileMenu = [[NSMenu alloc] initWithTitle:@"File"];
  [fileMenu addItemWithTitle:@"New Host…"
                      action:@selector(newDocument:)
               keyEquivalent:@"n"];
  [fileMenu addItemWithTitle:@"Save"
                      action:@selector(saveDocument:)
               keyEquivalent:@"s"];
  fileMenuItem.submenu = fileMenu;
  [mainMenu addItem:fileMenuItem];

  // Edit menu
  NSMenuItem *editMenuItem = [[NSMenuItem alloc] init];
  NSMenu *editMenu = [[NSMenu alloc] initWithTitle:@"Edit"];
  [editMenu addItemWithTitle:@"Undo"
                      action:NSSelectorFromString(@"undo:")
               keyEquivalent:@"z"];
  [editMenu addItemWithTitle:@"Redo"
                      action:NSSelectorFromString(@"redo:")
               keyEquivalent:@"Z"];
  [editMenu addItem:[NSMenuItem separatorItem]];
  [editMenu addItemWithTitle:@"Cut" action:@selector(cut:) keyEquivalent:@"x"];
  [editMenu addItemWithTitle:@"Copy" action:@selector(copy:) keyEquivalent:@"c"];
  [editMenu addItemWithTitle:@"Paste"
                      action:@selector(paste:)
               keyEquivalent:@"v"];
  [editMenu addItemWithTitle:@"Select All"
                      action:@selector(selectAll:)
               keyEquivalent:@"a"];
  editMenuItem.submenu = editMenu;
  [mainMenu addItem:editMenuItem];

  // Window menu (enables Cmd+W)
  NSMenuItem *windowMenuItem = [[NSMenuItem alloc] init];
  NSMenu *windowMenu = [[NSMenu alloc] initWithTitle:@"Window"];
  [windowMenu addItemWithTitle:@"Close Window"
                        action:@selector(performClose:)
                 keyEquivalent:@"w"];
  [windowMenu addItemWithTitle:@"Minimize"
                        action:@selector(performMiniaturize:)
                 keyEquivalent:@"m"];
  windowMenuItem.submenu = windowMenu;
  [mainMenu addItem:windowMenuItem];

  [NSApp setMainMenu:mainMenu];
}

- (void)requestNotificationPermission {
  UNUserNotificationCenter *center =
      [UNUserNotificationCenter currentNotificationCenter];
  center.delegate = self;
  [center requestAuthorizationWithOptions:(UNAuthorizationOptionAlert |
                                           UNAuthorizationOptionSound |
                                           UNAuthorizationOptionBadge)
                        completionHandler:^(BOOL granted,
                                            NSError *_Nullable error) {
                          if (error) {
                            NSLog(@"Notification permission error: %@",
                                  error.localizedDescription);
                          }
                        }];
}

#pragma mark - UNUserNotificationCenterDelegate

- (void)userNotificationCenter:(UNUserNotificationCenter *)center
       willPresentNotification:(UNNotification *)notification
         withCompletionHandler:
             (void (^)(UNNotificationPresentationOptions))completionHandler {
  completionHandler(UNNotificationPresentationOptionBanner |
                    UNNotificationPresentationOptionSound);
}

- (void)applicationWillTerminate:(NSNotification *)notification {
  [[NSNotificationCenter defaultCenter] removeObserver:self];
}

#pragma mark - Status Bar & Popover

- (void)setupStatusBar {
  self.statusItem = [[NSStatusBar systemStatusBar]
      statusItemWithLength:NSSquareStatusItemLength];

  NSStatusBarButton *button = self.statusItem.button;
  button.image = MSTStatusBarCloudImage();
  button.imagePosition = NSImageOnly;
  button.target = self;
  button.action = @selector(statusBarButtonClicked:);
  [button sendActionOn:(NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp)];

  // Drag and drop directly onto menu bar icon
  [button.window registerForDraggedTypes:@[
    NSPasteboardTypeFileURL, NSPasteboardTypePNG, NSPasteboardTypeTIFF
  ]];
  button.window.delegate = (id<NSWindowDelegate>)self;

  // Uploading spinner inside status bar icon
  self.progressIndicator =
      [[NSProgressIndicator alloc] initWithFrame:NSMakeRect(2, 2, 18, 18)];
  self.progressIndicator.style = NSProgressIndicatorStyleSpinning;
  self.progressIndicator.controlSize = NSControlSizeSmall;
  self.progressIndicator.hidden = YES;
  [button addSubview:self.progressIndicator];
}

- (void)setupPopover {
  self.popoverVC = [[MSTPopoverViewController alloc] init];
  self.popover = [[NSPopover alloc] init];
  self.popover.contentViewController = self.popoverVC;
  self.popover.behavior = NSPopoverBehaviorTransient;
  self.popover.animates = YES;
  self.popover.delegate = self;
}

- (void)setupQuickContextMenu {
  self.quickContextMenu = [[NSMenu alloc] init];

  NSMenuItem *clip =
      [[NSMenuItem alloc] initWithTitle:@"Upload from Clipboard"
                                 action:@selector(uploadFromClipboard)
                          keyEquivalent:@""];
  clip.target = self;
  clip.image = MSTMenuSymbol(@"doc.on.clipboard");
  [self.quickContextMenu addItem:clip];

  NSMenuItem *file = [[NSMenuItem alloc] initWithTitle:@"Choose File…"
                                                action:@selector(selectFileToUpload)
                                         keyEquivalent:@""];
  file.target = self;
  file.image = MSTMenuSymbol(@"folder");
  [self.quickContextMenu addItem:file];

  [self.quickContextMenu addItem:[NSMenuItem separatorItem]];

  NSMenuItem *prefs = [[NSMenuItem alloc] initWithTitle:@"Preferences…"
                                                 action:@selector(openPreferences)
                                          keyEquivalent:@","];
  prefs.target = self;
  prefs.image = MSTMenuSymbol(@"gearshape");
  [self.quickContextMenu addItem:prefs];

  NSMenuItem *history = [[NSMenuItem alloc] initWithTitle:@"Upload History"
                                                   action:@selector(showUploadHistory)
                                            keyEquivalent:@""];
  history.target = self;
  history.image = MSTMenuSymbol(@"clock");
  [self.quickContextMenu addItem:history];

  NSMenuItem *updates =
      [[NSMenuItem alloc] initWithTitle:@"Check for Updates…"
                                 action:@selector(checkForUpdates:)
                          keyEquivalent:@""];
  updates.target = self;
  updates.image = MSTMenuSymbol(@"arrow.triangle.2.circlepath");
  [self.quickContextMenu addItem:updates];

  [self.quickContextMenu addItem:[NSMenuItem separatorItem]];

  NSMenuItem *quit = [[NSMenuItem alloc] initWithTitle:@"Quit Mist"
                                                action:@selector(quit)
                                         keyEquivalent:@"q"];
  quit.target = self;
  quit.image = MSTMenuSymbol(@"power");
  [self.quickContextMenu addItem:quit];
}

- (void)statusBarButtonClicked:(id)sender {
  NSEvent *event = [NSApp currentEvent];
  BOOL isRightClick =
      (event.type == NSEventTypeRightMouseUp) ||
      ((event.modifierFlags & NSEventModifierFlagControl) != 0);

  if (isRightClick) {
    [self closePopover];
    NSStatusBarButton *btn = self.statusItem.button;
    [self.quickContextMenu
        popUpMenuPositioningItem:nil
                      atLocation:NSMakePoint(0, btn.bounds.size.height + 4)
                          inView:btn];
    return;
  }

  if (self.popover.isShown) {
    [self closePopover];
  } else {
    [self openPopover];
  }
}

- (void)openPopover {
  NSStatusBarButton *button = self.statusItem.button;
  if (!button) {
    return;
  }
  [self.popoverVC reloadAll];
  [self.popover showRelativeToRect:button.bounds
                            ofView:button
                     preferredEdge:NSRectEdgeMinY];
  [self.popover.contentViewController.view.window makeKeyWindow];
}

- (void)closePopover {
  if (self.popover.isShown) {
    [self.popover performClose:nil];
  }
}

- (void)reportStatus:(NSString *)message isError:(BOOL)isError {
  self.lastStatusMessage = message;
  self.lastStatusIsError = isError;
  [self.popoverVC showTransientStatus:message isError:isError];
}

#pragma mark - Notifications

- (void)registerNotifications {
  [[NSNotificationCenter defaultCenter]
      addObserver:self
         selector:@selector(uploadDidStart:)
             name:MSTUploadDidStartNotification
           object:nil];

  [[NSNotificationCenter defaultCenter]
      addObserver:self
         selector:@selector(uploadDidFinish:)
             name:MSTUploadDidFinishNotification
           object:nil];

  [[NSNotificationCenter defaultCenter]
      addObserver:self
         selector:@selector(uploadDidFail:)
             name:MSTUploadDidFailNotification
           object:nil];
}

- (void)uploadDidStart:(NSNotification *)notification {
  dispatch_async(dispatch_get_main_queue(), ^{
    self.isUploading = YES;
    self.statusItem.button.image = nil;
    self.progressIndicator.hidden = NO;
    [self.progressIndicator startAnimation:nil];
    [self.popoverVC setUploading:YES statusMessage:@"Uploading…"];
  });
}

- (void)uploadDidFinish:(NSNotification *)notification {
  dispatch_async(dispatch_get_main_queue(), ^{
    self.isUploading = NO;
    [self.progressIndicator stopAnimation:nil];
    self.progressIndicator.hidden = YES;
    self.statusItem.button.image = MSTStatusBarCloudImage();

    NSString *url = notification.userInfo[@"url"];
    NSString *filename = notification.userInfo[@"filename"];
    NSNumber *fileSize = notification.userInfo[@"fileSize"];
    MSTS3HostConfig *hostConfig = notification.userInfo[@"config"];
    NSData *originalData = notification.userInfo[@"data"];

    if (url && hostConfig) {
      NSData *thumbnailData = [self generateThumbnailFromData:originalData
                                                     filename:filename];
      [[MSTUploadHistoryManager sharedManager]
          addHistoryItemWithFilename:filename ?: @"Unknown"
                                 url:url
                          hostConfig:hostConfig
                            fileSize:fileSize.unsignedIntegerValue
                            mimeType:nil
                       thumbnailData:thumbnailData];
    }

    [self.popoverVC setUploading:NO statusMessage:nil];

    if (self.batchUploadURLs == nil) {
      if (url) {
        NSString *formattedURL = [[MSTConfigManager sharedManager] formatURL:url];
        [self copyToClipboard:formattedURL];
        [self showNotificationWithTitle:@"Upload Successful" message:url];
        [self reportStatus:@"Uploaded and copied to clipboard" isError:NO];
      }
    } else {
      [self.popoverVC
           setUploading:YES
          statusMessage:[NSString
                            stringWithFormat:@"Uploading %ld/%ld files…",
                                             (long)self.batchUploadCompleted,
                                             (long)self.batchUploadTotal]];
    }
  });
}

- (void)uploadDidFail:(NSNotification *)notification {
  dispatch_async(dispatch_get_main_queue(), ^{
    self.isUploading = NO;
    [self.progressIndicator stopAnimation:nil];
    self.progressIndicator.hidden = YES;
    self.statusItem.button.image = MSTStatusBarCloudImage();
    [self.popoverVC setUploading:NO statusMessage:nil];

    NSError *error = notification.userInfo[@"error"];
    if (self.batchUploadURLs == nil) {
      NSString *msg = error.localizedDescription ?: @"Unknown error";
      [self showNotificationWithTitle:@"Upload Failed" message:msg];
      [self reportStatus:[NSString stringWithFormat:@"Upload failed: %@", msg]
                 isError:YES];
    }
  });
}

#pragma mark - Actions

- (void)openPreferences {
  [[MSTPreferencesWindowController sharedController] showWindow];
}

- (void)openAbout {
  [[MSTPreferencesWindowController sharedController] showAbout];
}

- (void)showUploadHistory {
  [[MSTPreferencesWindowController sharedController] showHistory];
}

- (void)checkForUpdates:(id)sender {
  [self.updaterController checkForUpdates:sender];
}

- (void)uploadFromClipboard {
  NSPasteboard *pasteboard = [NSPasteboard generalPasteboard];

  NSData *imageData = nil;
  NSString *filename = nil;

  if ([pasteboard
          canReadItemWithDataConformingToTypes:@[ NSPasteboardTypePNG ]]) {
    imageData = [pasteboard dataForType:NSPasteboardTypePNG];
    filename = [NSString
        stringWithFormat:@"clipboard_%ld.png",
                         (long)[[NSDate date] timeIntervalSince1970]];
  } else if ([pasteboard canReadItemWithDataConformingToTypes:@[
               NSPasteboardTypeTIFF
             ]]) {
    NSData *tiffData = [pasteboard dataForType:NSPasteboardTypeTIFF];
    NSBitmapImageRep *imageRep = [NSBitmapImageRep imageRepWithData:tiffData];
    imageData = [imageRep representationUsingType:NSBitmapImageFileTypePNG
                                       properties:@{}];
    filename = [NSString
        stringWithFormat:@"clipboard_%ld.png",
                         (long)[[NSDate date] timeIntervalSince1970]];
  } else if ([pasteboard canReadItemWithDataConformingToTypes:@[
               NSPasteboardTypeFileURL
             ]]) {
    NSArray *urls = [pasteboard
        readObjectsForClasses:@[ [NSURL class] ]
                      options:@{NSPasteboardURLReadingFileURLsOnlyKey : @YES}];
    if (urls.count > 0) {
      [self uploadFileAtURL:urls.firstObject];
      return;
    }
  }

  if (imageData && filename) {
    [self uploadData:imageData filename:filename];
  } else {
    [self showNotificationWithTitle:@"Clipboard Empty"
                            message:@"No image or file found in clipboard"];
    [self reportStatus:@"No image or file in clipboard" isError:YES];
  }
}

- (void)selectFileToUpload {
  NSOpenPanel *panel = [NSOpenPanel openPanel];
  panel.allowsMultipleSelection = YES;
  panel.canChooseDirectories = NO;
  panel.canChooseFiles = YES;
  panel.allowedContentTypes = @[
    [UTType typeWithIdentifier:@"public.image"],
    [UTType typeWithIdentifier:@"public.movie"],
    [UTType typeWithIdentifier:@"public.data"]
  ];

  [NSApp activateIgnoringOtherApps:YES];
  [panel beginWithCompletionHandler:^(NSModalResponse result) {
    if (result == NSModalResponseOK && panel.URLs.count > 0) {
      if (panel.URLs.count == 1) {
        [self uploadFileAtURL:panel.URLs.firstObject];
      } else {
        NSMutableArray<NSString *> *paths = [NSMutableArray array];
        for (NSURL *u in panel.URLs) {
          if (u.path) {
            [paths addObject:u.path];
          }
        }
        [self uploadFilesAtPaths:paths];
      }
    }
  }];
}

- (void)quit {
  [[NSApplication sharedApplication] terminate:nil];
}

#pragma mark - Upload Helpers

- (void)uploadFileAtURL:(NSURL *)url {
  MSTS3HostConfig *config = [MSTConfigManager sharedManager].defaultHost;
  if (!config) {
    [self showNotificationWithTitle:@"No Host"
                            message:@"Please configure a host first"];
    [self reportStatus:@"No host configured" isError:YES];
    return;
  }

  [[MSTS3Uploader sharedUploader]
      uploadFileAtURL:url
           withConfig:config
             progress:nil
           completion:^(NSString *resultURL, NSError *error){
           }];
}

- (void)uploadData:(NSData *)data filename:(NSString *)filename {
  MSTS3HostConfig *config = [MSTConfigManager sharedManager].defaultHost;
  if (!config) {
    [self showNotificationWithTitle:@"No Host"
                            message:@"Please configure a host first"];
    [self reportStatus:@"No host configured" isError:YES];
    return;
  }

  [[MSTS3Uploader sharedUploader]
      uploadData:data
        filename:filename
      withConfig:config
        progress:nil
      completion:^(NSString *resultURL, NSError *error){
      }];
}

#pragma mark - Utilities

- (nullable NSData *)generateThumbnailFromData:(NSData *)data
                                      filename:(NSString *)filename {
  if (!data || data.length == 0) {
    return nil;
  }

  NSString *ext = filename.pathExtension.lowercaseString;
  NSSet *imageExtensions = [NSSet setWithObjects:@"png", @"jpg", @"jpeg", @"gif",
                                                 @"bmp", @"tiff", @"webp",
                                                 @"heic", nil];
  if (![imageExtensions containsObject:ext]) {
    return nil;
  }

  NSImage *image = [[NSImage alloc] initWithData:data];
  if (!image) {
    return nil;
  }

  // Generate crisp Retina thumbnail (max 96x96)
  CGFloat maxSize = 96.0;
  NSSize originalSize = image.size;
  if (originalSize.width == 0 || originalSize.height == 0) {
    return nil;
  }

  CGFloat scale =
      MIN(maxSize / originalSize.width, maxSize / originalSize.height);
  if (scale >= 1.0) {
    scale = 1.0;
  }

  NSSize thumbnailSize =
      NSMakeSize(originalSize.width * scale, originalSize.height * scale);

  NSImage *thumbnail = [[NSImage alloc] initWithSize:thumbnailSize];
  [thumbnail lockFocus];
  [[NSGraphicsContext currentContext]
      setImageInterpolation:NSImageInterpolationHigh];
  [image drawInRect:NSMakeRect(0, 0, thumbnailSize.width, thumbnailSize.height)
           fromRect:NSZeroRect
          operation:NSCompositingOperationSourceOver
           fraction:1.0];
  [thumbnail unlockFocus];

  NSBitmapImageRep *rep =
      [[NSBitmapImageRep alloc] initWithData:[thumbnail TIFFRepresentation]];
  return [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
}

- (void)copyToClipboard:(NSString *)string {
  NSPasteboard *pasteboard = [NSPasteboard generalPasteboard];
  [pasteboard clearContents];
  [pasteboard setString:string forType:NSPasteboardTypeString];
}

- (void)showNotificationWithTitle:(NSString *)title
                          message:(NSString *)message {
  UNMutableNotificationContent *content =
      [[UNMutableNotificationContent alloc] init];
  content.title = title;
  content.body = message;
  content.sound = [UNNotificationSound defaultSound];

  UNNotificationRequest *request =
      [UNNotificationRequest requestWithIdentifier:[[NSUUID UUID] UUIDString]
                                           content:content
                                           trigger:nil];

  [[UNUserNotificationCenter currentNotificationCenter]
      addNotificationRequest:request
       withCompletionHandler:nil];
}

#pragma mark - Drag and Drop on Status Bar Icon

- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)sender {
  return NSDragOperationCopy;
}

- (BOOL)performDragOperation:(id<NSDraggingInfo>)sender {
  NSPasteboard *pasteboard = sender.draggingPasteboard;

  NSArray *urls = [pasteboard
      readObjectsForClasses:@[ [NSURL class] ]
                    options:@{NSPasteboardURLReadingFileURLsOnlyKey : @YES}];

  if (urls.count == 1) {
    [self uploadFileAtURL:urls.firstObject];
    return YES;
  } else if (urls.count > 1) {
    NSMutableArray<NSString *> *paths = [NSMutableArray array];
    for (NSURL *u in urls) {
      if (u.path) {
        [paths addObject:u.path];
      }
    }
    [self uploadFilesAtPaths:paths];
    return YES;
  }

  return NO;
}

#pragma mark - Finder Extension

- (BOOL)isFinderExtensionEnabled {
  NSTask *task = [[NSTask alloc] init];
  task.executableURL = [NSURL fileURLWithPath:@"/usr/bin/pluginkit"];
  task.arguments = @[ @"-m", @"-i", @"nz.owo.Mist.MistFinder" ];
  NSPipe *pipe = [NSPipe pipe];
  task.standardOutput = pipe;
  task.standardError = [NSPipe pipe];

  NSError *error = nil;
  if (![task launchAndReturnError:&error]) {
    return NO;
  }
  [task waitUntilExit];

  NSData *data = [pipe.fileHandleForReading readDataToEndOfFile];
  NSString *output = [[NSString alloc] initWithData:data
                                           encoding:NSUTF8StringEncoding];
  return [[output stringByTrimmingCharactersInSet:
                      [NSCharacterSet whitespaceAndNewlineCharacterSet]]
      hasPrefix:@"+"];
}

- (void)openFinderExtensionSettings {
  [FIFinderSyncController showExtensionManagementInterface];
}

- (void)promptToEnableFinderExtensionIfNeeded {
  if ([self isFinderExtensionEnabled]) {
    return;
  }

  NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
  static NSString *const kPromptShownKey = @"Mist_FinderExtensionPromptShown";
  if ([defaults boolForKey:kPromptShownKey]) {
    return;
  }
  [defaults setBool:YES forKey:kPromptShownKey];

  NSAlert *alert = [[NSAlert alloc] init];
  alert.messageText = @"Enable the Finder Extension";
  alert.informativeText =
      @"Mist can add \"Upload via Mist\" to Finder's right-click menu. "
      @"To enable it, turn on MistFinder in System Settings > Extensions.\n\n"
      @"You can also enable it later in Preferences > General.";
  [alert addButtonWithTitle:@"Open System Settings"];
  [alert addButtonWithTitle:@"Later"];

  [NSApp activateIgnoringOtherApps:YES];
  if ([alert runModal] == NSAlertFirstButtonReturn) {
    [self openFinderExtensionSettings];
  }
}

@end
