#import "TCProcess.h"
#include <string.h>
#import "TCKernel.h"
#import "offsets_24a94425.h"
#import "../../kexploit/offsets_profile.h"

// Process list offsets come from the running device's verified RemoteCall
// target table, so every profile TweakCore supports can enumerate processes.
enum { TCProcPIDTBSDINFO = 3 };
extern int proc_pidinfo(int, int, uint64_t, void *, int);

typedef struct {
    uint32_t flags;
    uint32_t status;
    uint32_t xstatus;
    uint32_t pid;
    uint32_t ppid;
    uid_t uid;
    gid_t gid;
    uid_t ruid;
    gid_t rgid;
    uid_t svuid;
    gid_t svgid;
    uint32_t reserved;
    char command[16];
    char name[32];
    uint32_t nfiles;
    uint32_t pgid;
    uint32_t pjobc;
    uint32_t tdev;
    uint32_t tpgid;
    int32_t nice;
    uint64_t startSeconds;
    uint64_t startMicroseconds;
} TCProcBSDInfo;

@implementation TCProcessInfo
@end

@implementation TCProcess

+ (instancetype)shared {
    static TCProcess *process;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ process = [TCProcess new]; });
    return process;
}

- (const KRWDuoRemoteCallOffsets *)procOffsets {
    // Use KernelX's active signed profile. Fall back to TweakCore's old exact
    // target table only when the profile globals are not loaded.
    static KRWDuoRemoteCallOffsets offsets;
    if (gProfileExtra.allproc && gTerminusProfile.rc_proc_pid &&
        gTerminusProfile.rc_proc_name) {
        memset(&offsets, 0, sizeof(offsets));
        offsets.allproc = gProfileExtra.allproc;
        offsets.proc_list_next = gTerminusProfile.rc_proc_list_next;
        offsets.proc_pid = gTerminusProfile.rc_proc_pid;
        offsets.proc_name = gTerminusProfile.rc_proc_name;
        offsets.proc_ro = gTerminusProfile.rc_proc_ro;
        offsets.proc_pid_hash_link = gTerminusProfile.rc_proc_pid_hash_link;
        return &offsets;
    }
    return KRWDuoRemoteCallOffsetsForCurrentTarget();
}

- (uint64_t)allprocAddress {
    TCKernel *kernel = TCKernel.shared;
    const KRWDuoRemoteCallOffsets *offsets = [self procOffsets];
    if (!kernel.ready || !offsets || offsets->allproc == 0) return 0;
    return offsets->allproc + kernel.kernelSlide;
}

- (NSString *)nameAtProc:(uint64_t)proc {
    const KRWDuoRemoteCallOffsets *offsets = [self procOffsets];
    if (!offsets || offsets->proc_name == 0) return @"";
    char name[17] = {0};
    if (![TCKernel.shared readAddress:proc + offsets->proc_name
                               buffer:name size:sizeof(name) - 1])
        return @"";
    return [NSString stringWithUTF8String:name] ?: @"";
}

- (uid_t)uidForPID:(pid_t)pid {
    TCProcBSDInfo info = {0};
    int copied = proc_pidinfo(pid, TCProcPIDTBSDINFO, 0, &info,
                              (int)sizeof(info));
    if (copied == (int)sizeof(info) && info.pid == (uint32_t)pid)
        return info.uid;
    return (uid_t)-1;
}

- (NSArray<TCProcessInfo *> *)mobileProcesses {
    NSMutableArray<TCProcessInfo *> *out = [NSMutableArray array];
    TCKernel *kernel = TCKernel.shared;
    const KRWDuoRemoteCallOffsets *offsets = [self procOffsets];
    uint64_t head = self.allprocAddress;
    if (!kernel.ready || !offsets || !head || offsets->proc_pid == 0) return out;
    uint64_t proc = [kernel read64OrZero:head];
    for (unsigned i = 0; proc && i < 4096; ++i) {
        uint32_t pid = [kernel read32OrZero:proc + offsets->proc_pid];
        if (pid > 1) {
            TCProcessInfo *info = [TCProcessInfo new];
            info.pid = (pid_t)pid;
            info.procAddress = proc;
            info.taskAddress = offsets->proc_task ? proc + offsets->proc_task : 0;
            info.name = [self nameAtProc:proc];
            info.uid = [self uidForPID:(pid_t)pid];
            if ([self isAllowedTarget:info]) [out addObject:info];
        }
        uint64_t next = [kernel read64OrZero:proc + offsets->proc_list_next];
        if (!next || next == proc) break;
        proc = next;
    }
    return out;
}

- (nullable TCProcessInfo *)processForPID:(pid_t)pid {
    TCKernel *kernel = TCKernel.shared;
    const KRWDuoRemoteCallOffsets *offsets = [self procOffsets];
    uint64_t head = self.allprocAddress;
    if (!kernel.ready || !offsets || !head || offsets->proc_pid == 0 || pid <= 1) return nil;
    uint64_t proc = [kernel read64OrZero:head];
    for (unsigned i = 0; proc && i < 4096; ++i) {
        uint32_t found = [kernel read32OrZero:proc + offsets->proc_pid];
        if ((pid_t)found == pid) {
            TCProcessInfo *info = [TCProcessInfo new];
            info.pid = pid;
            info.procAddress = proc;
            info.taskAddress = offsets->proc_task ? proc + offsets->proc_task : 0;
            info.name = [self nameAtProc:proc];
            info.uid = [self uidForPID:pid];
            return info;
        }
        uint64_t next = [kernel read64OrZero:proc + offsets->proc_list_next];
        if (!next || next == proc) break;
        proc = next;
    }
    return nil;
}

- (nullable TCProcessInfo *)processNamed:(NSString *)name {
    for (TCProcessInfo *info in [self mobileProcesses]) {
        if ([info.name isEqualToString:name]) return info;
    }
    return nil;
}

- (BOOL)isAllowedTarget:(TCProcessInfo *)process {
    if (!process || process.pid <= 1) return NO;
    static NSSet<NSString *> *forbidden;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        forbidden = [NSSet setWithArray:@[
            @"launchd", @"kernel_task", @"thermalmonitord", @"watchdogd",
            @"amfid", @"securityd", @"installd", @"backboardd"
        ]];
    });
    if ([forbidden containsObject:process.name]) return NO;
    // Root daemons are never TweakCore targets.
    if (process.uid != (uid_t)-1) return process.uid == 501;
    // If proc_pidinfo could not describe the process, only known mobile
    // front-end processes are admitted.
    return [process.name isEqualToString:@"SpringBoard"] ||
           [process.name isEqualToString:@"Preferences"];
}

@end
