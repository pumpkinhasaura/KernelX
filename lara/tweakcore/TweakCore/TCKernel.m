#import "TCKernel.h"
#import "TCVirtualFS.h"
#import "../../kexploit/krw_bridge.h"
#import "../../kexploit/offsets_profile.h"
#import <sys/sysctl.h>
#import <sys/time.h>
#import <unistd.h>
#import <string.h>

// TweakCore uses KernelX's kernel read/write session (lara-f2 profiles)
// instead of its own static Terminus target tables. This gives TweakCore the
// same phone/build coverage as the KernelX exploit, including iPhone13,4 and
// the other profiles in the bundled signed profile pack.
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
    [fm removeItemAtPath:self.markerPath error:nil];
}

- (BOOL)start:(NSError **)error {
    if (self.ready) return YES;
    [TCVirtualFS.shared prepareDirectories:nil];
    NSString *machine = [self sysctlString:"hw.machine"];
    NSString *build = [self sysctlString:"kern.osversion"];

    // Reuse the KernelX session when it is already live. Otherwise load the
    // signed profile and run the KernelX exploit in this process.
    if (!ds_is_ready()) {
        if (!lara_profile_ready() && !lara_profile_init(NULL, NULL)) {
            if (error) *error = [NSError errorWithDomain:@"TweakCore"
                code:1 userInfo:@{NSLocalizedDescriptionKey:
                    [NSString stringWithFormat:
                        @"No KernelX profile for %@/%@. Update KernelX or wait for a profile mirror sync.",
                        machine, build]}];
            return NO;
        }
        [self emit:[NSString stringWithFormat:
            @"[TweakCore] Starting KernelX kernel access for %@/%@", machine, build]];
        BOOL legacy = [[NSUserDefaults standardUserDefaults]
            boolForKey:@"legacyExploitEngine"];
        ds_set_legacy_engine(legacy ? 1 : 0);
        int result = ds_run();
        if (result != 0 || !ds_is_ready()) {
            if (error) *error = [NSError errorWithDomain:@"TweakCore"
                code:2 userInfo:@{NSLocalizedDescriptionKey:
                    [NSString stringWithFormat:
                        @"KernelX exploit failed (code %d). Open the KernelX tab and run the exploit, then try again.",
                        result]}];
            return NO;
        }
    }
    _kernelSlide = ds_get_kernel_slide();
    _kernelBase = ds_get_kernel_base();
    _profileIdentifier = [NSString stringWithFormat:@"%@-%@", machine, build];
    _ready = YES;
    [self emit:[NSString stringWithFormat:
        @"[TweakCore] Kernel access ready profile=%@ slide=0x%llx base=0x%llx",
        _profileIdentifier, _kernelSlide, _kernelBase]];
    return YES;
}

- (void)stop {
    // The kernel session belongs to KernelX and stays live for the KernelX tab.
    _ready = NO;
}

- (BOOL)readAddress:(uint64_t)address buffer:(void *)buffer size:(size_t)size {
    if (!self.ready || !buffer || size == 0) return NO;
    ds_kreadbuf(address, buffer, (uint64_t)size);
    return YES;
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
    return observed ? ds_kwrite64_checked(address, value)
                    : ds_kwrite64_exact(address, value);
}

- (BOOL)writeBuffer:(uint64_t)address input:(const void *)input size:(size_t)size {
    if (!self.ready || !input || size == 0) return NO;
    ds_kwritebuf(address, input, (uint64_t)size);
    void *verify = malloc(size);
    if (!verify) return YES;
    ds_kreadbuf(address, verify, (uint64_t)size);
    BOOL same = memcmp(verify, input, size) == 0;
    free(verify);
    return same;
}

- (BOOL)zero64:(uint64_t)address {
    return self.ready && ds_kwrite64_exact(address, 0);
}

- (BOOL)kmax64:(uint64_t)address value:(uint64_t)value {
    if (!self.ready) return NO;
    uint64_t current = 0;
    if (![self read64:address value:&current]) return NO;
    if (current >= value) return YES;
    return ds_kwrite64_exact(address, value);
}

@end
