#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Decoupled TweakCore watcher/KRW owner. The app tries to start a detached
/// copy of itself with --tc-watcher; if spawning is denied by the sandbox it
/// falls back to an in-process watcher thread.
@interface TCWatcher : NSObject
+ (instancetype)shared;
- (BOOL)ensureRunning:(NSError **)error;
- (nullable NSString *)sendCommand:(NSString *)command error:(NSError **)error;
- (NSString *)tailLogs:(NSUInteger)lines;
+ (void)runServerForever;
- (BOOL)tcEnsureRunning;
- (nullable NSString *)tcSend:(NSString *)command;
@end

FOUNDATION_EXPORT BOOL TCTweakCoreIsWatcherInvocation(void);
FOUNDATION_EXPORT void TCTweakCoreRunWatcherIfRequested(void);

NS_ASSUME_NONNULL_END
