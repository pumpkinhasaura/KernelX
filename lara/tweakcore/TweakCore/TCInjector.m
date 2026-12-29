#import "TCInjector.h"
#import "TCKernel.h"
#import "TCProcess.h"
#import "TCVirtualFS.h"
#import "TCDeb.h"
#import "../../kexploit/TaskRop/RemoteCall.h"
#import <dlfcn.h>
#import <signal.h>
#import <dispatch/dispatch.h>
#import <limits.h>
#import <errno.h>
#import <string.h>
#import <unistd.h>

extern int proc_pidpath(int, void *, uint32_t);

static NSError *TCInjectError(NSInteger code, NSString *message) {
    return [NSError errorWithDomain:@"TweakCore.Inject" code:code
        userInfo:@{NSLocalizedDescriptionKey: message ?: @"injection failed"}];
}

@implementation TCInjector

+ (instancetype)shared {
    static TCInjector *injector;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ injector = [TCInjector new]; });
    return injector;
}

- (nullable NSString *)bundleIDForExecutablePath:(NSString *)execPath {
    NSString *infoPath = [[execPath stringByDeletingLastPathComponent]
        stringByAppendingPathComponent:@"Info.plist"];
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:infoPath];
    return [info[@"CFBundleIdentifier"] isKindOfClass:NSString.class]
        ? info[@"CFBundleIdentifier"] : nil;
}

- (BOOL)filter:(NSDictionary *)filter allowsProcess:(TCProcessInfo *)proc {
    if (![filter isKindOfClass:NSDictionary.class] || filter.count == 0)
        return YES;
    NSArray *executables = filter[@"Executables"];
    if ([executables isKindOfClass:NSArray.class] &&
        [executables containsObject:proc.name]) return YES;
    NSArray *bundles = filter[@"Bundles"];
    if ([bundles isKindOfClass:NSArray.class]) {
        char pathBuf[PATH_MAX] = {0};
        if (proc_pidpath(proc.pid, pathBuf, sizeof(pathBuf)) > 0) {
            NSString *bundleID = [self bundleIDForExecutablePath:
                [NSString stringWithUTF8String:pathBuf]];
            if (bundleID && [bundles containsObject:bundleID]) return YES;
        }
    }
    if (filter[@"Bundles"] || filter[@"Executables"]) return NO;
    return YES;
}

- (NSString *)shimPathNamed:(NSString *)name {
    NSString *inBundle = [NSBundle.mainBundle.resourcePath
        stringByAppendingPathComponent:
            [NSString stringWithFormat:@"TweakCoreShims/%@", name]];
    if ([NSFileManager.defaultManager fileExistsAtPath:inBundle]) {
        NSString *rootShims = [TCVirtualFS.shared.rootPath
            stringByAppendingPathComponent:@"Shims"];
        [NSFileManager.defaultManager createDirectoryAtPath:rootShims
                                    withIntermediateDirectories:YES
                                                     attributes:nil error:nil];
        NSString *dest = [rootShims stringByAppendingPathComponent:name];
        if (![NSFileManager.defaultManager fileExistsAtPath:dest])
            [NSFileManager.defaultManager copyItemAtPath:inBundle toPath:dest error:nil];
        return dest;
    }
    NSString *dest = [[TCVirtualFS.shared.rootPath
        stringByAppendingPathComponent:@"Shims"] stringByAppendingPathComponent:name];
    return dest;
}

- (BOOL)injectDylibAtPath:(NSString *)path
                   intoPID:(pid_t)pid
                 logBlock:(void (^ _Nullable)(NSString *line))logBlock
                    error:(NSError **)error {
    TCKernel *kernel = TCKernel.shared;
    if (!kernel.ready) {
        if (error) *error = TCInjectError(1, @"Kernel access is not ready. Run the KernelX exploit first.");
        return NO;
    }
    TCProcessInfo *proc = [TCProcess.shared processForPID:pid];
    if (!proc || ![TCProcess.shared isAllowedTarget:proc]) {
        if (error) *error = TCInjectError(2, @"target is not an allowed mobile process");
        return NO;
    }
    if (![NSFileManager.defaultManager fileExistsAtPath:path]) {
        if (error) *error = TCInjectError(3, [NSString stringWithFormat:
            @"dylib not found: %@", path]);
        return NO;
    }
    // Use KernelX's RemoteCall engine (the same one the KernelX tweaks use).
    // Its exception-reply session and offsets come from the signed profile, so
    // injection works on every phone the KernelX exploit supports.
    RemoteCall *remote = [[RemoteCall alloc] initWithProcess:proc.name
                                           useMigFilterBypass:NO];
    if (!remote) {
        NSString *reason = [RemoteCall lastInitError] ?: @"RemoteCall init failed";
        if (error) *error = TCInjectError(4, reason);
        return NO;
    }
    uint64_t remotePath = 0;
    uint64_t handle = 0;
    @try {
        remotePath = remote_alloc_str(remote, path.UTF8String);
        if (remotePath) {
            uint64_t args[2] = { remotePath, 2 /* RTLD_NOW */ };
            handle = [remote doRemoteCallStableWithTimeout:5
                                               functionName:(char *)"dlopen"
                                            functionPointer:(void *)dlopen
                                                      args:args
                                                  argCount:2];
        }
        if (!handle) {
            if (error) *error = TCInjectError(6, remote.lastError
                ?: [NSString stringWithFormat:
                    @"dlopen failed in %@ (missing/invalid dylib)", proc.name]);
            return NO;
        }
    } @finally {
        [remote destroyRemoteCall];
    }
    if (logBlock) logBlock([NSString stringWithFormat:@"Injected %@ into %@ (%d)",
        path.lastPathComponent, proc.name, pid]);
    return YES;
}

- (BOOL)injectRegisteredTweaksIntoPID:(pid_t)pid
                             logBlock:(void (^ _Nullable)(NSString *line))logBlock
                                error:(NSError **)error {
    TCProcessInfo *proc = [TCProcess.shared processForPID:pid];
    if (!proc || ![TCProcess.shared isAllowedTarget:proc]) {
        if (error) *error = TCInjectError(10, @"target is not an allowed mobile process");
        return NO;
    }
    BOOL any = NO;
    NSString *pathShim = [self shimPathNamed:@"TweakCorePathShim.dylib"];
    if ([NSFileManager.defaultManager fileExistsAtPath:pathShim]) {
        [self injectDylibAtPath:pathShim intoPID:pid logBlock:logBlock error:nil];
    }
    NSString *compat = [self shimPathNamed:@"TweakCoreCompat.dylib"];
    if ([NSFileManager.defaultManager fileExistsAtPath:compat]) {
        [self injectDylibAtPath:compat intoPID:pid logBlock:logBlock error:nil];
    }
    for (NSDictionary *entry in [TCDeb.shared registeredTweaks]) {
        if (![entry[@"enabled"] boolValue]) continue;
        if (![self filter:entry[@"filter"] allowsProcess:proc]) continue;
        NSString *dylib = entry[@"path"];
        if (![dylib isKindOfClass:NSString.class] || !dylib.length) continue;
        if ([self injectDylibAtPath:dylib intoPID:pid logBlock:logBlock error:nil])
            any = YES;
    }
    if (!any && logBlock)
        logBlock([NSString stringWithFormat:@"No matching tweaks for %@", proc.name]);
    return any;
}

- (BOOL)ensureSpringBoardHook:(NSError **)error {
    TCProcessInfo *sb = [TCProcess.shared processNamed:@"SpringBoard"];
    if (!sb) {
        if (error) *error = TCInjectError(20, @"SpringBoard is not running");
        return NO;
    }
    NSString *hook = [self shimPathNamed:@"TweakCoreHook.dylib"];
    if (![NSFileManager.defaultManager fileExistsAtPath:hook]) {
        if (error) *error = TCInjectError(21, @"SpringBoard hook dylib is missing");
        return NO;
    }
    return [self injectDylibAtPath:hook intoPID:sb.pid logBlock:nil error:error];
}

- (BOOL)registerInstalledApps:(NSError **)error {
    TCProcessInfo *sb = [TCProcess.shared processNamed:@"SpringBoard"];
    if (!sb) {
        if (error) *error = TCInjectError(22, @"SpringBoard is not running");
        return NO;
    }
    NSString *reg = [self shimPathNamed:@"TweakCoreAppReg.dylib"];
    if (![NSFileManager.defaultManager fileExistsAtPath:reg]) {
        if (error) *error = TCInjectError(23, @"TweakCore app registration dylib is missing");
        return NO;
    }
    // dlopen does not run constructors again for a dylib that is already
    // loaded in SpringBoard. Inject a fresh copy for each install so the
    // registration pass runs every time.
    NSString *unique = [[reg stringByDeletingLastPathComponent]
        stringByAppendingPathComponent:[NSString stringWithFormat:
            @"TweakCoreAppReg-%@.dylib", NSUUID.UUID.UUIDString]];
    NSError *copyError = nil;
    if (![NSFileManager.defaultManager copyItemAtPath:reg toPath:unique error:&copyError]) {
        if (error) *error = TCInjectError(24, copyError.localizedDescription
            ?: @"could not stage app registration dylib");
        return NO;
    }
    BOOL ok = [self injectDylibAtPath:unique intoPID:sb.pid logBlock:nil error:error];
    [NSFileManager.defaultManager removeItemAtPath:unique error:nil];
    return ok;
}

- (BOOL)tcRespring {
    return [self respringSpringBoard:nil];
}

- (BOOL)respringSpringBoard:(NSError **)error {
    TCProcessInfo *sb = [TCProcess.shared processNamed:@"SpringBoard"];
    if (!sb) {
        if (error) *error = TCInjectError(30, @"SpringBoard is not running");
        return NO;
    }
    if (kill(sb.pid, SIGKILL) != 0) {
        if (error) *error = TCInjectError(31, [NSString stringWithFormat:
            @"could not restart SpringBoard: %s", strerror(errno)]);
        return NO;
    }
    return YES;
}

@end
