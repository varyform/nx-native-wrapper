import AppKit
import Darwin

/// Stopping a game that plays as nxnative's front-end docs ask (docs/frontends.md, Starting a game): the game's host
/// is asked to quit through AppKit, as ⌘Q would, which hands a game holding the exit lock its exit request so it can
/// write buffered saves first. A signal shuts the host down at once and those saves are lost.
extension Job {
    /// Seconds a game has to save and quit before Stop falls back to the signals.
    static let quitGrace: TimeInterval = 10

    /// Asks every game host (dmhost) in the play's process group to quit; false when none is an app AppKit can ask,
    /// such as a host that never got as far as its window.
    static func askGameToQuit(inGroup group: pid_t) -> Bool {
        var asked = false
        for pid in processes(inGroup: group, named: "dmhost") {
            if let app = NSRunningApplication(processIdentifier: pid), app.terminate() { asked = true }
        }
        return asked
    }

    /// The processes of the group with this name: the host runs under nxplay, and under a Mac app's launcher too.
    nonisolated static func processes(inGroup group: pid_t, named name: String) -> [pid_t] {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }
        // room for processes that start between the two calls
        var pids = [pid_t](repeating: 0, count: Int(count) + 64)
        let found = pids.withUnsafeMutableBytes { proc_listallpids($0.baseAddress, Int32($0.count)) }
        return pids.prefix(Int(max(found, 0))).filter { pid in
            pid > 0 && getpgid(pid) == group && processName(pid) == name
        }
    }

    nonisolated static func processName(_ pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: Int(MAXCOMLEN) * 2 + 1)
        let length = proc_name(pid, &buffer, UInt32(buffer.count))
        guard length > 0 else { return nil }
        return String(decoding: buffer.prefix(Int(length)).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    /// Stops the whole process tree: Process puts the child in a process group of its own, so the
    /// signals reach bash, the python build and its tools, or the game. SIGINT first (the build stops
    /// cleanly on it), then SIGTERM and SIGKILL for what ignores it or outlives bash: a script's
    /// background jobs ignore SIGINT.
    public func cancel() {
        if let remote {
            remote.cancel()
            return
        }
        switch status {
        case .queued:
            finish(.cancelled)
        case .running:
            guard let process, process.isRunning, !cancelRequested else { return }
            // a second Stop doesn't wait for the game
            if isQuitting || !askToQuit() { signalStop(process) }
        default:
            break
        }
    }

    /// Asks a playing game to quit as the player would quit it, with quitGrace to do it before the signals; false for
    /// a job with no game to ask: a build, a game still starting, or a host AppKit can't reach. nxplay goes on to its own
    /// end, the save's sync too.
    @discardableResult func askToQuit() -> Bool {
        guard status == .running, kind == .play, gameStarted, !isQuitting, !cancelRequested,
            let process, process.isRunning, Self.askGameToQuit(inGroup: process.processIdentifier)
        else { return false }
        isQuitting = true
        log.append([.own("nxplay: asking the game to quit, so it can save first…")])
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.quitGrace) { [weak self] in
            guard let self, self.isQuitting, self.process?.isRunning == true else { return }
            self.signalStop(process)
        }
        return true
    }

    private func signalStop(_ process: Process) {
        guard !cancelRequested else { return }
        isQuitting = false
        cancelRequested = true
        log.append([.own("nxplay: stopping…")])
        let group = process.processIdentifier
        if kill(-group, SIGINT) != 0 { process.interrupt() }
        for (step, signal) in [SIGTERM, SIGKILL].enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + stopGrace * Double(step + 1)) {
                _ = kill(-group, signal)
            }
        }
    }

    /// The app is quitting: no grace period.
    func terminate() {
        if status == .queued { finish(.cancelled) }
        guard let process, process.isRunning else { return }
        cancelRequested = true
        if kill(-process.processIdentifier, SIGTERM) != 0 { process.terminate() }
    }
}
