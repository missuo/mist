//
//  MSTMCPServer.m
//  Mist
//

#import "MSTMCPServer.h"
#import "MSTConfigManager.h"
#import "MSTS3HostConfig.h"
#import "MSTUploadHistoryItem.h"
#import "MSTUploadHistoryManager.h"
#import "MSTUploadRunner.h"

static NSString *const kLatestProtocolVersion = @"2025-06-18";

// JSON-RPC error codes.
static const NSInteger kParseError = -32700;
static const NSInteger kInvalidRequest = -32600;
static const NSInteger kMethodNotFound = -32601;
static const NSInteger kInvalidParams = -32602;

static const NSInteger kDefaultHistoryLimit = 20;

#pragma mark - Transport

/// Writes one message. Every write happens on the main queue, so messages
/// never interleave.
static void MSTSendMessage(NSDictionary *message) {
  NSError *error = nil;
  NSData *data = [NSJSONSerialization dataWithJSONObject:message
                                                 options:NSJSONWritingWithoutEscapingSlashes
                                                   error:&error];
  if (!data) {
    NSLog(@"[MCP] Could not encode a message: %@", error);
    return;
  }
  fwrite(data.bytes, 1, data.length, stdout);
  fputc('\n', stdout);
  fflush(stdout);
}

static void MSTSendResult(id requestId, NSDictionary *result) {
  MSTSendMessage(@{@"jsonrpc" : @"2.0", @"id" : requestId, @"result" : result});
}

static void MSTSendError(id requestId, NSInteger code, NSString *message) {
  MSTSendMessage(@{
    @"jsonrpc" : @"2.0",
    @"id" : requestId ?: [NSNull null],
    @"error" : @{@"code" : @(code), @"message" : message},
  });
}

static NSString *MSTJSONText(id object) {
  NSData *data = [NSJSONSerialization
      dataWithJSONObject:object
                 options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys |
                         NSJSONWritingWithoutEscapingSlashes
                   error:nil];
  return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
}

static NSDictionary *MSTToolResult(NSString *text, BOOL isError) {
  return @{
    @"content" : @[ @{@"type" : @"text", @"text" : text} ],
    @"isError" : @(isError),
  };
}

#pragma mark - Tools

static NSDictionary *MSTHostAndFormatProperties(void) {
  return @{
    @"host" : @{
      @"type" : @"string",
      @"description" : @"Name or id of the host to upload to (see list_hosts). "
                       @"Defaults to the host chosen as default in Mist.",
    },
    @"format" : @{
      @"type" : @"string",
      @"enum" : @[ @"url", @"markdown", @"html", @"ubb" ],
      @"description" : @"How to format each result's \"formatted\" field. Defaults to url.",
    },
  };
}

static NSDictionary *MSTInputSchema(NSDictionary *properties, NSArray<NSString *> *required) {
  return @{
    @"type" : @"object",
    @"properties" : properties,
    @"required" : required,
    @"additionalProperties" : @NO,
  };
}

static NSDictionary *MSTUploadAnnotations(NSString *title) {
  return @{
    @"title" : title,
    @"readOnlyHint" : @NO,
    @"destructiveHint" : @NO,
    @"idempotentHint" : @NO,
    @"openWorldHint" : @YES,
  };
}

static NSDictionary *MSTReadAnnotations(NSString *title) {
  return @{@"title" : title, @"readOnlyHint" : @YES, @"openWorldHint" : @NO};
}

static NSArray<NSDictionary *> *MSTToolDefinitions(void) {
  NSMutableDictionary *uploadFiles = [MSTHostAndFormatProperties() mutableCopy];
  uploadFiles[@"paths"] = @{
    @"type" : @"array",
    @"items" : @{@"type" : @"string"},
    @"minItems" : @1,
    @"description" : @"Absolute paths of the files to upload. `~` is expanded.",
  };

  NSMutableDictionary *uploadContent = [MSTHostAndFormatProperties() mutableCopy];
  uploadContent[@"filename"] = @{
    @"type" : @"string",
    @"description" : @"Filename to store the content under, with an extension "
                     @"(it sets the content type and the stored key).",
  };
  uploadContent[@"content"] = @{
    @"type" : @"string",
    @"description" : @"The content: text, or base64 when encoding is base64.",
  };
  uploadContent[@"encoding"] = @{
    @"type" : @"string",
    @"enum" : @[ @"utf8", @"base64" ],
    @"description" : @"How content is encoded. Defaults to utf8.",
  };

  return @[
    @{
      @"name" : @"upload_files",
      @"title" : @"Upload files",
      @"description" :
          @"Upload local files to one of the user's Mist hosts (S3-compatible storage or S.EE) "
          @"and return their public URLs. Anyone with a URL can open the file, so upload only "
          @"what the user wants shared. Applies the compression and EXIF settings from Mist and "
          @"adds each upload to Mist's history.",
      @"inputSchema" : MSTInputSchema(uploadFiles, @[ @"paths" ]),
      @"annotations" : MSTUploadAnnotations(@"Upload files"),
    },
    @{
      @"name" : @"upload_content",
      @"title" : @"Upload content",
      @"description" :
          @"Upload content that is not in a file (text, or base64 for binary data such as an "
          @"image) under the given filename and return its public URL. Anyone with the URL can "
          @"open it.",
      @"inputSchema" : MSTInputSchema(uploadContent, @[ @"filename", @"content" ]),
      @"annotations" : MSTUploadAnnotations(@"Upload content"),
    },
    @{
      @"name" : @"upload_clipboard",
      @"title" : @"Upload the clipboard",
      @"description" :
          @"Upload the image or file currently on the user's clipboard and return its public URL.",
      @"inputSchema" : MSTInputSchema(MSTHostAndFormatProperties(), @[]),
      @"annotations" : MSTUploadAnnotations(@"Upload the clipboard"),
    },
    @{
      @"name" : @"list_hosts",
      @"title" : @"List hosts",
      @"description" : @"List the upload hosts configured in Mist, with which one is the default. "
                       @"Credentials are never included.",
      @"inputSchema" : MSTInputSchema(@{}, @[]),
      @"annotations" : MSTReadAnnotations(@"List hosts"),
    },
    @{
      @"name" : @"list_history",
      @"title" : @"List upload history",
      @"description" : @"List recent uploads from Mist's history, newest first.",
      @"inputSchema" : MSTInputSchema(@{
        @"limit" : @{
          @"type" : @"integer",
          @"minimum" : @1,
          @"maximum" : @500,
          @"description" : @"How many uploads to return. Defaults to 20.",
        },
      }, @[]),
      @"annotations" : MSTReadAnnotations(@"List upload history"),
    },
  ];
}

#pragma mark - Server

@interface MSTMCPServer : NSObject
@property(nonatomic, assign) NSUInteger pendingCalls;
@property(nonatomic, assign) BOOL inputClosed;
@end

@implementation MSTMCPServer

- (void)handleLine:(NSData *)line {
  NSError *error = nil;
  id message = [NSJSONSerialization JSONObjectWithData:line options:0 error:&error];
  if (!message) {
    MSTSendError(nil, kParseError, @"Parse error.");
    return;
  }
  if (![message isKindOfClass:[NSDictionary class]]) {
    MSTSendError(nil, kInvalidRequest, @"Expected a single JSON-RPC message.");
    return;
  }

  id method = message[@"method"];
  id requestId = message[@"id"];
  if (![method isKindOfClass:[NSString class]]) {
    // A response to a request this server never sends, or junk.
    if (requestId) {
      MSTSendError(requestId, kInvalidRequest, @"Missing method.");
    }
    return;
  }
  if (!requestId) {
    // Notifications (initialized, cancelled, ...) need no reply.
    return;
  }

  id params = message[@"params"];
  if (params && ![params isKindOfClass:[NSDictionary class]]) {
    MSTSendError(requestId, kInvalidParams, @"params must be an object.");
    return;
  }

  if ([method isEqualToString:@"initialize"]) {
    [self initializeWithRequest:requestId params:params];
  } else if ([method isEqualToString:@"ping"]) {
    MSTSendResult(requestId, @{});
  } else if ([method isEqualToString:@"tools/list"]) {
    MSTSendResult(requestId, @{@"tools" : MSTToolDefinitions()});
  } else if ([method isEqualToString:@"tools/call"]) {
    [self callToolWithRequest:requestId params:params ?: @{}];
  } else {
    MSTSendError(requestId, kMethodNotFound,
                 [NSString stringWithFormat:@"Method not found: %@", method]);
  }
}

- (void)initializeWithRequest:(id)requestId params:(NSDictionary *)params {
  NSArray<NSString *> *supported = @[ @"2025-11-25", @"2025-06-18", @"2025-03-26", @"2024-11-05" ];
  NSString *requested = params[@"protocolVersion"];
  NSString *version = [requested isKindOfClass:[NSString class]] && [supported containsObject:requested]
      ? requested
      : kLatestProtocolVersion;

  MSTSendResult(requestId, @{
    @"protocolVersion" : version,
    @"capabilities" : @{@"tools" : @{@"listChanged" : @NO}},
    @"serverInfo" : @{
      @"name" : @"mist",
      @"title" : @"Mist",
      @"version" : [MSTUploadRunner version],
    },
    @"instructions" :
        @"Mist uploads files to the user's own storage (S3-compatible buckets or S.EE) and "
        @"returns public URLs. Use upload_files for files on disk and upload_content for "
        @"generated text or data. Uploaded files are publicly reachable: upload only what the "
        @"user asked to share.",
  });
}

- (void)callToolWithRequest:(id)requestId params:(NSDictionary *)params {
  NSString *name = params[@"name"];
  NSDictionary *arguments = params[@"arguments"] ?: @{};
  if (![name isKindOfClass:[NSString class]] || ![arguments isKindOfClass:[NSDictionary class]]) {
    MSTSendError(requestId, kInvalidParams, @"tools/call needs a name and an arguments object.");
    return;
  }

  NSSet *known = [NSSet setWithArray:[MSTToolDefinitions() valueForKey:@"name"]];
  if (![known containsObject:name]) {
    MSTSendError(requestId, kInvalidParams, [NSString stringWithFormat:@"Unknown tool: %@", name]);
    return;
  }

  // The app may have changed hosts or settings since the last call.
  [MSTUploadRunner reloadConfiguration];

  self.pendingCalls++;
  void (^reply)(NSDictionary *) = ^(NSDictionary *result) {
    MSTSendResult(requestId, result);
    self.pendingCalls--;
    [self exitIfFinished];
  };

  if ([name isEqualToString:@"list_hosts"]) {
    reply([self listHosts]);
  } else if ([name isEqualToString:@"list_history"]) {
    reply([self listHistory:arguments]);
  } else {
    [self upload:name arguments:arguments reply:reply];
  }
}

- (NSDictionary *)listHosts {
  NSMutableArray *hosts = [NSMutableArray array];
  for (MSTS3HostConfig *host in [MSTConfigManager sharedManager].hostConfigs) {
    [hosts addObject:[MSTUploadRunner JSONObjectForHost:host]];
  }
  if (hosts.count == 0) {
    return MSTToolResult(@"No host is configured. The user needs to add one in Mist's settings.", YES);
  }
  return MSTToolResult(MSTJSONText(hosts), NO);
}

- (NSDictionary *)listHistory:(NSDictionary *)arguments {
  NSInteger limit = kDefaultHistoryLimit;
  id limitValue = arguments[@"limit"];
  if (limitValue) {
    if (![limitValue isKindOfClass:[NSNumber class]] || [limitValue integerValue] < 1) {
      return MSTToolResult(@"limit must be a positive integer.", YES);
    }
    limit = [limitValue integerValue];
  }

  NSArray<MSTUploadHistoryItem *> *items = [MSTUploadHistoryManager sharedManager].historyItems;
  NSMutableArray *objects = [NSMutableArray array];
  for (MSTUploadHistoryItem *item in items) {
    if ((NSInteger)objects.count >= limit) {
      break;
    }
    [objects addObject:[MSTUploadRunner JSONObjectForHistoryItem:item]];
  }
  return MSTToolResult(MSTJSONText(objects), NO);
}

- (void)upload:(NSString *)tool
     arguments:(NSDictionary *)arguments
         reply:(void (^)(NSDictionary *))reply {
  MSTOutputFormat format = MSTOutputFormatURL;
  id formatName = arguments[@"format"];
  if (formatName && (![formatName isKindOfClass:[NSString class]] ||
                     ![MSTUploadRunner parseFormat:formatName format:&format])) {
    reply(MSTToolResult(@"format must be url, markdown, html or ubb.", YES));
    return;
  }

  id hostQuery = arguments[@"host"];
  if (hostQuery && ![hostQuery isKindOfClass:[NSString class]]) {
    reply(MSTToolResult(@"host must be a string.", YES));
    return;
  }
  NSError *error = nil;
  MSTS3HostConfig *host = [MSTUploadRunner hostMatching:hostQuery error:&error];
  if (!host) {
    reply(MSTToolResult(error.localizedDescription, YES));
    return;
  }

  void (^finish)(NSArray<MSTUploadResult *> *) = ^(NSArray<MSTUploadResult *> *results) {
    NSMutableArray *objects = [NSMutableArray array];
    BOOL anySucceeded = NO;
    for (MSTUploadResult *result in results) {
      [objects addObject:[result JSONObjectWithFormat:format]];
      anySucceeded = anySucceeded || result.url != nil;
    }
    // Partial success is not an error: the uploads that worked are public
    // and must not be retried.
    reply(MSTToolResult(MSTJSONText(objects), !anySucceeded));
  };

  if ([tool isEqualToString:@"upload_clipboard"]) {
    [MSTUploadRunner uploadClipboardToHost:host
                                completion:^(MSTUploadResult *result) {
                                  finish(@[ result ]);
                                }];
    return;
  }

  if ([tool isEqualToString:@"upload_content"]) {
    NSString *filename = arguments[@"filename"];
    NSString *content = arguments[@"content"];
    NSString *encoding = arguments[@"encoding"] ?: @"utf8";
    if (![filename isKindOfClass:[NSString class]] || filename.length == 0 ||
        ![content isKindOfClass:[NSString class]]) {
      reply(MSTToolResult(@"upload_content needs a filename and a content string.", YES));
      return;
    }
    if ([filename containsString:@"/"]) {
      reply(MSTToolResult(@"filename must not contain \"/\".", YES));
      return;
    }

    NSData *data = nil;
    if ([encoding isEqual:@"utf8"]) {
      data = [content dataUsingEncoding:NSUTF8StringEncoding];
    } else if ([encoding isEqual:@"base64"]) {
      data = [[NSData alloc] initWithBase64EncodedString:content
                                                 options:NSDataBase64DecodingIgnoreUnknownCharacters];
      if (!data) {
        reply(MSTToolResult(@"content is not valid base64.", YES));
        return;
      }
    } else {
      reply(MSTToolResult(@"encoding must be utf8 or base64.", YES));
      return;
    }

    [MSTUploadRunner uploadData:data
                       filename:filename
                         source:filename
                           host:host
                     completion:^(MSTUploadResult *result) {
                       finish(@[ result ]);
                     }];
    return;
  }

  NSArray *paths = arguments[@"paths"];
  BOOL validPaths = [paths isKindOfClass:[NSArray class]] && paths.count > 0;
  for (id path in validPaths ? paths : @[]) {
    validPaths = validPaths && [path isKindOfClass:[NSString class]] && [path length] > 0;
  }
  if (!validPaths) {
    reply(MSTToolResult(@"paths must be a non-empty array of file paths.", YES));
    return;
  }

  NSMutableArray *results = [NSMutableArray arrayWithCapacity:paths.count];
  for (NSUInteger i = 0; i < paths.count; i++) {
    [results addObject:[NSNull null]];
  }
  __block NSUInteger remaining = paths.count;
  [paths enumerateObjectsUsingBlock:^(NSString *path, NSUInteger index, BOOL *stop) {
    [MSTUploadRunner uploadFileAtPath:path
                                 host:host
                           completion:^(MSTUploadResult *result) {
                             results[index] = result;
                             if (--remaining == 0) {
                               finish(results);
                             }
                           }];
  }];
}

- (void)exitIfFinished {
  if (self.inputClosed && self.pendingCalls == 0) {
    exit(0);
  }
}

@end

void MSTMCPServerRun(void) {
  MSTMCPServer *server = [[MSTMCPServer alloc] init];

  [NSThread detachNewThreadWithBlock:^{
    char *buffer = NULL;
    size_t capacity = 0;
    ssize_t length;
    while ((length = getline(&buffer, &capacity, stdin)) > 0) {
      NSData *line = [NSData dataWithBytes:buffer length:(NSUInteger)length];
      NSString *text = [[NSString alloc] initWithData:line encoding:NSUTF8StringEncoding];
      if ([text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]
              .length == 0) {
        continue;
      }
      dispatch_async(dispatch_get_main_queue(), ^{
        [server handleLine:line];
      });
    }
    free(buffer);
    dispatch_async(dispatch_get_main_queue(), ^{
      server.inputClosed = YES;
      [server exitIfFinished];
    });
  }];

  // Keep the main run loop alive between requests; uploads and replies are
  // all scheduled on the main queue.
  [[NSRunLoop mainRunLoop] addPort:[NSMachPort port] forMode:NSDefaultRunLoopMode];
  while (YES) {
    @autoreleasepool {
      [[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate distantFuture]];
    }
  }
}
