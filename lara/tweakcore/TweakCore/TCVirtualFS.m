#import "TCVirtualFS.h"
#import <sys/stat.h>
#import <unistd.h>

static TCVirtualFS *gSharedFS;

@implementation TCVirtualFS

+ (instancetype)shared {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gSharedFS = [TCVirtualFS new];
    });
    return gSharedFS;
}

- (instancetype)init {
    self = [super init];
    if (!self) return nil;

    NSString *candidate = @"/var/mobile/TweakCore";
    NSFileManager *fm = NSFileManager.defaultManager;
    NSError *error = nil;
    BOOL real = NO;
    if ([fm createDirectoryAtPath:candidate withIntermediateDirectories:YES
                       attributes:nil error:&error]) {
        NSString *probe = [candidate stringByAppendingPathComponent:
            @".write-probe"];
        if ([@"ok" writeToFile:probe atomically:YES
                      encoding:NSUTF8StringEncoding error:nil]) {
            [fm removeItemAtPath:probe error:nil];
            real = YES;
        }
    }
    if (real) {
        _rootPath = candidate;
        _usingRealSystemPath = YES;
    } else {
        NSString *docs = [NSSearchPathForDirectoriesInDomains(
            NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
        if (!docs.length) docs = NSTemporaryDirectory();
        _rootPath = [docs stringByAppendingPathComponent:@"TweakCore"];
        [fm createDirectoryAtPath:_rootPath withIntermediateDirectories:YES
                       attributes:nil error:nil];
    }
    _rootfsPath = [_rootPath stringByAppendingPathComponent:@"rootfs"];
    _jbRootPath = [_rootfsPath stringByAppendingPathComponent:@"var/jb"];
    _inboxPath = [_rootPath stringByAppendingPathComponent:@"Inbox"];
    _installedPlistPath = [_rootPath stringByAppendingPathComponent:
        @"Config/installed.plist"];
    _tweakRegistryPath = [_rootPath stringByAppendingPathComponent:
        @"Config/tweaks.plist"];
    _repoCachePath = [_rootPath stringByAppendingPathComponent:@"Lists"];
    _safeModePath = [_rootPath stringByAppendingPathComponent:
        @"Config/safe-mode.plist"];
    _watcherSocketPath = [_rootPath stringByAppendingPathComponent:
        @"watcher.sock"];
    return self;
}

- (BOOL)prepareDirectories:(NSError **)error {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSArray<NSString *> *dirs = @[
        self.rootPath,
        self.rootfsPath,
        self.jbRootPath,
        self.inboxPath,
        self.repoCachePath,
        [self.rootPath stringByAppendingPathComponent:@"Config"],
        [self.rootPath stringByAppendingPathComponent:@"Debs"],
        [self.rootPath stringByAppendingPathComponent:@"Logs"],
        [self.rootPath stringByAppendingPathComponent:@"Runtime"],
        [self.rootPath stringByAppendingPathComponent:@"Shims"],
        [self.rootfsPath stringByAppendingPathComponent:@"var/mobile/TweakCore"],
        [self.jbRootPath stringByAppendingPathComponent:
            @"Library/MobileSubstrate/DynamicLibraries"],
        [self.jbRootPath stringByAppendingPathComponent:@"usr/lib/TweakInject"],
        [self.jbRootPath stringByAppendingPathComponent:@"usr/lib"],
        [self.jbRootPath stringByAppendingPathComponent:@"Library/PreferenceBundles"],
        [self.jbRootPath stringByAppendingPathComponent:@"Library/PreferenceLoader/Preferences"],
    ];
    for (NSString *dir in dirs) {
        if (![fm createDirectoryAtPath:dir withIntermediateDirectories:YES
                           attributes:nil error:error]) {
            return NO;
        }
    }
    return YES;
}

- (NSString *)resolveVirtualPath:(NSString *)path {
    if (!path.length) return self.rootPath;
    if ([path hasPrefix:@"/var/mobile/TweakCore"]) {
        NSString *rest = [path substringFromIndex:
            @"/var/mobile/TweakCore".length];
        while ([rest hasPrefix:@"/"]) rest = [rest substringFromIndex:1];
        return rest.length ? [self.rootPath stringByAppendingPathComponent:rest]
                           : self.rootPath;
    }
    if ([path hasPrefix:@"/var/jb"]) {
        NSString *rest = [path substringFromIndex:@"/var/jb".length];
        while ([rest hasPrefix:@"/"]) rest = [rest substringFromIndex:1];
        return rest.length ? [self.jbRootPath stringByAppendingPathComponent:rest]
                           : self.jbRootPath;
    }
    if ([path hasPrefix:@"/"]) path = [path substringFromIndex:1];
    return path.length ? [self.rootfsPath stringByAppendingPathComponent:path]
                       : self.rootfsPath;
}

- (NSString *)resolvePackagePayloadPath:(NSString *)payloadPath
                                 native:(BOOL)native {
    NSString *clean = payloadPath;
    while ([clean hasPrefix:@"./"]) clean = [clean substringFromIndex:2];
    while ([clean hasPrefix:@"/"]) clean = [clean substringFromIndex:1];
    if (!native) {
        if (![clean hasPrefix:@"var/jb/"] &&
            ![clean hasPrefix:@"var/mobile/TweakCore/"] &&
            ([clean hasPrefix:@"Library/"] || [clean hasPrefix:@"usr/"] ||
             [clean hasPrefix:@"Applications/"] || [clean hasPrefix:@"bin/"] ||
             [clean hasPrefix:@"sbin/"] || [clean hasPrefix:@"etc/"] ||
             [clean hasPrefix:@"var/"])) {
            clean = [@"var/jb/" stringByAppendingString:clean];
        }
    }
    return [self resolveVirtualPath:[@"/" stringByAppendingString:clean]];
}

- (BOOL)writeData:(NSData *)data toPath:(NSString *)path error:(NSError **)error {
    NSString *resolved = [self resolveVirtualPath:path];
    NSString *dir = [resolved stringByDeletingLastPathComponent];
    if (![NSFileManager.defaultManager createDirectoryAtPath:dir
                                 withIntermediateDirectories:YES
                                                  attributes:nil error:error])
        return NO;
    return [data writeToFile:resolved options:NSDataWritingAtomic error:error];
}

- (nullable NSData *)readDataAtPath:(NSString *)path {
    return [NSData dataWithContentsOfFile:[self resolveVirtualPath:path]];
}

- (BOOL)writeJSONObject:(id)object toPath:(NSString *)path error:(NSError **)error {
    NSData *data = [NSJSONSerialization dataWithJSONObject:object options:
        NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys error:error];
    return data && [self writeData:data toPath:path error:error];
}

- (nullable id)readJSONObjectAtPath:(NSString *)path {
    NSData *data = [self readDataAtPath:path];
    if (!data) return nil;
    return [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
}

@end

NSString *TCVirtualRootPath(void) {
    return TCVirtualFS.shared.rootPath;
}

NSString *TCVirtualResolvePath(NSString *path) {
    return [TCVirtualFS.shared resolveVirtualPath:path];
}
