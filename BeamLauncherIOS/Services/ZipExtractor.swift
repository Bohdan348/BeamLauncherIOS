import Foundation
import Compression

enum ZipExtractorError: LocalizedError {
    case fileUnreadable
    case invalidZipFormat
    case unsupportedCompression(UInt16)
    case decompressionFailed(String)
    case unsafePath(String)
    case ioError(String)

    var errorDescription: String? {
        switch self {
        case .fileUnreadable:
            return "Не удалось открыть .zip архив для чтения."
        case .invalidZipFormat:
            return "Файл не является корректным ZIP-архивом (не найден End of Central Directory)."
        case .unsupportedCompression(let method):
            return "Неподдерживаемый метод сжатия ZIP (код \(method)). Поддерживаются Store (0) и Deflate (8)."
        case .decompressionFailed(let file):
            return "Ошибка распаковки файла: \(file)"
        case .unsafePath(let path):
            return "Обнаружен небезопасный путь в архиве: \(path)"
        case .ioError(let message):
            return "Ошибка записи на диск: \(message)"
        }
    }
}

struct ZipProgress: Sendable {
    let completedEntries: Int
    let totalEntries: Int
    let currentFileName: String

    var fraction: Double {
        guard totalEntries > 0 else { return 0 }
        return Double(completedEntries) / Double(totalEntries)
    }
}

/// Pure-Swift ZIP extractor backed by Apple's built-in `Compression` framework (no external dependencies).
/// Supports standard ZIP archives (Store & Deflate) with path-traversal protection and streaming decompression.
final class ZipExtractor {
    private struct CentralDirectoryEntry {
        let fileName: String
        let compressionMethod: UInt16
        let compressedSize: UInt64
        let uncompressedSize: UInt64
        let localHeaderOffset: UInt64
        let isDirectory: Bool
    }

    static func extract(
        zipURL: URL,
        to destinationURL: URL,
        progress: ((ZipProgress) -> Void)? = nil
    ) throws -> Int64 {
        guard let fileHandle = try? FileHandle(forReadingFrom: zipURL) else {
            throw ZipExtractorError.fileUnreadable
        }
        defer { try? fileHandle.close() }

        let fileSize = try fileHandle.seekToEnd()
        guard fileSize >= 22 else {
            throw ZipExtractorError.invalidZipFormat
        }

        let entries = try readCentralDirectory(fileHandle: fileHandle, fileSize: fileSize)
        let fm = FileManager.default
        try fm.createDirectory(at: destinationURL, withIntermediateDirectories: true)
        let canonicalDest = destinationURL.standardizedFileURL.path

        var totalExtractedBytes: Int64 = 0
        let totalCount = entries.count

        for (index, entry) in entries.enumerated() {
            let cleanRelativePath = entry.fileName.replacingOccurrences(of: "\\", with: "/")
            if cleanRelativePath.isEmpty || cleanRelativePath.hasPrefix("/") || cleanRelativePath.contains("..") {
                throw ZipExtractorError.unsafePath(entry.fileName)
            }

            let targetURL = destinationURL.appendingPathComponent(cleanRelativePath).standardizedFileURL
            guard targetURL.path == canonicalDest || targetURL.path.hasPrefix(canonicalDest + "/") else {
                throw ZipExtractorError.unsafePath(entry.fileName)
            }

            if entry.isDirectory {
                try fm.createDirectory(at: targetURL, withIntermediateDirectories: true)
            } else {
                let parentDir = targetURL.deletingLastPathComponent()
                try fm.createDirectory(at: parentDir, withIntermediateDirectories: true)

                let dataOffset = try readLocalHeaderDataOffset(
                    fileHandle: fileHandle,
                    localHeaderOffset: entry.localHeaderOffset
                )

                try fileHandle.seek(toOffset: dataOffset)
                let bytesWritten = try extractEntryData(
                    from: fileHandle,
                    compressedSize: entry.compressedSize,
                    compressionMethod: entry.compressionMethod,
                    to: targetURL,
                    entryName: entry.fileName
                )
                totalExtractedBytes += bytesWritten
            }

            progress?(ZipProgress(
                completedEntries: index + 1,
                totalEntries: totalCount,
                currentFileName: cleanRelativePath
            ))
        }

        return totalExtractedBytes
    }

    // MARK: - Central Directory Parsing

    private static func readCentralDirectory(
        fileHandle: FileHandle,
        fileSize: UInt64
    ) throws -> [CentralDirectoryEntry] {
        // EOCD can be up to 65557 bytes from the end (22 bytes fixed + 65535 comment)
        let tailLength = min(fileSize, 65557)
        let tailStart = fileSize - tailLength
        try fileHandle.seek(toOffset: tailStart)
        let tailData = try fileHandle.read(upToCount: Int(tailLength)) ?? Data()

        guard let eocdOffsetInTail = findEOCD(in: tailData) else {
            throw ZipExtractorError.invalidZipFormat
        }

        let cdEntryCount16 = tailData.readUInt16LE(at: eocdOffsetInTail + 10)
        let cdSize32 = tailData.readUInt32LE(at: eocdOffsetInTail + 12)
        let cdOffset32 = tailData.readUInt32LE(at: eocdOffsetInTail + 16)

        var cdOffset = UInt64(cdOffset32)
        var cdSize = UInt64(cdSize32)
        var entryCount = UInt64(cdEntryCount16)

        // Check ZIP64 EOCD Locator if 32-bit fields are saturated
        if cdOffset32 == 0xFFFFFFFF || cdSize32 == 0xFFFFFFFF || cdEntryCount16 == 0xFFFF {
            let eocdAbsoluteOffset = tailStart + UInt64(eocdOffsetInTail)
            if eocdAbsoluteOffset >= 20 {
                try fileHandle.seek(toOffset: eocdAbsoluteOffset - 20)
                let locator = try fileHandle.read(upToCount: 20) ?? Data()
                if locator.count == 20 && locator.readUInt32LE(at: 0) == 0x07064b50 {
                    let zip64EOCDOffset = locator.readUInt64LE(at: 8)
                    try fileHandle.seek(toOffset: zip64EOCDOffset)
                    let zip64EOCD = try fileHandle.read(upToCount: 56) ?? Data()
                    if zip64EOCD.count == 56 && zip64EOCD.readUInt32LE(at: 0) == 0x06064b50 {
                        entryCount = zip64EOCD.readUInt64LE(at: 32)
                        cdSize = zip64EOCD.readUInt64LE(at: 40)
                        cdOffset = zip64EOCD.readUInt64LE(at: 48)
                    }
                }
            }
        }

        guard cdOffset + cdSize <= fileSize else {
            throw ZipExtractorError.invalidZipFormat
        }

        try fileHandle.seek(toOffset: cdOffset)
        let cdData = try fileHandle.read(upToCount: Int(cdSize)) ?? Data()
        guard cdData.count == Int(cdSize) else {
            throw ZipExtractorError.invalidZipFormat
        }

        var entries: [CentralDirectoryEntry] = []
        entries.reserveCapacity(Int(min(entryCount, 100_000)))

        var cursor = 0
        while cursor + 46 <= cdData.count {
            let sig = cdData.readUInt32LE(at: cursor)
            guard sig == 0x02014b50 else { break }

            let compressionMethod = cdData.readUInt16LE(at: cursor + 10)
            var compressedSize = UInt64(cdData.readUInt32LE(at: cursor + 20))
            var uncompressedSize = UInt64(cdData.readUInt32LE(at: cursor + 24))
            let nameLen = Int(cdData.readUInt16LE(at: cursor + 28))
            let extraLen = Int(cdData.readUInt16LE(at: cursor + 30))
            let commentLen = Int(cdData.readUInt16LE(at: cursor + 32))
            var localHeaderOffset = UInt64(cdData.readUInt32LE(at: cursor + 42))

            let nameStart = cursor + 46
            let extraStart = nameStart + nameLen
            let nextCursor = extraStart + extraLen + commentLen
            guard nextCursor <= cdData.count else { break }

            let nameData = cdData.subdata(in: nameStart..<extraStart)
            let fileName = String(data: nameData, encoding: .utf8)
                ?? String(data: nameData, encoding: .isoLatin1)
                ?? "unknown_\(entries.count)"

            // Parse ZIP64 extra field if needed
            if compressedSize == 0xFFFFFFFF || uncompressedSize == 0xFFFFFFFF || localHeaderOffset == 0xFFFFFFFF {
                let extraData = cdData.subdata(in: extraStart..<(extraStart + extraLen))
                parseZip64Extra(
                    extraData: extraData,
                    uncompressedSize: &uncompressedSize,
                    compressedSize: &compressedSize,
                    localHeaderOffset: &localHeaderOffset
                )
            }

            let isDir = fileName.hasSuffix("/") || fileName.hasSuffix("\\")
            entries.append(CentralDirectoryEntry(
                fileName: fileName,
                compressionMethod: compressionMethod,
                compressedSize: compressedSize,
                uncompressedSize: uncompressedSize,
                localHeaderOffset: localHeaderOffset,
                isDirectory: isDir
            ))

            cursor = nextCursor
        }

        return entries
    }

    private static func findEOCD(in data: Data) -> Int? {
        guard data.count >= 22 else { return nil }
        let start = data.count - 22
        for offset in stride(from: start, through: 0, by: -1) {
            if data[offset] == 0x50 &&
               data[offset + 1] == 0x4b &&
               data[offset + 2] == 0x05 &&
               data[offset + 3] == 0x06 {
                return offset
            }
        }
        return nil
    }

    private static func parseZip64Extra(
        extraData: Data,
        uncompressedSize: inout UInt64,
        compressedSize: inout UInt64,
        localHeaderOffset: inout UInt64
    ) {
        var pos = 0
        while pos + 4 <= extraData.count {
            let headerID = extraData.readUInt16LE(at: pos)
            let dataSize = Int(extraData.readUInt16LE(at: pos + 2))
            pos += 4
            guard pos + dataSize <= extraData.count else { break }

            if headerID == 0x0001 {
                var fieldPos = pos
                if uncompressedSize == 0xFFFFFFFF && fieldPos + 8 <= pos + dataSize {
                    uncompressedSize = extraData.readUInt64LE(at: fieldPos)
                    fieldPos += 8
                }
                if compressedSize == 0xFFFFFFFF && fieldPos + 8 <= pos + dataSize {
                    compressedSize = extraData.readUInt64LE(at: fieldPos)
                    fieldPos += 8
                }
                if localHeaderOffset == 0xFFFFFFFF && fieldPos + 8 <= pos + dataSize {
                    localHeaderOffset = extraData.readUInt64LE(at: fieldPos)
                }
                return
            }
            pos += dataSize
        }
    }

    private static func readLocalHeaderDataOffset(
        fileHandle: FileHandle,
        localHeaderOffset: UInt64
    ) throws -> UInt64 {
        try fileHandle.seek(toOffset: localHeaderOffset)
        let header = try fileHandle.read(upToCount: 30) ?? Data()
        guard header.count == 30, header.readUInt32LE(at: 0) == 0x04034b50 else {
            throw ZipExtractorError.invalidZipFormat
        }
        let nameLen = UInt64(header.readUInt16LE(at: 26))
        let extraLen = UInt64(header.readUInt16LE(at: 28))
        return localHeaderOffset + 30 + nameLen + extraLen
    }

    // MARK: - Streaming Extraction

    private static func extractEntryData(
        from fileHandle: FileHandle,
        compressedSize: UInt64,
        compressionMethod: UInt16,
        to targetURL: URL,
        entryName: String
    ) throws -> Int64 {
        FileManager.default.createFile(atPath: targetURL.path, contents: nil)
        guard let outHandle = try? FileHandle(forWritingTo: targetURL) else {
            throw ZipExtractorError.ioError("Не удалось создать файл \(entryName)")
        }
        defer { try? outHandle.close() }

        let chunkSize = 64 * 1024

        switch compressionMethod {
        case 0: // Stored (uncompressed)
            var remaining = compressedSize
            var written: Int64 = 0
            while remaining > 0 {
                let toRead = Int(min(remaining, UInt64(chunkSize)))
                guard let chunk = try fileHandle.read(upToCount: toRead), !chunk.isEmpty else {
                    break
                }
                try outHandle.write(contentsOf: chunk)
                remaining -= UInt64(chunk.count)
                written += Int64(chunk.count)
            }
            return written

        case 8: // Deflate (raw RFC 1951 — matches COMPRESSION_ZLIB)
            if compressedSize == 0 { return 0 }

            let dummy = UnsafeMutablePointer<UInt8>.allocate(capacity: 1)
            defer { dummy.deallocate() }

            var stream = compression_stream(
                dst_ptr: dummy,
                dst_size: 0,
                src_ptr: UnsafePointer(dummy),
                src_size: 0,
                state: nil
            )
            let initStatus = compression_stream_init(&stream, COMPRESSION_STREAM_DECODE, COMPRESSION_ZLIB)
            guard initStatus != COMPRESSION_STATUS_ERROR else {
                throw ZipExtractorError.decompressionFailed(entryName)
            }
            defer { compression_stream_destroy(&stream) }

            let dstBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: chunkSize)
            defer { dstBuffer.deallocate() }

            var remaining = compressedSize
            var totalWritten: Int64 = 0

            while true {
                let toRead = Int(min(remaining, UInt64(chunkSize)))
                let srcChunk: Data
                if toRead > 0 {
                    srcChunk = (try fileHandle.read(upToCount: toRead)) ?? Data()
                    remaining -= UInt64(srcChunk.count)
                } else {
                    srcChunk = Data()
                }

                let isEOF = (remaining == 0)
                let flags: Int32 = isEOF ? Int32(COMPRESSION_STREAM_FINALIZE.rawValue) : 0

                var finished = false
                try srcChunk.withUnsafeBytes { rawBuf in
                    let basePtr = rawBuf.bindMemory(to: UInt8.self).baseAddress ?? UnsafePointer(dummy)
                    stream.src_ptr = basePtr
                    stream.src_size = srcChunk.count

                    while true {
                        stream.dst_ptr = dstBuffer
                        stream.dst_size = chunkSize

                        let status = compression_stream_process(&stream, flags)
                        let produced = chunkSize - stream.dst_size
                        if produced > 0 {
                            let outData = Data(bytesNoCopy: dstBuffer, count: produced, deallocator: .none)
                            try outHandle.write(contentsOf: outData)
                            totalWritten += Int64(produced)
                        }

                        if status == COMPRESSION_STATUS_END {
                            finished = true
                            break
                        } else if status == COMPRESSION_STATUS_ERROR {
                            throw ZipExtractorError.decompressionFailed(entryName)
                        } else if stream.src_size == 0 && produced == 0 {
                            break
                        }
                    }
                }

                if finished || (isEOF && srcChunk.isEmpty) {
                    break
                }
            }

            return totalWritten

        default:
            throw ZipExtractorError.unsupportedCompression(compressionMethod)
        }
    }
}

// MARK: - Little-Endian Helpers

private extension Data {
    func readUInt16LE(at offset: Int) -> UInt16 {
        UInt16(self[offset]) | (UInt16(self[offset + 1]) << 8)
    }

    func readUInt32LE(at offset: Int) -> UInt32 {
        UInt32(self[offset])
            | (UInt32(self[offset + 1]) << 8)
            | (UInt32(self[offset + 2]) << 16)
            | (UInt32(self[offset + 3]) << 24)
    }

    func readUInt64LE(at offset: Int) -> UInt64 {
        let low = UInt64(readUInt32LE(at: offset))
        let high = UInt64(readUInt32LE(at: offset + 4))
        return low | (high << 32)
    }
}
