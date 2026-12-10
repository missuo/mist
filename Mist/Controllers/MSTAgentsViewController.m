//
//  MSTAgentsViewController.m
//  Mist
//

#import "MSTAgentsViewController.h"
#import "MSTDesignSystem.h"

static NSString *const MSTAgentsGuideURL =
    @"https://github.com/missuo/mist/blob/main/docs/cli.md";

// Quotes a path for a POSIX shell only when it needs it, so the common case
// (/Applications/Mist.app/...) stays readable.
static NSString *MSTShellQuote(NSString *value) {
  NSCharacterSet *safe = [NSCharacterSet
      characterSetWithCharactersInString:
          @"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789/._-+"];
  if ([value stringByTrimmingCharactersInSet:safe].length == 0) {
    return value;
  }
  NSString *escaped = [value stringByReplacingOccurrencesOfString:@"'"
                                                       withString:@"'\\''"];
  return [NSString stringWithFormat:@"'%@'", escaped];
}

@interface MSTAgentsViewController ()

@property(nonatomic, copy) NSString *executablePath;
@property(nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *clipboardTexts;
@property(nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *buttonTitles;

@property(nonatomic, strong) NSTextField *cliStatusLabel;
@property(nonatomic, strong) NSTextField *cliCommandLabel;
@property(nonatomic, strong) NSButton *cliCopyButton;

@end

@implementation MSTAgentsViewController

- (void)loadView {
  self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 620, 560)];
}

- (void)viewDidLoad {
  [super viewDidLoad];
  NSString *path = [NSBundle mainBundle].executablePath ?: @"/Applications/Mist.app/Contents/MacOS/Mist";
  self.executablePath = path.stringByResolvingSymlinksInPath;
  self.clipboardTexts = [NSMutableDictionary dictionary];
  self.buttonTitles = [NSMutableDictionary dictionary];
  [self buildCopyTexts];
  [self setupUI];
  [self refreshCommandLineStatus];
}

- (void)viewWillAppear {
  [super viewWillAppear];
  [self refreshCommandLineStatus];
}

#pragma mark - Copyable Text

- (void)buildCopyTexts {
  NSString *exe = self.executablePath;
  NSString *quoted = MSTShellQuote(exe);

  self.clipboardTexts[@"prompt"] = [NSString stringWithFormat:
      @"Set up Mist so you can upload files for me.\n\n"
      @"Mist is a macOS uploader with a built-in MCP server. Its executable is:\n"
      @"%@\n\n"
      @"1. Register an MCP server named \"mist\" in your own MCP configuration. "
      @"It uses stdio transport, the command above, and the single argument \"mcp\". "
      @"In Claude Code, run: claude mcp add --scope user mist -- %@ mcp\n"
      @"2. Call its list_hosts tool to confirm it works, and tell me which hosts are available.\n"
      @"3. From now on, when I ask you to upload or share a file, use Mist's upload_files tool "
      @"(or upload_content for text you generate) and give me the returned URL.",
      exe, quoted];

  self.clipboardTexts[@"claude-code"] =
      [NSString stringWithFormat:@"claude mcp add --scope user mist -- %@ mcp", quoted];
  self.clipboardTexts[@"codex"] =
      [NSString stringWithFormat:@"codex mcp add mist -- %@ mcp", quoted];

  NSDictionary *config = @{
    @"mcpServers" : @{@"mist" : @{@"command" : exe, @"args" : @[ @"mcp" ]}}
  };
  NSData *json = [NSJSONSerialization
      dataWithJSONObject:config
                 options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys |
                         NSJSONWritingWithoutEscapingSlashes
                   error:nil];
  self.clipboardTexts[@"json"] =
      [[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding] ?: @"";

  self.clipboardTexts[@"cli"] =
      [NSString stringWithFormat:@"sudo ln -sf %@ /usr/local/bin/mist", quoted];
}

#pragma mark - UI Construction

- (NSView *)makeSectionWithTitle:(NSString *)title
                       container:(MSTGroupedContainerView *)container {
  NSStackView *wrapper = [[NSStackView alloc] init];
  wrapper.orientation = NSUserInterfaceLayoutOrientationVertical;
  wrapper.alignment = NSLayoutAttributeLeading;
  wrapper.spacing = 7.0;
  wrapper.translatesAutoresizingMaskIntoConstraints = NO;

  [wrapper addArrangedSubview:MSTMakeLabel(title, [NSFont mst_sectionTitleFont],
                                           [NSColor labelColor])];
  [wrapper addArrangedSubview:container];
  [container.widthAnchor constraintEqualToAnchor:wrapper.widthAnchor].active = YES;
  return wrapper;
}

- (NSButton *)makeCopyButtonWithTitle:(NSString *)title key:(NSString *)key {
  NSButton *button = [NSButton buttonWithTitle:title
                                        target:self
                                        action:@selector(copyClicked:)];
  button.translatesAutoresizingMaskIntoConstraints = NO;
  button.bezelStyle = NSBezelStyleRounded;
  button.identifier = key;
  self.buttonTitles[key] = title;
  [button setContentCompressionResistancePriority:NSLayoutPriorityRequired
                                   forOrientation:NSLayoutConstraintOrientationHorizontal];
  return button;
}

- (NSTextField *)makeWrappingLabel:(NSString *)text font:(NSFont *)font color:(NSColor *)color {
  NSTextField *label = MSTMakeLabel(text, font, color);
  label.maximumNumberOfLines = 0;
  label.lineBreakMode = NSLineBreakByWordWrapping;
  label.cell.wraps = YES;
  [label setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                  forOrientation:NSLayoutConstraintOrientationHorizontal];
  return label;
}

/// Title, optional subtitle, a one-line monospaced preview and an optional
/// trailing button.
- (NSView *)makeRowWithTitle:(NSString *)title
                    subtitle:(nullable NSString *)subtitle
                      detail:(nullable NSString *)detail
                      button:(nullable NSButton *)button
               subtitleLabel:(NSTextField *_Nullable *_Nullable)outSubtitle
                 detailLabel:(NSTextField *_Nullable *_Nullable)outDetail {
  NSView *row = [[NSView alloc] init];
  row.translatesAutoresizingMaskIntoConstraints = NO;

  NSStackView *texts = [[NSStackView alloc] init];
  texts.orientation = NSUserInterfaceLayoutOrientationVertical;
  texts.alignment = NSLayoutAttributeLeading;
  texts.spacing = 3.0;
  texts.translatesAutoresizingMaskIntoConstraints = NO;
  [row addSubview:texts];

  [texts addArrangedSubview:MSTMakeLabel(title, [NSFont mst_bodyFont],
                                         [NSColor labelColor])];
  if (subtitle) {
    NSTextField *sub = [self makeWrappingLabel:subtitle
                                          font:[NSFont mst_captionFont]
                                         color:[NSColor secondaryLabelColor]];
    [texts addArrangedSubview:sub];
    [sub.widthAnchor constraintEqualToAnchor:texts.widthAnchor].active = YES;
    if (outSubtitle) {
      *outSubtitle = sub;
    }
  }
  if (detail) {
    NSTextField *code = MSTMakeLabel(detail, [NSFont mst_monoFont],
                                     [NSColor secondaryLabelColor]);
    code.selectable = YES;
    code.lineBreakMode = NSLineBreakByTruncatingMiddle;
    code.maximumNumberOfLines = 1;
    code.toolTip = detail;
    [code setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow
                                   forOrientation:NSLayoutConstraintOrientationHorizontal];
    [texts addArrangedSubview:code];
    [code.widthAnchor constraintLessThanOrEqualToAnchor:texts.widthAnchor].active = YES;
    if (outDetail) {
      *outDetail = code;
    }
  }

  NSMutableArray *constraints = [NSMutableArray arrayWithArray:@[
    [texts.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:16.0],
    [texts.topAnchor constraintEqualToAnchor:row.topAnchor constant:11.0],
    [texts.bottomAnchor constraintEqualToAnchor:row.bottomAnchor constant:-11.0],
  ]];
  if (button) {
    [button setContentHuggingPriority:NSLayoutPriorityRequired
                       forOrientation:NSLayoutConstraintOrientationHorizontal];
    [row addSubview:button];
    [constraints addObjectsFromArray:@[
      [texts.trailingAnchor constraintEqualToAnchor:button.leadingAnchor constant:-14.0],
      [button.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-16.0],
      [button.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
    ]];
  } else {
    [constraints addObject:[texts.trailingAnchor constraintEqualToAnchor:row.trailingAnchor
                                                                constant:-16.0]];
  }
  [NSLayoutConstraint activateConstraints:constraints];
  return row;
}

- (NSView *)makePromptRow {
  NSView *row = [[NSView alloc] init];
  row.translatesAutoresizingMaskIntoConstraints = NO;

  NSTextField *intro = [self
      makeWrappingLabel:@"Paste this prompt into Claude Code, Codex, Cursor or any "
                        @"agent that supports MCP. The agent adds Mist as an MCP "
                        @"server, checks that it works, and uses it for uploads."
                   font:[NSFont mst_captionFont]
                  color:[NSColor secondaryLabelColor]];
  [row addSubview:intro];

  MSTSurfaceView *box = [[MSTSurfaceView alloc] init];
  box.translatesAutoresizingMaskIntoConstraints = NO;
  box.fillColor = [NSColor mst_pillBackgroundColor];
  box.borderColor = [NSColor mst_hairlineBorderColor];
  box.borderWidth = 1.0;
  box.cornerRadius = 8.0;
  [row addSubview:box];

  NSTextField *prompt = [self makeWrappingLabel:self.clipboardTexts[@"prompt"]
                                           font:[NSFont mst_monoFont]
                                          color:[NSColor labelColor]];
  prompt.selectable = YES;
  [box addSubview:prompt];

  NSButton *copy = [self makeCopyButtonWithTitle:@"Copy Prompt" key:@"prompt"];
  copy.bezelColor = [NSColor controlAccentColor];
  [row addSubview:copy];

  [NSLayoutConstraint activateConstraints:@[
    [intro.topAnchor constraintEqualToAnchor:row.topAnchor constant:12.0],
    [intro.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:16.0],
    [intro.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-16.0],

    [box.topAnchor constraintEqualToAnchor:intro.bottomAnchor constant:10.0],
    [box.leadingAnchor constraintEqualToAnchor:intro.leadingAnchor],
    [box.trailingAnchor constraintEqualToAnchor:intro.trailingAnchor],

    [prompt.topAnchor constraintEqualToAnchor:box.topAnchor constant:10.0],
    [prompt.leadingAnchor constraintEqualToAnchor:box.leadingAnchor constant:12.0],
    [prompt.trailingAnchor constraintEqualToAnchor:box.trailingAnchor constant:-12.0],
    [prompt.bottomAnchor constraintEqualToAnchor:box.bottomAnchor constant:-10.0],

    [copy.topAnchor constraintEqualToAnchor:box.bottomAnchor constant:10.0],
    [copy.trailingAnchor constraintEqualToAnchor:box.trailingAnchor],
    [copy.bottomAnchor constraintEqualToAnchor:row.bottomAnchor constant:-12.0],
  ]];
  return row;
}

- (void)setupUI {
  NSTextField *titleLabel = MSTMakeLabel(@"AI Agents", [NSFont mst_pageTitleFont],
                                         [NSColor labelColor]);
  [self.view addSubview:titleLabel];

  NSTextField *subtitleLabel = MSTMakeLabel(
      @"Let Claude Code, Codex and other agents upload through your Mist hosts.",
      [NSFont mst_captionFont], [NSColor secondaryLabelColor]);
  [self.view addSubview:subtitleLabel];

  MSTDividerView *headerDivider = [[MSTDividerView alloc] init];
  [self.view addSubview:headerDivider];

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

  void (^addSection)(NSString *, NSArray<NSView *> *) =
      ^(NSString *title, NSArray<NSView *> *rows) {
        MSTGroupedContainerView *group = [[MSTGroupedContainerView alloc] init];
        [group addRowViews:rows];
        NSView *section = [self makeSectionWithTitle:title container:group];
        [stack addArrangedSubview:section];
        [section.widthAnchor constraintEqualToAnchor:stack.widthAnchor].active = YES;
      };

  // 1. Quick setup prompt
  addSection(@"Set Up with a Prompt", @[ [self makePromptRow] ]);

  // 2. Per-client setup
  NSView *claudeCode = [self
      makeRowWithTitle:@"Claude Code"
              subtitle:@"Run in Terminal to add Mist for all your projects."
                detail:self.clipboardTexts[@"claude-code"]
                button:[self makeCopyButtonWithTitle:@"Copy" key:@"claude-code"]
         subtitleLabel:NULL
           detailLabel:NULL];
  NSView *codex = [self
      makeRowWithTitle:@"Codex"
              subtitle:@"Run in Terminal to add Mist to the Codex CLI and IDE extension."
                detail:self.clipboardTexts[@"codex"]
                button:[self makeCopyButtonWithTitle:@"Copy" key:@"codex"]
         subtitleLabel:NULL
           detailLabel:NULL];
  NSView *json = [self
      makeRowWithTitle:@"Claude Desktop, Cursor and Others"
              subtitle:@"Merge into the client's MCP configuration, such as "
                       @"claude_desktop_config.json or ~/.cursor/mcp.json."
                detail:@"{ \"mcpServers\": { \"mist\": { \"command\": …, \"args\": [\"mcp\"] } } }"
                button:[self makeCopyButtonWithTitle:@"Copy JSON" key:@"json"]
         subtitleLabel:NULL
           detailLabel:NULL];
  addSection(@"MCP Clients", @[ claudeCode, codex, json ]);

  // 3. What the tools do
  NSView *tools = [self
      makeRowWithTitle:@"Available Tools"
              subtitle:@"upload_files, upload_content and upload_clipboard upload "
                       @"files, generated text or the clipboard and return the links. "
                       @"list_hosts and list_history show your hosts and recent "
                       @"uploads. Uploads go to your default host unless the agent "
                       @"names another, and appear in History."
                detail:nil
                button:nil
         subtitleLabel:NULL
           detailLabel:NULL];
  addSection(@"What Agents Can Do", @[ tools ]);

  // 4. Command line
  self.cliCopyButton = [self makeCopyButtonWithTitle:@"Copy" key:@"cli"];
  NSTextField *status = nil;
  NSTextField *command = nil;
  NSView *cliRow = [self makeRowWithTitle:@"mist Command"
                                 subtitle:@""
                                   detail:self.clipboardTexts[@"cli"]
                                   button:self.cliCopyButton
                            subtitleLabel:&status
                              detailLabel:&command];
  self.cliStatusLabel = status;
  self.cliCommandLabel = command;

  NSButton *guideButton = [NSButton buttonWithTitle:@"Open Guide"
                                             target:self
                                             action:@selector(openGuide:)];
  guideButton.translatesAutoresizingMaskIntoConstraints = NO;
  guideButton.bezelStyle = NSBezelStyleRounded;
  NSView *guideRow = [self
      makeRowWithTitle:@"Command Line Guide"
              subtitle:@"Every command, option and MCP tool, with examples."
                detail:nil
                button:guideButton
         subtitleLabel:NULL
           detailLabel:NULL];
  addSection(@"Command Line", @[ cliRow, guideRow ]);

  [NSLayoutConstraint activateConstraints:@[
    [titleLabel.topAnchor constraintEqualToAnchor:self.view.topAnchor constant:22.0],
    [titleLabel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:24.0],

    [subtitleLabel.topAnchor constraintEqualToAnchor:titleLabel.bottomAnchor constant:2.0],
    [subtitleLabel.leadingAnchor constraintEqualToAnchor:titleLabel.leadingAnchor],

    [headerDivider.topAnchor constraintEqualToAnchor:subtitleLabel.bottomAnchor constant:14.0],
    [headerDivider.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
    [headerDivider.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],

    [scrollView.topAnchor constraintEqualToAnchor:headerDivider.bottomAnchor],
    [scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    [scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
    [scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],

    [docView.widthAnchor constraintEqualToAnchor:scrollView.contentView.widthAnchor],

    [stack.topAnchor constraintEqualToAnchor:docView.topAnchor constant:20.0],
    [stack.leadingAnchor constraintEqualToAnchor:docView.leadingAnchor constant:24.0],
    [stack.trailingAnchor constraintEqualToAnchor:docView.trailingAnchor constant:-24.0],
    [stack.bottomAnchor constraintEqualToAnchor:docView.bottomAnchor constant:-28.0],
  ]];
}

#pragma mark - Command Line Status

/// The first `mist` on a common PATH location that runs this copy of Mist.
- (nullable NSString *)installedCommandPath {
  NSArray<NSString *> *candidates = @[
    @"/opt/homebrew/bin/mist", @"/usr/local/bin/mist",
    [NSHomeDirectory() stringByAppendingPathComponent:@".local/bin/mist"],
    [NSHomeDirectory() stringByAppendingPathComponent:@"bin/mist"],
  ];
  for (NSString *candidate in candidates) {
    if (![[NSFileManager defaultManager] fileExistsAtPath:candidate]) {
      continue;
    }
    NSString *target = candidate.stringByResolvingSymlinksInPath;
    if ([target.lastPathComponent isEqualToString:@"Mist"] &&
        [target containsString:@".app/Contents/MacOS/"]) {
      return candidate;
    }
  }
  return nil;
}

- (void)refreshCommandLineStatus {
  NSString *installed = [self installedCommandPath];
  if (installed) {
    self.cliStatusLabel.stringValue = [NSString
        stringWithFormat:@"Installed at %@. Agents that run shell commands can use it too.",
                         installed];
  } else {
    self.cliStatusLabel.stringValue =
        @"Not installed. Homebrew installs it with Mist; otherwise run this "
        @"command in Terminal. MCP works without it.";
  }
  self.cliCommandLabel.hidden = (installed != nil);
  self.cliCopyButton.hidden = (installed != nil);
}

#pragma mark - Actions

- (void)copyClicked:(NSButton *)sender {
  NSString *key = sender.identifier;
  NSString *text = key ? self.clipboardTexts[key] : nil;
  if (text.length == 0) {
    return;
  }
  NSPasteboard *pasteboard = [NSPasteboard generalPasteboard];
  [pasteboard clearContents];
  [pasteboard setString:text forType:NSPasteboardTypeString];

  sender.title = @"Copied";
  NSString *original = self.buttonTitles[key];
  __weak NSButton *weakButton = sender;
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                 dispatch_get_main_queue(), ^{
                   weakButton.title = original ?: @"Copy";
                 });
}

- (void)openGuide:(id)sender {
  [[NSWorkspace sharedWorkspace] openURL:[NSURL URLWithString:MSTAgentsGuideURL]];
}

@end
