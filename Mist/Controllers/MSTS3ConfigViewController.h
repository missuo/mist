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
- (void)configViewController:(NSViewController *)controller
     didRequestSetDefaultHost:(MSTS3HostConfig *)config;
- (void)configViewController:(NSViewController *)controller
     didRequestDuplicateHost:(MSTS3HostConfig *)config;
- (void)configViewController:(NSViewController *)controller
        didRequestDeleteHost:(MSTS3HostConfig *)config;
@end

@interface MSTS3ConfigViewController : NSViewController

@property(nonatomic, weak, nullable) id<MSTS3ConfigViewControllerDelegate> delegate;
@property(nonatomic, strong, nullable) MSTS3HostConfig *config;

- (void)setConfig:(nullable MSTS3HostConfig *)config;
- (void)saveCurrentConfig;

@end

NS_ASSUME_NONNULL_END
