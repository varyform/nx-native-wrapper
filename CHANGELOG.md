# Changelog

User-visible changes to NX Play, `nxplay` and the setup. The format follows [Keep a Changelog](https://keepachangelog.com).

## Unreleased

## 2.29.0 — 2027-01-01

### Added

- **Save folder** (Settings › Saves), for games built on a drive that can't keep saves, such as exFAT or a network share: choose a folder on an APFS drive, and those games save there, across rebuilds. Save backup, cloud saves, Transfer Saves, Get Info and Remove Game follow them. A save the game already has is copied there at its next play, and Play asks when both places have one ([#47](https://github.com/varyform/nx-native-wrapper/issues/47)).

## 2.28.0 — 2026-12-27

### Fixed

- **Cloud saves keep syncing in games built with nxnative from 2026-12-27 on.** Those builds no longer count the last sync an older build noted, or one with another cloud folder, and leave the choice to the player when the two saves differ, but Play didn't ask: the game played on with this Mac's save, without the newer one from your iPhone, and sent nothing. Play now asks which save to use.

## 2.27.1 — 2026-12-23

### Fixed

- **Game Controls shows the keys as your keyboard labels them**, Z Q S D for the left stick on an AZERTY keyboard, and follows the Mac's layout when you switch it. It showed a QWERTY keyboard's letters on every Mac. The games already went by where the keys are, so nothing changes in play ([#46](https://github.com/varyform/nx-native-wrapper/issues/46)).

## 2.27.0 — 2026-12-23

### Fixed

- **Play finds the save of a Mac app that isn't in the game's folder**, such as one you moved to Applications or built with nxnative's own Mac app (NxNative). When that save is newer than NX Play's, or NX Play has none yet, Play asks which one to use. Before, the game started over without a word, though the app's save was still there.

## 2.26.0 — 2026-12-21

### Added

- **Tools › Activity Log** (⌥⌘L) lists what you did in NX Play and what it did by itself, with when, how long it took and how it ended: plays, builds and the time they waited in the queue, installs, deletions, save copies and changed settings; and update checks, save backups, artwork downloads, new nxnative code, drives, devices and paired Macs that came and went, and the Mac's sleep. You can search it, show only one side, and copy lines from it. It stays on your Mac, as text in `~/Library/Logs/NX Play/Activity.log`.

## 2.25.1 — 2026-12-21

### Added

- **Cancel Waiting** under the Builds list takes every waiting build off the queue at once, say after Extract All or Update All Builds queued more than you wanted. The build that's running goes on.

## 2.25.0 — 2026-12-21

### Added

- **A game keeps its name and icon when you delete its build** in Free Up Space, along with its version and languages, until you build it again. Before, a game without a build went back to its folder's name. Builds deleted with an earlier NX Play get theirs back at their next build.
- **Search in Free Up Space** (⌘F), by name, title ID or folder name. A kind's checkbox then selects it only in the games shown. What you selected before stays selected, and the window says when some of it isn't shown.

### Changed

- **Free Up Space has a new layout**: the drives' bars are side by side, and the kinds are in a column beside the games, so the list of games gets the window's height. The bars' colours are shown next to the kinds, and a kind with nothing to delete isn't listed.

### Fixed

- **Free Up Space says what deleting game files and builds really means**: a game without its game files can still be rebuilt from what its build extracted, and needs them back only for a new update or DLC. A game without its build goes back to **Not Extracted**, where Extract, not Play, builds it again.

## 2.24.0 — 2026-12-21

### Added

- **Free Up Space lists the extracted game of older updates** under **No longer used**. When you add a newer update, nxnative extracts the whole game again beside the old copy and leaves the old one there, 28 GB for Tomb Raider. The game runs only from the newest.

### Removed

- **Keep only the unpacked copy of NSZ and XCZ games** (Settings › General): since 2026-12-18 nxnative deletes the unpacked copy once it has extracted the game, so a compressed game no longer takes its space twice and the setting had nothing left to do. Your NSZ and XCZ files stay where they are.

## 2.23.1 — 2026-12-19

### Fixed

- **Free Up Space shows an external or network drive's free space**: macOS gives no figure with purgeable space for those drives, and NX Play took that as none free, so the bar showed the drive as full.

## 2.23.0 — 2026-12-19

### Fixed

- **macOS no longer takes NX Play itself for a game**, which let it turn Game Mode on while NX Play was in front: that holds back other apps, and can make their audio crackle. If macOS still shows Game Mode for NX Play after the update, turn it off once in the Game Overlay.

## 2.22.0 — 2026-12-18

### Added

- **Search in NX Play for iPhone and iPad**: the library's search field finds a game by the words in its name or the start of its title ID, and the controller moves through the games it finds.

### Changed

- **A newer Xcode's Metal compiler builds again without a setting**: nxnative now stops a build only for a Metal compiler older than its minimum (Xcode 27.0), not for any but the one it tested. NX Play's failure card recognizes nxnative's new message, and the setting is now **Allow a Metal compiler older than nxnative needs**. `bin/setup --check` asks nxnative itself whether its builds go on.
- **Stop asks the game to quit first**, as ⌘Q in the game does, the way nxnative now asks front ends to stop a game: a game that saves on its way out keeps its progress instead of losing what it hadn't written yet. A game that hasn't quit after 10 seconds is stopped as before, and **Force Stop** doesn't wait. Quitting NX Play while a game plays asks it the same way, and waits for it.

## 2.21.1 — 2026-12-13

### Added

- **The log says how long a build took**: "nxplay: done in 3m 12s". A play that built first says the build's time, up to the game's start.

### Fixed

- **The progress bar follows a build's first stage**: the first stage's events were read without their stage number, so the bar stayed empty until stage 2 and the log said [0/6].

## 2.21.0 — 2026-12-12

### Added

- **Favorites**: **Favorite** (⌘D, in the Game menu and a game's context menu) puts a game in a Favorites section above Games and Not Extracted, in the grid and the list, whether it's extracted or not.
- **⇧⌘K opens Free Up Space** (Tools › Free Up Space…).

### Changed

- **Free Up Space shows Metal's leftovers from the last day**: instead of Zero KB over gigabytes too recent to delete (as after building every game on a new Mac), the row says how much there is and when the first of it can go.
- **Update All Builds explains itself once, for everyone**: the Gamer and Old school choice is gone, with one explanation of why a build can take an hour in its place.

## 2.20.3 — 2026-12-10

### Fixed

- **NX Play no longer crashes while it builds in the background with the log open**: a build that ended changed its row's height in the Builds list as the row moved, which macOS's list could crash on.

## 2.20.2 — 2026-12-10

### Fixed

- **A red version newer than nxnative's profile**: its tooltip no longer suggests putting an update in the game's folder (one that's the profile's own version, as 1.0.0 for a 1.0.3 copy); it says the version is newer than any nxnative verified, and a later nxnative may add it.

## 2.20.1 — 2026-12-10

### Added

- **A version nxnative didn't verify shows in red**: when a build packs a version of a game that nxnative's profile wasn't brought up on (an older copy beside a newer profile, say), the card's version and the list's are red until a build of a verified version, and their tooltip and Get Info say which version nxnative verified.

## 2.20.0 — 2026-12-09

### Added

- **Switch 2 back buttons**: a custom button map can give the GL and GR buttons of a Switch 2 Pro Controller or Joy-Con 2 charging grip a button to press, in Settings › Games › Buttons or a game's own Controls. They press nothing until then, and need a game built with nxnative from 2026-12-09 on.
- **Mods reach iPhone and iPad**: an IPA or a device install packs the game files of the mods that are on, in their order, and the app layers them over the game's. This needs an nxnative that can pack them; an older one builds the app without them and says so. Code plugins stay Mac only.

### Fixed

- **A game without artwork fits its icon in the Builds list**: the controller placeholder no longer spills over it.

## 2.19.1 — 2026-12-07

### Changed

- **The library's cards are redesigned**: the artwork on its own and a background behind each card; the badges follow the version in place of the title ID, which the list and Get Info still show; a build's progress takes the version's line; Cancel and Stop have icons and keep their height when a narrow card shows the icon alone. A row holds as many games as before.

### Fixed

- **Free Up Space's drive bars fill in with colour while it measures**, as System Settings' do, instead of staying grey until the end.

## 2.19.0 — 2026-12-07

### Changed

- **Next Filter and Previous Filter** (View › Show) are ⌘] and ⌘[ now, in one hand's reach, instead of ⌃Tab and ⌃⇧Tab.
- **Console Mode** shows only the games the main window's filter and genre show.
- **Console Mode follows Buttons by letter**, nxnative's new game setting, when it's on in Settings › Games: an Xbox or PlayStation controller's A is the button marked A there too, and the hints show it.

### Fixed

- **The arrow keys move the selection in the grid**, as they do in the list; they used to beep.

## 2.18.0 — 2026-12-06

### Added

- **Build folder** in Settings › General: new builds go to a folder of their own, with their Mac apps and IPAs, instead of beside each game (nxnative's `--build-root`, from 2026-12-06). Games on a big, slow or shared drive build and play from a fast one. A game that already has a build keeps it where it is, until Game › Move Build to Build Folder (or Move Their Builds Here… under the setting, for them all) moves it there with its saves. Remove Game, Free Up Space (with the folder's drive in its bars) and save backups take what a game has there. While the folder's drive is disconnected, its games ask for it instead of building anew with an empty save; a second copy of a game builds beside its own files; a build a paired Mac asks for still goes into the shared game folder. Changing or clearing the setting keeps the old folder's builds playing, and offers to move them to the new folder or back beside their games. Free Up Space lists what no game has in the folder any more, and the library sees builds, apps and IPAs come and go there. Keep only the unpacked copy copies the unpacked file in from a build folder on another drive in the background, the game busy meanwhile.

### Changed

- **Pause when the game window loses focus** (a game setting of nxnative from 2026-12-05 on) is greyed out, saying why, while Controllers work while another app is in front is on: the game keeps running in the background then, and the pause did nothing.

### Fixed

- **Signing with a certificate** with a provisioning profile for one App ID gave every game that App ID as its bundle ID, so installing one replaced the one before ([#44](https://github.com/varyform/nx-native-wrapper/issues/44)). Each game now keeps its own, as Feather signs, and the Install & IPA window remembers each game's profile.

## 2.17.0 — 2026-12-05

### Changed

- **New games show by themselves:** NX Play watches the games folders, so a game copied in while it stays in front shows with its copy's progress, without a refresh. The toolbar's Refresh button is gone; View › Refresh (⌘R) stays for a file server, where another Mac's changes aren't reported.
- **Input Monitoring asked for in Settings:** choosing Each keyboard joins as a player in Settings › Games › Controllers asks for it at once and shows whether it's allowed, instead of the first play asking and the keyboards staying one player until the game started again.
- **Shorter Controllers and Buttons text:** each Players choice and switch explains itself under its own row, instead of one long footer.
- **Buttons on an older build:** Game Settings › Controls says when the game's build is from before button remapping and needs a rebuild, instead of the map doing nothing.
- **Advanced settings always show:** in Game Settings and Settings › Games they're under an Advanced heading at the end of each tab, instead of behind a disclosure.

## 2.16.0 — 2026-12-04

### Added

- **Keyboards as players of their own** in Settings › Games › Controllers › Players: the keyboards join at their first key press, together as one more player or each keyboard as its own (nxnative's `DM_KBD_PLAYER`, games built from 2026-12-05 on). Each keyboard needs Input Monitoring, which the first play asks for.

### Changed

- **Settings › Games in sections:** Game, Controls, Performance and Controllers each have a tab of their own, instead of one long page.

### Fixed

- **No Keyboard mode in Game Settings:** games built with nxnative from 2026-12-05 on list it among their own settings, where Settings › Controllers' Players overrode it. Its choices are in Players now.

## 2.15.0 — 2026-12-04

### Added

- **Buttons** in Settings › Games: swap A/B and X/Y so an Xbox or PlayStation controller goes by its labels, or choose what each button presses. A game can have its own in Game Settings › Controls, which its Mac app uses too. It needs a game built with nxnative from 2026-12-04 on (`DM_PAD_MAP`).

### Fixed

- **No second Controllers in the background in Game Settings:** games built with nxnative from 2026-12-04 on list it among their own settings, where it did nothing, since Settings › Controllers' toggle decides every play. It now shows only there.

## 2.14.0 — 2026-12-03

### Added

- **Genre** in the Sort and Filter menu (and View › Show): shows only the games of one of the eShop's genres, most common first with how many games have each. The search finds genres too, so "rpg" lists the RPGs.

### Fixed

- **Searching from the bottom of the grid shows the results:** the grid goes back to the top when the search or the filter changes, instead of staying scrolled past a shorter list.
- **Switching back to NX Play no longer pauses with a big library:** it rereads the games folders in the background, and a game's settings list only when its build rewrote it. With 800 games the pause was about a second.

## 2.13.0 — 2026-12-03

### Added

- **User** in Game Settings' Game tab, once a game has added a local user from its own user picker: the user the next play opens with, by the name the game shows, for nxnative's new local users (`DM_USER`, nxnative 2589dfc5). The game's Mac app opens with the same user. Play's question when the cloud's save and this Mac's both changed is about that user's save.

### Fixed

- **Play no longer asks about cloud saves that hadn't changed** for a game whose save keeps a capacity record (`save.size`): since nxnative 60f0fe50 the host's save hash takes those records in, and NX Play's didn't.

## 2.12.3 — 2026-12-02

### Fixed

- A mod's code patches no longer say they go in "at its next play" when the game's build is kept: a kept build plays as it is, so the row says they go in when you rebuild it.

## 2.12.2 — 2026-12-02

### Added

- Drop a mod's `.zip`, `.7z` or `.rar` from Finder on Game Settings' Mods tab to add it, as **Add Mod from Archive…** does. While a file is dragged over the tab, a drop zone covers the list.

## 2.12.1 — 2026-12-02

### Changed

- Game Settings is split into tabs, one for each kind of setting the game has (Game, Controls, Performance) and one for its mods, instead of one long list.

## 2.12.0 — 2026-12-02

### Added

- Game › Get Info (⌘I) shows everything about a game in one place: its version, languages, game files, when and with which nxnative commit it was built, and what each part takes on disk, from the game files and build to the saves, mods and Mac app. nxnative's notes on the game are there too.
- **Add Mod from Archive…** in Game Settings › Mods: pick the `.zip`, `.7z` or `.rar` a mod comes in, and NX Play unpacks it with macOS's `tar` into a hidden folder of the game's `Mods` folder, finds the mod (at the top, inside a folder or in Atmosphère's `atmosphere/contents/<title ID>` layout) and moves it into a folder of its own, named after the archive or that folder, with a number added when the name is taken. An archive holding several mods side by side is a pack of alternatives: they all go in, off, to turn on the one you want. A mod with code plugins (`exefs/subsdk<N>`) or code patches (`.ips`, `.pchtxt`) names them and asks before it goes in, as they run inside the game with your access to your files. An archive with a `..` or absolute path, or anything that isn't a plain file or folder (a symbolic link), is refused whole, so nothing lands outside the `Mods` folder.

### Changed

- Game › nxnative Notes… is now part of Get Info.

### Fixed

- A mod folder holding several code patch mods side by side (such as `30fps/` and `60fps/`) no longer counts as one mod with all of them on: NX Play looks for patches only in the mod's own folder and its `exefs_patches/<name>` or `atmosphere/exefs_patches/<name>`.

## 2.11.0 — 2026-12-02

### Added

- Mods' code patches (`.ips` and `.pchtxt` in `exefs_patches`, such as 60 fps patches) work: nxnative builds them into the game, and turning such a mod on or off rebuilds the game, and its Mac app, at its next play.
- A game's LAN play works when NX Play starts it: NX Play now lets games look for the other players on your network.

### Changed

- Free Up Space and Remove Game keep a game's SD card folder (`<title ID>_build/sdmc`) with its saves, and the game's Mac app uses the same one.

## 2.10.0 — 2026-12-01

### Added

- **Switch 2 controllers** (Joy-Con 2, Pro Controller 2) in a game played from NX Play. macOS asks the app that starts a game for Bluetooth, so NX Play now gives it a reason and asks for access before the first play with the setting on. A game without a Mac app keeps them off, since nxnative's host takes them only inside an app; the log now says so and to use Make Mac App.

## 2.9.0 — 2026-12-01

### Added

- **Builds list** beside the log: the build running, the builds waiting their turn and the ones finished since NX Play opened. Picking one selects its game and shows its output. Drag a waiting build to change its turn, or use **Build Next**, **Remove from Queue** or **Cancel Build** in its context menu. **Clear** takes the finished builds off the list, and each game keeps its log. While builds wait for the power adapter, the status bar and Console Mode name the next one to start, no longer the first by name.

## 2.8.0 — 2026-12-01

### Added

- **Controllers work while another app is in front** in Settings › Games › Controllers, off by default. A game keeps its controllers, and keeps running, when you switch to another app with its window still in view, for playing beside a guide or a video. The keyboard and mouse go to the app in front, and minimizing the game still pauses it. It needs a game built with nxnative from 2026-12-01 on (its DM_PAD_BACKGROUND, with DM_FOCUS_KEEP for games that pause out of focus).

## 2.7.0 — 2026-11-30

### Added

- **Move to Trash** for a mod, in its row's context menu in Game Settings. Its folder goes to the Trash, where Finder can put it back, and out of `Mods/order.txt`, so a folder of the same name added later starts on and last like any new mod. A mod that's on stays while its game plays or builds. On a volume without a Trash the mod stays too, and NX Play says why: it never deletes a mod for good.
- **A game whose game files were deleted** (Free Up Space) still rebuilds, from what its build extracted of them, as nxnative now can: nxnative updates, Update All Builds, Update Mac App, Install on Device and Build IPA work as before, with no keys needed. Its files are needed again only for a new update or DLC of the game, for one program of a multi-program collection, or for a Switch 2 game with DLC images in `aoc/`.

## 2.6.2 — 2026-11-27

### Fixed

- An nxnative update cut off halfway is now really finished by the next play or rebuild, as 2.5.2 meant to do. Its check gave up whenever a file the update had already changed was there, which is always the case, so every update after it still stopped at "Your local changes to the following files would be overwritten by merge" ([#38](https://github.com/varyform/nx-native-wrapper/issues/38)). A change of your own in the nxnative folder is still never overwritten.

## 2.6.1 — 2026-11-27

### Fixed

- A collection of several games (a multi-program application, such as the Metal Gear Solid Master Collection) whose game program was last built on its own no longer loses that program's rebuild. When the whole collection was rebuilt, the copy of the old build was put back over the new one at the end, with "the rebuild did not finish" after a build that had finished.

## 2.6.0 — 2026-11-27

### Added

- **Contribute prewarm lists to nxnative** in Settings › General, on by default. nxnative's newest Mac and iPhone apps send nxnative the pipelines a game prepared while you played, with its title ID and version, so later builds stutter less for everyone. The Mac app's own switch for this is in its settings window, which Play skips, so NX Play's setting now decides it. Turned off, an iPhone app is built without it.

## 2.5.4 — 2026-11-25

### Fixed

- An nxnative update no longer gives up with `cannot lock ref 'refs/remotes/origin/main'` when another fetch runs in the same nxnative folder at that moment, such as a play from NX Play and one from the Terminal. It tries again a second later.

## 2.5.3 — 2026-11-24

### Fixed

- `DM_SAVE=<folder> nxplay <game folder>` plays with that save folder, as nxnative's message for a game on exFAT suggests. The build's launcher set its own save inline, which overrode the environment, so the game still saved to the build. A play whose save is on a drive that isn't APFS, where nxnative can't write a save, now says so when it starts, with what helps.

## 2.5.2 — 2026-11-24

### Fixed

- An nxnative update cut off halfway, by a Stop or by quitting NX Play while it ran, for example, no longer breaks every rebuild after it. It left nxnative's files half old and half new, so each later update stopped at "Your local changes … would be overwritten by merge" and builds failed with errors such as `'nvn_cover.h' file not found`. The next play or rebuild now finishes that update. A change of your own in the nxnative folder is still never overwritten.

## 2.5.1 — 2026-11-23

### Added

- Beside the first section's count, the library shows the filter that's on, if any, and the order as icons, so a count isn't taken for all the games. Click it for the same choices as the toolbar's Sort and Filter menu.
- Free Up Space shows a storage bar for each drive its files are on, as System Settings › Storage does: how much each kind takes, the rest of what's used, and what's free. The bars fill in as the sizes are measured, the rest striped until then; hover a part for its size.

### Changed

- The library's first section is called **Games** instead of **Extracted**.

### Fixed

- The View menu no longer shows, at times, an empty line above **as Grid**.
- Coming back to NX Play with Free Up Space open no longer refreshes the library twice and measures every game again, which made the app slow to respond.

## 2.5.0 — 2026-11-23

The pictures a game saves to its album are kept with your Pictures, and a mod can bring code that runs with the game.

### Added

- Game › Show in Finder › Screenshots: the pictures a game saves to the Switch's album, such as Pokopia's in-game camera, now that nxnative saves them. They go to `~/Pictures/nxnative/<title ID>`, where the game's Mac app puts them too, so Free Up Space and Remove Game leave them alone.
- Mods with code: a mod's code plugins (`exefs/subsdk<N>`, made with exlaunch) load on the Mac, beside its files or on their own, now that nxnative can load them. Before the first play with one on, NX Play has nxnative rewrite them for its host, and again after an nxnative update changes the rewriter. Game Settings › Mods names them. A mod that replaces the game's own code still can't be used.

## 2.4.1 — 2026-11-21

Fixes Play and Rebuild stopping at once with exit 1 in 2.3.0 and 2.4.0.

### Fixed

- Play and Rebuild stopped right after the nxnative update check with "nxplay: failed (exit 1)" and nothing else, for every game built before 2.3.0 that hadn't been played since (issue #36). The check for shaders saved while playing failed on a build that had none yet. A play on a games folder this Mac can't write to could stop the same way, and now plays without saving those shaders.

### Changed

- Console Mode shows the top of the selected game's banner: on a screen wider than the artwork, the cut is at the bottom, where it fades out, instead of top and bottom alike.

## 2.4.0 — 2026-11-21

A shader a game's build lacks can be made while you play, and a Switch 2 game packed without its DLC can get it from a folder beside it.

### Added

- Settings › General › Translate missing shaders while playing (testing): a shader a game's build lacks is translated the first time the game uses it, by nxnative's new runtime translator, so the scene draws after a short wait instead of without it. It's off by default while nxnative tests it, and works for NVN games on the Mac.
- DLC for a Switch 2 game packed as a NUP without its own: put the DLC's RomFS images in an `aoc` folder beside the NUP, named `<index>.img`, and every build includes them through nxnative's new `--aoc-dir`. Adding or removing an image rebuilds the game at its next Play, and Remove Game takes the folder with the game.

## 2.3.0 — 2026-11-21

Games that compile shaders while they play now get them in their next build, and the library's filters have keyboard shortcuts.

### Added

- Keyboard shortcuts for the game filters: ⌥⌘1 to ⌥⌘5 show all games, Switch 1, Switch 2, the games that need attention or kept builds, and ⌃Tab (⌃⇧Tab back) steps through them, skipping a filter with no games (View › Show).
- A game that compiles shaders while it plays gets them in its next build. Each play saves them, and the build adds them through nxnative's new `--glslc-play`: a scene that drew without one (the log says the shader is "not in the shader map") draws after Rebuild or the next nxnative update. Free Up Space keeps them with the saves.

## 2.2.0 — 2026-11-20

When a game fails to build or start, NX Play now explains why, and a failed update no longer costs you a game that worked.

### Added

- **Why it failed, above the log.** Most failures happen inside [nxnative](https://github.com/seedds/nxnative), the project NX Play uses to build and run games, and NX Play can't fix those. A failed build or game now shows a card that says which part stopped (nxnative's build, the game in nxnative, or NX Play itself) and what can help.
- **Plain explanations for the failures nxnative is known to print**, with what to do. A game profile that's out of date (the Ocarina of Time failure in #34) needs an nxnative update, then a rebuild. When macOS's Metal compiler crashes while shaders are prepared (#35), **Try Again** often gets through. The card also covers keys that can't open the game files, a full drive (with **Free Up Space**), and a game nxnative doesn't know yet.
- **nxnative's newer changes for the game**, with **Update and Rebuild** to bring them in. When there are none yet, the card says so, so you know to wait instead of retrying.
- **nxnative's GitHub issues that name the game**: that's where a failure gets fixed, often with a workaround. Only the game's title ID is sent to GitHub's public search. The lookup runs at most once an hour per game, backs off when GitHub asks, and can be turned off in Settings.
- **Copy Details** fills in what an nxnative issue asks for: the game and its version, nxnative's commit, your Mac and macOS, and the end of the log. **New nxnative Issue** opens the form.
- **A failed rebuild leaves the game playable.** An nxnative update rebuilds a game in place, so a rebuild that failed partway used to leave nothing to play. Now nxplay first clones the build, which on an APFS drive is instant and takes no extra space. If the rebuild fails, is cancelled or is cut short, the old build comes back. **Play Current Build** plays it as it was, and **Keep This Build** stops the next update from trying again. On other drives (exFAT, a network share) the rebuild goes ahead without the copy and says so. A game that crashes after it started never rolls back its saves.

### Changed

- The message about a Metal compiler nxnative didn't test is now part of the failure card, instead of an alert.

## 2.1.4 — 2026-11-19

### Added

- **Microphone** in Game Settings, for games that can hear one (nxnative's new setting, off by default). macOS asks the app that starts a game, so NX Play now asks for microphone access the first time you play a game with it on. Before, the game would have been refused.
- **Polish and Thai** as game languages, for games that have them: nxnative reads both from the game's data now.

## 2.1.3 — 2026-11-17

### Fixed

- **Free Up Space and nxnative's new build folder layout.** Since 2026-11-15, nxnative moves what a build or a play no longer uses (old shader libraries and compile caches, unused pipeline files) into the build's `obsolete` folder, which can reach tens of GB per game. Free Up Space lists it as **No longer used**, apart from the build, and lets it go whenever the game isn't building or running. It also lists the shader compile cache again: nxnative keeps one per shader chain now (`cas-<chain>.db`), and Free Up Space only looked for the old `cas.db`.

## 2.1.2 — 2026-11-17

### Added

- **Saves of a game's other players**: nxnative now lets a game's players 2 to 8 have accounts of their own, with saves beside the main one. Save backup backs them up too, with their list and the game's device save, which it used to leave out. When a game's Mac app has a save of its own, Play's question about which save to use counts their saves as well.

### Changed

- **Show in Finder** is a submenu: the game's folder (⇧⌘R) and build folder, Saves, Cheats, Mods, Build Logs, and the IPA or Mac app. The five Open… and Show… items it replaces made the game's menu long. The build folder has an item of its own now; Show in Finder used to open whichever one the game had.

## 2.1.1 — 2026-11-15

### Fixed

- **A build folder linked from another volume** ([#32](https://github.com/varyform/nx-native-wrapper/issues/32)): a game whose `<title ID>_build` is a symbolic link, such as one kept on an APFS disk image because its games folder is on exFAT, showed as Not extracted. It's now the game's build, and Remove Game and Free Up Space empty the folder it points to, not just the link. Thanks to @heyflorin for the report and the fix.
- **What's New in Settings › Updates**: the notes were right-aligned, with ragged lines and bullets. They now read from the left, as in the update banner.

## 2.1.0 — 2026-11-14

### Added

- **Install & IPA window**: **Install on Device…** and **Build IPA…** open one window for the game, which starts from your last choices: install on a device or make an IPA file, the game files in the app or copied on their own, and how it's signed.
- **The game files copied on their own** ([#30](https://github.com/varyform/nx-native-wrapper/issues/30)): the app or IPA leaves the game's RomFS out, so it's a fraction of the size and quick to reinstall after a rebuild. Installing on a device, NX Play copies the game files into the app's folder once per game version (over USB, or over Wi-Fi for a smaller game) and skips the copy when the device has them. For an IPA file, Finder shows the game's `RomFS.img` beside it, to copy to the device yourself. In `nxplay`: `--without-game-files`, with `--ipa` or `--device`.
- **Signing with a certificate** ([#31](https://github.com/varyform/nx-native-wrapper/issues/31)): a `.p12` certificate and its provisioning profile sign the IPA, as sideloading tools do, without an Apple account in Xcode, and NX Play can install it on a device the profile lists. The window checks the password and shows the profile's team, app ID, devices and expiry; the password is kept in the login keychain. In `nxplay`: `--sign-p12`, `--sign-profile` and `--install-on`.

## 2.0.2 — 2026-11-14

Pair your iPhone or iPad by scanning a QR code, and reach the Mac over Tailscale from anywhere. Thanks to @saphid for this one ([#29](https://github.com/varyform/nx-native-wrapper/pull/29)).

### Added

- **Pair NX Play for iPhone and iPad with a QR code**: Settings › Devices › **Show QR Code…** shows a code with the Mac's addresses and the pairing code; **Scan QR Code** on the device pairs in one step (the camera app opens it too, and **Copy Link** pastes through Universal Clipboard). The device asks first, and sends the code only to an address that answers as NX Play on that Mac. The QR window stays out of screenshots and screen sharing and closes after three minutes; the device keeps the code in its Keychain.
- **Tailscale**: the QR code and Settings › Devices include the Mac's Tailscale name and addresses when Tailscale runs, so the device reaches the Mac from anywhere on your tailnet. NX Play only reads Tailscale's status and changes none of its settings. Bonjour still finds the Mac only on the same local network.
- **Settings › Devices lists the Mac's real addresses** (IPv4, IPv6, `.local`, Tailscale), folded under **Addresses (N available)** until you open it, and a **Port** field for when another app has 47474. The device takes any of them, IPv6 in brackets included.

### Fixed

- **The iPhone didn't find the Mac**: after NX Play was replaced, macOS could hold back its Bonjour service for half an hour while it applied its local network rules to the new copy, with the server listening all along. NX Play now watches for Bonjour to confirm the service, says in Settings when it hasn't, and registers it again until it's visible. On the device, the Macs found are resolved to the address they answer at, a Mac on two networks shows once, Local Network access turned off says so instead of looking forever, and a failed search starts again.
- **The device keeps its pairing when the Mac moves**: it tries the Mac's other confirmed addresses before calling it offline; a failed pairing attempt leaves the current pairing as it was. When Bonjour sees the Mac's ID at a new address, the library offers to pair again instead of sending the saved code there (the ID is public, so anything on the network could claim it). Requests go straight to the Mac: no proxy, no redirects. Cancel and Unpair now stop a pairing under way, and an old reconnect or refresh can't overwrite a newer pairing. Errors say what to check (Wi-Fi, Tailscale, Local Network access, the port).
- **A long or emoji Mac name** could make a QR code the device refused as too long or damaged; the Mac now shortens the name to fit, and lists any address it had to leave out.
- **An IPv6 address typed on the device** made no URL ("Bad address"), and **Tailscale names (`*.ts.net`)** were refused by iOS for plain HTTP.

## 2.0.1 — 2026-11-14

### Added

- **Free Up Space clears Metal's leftovers.** Each game run leaves Metal's compiler state for its pipeline capture in the user cache folder, about 45 MB a time, and nothing ever removes it: one Mac had 89 GB of it after a few weeks. **Tools › Free Up Space** now lists it on its own row, the folders untouched for a day, and can't delete it while a game runs.

## 2.0 — 2026-11-12

Shader compilation says 90 minutes to go? MacBook fans spinning up like it's about to take off? Hand the build to another Mac.

**Introducing remote builds.** Turn on **Allow remote builds** on the Mac that does the heavy lifting, a Mac mini on a shelf or a Studio under the desk, and pair your laptop with its one-time code. Its games show up in a tab in your toolbar: Build, Rebuild or Stop, with live progress and the full log, while your laptop stays cool and quiet. Keep your games in a folder both Macs share, and your laptop shows that build right on the game's card and won't start the same build twice. When it's done, the game is built: just press Play.

**And fully hands-free:** with **Install updates automatically when idle**, the building Mac installs NX Play updates by itself and opens again once nothing is building or playing. It keeps up with every release without anyone walking over to it.

### Added

- **Building on another Mac.** Settings › Remote › **Allow remote builds** lets another Mac on the network pair with a one-time code and build this Mac's games. On that Mac, a tab in the middle of the toolbar shows this one's games, to build, rebuild or stop one (its button or its right-click menu) and follow its log. It can't play, change settings or reach the files. A game in a games folder both Macs have shows the other Mac's build in its card and doesn't build here while that runs.
- **Install updates automatically when idle** (Settings › Updates): a downloaded update installs by itself once no game or build runs and NX Play is in the background or hasn't been used for 10 minutes, then NX Play opens again.

### Fixed

- **A rebuild from a games folder on the network** no longer stops at the shader step with `unable to open database file`. A game built while its folder was on a local disk keeps its shader cache in a mode SQLite can't open over the network, so nxplay switches the cache to one that works there before building.
- **The log** no longer shows a new nxnative commit in red when its description quotes a problem, such as `[RED]`.

## 1.9.0 — 2026-11-12

### Added

- **Mods.** A game's file mods (textures, models, text, sounds) load without a rebuild, through nxnative's RomFS overlay. **Game › Open Mods Folder** opens the game's `Mods` folder, one folder for each mod, as mods come for a Switch SD card. In **Game Settings**, turn each one on or off and drag them into order: the higher one wins a file two of them change, and each row says how many of its files come from a mod above it. The list follows the folder while it's open. The log lists the mods each play loads, and the game's Mac app loads them too. Code mods (`exefs`) can't work, as nxnative builds the game's code beforehand. (Issue #27, after PR #18)

## 1.8.11 — 2026-11-11

### Changed

- **Console Mode's game details fade out at the bottom** while there's more below, as they do at the top. The screenshot row was cut straight across there and looked cropped; Down still brings the whole row into view. (Issue #25)
- **A game's app gets the store's icon through nxnative's own `--fallback-icon`**: nxnative gives it only when the game has no icon of its own, from its update or its base game, instead of NX Play guessing from the extracted files. A game that hasn't been extracted yet when it's packed gets it too. A game pinned to an older nxnative checkout keeps the way before.

### Fixed

- **With cloud saves on, a play whose cloud save can't be read** (offline, or iCloud couldn't download it) no longer waits another 10 seconds for it once the game starts. NX Play tells nxnative the cloud wasn't read, as nxnative's front-end guide now asks, and as before neither save is replaced when both changed: the next Play asks.

## 1.8.10 — 2026-11-11

### Added

- **Artwork for Switch 2 games:** the community list NX Play takes the eShop's artwork and details from has no Switch 2 games, so they had no banner, icon, description or screenshots. A game the list lacks now gets them from its page on Nintendo's US store, which also covers Switch games newer than the list. A game whose files have no icon of its own (one packed from a `.nup` may not) shows that icon in the library and behind Console Mode, and its Mac app, iPhone app or device install gets it as its app icon. (Issue #24)

## 1.8.9 — 2026-11-11

### Changed

- **Settings resizes:** drag the Settings window's edge to make it taller or shorter; every tab scrolls in the height you give it, and Settings opens at that height next time. Its width stays as it was.

### Fixed

- **Settings no longer crashes:** NX Play 1.8.8 crashed on switching to another Settings tab, General to Devices or any other, as the window resized itself over and over to fit the tab.

## 1.8.8 — 2026-11-10

### Added

- **60 or 120 fps for games nxnative has no profile for:** nxnative's **Frame rate** comes only with a game it has tested, so a game without a profile runs at the rate it asks for, often 30. Game Settings now offers such a game **Frame rate (untested)**: 60 fps, or 120 fps on a Mac with a 120 Hz screen, a frame each display refresh. That's right for a game that keeps time by the clock (Wreckfest) and too fast for one that counts frames, so it's each game's own choice, and the game's own rate by default.

### Changed

- **Setup no longer installs .NET:** nxnative's game extractor and shader translator are native programs now, so Setup's Install Missing no longer installs the .NET SDK or asks for your password for it. Setup asks for .NET only while your nxnative is older than that change. **Uninstall NX Play…** still offers to remove a .NET SDK Setup installed before.

### Fixed

- **Settings fit a small screen:** a tab taller than the screen, such as General, now scrolls, so its last settings are no longer out of reach under the Dock.

## 1.8.7 — 2026-11-10

### Added

- **Free Up Space removes shader compile caches** ([#21](https://github.com/varyform/nx-native-wrapper/issues/21)): a build's `shader/cache/cas.db` keeps the compiled shaders of every nxnative version that changed them, and can reach tens of GB. Games play without it. The next rebuild compiles the shaders again.

- **Old device install copies are removed** ([#22](https://github.com/varyform/nx-native-wrapper/issues/22)): for each device, Xcode's device service keeps a copy of the app it installed, as big as the game, on the Mac's own disk. It also keeps the copies of older builds of the game. After each Install on Device, NX Play now removes the older ones, and Free Up Space lists every game's copies. Both need Full Disk Access for NX Play, since macOS opens that folder only to apps with it. Free Up Space's **Give Access…** opens System Settings at Full Disk Access, with NX Play's icon beside it to drag into the list.

### Fixed

- **Game Controls lists the right stick** ([#22](https://github.com/varyform/nx-native-wrapper/issues/22)): the arrow keys with Shift held move it, which the window didn't say.

## 1.8.6 — 2026-11-09

### Added

- **Several games folders** ([#20](https://github.com/varyform/nx-native-wrapper/issues/20)): Settings › General › Games Folders takes more than one folder, and their games show as one library. A folder can also be a single game's own folder. Builds and saves stay where they are, so nothing rebuilds. A folder on a disk that isn't connected is marked as such, and its games come back when it's mounted. The window title is now always NX Play, and **Choose Games Folder…** is **Add Games Folder…**.

- **Play asks which save to use when the cloud's and this Mac's both changed:** with cloud saves on, a game played on two devices without a sync in between no longer simply takes the newer save. Play shows when each was saved and on which device, and the other is kept in the save's backups. It needs a game built with a recent nxnative.

- **Press a button to join:** with this nxnative setting on (Settings › Games › Controllers, next to Players), a controller becomes a player at its first button press, so players choose who is player 1. It shows once a game built with a recent nxnative offers it, and the controller list says how players join while it's on.

- **A build that finishes without part of what it makes says so:** the log panel shows "done, with a warning" in orange, and the step's line in the log is orange too. nxnative now packs a Mac app or an IPA even when its pipeline archive fails, and that app builds the pipelines on its first start.

- **Keep only the unpacked copy of NSZ and XCZ games:** nxnative unpacks a compressed game into its build folder and keeps both copies. With this new setting (Settings › General), once a game is built for the Mac, the unpacked NSP or XCI moves into the game folder and the NSZ or XCZ goes to the Trash, so the game takes its space once and is never unpacked again. Turning it on offers to tidy the games built already. It's off by default, since it changes your own files.

## 1.8.5 — 2026-11-08

### Added

- **Games on their own nxnative checkout are marked:** a game whose folder links to its own nxnative checkout gets a purple branch badge, with the checkout and its branch in the tooltip, and Console Mode names the branch. A link that isn't a checkout gets an orange badge, since that game builds with the shared checkout.

- **Sort and filter the library:** a toolbar menu (also View › Sort By and View › Show) orders the grid and the list by name, last played or date added, and can show only Switch or Switch 2 games, the games that need attention, or kept builds. The list gets Last Played and Added columns, and its headers now sort the grid too.

### Changed

- **A card's badges fit however many a game has:** App, Xcode and IPA are icons now, all badges are one height, and the ones that don't fit on a narrow card collapse into a "+N" whose tooltip names them. Switch 2 moved off the artwork to the end of the line under the title, in red.

### Fixed

- **A controller can see what it picks in Play's questions outside Console Mode:** "Update first?" and the save question highlighted the controller's row only in Console Mode, so in the window A answered a row nobody could see. With a controller connected, the window shows the row and the button that backs out too.

- **Two copies of the same game no longer share one "new in nxnative" badge:** the badge, the list of nxnative's changes and nxnative Notes went by the game's title ID, so a freshly rebuilt copy could show the changes an older copy hadn't had yet. Each folder now shows its own, and a copy pinned to its own nxnative checkout no longer lends its notes to the other.

## 1.8.4 — 2026-11-07

### Added

- **A game can build with its own nxnative checkout:** a `nxnative` link in the game's folder pins it to a checkout anywhere — a fork or a branch, or a worktree of the same clone (`ln -s <checkout> "<game folder>/nxnative"`). Extracts, plays, rebuilds, IPAs, Mac apps, device installs, the settings list, the game's badges and its nxnative Notes all use it. nxnative updates pull that checkout, so a branch with no upstream stays frozen. The job's log says which checkout a game used, or that it ignored a link that isn't a checkout.

- **Game › Open Cheats Folder** opens a built game's cheats folder (`<title ID>_build/cheats`), so you can put a downloaded `<build ID>.txt` there. It loads the next time the game starts.

- **NX Play for iPhone and iPad supports iPhone Duo:** the library keeps its tiles on either side of the fold, folded or flat. Installing the app again from the Mac brings this to the device.

### Changed

- **NX Play uses less memory, and loads game icons in the background:** icons are kept at the size they're shown. After scrolling through a library of about 40 games, the app used 148 MB instead of 257 MB.

### Fixed

- **Install on Device and Install NX Play work on a device new to your Apple team:** the signing profile stopped at the devices it was made for, so a newer device refused the app with "This provisioning profile cannot be installed on this device". NX Play now adds the device to the profile with one extra build, once for each game. Keep the device unlocked for that step.

- **Game names no longer show as garbage when the control data compresses its titles:** NACPs from newer SDKs (repacks like Breath of the Wild's, Mario 1.2.1) deflate the language entries; they showed as mojibake in the library, the list and Console Mode.

- **Removing a build no longer deletes a game's cheats:** Free Up Space keeps the cheat files and your choices of which are on, like the saves, and so does Remove Game unless you also remove the saves.

- **Console Mode describes every build step in plain words:** building from a NUP or a dump, the new check of a game's files, and a few other steps showed nxnative's own names, such as `unpack v131072`.

## 1.8.3 — 2026-11-05

### Added

- **More layouts of a Switch 2 dump**, now that nxnative builds them: `exefs/` and `romfs/` directly in the game's folder, as `nup extract` writes them, a dump with only `updates/<version>/`, and a base game whose RomFS is in its update. NX Play didn't list these before.

### Changed

- **A Switch 2 game with no nxnative profile can now be built**: nxnative guesses a profile for a NUP or a dump, as it does for an NSP, instead of refusing it. Its red **No profile** badge is now the grey **Guessed** one. Such a game may still not boot.

## 1.8.2 — 2026-11-04

### Added

- **Switch 2 games from a NUP file** ([#12](https://github.com/varyform/nx-native-wrapper/issues/12)): a game folder can hold one `.nup` file, which nxnative now builds with no `prod.keys`. NX Play lists it, reads its title ID from the file, and builds and plays it, with the same **Switch 2** and **No profile** badges as a dump. Free Up Space and Remove Game treat the `.nup` like an NSP.

### Fixed

- **NSPs beside a dump of the same game**: nxnative builds the NSPs then, and those need `prod.keys`. NX Play treated the folder as a dump: it didn't check for the keys, and could show **No profile**.

## 1.8.1 — 2026-11-03

### Added

- **Switch 2 games**: a game folder can hold a dump of the game's files in place of NSPs, the way nxnative builds a Switch 2 game: `base/exefs`, `base/romfs`, and optionally `updates/<version>/` and `dlc/<title ID>/`. NX Play lists it, reads its title ID from `main.npdm`, and builds and plays it like any other game, with no `prod.keys`. A **Switch 2** badge marks Switch 2 games. nxnative builds a dump only for a game it has a profile for (Donkey Kong Bananza, Splatoon Raiders and Fire Emblem Fortune's Weave so far), so a **No profile** badge marks the others; Extract tries again with nxnative's latest code. Remove Game deletes the dump's `base`, `updates` and `dlc` folders with the rest.

### Changed

- **Don't Play is a row in Play's questions** ([#9](https://github.com/varyform/nx-native-wrapper/issues/9)): asking whether to update first, or which save to use, Console Mode's controller can now move down to **Don't Play**, under the answers, and press A. The row shows the button that does the same from anywhere (B, or Esc). Before, it was a button the controller couldn't reach, and nothing on screen said B cancels.

## 1.8.0 — 2026-11-02

### Added

- **NX Play for iPhone and iPad**: a launcher that lists the Mac's games, asks the Mac to install one, and plays the installed ones. The Mac builds the game and installs it on the device over Wi-Fi, or over the cable when the device is plugged in. On the Mac, turn on Settings › Devices › iPhone & iPad App and click **Install NX Play**. Then pair the device with the code Settings shows; **New Code** replaces the code. On the device:
  - The header shows NX Play's icon and which Mac it's connected to.
  - A controller can drive it.
  - It says when a game's signature runs out (7 days with a Personal Team). **Renew** installs the expiring games again.
  - It notices a game you deleted from the home screen when you come back to it, or when you pull down to refresh, and marks it **Removed from this iPhone** (or iPad). One tap reinstalls it.
- **Games installed on a device open from NX Play for iPhone and iPad**: nxplay gives each one a URL scheme, `nxplay-<title ID>`. Reinstall a game installed before this once.

![NX Play on an iPhone: the games installed on the phone, and the Mac it's connected to](https://raw.githubusercontent.com/varyform/nx-native-wrapper/v1.8.0/docs/ios.webp)

![Settings › Devices: the iPhone & iPad App section with the Mac's address, the pairing code and Install NX Play](https://raw.githubusercontent.com/varyform/nx-native-wrapper/v1.8.0/docs/devices.webp)

### Changed

- **NX Play's own log lines are blue too**, like nxplay's since 1.7.16: the save backup's commits and pushes, the command each run starts with, and how it ended (done, failed, cancelled).

## 1.7.16 — 2026-11-01

### Added

- **Play asks before updating a game** ([#7](https://github.com/varyform/nx-native-wrapper/issues/7)): when nxnative has new code for a game's build, Play no longer rebuilds right away. It says what the update brings: how many new commits, which ones are for this game, whether every shader is translated again, and how long the last update took, the Mac app included. Then it asks: **Update Now**, or **Play Current Build** to play straight away. Playing the current build leaves nxnative where it was, so the other games don't fall behind. In Console Mode the controller answers. Settings › General can always update first, as before, or always play the current build. Rebuild and Update All Builds still take the latest code.

### Changed

- **NX Play's own lines in the log are blue**, so they stand apart from nxnative's output: which save a play uses, the game settings it passes, nxnative updates, rebuilds and the like. `nxplay` in a terminal does the same; set `NO_COLOR` to turn it off.

### Fixed

- **Play asks which save to use when the Mac app has its own** ([#8](https://github.com/varyform/nx-native-wrapper/issues/8)): a Mac app opened from Finder before NX Play shared its save keeps a save of its own. Play used to start the app with NX Play's save without saying so, so progress made in the app looked gone. While the two saves differ, Play now asks: **NX Play's save**, **the Mac app's save**, or **the newer one**. Nothing is copied or deleted; the other save stays as it is. Tick **Don't ask again** to keep the answer for the game, and use **Ask Again** in Game Settings to undo it. In Console Mode the controller answers. The log now names the save each play uses.

## 1.7.15 — 2026-11-01

### Fixed

- **"App out of date" right after Update Mac App:** an app packed after nxnative updated, but before the game was rebuilt, runs newer code than the build, yet NX Play called it out of date. It now counts as up to date, and Play opens it.

## 1.7.14 — 2026-11-01

### Changed

- **A rebuild keeps the Mac app up to date** ([#6](https://github.com/varyform/nx-native-wrapper/issues/6)): when an nxnative update rebuilds a game that has a Mac app, the app is packed again with the new code. That adds a couple of minutes to the rebuild, and Play keeps opening the app instead of falling back to the build. This covers Rebuild, Update All Builds and a rebuild before Play, but not kept builds. When an app is out of date anyway, for example because the game files were removed or the packing failed, an orange **App** badge and a pill in Console Mode say so, and the Game menu's **Update Mac App** packs it again.

## 1.7.13 — 2026-11-01

### Added

- **Play opens the game's Mac app** when it has one ([#6](https://github.com/varyform/nx-native-wrapper/issues/6)), so the Dock shows the game's name and icon instead of "dmhost". The app plays with the game's save and cheats from its folder, so your progress carries over, and with NX Play's game settings. An app packed with older nxnative code than the game's current build isn't used until Make Mac App packs it again; Play uses the build meanwhile. Games without an app play as before.

- **The Mac app shares the save when opened from Finder too:** NX Play points it at the game's save through the app's `env.txt`. An app that already has a save of its own keeps it, and the log says so. Turn on cloud saves in NX Play and in the app's settings window to keep the two in step.

- **Free Up Space removes Mac apps:** the apps Make Mac App packed into game folders are listed under **Mac apps**, and removing one takes nxnative's `.app.key` beside it too. An app is made of APFS clones of its build, so Finder may show it at several GB while deleting it frees much less, such as 30 MB for a 4.9 GB app. The size listed is what deleting it actually frees. Make Mac App makes it again, and the app's own save stays.

## 1.7.12 — Stair Climber — 2026-10-31

### Changed

- **Console Mode shows which game is building:** a bright arc runs round its tile's border, and a pill at its foot says "Building 42%", or "Queued" for one waiting its turn. When that tile is off screen, a marker at that edge of the row shows the game's icon and progress, with an arrow pointing to it and nudging that way. Click it to select the game.

- Small text and animation tweaks in Console Mode.

## 1.7.11 — 2026-10-30

### Added

- **Tools › Update All Builds…** brings every game up to date with nxnative, one build after another, so each one is ready when you want to play it. After an nxnative update a game's next build can take from a few minutes to an hour. After an Xcode update every game recompiles its graphics once. A game that's already current takes a few seconds. The window explains this two ways, and you pick one: **Gamer** compares it to the shader pre-caching Steam and consoles do after an update. **Old school** describes it as a make world with a cold compiler cache: nxnative's shader chain, and its cache of compiled shaders keyed by the Metal compiler. Kept builds and games without their game files are skipped. **Only while plugged in**, on by default, holds the next build while the Mac is on battery and starts it once you plug in. The status bar then says it's waiting for the power adapter.

### Changed

- **Controllers use the Switch's buttons in NX Play too:** on an Xbox or PlayStation controller, the right button now plays and the bottom one goes back, as A and B do once the game starts (nxnative maps them by position). Before, Console Mode used them the other way round. The hints show the button to press, such as Ⓑ on an Xbox controller. Pro Controllers and Joy-Con work as before.

- **Console Mode's build progress is a staircase:** one step per stage of the build. Finished steps are solid, and the current one fills as it goes, or pulses when its work can't be counted. A little stick figure climbs them. Its legs bend at the knee as it plants each foot on a step, its arms swing against its legs, and its body rises as it climbs. It walks to where the build is and runs to catch up after a jump. When the build stops moving, it paces its step, stops, looks around and taps a foot. It waves from the top when the build is done. With Reduce Motion it stands still. The line under it uses a player's words, such as "Step 8 of 9 · Preparing the graphics · 12,339/18,503 shaders · 15:33 left", instead of "8/9 Mac shaders · compiling". The library's status bar and log keep the build script's own words.

- **The Mac stays awake while a build runs,** so an overnight build no longer stops when the Mac goes to sleep. App Nap is off too, so a build in the background runs at full speed. The display can still sleep.

- **An update build on a game that's already built says "Building",** not "Extracting".

## 1.7.10 — 2026-10-30

### Added

- **Game settings, for all games and for each one:** the settings nxnative offers for each game, with the defaults it was tested with. Depending on the game: frame rate, render scale, docked or handheld, upscaling, language, window or full screen, rumble, and performance switches such as frame buffering and Metal 4 pipelines.
  - **Settings › Games** sets the values every game gets unless it has its own. It replaces the Playing tab: its language, full screen and HUD settings carry over, and the controllers are there too.
  - **Game › Game Settings…** (⌥⌘,) has one game's list, including settings only some games have, such as frame rate and render scale. Each one follows the global value until you change it.
  - Both look like the game's own settings window: switches, sliders with their percentage, and menus. The basic settings come first, the rest under Advanced settings. A changed value is tinted and has its own reset button.
  - A game that doesn't offer a global value keeps its tested default, and a game without the global language plays its regional twin. Settings apply at the game's next start, and the log lists the ones it used.
  - The game's Mac app shares a game's own values, so its settings window shows the same choices.
  - `nxplay` writes each game's list after a build, and NX Play asks it for any game still missing one. `nxplay --settings` writes the list for a game already built. A setting can also be given for one start: `DM_FPS_TARGET=30 nxplay <game folder>`.

- **Updates in Console Mode:** when an update is ready, a small "Update 1.8 ready" pill sits beside the logo in the top bar, and the hints show which button opens it. It never takes the focus. Press Y (U on the keyboard) or click the pill to see what's new, then A for **Restart to Update** or B for later.

### Changed

- **A gentler update reminder:** an update that has been waiting for three days or more says since when, and that Restart to Update takes only a few seconds. This shows in the library's banner and in Console Mode's pill.

- **Updates that can't install say why:** NX Play run from the DMG or from Downloads can't replace itself. Until now it failed quietly in Settings › Updates. Now a banner above the library asks you to move it into Applications, with **Show in Finder** and **Dismiss**. Problems that pass on their own, such as being offline, still stay in Settings.

## 1.7.9 — 2026-10-30

### Added

- **Remove Game…** (Game menu, ⌘⌫) deletes a game for good: its game files, its build, its IPAs and its Mac app. Anything else you keep in its folder stays, and the folder goes once it's empty. Its saves stay unless you also tick **Also remove its saves** and say why: you have a backup, or you don't need them. Kept saves wait in the folder; put the game files back and the game plays on from them. To confirm, type the phrase it shows, one of a few picked at random.

- **Free Up Space removes builds** ([#5](https://github.com/varyform/nx-native-wrapper/issues/5)): each game's `<title ID>_build` folder is listed with its size, and the next Play builds it again from the game files. Its saves stay, and so does when you last played it. A game whose game files are gone keeps its build, since that's how it still plays, and so does a kept build; a game's build and its game files can't be deleted together. A build can hold half a million files, so the window now lists everything at once and measures the builds and Xcode builds in the background, four at a time, each with a spinner until its size is in. Sizes are remembered between launches and measured again only once a folder changes, so the window fills in at once the next time.

- **Several controllers, several players:** every connected controller now drives NX Play and Console Mode, not only the last one connected, each with its own held direction. Console Mode's top bar shows each controller with its player number and battery. **Settings › Playing › Controllers** lists them with the player each one is in a game and chooses how players are given out: each controller a player of its own with the keyboard on player 1 (nxnative's default), the keyboard player 1 on its own with the controllers from player 2, or every controller player 1. NX Play passes the choice to each game it starts (nxnative's `DM_PAD_MERGE` and `DM_KBD_PLAYER`), and lights each controller's player lights to match while NX Play is in front.

## 1.7.8 — 2026-10-30

### Added

- **Game details in Console Mode:** press down (or click the game's name) and the banner and name slide up to show the game's eShop description, its facts (publisher, release date, players, genre, age rating, version) and its screenshots across the screen. Down scrolls the description, then moves to the screenshots: left and right choose one, and A (or a click) shows it full screen. Left and right on the description move to the next game. Up at the top, B or Esc close the details. Screenshots download the first time a game's details open.

### Changed

- **A game getting ready says so:** in the few seconds before a game starts or rebuilds, while `nxplay` checks nxnative for updates, the game's badge reads "Preparing…" instead of "Running", and Console Mode's footer shows "Preparing <game>" with a moving bar and what `nxplay` is doing, such as "nxnative: up to date" or "nxnative updated: 3 new commits, rebuilding". The library's status bar shows the same.

- **Console Mode shows more of the eShop page:** the game's tagline under its name, and its publisher and release year next to its version. Its tiles, the library's cards and list, and Free Up Space use the eShop's own icon once it's downloaded; it's sharper than the one in the game's files.

- **NX Play opens in the mode you left it in:** quit it in Console Mode and it opens in Console Mode next time, at the game you played last. Quit it in the library and it opens there.

## 1.7.7 — 2026-10-29

### Added

- **Cloud saves:** Settings › Saves can sync each game's save through iCloud Drive or a folder you pick, so the game's iPhone app plays on from the same save. Pick the same folder in the iPhone app's Cloud saves. This is nxnative's own sync: each game keeps one file, `<title ID>/save.dmsync`, which the game brings in when it starts and sends a few seconds after each save. When both sides changed, the newer save wins and the other is kept in the save's backups. A game picks the setting up at its next play; a build made before nxnative had cloud saves gets it when it rebuilds. A save made in the last seconds before you quit goes up at the game's next start.

- **How far nxnative has got with a game:** the badge in the top-left corner of a game's artwork now tells three cases apart. A green check means nxnative lists the game as tested. An orange hammer means its profile is still in bring-up, and hovering shows how far it has got, such as "on the Mac 3D World reaches World 1-1". A grey question mark means nxnative has no profile and guesses one. **Game › nxnative Notes…** (⌥⌘I) shows what nxnative writes about the game: its stage, the regression check's last green run, and the opening of the profile's notes, with a link to the full notes on GitHub.

- **Your games' fixes:** when nxnative has changed a game's profile since the game was built, a blue badge shows how many commits, and hovering lists them. NX Play checks nxnative for new commits about once an hour, without changing your copy, so the badge shows before you play. The commits are also in nxnative Notes. When a play pulls nxnative's update, the log lists that game's commits on their own, under "for this game:".

- **Search games:** the toolbar's search field (Edit › Find Games…, ⌘F) narrows the grid and the list to the games with every word you type in their name, title ID or folder name. Console Mode still shows every game.

- **Game artwork in Console Mode:** the selected game's official eShop banner fills the upper half of the screen edge to edge and fades into a dark, blurred copy of the game's cover, which fills the rest of the screen behind the games. The game's name sits over the banner's foot, with its badges: its state, how far nxnative has got with it, nxnative's new commits for it, Kept, its version and when you last played it. Games without a banner show just the blurred cover. The games row starts at the left and scrolls only when the selection would leave the screen. A build, such as a game rebuilding before it plays, shows its game, stage and percentage in the bottom-left corner, whichever game is selected. NX Play downloads the banners it doesn't have yet in the background, at launch and when a game is added, starting with the game Console Mode opens on. Each banner shows as soon as it arrives, and opening Console Mode tries the missing ones again. It looks them up by title ID in the community database [blawar/titledb](https://github.com/blawar/titledb), the same source NX2Apple uses, and takes the images only from Nintendo's image server. The banners stay in `~/Library/Caches/com.varyform.nxplay/Banners`.

### Changed

- **Console Mode hides the mouse pointer** when it opens and whenever the controller or the arrow keys move through it. Moving the mouse brings the pointer back.

## 1.7.6 — 2026-10-29

### Added

- **Known games are marked:** a green check in the top-left corner of a game's artwork (in the list, beside its other badges) means nxnative has a game profile for it. A game without one is packed from a profile guessed from its files, and may not boot. Hovering over a badge (the check, the lock of a kept build, IPA, Xcode) explains it again; the game's own tooltip used to cover theirs.

- **The changelog in the app:** Help › NX Play Changelog lists every release. When an update is ready, **What's New** beside Restart to Update shows what it changes since your version, every release you skipped included. The running version shows it, so it first appears for the update after this one.

### Fixed

- **Games with zstd-compressed code build:** games made with system 22.0.0 or later, such as Well Dweller, can store their code compressed with Nintendo's variant of zstd (ZBIC). nxnative decodes it with the `zbic` Python package, which setup didn't install, so the build stopped at the first step. Setup installs it now. NX Play shows the Setup banner once after this update, until Setup has run and added the package. When nxnative starts using another package, each play now names it in the log, with the command that adds it, before a build stops on it.

### Changed

- **A new app icon:** the two Joy-Cons joined as one controller around a play button, instead of a console with a screen. The colors are the same.

- **Controllers with a generic name show their kind:** an Xbox controller on a USB cable, which calls itself just "Controller", now shows as "Xbox Controller" in Console Mode. A controller with a name of its own still shows that name.

- **A game started from Console Mode returns to Console Mode when it quits,** whether with ⌘Q or a crash. Before, macOS brought forward the app you'd used last on the desktop. Console Mode now covers the screen on the desktop, with the menu bar and Dock hidden, instead of opening a full-screen Space of its own. A game that quits hands the screen back to the desktop, where Console Mode is now waiting.

- **The build's counts are back:** the progress text shows them, such as "4/6 shader split · splitting · 211,200/304,243 files · 69% · 0:04 left". The log again gets a line with the count every 30 seconds while a long stage runs, as before the switch to JSON progress. Each field of the build script's events is checked, so a field a later nxnative drops or changes only leaves that part out.

## 1.7.5 — 2026-10-28

### Added

- **About NX Play** now shows the copyright, who makes NX Play, and links: GitHub, Releases, Report a Problem, nxnative and the MIT License.
- **Uninstall NX Play also removes NX Play from the Dock** when you'd kept it there, so no icon pointing at the Trash stays behind. The Dock restarts for a moment to pick up the change.

### Changed

- **A build no longer makes its card taller:** its progress shows as a thin bar along the bottom of the game's artwork, and the badge shows the percentage ("Extracting · 64%"). The stage is in the card's tooltip. In the list, the bar sits beside the badge, so the row stays one line.
- Cards are a little wider at their narrowest: 180 points instead of 168, so the badge and the button fit side by side more easily. Their artwork now lines up with the section title, with the selection highlight reaching into the margin as in Photos, and the gap between artworks is even.
- **The log starts hidden for new users:** the status bar shows what's building, and a failed build opens the log on its game. If you already use NX Play, the log stays as you left it.
- **A status bar while the log is hidden** shows what's building: the game, its stage, the time left and Cancel. With several builds, it shows how many, how many are waiting, and their average progress. Click it to select the game, or show the log from it.
- **Build progress comes from nxnative's front-end interface:** the build script's `--progress json` events ([docs/frontends.md](https://github.com/seedds/nxnative/blob/main/docs/frontends.md)). NX Play no longer reads the text it prints for people. The progress bar, the card and the Dock follow exact stage fractions, and now also show the time left in a stage. The log shows the same lines as before. In a terminal, `nxplay` still shows the build's bar.

### Fixed

- **Updates retry opening the downloaded DMG** when macOS's disk service is briefly busy ("Resource temporarily unavailable"), and keep trying to detach it, so no image stays mounted.

## 1.7.2 — 2026-10-28

### Fixed

- **Uninstall NX Play no longer fails over Homebrew tools other software needs.** Removing the tools stopped the whole uninstall when Homebrew refused to remove one that other formulae depend on, such as zstd, which llvm, node and python use. Uninstall now removes only the tools nothing else needs, one at a time. It lists the others under Kept, with what needs them, and finishes even if one can't be removed.

## 1.7.1 — 2026-10-28

### Added

- **Check for Updates…** in the NX Play menu checks now and opens Settings › Updates to show the result.

- **Uninstall NX Play…** (in the NX Play menu) removes everything NX Play put on the Mac: `~/Library/Application Support/NX Play` with what Setup installed, the settings, caches and saved window state. The app goes to the Trash. A checkbox also removes the Homebrew tools Setup installs; it's off by default, since other software may use them. Your games folder (with the games, their builds and their saves), `prod.keys`, the save backup repository and Homebrew stay. It lists each item with its size first, and waits until no game or build is running.

### Changed

- **Settings has tabs:** General, Playing, Saves, Devices and Updates. With everything on one page, the window was taller than a laptop screen, and Check Now ended up behind the Dock.

## 1.7 — 2026-10-28

### Added

- **Download and set up from the app:** NX Play comes as a signed, notarized DMG. On first launch **Setup** (NX Play › Setup…) checks the Mac and Xcode, and **Install Missing** installs the Metal Toolchain, Homebrew's tools, Python with nxnative's packages, and nxnative itself. Homebrew is the one thing to install by hand. What Setup installs, apart from Homebrew's tools, goes into `~/Library/Application Support/NX Play`. A copy built from the source keeps using the checkout, as before.
- **Automatic updates** for the downloaded app: NX Play checks GitHub for a new release at launch and once a day, then downloads its DMG and checks it: the checksum GitHub publishes, the developer's signature, and notarization. The update installs when you quit, or now with **Restart to Update** (Settings › Updates, or the banner), which waits until no game or build is running. Copies built from the source update with `git pull` and `bin/install`.
- **Save backup to a private Git repository** (Settings): pick a clone of your own repository. While a game plays, NX Play copies its save into a folder named after the game and its title ID each time the game saves, then commits and pushes. It does this once more when the game quits. If another Mac pushed in the meantime, its commits are pulled in first. Pushing uses your own Git credentials, and each backup shows in the log.

### Changed

- **`bin/install` replaces a running NX Play safely.** It used to swap the app out from under a running game or build. Now it asks NX Play to quit once nothing is running in it (games, builds, Free Up Space deletions, save transfers), waits until it has, installs, and reopens it. Ctrl-C while it waits cancels the install and leaves NX Play open. NX Play 1.6 and older don't respond, so quit those by hand once.

### Fixed

- **A build no longer plays against files another build rewrote.** Install on Device, Build IPA and Make Mac App build in the same folder as the Mac build, and rewrite its patched game code and shader tables with the nxnative they run. If one of them pulled an nxnative update, the next Play skipped the rebuild and started the old Mac host with the new files. `nxplay` now records the nxnative code each Mac build was made with, in `start_mac.sh`, and rebuilds when the checkout's differs, whichever run pulled it. Builds made before this change don't have that record yet and pick it up at their next rebuild.
- **Keep This Build protects the build from those other builds too.** While a game is kept, Install on Device, Build IPA and Make Mac App are disabled, and `nxplay --ipa`, `--mac-app` and `--device` refuse to run. Turn off Keep This Build to use them.
- Console Mode keeps the game tiles in the middle of the screen. They used to jump up whenever a build's progress bar appeared under the selected game.

## 1.6 — 2026-10-27

### Added

- **Keep This Build** (Game menu and right-click menu): keeps a game that works from being rebuilt when nxnative updates, since an update can break a game that played fine. A lock badge marks it on the icon, and `nxplay` plays the kept build as it is, saying it does so without the new nxnative changes. Rebuild (`nxplay --rebuild`) still replaces it. It's a `keep` file in `<title ID>_build`.
- **Console Mode starts at the game you played last:** the carousel lists games by when you last played them, newest first, then the ones you haven't played yet by name. Below the title it shows when you last played the selected game. `nxplay` records the time when a game starts and when it ends, in `<title ID>_build/run/last_played`, so plays from the Terminal count too.
- **Progress on the Dock icon:** a bar along the bottom of NX Play's icon while extractions, rebuilds, IPAs or installs run (their average when there are several). A **!** badge marks a build that failed while NX Play was in the background, until you open it again.
- **Allow a Metal compiler nxnative didn't test** (Settings, and `nxplay --allow-other-metal`). nxnative now stops every build when Xcode's Metal compiler isn't the version it tested its shaders with, and a newer Xcode than that is common. The setting is off by default, as nxnative's. When a build stops for this reason, NX Play points to the setting, and `bin/setup --check` reports the mismatch.

## 1.5 — 2026-10-26

### Added

- **Console Mode** (toolbar, View › Console Mode ⇧⌘F, or a controller's Menu button): NX Play goes full screen with the games as a carousel of their artwork over a blurred backdrop of the selected one. It lists only the games ready to play, and shows the clock, the connected controller and its battery, and button hints in the controller's own symbols. Games started from it open full screen. B or Esc leaves it.
- **Start games in full screen:** a setting, and `nxplay --fullscreen` (nxnative's `DM_FULLSCREEN`).
- **Controller navigation** in the library and in Console Mode, with any controller macOS supports (Joy-Con, Pro Controller, Xbox, DualShock, DualSense, 8BitDo): the D-pad or left stick moves through the games, A plays or extracts, B backs out, Menu toggles Console Mode.
- **Game menu** in the menu bar with the selected game's commands, the same as its right-click menu, with shortcuts: Play or Extract ⌘↩, Stop or Cancel ⌘., Rebuild ⌘B, Transfer Saves ⇧⌘T, Show in Finder ⇧⌘R.
- **Xcode builds** in Tools › Free Up Space: the copy of the game that Install on Device keeps (`<title ID>_build/xcode-derived-data`, 5–10 GB for a big game). Deleting it only makes the next install slower.
- **Xcode badge** on the icon of games that have that build, next to the IPA badge.
- **List view** for the library, next to the grid (the toolbar switch, or View › as Grid ⌘1 / as List ⌘2). It shows one row per game with its icon, version, title ID, status and Play or Extract button. Like the grid, it has an Extracted section and a Not Extracted section with Extract All, each sortable by any column. The arrow keys move the selection, and double-click and the right-click menu work as on a card. NX Play remembers which view you chose.
- **Make Mac App** (and `nxplay --mac-app`): packs a standalone, double-clickable app of the game into its folder with nxnative's `--platform mac-app`, for the Dock or Launchpad. It's made of APFS clones, so it takes almost no extra space, and it keeps its own save in `~/Library/Application Support/nxnative`. An **App** badge marks games that have one, and the menus can open it or show it in Finder. NX Play itself still plays from the game folder.
- **Show or hide the log** with the toolbar button or View › Show Log (⇧⌘Y). The log opens by itself, on the failed game, when a build or game fails. NX Play remembers whether it's shown and how tall you dragged it.
- `bin/setup` downloads Xcode's Metal Toolchain when it's missing, since every build compiles shaders with it; `bin/setup --check` reports it.

- **Copying…** badge on a game while Finder is still copying it in, either the whole game folder or one of its files. Extract, Rebuild, Install on Device and Build IPA wait until the copy is complete, and the card updates by itself when it is.

### Changed

- Tools › Remove Game Files and Remove IPAs are now one window, **Free Up Space**. It lists every game's files of each kind, selectable one by one, per game or per kind. The full warning about game files shows only when they're selected.
- In the right-click menu, Stop and Cancel moved up next to Play.

### Fixed

- Transfer Saves with no paired device explains how to pair it with this Mac. It used to show every file as "Only on Mac".

## 1.0 — 2026-10-26

First public release.

### NX Play

- A library of the games in a folder, with their icons: extract them, play them on the Mac, rebuild them, Extract All. The selected game's output is shown live, in color.
- **Install on Device:** builds the game with Xcode, signed with your Apple team, then installs and starts it on an iPhone or iPad.
- **Build IPA** for sideloading, with an IPA badge on the game's icon.
- **Transfer Saves** between this Mac and a device. It compares the saves file by file, shows which one is newer, and keeps the replaced save in `run/save-backups`.
- **Tools › Remove Game Files / Remove IPAs** to free space. Game files go only for games built for the Mac, and only after typing "yes, I'm sure".
- Settings for the games folder, nxnative, `prod.keys`, the game language, the Apple team and the Metal performance HUD. **Game Controls** shows the keyboard controls.

### nxplay

- Builds a game once and starts it from the saved launcher afterwards, with `--build-only`, `--rebuild`, `--ipa`, `--device`, `--fps` and `--lang`.
- Updates nxnative before each run, lists the new commits, and rebuilds only when they change files. It also follows upstream force pushes when the checkout has no commits of its own.
- Repairs saved launchers after a game folder or nxnative moves.
- Keeps playing the existing build when a game's original files are gone, instead of failing to rebuild.

### Setup

- `bin/setup` installs everything in one go: Homebrew tools, nxnative's Python packages in a project `.venv` with uv, and a clone of nxnative. Then it builds and installs the app. `--check` only reports what is missing.
