#import "TCKernel.h"
#import "TCVirtualFS.h"
#import "../Terminus/krw/krw.h"
#import "../Terminus/krw/target_profile.h"
#import <sys/sysctl.h>
#import <sys/time.h>
#import <unistd.h>

@implementation TCKernel {
    BOOL _bulkOpen;
}

+ (instancetype)shared {
    static TCKernel *kernel;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ kernel = [TCKernel new]; });
    return kernel;
}

- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    _markerPath = [TCVirtualFS.shared.rootPath stringByAppendingPathComponent:
        @"Runtime/bulk_session.open"];
    return self;
}

- (void)emit:(NSString *)line {
    if (!line.length) return;
    TCLogBlock logger = self.logger;
    if (logger) logger(line);
}

- (NSString *)sysctlString:(const char *)name {
    char value[128] = {0};
    size_t size = sizeof(value) - 1;
    if (sysctlbyname(name, value, &size, NULL, 0) != 0) return @"";
    return [NSString stringWithUTF8String:value] ?: @"";
}

- (NSString *)bootID {
    struct timeval boot = {0};
    size_t size = sizeof(boot);
    if (sysctlbyname("kern.boottime", &boot, &size, NULL, 0) != 0)
        return @"unknown";
    return [NSString stringWithFormat:@"bt-%lld-%06d",
        (long long)boot.tv_sec, (int)boot.tv_usec];
}

- (void)clearStaleMarkerIfNeeded {
    NSFileManager *fm = NSFileManager.defaultManager;
    if (![fm fileExistsAtPath:self.markerPath]) return;
    NSString *recorded = [NSString stringWithContentsOfFile:self.markerPath
        encoding:NSUTF8StringEncoding error:nil];
    recorded = [recorded stringByTrimmingCharactersInSet:
        NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
    if (![recorded isEqualToString:self.bootID]) {
        [fm removeItemAtPath:self.markerPath error:nil];
        return;
    }
    // TweakCore keeps its own single KRW owner alive; a leftover marker after
    // a TweakCore crash is cleared so the watcher can reinitialize without a
    // device reboot.
    [self emit:@"[TweakCore] Clearing leftover bulk-session marker for this boot"];
    [fm removeItemAtPath:self.markerPath error:nil];
}

- (BOOL)start:(NSError **)error {
    if (self.ready) return YES;
    [TCVirtualFS.shared prepareDirectories:nil];
    NSString *machine = [self sysctlString:"hw.machine"];
    NSString *build = [self sysctlString:"kern.osversion"];
    const KRWTargetProfile *profile = HVKRWTargetProfileFind(machine, build);
    if (!profile) {
        if (error) *error = [NSError errorWithDomain:@"TweakCore"
            code:1 userInfo:@{NSLocalizedDescriptionKey:
                [NSString stringWithFormat:@"Unsupported Terminus target %@/%@",
                    machine, build]}];
        return NO;
    }
    _profileIdentifier = [NSString stringWithUTF8String:profile->identifier];
    [self clearStaleMarkerIfNeeded];

    __weak typeof(self) weakSelf = self;
    hvkrw_log_block_t logger = ^(NSString *line) {
        [weakSelf emit:line];
    };
    int status = hvkrw_init(logger);
    if (status == KRWStatusSlideStaged) {
        [self emit:@"[TweakCore] KASLR slide staged; completing initialization"];
        status = hvkrw_init(logger);
    }
    if (status != KRWStatusOK) {
        if (error) *error = [NSError errorWithDomain:@"TweakCore"
            code:2 userInfo:@{NSLocalizedDescriptionKey:
                [NSString stringWithFormat:@"Terminus hvkrw_init failed: %@",
                    hvkrw_last_error() ?: @"unknown"]}];
        return NO;
    }
    KRWInfo info = hvkrw_info();
    _kernelSlide = info.kernelSlide;
    _kernelBase = info.kernelBase;

    // Write the lease marker only around our own bulk session. The watcher
    // keeps this session alive for the lifetime of the daemon.
    NSString *boot = [self bootID];
    [boot writeToFile:self.markerPath atomically:YES
             encoding:NSUTF8StringEncoding error:nil];
    if (info.bulkReadWindowSize != 0) {
        int begin = hvkrw_kread_bulk_session_begin();
        if (begin == KRWStatusOK) _bulkOpen = YES;
        else [self emit:[NSString stringWithFormat:
            @"[TweakCore] bulk session begin failed: %@", hvkrw_last_error()]];
    }
    _ready = YES;
    [self emit:[NSString stringWithFormat:
        @"[TweakCore] Terminus ready profile=%@ slide=0x%llx base=0x%llx",
        self.profileIdentifier, _kernelSlide, _kernelBase]];
    return YES;
}

- (void)stop {
    if (_bulkOpen) {
        hvkrw_kread_bulk_session_end();
        _bulkOpen = NO;
    }
    hvkrw_deinit();
    [NSFileManager.defaultManager removeItemAtPath:self.markerPath error:nil];
    _ready = NO;
}

- (BOOL)readAddress:(uint64_t)address buffer:(void *)buffer size:(size_t)size {
    if (!self.ready || !buffer || size == 0) return NO;
    return hvkrw_kreadbuf(address, buffer, size) == KRWStatusOK;
}

- (BOOL)read64:(uint64_t)address value:(uint64_t *)value {
    uint64_t v = 0;
    if (![self readAddress:address buffer:&v size:sizeof(v)]) return NO;
    if (value) *value = v;
    return YES;
}

- (uint64_t)read64OrZero:(uint64_t)address {
    uint64_t v = 0;
    return [self read64:address value:&v] ? v : 0;
}

- (uint32_t)read32OrZero:(uint64_t)address {
    uint32_t v = 0;
    return [self readAddress:address buffer:&v size:sizeof(v)] ? v : 0;
}

- (BOOL)write64:(uint64_t)address value:(uint64_t)value observed:(BOOL)observed {
    if (!self.ready) return NO;
    int status = observed ? hvkrw_kwrite64_observed(address, value)
                          : hvkrw_kwrite64_exact(address, value);
    return status == KRWStatusOK;
}

- (BOOL)writeBuffer:(uint64_t)address input:(const void *)input size:(size_t)size {
    if (!self.ready || !input || size == 0) return NO;
    return hvkrw_kwritebuf(address, input, size) == KRWStatusOK;
}

- (BOOL)zero64:(uint64_t)address {
    return self.ready && hvkrw_kzero64(address) == KRWStatusOK;
}

- (BOOL)kmax64:(uint64_t)address value:(uint64_t)value {
    return self.ready && hvkrw_kmax64(address, value) == KRWStatusOK;
}

@end
