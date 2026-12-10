//
//  MSTAppDelegate.h
//  Mist
//
//  Created by Vincent Yang on 12/13/25.
//

#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@interface MSTAppDelegate : NSObject <NSApplicationDelegate>

@property (nonatomic, strong, readonly) NSStatusItem *statusItem;
@property (nonatomic, assign, readonly) BOOL isUploading;
@property (nonatomic, copy, readonly, nullable) NSString *lastStatusMessage;
@property (nonatomic, assign, readonly) BOOL lastStatusIsError;

+ (MSTAppDelegate *)shared;

- (void)openPreferences;
- (void)showUploadHistory;
- (void)uploadFromClipboard;
- (void)selectFileToUpload;
- (void)uploadFileAtURL:(NSURL *)url;
- (void)uploadData:(NSData *)data filename:(NSString *)filename;
- (void)uploadFilesAtPaths:(NSArray<NSString *> *)paths;
- (void)checkForUpdates:(nullable id)sender;
- (void)openFinderExtensionSettings;
- (BOOL)isFinderExtensionEnabled;
- (void)closePopover;

@end

NS_ASSUME_NONNULL_END
