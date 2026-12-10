//
//  MSTUploadRunner.m
//  Mist
//

#import "MSTUploadRunner.h"
#import "MSTConfigManager.h"
#import "MSTImageProcessor.h"
#import "MSTS3HostConfig.h"
#import "MSTS3Region.h"
#import "MSTS3Uploader.h"
#import "MSTUploadHelper.h"
#import "MSTUploadHistoryItem.h"
#import "MSTUploadHistoryManager.h"
#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <mach-o/dyld.h>

NSErrorDomain const MSTUploadRunnerErrorDomain = @"MistUploadRunnerError";

static const CGFloat kThumbnailMaxPixelSize = 64.0;

static NSError *MSTRunnerError(NSString *message) {
  return [NSError errorWithDomain:MSTUploadRunnerErrorDomain
                             code:1
                         userInfo:@{NSLocalizedDescriptionKey : message}];
}

#pragma mark - MSTUploadResult

@interface MSTUploadResult ()
@property(nonatomic, copy, readwrite) NSString *source;
@property(nonatomic, copy, readwrite, nullable) NSString *url;
@property(nonatomic, strong, readwrite, nullable) NSError *error;
@property(nonatomic, strong, readwrite) MSTS3HostConfig *host;
@end

@implementation MSTUploadResult

- (NSDictionary *)JSONObjectWithFormat:(MSTOutputFormat)format {
  NSMutableDictionary *object = [NSMutableDictionary dictionary];
  object[@"source"] = self.source;
  object[@"host"] = self.host.name ?: @"";
  if (self.url) {
    object[@"url"] = self.url;
    object[@"formatted"] = [MSTUploadRunner formatURL:self.url format:format];
  } else {
    object[@"error"] = self.error.localizedDescription ?: @"Upload failed.";
  }
  return object;
}

@end

#pragma mark - MSTUploadRunner

@implementation MSTUploadRunner

+ (void)reloadConfiguration {
  [[MSTConfigManager sharedManager] loadConfigs];
  [[MSTUploadHistoryManager sharedManager] loadHistory];
}

+ (MSTS3HostConfig *)hostMatching:(NSString *)query error:(NSError **)error {
  MSTConfigManager *manager = [MSTConfigManager sharedManager];

  if (query.length == 0) {
    MSTS3HostConfig *host = manager.defaultHost ?: manager.hostConfigs.firstObject;
    if (!host && error) {
      *error = MSTRunnerError(@"No host is configured. Add one in Mist's settings.");
    }
    return host;
  }

  MSTS3HostConfig *byIdentifier = [manager hostConfigWithIdentifier:query];
  if (byIdentifier) {
    return byIdentifier;
  }

  NSMutableArray<MSTS3HostConfig *> *matches = [NSMutableArray array];
  for (MSTS3HostConfig *host in manager.hostConfigs) {
    if ([host.name caseInsensitiveCompare:query] == NSOrderedSame) {
      [matches addObject:host];
    }
  }
  if (matches.count == 1) {
    return matches.firstObject;
  }

  if (error) {
    NSString *message;
    if (matches.count == 0) {
      NSArray<NSString *> *names = [manager.hostConfigs valueForKey:@"name"];
      message = names.count == 0
          ? @"No host is configured. Add one in Mist's settings."
          : [NSString stringWithFormat:@"No host named \"%@\". Hosts: %@.", query,
                                       [names componentsJoinedByString:@", "]];
    } else {
      message = [NSString stringWithFormat:@"More than one host is named \"%@\"; pass its id instead.", query];
    }
    *error = MSTRunnerError(message);
  }
  return nil;
}

#pragma mark Formats

+ (BOOL)parseFormat:(NSString *)name format:(MSTOutputFormat *)format {
  NSDictionary<NSString *, NSNumber *> *formats = @{
    @"url" : @(MSTOutputFormatURL),
    @"markdown" : @(MSTOutputFormatMarkdown),
    @"md" : @(MSTOutputFormatMarkdown),
    @"html" : @(MSTOutputFormatHTML),
    @"ubb" : @(MSTOutputFormatUBB),
  };
  NSNumber *value = formats[name.lowercaseString];
  if (!value) {
    return NO;
  }
  *format = value.integerValue;
  return YES;
}

+ (NSString *)nameForFormat:(MSTOutputFormat)format {
  switch (format) {
  case MSTOutputFormatMarkdown:
    return @"markdown";
  case MSTOutputFormatHTML:
    return @"html";
  case MSTOutputFormatUBB:
    return @"ubb";
  case MSTOutputFormatURL:
  default:
    return @"url";
  }
}

// Matches -[MSTConfigManager formatURL:], which applies the app's saved
// format; here the caller chooses.
+ (NSString *)formatURL:(NSString *)url format:(MSTOutputFormat)format {
  switch (format) {
  case MSTOutputFormatMarkdown:
    return [NSString stringWithFormat:@"![image](%@)", url];
  case MSTOutputFormatHTML:
    return [NSString stringWithFormat:@"<img src=\"%@\" />", url];
  case MSTOutputFormatUBB:
    return [NSString stringWithFormat:@"[img]%@[/img]", url];
  case MSTOutputFormatURL:
  default:
    return url;
  }
}

#pragma mark Uploads

+ (void)uploadFileAtPath:(NSString *)path
                    host:(MSTS3HostConfig *)host
              completion:(MSTUploadResultBlock)completion {
  NSString *fullPath = path.stringByExpandingTildeInPath;
  if (!fullPath.isAbsolutePath) {
    fullPath = [[NSFileManager defaultManager].currentDirectoryPath
        stringByAppendingPathComponent:fullPath];
  }
  fullPath = fullPath.stringByStandardizingPath;

  BOOL isDirectory = NO;
  if (![[NSFileManager defaultManager] fileExistsAtPath:fullPath isDirectory:&isDirectory]) {
    [self finishWithSource:path host:host url:nil
                     error:MSTRunnerError(@"No such file.") completion:completion];
    return;
  }
  if (isDirectory) {
    [self finishWithSource:path host:host url:nil
                     error:MSTRunnerError(@"Is a directory.") completion:completion];
    return;
  }

  NSURL *fileURL = [NSURL fileURLWithPath:fullPath];
  [[MSTS3Uploader sharedUploader] uploadFileAtURL:fileURL
                                       withConfig:host
                                         progress:nil
                                       completion:^(NSString *url, NSError *error) {
    if (url) {
      NSDictionary *attributes =
          [[NSFileManager defaultManager] attributesOfItemAtPath:fullPath error:nil];
      CGImageSourceRef imageSource =
          CGImageSourceCreateWithURL((__bridge CFURLRef)fileURL, NULL);
      [self recordUploadOfFilename:fullPath.lastPathComponent
                               url:url
                              host:host
                          fileSize:(NSUInteger)attributes.fileSize
                       imageSource:imageSource];
      if (imageSource) {
        CFRelease(imageSource);
      }
    }
    [self finishWithSource:path host:host url:url error:error completion:completion];
  }];
}

+ (void)uploadData:(NSData *)data
          filename:(NSString *)filename
            source:(NSString *)source
              host:(MSTS3HostConfig *)host
        completion:(MSTUploadResultBlock)completion {
  if (data.length == 0) {
    [self finishWithSource:source host:host url:nil
                     error:MSTRunnerError(@"Nothing to upload: the content is empty.")
                completion:completion];
    return;
  }

  // Files get this inside MSTS3Uploader; raw data has to be processed here.
  NSData *processed = [MSTImageProcessor processImageDataIfNeeded:data filename:filename];
  [[MSTS3Uploader sharedUploader] uploadData:processed
                                    filename:filename
                                  withConfig:host
                                    progress:nil
                                  completion:^(NSString *url, NSError *error) {
    if (url) {
      CGImageSourceRef imageSource =
          CGImageSourceCreateWithData((__bridge CFDataRef)processed, NULL);
      [self recordUploadOfFilename:filename
                               url:url
                              host:host
                          fileSize:processed.length
                       imageSource:imageSource];
      if (imageSource) {
        CFRelease(imageSource);
      }
    }
    [self finishWithSource:source host:host url:url error:error completion:completion];
  }];
}

+ (void)uploadClipboardToHost:(MSTS3HostConfig *)host
                   completion:(MSTUploadResultBlock)completion {
  NSData *data = nil;
  NSString *filename = nil;
  NSURL *fileURL = nil;
  if (![MSTUploadHelper readClipboardData:&data filename:&filename fileURL:&fileURL]) {
    [self finishWithSource:@"clipboard" host:host url:nil
                     error:MSTRunnerError(@"The clipboard holds no image or file.")
                completion:completion];
    return;
  }

  if (fileURL) {
    [self uploadFileAtPath:fileURL.path host:host completion:completion];
  } else {
    [self uploadData:data filename:filename source:@"clipboard" host:host completion:completion];
  }
}

+ (void)finishWithSource:(NSString *)source
                    host:(MSTS3HostConfig *)host
                     url:(NSString *)url
                   error:(NSError *)error
              completion:(MSTUploadResultBlock)completion {
  MSTUploadResult *result = [[MSTUploadResult alloc] init];
  result.source = source;
  result.host = host;
  result.url = url;
  result.error = url ? nil : (error ?: MSTRunnerError(@"Upload failed."));
  dispatch_async(dispatch_get_main_queue(), ^{
    completion(result);
  });
}

#pragma mark History

+ (void)recordUploadOfFilename:(NSString *)filename
                           url:(NSString *)url
                          host:(MSTS3HostConfig *)host
                      fileSize:(NSUInteger)fileSize
                   imageSource:(CGImageSourceRef)imageSource {
  NSData *thumbnail = nil;
  if (imageSource && [MSTImageProcessor isImageFile:filename]) {
    thumbnail = [self thumbnailFromImageSource:imageSource];
  }
  [[MSTUploadHistoryManager sharedManager] addHistoryItemWithFilename:filename
                                                                  url:url
                                                           hostConfig:host
                                                             fileSize:fileSize
                                                             mimeType:nil
                                                        thumbnailData:thumbnail];
}

// The same 64-pixel PNG thumbnail the app stores, made with ImageIO so it
// needs no window server.
+ (NSData *)thumbnailFromImageSource:(CGImageSourceRef)imageSource {
  NSDictionary *options = @{
    (__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways : @YES,
    (__bridge NSString *)kCGImageSourceCreateThumbnailWithTransform : @YES,
    (__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize : @(kThumbnailMaxPixelSize),
  };
  CGImageRef image = CGImageSourceCreateThumbnailAtIndex(
      imageSource, 0, (__bridge CFDictionaryRef)options);
  if (!image) {
    return nil;
  }

  NSMutableData *png = [NSMutableData data];
  CGImageDestinationRef destination = CGImageDestinationCreateWithData(
      (__bridge CFMutableDataRef)png, (__bridge CFStringRef)UTTypePNG.identifier, 1, NULL);
  BOOL written = NO;
  if (destination) {
    CGImageDestinationAddImage(destination, image, NULL);
    written = CGImageDestinationFinalize(destination);
    CFRelease(destination);
  }
  CGImageRelease(image);
  return written ? png : nil;
}

#pragma mark JSON

+ (NSDictionary *)JSONObjectForHost:(MSTS3HostConfig *)host {
  MSTS3HostConfig *defaultHost = [MSTConfigManager sharedManager].defaultHost;
  NSMutableDictionary *object = [NSMutableDictionary dictionary];
  object[@"id"] = host.identifier;
  object[@"name"] = host.name ?: @"";
  object[@"provider"] = [MSTS3Region displayNameForProvider:host.providerType] ?: @"";
  object[@"default"] = @([host.identifier isEqualToString:defaultHost.identifier]);
  if (host.providerType != MSTS3ProviderTypeSEE) {
    object[@"bucket"] = host.bucket ?: @"";
    object[@"endpoint"] = host.computedEndpoint ?: @"";
  }
  if (host.urlPrefix.length > 0) {
    object[@"url_prefix"] = host.urlPrefix;
  }
  return object;
}

+ (NSDictionary *)JSONObjectForHistoryItem:(MSTUploadHistoryItem *)item {
  return @{
    @"id" : item.identifier,
    @"filename" : item.filename ?: @"",
    @"url" : item.url ?: @"",
    @"host" : item.hostName ?: @"",
    @"size" : @(item.fileSize),
    @"uploaded_at" : item.uploadDate ? [self ISO8601StringFromDate:item.uploadDate] : @"",
  };
}

+ (NSString *)ISO8601StringFromDate:(NSDate *)date {
  static NSISO8601DateFormatter *formatter;
  static dispatch_once_t onceToken;
  dispatch_once(&onceToken, ^{
    formatter = [[NSISO8601DateFormatter alloc] init];
    formatter.timeZone = [NSTimeZone localTimeZone];
  });
  return [formatter stringFromDate:date];
}

+ (NSString *)version {
  NSString *key = @"CFBundleShortVersionString";
  NSString *version = [[NSBundle mainBundle] objectForInfoDictionaryKey:key];
  if (version) {
    return version;
  }

  // Run through a symlink (such as Homebrew's `mist`), the main bundle is
  // the symlink's folder; find the app from the executable's real path,
  // Mist.app/Contents/MacOS/Mist.
  uint32_t size = 0;
  _NSGetExecutablePath(NULL, &size);
  char path[size];
  char resolved[PATH_MAX];
  if (_NSGetExecutablePath(path, &size) == 0 && realpath(path, resolved)) {
    NSURL *appURL = [NSURL fileURLWithPath:@(resolved)];
    for (int i = 0; i < 3; i++) {
      appURL = appURL.URLByDeletingLastPathComponent;
    }
    version = [[NSBundle bundleWithURL:appURL] objectForInfoDictionaryKey:key];
  }
  return version ?: @"unknown";
}

@end
