import Darwin
import Foundation

/// A save's capacity record (save_sync.c read_size_record, hle_fs.c save_size_path): `<save>.size` and
/// `<save>_device.size`, "<size> <journal>", which the host's save hash takes in after the files since nxnative's
/// 60f0fe50, in its canonical form "%lld %lld\n". Without it this Mac's hash never matched the host's for a game
/// that wrote one, and Play asked about saves that hadn't changed.
extension CloudSave {
    enum SizeRecord: Equatable {
        /// Absent, not a plain file, or not a record the host takes: left out, as the host leaves it out.
        case none
        case record(canonical: [UInt8], saved: Int64)
        /// There but unreadable: no hash at all, as the host has none.
        case unreadable
    }

    static func sizeRecord(at path: String) -> SizeRecord {
        var info = Darwin.stat()
        guard lstat(path, &info) == 0 else { return errno == ENOENT ? .none : .unreadable }
        guard info.st_mode & S_IFMT == S_IFREG else { return .none }
        guard let handle = FileHandle(forReadingAtPath: path) else {
            return FileManager.default.fileExists(atPath: path) ? .unreadable : .none
        }
        defer { try? handle.close() }
        guard let raw = try? handle.read(upToCount: 128) ?? Data() else { return .unreadable }
        guard raw.count < 128, let (size, journal) = parseSizeRecord(Array(raw)) else { return .none }
        return .record(canonical: Array("\(size) \(journal)\n".utf8), saved: Int64(info.st_mtimespec.tv_sec))
    }

    /// parse_size_record: strtoll's way, a size above 0 then whitespace, a journal of 0 or more, then only
    /// whitespace; no NUL anywhere.
    static func parseSizeRecord(_ bytes: [UInt8]) -> (Int64, Int64)? {
        guard !bytes.isEmpty, bytes.count < 128, !bytes.contains(0) else { return nil }
        var at = 0
        guard let size = strtoll(bytes, &at), size > 0, at < bytes.count, isSpace(bytes[at]) else { return nil }
        guard let journal = strtoll(bytes, &at), journal >= 0 else { return nil }
        guard bytes[at...].allSatisfy(isSpace) else { return nil }
        return (size, journal)
    }

    private static func isSpace(_ byte: UInt8) -> Bool { [9, 10, 11, 12, 13, 32].contains(byte) }

    /// C's strtoll in base 10 from `at`: leading whitespace, a sign, digits; nil for no digits or out of range.
    private static func strtoll(_ bytes: [UInt8], _ at: inout Int) -> Int64? {
        var i = at
        while i < bytes.count, isSpace(bytes[i]) { i += 1 }
        var negative = false
        if i < bytes.count, bytes[i] == 43 || bytes[i] == 45 {
            negative = bytes[i] == 45
            i += 1
        }
        let start = i
        var value: Int64 = 0
        while i < bytes.count, (48...57).contains(bytes[i]) {
            let (times, over1) = value.multipliedReportingOverflow(by: 10)
            let (sum, over2) = times.addingReportingOverflow(Int64(bytes[i] - 48))
            guard !over1, !over2 else { return nil }
            value = sum
            i += 1
        }
        guard i > start else { return nil }
        at = i
        return negative ? -value : value
    }
}
