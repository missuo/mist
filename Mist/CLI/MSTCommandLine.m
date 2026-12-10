//
//  MSTCommandLine.m
//  Mist
//

#import "MSTCommandLine.h"
#import "MSTMCPServer.h"
#import "MSTS3HostConfig.h"
#import "MSTS3Region.h"
#import "MSTConfigManager.h"
#import "MSTUploadHistoryItem.h"
#import "MSTUploadHistoryManager.h"
#import "MSTUploadRunner.h"
#import <AppKit/AppKit.h>
#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <fcntl.h>
#import <sysexits.h>
#import <unistd.h>

static FILE *gErrorOutput;

static void MSTPrintError(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);
static void MSTPrintError(NSString *format, ...) {
  va_list args;
  va_start(args, format);
  NSString *message = [[NSString alloc] initWithFormat:format arguments:args];
  va_end(args);
  fprintf(gErrorOutput ?: stderr, "mist: %s\n", message.UTF8String);
}

static void MSTPrint(NSString *string) {
  fputs(string.UTF8String, stdout);
  fputc('\n', stdout);
}

static NSString *const kUsage =
    @"Usage: mist <command> [options]\n"
     "\n"
     "Upload files to the hosts configured in Mist and print their URLs.\n"
     "\n"
     "Commands:\n"
     "  upload <file>...    Upload files (\"-\" reads standard input)\n"
     "  hosts               List the configured hosts\n"
     "  history             List recent uploads\n"
     "  mcp                 Run an MCP server over standard input and output\n"
     "  help                Show this help\n"
     "  version             Print Mist's version\n"
     "\n"
     "Upload options:\n"
     "  --host <name|id>    Upload to this host instead of the default one\n"
     "  --format <format>   url (default), markdown, html or ubb\n"
     "  --name <filename>   Filename for content read from standard input\n"
     "  --clipboard         Upload the image or file on the clipboard\n"
     "  --copy              Also copy the results to the clipboard\n"
     "  --json              Print the results as JSON\n"
     "\n"
     "History options:\n"
     "  -n, --limit <count> How many uploads to show (default 20)\n"
     "  --json              Print the history as JSON\n"
     "\n"
     "hosts also takes --json.\n"
     "\n"
     "Uploads use the hosts, compression and EXIF settings from Mist's\n"
     "settings, and appear in its upload history. Mist does not need to be\n"
     "running. Set MIST_DEBUG=1 to see diagnostic logs.\n"
     "\n"
     "Exit status: 0 when everything succeeded, 1 when anything failed,\n"
     "64 for a usage error.";

#pragma mark - Dispatch

static NSArray<NSString *> *MSTCommandNames(void) {
  return @[ @"upload", @"hosts", @"history", @"mcp", @"help", @"version",
            @"--help", @"-h", @"--version" ];
}

BOOL MSTCommandLineShouldHandle(int argc, const char *argv[]) {
  // Through a symlink named `mist` every launch is a command, even a bare
  // one, so that `mist` alone prints help rather than opening a second app.
  NSString *invokedAs = @(argv[0]).lastPathComponent;
  if ([invokedAs isEqualToString:@"mist"]) {
    return YES;
  }
  // The app binary itself only becomes the CLI for an exact subcommand, so
  // the -NSDocumentRevisionsDebugMode style arguments Xcode and AppKit pass
  // still launch the app.
  return argc > 1 && [MSTCommandNames() containsObject:@(argv[1])];
}

// The shared services log freely with NSLog, which writes to stderr. Keep
// that out of the CLI's output unless asked for, and keep a handle on the
// real stderr for the CLI's own messages.
static void MSTSilenceDiagnosticLogs(void) {
  int savedError = dup(STDERR_FILENO);
  gErrorOutput = savedError >= 0 ? fdopen(savedError, "w") : stderr;
  setvbuf(gErrorOutput, NULL, _IONBF, 0);

  const char *debug = getenv("MIST_DEBUG");
  if (debug && debug[0] != '\0' && strcmp(debug, "0") != 0) {
    return;
  }
  int devNull = open("/dev/null", O_WRONLY);
  if (devNull >= 0) {
    dup2(devNull, STDERR_FILENO);
    close(devNull);
  }
}

#pragma mark - Options

@interface MSTOptions : NSObject
@property(nonatomic, strong) NSMutableArray<NSString *> *arguments;
@property(nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *values;
@property(nonatomic, strong) NSMutableSet<NSString *> *flags;
@end

@implementation MSTOptions
@end

/// Splits arguments into positionals, valued options and flags. Returns nil
/// after reporting an unknown option or a missing value.
static MSTOptions *MSTParseOptions(NSArray<NSString *> *arguments,
                                   NSDictionary<NSString *, NSString *> *valueOptions,
                                   NSSet<NSString *> *flagOptions) {
  MSTOptions *options = [[MSTOptions alloc] init];
  options.arguments = [NSMutableArray array];
  options.values = [NSMutableDictionary dictionary];
  options.flags = [NSMutableSet set];

  BOOL onlyPositionals = NO;
  for (NSUInteger i = 0; i < arguments.count; i++) {
    NSString *argument = arguments[i];
    if (onlyPositionals || ![argument hasPrefix:@"-"] || [argument isEqualToString:@"-"]) {
      [options.arguments addObject:argument];
      continue;
    }
    if ([argument isEqualToString:@"--"]) {
      onlyPositionals = YES;
      continue;
    }

    NSString *name = argument;
    NSString *inlineValue = nil;
    NSRange equals = [argument rangeOfString:@"="];
    if ([argument hasPrefix:@"--"] && equals.location != NSNotFound) {
      name = [argument substringToIndex:equals.location];
      inlineValue = [argument substringFromIndex:NSMaxRange(equals)];
    }

    NSString *key = valueOptions[name];
    if (key) {
      NSString *value = inlineValue;
      if (!value) {
        if (i + 1 >= arguments.count) {
          MSTPrintError(@"%@ needs a value.", name);
          return nil;
        }
        value = arguments[++i];
      }
      options.values[key] = value;
    } else if ([flagOptions containsObject:name] && !inlineValue) {
      [options.flags addObject:name];
    } else {
      MSTPrintError(@"Unknown option %@. Run `mist help` for usage.", argument);
      return nil;
    }
  }
  return options;
}

static void MSTPrintJSON(id object) {
  NSData *data = [NSJSONSerialization
      dataWithJSONObject:object
                 options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys |
                         NSJSONWritingWithoutEscapingSlashes
                   error:nil];
  MSTPrint([[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding]);
}

static NSString *MSTPadded(NSString *string, NSUInteger width) {
  if (string.length >= width) {
    return string;
  }
  return [string stringByPaddingToLength:width withString:@" " startingAtIndex:0];
}

#pragma mark - upload

/// A filename for standard input: --name, or "stdin" with an extension
/// matching the image type when the data is an image.
static NSString *MSTStandardInputFilename(NSData *data, NSString *name) {
  if (name.length > 0) {
    return name;
  }
  NSString *filename = @"stdin";
  CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
  if (source) {
    NSString *typeIdentifier = (__bridge NSString *)CGImageSourceGetType(source);
    NSString *extension =
        typeIdentifier ? [UTType typeWithIdentifier:typeIdentifier].preferredFilenameExtension : nil;
    if (extension) {
      filename = [filename stringByAppendingPathExtension:extension];
    }
    CFRelease(source);
  }
  return filename;
}

static int MSTRunUpload(NSArray<NSString *> *arguments) {
  MSTOptions *options = MSTParseOptions(
      arguments,
      @{@"--host" : @"host", @"--format" : @"format", @"--name" : @"name"},
      [NSSet setWithArray:@[ @"--clipboard", @"--copy", @"--json" ]]);
  if (!options) {
    return EX_USAGE;
  }

  BOOL fromClipboard = [options.flags containsObject:@"--clipboard"];
  if (options.arguments.count == 0 && !fromClipboard) {
    MSTPrintError(@"Nothing to upload. Pass files, \"-\" for standard input, or --clipboard.");
    return EX_USAGE;
  }
  NSUInteger standardInputCount = [options.arguments
      indexesOfObjectsPassingTest:^BOOL(NSString *argument, NSUInteger index, BOOL *stop) {
        return [argument isEqualToString:@"-"];
      }].count;
  if (standardInputCount > 1) {
    MSTPrintError(@"Standard input (\"-\") can be uploaded only once.");
    return EX_USAGE;
  }
  if (options.values[@"name"] && standardInputCount == 0) {
    MSTPrintError(@"--name applies only to standard input (\"-\").");
    return EX_USAGE;
  }

  MSTOutputFormat format = MSTOutputFormatURL;
  if (options.values[@"format"] &&
      ![MSTUploadRunner parseFormat:options.values[@"format"] format:&format]) {
    MSTPrintError(@"Unknown format \"%@\". Use url, markdown, html or ubb.",
                  options.values[@"format"]);
    return EX_USAGE;
  }

  NSError *error = nil;
  MSTS3HostConfig *host = [MSTUploadRunner hostMatching:options.values[@"host"] error:&error];
  if (!host) {
    MSTPrintError(@"%@", error.localizedDescription);
    return 1;
  }

  BOOL json = [options.flags containsObject:@"--json"];
  NSMutableArray<NSString *> *sources = [options.arguments mutableCopy];
  if (fromClipboard) {
    [sources addObject:@"clipboard"];
  }

  // Results are printed in argument order as soon as everything before them
  // has finished, so a long batch shows progress.
  NSMutableArray *results = [NSMutableArray arrayWithCapacity:sources.count];
  for (NSUInteger i = 0; i < sources.count; i++) {
    [results addObject:[NSNull null]];
  }
  __block NSUInteger printed = 0;
  __block NSUInteger finished = 0;
  __block BOOL anyFailed = NO;

  void (^record)(NSUInteger, MSTUploadResult *) = ^(NSUInteger index, MSTUploadResult *result) {
    results[index] = result;
    finished++;
    if (!result.url) {
      anyFailed = YES;
    }
    while (printed < results.count && results[printed] != [NSNull null]) {
      MSTUploadResult *next = results[printed++];
      if (json) {
        continue;
      }
      if (next.url) {
        MSTPrint([MSTUploadRunner formatURL:next.url format:format]);
        fflush(stdout);
      } else {
        MSTPrintError(@"%@: %@", next.source, next.error.localizedDescription);
      }
    }
  };

  for (NSUInteger i = 0; i < sources.count; i++) {
    NSString *source = sources[i];
    MSTUploadResultBlock completion = ^(MSTUploadResult *result) {
      record(i, result);
    };

    if (fromClipboard && i == sources.count - 1) {
      [MSTUploadRunner uploadClipboardToHost:host completion:completion];
    } else if ([source isEqualToString:@"-"]) {
      NSData *data = [[NSFileHandle fileHandleWithStandardInput] readDataToEndOfFile];
      [MSTUploadRunner uploadData:data
                         filename:MSTStandardInputFilename(data, options.values[@"name"])
                           source:@"-"
                             host:host
                       completion:completion];
    } else {
      [MSTUploadRunner uploadFileAtPath:source host:host completion:completion];
    }
  }

  while (finished < sources.count) {
    [[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate distantFuture]];
  }

  if (json) {
    NSMutableArray *objects = [NSMutableArray array];
    for (MSTUploadResult *result in results) {
      [objects addObject:[result JSONObjectWithFormat:format]];
    }
    MSTPrintJSON(objects);
  }

  if ([options.flags containsObject:@"--copy"]) {
    NSMutableArray<NSString *> *lines = [NSMutableArray array];
    for (MSTUploadResult *result in results) {
      if (result.url) {
        [lines addObject:[MSTUploadRunner formatURL:result.url format:format]];
      }
    }
    if (lines.count > 0) {
      NSPasteboard *pasteboard = [NSPasteboard generalPasteboard];
      [pasteboard clearContents];
      [pasteboard setString:[lines componentsJoinedByString:@"\n"]
                    forType:NSPasteboardTypeString];
    }
  }

  return anyFailed ? 1 : 0;
}

#pragma mark - hosts

static int MSTRunHosts(NSArray<NSString *> *arguments) {
  MSTOptions *options = MSTParseOptions(arguments, @{}, [NSSet setWithObject:@"--json"]);
  if (!options) {
    return EX_USAGE;
  }
  if (options.arguments.count > 0) {
    MSTPrintError(@"hosts takes no arguments.");
    return EX_USAGE;
  }

  NSArray<MSTS3HostConfig *> *hosts = [MSTConfigManager sharedManager].hostConfigs;
  if ([options.flags containsObject:@"--json"]) {
    NSMutableArray *objects = [NSMutableArray array];
    for (MSTS3HostConfig *host in hosts) {
      [objects addObject:[MSTUploadRunner JSONObjectForHost:host]];
    }
    MSTPrintJSON(objects);
    return 0;
  }

  if (hosts.count == 0) {
    MSTPrintError(@"No host is configured. Add one in Mist's settings.");
    return 1;
  }

  NSMutableArray<NSDictionary *> *rows = [NSMutableArray array];
  NSUInteger nameWidth = 4, providerWidth = 8, bucketWidth = 6;
  for (MSTS3HostConfig *host in hosts) {
    NSDictionary *object = [MSTUploadRunner JSONObjectForHost:host];
    [rows addObject:object];
    nameWidth = MAX(nameWidth, [object[@"name"] length]);
    providerWidth = MAX(providerWidth, [object[@"provider"] length]);
    bucketWidth = MAX(bucketWidth, [object[@"bucket"] ?: @"-" length]);
  }

  MSTPrint([NSString stringWithFormat:@"  %@  %@  %@  ID",
                                      MSTPadded(@"NAME", nameWidth),
                                      MSTPadded(@"PROVIDER", providerWidth),
                                      MSTPadded(@"BUCKET", bucketWidth)]);
  for (NSDictionary *row in rows) {
    MSTPrint([NSString stringWithFormat:@"%@ %@  %@  %@  %@",
                                        [row[@"default"] boolValue] ? @"*" : @" ",
                                        MSTPadded(row[@"name"], nameWidth),
                                        MSTPadded(row[@"provider"], providerWidth),
                                        MSTPadded(row[@"bucket"] ?: @"-", bucketWidth),
                                        row[@"id"]]);
  }
  return 0;
}

#pragma mark - history

static int MSTRunHistory(NSArray<NSString *> *arguments) {
  MSTOptions *options = MSTParseOptions(arguments,
                                        @{@"--limit" : @"limit", @"-n" : @"limit"},
                                        [NSSet setWithObject:@"--json"]);
  if (!options) {
    return EX_USAGE;
  }
  if (options.arguments.count > 0) {
    MSTPrintError(@"history takes no arguments.");
    return EX_USAGE;
  }

  NSInteger limit = 20;
  NSString *limitValue = options.values[@"limit"];
  if (limitValue) {
    NSScanner *scanner = [NSScanner scannerWithString:limitValue];
    if (![scanner scanInteger:&limit] || !scanner.isAtEnd || limit < 1) {
      MSTPrintError(@"--limit needs a positive number.");
      return EX_USAGE;
    }
  }

  NSArray<MSTUploadHistoryItem *> *items = [MSTUploadHistoryManager sharedManager].historyItems;
  if (items.count > (NSUInteger)limit) {
    items = [items subarrayWithRange:NSMakeRange(0, (NSUInteger)limit)];
  }

  if ([options.flags containsObject:@"--json"]) {
    NSMutableArray *objects = [NSMutableArray array];
    for (MSTUploadHistoryItem *item in items) {
      [objects addObject:[MSTUploadRunner JSONObjectForHistoryItem:item]];
    }
    MSTPrintJSON(objects);
    return 0;
  }

  NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
  formatter.dateFormat = @"yyyy-MM-dd HH:mm";
  for (MSTUploadHistoryItem *item in items) {
    MSTPrint([NSString stringWithFormat:@"%@  %@  %@",
                                        [formatter stringFromDate:item.uploadDate],
                                        item.url, item.filename]);
  }
  return 0;
}

#pragma mark - Entry

int MSTCommandLineMain(int argc, const char *argv[]) {
  @autoreleasepool {
    MSTSilenceDiagnosticLogs();

    NSMutableArray<NSString *> *arguments = [NSMutableArray array];
    for (int i = 1; i < argc; i++) {
      [arguments addObject:@(argv[i])];
    }
    NSString *command = arguments.firstObject ?: @"help";
    if (arguments.count > 0) {
      [arguments removeObjectAtIndex:0];
    }

    if ([@[ @"help", @"--help", @"-h" ] containsObject:command]) {
      MSTPrint(kUsage);
      return 0;
    }
    if ([@[ @"version", @"--version" ] containsObject:command]) {
      MSTPrint([NSString stringWithFormat:@"mist %@", [MSTUploadRunner version]]);
      return 0;
    }
    if ([command isEqualToString:@"upload"]) {
      return MSTRunUpload(arguments);
    }
    if ([command isEqualToString:@"hosts"]) {
      return MSTRunHosts(arguments);
    }
    if ([command isEqualToString:@"history"]) {
      return MSTRunHistory(arguments);
    }
    if ([command isEqualToString:@"mcp"]) {
      if (arguments.count > 0) {
        MSTPrintError(@"mcp takes no arguments.");
        return EX_USAGE;
      }
      MSTMCPServerRun();
    }

    MSTPrintError(@"Unknown command \"%@\". Run `mist help` for usage.", command);
    return EX_USAGE;
  }
}
