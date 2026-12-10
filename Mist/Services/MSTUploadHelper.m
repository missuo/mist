//
//  MSTUploadHelper.m
//  Mist
//
//  Created by Factory Droid.
//

#import "MSTUploadHelper.h"
#import "MSTConfigManager.h"
#import "MSTConstants.h"
#import "MSTS3HostConfig.h"
#import "MSTS3Uploader.h"
#import <AppKit/AppKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

NSErrorDomain const MSTUploadHelperErrorDomain = @"MistUploadHelperError";

@implementation MSTUploadHelper

+ (void)uploadFileAtURL:(NSURL *)url
              completion:(MSTUploadHelperCompletion)completion {
  MSTS3HostConfig *config = [MSTConfigManager sharedManager].defaultHost;
  if (!config) {
    [self dispatchCompletion:completion
                   urlString:nil
                       error:[self missingHostError]];
    return;
  }

  [[MSTS3Uploader sharedUploader] uploadFileAtURL:url
                                       withConfig:config
                                         progress:nil
                                       completion:^(NSString *resultURL,
                                                    NSError *error) {
                                         [self dispatchCompletion:completion
                                                        urlString:resultURL
                                                            error:error];
                                       }];
}

+ (void)uploadData:(NSData *)data
            filename:(NSString *)filename
           completion:(MSTUploadHelperCompletion)completion {
  MSTS3HostConfig *config = [MSTConfigManager sharedManager].defaultHost;
  if (!config) {
    [self dispatchCompletion:completion
                   urlString:nil
                       error:[self missingHostError]];
    return;
  }

  [[MSTS3Uploader sharedUploader] uploadData:data
                                    filename:filename
                                  withConfig:config
                                    progress:nil
                                  completion:^(NSString *resultURL,
                                               NSError *error) {
                                    [self dispatchCompletion:completion
                                                   urlString:resultURL
                                                       error:error];
                                  }];
}

+ (void)uploadFromClipboardWithCompletion:
    (MSTUploadHelperCompletion)completion {
  NSData *imageData = nil;
  NSString *filename = nil;
  NSURL *fileURL = nil;
  if (![self readClipboardData:&imageData filename:&filename fileURL:&fileURL]) {
    [self dispatchCompletion:completion
                   urlString:nil
                       error:[self emptyClipboardError]];
    return;
  }

  if (fileURL) {
    [self uploadFileAtURL:fileURL completion:completion];
  } else {
    [self uploadData:imageData filename:filename completion:completion];
  }
}

+ (BOOL)readClipboardData:(NSData **)data
                 filename:(NSString **)filename
                  fileURL:(NSURL **)fileURL {
  *data = nil;
  *filename = nil;
  *fileURL = nil;

  NSPasteboard *pasteboard = [NSPasteboard generalPasteboard];

  if ([pasteboard
          canReadItemWithDataConformingToTypes:@[ NSPasteboardTypePNG ]]) {
    *data = [pasteboard dataForType:NSPasteboardTypePNG];
  } else if ([pasteboard canReadItemWithDataConformingToTypes:@[
               NSPasteboardTypeTIFF
             ]]) {
    NSData *tiffData = [pasteboard dataForType:NSPasteboardTypeTIFF];
    NSBitmapImageRep *imageRep = [NSBitmapImageRep imageRepWithData:tiffData];
    *data = [imageRep representationUsingType:NSBitmapImageFileTypePNG
                                   properties:@{}];
  } else if ([pasteboard canReadItemWithDataConformingToTypes:@[
               NSPasteboardTypeFileURL
             ]]) {
    NSArray *urls = [pasteboard
        readObjectsForClasses:@[ [NSURL class] ]
                      options:@{NSPasteboardURLReadingFileURLsOnlyKey : @YES}];
    *fileURL = urls.firstObject;
    return *fileURL != nil;
  }

  if (!*data) {
    return NO;
  }
  *filename = [self defaultClipboardFilename];
  return YES;
}

+ (NSError *)missingHostError {
  NSDictionary *userInfo =
      @{NSLocalizedDescriptionKey : @"Please configure a host first."};
  return [NSError errorWithDomain:MSTUploadHelperErrorDomain
                             code:MSTUploadHelperErrorNoHost
                         userInfo:userInfo];
}

+ (NSError *)emptyClipboardError {
  NSDictionary *userInfo = @{NSLocalizedDescriptionKey : @"Clipboard is empty."};
  return [NSError errorWithDomain:MSTUploadHelperErrorDomain
                             code:MSTUploadHelperErrorEmptyClipboard
                         userInfo:userInfo];
}

#pragma mark - Helpers

+ (NSString *)defaultClipboardFilename {
  return [NSString stringWithFormat:@"clipboard_%ld.png",
                                    (long)[[NSDate date] timeIntervalSince1970]];
}

+ (void)dispatchCompletion:(MSTUploadHelperCompletion)completion
                 urlString:(NSString *_Nullable)url
                     error:(NSError *_Nullable)error {
  if (!completion) {
    return;
  }
  dispatch_async(dispatch_get_main_queue(), ^{
    completion(url, error);
  });
}

@end
