//
//  MSTPreferencesWindowController.h
//  Mist
//
//  Unified sidebar window for managing hosts, history, general settings, and about.
//

#import "MSTS3Region.h"
#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@interface MSTPreferencesWindowController : NSWindowController

+ (MSTPreferencesWindowController *)sharedController;

- (void)showWindow;
- (void)showHistory;
- (void)showGeneral;
- (void)showAbout;
- (void)showHostWithIdentifier:(NSString *)identifier;
- (void)createNewHostWithProvider:(MSTS3ProviderType)provider;
- (void)promptAddNewHost;

@end

NS_ASSUME_NONNULL_END
