import Foundation
import Observation

/// One nxplay run for a game: an extraction (build without starting) or a play, with its live output.
@MainActor @Observable
public final class Job: Identifiable {
    public enum Kind: Hashable, Sendable {
        case extract, rebuild, play
        /// The Install & IPA window's other choices: an IPA file, an install signed with a certificate, or one
        /// without the game files.
        case pack(PackRequest)
        /// nxnative's --platform mac-app: a standalone app of the game in its folder.
        case macApp
        /// Through Xcode: prepare the project, build it signed, install and start it.
        case install(Device)
        /// The build beside the game, with its Mac app and IPAs, into the build folder (Library+BuildRoot).
        case moveBuild

        /// Builds in the Mac build's work folder with the current nxnative, rewriting the patched game code and the
        /// shader tables its launcher runs: not for a kept build.
        public var rewritesTheMacBuild: Bool {
            switch self {
            case .pack, .macApp, .install: true
            case .extract, .rebuild, .play, .moveBuild: false
            }
        }
    }

    /// The device it installs on, if it does.
    public var installsOn: Device? {
        switch kind {
        case .install(let device): device
        case .pack(let request): request.device
        default: nil
        }
    }

    public enum Status: Equatable, Sendable, Codable {
        case queued, running, succeeded
        case failed(Int32)
        case cancelled

        public var isActive: Bool { self == .queued || self == .running }
    }

    public let id = UUID()
    public let kind: Kind
    public let game: Game
    public internal(set) var status: Status = .queued
    public internal(set) var progress: BuildProgress?
    /// The stages that finished without what they make (BuildOutputReader.warnings): a success to look at.
    public internal(set) var warnings: [String] = []
    /// The build script ran, and what it said about a version the game's profile wasn't brought up on
    /// (BuildOutputReader): Library+VersionWarnings keeps it once the job ends.
    @ObservationIgnored private(set) var built = false
    @ObservationIgnored private(set) var versionWarning: String?
    public internal(set) var log = LogBuffer()
    /// When it ended: the log's Builds list shows the latest first.
    public internal(set) var finishedAt: Date?
    /// When it started and, for a play, when the game took over: the build's time is said at the end (Job+Time).
    @ObservationIgnored private(set) var startedAt: Date?
    @ObservationIgnored private(set) var gameStartedAt: Date?

    @ObservationIgnored let command: NXPlayCommand
    @ObservationIgnored var onFinish: ((Job) -> Void)?
    @ObservationIgnored private var process: Process?
    @ObservationIgnored private var exitCode: Int32?
    @ObservationIgnored private var outputClosed = false
    @ObservationIgnored private var cancelRequested = false
    @ObservationIgnored private var ansi = ANSIParser()
    @ObservationIgnored private var output = BuildOutputReader()
    /// Seconds between the escalating stop signals.
    @ObservationIgnored var stopGrace: TimeInterval = 5
    /// A build on another Mac, mirrored here without a process (Job+Mirror.swift).
    public internal(set) var remote: RemoteBuild?

    init(kind: Kind, game: Game, command: NXPlayCommand) {
        self.kind = kind
        self.game = game
        self.command = command
    }

    /// A build that is still going: a play job builds first when the game is not ready or nxnative changed.
    public var isBuilding: Bool {
        status == .running && progress.map { !$0.isLastStageDone } == true
    }

    /// nxplay has handed over to the game (its "nxplay: starting the game" line).
    public internal(set) var gameStarted = false
    /// What nxplay last said about getting ready ("nxnative updated: 3 new commits, rebuilding").
    public internal(set) var note: String?
    /// nxplay asks whether to update nxnative before the play (NXPLAY_UPDATE=ask), until answered.
    public private(set) var ask: UpdateAsk?
    @ObservationIgnored var onAsk: ((Job) -> Void)?
    /// A play's stdin, for the answer.
    @ObservationIgnored private var input: FileHandle?

    /// A play still getting ready: nxplay updating nxnative and working out whether the game needs a rebuild,
    /// before any build stage or the game itself. A few seconds that otherwise looked like nothing happening.
    public var isPreparing: Bool {
        kind == .play && status == .running && progress == nil && !gameStarted
    }

    /// Build work to show progress for: an extraction, rebuild, IPA, app or install, queued or running, or a play
    /// while it gets ready and builds (not the game itself).
    public var showsProgress: Bool {
        status.isActive && (kind != .play || status == .queued || isPreparing || isBuilding)
    }

    /// The whole build done so far, 0 while it waits its turn.
    public var progressFraction: Double { status == .queued ? 0 : progress?.fraction ?? 0 }

    /// "4/6 shader split · splitting · 69% · 0:04 left"
    public var progressText: String {
        // another Mac's build of a game in a folder both have: which one, as it can't be told from one here
        if let remote { return "On \(remote.macName): " + ownProgressText }
        return ownProgressText
    }

    private var ownProgressText: String {
        if status == .queued { return "Waiting for the current build" }
        if ask != nil { return "Waiting for your answer: update first?" }
        if isPreparing { return note ?? "Checking for nxnative updates…" }
        return progress?.summary ?? "Starting…"
    }

    /// A line from NX Play itself in the run's log (the save backup's).
    func note(_ line: String) {
        log.append([.own(line)])
    }

    func start() {
        guard status == .queued else { return }
        status = .running
        startedAt = .now
        log.append([.own("$ " + command.displayLine)])

        let process = Process()
        process.executableURL = URL(filePath: "/bin/bash")
        process.arguments = [command.script.path] + command.arguments
        process.environment = command.environment
        if kind == .play {
            let answers = Pipe()
            // an answer after nxplay has gone fails instead of raising SIGPIPE in NX Play
            _ = fcntl(answers.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
            process.standardInput = answers
            input = answers.fileHandleForWriting
        } else {
            process.standardInput = FileHandle.nullDevice
        }
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        let job = self
        let splitter = LockedLineSplitter()
        pipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            let closed = data.isEmpty
            if closed { handle.readabilityHandler = nil }
            let lines = closed ? splitter.finish() : splitter.feed(data)
            guard closed || !lines.isEmpty else { return }
            // the main queue keeps the chunks in order
            DispatchQueue.main.async {
                MainActor.assumeIsolated { job.received(lines, closed: closed) }
            }
        }
        process.terminationHandler = { process in
            let code = process.terminationStatus
            DispatchQueue.main.async { MainActor.assumeIsolated { job.exited(code) } }
        }

        do {
            try process.run()
            self.process = process
        } catch {
            pipe.fileHandleForReading.readabilityHandler = nil
            log.append([
                .own("nxplay: cannot start \(command.script.path): \(error.localizedDescription)")
            ])
            finish(.failed(-1))
        }
    }

    /// The answer to nxplay's question; cancel ends the play as cancelled.
    func answer(_ answer: UpdateAnswer) {
        guard ask != nil else { return }
        ask = nil
        if answer == .cancel { cancelRequested = true }
        try? input?.write(contentsOf: Data((answer.rawValue + "\n").utf8))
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
            cancelRequested = true
            log.append([.own("nxplay: stopping…")])
            let group = process.processIdentifier
            if kill(-group, SIGINT) != 0 { process.interrupt() }
            for (step, signal) in [SIGTERM, SIGKILL].enumerated() {
                DispatchQueue.main.asyncAfter(deadline: .now() + stopGrace * Double(step + 1)) {
                    _ = kill(-group, signal)
                }
            }
        default:
            break
        }
    }

    /// The app is quitting: no grace period.
    func terminate() {
        if status == .queued { finish(.cancelled) }
        guard let process, process.isRunning else { return }
        cancelRequested = true
        if kill(-process.processIdentifier, SIGTERM) != 0 { process.terminate() }
    }

    #if DEBUG
        /// Screenshot mode: output as if nxplay had printed it, in the given state, without a process.
        func showScreenshot(_ lines: [String], status: Status) {
            self.status = .running
            log.append([.own("$ " + command.displayLine)])
            received(lines, closed: false)
            self.status = status
            if !status.isActive { finishedAt = .now }
        }
    #endif

    private func received(_ lines: [String], closed: Bool) {
        if !lines.isEmpty {
            let shown = lines.flatMap { output.read($0) }
            if !shown.isEmpty {
                let parsed = shown.map { ansi.parse($0) }
                log.append(parsed)
                for line in parsed.map(\.text) {
                    if line.hasPrefix("nxplay: starting the game") {
                        gameStarted = true
                        gameStartedAt = .now
                    } else if line.hasPrefix("nxnative") || line.hasPrefix("nxplay:") {
                        note = line
                    }
                }
            }
            if output.progress != progress { progress = output.progress }
            if output.warnings != warnings { warnings = output.warnings }
            built = output.built
            versionWarning = output.versionWarning
            if let question = output.takeAsk() {
                ask = question
                onAsk?(self)
            }
        }
        if closed {
            outputClosed = true
            finishIfDone()
        }
    }

    private func exited(_ code: Int32) {
        exitCode = code
        finishIfDone()
        // something the game left running may hold the output open: stop waiting for it
        let job = self
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            MainActor.assumeIsolated {
                job.outputClosed = true
                job.finishIfDone()
            }
        }
    }

    private func finishIfDone() {
        guard status == .running, outputClosed, let exitCode else { return }
        process?.terminationHandler = nil
        process = nil
        finish(cancelRequested ? .cancelled : exitCode == 0 ? .succeeded : .failed(exitCode))
    }

    private func finish(_ status: Status) {
        self.status = status
        finishedAt = .now
        ask = nil
        try? input?.close()
        input = nil
        switch status {
        case .succeeded: log.append([.own("nxplay: done" + took)])
        case .failed(let code): log.append([.own("nxplay: failed (exit \(code))")])
        case .cancelled: log.append([.own("nxplay: cancelled")])
        default: break
        }
        onFinish?(self)
    }
}
