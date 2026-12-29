#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <fcntl.h>
#import <limits.h>
#import <stdarg.h>
#import <stdio.h>
#import <string.h>
#import <sys/stat.h>
#import <dirent.h>
#import <unistd.h>

#ifndef O_TMPFILE
#define O_TMPFILE 0
#endif

static char gTCRoot[PATH_MAX];

static void TCRootInit(void) {
    if (gTCRoot[0]) return;
    const char *env = getenv("TWEAKCORE_ROOT");
    if (env && env[0]) {
        strlcpy(gTCRoot, env, sizeof(gTCRoot));
        return;
    }
    Dl_info info = {0};
    if (dladdr((const void *)&TCRootInit, &info) && info.dli_fname) {
        NSString *path = [NSString stringWithUTF8String:info.dli_fname];
        NSString *shims = [path stringByDeletingLastPathComponent];
        if ([shims.lastPathComponent isEqualToString:@"Shims"]) {
            strlcpy(gTCRoot, [shims stringByDeletingLastPathComponent]
                .fileSystemRepresentation, sizeof(gTCRoot));
            return;
        }
    }
    strlcpy(gTCRoot, "/var/mobile/TweakCore", sizeof(gTCRoot));
}

static const char *TCMappedPath(const char *path) {
    TCRootInit();
    static _Thread_local char buffer[PATH_MAX];
    if (!path) return path;
    if (strncmp(path, "/var/jb", 7) == 0) {
        snprintf(buffer, sizeof(buffer), "%s/rootfs/var/jb%s", gTCRoot, path + 7);
        return buffer;
    }
    if (strncmp(path, "/var/mobile/TweakCore", 21) == 0) {
        snprintf(buffer, sizeof(buffer), "%s%s", gTCRoot, path + 21);
        return buffer;
    }
    return path;
}

int tc_open(const char *path, int flags, ...) {
    static int (*orig)(const char *, int, ...) = NULL;
    if (!orig) orig = dlsym(RTLD_NEXT, "open");
    mode_t mode = 0;
    if (flags & (O_CREAT | O_TMPFILE)) {
        va_list ap; va_start(ap, flags); mode = (mode_t)va_arg(ap, int); va_end(ap);
    }
    return orig ? orig(TCMappedPath(path), flags, mode) : -1;
}

int tc_openat(int fd, const char *path, int flags, ...) {
    static int (*orig)(int, const char *, int, ...) = NULL;
    if (!orig) orig = dlsym(RTLD_NEXT, "openat");
    mode_t mode = 0;
    if (flags & (O_CREAT | O_TMPFILE)) {
        va_list ap; va_start(ap, flags); mode = (mode_t)va_arg(ap, int); va_end(ap);
    }
    return orig ? orig(fd, TCMappedPath(path), flags, mode) : -1;
}

int tc_stat(const char *path, struct stat *buf) {
    static int (*orig)(const char *, struct stat *) = NULL;
    if (!orig) orig = dlsym(RTLD_NEXT, "stat");
    return orig ? orig(TCMappedPath(path), buf) : -1;
}

int tc_lstat(const char *path, struct stat *buf) {
    static int (*orig)(const char *, struct stat *) = NULL;
    if (!orig) orig = dlsym(RTLD_NEXT, "lstat");
    return orig ? orig(TCMappedPath(path), buf) : -1;
}

int tc_access(const char *path, int mode) {
    static int (*orig)(const char *, int) = NULL;
    if (!orig) orig = dlsym(RTLD_NEXT, "access");
    return orig ? orig(TCMappedPath(path), mode) : -1;
}

FILE *tc_fopen(const char *path, const char *mode) {
    static FILE *(*orig)(const char *, const char *) = NULL;
    if (!orig) orig = dlsym(RTLD_NEXT, "fopen");
    return orig ? orig(TCMappedPath(path), mode) : NULL;
}

DIR *tc_opendir(const char *path) {
    static DIR *(*orig)(const char *) = NULL;
    if (!orig) orig = dlsym(RTLD_NEXT, "opendir");
    return orig ? orig(TCMappedPath(path)) : NULL;
}

int tc_unlink(const char *path) {
    static int (*orig)(const char *) = NULL;
    if (!orig) orig = dlsym(RTLD_NEXT, "unlink");
    return orig ? orig(TCMappedPath(path)) : -1;
}

int tc_mkdir(const char *path, mode_t mode) {
    static int (*orig)(const char *, mode_t) = NULL;
    if (!orig) orig = dlsym(RTLD_NEXT, "mkdir");
    return orig ? orig(TCMappedPath(path), mode) : -1;
}

ssize_t tc_readlink(const char *path, char *buf, size_t bufsiz) {
    static ssize_t (*orig)(const char *, char *, size_t) = NULL;
    if (!orig) orig = dlsym(RTLD_NEXT, "readlink");
    return orig ? orig(TCMappedPath(path), buf, bufsiz) : -1;
}

__attribute__((used)) static struct {
    const void *replacement;
    const void *replacee;
} _tc_interposers[] __attribute__((section("__DATA,__interpose"))) = {
    {(const void *)tc_open, (const void *)open},
    {(const void *)tc_openat, (const void *)openat},
    {(const void *)tc_stat, (const void *)stat},
    {(const void *)tc_lstat, (const void *)lstat},
    {(const void *)tc_access, (const void *)access},
    {(const void *)tc_fopen, (const void *)fopen},
    {(const void *)tc_opendir, (const void *)opendir},
    {(const void *)tc_unlink, (const void *)unlink},
    {(const void *)tc_mkdir, (const void *)mkdir},
    {(const void *)tc_readlink, (const void *)readlink},
};
