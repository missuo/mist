//
//  MSTHistoryViewController.h
//  Mist
//
//  Created by Claude on 12/23/25.
//

#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@protocol MSTHistoryViewControllerDelegate <NSObject>
@optional
- (void)historyViewControllerDidUpdateSummary:(NSViewController *)controller;
@end

@interface MSTHistoryViewController : NSViewController

@property(nonatomic, weak, nullable) id<MSTHistoryViewControllerDelegate> delegate;
@property(nonatomic, copy, readonly) NSString *summarySubtitle;
@property(nonatomic, assign, readonly) BOOL canClearHistory;

- (void)clearAllHistory:(nullable id)sender;

@end

NS_ASSUME_NONNULL_END
