import CoreServices
import Foundation

/// Changes under a folder, from FSEvents, as one element each time some arrive (half a second apart at most). It
/// watches `root` and passes on only the changes in `folder` or under it, so a folder that doesn't exist yet is seen
/// when it's made; changes to the `ignoring` files in `folder` are left out. Ends its watch when the stream's consumer
/// stops, as a view's task does when it goes.
enum FolderWatch {
    static func changes(in folder: URL, root: URL, ignoring ignored: Set<String> = []) -> AsyncStream<Void> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            // FSEvents names real paths, /private/var and not /var, which resolvingSymlinksInPath takes off: the
            // root's real path, the folder under it as given (it may not exist yet)
            let base = root.standardizedFileURL.path
            let real = realPath(base)
            let inner = folder.standardizedFileURL.path
            let watched = inner.hasPrefix(base + "/") ? real + inner.dropFirst(base.count) : inner
            let skipped = Set(ignored.map { watched + "/" + $0 })
            let filter = Filter(
                accept: { path in
                    // an ignored file, and the temporary file an atomic write of it makes beside it (order.txt.sb-…)
                    let ignore = skipped.contains { path == $0 || path.hasPrefix($0 + ".") }
                    return (path == watched || path.hasPrefix(watched + "/")) && !ignore
                }, yield: { continuation.yield() })
            guard let stream = Stream(root: real, filter: filter) else {
                continuation.finish()
                return
            }
            continuation.onTermination = { _ in stream.stop() }
        }
    }

    /// Changes that can bring or take away a game in the games folders (Library.watchGames): a game's folder, or a
    /// file or folder right inside it, which is as deep as GameScanner looks. Not what builds and plays write in a
    /// build folder (a save every few seconds), nor hidden files such as Finder's .DS_Store.
    /// And in build folders (Library.scannedBuildRoots), what's right inside them: a build, Mac app or IPA come or
    /// gone, and a build's file naming its game or IPA.
    static func gameChanges(roots: [URL], buildRoots: [URL] = []) -> AsyncStream<Void> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let games = roots.map { ($0, false) }
            let builds = buildRoots.map { ($0, true) }
            let streams = (games + builds).compactMap { root, holdsBuilds -> Stream? in
                let real = realPath(root.standardizedFileURL.path)
                let filter = Filter(
                    accept: { holdsBuilds ? isBuildRootChange($0, root: real) : isGameChange($0, root: real) },
                    yield: { continuation.yield() })
                return Stream(root: real, filter: filter)
            }
            if streams.isEmpty { continuation.finish() }
            continuation.onTermination = { _ in streams.forEach { $0.stop() } }
        }
    }

    /// A path under a games folder (its real path) that can change which games it has.
    static func isGameChange(_ path: String, root: String) -> Bool {
        guard path.hasPrefix(root + "/") else { return false }
        let parts = path.dropFirst(root.count + 1).split(separator: "/")
        return !parts.isEmpty && parts.count <= 2 && !parts.contains { $0.hasPrefix(".") || $0.hasSuffix("_build") }
    }

    /// A path under a build folder (its real path) that can change what a game has there.
    static func isBuildRootChange(_ path: String, root: String) -> Bool {
        guard path.hasPrefix(root + "/") else { return false }
        let parts = path.dropFirst(root.count + 1).split(separator: "/")
        if parts.contains(where: { $0.hasPrefix(".") }) { return false }
        return parts.count == 1
            || (parts.count == 2 && parts[0].hasSuffix("_build")
                && [BuildRoot.gameLink, BuildRoot.ipaLink].contains(String(parts[1])))
    }

    private static func realPath(_ path: String) -> String {
        realpath(path, nil).map { pointer in
            defer { free(pointer) }
            return String(cString: pointer)
        } ?? path
    }

    private final class Filter: @unchecked Sendable {
        let accept: @Sendable (String) -> Bool
        let yield: @Sendable () -> Void

        init(accept: @escaping @Sendable (String) -> Bool, yield: @escaping @Sendable () -> Void) {
            self.accept = accept
            self.yield = yield
        }

        func take(_ paths: [String]) {
            if paths.contains(where: { accept($0.hasSuffix("/") ? String($0.dropLast()) : $0) }) { yield() }
        }
    }

    /// The FSEvents stream, stopped once: FSEventStreamRef isn't Sendable, and onTermination's closure must be.
    private final class Stream: @unchecked Sendable {
        private let stream: FSEventStreamRef
        private let lock = NSLock()
        private var stopped = false

        init?(root: String, filter: Filter) {
            var context = FSEventStreamContext(
                version: 0, info: Unmanaged.passRetained(filter).toOpaque(), retain: nil,
                release: { info in info.map { Unmanaged<Filter>.fromOpaque($0).release() } },
                copyDescription: nil)
            let callback: FSEventStreamCallback = { _, info, _, paths, _, _ in
                guard let info, let paths = unsafeBitCast(paths, to: NSArray.self) as? [String] else { return }
                Unmanaged<Filter>.fromOpaque(info).takeUnretainedValue().take(paths)
            }
            let flags = kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagFileEvents
            guard
                let stream = FSEventStreamCreate(
                    nil, callback, &context, [root] as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
                    0.5, FSEventStreamCreateFlags(flags))
            else { return nil }
            self.stream = stream
            FSEventStreamSetDispatchQueue(stream, DispatchQueue(label: "com.varyform.nxplay.folder-watch"))
            FSEventStreamStart(stream)
        }

        func stop() {
            lock.lock()
            defer { lock.unlock() }
            guard !stopped else { return }
            stopped = true
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
        }
    }
}
