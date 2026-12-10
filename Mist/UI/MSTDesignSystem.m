//
//  MSTDesignSystem.m
//  Mist
//

#import "MSTDesignSystem.h"
#import <QuartzCore/QuartzCore.h>

static BOOL MSTAppearanceIsDark(NSAppearance *appearance) {
  NSAppearanceName match =
      [appearance bestMatchFromAppearancesWithNames:@[
        NSAppearanceNameAqua, NSAppearanceNameDarkAqua
      ]];
  return [match isEqualToString:NSAppearanceNameDarkAqua];
}

static NSColor *MSTDynColor(NSString *name, NSColor *light, NSColor *dark) {
  return [NSColor colorWithName:name
                dynamicProvider:^NSColor *(NSAppearance *appearance) {
                  return MSTAppearanceIsDark(appearance) ? dark : light;
                }];
}

#pragma mark - NSColor (MSTDesign)

@implementation NSColor (MSTDesign)

+ (NSColor *)mst_accentColor {
  return MSTDynColor(
      @"mst_accent",
      [NSColor colorWithSRGBRed:0.180 green:0.525 blue:0.871 alpha:1.0],
      [NSColor colorWithSRGBRed:0.302 green:0.639 blue:1.000 alpha:1.0]);
}

+ (NSColor *)mst_accentSubtleFillColor {
  return MSTDynColor(
      @"mst_accentSubtleFill",
      [NSColor colorWithSRGBRed:0.180 green:0.525 blue:0.871 alpha:0.10],
      [NSColor colorWithSRGBRed:0.302 green:0.639 blue:1.000 alpha:0.16]);
}

+ (NSColor *)mst_canvasBackgroundColor {
  return MSTDynColor(
      @"mst_canvasBg",
      [NSColor colorWithSRGBRed:0.961 green:0.965 blue:0.973 alpha:1.0],
      [NSColor colorWithSRGBRed:0.110 green:0.114 blue:0.125 alpha:1.0]);
}

+ (NSColor *)mst_surfaceColor {
  return MSTDynColor(
      @"mst_surface",
      [NSColor colorWithSRGBRed:1.000 green:1.000 blue:1.000 alpha:1.0],
      [NSColor colorWithSRGBRed:0.149 green:0.153 blue:0.169 alpha:1.0]);
}

+ (NSColor *)mst_surfaceHoverColor {
  return MSTDynColor(
      @"mst_surfaceHover",
      [NSColor colorWithSRGBRed:0.000 green:0.000 blue:0.000 alpha:0.045],
      [NSColor colorWithSRGBRed:1.000 green:1.000 blue:1.000 alpha:0.065]);
}

+ (NSColor *)mst_hairlineBorderColor {
  return MSTDynColor(
      @"mst_hairlineBorder",
      [NSColor colorWithSRGBRed:0.000 green:0.000 blue:0.000 alpha:0.085],
      [NSColor colorWithSRGBRed:1.000 green:1.000 blue:1.000 alpha:0.095]);
}

+ (NSColor *)mst_rowSeparatorColor {
  return MSTDynColor(
      @"mst_rowSeparator",
      [NSColor colorWithSRGBRed:0.000 green:0.000 blue:0.000 alpha:0.065],
      [NSColor colorWithSRGBRed:1.000 green:1.000 blue:1.000 alpha:0.075]);
}

+ (NSColor *)mst_pillBackgroundColor {
  return MSTDynColor(
      @"mst_pillBg",
      [NSColor colorWithSRGBRed:0.000 green:0.000 blue:0.000 alpha:0.04],
      [NSColor colorWithSRGBRed:1.000 green:1.000 blue:1.000 alpha:0.07]);
}

+ (NSColor *)mst_successColor {
  return MSTDynColor(
      @"mst_success",
      [NSColor colorWithSRGBRed:0.118 green:0.620 blue:0.353 alpha:1.0],
      [NSColor colorWithSRGBRed:0.204 green:0.816 blue:0.471 alpha:1.0]);
}

+ (NSColor *)mst_warningColor {
  return MSTDynColor(
      @"mst_warning",
      [NSColor colorWithSRGBRed:0.788 green:0.478 blue:0.000 alpha:1.0],
      [NSColor colorWithSRGBRed:0.961 green:0.651 blue:0.137 alpha:1.0]);
}

+ (NSColor *)mst_dangerColor {
  return MSTDynColor(
      @"mst_danger",
      [NSColor colorWithSRGBRed:0.851 green:0.220 blue:0.227 alpha:1.0],
      [NSColor colorWithSRGBRed:1.000 green:0.353 blue:0.373 alpha:1.0]);
}

+ (NSColor *)mst_defaultStarColor {
  return MSTDynColor(
      @"mst_defaultStar",
      [NSColor colorWithSRGBRed:0.851 green:0.549 blue:0.000 alpha:1.0],
      [NSColor colorWithSRGBRed:0.961 green:0.718 blue:0.192 alpha:1.0]);
}

@end

#pragma mark - NSFont (MSTDesign)

@implementation NSFont (MSTDesign)

+ (NSFont *)mst_pageTitleFont {
  return [NSFont systemFontOfSize:20 weight:NSFontWeightSemibold];
}

+ (NSFont *)mst_sectionTitleFont {
  return [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
}

+ (NSFont *)mst_rowTitleFont {
  return [NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
}

+ (NSFont *)mst_bodyFont {
  return [NSFont systemFontOfSize:13 weight:NSFontWeightRegular];
}

+ (NSFont *)mst_captionFont {
  return [NSFont systemFontOfSize:11.5 weight:NSFontWeightRegular];
}

+ (NSFont *)mst_smallCaptionFont {
  return [NSFont systemFontOfSize:11 weight:NSFontWeightRegular];
}

+ (NSFont *)mst_monoFont {
  return [NSFont monospacedSystemFontOfSize:11.5 weight:NSFontWeightRegular];
}

+ (NSFont *)mst_tabularFontOfSize:(CGFloat)size weight:(NSFontWeight)weight {
  return [NSFont monospacedDigitSystemFontOfSize:size weight:weight];
}

@end

#pragma mark - Helpers

NSImage *MSTSymbolImage(NSString *symbolName, CGFloat pointSize,
                        NSFontWeight weight) {
  NSImage *img = [NSImage imageWithSystemSymbolName:symbolName
                           accessibilityDescription:nil];
  if (!img) {
    return nil;
  }
  NSImageSymbolConfiguration *cfg = [NSImageSymbolConfiguration
      configurationWithPointSize:pointSize
                          weight:weight
                           scale:NSImageSymbolScaleMedium];
  return [img imageWithSymbolConfiguration:cfg] ?: img;
}

NSTextField *MSTMakeLabel(NSString *text, NSFont *font, NSColor *color) {
  NSTextField *label = [NSTextField labelWithString:text ?: @""];
  label.font = font;
  label.textColor = color;
  label.translatesAutoresizingMaskIntoConstraints = NO;
  label.lineBreakMode = NSLineBreakByTruncatingTail;
  return label;
}

NSView *MSTMakeSectionView(NSString *title, NSView *content) {
  NSView *wrapper = [[NSView alloc] init];
  wrapper.translatesAutoresizingMaskIntoConstraints = NO;

  NSTextField *heading =
      MSTMakeLabel(title, [NSFont mst_sectionTitleFont], [NSColor labelColor]);
  [wrapper addSubview:heading];

  content.translatesAutoresizingMaskIntoConstraints = NO;
  [wrapper addSubview:content];

  [NSLayoutConstraint activateConstraints:@[
    [heading.topAnchor constraintEqualToAnchor:wrapper.topAnchor],
    [heading.leadingAnchor constraintEqualToAnchor:wrapper.leadingAnchor
                                          constant:4.0],
    [heading.trailingAnchor constraintLessThanOrEqualToAnchor:wrapper.trailingAnchor
                                                     constant:-4.0],

    [content.topAnchor constraintEqualToAnchor:heading.bottomAnchor
                                      constant:7.0],
    [content.leadingAnchor constraintEqualToAnchor:wrapper.leadingAnchor],
    [content.trailingAnchor constraintEqualToAnchor:wrapper.trailingAnchor],
    [content.bottomAnchor constraintEqualToAnchor:wrapper.bottomAnchor],
  ]];
  return wrapper;
}

void MSTPinCenteredContentView(NSView *content, NSView *container,
                               CGFloat maxWidth, CGFloat minHorizontalMargin,
                               CGFloat topMargin, CGFloat bottomMargin) {
  content.translatesAutoresizingMaskIntoConstraints = NO;

  NSLayoutConstraint *preferredWidth =
      [content.widthAnchor constraintEqualToAnchor:container.widthAnchor
                                          constant:-(minHorizontalMargin * 2.0)];
  preferredWidth.priority = NSLayoutPriorityDefaultHigh;

  [NSLayoutConstraint activateConstraints:@[
    [content.topAnchor constraintEqualToAnchor:container.topAnchor
                                      constant:topMargin],
    [content.bottomAnchor constraintEqualToAnchor:container.bottomAnchor
                                         constant:-bottomMargin],
    [content.centerXAnchor constraintEqualToAnchor:container.centerXAnchor],
    [content.leadingAnchor
        constraintGreaterThanOrEqualToAnchor:container.leadingAnchor
                                    constant:minHorizontalMargin],
    [content.trailingAnchor
        constraintLessThanOrEqualToAnchor:container.trailingAnchor
                                 constant:-minHorizontalMargin],
    [content.widthAnchor constraintLessThanOrEqualToConstant:maxWidth],
    preferredWidth,
  ]];
}

NSString *MSTFormatFileSize(NSUInteger bytes) {
  if (bytes == 0) {
    return @"";
  }
  static NSByteCountFormatter *formatter = nil;
  static dispatch_once_t onceToken;
  dispatch_once(&onceToken, ^{
    formatter = [[NSByteCountFormatter alloc] init];
    formatter.countStyle = NSByteCountFormatterCountStyleFile;
    formatter.allowedUnits = NSByteCountFormatterUseBytes |
                             NSByteCountFormatterUseKB |
                             NSByteCountFormatterUseMB |
                             NSByteCountFormatterUseGB;
  });
  return [formatter stringFromByteCount:(long long)bytes];
}

NSString *MSTFormatRelativeDate(NSDate *date) {
  if (!date) {
    return @"";
  }
  NSTimeInterval elapsed = -[date timeIntervalSinceNow];
  if (elapsed < 45) {
    return @"Just now";
  }
  if (elapsed < 3600) {
    NSInteger mins = (NSInteger)(elapsed / 60);
    return [NSString stringWithFormat:@"%ldm ago", (long)mins];
  }
  if (elapsed < 86400) {
    NSInteger hours = (NSInteger)(elapsed / 3600);
    return [NSString stringWithFormat:@"%ldh ago", (long)hours];
  }
  if (elapsed < 86400 * 7) {
    NSInteger days = (NSInteger)(elapsed / 86400);
    return days == 1 ? @"Yesterday"
                     : [NSString stringWithFormat:@"%ldd ago", (long)days];
  }
  static NSDateFormatter *shortFormatter = nil;
  static dispatch_once_t onceToken;
  dispatch_once(&onceToken, ^{
    shortFormatter = [[NSDateFormatter alloc] init];
    shortFormatter.dateStyle = NSDateFormatterMediumStyle;
    shortFormatter.timeStyle = NSDateFormatterNoStyle;
  });
  return [shortFormatter stringFromDate:date];
}

#pragma mark - MSTFlippedView

@implementation MSTFlippedView

- (BOOL)isFlipped {
  return YES;
}

@end

#pragma mark - MSTSurfaceView

@implementation MSTSurfaceView

- (instancetype)initWithFrame:(NSRect)frameRect {
  self = [super initWithFrame:frameRect];
  if (self) {
    self.wantsLayer = YES;
    self.layerContentsRedrawPolicy = NSViewLayerContentsRedrawOnSetNeedsDisplay;
    _cornerRadius = 0;
    _borderWidth = 0;
  }
  return self;
}

- (BOOL)wantsUpdateLayer {
  return YES;
}

- (void)setFillColor:(NSColor *)fillColor {
  _fillColor = fillColor;
  self.needsDisplay = YES;
}

- (void)setBorderColor:(NSColor *)borderColor {
  _borderColor = borderColor;
  self.needsDisplay = YES;
}

- (void)setCornerRadius:(CGFloat)cornerRadius {
  _cornerRadius = cornerRadius;
  self.needsDisplay = YES;
}

- (void)setBorderWidth:(CGFloat)borderWidth {
  _borderWidth = borderWidth;
  self.needsDisplay = YES;
}

- (void)updateLayer {
  CALayer *layer = self.layer;
  if (!layer) {
    return;
  }
  layer.cornerRadius = self.cornerRadius;
  layer.cornerCurve = kCACornerCurveContinuous;
  layer.backgroundColor = self.fillColor ? self.fillColor.CGColor : nil;
  layer.borderWidth = self.borderWidth;
  layer.borderColor = self.borderColor ? self.borderColor.CGColor : nil;
}

- (void)viewDidChangeEffectiveAppearance {
  [super viewDidChangeEffectiveAppearance];
  self.needsDisplay = YES;
}

@end

#pragma mark - MSTDividerView

@implementation MSTDividerView

- (instancetype)initWithFrame:(NSRect)frameRect {
  self = [super initWithFrame:frameRect];
  if (self) {
    self.wantsLayer = YES;
    self.translatesAutoresizingMaskIntoConstraints = NO;
    _dividerColor = [NSColor mst_rowSeparatorColor];
  }
  return self;
}

- (BOOL)wantsUpdateLayer {
  return YES;
}

- (void)setDividerColor:(NSColor *)dividerColor {
  _dividerColor = dividerColor;
  self.needsDisplay = YES;
}

- (void)updateLayer {
  self.layer.backgroundColor = self.dividerColor.CGColor;
}

- (void)viewDidChangeEffectiveAppearance {
  [super viewDidChangeEffectiveAppearance];
  self.needsDisplay = YES;
}

- (NSSize)intrinsicContentSize {
  return NSMakeSize(NSViewNoIntrinsicMetric, 1.0);
}

@end

#pragma mark - MSTGroupedContainerView

@interface MSTGroupedContainerView ()
@property(nonatomic, strong) NSStackView *stackView;
@property(nonatomic, strong) NSMutableArray<NSView *> *rows;
@property(nonatomic, strong) NSMutableArray<NSView *> *dividers;
@end

@implementation MSTGroupedContainerView

- (instancetype)initWithFrame:(NSRect)frameRect {
  self = [super initWithFrame:frameRect];
  if (self) {
    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.fillColor = [NSColor mst_surfaceColor];
    self.borderColor = [NSColor mst_hairlineBorderColor];
    self.borderWidth = 1.0;
    self.cornerRadius = 10.0;
    _dividerLeadingInset = 16.0;
    _rows = [NSMutableArray array];
    _dividers = [NSMutableArray array];

    _stackView = [[NSStackView alloc] init];
    _stackView.orientation = NSUserInterfaceLayoutOrientationVertical;
    _stackView.alignment = NSLayoutAttributeLeading;
    _stackView.spacing = 0;
    _stackView.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_stackView];

    [NSLayoutConstraint activateConstraints:@[
      [_stackView.topAnchor constraintEqualToAnchor:self.topAnchor],
      [_stackView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
      [_stackView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
      [_stackView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
    ]];
  }
  return self;
}

- (void)addRowView:(NSView *)rowView {
  rowView.translatesAutoresizingMaskIntoConstraints = NO;

  if (self.rows.count > 0) {
    NSView *dividerWrapper = [[NSView alloc] init];
    dividerWrapper.translatesAutoresizingMaskIntoConstraints = NO;
    MSTDividerView *line = [[MSTDividerView alloc] init];
    [dividerWrapper addSubview:line];

    [NSLayoutConstraint activateConstraints:@[
      [dividerWrapper.heightAnchor constraintEqualToConstant:1.0],
      [line.leadingAnchor constraintEqualToAnchor:dividerWrapper.leadingAnchor
                                         constant:self.dividerLeadingInset],
      [line.trailingAnchor constraintEqualToAnchor:dividerWrapper.trailingAnchor],
      [line.topAnchor constraintEqualToAnchor:dividerWrapper.topAnchor],
      [line.bottomAnchor constraintEqualToAnchor:dividerWrapper.bottomAnchor],
    ]];

    [self.stackView addArrangedSubview:dividerWrapper];
    [dividerWrapper.widthAnchor constraintEqualToAnchor:self.stackView.widthAnchor].active = YES;
    [self.dividers addObject:dividerWrapper];
  }

  [self.stackView addArrangedSubview:rowView];
  [rowView.widthAnchor constraintEqualToAnchor:self.stackView.widthAnchor].active = YES;
  [self.rows addObject:rowView];
}

- (void)addRowViews:(NSArray<NSView *> *)rowViews {
  for (NSView *row in rowViews) {
    [self addRowView:row];
  }
}

- (void)refreshDividers {
  // Show a divider before row i only when row i is visible AND at least one
  // earlier row is also visible.
  BOOL seenVisibleRow = NO;
  for (NSUInteger i = 0; i < self.rows.count; i++) {
    NSView *row = self.rows[i];
    BOOL rowVisible = !row.hidden;
    if (i > 0 && (i - 1) < self.dividers.count) {
      NSView *divider = self.dividers[i - 1];
      divider.hidden = !(rowVisible && seenVisibleRow);
    }
    if (rowVisible) {
      seenVisibleRow = YES;
    }
  }
}

@end

#pragma mark - MSTIconButton

@interface MSTIconButton ()
@property(nonatomic, assign) BOOL isHovered;
@end

@implementation MSTIconButton

+ (instancetype)buttonWithSymbol:(NSString *)symbolName
                       pointSize:(CGFloat)pointSize
                         tooltip:(NSString *)tooltip
                          target:(id)target
                          action:(SEL)action {
  return [self buttonWithSymbol:symbolName
                      pointSize:pointSize
                         weight:NSFontWeightRegular
                        tooltip:tooltip
                         target:target
                         action:action];
}

+ (instancetype)buttonWithSymbol:(NSString *)symbolName
                       pointSize:(CGFloat)pointSize
                          weight:(NSFontWeight)weight
                         tooltip:(NSString *)tooltip
                          target:(id)target
                          action:(SEL)action {
  MSTIconButton *btn = [[MSTIconButton alloc] initWithFrame:NSZeroRect];
  btn.translatesAutoresizingMaskIntoConstraints = NO;
  btn.bordered = NO;
  btn.bezelStyle = NSBezelStyleRegularSquare;
  btn.imagePosition = NSImageOnly;
  btn.imageScaling = NSImageScaleNone;
  btn.image = MSTSymbolImage(symbolName, pointSize, weight);
  btn.symbolTintColor = [NSColor secondaryLabelColor];
  btn.hoverSymbolTintColor = [NSColor labelColor];
  btn.contentTintColor = btn.symbolTintColor;
  btn.toolTip = tooltip;
  btn.target = target;
  btn.action = action;
  btn.hoverCornerRadius = 6.0;
  btn.wantsLayer = YES;
  return btn;
}

- (void)updateTrackingAreas {
  [super updateTrackingAreas];
  for (NSTrackingArea *area in self.trackingAreas) {
    [self removeTrackingArea:area];
  }
  NSTrackingArea *area = [[NSTrackingArea alloc]
      initWithRect:NSZeroRect
           options:(NSTrackingMouseEnteredAndExited |
                    NSTrackingActiveAlways | NSTrackingInVisibleRect)
             owner:self
          userInfo:nil];
  [self addTrackingArea:area];
}

- (void)mouseEntered:(NSEvent *)event {
  [super mouseEntered:event];
  if (!self.enabled) {
    return;
  }
  self.isHovered = YES;
  [self refreshAppearance];
}

- (void)mouseExited:(NSEvent *)event {
  [super mouseExited:event];
  self.isHovered = NO;
  [self refreshAppearance];
}

- (void)setEnabled:(BOOL)enabled {
  [super setEnabled:enabled];
  if (!enabled) {
    self.isHovered = NO;
  }
  self.alphaValue = enabled ? 1.0 : 0.38;
  [self refreshAppearance];
}

- (void)refreshAppearance {
  BOOL activeHover = (self.isHovered && self.enabled);
  self.contentTintColor =
      activeHover ? (self.hoverSymbolTintColor ?: [NSColor labelColor])
                  : (self.symbolTintColor ?: [NSColor secondaryLabelColor]);
  self.layer.cornerRadius = self.hoverCornerRadius;
  self.layer.cornerCurve = kCACornerCurveContinuous;
  [self.effectiveAppearance performAsCurrentDrawingAppearance:^{
    self.layer.backgroundColor =
        activeHover ? [NSColor mst_surfaceHoverColor].CGColor : nil;
  }];
}

- (void)viewDidChangeEffectiveAppearance {
  [super viewDidChangeEffectiveAppearance];
  [self refreshAppearance];
}

@end

#pragma mark - MSTPillButton

@interface MSTPillButton ()
@property(nonatomic, assign) BOOL isHovered;
@end

@implementation MSTPillButton

+ (instancetype)pillWithTitle:(NSString *)title
                         font:(NSFont *)font
                       target:(id)target
                       action:(SEL)action {
  MSTPillButton *btn = [[MSTPillButton alloc] initWithFrame:NSZeroRect];
  btn.translatesAutoresizingMaskIntoConstraints = NO;
  btn.bordered = NO;
  btn.title = title;
  btn.font = font;
  btn.target = target;
  btn.action = action;
  btn.wantsLayer = YES;
  btn.contentTintColor = [NSColor secondaryLabelColor];
  [btn refreshAppearance];
  return btn;
}

- (void)setTitle:(NSString *)title {
  [super setTitle:title];
  [self refreshAppearance];
}

- (NSSize)intrinsicContentSize {
  NSSize s = [super intrinsicContentSize];
  return NSMakeSize(s.width + 14.0, MAX(s.height + 6.0, 22.0));
}

- (void)updateTrackingAreas {
  [super updateTrackingAreas];
  for (NSTrackingArea *area in self.trackingAreas) {
    [self removeTrackingArea:area];
  }
  NSTrackingArea *area = [[NSTrackingArea alloc]
      initWithRect:NSZeroRect
           options:(NSTrackingMouseEnteredAndExited |
                    NSTrackingActiveAlways | NSTrackingInVisibleRect)
             owner:self
          userInfo:nil];
  [self addTrackingArea:area];
}

- (void)mouseEntered:(NSEvent *)event {
  [super mouseEntered:event];
  self.isHovered = YES;
  [self refreshAppearance];
}

- (void)mouseExited:(NSEvent *)event {
  [super mouseExited:event];
  self.isHovered = NO;
  [self refreshAppearance];
}

- (void)refreshAppearance {
  self.layer.cornerRadius = 5.0;
  self.layer.cornerCurve = kCACornerCurveContinuous;
  self.layer.borderWidth = 1.0;
  [self.effectiveAppearance performAsCurrentDrawingAppearance:^{
    self.layer.borderColor =
        self.isHovered ? [NSColor mst_accentColor].CGColor
                       : [NSColor mst_hairlineBorderColor].CGColor;
    self.layer.backgroundColor =
        self.isHovered ? [NSColor mst_accentSubtleFillColor].CGColor
                       : [NSColor mst_pillBackgroundColor].CGColor;
  }];
  self.attributedTitle = [[NSAttributedString alloc]
      initWithString:self.title
          attributes:@{
            NSFontAttributeName : self.font ?: [NSFont mst_smallCaptionFont],
            NSForegroundColorAttributeName :
                self.isHovered ? [NSColor mst_accentColor]
                               : [NSColor secondaryLabelColor],
          }];
}

- (void)viewDidChangeEffectiveAppearance {
  [super viewDidChangeEffectiveAppearance];
  [self refreshAppearance];
}

@end

#pragma mark - MSTLinkButton

@interface MSTLinkButton ()
@property(nonatomic, assign) BOOL isHovered;
@end

@implementation MSTLinkButton

+ (instancetype)linkWithTitle:(NSString *)title
                         font:(NSFont *)font
                        color:(NSColor *)color
                       target:(id)target
                       action:(SEL)action {
  MSTLinkButton *btn = [[MSTLinkButton alloc] initWithFrame:NSZeroRect];
  btn.translatesAutoresizingMaskIntoConstraints = NO;
  btn.bordered = NO;
  btn.title = title ?: @"";
  btn.font = font;
  btn.linkColor = color ?: [NSColor mst_accentColor];
  btn.target = target;
  btn.action = action;
  [btn refreshAppearance];
  return btn;
}

- (void)setTitle:(NSString *)title {
  [super setTitle:title];
  [self refreshAppearance];
}

- (void)setLinkColor:(NSColor *)linkColor {
  _linkColor = linkColor;
  [self refreshAppearance];
}

- (void)updateTrackingAreas {
  [super updateTrackingAreas];
  for (NSTrackingArea *area in self.trackingAreas) {
    [self removeTrackingArea:area];
  }
  NSTrackingArea *area = [[NSTrackingArea alloc]
      initWithRect:NSZeroRect
           options:(NSTrackingMouseEnteredAndExited |
                    NSTrackingActiveAlways | NSTrackingInVisibleRect)
             owner:self
          userInfo:nil];
  [self addTrackingArea:area];
}

- (void)resetCursorRects {
  [super resetCursorRects];
  [self addCursorRect:self.bounds cursor:[NSCursor pointingHandCursor]];
}

- (void)mouseEntered:(NSEvent *)event {
  [super mouseEntered:event];
  self.isHovered = YES;
  [self refreshAppearance];
}

- (void)mouseExited:(NSEvent *)event {
  [super mouseExited:event];
  self.isHovered = NO;
  [self refreshAppearance];
}

- (void)refreshAppearance {
  NSMutableDictionary *attrs = [NSMutableDictionary dictionaryWithDictionary:@{
    NSFontAttributeName : self.font ?: [NSFont mst_captionFont],
    NSForegroundColorAttributeName : self.linkColor ?: [NSColor mst_accentColor],
  }];
  if (self.isHovered) {
    attrs[NSUnderlineStyleAttributeName] = @(NSUnderlineStyleSingle);
  }
  self.attributedTitle = [[NSAttributedString alloc] initWithString:self.title
                                                         attributes:attrs];
}

- (void)viewDidChangeEffectiveAppearance {
  [super viewDidChangeEffectiveAppearance];
  [self refreshAppearance];
}

@end

#pragma mark - MSTHoverRowView

@implementation MSTHoverRowView

- (instancetype)initWithFrame:(NSRect)frameRect {
  self = [super initWithFrame:frameRect];
  if (self) {
    self.wantsLayer = YES;
    _cornerRadius = 8.0;
  }
  return self;
}

- (BOOL)wantsUpdateLayer {
  return YES;
}

- (void)updateTrackingAreas {
  [super updateTrackingAreas];
  for (NSTrackingArea *area in self.trackingAreas) {
    [self removeTrackingArea:area];
  }
  NSTrackingArea *area = [[NSTrackingArea alloc]
      initWithRect:NSZeroRect
           options:(NSTrackingMouseEnteredAndExited |
                    NSTrackingActiveAlways | NSTrackingInVisibleRect)
             owner:self
          userInfo:nil];
  [self addTrackingArea:area];
}

- (void)mouseEntered:(NSEvent *)event {
  [super mouseEntered:event];
  self.hovered = YES;
}

- (void)mouseExited:(NSEvent *)event {
  [super mouseExited:event];
  self.hovered = NO;
}

- (void)setHovered:(BOOL)hovered {
  if (_hovered == hovered) {
    return;
  }
  _hovered = hovered;
  self.needsDisplay = YES;
  if (self.onHoverChanged) {
    self.onHoverChanged(hovered);
  }
}

- (void)updateLayer {
  self.layer.cornerRadius = self.cornerRadius;
  self.layer.cornerCurve = kCACornerCurveContinuous;
  self.layer.backgroundColor =
      self.hovered ? [NSColor mst_surfaceHoverColor].CGColor : nil;
}

- (void)viewDidChangeEffectiveAppearance {
  [super viewDidChangeEffectiveAppearance];
  self.needsDisplay = YES;
}

@end

#pragma mark - MSTTableView

@interface MSTTableView ()
@property(nonatomic, assign, readwrite) NSInteger contextMenuRow;
@end

@implementation MSTTableView

- (instancetype)initWithFrame:(NSRect)frameRect {
  self = [super initWithFrame:frameRect];
  if (self) {
    _contextMenuRow = -1;
  }
  return self;
}

- (nullable NSMenu *)menuForEvent:(NSEvent *)event {
  if (!self.contextMenuProvider) {
    return [super menuForEvent:event];
  }
  NSPoint pt = [self convertPoint:event.locationInWindow fromView:nil];
  NSInteger row = [self rowAtPoint:pt];
  if (row < 0 || row >= self.numberOfRows) {
    return nil;
  }
  NSMenu *menu = self.contextMenuProvider(row);
  if (!menu || menu.numberOfItems == 0) {
    return nil;
  }

  self.contextMenuRow = row;
  NSTableRowView *rowView = [self rowViewAtRow:row makeIfNecessary:NO];
  rowView.needsDisplay = YES;

  [NSMenu popUpContextMenu:menu withEvent:event forView:self];

  self.contextMenuRow = -1;
  rowView.needsDisplay = YES;
  return nil;
}

@end
