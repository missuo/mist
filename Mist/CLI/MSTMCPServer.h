//
//  MSTMCPServer.h
//  Mist
//
//  A Model Context Protocol server over stdio (`mist mcp`), so agents can
//  upload through Mist: newline-delimited JSON-RPC 2.0 on standard input and
//  output.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Serves requests until standard input closes, then exits the process.
void MSTMCPServerRun(void) __attribute__((noreturn));

NS_ASSUME_NONNULL_END
