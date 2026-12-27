import Foundation

/// Controller buttons remapped (nxnative's DM_PAD_MAP, nxnative from 2026-12-04 on): a global map in NX Play, and a
/// game's own over it in the game's store under `launcher.DM_PAD_MAP`, where the game's Mac app's launcher reads it
/// too. It isn't a row of the game's settings list, so it's kept apart from those.
extension Library {
    nonisolated static let padMap = "DM_PAD_MAP"

    /// The map every game uses unless it has its own.
    public var buttonMap: ButtonMap {
        get {
            _ = choicesRevision
            return defaults.string(forKey: Keys.buttonMap).flatMap(ButtonMap.init(spec:)) ?? ButtonMap()
        }
        set {
            activity.settingChanged("Buttons", from: Self.said(buttonMap), to: Self.said(newValue))
            if newValue.isDefault {
                defaults.removeObject(forKey: Keys.buttonMap)
            } else {
                defaults.set(newValue.spec, forKey: Keys.buttonMap)
            }
            choicesRevision += 1
        }
    }

    /// A map as the activity log says it.
    private static func said(_ map: ButtonMap?) -> String {
        map.map { $0.isDefault ? "as they are" : $0.spec } ?? "as in Settings"
    }

    /// The game's own map; nil when it follows the global one, or its saved value isn't one the host takes.
    public func ownButtonMap(for game: Game) -> ButtonMap? {
        _ = choicesRevision
        return gameStore(game)?.string(forKey: SavedChoices.key(Self.padMap)).flatMap(ButtonMap.init(spec:))
    }

    /// A game's own map, or nil to follow the global one again. Buttons as they are is saved as `A=A`: the launcher
    /// ignores an empty value, so it would play the Mac app with no map of its own and NX Play with the global one.
    public func setOwnButtonMap(_ map: ButtonMap?, for game: Game) {
        guard let store = gameStore(game) else { return }
        let key = SavedChoices.key(Self.padMap)
        activity.settingChanged(
            "Buttons", from: Self.said(ownButtonMap(for: game)), to: Self.said(map), game: game.name)
        if let map {
            store.set(map.isDefault ? "A=A" : map.spec, forKey: key)
        } else {
            store.removeObject(forKey: key)
        }
        choicesRevision += 1
    }

    /// The map a play of the game passes.
    public func buttonMap(for game: Game) -> ButtonMap {
        ownButtonMap(for: game) ?? buttonMap
    }

    /// Whether the game's build remaps buttons: its host names DM_PAD_MAP from nxnative's 2026-12-04 on, and an older
    /// one ignores the map. nil without a host to read. A few MB, mapped, so it's read off the main actor.
    nonisolated static func hostTakesButtonMap(_ game: Game) -> Bool? {
        guard let host = host(of: game), let data = try? Data(contentsOf: host, options: .alwaysMapped)
        else { return nil }
        return data.range(of: Data(padMap.utf8)) != nil
    }

    /// The host the game plays with: its build's, else its Mac app's.
    nonisolated static func host(of game: Game) -> URL? {
        let hosts = [
            game.buildFolder?.appending(path: "tools/dmhost"),
            game.macAppURL?.appending(path: "Contents/MacOS/dmhost"),
        ]
        return hosts.compactMap(\.self).first { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func gameStore(_ game: Game) -> UserDefaults? {
        game.titleID.flatMap { choicesStore(SavedChoices.domain(titleID: $0)) }
    }
}
