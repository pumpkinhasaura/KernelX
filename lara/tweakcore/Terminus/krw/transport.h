#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface HVKRWModelLoadResult : NSObject
@property(nonatomic) BOOL loaded;
@property(nonatomic) BOOL exceptionRaised;
@property(nonatomic) uint64_t programHandle;
@property(nonatomic) uint32_t numInputs;
@property(nonatomic) uint32_t numOutputs;
@property(nonatomic) uint64_t loadDurationNS;
@property(nonatomic, copy) NSString *tag;
@property(nonatomic, copy) NSString *modelFilename;
@property(nonatomic, copy) NSString *errorChain;
@property(nonatomic, strong, nullable) NSError *loadError;
@end

@interface HVKRWTransport : NSObject

@property(nonatomic, readonly) unsigned int qos;

- (BOOL)startWithError:(NSError **)error;
- (nullable HVKRWModelLoadResult *)loadModelData:(NSData *)data
                                           tag:(NSString *)tag
                                         error:(NSError **)error;
- (BOOL)acknowledgeObservedLoadResult:(HVKRWModelLoadResult *)result
                                error:(NSError **)error;
- (void)beginBufferedJournal;
- (void)endBufferedJournal;
- (void)beginBatchedJournal;
- (void)checkpointBatchedJournal;
- (void)endBatchedJournal;
- (void)setStopReadRetriesAfterObservedStore:(BOOL)enabled;
- (BOOL)drainPendingUnloadsWithTimeout:(NSTimeInterval)timeout
                                 error:(NSError **)error;

@end

NS_ASSUME_NONNULL_END
