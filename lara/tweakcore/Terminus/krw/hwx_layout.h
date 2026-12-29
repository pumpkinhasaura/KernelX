#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

enum {
    HVKRWHWXNativeReadMapCount = 4,
    HVKRWHWXGenericReadPromotedMapCount = 2,
    HVKRWHWXGenericReadCommonMapCount = 2,
    HVKRWHWXGenericReadPlaneCount =
        HVKRWHWXGenericReadPromotedMapCount + HVKRWHWXGenericReadCommonMapCount,
    HVKRWHWXMaximumZeroMapPairs = 2,
};

// Resolved from the sealed HWX runtime section, symbol table, and relocation
// table. Offsets are file-relative and point at PlanarMap descriptions.
typedef struct {
    NSUInteger mapFileOffsets[HVKRWHWXNativeReadMapCount];
    NSUInteger commonInputIndex;
    NSUInteger vectorCapacityRecords;
} HVKRWHWXNativeReadLayout;

// The generic H16/H18 carrier promotes two ordinary maps into the compiler's
// existing two-member common group. Symbol relocations are file-relative.
typedef struct {
    NSUInteger promotedMapFileOffsets[HVKRWHWXGenericReadPromotedMapCount];
    NSUInteger promotedPrefixRelocationFileOffsets[
        HVKRWHWXGenericReadPromotedMapCount];
    NSUInteger promotedGroupRelocationFileOffsets[
        HVKRWHWXGenericReadPromotedMapCount];
    NSUInteger commonMapFileOffsets[HVKRWHWXGenericReadCommonMapCount];
    uint32_t commonSymbol;
    NSUInteger commonInputIndex;
    NSUInteger vectorCapacityRecords;
    NSUInteger sourceRunLength;
} HVKRWHWXGenericReadLayout;

typedef struct {
    NSUInteger pairCount;
    NSUInteger lowMapFileOffsets[HVKRWHWXMaximumZeroMapPairs];
    NSUInteger highMapFileOffsets[HVKRWHWXMaximumZeroMapPairs];
} HVKRWHWXZeroMapLayout;

FOUNDATION_EXPORT BOOL HVKRWHWXResolveNativeReadLayout(
    NSData *data,
    const uint32_t *requiredPlanes,
    HVKRWHWXNativeReadLayout *layout,
    NSString * _Nullable * _Nullable errorMessage);

FOUNDATION_EXPORT BOOL HVKRWHWXResolveGenericReadLayout(
    NSData *data,
    const uint32_t *requiredPlanes,
    HVKRWHWXGenericReadLayout *layout,
    NSString * _Nullable * _Nullable errorMessage);

FOUNDATION_EXPORT BOOL HVKRWHWXResolveZeroMapLayout(
    NSData *data,
    NSUInteger expectedPairCount,
    HVKRWHWXZeroMapLayout *layout,
    NSString * _Nullable * _Nullable errorMessage);

NS_ASSUME_NONNULL_END
