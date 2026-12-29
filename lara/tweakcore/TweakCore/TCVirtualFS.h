#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Virtual root used by TweakCore, its fakeroot and its /var/jb path shim.
/// Tries the real /var/mobile/TweakCore path first and falls back to the
/// app container when the process sandbox does not permit it.
@interface TCVirtualFS : NSObject
@property (nonatomic, readonly, copy) NSString *rootPath;
@property (nonatomic, readonly, copy) NSString *rootfsPath;
@property (nonatomic, readonly, copy) NSString *jbRootPath;
@property (nonatomic, readonly, copy) NSString *inboxPath;
@property (nonatomic, readonly, copy) NSString *installedPlistPath;
@property (nonatomic, readonly, copy) NSString *tweakRegistryPath;
@property (nonatomic, readonly, copy) NSString *repoCachePath;
@property (nonatomic, readonly, copy) NSString *safeModePath;
@property (nonatomic, readonly, copy) NSString *watcherSocketPath;
@property (nonatomic, readonly) BOOL usingRealSystemPath;

+ (instancetype)shared;

- (BOOL)prepareDirectories:(NSError **)error;
/// Map a virtual path (/var/jb/..., /var/mobile/TweakCore/..., or another
/// absolute path) to the concrete path under TweakCore's fakeroot.
- (NSString *)resolveVirtualPath:(NSString *)path;
/// Map a path inside a package payload to its install path. Native TweakCore
/// packages skip rootless translation; standard rootless packages are
/// translated into the /var/jb prefix when they omit it.
- (NSString *)resolvePackagePayloadPath:(NSString *)payloadPath
                                 native:(BOOL)native;
- (BOOL)writeData:(NSData *)data toPath:(NSString *)path error:(NSError **)error;
- (nullable NSData *)readDataAtPath:(NSString *)path;
- (BOOL)writeJSONObject:(id)object toPath:(NSString *)path error:(NSError **)error;
- (nullable id)readJSONObjectAtPath:(NSString *)path;
@end

FOUNDATION_EXPORT NSString * _Nullable TCVirtualRootPath(void);
FOUNDATION_EXPORT NSString * _Nullable TCVirtualResolvePath(NSString *path);

NS_ASSUME_NONNULL_END
