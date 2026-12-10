//
//  MSTUploadRunner.h
//  Mist
//
//  Upload plumbing shared by the `mist` command-line interface and the MCP
//  server: host lookup, uploads to a chosen host, history recording and URL
//  formatting. Neither depends on the menu bar app being running; both read
//  the same configuration the app writes.
//

#import <Foundation/Foundation.h>
#import "MSTConstants.h"

@class MSTS3HostConfig;
@class MSTUploadHistoryItem;

NS_ASSUME_NONNULL_BEGIN

extern NSErrorDomain const MSTUploadRunnerErrorDomain;

/// The outcome of uploading one item.
@interface MSTUploadResult : NSObject

/// What was asked for: a file path, "-" for standard input, "clipboard", or
/// the filename of uploaded content.
@property(nonatomic, copy, readonly) NSString *source;
@property(nonatomic, copy, readonly, nullable) NSString *url;
@property(nonatomic, strong, readonly, nullable) NSError *error;
@property(nonatomic, strong, readonly) MSTS3HostConfig *host;

/// A JSON-ready dictionary: source, host, and url plus formatted, or error.
- (NSDictionary *)JSONObjectWithFormat:(MSTOutputFormat)format;

@end

typedef void (^MSTUploadResultBlock)(MSTUploadResult *result);

@interface MSTUploadRunner : NSObject

/// Rereads the configuration and history the app may have changed since this
/// process loaded them.
+ (void)reloadConfiguration;

/// The host whose identifier or name (case-insensitively) is `query`, or the
/// default host when `query` is nil or empty.
+ (nullable MSTS3HostConfig *)hostMatching:(nullable NSString *)query
                                     error:(NSError **)error;

/// Parses url, markdown, html or ubb.
+ (BOOL)parseFormat:(NSString *)name format:(MSTOutputFormat *)format;
+ (NSString *)nameForFormat:(MSTOutputFormat)format;
+ (NSString *)formatURL:(NSString *)url format:(MSTOutputFormat)format;

/// Each upload calls `completion` exactly once, on the main queue, and
/// records a successful upload in the shared history. The main queue must be
/// serviced (a run loop or dispatch_main) for uploads to progress.
+ (void)uploadFileAtPath:(NSString *)path
                    host:(MSTS3HostConfig *)host
              completion:(MSTUploadResultBlock)completion;

+ (void)uploadData:(NSData *)data
          filename:(NSString *)filename
            source:(NSString *)source
              host:(MSTS3HostConfig *)host
        completion:(MSTUploadResultBlock)completion;

+ (void)uploadClipboardToHost:(MSTS3HostConfig *)host
                   completion:(MSTUploadResultBlock)completion;

+ (NSDictionary *)JSONObjectForHost:(MSTS3HostConfig *)host;
+ (NSDictionary *)JSONObjectForHistoryItem:(MSTUploadHistoryItem *)item;
+ (NSString *)ISO8601StringFromDate:(NSDate *)date;

+ (NSString *)version;

@end

NS_ASSUME_NONNULL_END
