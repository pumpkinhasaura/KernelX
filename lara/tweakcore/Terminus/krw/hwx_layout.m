#import "hwx_layout.h"

#import <stdlib.h>
#import <string.h>

static const uint32_t kHWXMagic64 = 0xbeefface;
static const uint32_t kHWXCPUType = 0x80;
static const uint32_t kLCSegment64 = 0x19;
static const uint32_t kLCSymtab = 0x02;

static const uint64_t kMachHeader64Size = 0x20;
static const uint64_t kSegmentCommand64Size = 0x48;
static const uint64_t kSection64Size = 0x50;
static const uint64_t kNList64Size = 0x10;
static const uint64_t kRelocationSize = 0x08;
static const uint64_t kPlanarMapMinimumSize = 0xdc;

static const uint32_t kMaximumLoadCommands = 128;
static const uint32_t kMaximumSectionsPerSegment = 256;
static const uint32_t kMaximumSymbols = 4096;
static const uint32_t kMaximumRelocations = 16384;
enum { kMaximumPlanarMaps = 512 };

typedef struct {
    const uint8_t *bytes;
    uint64_t length;
} HVKRWHWXReader;

typedef struct {
    uint32_t address;
    uint32_t info;
    NSUInteger fileOffset;
} HVKRWHWXRelocation;

typedef struct {
    NSUInteger fileOffset;
    uint64_t runtimeOffset;
    uint32_t mapType;
    uint32_t plane;
    uint32_t assignment;
    uint32_t additive;
    uint32_t selfSymbol;
    uint32_t prefixSymbol;
    uint32_t groupSymbol;
    uint64_t prefixValue;
} HVKRWHWXPlanarMap;

typedef struct {
    HVKRWHWXReader reader;
    uint64_t runtimeFileOffset;
    uint64_t runtimeSize;
    uint64_t runtimeAddress;
    uint64_t *symbolValues;
    const char **symbolNames;
    uint32_t symbolCount;
    HVKRWHWXRelocation *relocations;
    uint32_t relocationCount;
    HVKRWHWXPlanarMap *maps;
    NSUInteger mapCount;
} HVKRWHWXParsedImage;

static BOOL HVKRWHWXFail(NSString * _Nullable * _Nullable errorMessage,
                       NSString *message) {
    if (errorMessage) *errorMessage = message;
    return NO;
}

static BOOL HVKRWHWXRange(const HVKRWHWXReader *reader,
                        uint64_t offset,
                        uint64_t size) {
    return offset <= reader->length && size <= reader->length - offset;
}

static BOOL HVKRWHWXRead32(const HVKRWHWXReader *reader,
                         uint64_t offset,
                         uint32_t *value) {
    if (!HVKRWHWXRange(reader, offset, sizeof(*value))) return NO;
    memcpy(value, reader->bytes + offset, sizeof(*value));
    return YES;
}

static BOOL HVKRWHWXRead64(const HVKRWHWXReader *reader,
                         uint64_t offset,
                         uint64_t *value) {
    if (!HVKRWHWXRange(reader, offset, sizeof(*value))) return NO;
    memcpy(value, reader->bytes + offset, sizeof(*value));
    return YES;
}

static BOOL HVKRWHWXFixedNameEquals(const HVKRWHWXReader *reader,
                                  uint64_t offset,
                                  const char *name) {
    char expected[16] = {0};
    const size_t length = strlen(name);
    if (length >= sizeof(expected) ||
        !HVKRWHWXRange(reader, offset, sizeof(expected))) {
        return NO;
    }
    memcpy(expected, name, length);
    return memcmp(reader->bytes + offset, expected, sizeof(expected)) == 0;
}

static void HVKRWHWXDestroyParsedImage(HVKRWHWXParsedImage *image) {
    if (!image) return;
    free(image->symbolValues);
    free(image->symbolNames);
    free(image->relocations);
    free(image->maps);
    memset(image, 0, sizeof(*image));
}

static const HVKRWHWXRelocation *HVKRWHWXFindRelocation(
    const HVKRWHWXParsedImage *image, uint64_t address) {
    if (address > UINT32_MAX) return NULL;
    uint32_t low = 0;
    uint32_t high = image->relocationCount;
    while (low < high) {
        uint32_t middle = low + (high - low) / 2;
        uint32_t candidate = image->relocations[middle].address;
        if (candidate < address) {
            low = middle + 1;
        } else {
            high = middle;
        }
    }
    if (low >= image->relocationCount ||
        image->relocations[low].address != (uint32_t)address) {
        return NULL;
    }
    return &image->relocations[low];
}

static BOOL HVKRWHWXRelocationMatches(const HVKRWHWXParsedImage *image,
                                    uint64_t address,
                                    uint32_t symbol) {
    const HVKRWHWXRelocation *relocation =
        HVKRWHWXFindRelocation(image, address);
    if (!relocation) return NO;
    uint32_t info = relocation->info;
    return (info >> 24) == 0x0d &&
        (info & 0x00ffffffU) == symbol;
}

static BOOL HVKRWHWXParseImage(NSData *data,
                             HVKRWHWXParsedImage *image,
                             NSString * _Nullable * _Nullable errorMessage) {
    memset(image, 0, sizeof(*image));
    image->reader.bytes = data.bytes;
    image->reader.length = data.length;
    const HVKRWHWXReader *reader = &image->reader;

    uint32_t magic = 0;
    uint32_t cpuType = 0;
    uint32_t commandCount = 0;
    uint32_t commandBytes = 0;
    if (!HVKRWHWXRead32(reader, 0, &magic) ||
        !HVKRWHWXRead32(reader, 4, &cpuType) ||
        !HVKRWHWXRead32(reader, 16, &commandCount) ||
        !HVKRWHWXRead32(reader, 20, &commandBytes) ||
        magic != kHWXMagic64 || cpuType != kHWXCPUType) {
        return HVKRWHWXFail(errorMessage, @"invalid HWX 64-bit header");
    }
    if (commandCount == 0 || commandCount > kMaximumLoadCommands ||
        commandBytes > reader->length - MIN(reader->length,
                                             kMachHeader64Size)) {
        return HVKRWHWXFail(errorMessage, @"invalid HWX load-command bounds");
    }
    uint64_t commandsEnd = kMachHeader64Size + commandBytes;
    if (!HVKRWHWXRange(reader, kMachHeader64Size, commandBytes)) {
        return HVKRWHWXFail(errorMessage, @"HWX load commands exceed file");
    }

    uint32_t runtimeMatches = 0;
    uint64_t relocationFileOffset = 0;
    uint32_t relocationCount = 0;
    uint32_t symtabMatches = 0;
    uint64_t symbolFileOffset = 0;
    uint32_t symbolCount = 0;
    uint64_t stringFileOffset = 0;
    uint32_t stringSize = 0;
    uint64_t cursor = kMachHeader64Size;
    for (uint32_t index = 0; index < commandCount; ++index) {
        uint32_t command = 0;
        uint32_t commandSize = 0;
        if (!HVKRWHWXRead32(reader, cursor, &command) ||
            !HVKRWHWXRead32(reader, cursor + 4, &commandSize) ||
            commandSize < 8 || (commandSize & 7) != 0 ||
            commandSize > commandsEnd - cursor) {
            return HVKRWHWXFail(errorMessage,
                              @"invalid HWX load command");
        }
        if (command == kLCSegment64) {
            uint32_t sectionCount = 0;
            if (commandSize < kSegmentCommand64Size ||
                !HVKRWHWXRead32(reader, cursor + 64, &sectionCount) ||
                sectionCount > kMaximumSectionsPerSegment ||
                sectionCount >
                    (commandSize - kSegmentCommand64Size) /
                        kSection64Size) {
                return HVKRWHWXFail(errorMessage,
                                  @"invalid HWX segment section table");
            }
            const BOOL runtimeSegment = HVKRWHWXFixedNameEquals(
                reader, cursor + 8, "__RUNTIME");
            for (uint32_t sectionIndex = 0;
                 sectionIndex < sectionCount; ++sectionIndex) {
                uint64_t section = cursor + kSegmentCommand64Size +
                    (uint64_t)sectionIndex * kSection64Size;
                if (!runtimeSegment ||
                    !HVKRWHWXFixedNameEquals(reader, section, "__runtime") ||
                    !HVKRWHWXFixedNameEquals(reader, section + 16,
                                            "__RUNTIME")) {
                    continue;
                }
                uint32_t fileOffset = 0;
                uint32_t relocationOffset = 0;
                uint32_t count = 0;
                uint64_t address = 0;
                uint64_t size = 0;
                if (!HVKRWHWXRead64(reader, section + 32, &address) ||
                    !HVKRWHWXRead64(reader, section + 40, &size) ||
                    !HVKRWHWXRead32(reader, section + 48, &fileOffset) ||
                    !HVKRWHWXRead32(reader, section + 56,
                                  &relocationOffset) ||
                    !HVKRWHWXRead32(reader, section + 60, &count)) {
                    return HVKRWHWXFail(errorMessage,
                                      @"truncated HWX runtime section");
                }
                ++runtimeMatches;
                image->runtimeFileOffset = fileOffset;
                image->runtimeSize = size;
                image->runtimeAddress = address;
                relocationFileOffset = relocationOffset;
                relocationCount = count;
            }
        } else if (command == kLCSymtab) {
            uint32_t symbols = 0;
            uint32_t symbolOffset = 0;
            uint32_t stringOffset = 0;
            uint32_t strings = 0;
            if (commandSize < 24 ||
                !HVKRWHWXRead32(reader, cursor + 8, &symbolOffset) ||
                !HVKRWHWXRead32(reader, cursor + 12, &symbols) ||
                !HVKRWHWXRead32(reader, cursor + 16, &stringOffset) ||
                !HVKRWHWXRead32(reader, cursor + 20, &strings)) {
                return HVKRWHWXFail(errorMessage,
                                  @"truncated HWX symbol command");
            }
            ++symtabMatches;
            symbolFileOffset = symbolOffset;
            symbolCount = symbols;
            stringFileOffset = stringOffset;
            stringSize = strings;
        }
        cursor += commandSize;
    }
    if (cursor != commandsEnd) {
        return HVKRWHWXFail(errorMessage,
                          @"HWX load-command size mismatch");
    }
    if (runtimeMatches != 1 || symtabMatches != 1) {
        return HVKRWHWXFail(errorMessage,
                          @"HWX requires one runtime section and symtab");
    }
    if (image->runtimeSize < kPlanarMapMinimumSize ||
        !HVKRWHWXRange(reader, image->runtimeFileOffset,
                     image->runtimeSize)) {
        return HVKRWHWXFail(errorMessage,
                          @"HWX runtime section exceeds file");
    }
    if (symbolCount == 0 || symbolCount > kMaximumSymbols ||
        symbolCount > (reader->length -
                       MIN(reader->length, symbolFileOffset)) /
            kNList64Size ||
        !HVKRWHWXRange(reader, symbolFileOffset,
                     (uint64_t)symbolCount * kNList64Size) ||
        stringSize == 0 ||
        !HVKRWHWXRange(reader, stringFileOffset, stringSize)) {
        return HVKRWHWXFail(errorMessage,
                          @"invalid HWX symbol or string table");
    }
    if (relocationCount == 0 ||
        relocationCount > kMaximumRelocations ||
        !HVKRWHWXRange(reader, relocationFileOffset,
                     (uint64_t)relocationCount * kRelocationSize)) {
        return HVKRWHWXFail(errorMessage,
                          @"invalid HWX runtime relocation table");
    }

    image->symbolValues = calloc(symbolCount, sizeof(*image->symbolValues));
    image->symbolNames = calloc(symbolCount, sizeof(*image->symbolNames));
    image->relocations = calloc(relocationCount,
                                sizeof(*image->relocations));
    image->maps = calloc(kMaximumPlanarMaps, sizeof(*image->maps));
    if (!image->symbolValues || !image->symbolNames ||
        !image->relocations || !image->maps) {
        HVKRWHWXDestroyParsedImage(image);
        return HVKRWHWXFail(errorMessage,
                          @"HWX layout allocation failed");
    }
    image->symbolCount = symbolCount;
    image->relocationCount = relocationCount;

    for (uint32_t index = 0; index < symbolCount; ++index) {
        uint64_t symbol = symbolFileOffset +
            (uint64_t)index * kNList64Size;
        uint32_t stringIndex = 0;
        if (!HVKRWHWXRead32(reader, symbol, &stringIndex) ||
            stringIndex >= stringSize ||
            !memchr(reader->bytes + stringFileOffset + stringIndex, 0,
                    stringSize - stringIndex) ||
            !HVKRWHWXRead64(reader, symbol + 8,
                          &image->symbolValues[index])) {
            HVKRWHWXDestroyParsedImage(image);
            return HVKRWHWXFail(errorMessage,
                              @"invalid HWX symbol record");
        }
        image->symbolNames[index] = (const char *)reader->bytes +
            stringFileOffset + stringIndex;
    }

    for (uint32_t index = 0; index < relocationCount; ++index) {
        uint64_t relocation = relocationFileOffset +
            (uint64_t)index * kRelocationSize;
        if (!HVKRWHWXRead32(reader, relocation,
                          &image->relocations[index].address) ||
            !HVKRWHWXRead32(reader, relocation + 4,
                          &image->relocations[index].info) ||
            image->relocations[index].address >= image->runtimeSize ||
            (index != 0 &&
             image->relocations[index - 1].address >=
                image->relocations[index].address)) {
            HVKRWHWXDestroyParsedImage(image);
            return HVKRWHWXFail(errorMessage,
                              @"invalid or unsorted HWX relocation");
        }
        image->relocations[index].fileOffset = (NSUInteger)relocation;
    }

    for (uint64_t runtimeOffset = 0;
         runtimeOffset <= image->runtimeSize - kPlanarMapMinimumSize;
         runtimeOffset += 4) {
        const uint64_t fileOffset = image->runtimeFileOffset +
            runtimeOffset;
        uint32_t sizeWords = 0;
        uint32_t opcode = 0;
        uint32_t mapType = 0;
        if (!HVKRWHWXRead32(reader, fileOffset + 4, &sizeWords) ||
            sizeWords < kPlanarMapMinimumSize / 4 ||
            (uint64_t)sizeWords * 4 > image->runtimeSize - runtimeOffset ||
            !HVKRWHWXRead32(reader, fileOffset + 0x24, &opcode) ||
            opcode != 4 ||
            !HVKRWHWXRead32(reader, fileOffset + 0x34, &mapType)) {
            continue;
        }
        const uint32_t family = mapType >> 16;
        if (family != 6 && family != 7 && family != 8) continue;

        uint32_t selfSymbol = 0;
        uint32_t prefixSymbol = 0;
        uint32_t groupSymbol = 0;
        if (!HVKRWHWXRead32(reader, fileOffset + 0x1c, &selfSymbol) ||
            !HVKRWHWXRead32(reader, fileOffset + 0x58, &prefixSymbol) ||
            !HVKRWHWXRead32(reader, fileOffset + 0xd8, &groupSymbol) ||
            selfSymbol >= symbolCount || prefixSymbol >= symbolCount ||
            groupSymbol >= symbolCount) {
            continue;
        }
        uint64_t expectedSymbolValue = 0;
        if (__builtin_add_overflow(image->runtimeAddress, runtimeOffset,
                                   &expectedSymbolValue) ||
            image->symbolValues[selfSymbol] != expectedSymbolValue ||
            !HVKRWHWXRelocationMatches(image, runtimeOffset + 0x1c,
                                     selfSymbol) ||
            !HVKRWHWXRelocationMatches(image, runtimeOffset + 0x58,
                                     prefixSymbol) ||
            !HVKRWHWXRelocationMatches(image, runtimeOffset + 0xd8,
                                     groupSymbol)) {
            continue;
        }
        if (image->mapCount >= kMaximumPlanarMaps) {
            HVKRWHWXDestroyParsedImage(image);
            return HVKRWHWXFail(errorMessage,
                              @"too many HWX PlanarMaps");
        }
        for (NSUInteger prior = 0; prior < image->mapCount; ++prior) {
            if (image->maps[prior].selfSymbol == selfSymbol) {
                HVKRWHWXDestroyParsedImage(image);
                return HVKRWHWXFail(errorMessage,
                                  @"duplicate HWX PlanarMap symbol");
            }
        }
        HVKRWHWXPlanarMap *map = &image->maps[image->mapCount++];
        map->fileOffset = (NSUInteger)fileOffset;
        map->runtimeOffset = runtimeOffset;
        map->mapType = mapType;
        map->selfSymbol = selfSymbol;
        map->prefixSymbol = prefixSymbol;
        map->groupSymbol = groupSymbol;
        map->prefixValue = image->symbolValues[prefixSymbol];
        if (!HVKRWHWXRead32(reader, fileOffset + 0x64, &map->plane) ||
            !HVKRWHWXRead32(reader, fileOffset + 0x9c,
                          &map->assignment) ||
            !HVKRWHWXRead32(reader, fileOffset + 0xb8, &map->additive)) {
            HVKRWHWXDestroyParsedImage(image);
            return HVKRWHWXFail(errorMessage,
                              @"truncated HWX PlanarMap");
        }
    }
    if (image->mapCount == 0) {
        HVKRWHWXDestroyParsedImage(image);
        return HVKRWHWXFail(errorMessage,
                          @"HWX contains no verified PlanarMaps");
    }
    return YES;
}

static int HVKRWHWXCompareInputMaps(const void *leftValue,
                                  const void *rightValue) {
    const HVKRWHWXPlanarMap *left = leftValue;
    const HVKRWHWXPlanarMap *right = rightValue;
#define HVKRWHWX_COMPARE_FIELD(field) \
    do { \
        if (left->field < right->field) return -1; \
        if (left->field > right->field) return 1; \
    } while (0)
    HVKRWHWX_COMPARE_FIELD(prefixValue);
    HVKRWHWX_COMPARE_FIELD(groupSymbol);
    HVKRWHWX_COMPARE_FIELD(plane);
    HVKRWHWX_COMPARE_FIELD(mapType);
    HVKRWHWX_COMPARE_FIELD(runtimeOffset);
#undef HVKRWHWX_COMPARE_FIELD
    return 0;
}

static int HVKRWHWXCompareRuntimeOffsets(const void *leftValue,
                                       const void *rightValue) {
    const HVKRWHWXPlanarMap *left = leftValue;
    const HVKRWHWXPlanarMap *right = rightValue;
    if (left->runtimeOffset < right->runtimeOffset) return -1;
    if (left->runtimeOffset > right->runtimeOffset) return 1;
    return 0;
}

BOOL HVKRWHWXResolveNativeReadLayout(
    NSData *data,
    const uint32_t *requiredPlanes,
    HVKRWHWXNativeReadLayout *layout,
    NSString * _Nullable * _Nullable errorMessage) {
    if (layout) memset(layout, 0, sizeof(*layout));
    if (!data || !requiredPlanes || !layout) {
        return HVKRWHWXFail(errorMessage,
                          @"native read layout arguments are invalid");
    }
    for (NSUInteger left = 0; left < HVKRWHWXNativeReadMapCount; ++left) {
        for (NSUInteger right = left + 1;
             right < HVKRWHWXNativeReadMapCount; ++right) {
            if (requiredPlanes[left] == requiredPlanes[right]) {
                return HVKRWHWXFail(errorMessage,
                                  @"native read planes are not distinct");
            }
        }
    }

    HVKRWHWXParsedImage image;
    if (!HVKRWHWXParseImage(data, &image, errorMessage)) return NO;
    HVKRWHWXPlanarMap *inputs = calloc(image.mapCount, sizeof(*inputs));
    if (!inputs) {
        HVKRWHWXDestroyParsedImage(&image);
        return HVKRWHWXFail(errorMessage,
                          @"native read map allocation failed");
    }
    NSUInteger inputCount = 0;
    for (NSUInteger index = 0; index < image.mapCount; ++index) {
        uint32_t family = image.maps[index].mapType >> 16;
        if (family == 6 || family == 8) {
            inputs[inputCount++] = image.maps[index];
        }
    }
    qsort(inputs, inputCount, sizeof(*inputs), HVKRWHWXCompareInputMaps);
    for (NSUInteger index = 1; index < inputCount; ++index) {
        if (inputs[index - 1].prefixValue == inputs[index].prefixValue) {
            free(inputs);
            HVKRWHWXDestroyParsedImage(&image);
            return HVKRWHWXFail(errorMessage,
                              @"native read prefix order is ambiguous");
        }
    }

    NSUInteger matchCount = 0;
    HVKRWHWXNativeReadLayout candidate = {0};
    for (NSUInteger start = 0; start < inputCount; ++start) {
        const uint32_t group = inputs[start].groupSymbol;
        BOOL groupSeen = NO;
        for (NSUInteger prior = 0; prior < start; ++prior) {
            if (inputs[prior].groupSymbol == group) {
                groupSeen = YES;
                break;
            }
        }
        if (groupSeen) continue;

        NSUInteger memberCount = 0;
        NSUInteger first = NSNotFound;
        NSUInteger last = NSNotFound;
        BOOL matchedPlane[HVKRWHWXNativeReadMapCount] = {NO};
        NSUInteger offsets[HVKRWHWXNativeReadMapCount] = {0};
        HVKRWHWXPlanarMap ordered[HVKRWHWXNativeReadMapCount] = {0};
        for (NSUInteger index = start; index < inputCount; ++index) {
            if (inputs[index].groupSymbol != group) continue;
            if (memberCount < HVKRWHWXNativeReadMapCount) {
                ordered[memberCount] = inputs[index];
            }
            ++memberCount;
            if (first == NSNotFound) first = index;
            last = index;
            for (NSUInteger planeIndex = 0;
                 planeIndex < HVKRWHWXNativeReadMapCount; ++planeIndex) {
                if (inputs[index].plane == requiredPlanes[planeIndex] &&
                    !matchedPlane[planeIndex]) {
                    matchedPlane[planeIndex] = YES;
                    offsets[planeIndex] = inputs[index].fileOffset;
                    break;
                }
            }
        }
        if (memberCount != HVKRWHWXNativeReadMapCount ||
            first == NSNotFound || last - first + 1 != memberCount) {
            continue;
        }
        BOOL allPlanes = YES;
        BOOL allSealed = YES;
        for (NSUInteger index = 0;
             index < HVKRWHWXNativeReadMapCount; ++index) {
            allPlanes &= matchedPlane[index];
            allSealed &= ordered[index].assignment == 0 &&
                ordered[index].additive == 0;
        }
        if (!allPlanes || !allSealed ||
            ordered[0].plane == ordered[1].plane) {
            continue;
        }
        BOOL classifierProcessesAll = YES;
        for (NSUInteger index = 1;
             index < HVKRWHWXNativeReadMapCount; ++index) {
            uint32_t subtype = ordered[index].mapType & 0xffff;
            uint32_t previousSubtype = ordered[index - 1].mapType & 0xffff;
            if (ordered[index].plane == ordered[index - 1].plane &&
                subtype != previousSubtype) {
                classifierProcessesAll = NO;
                break;
            }
        }
        if (!classifierProcessesAll) continue;

        NSUInteger capacity = 1;
        while (capacity < first + 1) {
            if (capacity > NSUIntegerMax / 2) {
                classifierProcessesAll = NO;
                break;
            }
            capacity *= 2;
        }
        if (!classifierProcessesAll || first > NSUIntegerMax / 0x80 ||
            capacity > NSUIntegerMax / 0x80) {
            continue;
        }
        const NSUInteger vectorBytes = capacity * 0x80;
        BOOL destinationsFit = YES;
        for (NSUInteger index = 0;
             index < HVKRWHWXNativeReadMapCount; ++index) {
            uint64_t destination = (uint64_t)first * 0x80 + 0x50 +
                (uint64_t)ordered[index].plane * 4;
            if (destination > NSUIntegerMax ||
                destination + 4 > vectorBytes) {
                destinationsFit = NO;
                break;
            }
        }
        if (!destinationsFit) continue;

        ++matchCount;
        memcpy(candidate.mapFileOffsets, offsets, sizeof(offsets));
        candidate.commonInputIndex = first;
        candidate.vectorCapacityRecords = capacity;
    }
    free(inputs);
    HVKRWHWXDestroyParsedImage(&image);
    if (matchCount != 1) {
        return HVKRWHWXFail(errorMessage,
            [NSString stringWithFormat:
                @"native read layout is not unique (matches=%lu)",
                (unsigned long)matchCount]);
    }
    *layout = candidate;
    return YES;
}

static BOOL HVKRWHWXParseIndexedGroupName(const char *name,
                                        char *prefix,
                                        NSUInteger *digitCount,
                                        uint32_t *number) {
    if (!name || !name[0] || !name[1] ||
        !((name[0] >= 'a' && name[0] <= 'z') ||
          (name[0] >= 'A' && name[0] <= 'Z'))) {
        return NO;
    }
    uint64_t value = 0;
    NSUInteger digits = 0;
    for (const char *cursor = name + 1; *cursor; ++cursor) {
        if (*cursor < '0' || *cursor > '9' || digits >= 9) return NO;
        value = value * 10 + (uint32_t)(*cursor - '0');
        if (value > UINT32_MAX) return NO;
        ++digits;
    }
    if (digits < 2) return NO;
    if (prefix) *prefix = name[0];
    if (digitCount) *digitCount = digits;
    if (number) *number = (uint32_t)value;
    return YES;
}

static BOOL HVKRWHWXIndexedOrdinaryMap(const HVKRWHWXParsedImage *image,
                                     NSUInteger index,
                                     char *prefix,
                                     NSUInteger *digitCount,
                                     uint32_t *number) {
    if (index >= image->mapCount) return NO;
    const HVKRWHWXPlanarMap *map = &image->maps[index];
    if (map->mapType != 0x00060001 ||
        map->prefixSymbol != map->groupSymbol ||
        map->assignment == 0 || map->assignment != map->additive) {
        return NO;
    }
    return HVKRWHWXParseIndexedGroupName(
        image->symbolNames[map->groupSymbol], prefix, digitCount, number);
}

BOOL HVKRWHWXResolveGenericReadLayout(
    NSData *data,
    const uint32_t *requiredPlanes,
    HVKRWHWXGenericReadLayout *layout,
    NSString * _Nullable * _Nullable errorMessage) {
    if (layout) memset(layout, 0, sizeof(*layout));
    if (!data || !requiredPlanes || !layout) {
        return HVKRWHWXFail(errorMessage,
                          @"generic read layout arguments are invalid");
    }
    for (NSUInteger left = 0;
         left < HVKRWHWXGenericReadPlaneCount; ++left) {
        for (NSUInteger right = left + 1;
             right < HVKRWHWXGenericReadPlaneCount; ++right) {
            if (requiredPlanes[left] == requiredPlanes[right]) {
                return HVKRWHWXFail(errorMessage,
                                  @"generic read planes are not distinct");
            }
        }
    }

    HVKRWHWXParsedImage image;
    if (!HVKRWHWXParseImage(data, &image, errorMessage)) return NO;

    NSUInteger commonMatchCount = 0;
    NSUInteger commonLowIndex = NSNotFound;
    NSUInteger commonHighIndex = NSNotFound;
    for (NSUInteger index = 0; index < image.mapCount; ++index) {
        const HVKRWHWXPlanarMap *low = &image.maps[index];
        if (low->mapType != 0x00080002 || low->additive != 0 ||
            low->prefixSymbol != low->groupSymbol) {
            continue;
        }
        NSUInteger groupCount = 0;
        NSUInteger highIndex = NSNotFound;
        for (NSUInteger member = 0; member < image.mapCount; ++member) {
            const HVKRWHWXPlanarMap *candidate = &image.maps[member];
            if (candidate->groupSymbol != low->groupSymbol) continue;
            ++groupCount;
            if (candidate->mapType == 0x00080001 &&
                candidate->additive == 0 &&
                candidate->prefixSymbol == candidate->groupSymbol) {
                if (highIndex != NSNotFound) {
                    highIndex = NSNotFound;
                    break;
                }
                highIndex = member;
            }
        }
        if (groupCount != HVKRWHWXGenericReadCommonMapCount ||
            highIndex == NSNotFound || highIndex != index + 1 ||
            low->plane == UINT32_MAX ||
            image.maps[highIndex].plane != low->plane + 1) {
            continue;
        }
        ++commonMatchCount;
        commonLowIndex = index;
        commonHighIndex = highIndex;
    }
    if (commonMatchCount != 1) {
        HVKRWHWXDestroyParsedImage(&image);
        return HVKRWHWXFail(errorMessage,
            [NSString stringWithFormat:
                @"generic read common pair is not unique (matches=%lu)",
                (unsigned long)commonMatchCount]);
    }

    const HVKRWHWXPlanarMap *commonLow = &image.maps[commonLowIndex];
    const char *commonName = image.symbolNames[commonLow->groupSymbol];
    if (!commonName || !*commonName) {
        HVKRWHWXDestroyParsedImage(&image);
        return HVKRWHWXFail(errorMessage,
                          @"generic read common group has no name");
    }

    NSUInteger runMatchCount = 0;
    NSUInteger selectedRunStart = NSNotFound;
    NSUInteger selectedRunEnd = NSNotFound;
    for (NSUInteger index = 0; index < commonLowIndex;) {
        char prefix = 0;
        NSUInteger digits = 0;
        uint32_t number = 0;
        if (!HVKRWHWXIndexedOrdinaryMap(&image, index, &prefix, &digits,
                                      &number)) {
            ++index;
            continue;
        }
        NSUInteger runStart = index;
        NSUInteger runEnd = index;
        uint32_t previousNumber = number;
        while (runEnd + 1 < commonLowIndex) {
            char nextPrefix = 0;
            NSUInteger nextDigits = 0;
            uint32_t nextNumber = 0;
            if (!HVKRWHWXIndexedOrdinaryMap(
                    &image, runEnd + 1, &nextPrefix, &nextDigits,
                    &nextNumber) || nextPrefix != prefix ||
                nextDigits != digits || previousNumber == 0 ||
                (uint64_t)nextNumber + 1 != previousNumber) {
                break;
            }
            ++runEnd;
            previousNumber = nextNumber;
        }
        const NSUInteger runLength = runEnd - runStart + 1;
        const char *firstName = image.symbolNames[
            image.maps[runStart].groupSymbol];
        const char *lastName = image.symbolNames[
            image.maps[runEnd].groupSymbol];
        if (runLength >= HVKRWHWXGenericReadPromotedMapCount &&
            strcmp(firstName, commonName) > 0 &&
            strcmp(lastName, commonName) > 0) {
            ++runMatchCount;
            selectedRunStart = runStart;
            selectedRunEnd = runEnd;
        }
        index = runEnd + 1;
    }
    if (runMatchCount != 1 || selectedRunStart == NSNotFound ||
        selectedRunEnd - selectedRunStart + 1 <
            HVKRWHWXGenericReadPromotedMapCount) {
        HVKRWHWXDestroyParsedImage(&image);
        return HVKRWHWXFail(errorMessage,
            [NSString stringWithFormat:
                @"generic read promotion run is not unique (matches=%lu)",
                (unsigned long)runMatchCount]);
    }

    uint32_t uniqueGroups[kMaximumPlanarMaps] = {0};
    const char *uniqueNames[kMaximumPlanarMaps] = {0};
    NSUInteger uniqueGroupCount = 0;
    for (NSUInteger index = 0; index < image.mapCount; ++index) {
        const HVKRWHWXPlanarMap *map = &image.maps[index];
        const uint32_t family = map->mapType >> 16;
        if (family != 6 && family != 8) continue;
        if (map->prefixSymbol != map->groupSymbol) {
            HVKRWHWXDestroyParsedImage(&image);
            return HVKRWHWXFail(errorMessage,
                @"generic read input prefix topology is unsupported");
        }
        const char *name = image.symbolNames[map->groupSymbol];
        if (!name || !*name) {
            HVKRWHWXDestroyParsedImage(&image);
            return HVKRWHWXFail(errorMessage,
                              @"generic read input group has no name");
        }
        BOOL seen = NO;
        for (NSUInteger group = 0; group < uniqueGroupCount; ++group) {
            if (uniqueGroups[group] == map->groupSymbol) {
                seen = YES;
                break;
            }
            if (strcmp(uniqueNames[group], name) == 0) {
                HVKRWHWXDestroyParsedImage(&image);
                return HVKRWHWXFail(errorMessage,
                    @"generic read group names are ambiguous");
            }
        }
        if (!seen) {
            uniqueGroups[uniqueGroupCount] = map->groupSymbol;
            uniqueNames[uniqueGroupCount] = name;
            ++uniqueGroupCount;
        }
    }
    NSUInteger commonInputIndex = 0;
    BOOL commonGroupSeen = NO;
    for (NSUInteger group = 0; group < uniqueGroupCount; ++group) {
        if (uniqueGroups[group] == commonLow->groupSymbol) {
            commonGroupSeen = YES;
        } else if (strcmp(uniqueNames[group], commonName) < 0) {
            ++commonInputIndex;
        }
    }
    const NSUInteger promotedLowIndex = selectedRunEnd - 1;
    const NSUInteger promotedHighIndex = selectedRunEnd;
    if (!commonGroupSeen ||
        strcmp(image.symbolNames[
                   image.maps[promotedLowIndex].groupSymbol],
               commonName) <= 0 ||
        strcmp(image.symbolNames[
                   image.maps[promotedHighIndex].groupSymbol],
               commonName) <= 0) {
        HVKRWHWXDestroyParsedImage(&image);
        return HVKRWHWXFail(errorMessage,
                          @"generic read promotion would shift common order");
    }

    NSUInteger capacity = 1;
    while (capacity < commonInputIndex + 1) {
        if (capacity > NSUIntegerMax / 2) {
            HVKRWHWXDestroyParsedImage(&image);
            return HVKRWHWXFail(errorMessage,
                              @"generic read vector capacity overflow");
        }
        capacity *= 2;
    }
    if (commonInputIndex > NSUIntegerMax / 0x80 ||
        capacity > NSUIntegerMax / 0x80) {
        HVKRWHWXDestroyParsedImage(&image);
        return HVKRWHWXFail(errorMessage,
                          @"generic read vector geometry overflow");
    }
    const NSUInteger vectorBytes = capacity * 0x80;
    for (NSUInteger index = 0;
         index < HVKRWHWXGenericReadPlaneCount; ++index) {
        uint64_t destination = (uint64_t)commonInputIndex * 0x80 + 0x50 +
            (uint64_t)requiredPlanes[index] * 4;
        if (destination > NSUIntegerMax ||
            destination + 4 > vectorBytes) {
            HVKRWHWXDestroyParsedImage(&image);
            return HVKRWHWXFail(errorMessage,
                @"generic read destination exceeds vector capacity");
        }
    }

    const NSUInteger promotedIndices[HVKRWHWXGenericReadPromotedMapCount] = {
        promotedLowIndex, promotedHighIndex,
    };
    for (NSUInteger index = 0;
         index < HVKRWHWXGenericReadPromotedMapCount; ++index) {
        const HVKRWHWXPlanarMap *map = &image.maps[promotedIndices[index]];
        const HVKRWHWXRelocation *prefixRelocation =
            HVKRWHWXFindRelocation(&image, map->runtimeOffset + 0x58);
        const HVKRWHWXRelocation *groupRelocation =
            HVKRWHWXFindRelocation(&image, map->runtimeOffset + 0xd8);
        if (!prefixRelocation || !groupRelocation ||
            !HVKRWHWXRelocationMatches(&image, map->runtimeOffset + 0x58,
                                     map->prefixSymbol) ||
            !HVKRWHWXRelocationMatches(&image, map->runtimeOffset + 0xd8,
                                     map->groupSymbol)) {
            HVKRWHWXDestroyParsedImage(&image);
            return HVKRWHWXFail(errorMessage,
                              @"generic read promotion relocation mismatch");
        }
        layout->promotedMapFileOffsets[index] = map->fileOffset;
        layout->promotedPrefixRelocationFileOffsets[index] =
            prefixRelocation->fileOffset;
        layout->promotedGroupRelocationFileOffsets[index] =
            groupRelocation->fileOffset;
    }
    layout->commonMapFileOffsets[0] = commonLow->fileOffset;
    layout->commonMapFileOffsets[1] =
        image.maps[commonHighIndex].fileOffset;
    layout->commonSymbol = commonLow->groupSymbol;
    layout->commonInputIndex = commonInputIndex;
    layout->vectorCapacityRecords = capacity;
    layout->sourceRunLength = selectedRunEnd - selectedRunStart + 1;
    HVKRWHWXDestroyParsedImage(&image);
    return YES;
}

BOOL HVKRWHWXResolveZeroMapLayout(
    NSData *data,
    NSUInteger expectedPairCount,
    HVKRWHWXZeroMapLayout *layout,
    NSString * _Nullable * _Nullable errorMessage) {
    if (layout) memset(layout, 0, sizeof(*layout));
    if (!data || !layout || expectedPairCount == 0 ||
        expectedPairCount > HVKRWHWXMaximumZeroMapPairs) {
        return HVKRWHWXFail(errorMessage,
                          @"zero-map layout arguments are invalid");
    }
    HVKRWHWXParsedImage image;
    if (!HVKRWHWXParseImage(data, &image, errorMessage)) return NO;

    HVKRWHWXPlanarMap lows[HVKRWHWXMaximumZeroMapPairs + 1] = {0};
    HVKRWHWXPlanarMap highs[HVKRWHWXMaximumZeroMapPairs + 1] = {0};
    NSUInteger lowCount = 0;
    NSUInteger highCount = 0;
    for (NSUInteger index = 0; index < image.mapCount; ++index) {
        HVKRWHWXPlanarMap map = image.maps[index];
        // The assignment is the field this primitive replaces. Stock H16
        // skeletons seal it to compiler pointer fragments, while the native
        // H11/H18 carriers start at zero. The additive must remain sealed.
        if (map.additive != 0) continue;
        if (map.mapType == 0x00080002 && map.plane == 105) {
            if (lowCount < HVKRWHWXMaximumZeroMapPairs + 1) {
                lows[lowCount] = map;
            }
            ++lowCount;
        } else if (map.mapType == 0x00080001 && map.plane == 106) {
            if (highCount < HVKRWHWXMaximumZeroMapPairs + 1) {
                highs[highCount] = map;
            }
            ++highCount;
        }
    }
    if (lowCount != expectedPairCount || highCount != expectedPairCount) {
        HVKRWHWXDestroyParsedImage(&image);
        return HVKRWHWXFail(errorMessage,
            [NSString stringWithFormat:
                @"zero-map topology mismatch (low=%lu high=%lu expected=%lu)",
                (unsigned long)lowCount, (unsigned long)highCount,
                (unsigned long)expectedPairCount]);
    }
    qsort(lows, lowCount, sizeof(*lows), HVKRWHWXCompareRuntimeOffsets);
    qsort(highs, highCount, sizeof(*highs), HVKRWHWXCompareRuntimeOffsets);
    const uint32_t group = lows[0].groupSymbol;
    for (NSUInteger index = 0; index < expectedPairCount; ++index) {
        const BOOL ordered = lows[index].runtimeOffset <
            highs[index].runtimeOffset &&
            (index + 1 == expectedPairCount ||
             highs[index].runtimeOffset < lows[index + 1].runtimeOffset);
        if (!ordered || lows[index].groupSymbol != group ||
            highs[index].groupSymbol != group) {
            HVKRWHWXDestroyParsedImage(&image);
            return HVKRWHWXFail(errorMessage,
                              @"zero-map pairs are not one ordered group");
        }
        layout->lowMapFileOffsets[index] = lows[index].fileOffset;
        layout->highMapFileOffsets[index] = highs[index].fileOffset;
    }
    layout->pairCount = expectedPairCount;
    HVKRWHWXDestroyParsedImage(&image);
    return YES;
}
