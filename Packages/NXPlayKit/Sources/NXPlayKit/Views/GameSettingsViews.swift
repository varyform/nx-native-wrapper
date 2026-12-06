import SwiftUI

/// Settings › Games: the values every game uses unless it has its own, a tab per section nxnative gives them (Game,
/// Controls, Performance), then the controllers. One page of them all was a long scroll.
struct GlobalGameSettings: View {
    @Environment(Library.self) private var library
    @AppStorage("gamesSettingsTab") private var chosen = ""
    private static let controllersTab = "\u{0}controllers"

    var body: some View {
        let settings = library.globalSettings.filter { $0.env != Library.pressToJoin }
        let sections = settings.map(\.section).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        // a segmented control, not a TabView: in the Settings window a TabView's tabs join the window's own
        VStack(spacing: 0) {
            Picker("Section", selection: $chosen) {
                ForEach(sections, id: \.self) { Text($0).tag($0) }
                Text("Controllers").tag(Self.controllersTab)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .padding(.top, 16)
            Form {
                if chosen == Self.controllersTab {
                    ControllerSettings()
                    GlobalButtonMapSection()
                } else {
                    // press to join sits with the players it decides (ControllerSettings)
                    SettingSections(settings: settings, only: chosen, current: { value($0) }) { setting in
                        let follows = library.sharedDefault(for: setting.env)
                        let followsLabel = setting.env == "DM_LANG" ? "As built" : "Each game's default"
                        SettingRow(
                            setting: setting, own: library.globalChoices[setting.env], follows: follows,
                            followsLabel: followsLabel,
                            resetHelp: follows.map { "Reset to default: \(setting.title(for: $0))" }
                                ?? "Reset to \(followsLabel.lowercased())",
                            overridden: library.overridden(setting)
                        ) { library.setGlobal($0, for: setting.env) }
                    }
                    Section {
                    } footer: {
                        Text(
                            "Every game uses these unless it has its own (Game \u{203A} Game Settings\u{2026}). A game that doesn't offer a value keeps its tested default; one without the language plays its regional twin. Console Mode always starts games in full screen. The settings come from each game's build, so a setting only some games have shows once one of them is built."
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }
            }
            .formStyle(.grouped)
            // each tab starts at its top
            .id(chosen)
        }
        .frame(width: 600)
        .frame(minHeight: 200, maxHeight: .infinity)
        .onAppear {
            // the first section's tab, and again when a tab's section is gone (no build offers its settings any more)
            if chosen != Self.controllersTab && !sections.contains(chosen) {
                chosen = sections.first ?? Self.controllersTab
            }
        }
    }

    private func value(_ setting: LauncherSetting) -> String {
        library.globalChoices[setting.env] ?? library.sharedDefault(for: setting.env)
            ?? setting.defaultValue
    }
}

/// Game › Game Settings…: the game's own list, each row following the global value until the player changes it. The
/// game's own values live in nxnative's store, so its Mac app's settings window shows the same.
struct GameSettingsSheet: View {
    let game: Game
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var loading = true
    /// The tab shown: a settings section's name or the mods; the first section's when nil.
    @State private var chosen: String?
    private static let modsTab = "\u{0}mods"

    var body: some View {
        let list = library.settingsLists[game.id]
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                GameIcon(url: library.icon(for: game)).frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Game Settings").font(.title2.bold())
                    Text(game.name).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .padding([.horizontal, .top], 20)
            .padding(.bottom, 12)
            if loading && list == nil {
                ProgressView("Reading the game\u{2019}s settings\u{2026}")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                // one tab per section nxnative gives the settings (Game, Controls, Performance), then the mods: one
                // long list was more scrolling than finding. Drawn as the Settings window's tabs, not a TabView's box
                SettingsTabBar(tabs: tabs(list), selection: tab)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 8)
                Divider()
                Form {
                    if tab.wrappedValue == Self.modsTab {
                        GameModsSection(game: game)
                    } else {
                        settings(list, tab.wrappedValue)
                    }
                }
                .formStyle(.grouped)
                .modArchiveDrop(for: game, on: tab.wrappedValue == Self.modsTab)
                // each tab starts at its top
                .id(tab.wrappedValue)
            }
            if let choice = library.saveChoice(for: game) {
                SaveChoiceRow(choice: choice) { library.forgetSaveChoice(for: game) }
            }
            Divider()
            HStack {
                Button("Use Global Settings") { list.map { library.clearOwn($0, for: game) } }
                    .disabled(
                        !(list?.settings.contains { library.own($0, for: game) != nil } ?? false)
                            && library.ownButtonMap(for: game) == nil)
                Text(
                    library.isBusy(game)
                        ? "Changes apply the next time the game starts."
                        : "Shared with the game's Mac app."
                )
                .font(.callout)
                .foregroundStyle(.secondary)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 560, height: 620)
        .task {
            _ = await library.loadGameSettings(for: game)
            loading = false
        }
    }
}

extension GameSettingsSheet {
    /// The settings' sections in the order nxnative lists them; one "Settings" tab saying why there are none.
    private func sections(_ list: LauncherSettings?) -> [String] {
        guard let list, !list.settings.isEmpty else { return [Self.noSettings] }
        return list.settings.map(\.section).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
    }

    private static let noSettings = "Settings"

    /// The tabs, each with the symbol its kind of settings has; a section nxnative adds later gets the sliders.
    private func tabs(_ list: LauncherSettings?) -> [SettingsTabBar.Tab] {
        sections(list).map { section in
            let symbol =
                switch section {
                case "Game": "gamecontroller"
                case "Controls": "dpad"
                case "Performance": "gauge.with.dots.needle.67percent"
                default: "slider.horizontal.3"
                }
            return SettingsTabBar.Tab(id: section, title: section, symbol: symbol)
        } + [SettingsTabBar.Tab(id: Self.modsTab, title: "Mods", symbol: "puzzlepiece.extension")]
    }

    private var tab: Binding<String> {
        Binding(
            get: { chosen ?? sections(library.settingsLists[game.id]).first ?? Self.modsTab },
            set: { chosen = $0 })
    }

    @ViewBuilder private func settings(_ list: LauncherSettings?, _ section: String) -> some View {
        // whose saves the game opens with leads the first tab, once the game has added a user
        if section == sections(list).first, let users = library.accountUsers(for: game) {
            AccountUserSection(game: game, users: users)
        }
        if let list, section != Self.noSettings {
            SettingSections(settings: list.settings, only: section, current: { library.value($0, for: game) }) {
                setting in
                let global = library.globalValue(setting, for: game)
                let follows = global ?? setting.defaultValue
                SettingRow(
                    setting: setting, own: library.own(setting, for: game),
                    follows: follows, followsLabel: "",
                    resetHelp: "Reset to \(global == nil ? "default" : "global"): \(setting.title(for: follows))",
                    overridden: library.overridden(setting)
                ) { library.setOwn($0, setting, for: game) }
            }
            // the button map isn't a row of the list: with the controls, or on the first tab without them
            if section == "Controls" || (!sections(list).contains("Controls") && section == sections(list).first) {
                GameButtonMapSection(game: game)
            }
        } else {
            Section {
                Label(
                    "nxnative lists a game\u{2019}s settings once it\u{2019}s built. Play or rebuild it, then look again.",
                    systemImage: "slider.horizontal.3"
                )
                .foregroundStyle(.secondary)
            } header: {
                Text("No Settings")
            }
        }
    }
}

/// The save Play uses, kept with "Don't ask again" when the game's Mac app has a save of its own (SaveChoiceView).
private struct SaveChoiceRow: View {
    let choice: SaveChoice
    let askAgain: () -> Void

    var body: some View {
        HStack {
            Label(text, systemImage: "externaldrive")
            Spacer()
            Button("Ask Again", action: askAgain)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    private var text: String {
        switch choice {
        case .nxplay: "Play uses NX Play\u{2019}s save, not the Mac app\u{2019}s own."
        case .app: "Play uses the Mac app\u{2019}s own save, not NX Play\u{2019}s."
        case .newer: "Play uses whichever save is newer: NX Play\u{2019}s or the Mac app\u{2019}s own."
        }
    }
}

/// Game Settings' User: which of the game's local users it opens with (DM_USER), as the game's Mac app picks it.
private struct AccountUserSection: View {
    let game: Game
    let users: AccountUsers
    @Environment(Library.self) private var library

    var body: some View {
        Section {
            Picker(
                "User",
                selection: Binding(
                    get: { library.accountUser(for: game) }, set: { library.setAccountUser($0, for: game) })
            ) {
                ForEach(users.users) { user in Text(user.name).tag(user.slot) }
            }
        } footer: {
            Text(
                "Each user has saves of their own. The game adds users from its own user picker; the next play opens with the one chosen here, as the game\u{2019}s Mac app does."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}
