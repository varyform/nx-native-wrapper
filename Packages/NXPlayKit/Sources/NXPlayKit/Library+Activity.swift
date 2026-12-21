import AppKit
import Foundation

/// What the library writes in NX Play's own log (ActivityLog): its jobs, and the changes it notices by itself.
extension Library {
    // MARK: - Jobs

    /// `askedBy`: the paired Mac or the iPhone app that asked; nil for the player here.
    func track(_ job: Job, askedBy: String?) {
        let id = activity.wait(
            askedBy == nil ? .you : .remote, job.kind.actionTitle, subject: job.game.name,
            detail: askedBy.map { "asked by \($0)" } ?? "")
        job.activityID = id
        job.onStart = { [weak self] in self?.activity.start(id) }
    }

    /// After the failure is explained: its reason is said with it.
    func logEnd(of job: Job) {
        guard let id = job.activityID else { return }
        let asked = activity.entries.last { $0.id == id }?.asked
        let (state, detail) = Self.outcome(of: job, asked: asked, failure: failures[job.id]?.help.title)
        activity.end(id, state, detail: detail, at: job.finishedAt ?? .now)
    }

    static func outcome(of job: Job, asked: Date?, failure: String?) -> (ActivityLog.State, String) {
        var details: [String] = []
        // the queue's wait, not the moment a build takes to start
        if let asked, let started = job.startedAt, started.timeIntervalSince(asked) >= 5 {
            details.append("waited \(ActivityLog.Entry.text(started.timeIntervalSince(asked)))")
        }
        if job.kind == .play, let game = job.gameStartedAt {
            if job.progress != nil, let started = job.startedAt {
                details.append("built in \(ActivityLog.Entry.text(game.timeIntervalSince(started)))")
            }
            if let end = job.finishedAt {
                details.append("played \(ActivityLog.Entry.text(end.timeIntervalSince(game)))")
            }
        }
        switch job.status {
        case .failed(let code):
            details.append(failure ?? "exit \(code)")
            return (.failed, details.joined(separator: " · "))
        case .cancelled where job.gameStarted:
            details.append("stopped from NX Play")
            return (.done, details.joined(separator: " · "))
        case .cancelled: return (.cancelled, details.joined(separator: " · "))
        default:
            guard !job.warnings.isEmpty else { return (.done, details.joined(separator: " · ")) }
            details.append("without what \(job.warnings.joined(separator: ", ")) makes")
            return (.warning, details.joined(separator: " · "))
        }
    }

    // MARK: - Settings

    func logSetting(_ name: String, _ old: Bool, _ new: Bool) {
        activity.settingChanged(name, from: old ? "on" : "off", to: new ? "on" : "off")
    }

    func logSetting(_ name: String, _ old: String, _ new: String) {
        activity.settingChanged(name, from: old, to: new)
    }

    /// A game's own value of a setting, or with no game every game's.
    func logChoice(_ env: String, _ old: String?, _ new: String?, game: Game? = nil) {
        let setting =
            game.flatMap { settingsLists[$0.id]?[env] } ?? settingsLists.values.lazy.compactMap { $0[env] }.first
        let unset = game == nil ? "the game's default" : "as in Settings"
        func said(_ value: String?) -> String { value.map { setting?.title(for: $0) ?? $0 } ?? unset }
        activity.settingChanged(setting?.label ?? env, from: said(old), to: said(new), game: game?.name ?? "")
    }

    // MARK: - What NX Play notices

    /// Only the first read, a slow one (hourly at most) and the games that came or went: the folders are read at every
    /// switch to the app, and every few seconds while a copy or a build writes to them.
    func logRead(since start: Date, before: [Game]) {
        let first = !hasReadGames
        hasReadGames = true
        let slow = -start.timeIntervalSinceNow >= Self.slowRead && -slowReadLogged.timeIntervalSinceNow >= 3600
        if slow { slowReadLogged = .now }
        if first || slow {
            activity.record(.background, "Read Games Folders", detail: Self.count(games.count, "game"), since: start)
        }
        guard !first else { return }
        let old = Set(before.map(\.id)), new = Set(games.map(\.id))
        logGames("Game Found", games.filter { !old.contains($0.id) })
        logGames("Game Gone", before.filter { !new.contains($0.id) })
    }

    private static let slowRead: TimeInterval = 2

    /// A folder added or a drive gone is one line, not one for each of its games.
    private func logGames(_ title: String, _ games: [Game]) {
        if games.count > 3 {
            activity.record(.background, title, detail: Self.count(games.count, "game"))
        } else {
            for game in games { activity.record(.background, title, subject: game.name) }
        }
    }

    func logDevices(before: [Device]) {
        let old = Set(before.map(\.id)), new = Set(devices.map(\.id))
        for device in devices where !old.contains(device.id) {
            activity.record(.background, "Device Found", subject: device.name)
        }
        for device in before where !new.contains(device.id) {
            activity.record(.background, "Device Gone", subject: device.name)
        }
    }

    /// Only a drive the games or their builds are on.
    func logVolume(_ notification: Notification) {
        guard let volume = notification.userInfo?[NSWorkspace.volumeURLUserInfoKey] as? URL else { return }
        let folder = volume.standardizedFileURL.path
        guard folder != "/",
            (roots + [buildRootSet].compactMap(\.self)).contains(where: {
                ($0.standardizedFileURL.path + "/").hasPrefix(folder + "/")
            })
        else { return }
        let name = notification.userInfo?[NSWorkspace.localizedVolumeNameUserInfoKey] as? String
        activity.record(
            .background,
            notification.name == NSWorkspace.didMountNotification ? "Drive Connected" : "Drive Disconnected",
            subject: name ?? volume.lastPathComponent)
    }

    /// A sleep explains a build that took all night.
    func observeSleep() {
        let center = NSWorkspace.shared.notificationCenter
        sleepObservers = [
            center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.asleepSince = .now }
            },
            center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, let since = self.asleepSince else { return }
                    self.asleepSince = nil
                    self.activity.record(.background, "Mac Asleep", since: since)
                }
            },
        ]
    }

    /// The launch itself, after the earlier launches' entries, which say which version ran last.
    func logLaunch() {
        let version = updater.currentVersion
        let id = activity.begin(.you, Self.openedTitle)
        Task {
            await activity.load()
            let last = activity.entries.last { $0.title == Self.openedTitle && $0.id != id }?.detail
                .split(separator: " ").first.map(String.init)
            // it takes no time of its own: the entry says when, and which version
            activity.endAtOnce(id, detail: last.map { $0 == version ? version : "\(version) (was \($0))" } ?? version)
        }
    }

    private static let openedTitle = "Open NX Play"

    static func count(_ count: Int, _ noun: String) -> String { "\(count) \(noun)\(count == 1 ? "" : "s")" }

    static func size(_ bytes: Int64) -> String { ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) }
}
