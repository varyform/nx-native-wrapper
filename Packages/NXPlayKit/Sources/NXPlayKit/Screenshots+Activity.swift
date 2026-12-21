#if DEBUG
    import Foundation

    /// The Activity Log scene's entries: every state and every side, over two days, with the folder's own games.
    extension Screenshots {
        static func activity(games: [Game], version: String, now: Date = .now) -> [ActivityLog.Entry] {
            let calendar = Calendar.current
            let yesterday = calendar.date(byAdding: .day, value: -1, to: now)!
            func name(_ index: Int) -> String { games.isEmpty ? "Game" : games[index % games.count].name }
            var entries: [ActivityLog.Entry] = []
            func add(
                _ asked: Date, _ source: ActivityLog.Source, _ title: String, _ subject: String, _ detail: String,
                took: TimeInterval?, waited: TimeInterval, _ state: ActivityLog.State
            ) {
                let started = state == .waiting || (took == nil && state != .running) ? nil : asked.addingTimeInterval(waited)
                entries.append(
                    ActivityLog.Entry(
                        id: "sample\(entries.count)", source: source, title: title, subject: subject, detail: detail,
                        state: state, asked: asked, started: started,
                        ended: state == .waiting || state == .running
                            ? nil : (started ?? asked).addingTimeInterval(took ?? 0)))
            }
            /// Minutes before now, so what runs has a believable time however late the picture is taken.
            func today(
                _ minutes: Double, _ source: ActivityLog.Source, _ title: String, _ subject: String = "",
                _ detail: String = "", took: TimeInterval? = nil, waited: TimeInterval = 0,
                _ state: ActivityLog.State = .done
            ) {
                add(
                    now.addingTimeInterval(-minutes * 60), source, title, subject, detail, took: took, waited: waited,
                    state)
            }
            func before(
                _ hour: Int, _ minute: Int, _ second: Int, _ source: ActivityLog.Source, _ title: String,
                _ subject: String = "", _ detail: String = "", took: TimeInterval? = nil, waited: TimeInterval = 0,
                _ state: ActivityLog.State = .done
            ) {
                add(
                    calendar.date(bySettingHour: hour, minute: minute, second: second, of: yesterday)!, source, title,
                    subject, detail, took: took, waited: waited, state)
            }

            before(18, 2, 11, .you, "Make Mac App", name(5), "", took: nil, .interrupted)
            before(18, 9, 40, .you, "Open NX Play", "", "2.25.0")
            before(18, 9, 41, .background, "Read Games Folders", "", "\(games.count) games", took: 0.8)
            before(18, 9, 43, .background, "Mac Connected", "Mac mini")
            before(18, 12, 5, .background, "Drive Connected", "Games")
            before(18, 14, 20, .you, "Update All Builds", "", "12 games, only while plugged in")
            before(18, 14, 21, .background, "Wait for the Power Adapter", took: 728)
            before(18, 26, 30, .you, "Cancel Waiting", "", "9 builds")
            before(18, 40, 2, .remote, "Rebuild", name(4), "asked by Mac mini", took: 95, .cancelled)
            before(18, 41, 37, .remote, "Stop Build", name(4), "asked by Mac mini")
            before(19, 3, 12, .you, "Copy Save", name(0), "\(devices[1].name) to this Mac", took: 6.3)
            before(19, 5, 48, .background, "Compare Cloud Save", name(0), "both changed: asked which to keep", took: 1.2)
            before(19, 5, 56, .you, "Choose Save", name(0), "this Mac's")
            before(19, 5, 57, .you, "Play", name(0), "played 1h 24m 10s", took: 5_058)
            before(19, 48, 31, .background, "Back Up Save", name(0), "committed 1 file, push failed: no network", took: 4.6, .warning)
            before(
                20, 41, 9, .you, "Rebuild", name(3), "waited 18m 2s · macOS's Metal shader compiler crashed", took: 400,
                waited: 1_082, .failed)
            before(21, 5, 52, .background, "Look for Fixes in nxnative", name(3), "3 newer commits", took: 2.2)
            before(21, 9, 14, .you, "Add Mod", name(1), "60 FPS from 60fps-mod.zip")
            before(21, 10, 30, .you, "Extract", name(5), "", took: 1_412)
            before(21, 34, 3, .background, "Check for Updates", "", "\(version) is out", took: 0.7)
            before(21, 34, 4, .background, "Download Update", "", "\(version) · installs when NX Play quits", took: 41)
            before(23, 47, 18, .background, "Mac Asleep", took: 27_660)

            today(96, .background, "Restart to Update", "", version)
            today(95.9, .you, "Quit NX Play")
            today(95.8, .you, "Open NX Play", "", "\(version) (was 2.25.0)")
            today(95.7, .background, "Read Games Folders", "", "\(games.count) games", took: 0.8)
            today(95.6, .background, "Check nxnative for New Code", "", "changes for 2 games", took: 3.1)
            today(95.5, .background, "Check for Updates", "", "up to date", took: 0.6)
            today(94, .background, "Download Artwork and Details", "", "for 3 games", took: 5.2)
            today(71, .background, "Measure Games and Builds", "", "1.21 TB", took: 48)
            today(68, .you, "Free Up Space", "", "\(name(4)), \(name(5)) · 14 items, 212.6 GB", took: 9.8)
            today(52, .background, "Device Found", devices[0].name)
            today(51, .remote, "Install on \(devices[0].name)", name(2), "asked by NX Play on an iPhone or iPad", took: 252)
            today(46.7, .background, "Remove Older Install Copies", name(2), "6.2 GB", took: 1.4)
            today(33, .you, "Change Setting", name(1), "Render scale: 1× → 2×")
            today(32, .you, "Keep Build", name(1))
            today(26, .you, "Play", name(1), "built in 3m 12s · played 11m 40s", took: 892)
            today(18, .background, "Back Up Save", name(1), "committed 2 files, pushed", took: 2.4)
            today(9, .you, "Rebuild", name(3), "", waited: 2, .running)
            today(8.8, .you, "Extract", name(4), "", .waiting)
            today(6.5, .you, "Play", name(0), "", .running)
            today(2.1, .background, "Back Up Save", name(0), "committed 2 files, pushed", took: 2.7)
            return entries
        }
    }
#endif
