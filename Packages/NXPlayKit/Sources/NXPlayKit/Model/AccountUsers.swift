import Foundation

/// nxnative's local users (dm/host/hle_account_users.c, docs/frontends.md): `<save>.users` holds the registered slots,
/// a hexadecimal mask on its first line (`nxnative-users-1 03`), and with custom nicknames `nxnative-users-2` and a
/// `name <slot> <nickname>` line each. User 1 is always registered. A game adds users from its own user picker (Add
/// user); NX Play only reads them, and picks the one a play opens with (DM_USER).
public struct AccountUsers: Equatable, Sendable {
    public struct User: Identifiable, Equatable, Sendable {
        /// 1 to 8, as DM_USER counts.
        public let slot: Int
        public let name: String
        public var id: Int { slot }
    }

    public static let maxUsers = 8
    public let users: [User]

    public func contains(_ slot: Int) -> Bool { users.contains { $0.slot == slot } }

    /// The registry beside a save folder.
    static func registry(of save: URL) -> URL { URL(filePath: save.path + ".users") }

    /// The registry's users; nil without one (only user 1, as nxnative has it) or with one it would refuse too.
    static func read(save: URL) -> AccountUsers? {
        (try? String(contentsOf: registry(of: save), encoding: .utf8)).flatMap(parse)
    }

    /// users_parse_buf: anything it refuses (a bad mask, a name for a slot that isn't registered, a name twice, a
    /// line it doesn't know) is no registry at all.
    static func parse(_ text: String) -> AccountUsers? {
        // by UTF-16 line feeds: Swift's Characters take "\r\n" as one, which a split on "\n" wouldn't break
        var lines = text.components(separatedBy: "\n").map { $0.hasSuffix("\r") ? String($0.dropLast()) : $0 }
        if lines.last == "" { lines.removeLast() }
        guard let head = lines.first?.split(separator: " ", omittingEmptySubsequences: false), head.count == 2,
            let version = ["nxnative-users-1": 1, "nxnative-users-2": 2][String(head[0])],
            let mask = Int(head[1], radix: 16), mask & 1 == 1, mask < 1 << maxUsers
        else { return nil }
        var names: [Int: String] = [:]
        for line in lines.dropFirst() {
            guard version == 2, line.hasPrefix("name "), line.count > 7,
                let slot = Int(String(line.dropFirst(5).prefix(1))), (1...maxUsers).contains(slot),
                line.dropFirst(6).first == " ", mask & (1 << (slot - 1)) != 0, names[slot] == nil
            else { return nil }
            names[slot] = String(line.dropFirst(7))
        }
        return AccountUsers(
            users: (1...maxUsers).filter { mask & (1 << ($0 - 1)) != 0 }.map { slot in
                User(slot: slot, name: names[slot] ?? (slot == 1 ? "Player" : "Player \(slot)"))
            })
    }

    /// A user's save folder (dm_account_save_dir): the save itself for user 1, `<save>_user<N>` for the others.
    static func saveFolder(_ save: URL, slot: Int) -> URL {
        slot <= 1 ? save : URL(filePath: save.path + "_user\(slot)", directoryHint: .isDirectory)
    }
}
