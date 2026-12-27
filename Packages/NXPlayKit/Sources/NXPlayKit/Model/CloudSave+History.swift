import Darwin
import Foundation

/// `<save>.sync`, the save last the same here and in the cloud. From nxnative's 2026-12-27 on it also names the cloud's
/// file, the title and the user it was synced with, and a host counts it only for that same one: a record from before,
/// or of another cloud folder, is no sync at all to it (save_sync.c read_base). An older host reads only the hash.
extension CloudSave {
    /// What a host that binds the record has compiled in: the format it writes.
    private static let boundFormat = "cloud\t%s\ntitle\t%s\nuser\t%d\n"

    /// Whether the host counts only a record that names its cloud file. One that can't be read is taken as such: then
    /// the player is asked once too often, instead of not at all.
    static func hostBindsHistory(_ host: URL?) -> Bool {
        guard let host, let data = try? Data(contentsOf: host, options: .alwaysMapped) else { return true }
        return data.range(of: Data(boundFormat.utf8)) != nil
    }

    /// The record's `base` line whatever it was synced with, as an older host reads it; "" for none.
    static func base(of save: URL) -> String {
        lines(of: save).compactMap { line in
            line.hasPrefix("base\t") ? hash(String(line.dropFirst(5).prefix(32))) : nil
        }.last ?? ""
    }

    /// The hash when the record is of this cloud file, title and user (from 1), each named once; "" otherwise.
    static func base(of save: URL, cloud: URL, titleID: String, user: Int) -> String {
        guard let path = realpath(cloud.path, nil) else { return "" }
        defer { free(path) }
        let want = [
            "cloud": encoded(String(cString: path)), "title": titleID.uppercased(), "user": String(user - 1),
        ]
        var found: [String: String] = [:]
        for line in lines(of: save) where !line.hasPrefix("#") {
            guard let tab = line.firstIndex(of: "\t") else { continue }
            let field = String(line[..<tab]), value = String(line[line.index(after: tab)...])
            guard field == "base" || want[field] != nil else { continue }
            guard found.updateValue(value, forKey: field) == nil else { return "" }
            // by bytes, as the host does: Swift takes two spellings of an accented letter as equal
            if let wanted = want[field], !wanted.utf8.elementsEqual(value.utf8) { return "" }
        }
        guard found.count == want.count + 1, let base = found["base"] else { return "" }
        return hash(base) ?? ""
    }

    private static func lines(of save: URL) -> [String] {
        let file = URL(filePath: save.path + ".sync")
        return (try? String(contentsOf: file, encoding: .utf8))?.components(separatedBy: "\n") ?? []
    }

    private static func hash(_ text: String) -> String? {
        text.utf8.count == 32 && text.allSatisfy { "0123456789abcdef".contains($0) } ? text : nil
    }

    /// encode_sync_field: only what would break the record's lines and fields.
    private static func encoded(_ path: String) -> String {
        path.replacingOccurrences(of: "%", with: "%25").replacingOccurrences(of: "\t", with: "%09")
            .replacingOccurrences(of: "\n", with: "%0A").replacingOccurrences(of: "\r", with: "%0D")
    }
}
