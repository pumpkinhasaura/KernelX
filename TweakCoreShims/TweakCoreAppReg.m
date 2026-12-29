#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <fcntl.h>
#import <limits.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <string.h>
#import <unistd.h>

// Injected into SpringBoard after TweakCore installs a package. It registers
// every .app bundle in TweakCore's rootfs with LaunchServices so the icon
// appears on the Home Screen. SpringBoard has the LaunchServices permission
// that the KernelX app itself does not have.

static NSString *TCAppRegRoot(void) {
    static NSString *root;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        const char *env = getenv("TWEAKCORE_ROOT");
        if (env && env[0]) {
            root = [NSString stringWithUTF8String:env];
            return;
        }
        Dl_info info = {0};
        if (dladdr((const void *)&TCAppRegRoot, &info) && info.dli_fname) {
            NSString *path = [NSString stringWithUTF8String:info.dli_fname];
            NSString *shims = [path stringByDeletingLastPathComponent];
            if ([shims.lastPathComponent isEqualToString:@"Shims"]) {
                root = [shims stringByDeletingLastPathComponent];
                return;
            }
        }
        root = @"/var/mobile/TweakCore";
    });
    return root;
}

static void TCAppRegLog(NSString *line) {
    NSString *logs = [TCAppRegRoot() stringByAppendingPathComponent:@"Logs"];
    [NSFileManager.defaultManager createDirectoryAtPath:logs
                                withIntermediateDirectories:YES
                                                 attributes:nil error:nil];
    NSString *path = [logs stringByAppendingPathComponent:@"appreg.log"];
    NSString *entry = [NSString stringWithFormat:@"[%ld] %@\n",
        (long)[NSDate date].timeIntervalSince1970, line];
    NSData *data = [entry dataUsingEncoding:NSUTF8StringEncoding];
    int fd = open(path.fileSystemRepresentation,
                  O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (fd >= 0) {
        (void)write(fd, data.bytes, data.length);
        close(fd);
    }
}

static NSArray<NSString *> *TCAppRegBundles(NSString *root) {
    NSMutableArray<NSString *> *apps = [NSMutableArray array];
    NSArray<NSString *> *dirs = @[
        [root stringByAppendingPathComponent:@"rootfs/var/jb/Applications"],
        [root stringByAppendingPathComponent:@"rootfs/Applications"],
    ];
    NSFileManager *fm = NSFileManager.defaultManager;
    for (NSString *dir in dirs) {
        NSArray<NSString *> *entries = [fm contentsOfDirectoryAtPath:dir error:nil];
        for (NSString *name in entries) {
            if (![name.pathExtension isEqualToString:@"app"]) continue;
            NSString *full = [dir stringByAppendingPathComponent:name];
            BOOL isDir = NO;
            if (![fm fileExistsAtPath:full isDirectory:&isDir] || !isDir) continue;
            if (![fm fileExistsAtPath:
                    [full stringByAppendingPathComponent:@"Info.plist"]]) continue;
            [apps addObject:full];
        }
    }
    return apps;
}

static void TCAppRegRegisterAll(void) {
    @autoreleasepool {
        NSString *root = TCAppRegRoot();
        NSArray<NSString *> *apps = TCAppRegBundles(root);
        if (apps.count == 0) return;

        dlopen("/System/Library/PrivateFrameworks/MobileContainerManager.framework/MobileContainerManager",
               RTLD_NOW);
        Class wsClass = NSClassFromString(@"LSApplicationWorkspace");
        if (!wsClass) {
            TCAppRegLog(@"LSApplicationWorkspace is missing");
            return;
        }
        id workspace = ((id (*)(id, SEL))objc_msgSend)(
            (id)wsClass, sel_registerName("defaultWorkspace"));
        if (!workspace) {
            TCAppRegLog(@"LSApplicationWorkspace defaultWorkspace returned nil");
            return;
        }

        NSMutableDictionary<NSString *, NSURL *> *existing = [NSMutableDictionary dictionary];
        NSArray *installed = ((id (*)(id, SEL))objc_msgSend)(
            workspace, sel_registerName("allInstalledApplications"));
        for (id proxy in installed) {
            if (![proxy respondsToSelector:sel_registerName("bundleIdentifier")]) continue;
            NSString *bid = ((id (*)(id, SEL))objc_msgSend)(
                proxy, sel_registerName("bundleIdentifier"));
            NSURL *bundleURL = ((id (*)(id, SEL))objc_msgSend)(
                proxy, sel_registerName("bundleURL"));
            if (bid.length && bundleURL) existing[bid] = bundleURL;
        }

        Class mcmClass = NSClassFromString(@"MCMAppDataContainer");
        for (NSString *appPath in apps) {
            NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:
                [appPath stringByAppendingPathComponent:@"Info.plist"]];
            NSString *bid = info[@"CFBundleIdentifier"];
            if (![bid isKindOfClass:NSString.class] || !bid.length) continue;

            NSURL *oldURL = existing[bid];
            if (oldURL && [oldURL.path.stringByResolvingSymlinksInPath
                           isEqualToString:appPath.stringByResolvingSymlinksInPath]) {
                TCAppRegLog([NSString stringWithFormat:@"already registered %@ at %@", bid, appPath]);
                continue;
            }
            if (oldURL) {
                ((BOOL (*)(id, SEL, id))objc_msgSend)(workspace,
                    sel_registerName("unregisterApplication:"), oldURL);
            }

            NSMutableDictionary *dict = [NSMutableDictionary dictionary];
            dict[@"ApplicationType"] = @"System";
            dict[@"CFBundleIdentifier"] = bid;
            dict[@"CFBundleExecutable"] = info[@"CFBundleExecutable"] ?: @"";
            dict[@"CFBundleName"] = info[@"CFBundleName"]
                ?: (info[@"CFBundleDisplayName"] ?: bid);
            dict[@"CFBundleVersion"] = info[@"CFBundleVersion"] ?: @"1";
            dict[@"CFBundleShortVersionString"] =
                info[@"CFBundleShortVersionString"] ?: @"1";
            dict[@"CodeInfoIdentifier"] = bid;
            dict[@"CompatibilityState"] = @0;
            dict[@"IsContainerized"] = @YES;
            dict[@"IsDeletable"] = @YES;
            dict[@"Path"] = appPath;
            dict[@"_LSBundlePlugins"] = @{};

            if (mcmClass) {
                id container = ((id (*)(id, SEL, id, BOOL, BOOL *, NSError **))objc_msgSend)(
                    (id)mcmClass,
                    sel_registerName("containerWithIdentifier:createIfNecessary:existed:error:"),
                    bid, YES, NULL, NULL);
                if (container) {
                    NSURL *containerURL = ((id (*)(id, SEL))objc_msgSend)(
                        container, sel_registerName("url"));
                    if (containerURL.path.length) {
                        dict[@"Container"] = containerURL.path;
                    }
                }
            }

            BOOL ok = ((BOOL (*)(id, SEL, id))objc_msgSend)(workspace,
                sel_registerName("registerApplicationDictionary:"), dict);
            TCAppRegLog([NSString stringWithFormat:@"register %@ -> %d (%@)",
                bid, ok, appPath]);
        }
    }
}

__attribute__((constructor)) static void TCAppRegInit(void) {
    TCAppRegRegisterAll();
}
