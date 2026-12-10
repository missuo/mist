//
//  MSTS3ConfigViewController.h
//  Mist
//

#import "MSTS3Region.h"
#import <Cocoa/Cocoa.h>

@class MSTS3HostConfig;

NS_ASSUME_NONNULL_BEGIN

@protocol MSTS3ConfigViewControllerDelegate <NSObject>
@optional
- (void)configViewController:(NSViewController *)controller
    didRequestCreateHostWithProvider:(MSTS3ProviderType)provider;
- (void)configViewControllerDidUpdateToolbarState:(NSViewController *)controller;
@end

@interface MSTS3ConfigViewController : NSViewController

@property(nonatomic, weak, nullable) id<MSTS3ConfigViewControllerDelegate> delegate;
@property(nonatomic, strong, nullable) MSTS3HostConfig *config;

@property(nonatomic, copy, readonly) NSString *headerTitle;
@property(nonatomic, copy, readonly) NSString *headerSubtitle;
@property(nonatomic, assign, readonly) BOOL isValidating;
@property(nonatomic, assign, readonly) BOOL hasUnsavedChanges;

- (void)setConfig:(nullable MSTS3HostConfig *)config;
- (void)saveCurrentConfig;
- (void)validateCurrentConfig;

@end

NS_ASSUME_NONNULL_END
