/*
 * SPDX-License-Identifier: BSD-2-Clause
 * The Apple Archive container of the dyld atlas (dyld_all_image_infos.compact_dyld_image_info).  The published
 * common/AAREncoder.cpp has its two encoders emptied, so a process built from it published an atlas of no bytes and
 * _dyld_process_info_create()/dyld_process_snapshot_create_for_process() failed on it.  This file takes its place.
 *
 * Layout read from the atlas of a process on macOS 26.7.2.  Per file:
 *   "AA01" u16 header size; TYP1 'F'; PATP u16 length, path; DATA 'A' u16 (or 'B' u32) length; XATA 'A' u16 34
 *   the data
 *   u32 34, "com.apple.dyld.crc32c\0", u32 size of the whole entry, u32 CRC-32C of the entry up to this word
 */
#include <string.h>
#include "AAREncoder.h"
#include "CRC32c.h"

static constexpr char     kCrcName[] = "com.apple.dyld.crc32c";
static constexpr uint32_t kXattrSize = 4 + sizeof(kCrcName) + 8;

static void append(ByteStream& output, const void* p, size_t size)
{
    output.insert(output.end(), (const std::byte*)p, (const std::byte*)p + size);
}

static void append16(ByteStream& output, uint16_t v) { append(output, &v, 2); }
static void append32(ByteStream& output, uint32_t v) { append(output, &v, 4); }

uint16_t AAREncoder::headerSize(const File& file) const
{
    size_t size = file.data.size();
    // magic, size, TYP1F, PATP, DATA, XATA
    return (uint16_t)(4 + 2 + 5 + 4 + 2 + strlen(file.path) + 4 + (size > 0xffff ? 4 : 2) + 4 + 2);
}

void AAREncoder::encodeFile(const File& file, ByteStream& output) const
{
    const size_t   start  = output.end() - output.begin();
    const size_t   size   = file.data.size();
    const uint16_t header = headerSize(file);
    append(output, "AA01", 4);
    append16(output, header);
    append(output, "TYP1FPATP", 9);
    append16(output, (uint16_t)strlen(file.path));
    append(output, file.path, strlen(file.path));
    if ( size > 0xffff ) {
        append(output, "DATB", 4);
        append32(output, (uint32_t)size);
    }
    else {
        append(output, "DATA", 4);
        append16(output, (uint16_t)size);
    }
    append(output, "XATA", 4);
    append16(output, kXattrSize);
    append(output, file.data.data(), size);
    append32(output, kXattrSize);
    append(output, kCrcName, sizeof(kCrcName));
    append32(output, (uint32_t)(header + size + kXattrSize));
    append32(output, crc32c(&*output.begin() + start, (output.end() - output.begin()) - start));
}

// dyld adds files only
uint16_t AAREncoder::headerSize(const Link&) const { return 0; }
void AAREncoder::encodeLink(const Link&, ByteStream&) const {}

AAREncoder::AAREncoder(lsl::Allocator& allocator) : _allocator(&allocator), _files(allocator), _links(allocator) {}

AAREncoder::~AAREncoder()
{
    for (auto& file : _files)
        _allocator->free((void*)file.path);
    for (auto& link : _links) {
        _allocator->free((void*)link.to);
        _allocator->free((void*)link.from);
    }
}

static char* copyString(lsl::Allocator& allocator, std::string_view s)
{
    char* result = (char*)allocator.malloc(s.size() + 1);
    memcpy(result, s.data(), s.size());
    result[s.size()] = 0;
    return result;
}

void AAREncoder::addFile(std::string_view path, std::span<std::byte> data)
{
    _files.push_back({ copyString(*_allocator, path), data });
}

void AAREncoder::addSymLink(std::string_view from, std::string_view to)
{
    _links.push_back({ copyString(*_allocator, from), copyString(*_allocator, to) });
}

void AAREncoder::encode(ByteStream& output) const
{
    for (const auto& link : _links)
        encodeLink(link, output);
    for (const auto& file : _files)
        encodeFile(file, output);
}

// libdyld reads the compact info out of another process's atlas with this (Apple's is in the closed Dyld.framework):
// the data of "process.cinfo" replaces the archive in buffer
extern "C" __attribute__((visibility("hidden"))) const bool unwrapCompactInfo(void* buffer, uint64_t* size)
{
    static constexpr char name[] = "process.cinfo";
    const uint8_t* b = (const uint8_t*)buffer;
    uint64_t left = *size;
    while ( left >= 6 && memcmp(b, "AA01", 4) == 0 ) {
        uint16_t header;
        memcpy(&header, b + 4, 2);
        if ( header < 6 || header > left )
            break;
        uint64_t dataSize = 0, xattrSize = 0;
        bool found = false;
        for (const uint8_t* f = b + 6; f + 4 < b + header; ) {
            const uint8_t type = f[3];
            const uint8_t* v = f + 4;
            const size_t width = (type == '1') ? 1 : (type == 'P' || type == 'A') ? 2 : (type == 'B') ? 4 : 0;
            if ( width == 0 || v + width > b + header )
                return false;
            uint32_t n = 0;
            memcpy(&n, v, width);
            if ( memcmp(f, "DAT", 3) == 0 )
                dataSize = n;
            else if ( memcmp(f, "XAT", 3) == 0 )
                xattrSize = n;
            f = v + width;
            if ( type == 'P' ) {
                if ( f + n > b + header )
                    return false;
                if ( n == sizeof(name) - 1 && memcmp(f, name, n) == 0 )
                    found = true;
                f += n;
            }
        }
        const uint64_t entry = header + dataSize + xattrSize;
        if ( entry > left )
            break;
        if ( found ) {
            memmove(buffer, b + header, dataSize);
            *size = dataSize;
            return true;
        }
        b += entry;
        left -= entry;
    }
    return false;
}
