//
//  MSTDesignSystem.h
//  Mist
//
//  Shared adaptive macOS color tokens, typography, and native AppKit primitives.
//

#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

#pragma mark - Color Tokens

@interface NSColor (MSTDesign)

+ (NSColor *)mst_accentColor;
+ (NSColor *)mst_accentSubtleFillColor;
+ (NSColor *)mst_canvasBackgroundColor;
+ (NSColor *)mst_surfaceColor;
+ (NSColor *)mst_surfaceHoverColor;
+ (NSColor *)mst_hairlineBorderColor;
+ (NSColor *)mst_rowSeparatorColor;
+ (NSColor *)mst_pillBackgroundColor;
+ (NSColor *)mst_successColor;
+ (NSColor *)mst_warningColor;
+ (NSColor *)mst_dangerColor;
+ (NSColor *)mst_defaultStarColor;

@end

#pragma mark - Typography Tokens

@interface NSFont (MSTDesign)

+ (NSFont *)mst_pageTitleFont;
+ (NSFont *)mst_sectionTitleFont;
+ (NSFont *)mst_rowTitleFont;
+ (NSFont *)mst_bodyFont;
+ (NSFont *)mst_captionFont;
+ (NSFont *)mst_smallCaptionFont;
+ (NSFont *)mst_monoFont;
+ (NSFont *)mst_tabularFontOfSize:(CGFloat)size weight:(NSFontWeight)weight;

@end

#pragma mark - Utility Helpers

FOUNDATION_EXPORT NSImage *_Nullable MSTSymbolImage(NSString *symbolName,
                                                    CGFloat pointSize,
                                                    NSFontWeight weight);
FOUNDATION_EXPORT NSTextField *MSTMakeLabel(NSString *text,
                                            NSFont *font,
                                            NSColor *color);
FOUNDATION_EXPORT NSView *MSTMakeSectionView(NSString *title, NSView *content);
FOUNDATION_EXPORT void MSTPinCenteredContentView(NSView *content,
                                                 NSView *container,
                                                 CGFloat maxWidth,
                                                 CGFloat minHorizontalMargin,
                                                 CGFloat topMargin,
                                                 CGFloat bottomMargin);
FOUNDATION_EXPORT NSString *MSTFormatFileSize(NSUInteger bytes);
FOUNDATION_EXPORT NSString *MSTFormatRelativeDate(NSDate *_Nullable date);

#pragma mark - Adaptive Layout Primitives

/// Top-to-bottom flipped container for clean NSScrollView documents.
@interface MSTFlippedView : NSView
@end

/// Layer-backed surface that automatically re-resolves dynamic NSColors on
/// Light/Dark appearance changes.
@interface MSTSurfaceView : NSView

@property(nonatomic, strong, nullable) NSColor *fillColor;
@property(nonatomic, strong, nullable) NSColor *borderColor;
@property(nonatomic, assign) CGFloat cornerRadius;
@property(nonatomic, assign) CGFloat borderWidth;

@end

/// Crisp 1pt hairline divider that adapts to Light/Dark appearance.
@interface MSTDividerView : NSView
@property(nonatomic, strong) NSColor *dividerColor;
@end

/// Native macOS System Settings–style grouped inset container (10pt radius,
/// hairline border, automatic 1pt inset separators between visible rows).
@interface MSTGroupedContainerView : MSTSurfaceView

@property(nonatomic, assign) CGFloat dividerLeadingInset;

- (void)addRowView:(NSView *)rowView;
- (void)addRowViews:(NSArray<NSView *> *)rowViews;
- (void)refreshDividers;

@end

/// Quiet hoverable icon button with subtle rounded-square highlight.
@interface MSTIconButton : NSButton

@property(nonatomic, strong, nullable) NSColor *symbolTintColor;
@property(nonatomic, strong, nullable) NSColor *hoverSymbolTintColor;
@property(nonatomic, assign) CGFloat hoverCornerRadius;

+ (instancetype)buttonWithSymbol:(NSString *)symbolName
                       pointSize:(CGFloat)pointSize
                         tooltip:(nullable NSString *)tooltip
                          target:(nullable id)target
                          action:(nullable SEL)action;

+ (instancetype)buttonWithSymbol:(NSString *)symbolName
                       pointSize:(CGFloat)pointSize
                          weight:(NSFontWeight)weight
                         tooltip:(nullable NSString *)tooltip
                          target:(nullable id)target
                          action:(nullable SEL)action;

@end

/// Compact hairline-bordered pill button (e.g., clickable Save Path tokens).
@interface MSTPillButton : NSButton

+ (instancetype)pillWithTitle:(NSString *)title
                         font:(NSFont *)font
                       target:(nullable id)target
                       action:(nullable SEL)action;

@end

/// Quiet inline text link with hover underline and pointing-hand cursor.
@interface MSTLinkButton : NSButton

@property(nonatomic, strong) NSColor *linkColor;

+ (instancetype)linkWithTitle:(NSString *)title
                         font:(NSFont *)font
                        color:(NSColor *)color
                       target:(nullable id)target
                       action:(nullable SEL)action;

@end

/// Clickable row container with subtle hover highlight (used in Popover / History).
@interface MSTHoverRowView : NSView

@property(nonatomic, assign) BOOL hovered;
@property(nonatomic, assign) CGFloat cornerRadius;
@property(nonatomic, copy, nullable) void (^onHoverChanged)(BOOL hovered);

@end

/// NSTableView subclass that presents row context menus without AppKit's
/// full-width rectangular context highlight box around rounded inset rows.
@interface MSTTableView : NSTableView

@property(nonatomic, assign, readonly) NSInteger contextMenuRow;
@property(nonatomic, copy, nullable)
    NSMenu *_Nullable (^contextMenuProvider)(NSInteger row);

@end

NS_ASSUME_NONNULL_END
