#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef void (^TCLogBlock)(NSString *line);

/// TweakCore's only kernel primitive: Terminus KRW.
/// No ucred, SPTM, launchd or root-daemon mutation is implemented anywhere
/// in TweakCore. All process targeting is restricted to mobile processes.
@interface TCKernel : NSObject
@property (atomic, readonly, getter=isReady) BOOL ready;
@property (atomic, readonly) uint64_t kernelSlide;
@property (atomic, readonly) uint64_t kernelBase;
@property (atomic, readonly, copy) NSString *profileIdentifier;
@property (atomic, copy, nullable) TCLogBlock logger;
@property (nonatomic, readonly, copy) NSString *markerPath;

+ (instancetype)shared;

- (BOOL)start:(NSError **)error;
- (void)stop;
- (BOOL)readAddress:(uint64_t)address buffer:(void *)buffer size:(size_t)size;
- (BOOL)read64:(uint64_t)address value:(uint64_t *)value;
- (uint64_t)read64OrZero:(uint64_t)address;
- (uint32_t)read32OrZero:(uint64_t)address;
- (BOOL)write64:(uint64_t)address value:(uint64_t)value observed:(BOOL)observed;
- (BOOL)writeBuffer:(uint64_t)address input:(const void *)input size:(size_t)size;
- (BOOL)zero64:(uint64_t)address;
- (BOOL)kmax64:(uint64_t)address value:(uint64_t)value;
- (void)clearStaleMarkerIfNeeded;
@end

NS_ASSUME_NONNULL_END
