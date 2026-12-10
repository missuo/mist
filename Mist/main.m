//
//  main.m
//  Mist
//
//  Created by Vincent Yang on 12/13/25.
//

#import <Cocoa/Cocoa.h>
#import "App/MSTAppDelegate.h"
#import "CLI/MSTCommandLine.h"

int main(int argc, const char * argv[]) {
    if (MSTCommandLineShouldHandle(argc, argv)) {
        return MSTCommandLineMain(argc, argv);
    }

    @autoreleasepool {
        NSApplication *application = [NSApplication sharedApplication];
        MSTAppDelegate *delegate = [[MSTAppDelegate alloc] init];
        application.delegate = delegate;
        [application run];
    }
    return 0;
}
