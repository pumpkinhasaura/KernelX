#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <mach/mach.h>
#import <stdlib.h>
#import <string.h>
#import <unistd.h>

static NSString *TCRootPath(void) {
    const char *env = getenv("TWEAKCORE_ROOT");
    if (env && env[0]) return [NSString stringWithUTF8String:env];
    return @"/var/mobile/TweakCore";
}

BOOL TCCompatFilterAllows(NSDictionary *filter, NSString *processName,
                          NSString *bundleID) {
    if (![filter isKindOfClass:NSDictionary.class] || filter.count == 0)
        return YES;
    NSArray *executables = filter[@"Executables"];
    if ([executables isKindOfClass:NSArray.class] && processName &&
        [executables containsObject:processName]) return YES;
    NSArray *bundles = filter[@"Bundles"];
    if ([bundles isKindOfClass:NSArray.class] && bundleID &&
        [bundles containsObject:bundleID]) return YES;
    if (filter[@"Executables"] || filter[@"Bundles"]) return NO;
    return YES;
}

BOOL TCCompatIsSafeMode(NSString *processName) {
    NSString *path = [TCRootPath() stringByAppendingPathComponent:
        @"Config/safe-mode.plist"];
    NSDictionary *state = [NSDictionary dictionaryWithContentsOfFile:path];
    return [state[processName ?: @"*"] boolValue];
}

void TCCompatMarkTweakCrash(NSString *tweakPath) {
    NSString *dir = [TCRootPath() stringByAppendingPathComponent:@"Config"];
    [NSFileManager.defaultManager createDirectoryAtPath:dir
                                withIntermediateDirectories:YES attributes:nil error:nil];
    NSString *path = [dir stringByAppendingPathComponent:@"safe-mode.plist"];
    NSMutableDictionary *state = [[NSDictionary dictionaryWithContentsOfFile:path] mutableCopy]
        ?: [NSMutableDictionary dictionary];
    NSString *key = tweakPath.lastPathComponent ?: @"unknown";
    NSInteger count = [state[key] integerValue] + 1;
    state[key] = @(count);
    if (count >= 3) state[@"*"] = @YES;
    [state writeToFile:path atomically:YES];
}

// libSandy compatibility: target processes already run with TweakCore's
// path shim and without a jailbreak sandbox dependency.
int libSandy_applyProfile(const char *profile) {
    (void)profile;
    return 0;
}

int libSandy_applyProfileWithError(const char *profile, NSError **error) {
    (void)profile; (void)error;
    return 0;
}

// RocketBootstrap pass-through when a system bootstrap implementation exists.
kern_return_t bootstrap_look_up(mach_port_t bp, const char *service_name,
                                mach_port_t *sp) {
    static kern_return_t (*orig)(mach_port_t, const char *, mach_port_t *) = NULL;
    if (!orig) orig = dlsym(RTLD_NEXT, "bootstrap_look_up");
    if (orig) return orig(bp, service_name, sp);
    return KERN_FAILURE;
}

kern_return_t bootstrap_check_in(mach_port_t bp, const char *service_name,
                                 mach_port_t *sp) {
    static kern_return_t (*orig)(mach_port_t, const char *, mach_port_t *) = NULL;
    if (!orig) orig = dlsym(RTLD_NEXT, "bootstrap_check_in");
    if (orig) return orig(bp, service_name, sp);
    return KERN_FAILURE;
}

kern_return_t bootstrap_register(mach_port_t bp, const char *service_name,
                                 mach_port_t sp) {
    static kern_return_t (*orig)(mach_port_t, const char *, mach_port_t) = NULL;
    if (!orig) orig = dlsym(RTLD_NEXT, "bootstrap_register");
    if (orig) return orig(bp, service_name, sp);
    return KERN_FAILURE;
}

__attribute__((constructor)) static void TCCompatInit(void) {
    // Nothing global is hooked here; shims are plain exported symbols.
}
