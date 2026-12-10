//
//  MSTPopoverViewController.h
//  Mist
//
//  Menu bar popover for dropping files, quick uploads, host/format switching,
//  and one-click copying of recent uploads.
//

#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@interface MSTPopoverViewController : NSViewController

- (void)reloadAll;
- (void)setUploading:(BOOL)uploading statusMessage:(nullable NSString *)message;
- (void)showTransientStatus:(NSString *)message isError:(BOOL)isError;

@end

NS_ASSUME_NONNULL_END
