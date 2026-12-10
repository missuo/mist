//
//  MSTCommandLine.h
//  Mist
//
//  The `mist` command. The app's own executable doubles as the CLI: run
//  through a symlink named `mist`, or with a subcommand as its first
//  argument, it handles the command and exits without starting the app.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Whether this launch is a command-line invocation rather than the app.
BOOL MSTCommandLineShouldHandle(int argc, const char *_Nonnull argv[_Nonnull]);

/// Runs the command and returns the process exit status.
int MSTCommandLineMain(int argc, const char *_Nonnull argv[_Nonnull]);

NS_ASSUME_NONNULL_END
