# NX Play

**NX Play** is a Mac app (and `nxplay`, the script behind it) that runs Nintendo Switch games natively on a Mac or an iPhone/iPad, through [nxnative](https://github.com/seedds/nxnative). It builds a game once, then starts it straight away the next time. This repository is `nx-native-wrapper`.

- A library of your games with their icons: extract them, play them on the Mac, rebuild them.
- Console Mode for the couch: full screen, driven by a game controller.
- Install a game on your iPhone or iPad, signed by Xcode or with your own certificate, or build an IPA to sideload. The game files can go to the device on their own, so reinstalls after a rebuild stay small.
- Copy saves between the Mac and a device, after seeing which one is newer, and back them up to your own private Git repository while you play.
- Pull nxnative's latest fixes before a play and rebuild when they change something, after asking whether to update now or play the current build. Or keep a build that works as it is.

> [!IMPORTANT]
> You need your own games (NSP, NSZ, XCI or XCZ files, or a NUP file or dump of a Switch 2 game) and the `prod.keys` of your own Switch. Nothing here downloads games or keys.

> [!NOTE]
> The screenshots are illustrations, taken in a screenshot mode with sample data: the paths, devices, saves, team and build logs in them are made up. The game names and icons in them belong to their owners and appear only to show what the app does.

**Contents**

- [Why](#why)
- [Requirements](#requirements)
- [Install](#install), or [from the source](#from-the-source)
- [Using NX Play](#using-nx-play): [the Game menu](#the-game-menu), [iPhone and iPad](#iphone-and-ipad), [saves](#saves), [tools](#tools), [settings](#settings), [Console Mode](#console-mode)
- [Command line](#command-line)
- [Controls](#controls)
- [Troubleshooting](#troubleshooting)
- [Development](#development)
- [License](#license)

## Why

nxnative can pack a game into a standalone Mac app (`--platform mac-app`), with its own settings window. That's an app for one game.

NX Play takes the other route: one app for all your games, everything portable and in one place.

- Each game stays in its own folder: the original files, the build, the saves and the IPA side by side. Move the folder, or the whole library, and it keeps working.
- Playing on the Mac, installing on an iPhone or iPad, moving saves and freeing space all happen from the same window.
- Every game follows nxnative as it improves, with no per-game apps to rebuild and replace.

![NX Play: a game being rebuilt, with nxplay's output below](docs/library.webp)

## Requirements

- A Mac with Apple silicon and macOS 15 or later. On an Intel Mac, IPAs and device installs work, but games cannot run on the Mac.
- [Xcode](https://apps.apple.com/app/xcode/id497799835), opened once. Setup downloads its Metal Toolchain. For iPhone and iPad, its iOS platform too.
- [Homebrew](https://brew.sh): Setup installs the other tools with it.
- For Install on Device: an Apple developer account, signed in under Xcode › Settings › Apple Accounts, or a `.p12` certificate with its provisioning profile.

## Install

1. Download the DMG from the [latest release](https://github.com/varyform/nx-native-wrapper/releases/latest) and drag NX Play into Applications.
2. Install [Homebrew](https://brew.sh) if you don't have it: one command in Terminal.
3. Open NX Play. **Setup** opens by itself (later: NX Play › Setup…). It checks the Mac and Xcode and says what to fix. **Install Missing** then:
   - downloads Xcode's Metal Toolchain, which every build needs to compile the game's shaders;
   - installs the tools with Homebrew (uv, xcodegen, zstd, glslang);
   - installs Python and nxnative's packages with [uv](https://docs.astral.sh/uv/), leaving any other Python alone;
   - clones nxnative.

Everything except Homebrew's tools goes into one folder, `~/Library/Application Support/NX Play` (Setup's **Open Folder**).

**NX Play › Uninstall NX Play…** removes it again: its folder, settings, caches, logs and window state, its Dock icon if you kept it there, and the app, which goes to the Trash. It can also remove the Homebrew tools Setup installed. It leaves your games folder (the games, their builds and their saves), `prod.keys`, the save backup repository and Homebrew itself.

NX Play updates itself. It checks GitHub for a new release at launch and once a day (or now, with NX Play › Check for Updates…), and downloads it, verifying its checksum, signature and notarization. The update installs when you quit, or now with **Restart to Update**. With **Settings › Updates › Install updates automatically when idle**, it installs by itself once no game or build runs and NX Play is in the background or hasn't been used for 10 minutes, then opens again: a Mac that builds for another keeps up to date without anyone at it. **What's New** beside it lists what changed since your version; Help › NX Play Changelog has every release. NX Play never interrupts a game or a build to ask. A banner above the library, or a pill in Console Mode's top bar, says an update is ready. In Console Mode, Y (or U) shows what's new. If NX Play can't update itself because it runs from the DMG or from Downloads, the library asks you to move it into Applications.

Put your keys in `~/.switch/prod.keys`, or choose the file in Settings.

### From the source

```sh
git clone https://github.com/varyform/nx-native-wrapper.git
cd nx-native-wrapper
bin/setup
```

`bin/setup` is the same script Setup runs, for a checkout: it also installs the tools in `mise.toml` if you use [mise](https://mise.jdx.dev), puts the Python packages into `.venv` and nxnative into `./nxnative` in the checkout, and builds NX Play into `/Applications`. A build from the checkout keeps using those. `bin/setup --check` reports what is missing without changing anything; `bin/setup --no-app` skips building the app.

## Using NX Play

Open NX Play and add your games folder, with one subfolder per game:

```
Switch/
├── Metroid Dread/
│   └── Metroid Dread [010093801237C000][v0].nsp
├── Super Mario Bros Wonder/
│   └── ….nsz
└── Donkey Kong Bananza/
    ├── base/
    │   ├── exefs/        main, main.npdm, sdk, …
    │   └── romfs/
    └── updates/
        └── 458752/       exefs/ and romfs/ of the update
```

Games spread over several places? **Settings › General › Games Folders** takes more folders, and their games show as one library. A folder there can also be a single game's own folder, with its files at the top level. Builds and saves stay in each game's folder, so nothing rebuilds when you add a folder whose games were built already. A folder on a disk that isn't connected stays in the list, marked "Not connected", and its games come back once the disk is mounted. One folder can't be inside another, so a game never shows twice. A game copied or moved into a games folder shows by itself, with its copy's progress. On a file server another Mac's changes show when you come back to NX Play, or with **View › Refresh** (⌘R).

**Settings › General › Build folder** puts new builds in a folder of their own instead, `<title ID>_build` there, with the game's Mac app or IPA beside it (nxnative's `--build-root`, from 2026-12-06). Games on a big, slow or shared drive then build and play from a fast one, and on a file server each Mac keeps its own builds. Each build there names its game folder in its `nxplay-game` file, so the game finds it under any title ID. A game that already has a build in its own folder keeps building there, until **Game › Move Build to Build Folder** moves it, with its saves, Mac app and IPAs (on the same drive at once, from another drive by copying, then deleting the original; a cancelled copy leaves it as it was). **Move Their Builds Here…** under the setting does it for every game with a build beside it, one after another. Change or clear the setting and the old folder's builds stay in the library: their games play and rebuild there, and Settings offers to move them all into the new folder (**Move Them Here…**), or back beside their games when you cleared it (**Move Them Beside Their Games…**, or **Game › Move Build Beside the Game** for one). **Forget** leaves them there, out of the library. The saves are in the build, so they're in that folder too, and save backups follow them. Remove Game and Free Up Space take a game's build, Mac app and IPA there as they would beside it; Remove Game keeps the saves there unless you remove them too, and the game finds them again when its files come back. While its drive is disconnected, a game whose build is there doesn't play, and nothing is built anew beside it with an empty save: connect the drive, or clear the setting. A build there is named by its title ID alone, so a second copy of a game (another folder with the same title ID) builds beside its own files. When a game has a build in both places, the build folder's plays. It can't be a games folder, inside one, or inside NX Play's own folder. A build a paired Mac asks for ([Building on another Mac](#building-on-another-mac)) goes into the game folder you share, and a Mac waits for the other's build of a game only when both build into that folder.

A Switch 2 game is one `.nup` file or a dump of its files, the way [nxnative builds one](https://github.com/seedds/nxnative#switch-2-games). A dump is `base/`, then optionally `updates/<version>/` and `dlc/<title ID>/`; `exefs/` and `romfs/` directly in the folder count as `base/`, and an update's folder can be the whole game. Neither needs `prod.keys`. A game shows its folder's name until it's built, and a dump stays that way, since it carries no icon or name; a NUP that holds them shows them once built. If NSPs sit beside a NUP or a dump, nxnative builds the NSPs, and those need `prod.keys`. A NUP without DLC of its own can get the DLC you have as RomFS images: put them in an `aoc` folder beside it, named `<index>.img` (1 to 2000, as nxnative numbers them), and every build includes them (nxnative's `--aoc-dir`). Adding or taking out an image rebuilds the game at its next Play; an empty folder builds it without DLC. A NUP that carries DLC builds with its own, and the log says `aoc` is left out. A red **Switch 2** at the end of a card's version line (a badge in the list) marks these games. nxnative tests Switch 2 games on the Mac only. For a game it has no profile for, it guesses one from the game's files, and a **Guessed** badge says so: the game may not boot.

Each card shows the game's artwork, its name, its version with its badges after it, and its state beside its action. The version is red when the game's last build packed a version nxnative's profile wasn't brought up on: the game may not run as well, and its tooltip says which version nxnative verified. Extracted games have a **Play** button; the others have **Extract**, and **Extract All** builds them one after another. Extracted games are under **Games**, the others under **Not Extracted**. **Favorite** (⌘D, in the Game menu and a game's context menu) puts a game in a **Favorites** section above both, extracted or not. The toolbar's Sort and Filter menu, also View › Sort By and View › Show, sets the order and shows only some games, and the first section's header shows which filter and order are on. A status bar at the bottom shows what's building. The log, which starts hidden (View › Show Log, ⇧⌘Y), shows the selected game's output, and opens by itself when a build fails. Beside it, the **Builds** list shows the build running, the builds waiting their turn and the ones finished since NX Play opened, latest first. Picking one selects its game and shows its output. Drag a waiting build to change its turn, or use **Build Next** in its context menu; **Remove from Queue** and **Cancel Build** are there too. **Cancel Waiting**, under the list, takes every waiting build off the queue and lets the running one finish. **Clear** takes the finished builds off the list, and each game keeps its log. The toolbar switches between the grid and a sortable list (View › as Grid ⌘1 / as List ⌘2). In both, the arrow keys move the selection once a game is clicked. The Sort and Filter menu orders both by name, last played or date added. It can also show only Switch or Switch 2 games, the games that need attention (a launcher still to save, an outdated Mac app or nxnative news for the profile), or kept builds. View › Show has a shortcut for each filter (⌥⌘1 to ⌥⌘5), and ⌘] steps to the next one (⌘[ to the one before), skipping a filter with no games. **Genre**, in the same menu, shows only the games of one of the eShop's genres, listed most common first with how many games have each; the search finds genres too ("rpg"). The order is remembered; the filter and the genre go back to all games at the next launch. The list's column headers sort it too.

![The library as a list, with each game's version, title ID and status](docs/list.webp)

### The Game menu

Right-click a game for more, or use the **Game** menu:

- **Stop** (⌘.): asks the playing game to quit, as ⌘Q in the game does, so a game that saves on the way out keeps its progress. A game that hasn't quit after 10 seconds is stopped; **Force Stop** doesn't wait. Quitting NX Play while a game plays asks it the same way, and NX Play quits once the game has.
- **Rebuild**: builds the game again with the current nxnative.
- **Keep This Build**: for a game that plays well. nxnative updates no longer rebuild it, and a lock badge marks it. While it's kept, Install on Device, Build IPA and Make Mac App are off, since they'd rewrite files the kept build runs. Rebuild still replaces it.
- **Game Settings…** (⌥⌘,): the settings nxnative offers for the game, with the defaults it was tested with. Depending on the game these include frame rate, render scale, docked or handheld, upscaling, language, window or full screen, rumble and performance switches. They're in tabs, one for each kind nxnative gives them (Game, Controls, Performance), and a **Mods** tab. In each, the basic ones come first, then the rest under Advanced. Each one follows Settings › Games until you change it for the game. A changed value is tinted and has its own reset button, and **Use Global Settings** resets them all. They apply the next time the game starts, and the log lists them. The game's Mac app shares the game's own values: NX Play keeps them where nxnative's own settings window does. Once a game has added a local user from its own user picker, the Game tab starts with **User**: whose saves the next play opens with (nxnative's `DM_USER`), named as in the game. The Mac app opens with the same user, and Use Global Settings leaves it.
  - **Microphone**: for a game that can hear one, off by default. With it on, the first play asks for microphone access for NX Play, since NX Play starts the game. If you refuse, the game plays without it and the log says where to allow it: System Settings › Privacy & Security › Microphone.
  - **Switch 2 controllers**: Joy-Con 2 and the Pro Controller 2 over Bluetooth, off by default. They need the game's Mac app (**Make Mac App**), which Play then starts: nxnative's host takes them only inside an app, and a play without one says so in the log. With it on, the first play asks for Bluetooth access for NX Play, since NX Play starts the game. Then, while the game runs, hold the controller's Sync button until its player lights sweep to pair it with this Mac; after that a press of any button connects it.
  - **LAN play**: for a game that plays with others on the same network, off by default. The game finds the other players on your Wi-Fi through NX Play's local network access, since NX Play starts it; if Local Network is off for NX Play in System Settings › Privacy & Security, it finds no one.
  - **Frame rate (untested)**: for a game nxnative has no profile for, NX Play's own setting. **60 fps**, or **120 fps** on a Mac with a 120 Hz screen, shows a frame each display refresh whatever rate the game asks for. That plays at the right speed in a game that keeps time by the clock, and too fast in one that counts frames, so time a race or a walk before you keep it. It's off by default, each game's own, and the game's Mac app doesn't have it. A game nxnative has a profile for runs at the rate it was tested at, often 60 already, so it doesn't get this setting.
- **Install on Device…** and **Build IPA…**: both open the **Install & IPA** window for the game, which starts from your last choices:
  - **Make**: install on a device (paired with Xcode, in Developer Mode, reachable over USB or Wi-Fi), or an IPA file in the game folder for AltStore, Sideloadly and the like.
  - **Game files**: **In the app**, the whole game in one install. **Copied on their own** leaves the game's RomFS out, so the app is a fraction of the size and quick to reinstall after a rebuild. On a device, NX Play copies the game files into the app's folder once per game version: over USB with libimobiledevice's `afcclient` (`brew install libimobiledevice`, about 30 MB/s), or over Wi-Fi only for a game smaller than half the Mac's memory, as Xcode's `devicectl` reads the whole file into memory. Later installs of the same version skip the copy. Deleting the app on the device deletes the files too, so **Copy them again** sends them anew. For an IPA file, Finder shows its `RomFS.img` (in the build folder) beside it: after installing the IPA, copy it into the app's folder on the device yourself (Finder › the device › Files, or the Files app).
  - **Signing**: **Xcode** builds the game signed with your team, then installs and starts it. **A certificate (.p12) and its provisioning profile** signs the IPA, as sideloading tools do, without an Apple account in Xcode: NX Play checks the password and shows the profile's team, app ID, devices and expiry, and installs it on a device the profile lists. Each game keeps a bundle ID of its own, so games signed with the same profile install side by side, a profile for one App ID too (as Feather signs). The window remembers each game's profile. The password is kept in your login keychain. An IPA file can also stay **unsigned** for a sideloading tool, which signs it with its own account.
- **Make Mac App**: a standalone, double-clickable app of the game (nxnative's `--platform mac-app`) in the game folder, for the Dock or Launchpad. It's made of APFS clones of the extracted files, so it takes almost no space on the same volume.
  - **Play** then starts the app, so the Dock shows the game's own name and icon, with the game's save and cheats from its folder and NX Play's settings.
  - **After an nxnative update**, the rebuild packs the app again. When that can't happen (the game files were removed and the build can't stand in for them, or the packing failed), Play uses the build: an orange **App** badge and Console Mode's "App out of date" say so, and **Update Mac App** in the Game menu packs it again.
  - **Opened from Finder or the Dock**, the app plays on from the same save: NX Play points it there through the app's `env.txt` in `~/Library/Application Support/nxnative/<title ID>`. An app that already had a save of its own keeps it, and while the two saves differ, **Play** asks which one to use: NX Play's, the app's, or the newer one. It also asks when the app isn't in the game's folder (you moved it to Applications, or built it with nxnative's own Mac app), if the app's save is the newer one. **Don't ask again** keeps the answer for the game; **Ask Again** in Game Settings undoes it. The log names the save each play uses.
- **Move Build to Build Folder**: with a [build folder](#settings) set, moves the game's build there from beside the game, saves included.
- **Transfer Saves**: copies a save between the Mac and a device ([Saves](#saves)).
- **Get Info** (⌘I): everything about the game in one place. Its version, title ID and languages, what it's built from, when it was built and with which nxnative commit, its Mac app and IPA, when you added and last played it. **Storage** shows what each part takes on disk: the game files, the build, its shader cache, the IPA, the Mac app (only what it doesn't share with the build), and what's yours, which Free Up Space keeps (saves, cheats, SD card, mods, screenshots); a magnifier shows each one in Finder. **nxnative** says what nxnative knows about the game: tested, in bring-up, or no profile (a badge after the card's version says the same), and the profile's commits since your build (a blue badge counts them).
- **Show in Finder**: a submenu with the game's folder (⇧⌘R), its build folder, **Saves**, **Cheats**, **Mods**, **Screenshots** and **Build Logs**, and the IPA or Mac app when it has one. **Open Mac App** starts the Mac app.
- **Remove Game…** (⌘⌫): deletes the game's files, build, IPAs and Mac app for good. Anything else in its folder stays. Its saves and cheats stay too, in the folder, unless you also remove the saves; put the game files back and it plays on from them. You confirm by typing the phrase it shows.

<img src="docs/install-ipa.webp" alt="Install &amp; IPA: install on an iPhone with the game files copied on their own, signed with a certificate and its provisioning profile" width="560">

### iPhone and iPad

**NX Play for iPhone and iPad** is a launcher for your phone or tablet, in `iOS/`. It lists the Mac's games, asks the Mac to install one, and plays the ones already installed. Its search field finds a game by name or title ID. iOS doesn't let one app install another, so the Mac builds the game signed with your team and installs it over Wi-Fi, the way Install on Device does. Built with Xcode 27.2, it fills an iPhone Duo's screen and keeps the tiles on either side of the fold.

![NX Play on an iPhone: its icon and the Mac it's connected to in the header, and the games installed on the phone as tiles with their versions](docs/ios.webp)

To set it up:

1. Pair the device with Xcode once (Window › Devices and Simulators) with **Connect via network** on, and turn on Developer Mode.
2. On the Mac, turn on Settings › Devices › iPhone & iPad App. NX Play then shows up on the local network over Bonjour (`_nxplay._tcp`, port 47474 unless you choose another under **Port**) with a pairing code. **New Code** locks out devices that had the old one.
3. Choose the device and click **Install NX Play** in the same section. NX Play builds the app from the source it carries and signs it with your team. From a checkout, `bin/install-ios <UDID>` does the same; `xcrun devicectl list devices` lists the UDIDs.
4. On the device, tap **Scan QR Code** and scan the code from the Mac's **Show QR Code…**, then pick which of the Mac's devices this one is. Or pick the Mac from the ones found on the network, or type one of its addresses, and enter the code.

Connecting:

- **QR code**: holds the Mac's ID, its name, the pairing code and the addresses it's reached at (local network first, then Tailscale), as `nxplay://pair?v=1&…`. The camera app opens it in NX Play too, and **Copy Link** on the Mac pastes on the device through Universal Clipboard. The device asks before it pairs, and sends the code only to an address that says it's NX Play on that Mac (`GET /v1/hello`, the one request without the code). The QR window is kept out of screenshots and screen sharing and closes after three minutes. The code is kept in the device's Keychain.
- **Bonjour**: finds the Mac on the same local network only. When macOS is slow to confirm it (it can wait for its local network privacy rules after the app was replaced), Settings says so and NX Play registers again until it's visible. The device shows when Local Network access is off for NX Play.
- **Addresses**: Settings › Devices lists the Mac's real addresses (IPv4, IPv6, its `.local` name, Tailscale's) under **Addresses (N available)**: click it to open the list. On the device, type `192.168.1.20`, `mac.local:47480`, `[fd7a:115c:a1e0::1]:47474` or a Tailscale name.
- **Tailscale**: Bonjour doesn't cross a tailnet. With Tailscale on both, the QR code's Tailscale addresses (MagicDNS `mac.tailnet.ts.net`, `100.x`, `fd7a:…`) work from anywhere on your tailnet. NX Play only reads `tailscale status`; it changes no Tailscale setting and exposes nothing publicly (no Funnel, no Serve). The device keeps every address that was in the code, and when the Mac stops answering at one, it tries the others, checking each is the same Mac first.
- **Where the code goes**: the device sends its saved code only to the addresses you confirmed when pairing (the QR code's, the one you typed, or those of the Mac you picked). When Bonjour finds your Mac's ID at another address, the library says so and offers **Pair Again with QR Code…**; it doesn't send the saved code there, because anything on the network can claim the Mac's ID (it's public: Bonjour and `/v1/hello` give it to anyone). Requests go straight to the Mac, never through a proxy, and redirects aren't followed. Cancel and Unpair stop a pairing under way.
- **What this relies on**: NX Play talks plain HTTP and the Mac has no key the device checks, so the network matters. On Wi-Fi the code travels unencrypted, as a typed code always did: someone who can read that network's traffic, or take over one of the confirmed addresses there, can learn it. Pair on a network you trust, and use **New Code** if you doubt it. Over Tailscale the traffic is encrypted by WireGuard and the `100.x` addresses belong to your tailnet's devices, but only while Tailscale is connected on the device: without it, a `100.x` address belongs to whatever network the device is on.

<img src="docs/devices.webp" alt="Settings › Devices: the Apple team, and the iPhone &amp; iPad App section with the pairing code, Show QR Code, Install NX Play, the Mac's addresses and Tailscale" width="560">

The header shows which Mac the device is connected to. Games installed from now on open from the launcher: nxplay gives each one the URL scheme `nxplay-<title ID>`. A game installed before that needs **Reinstall from the Mac** once. The launcher asks the Mac what's on the device whenever it comes to the front, or when you pull down to refresh. A game deleted from the home screen then shows as **Removed from this iPhone** (or iPad), with a one-tap reinstall, because the Mac remembers which games each device has had. A connected controller works too:
- the d-pad or left stick moves through the games
- **A** opens a game, then plays it (or installs it when it isn't on the device)
- **Y** installs it again
- **B** goes back

Games installed with a Personal Team stop opening after 7 days, and with a paid team after a year. The launcher shows how long each game has left. Within two days of expiry, a banner offers **Renew**, which installs those games again. NX Play itself expires the same way: install it again from Settings. Installs go over the cable when the device is plugged in, otherwise over Wi-Fi. The Mac has to be awake and NX Play open. The API is in `Library+Remote.swift`:

```sh
curl http://<mac>.local:47474/v1/hello   # no code: {"app": "nxplay", "api": 1, "id": "<Mac ID>"}
curl -H "Authorization: Bearer <code>" http://<mac>.local:47474/v1/games
curl -X POST -H "Authorization: Bearer <code>" "http://<mac>.local:47474/v1/games/<folder>/install?device=<udid>"
```

### Building on another Mac

One Mac can build another's games, a desktop for a laptop for example, over the local network:

1. On the Mac that builds, turn on **Settings › Remote › Allow remote builds**. It shows a pairing code, and NX Play shows up on the network over Bonjour (`_nxplay-mac._tcp`, port 47475).
2. On the other Mac, click **Pair with Another Mac…** in the same tab, pick the Mac and enter its code. Each code works once, and **Remove** under This Mac unpairs a Mac.
3. Tabs in the middle of the toolbar, **This Mac** and one for each paired Mac with a dot for its connection, switch the main window to that Mac's games. The **+** menu pairs another Mac or unpairs one. Each of its games has **Build**, **Rebuild** or **Stop**, also in its right-click menu, and the selected one's build log shows below. A paired Mac can only build there: it can't play, change settings or reach the files.

Games in a games folder both Macs have, such as one on a file server, are the same games on both: each games folder gets a hidden `.nxplay-folder-id` file, so a game is recognised under any path. While the other Mac builds one of them, its card here shows that build's progress and log, **Cancel** stops it there, and it doesn't build or play here until that's done, since two builds into one folder would spoil each other. The two Macs talk over TLS with a key from the pairing, which nobody who sees the code later can work out.

A folder shared from a Mac with File Sharing works. If it's on an external drive, turn off **Ignore ownership on this volume** in its Get Info first, or the other Mac is told the share doesn't exist. Before building over the network, nxplay switches a game's shader cache out of SQLite's WAL mode, which a network volume can't open: a game built from the drive on the sharing Mac has its cache in that mode. A NAS that strips the execute permission from files, such as a UniFi one, builds a game once, but a rebuild can fail with `Permission denied` when the build runs one of its own tools there a second time.

### Saves

A game's save is in `<title ID>_build/run/save`. A game that lets several people play under their own accounts asks who's playing, and keeps the saves of players 2 to 8 beside it (`save_user2`…`save_user8`, with the list of players in `save.users`). Free Up Space and Remove Game keep them all, like the main save.

A picture a game saves to the Switch's album, such as a photo from Pokopia's in-game camera, goes to `~/Pictures/nxnative/<title ID>` as a PNG, where the game's Mac app puts it too (**Show in Finder › Screenshots**). It's outside the build, so Free Up Space and Remove Game don't touch it.

**Transfer Saves** (Game menu) compares the Mac's save with a device's, file by file, and copies one over the other. It copies the main player's save only. The replaced save is kept in `<title ID>_build/run/save-backups`.

![Transfer Saves: the Mac's save is newer than the iPad's](docs/transfer-saves.webp)

**Save backup** (Settings › Saves): pick a clone of your own private Git repository. While a game plays, NX Play copies its save into a folder named after the game and its title ID (`the-legend-of-zelda-tears-of-the-kingdom-0100f2c0115b6000`) each time the game saves, then commits and pushes. The other players' saves, their list and the game's device save go beside that folder, under the same name with nxnative's endings (`…-0100f2c0115b6000_user2`). It does this once more when the game quits. Pushing uses your own Git setup (SSH agent or keychain) and never prompts. The log shows each backup. Games started from the Terminal with `nxplay` aren't backed up.

**Cloud saves** (Settings › Saves): a game's Mac and iPhone copies play on from one save, through iCloud Drive (its nxnative Saves folder) or a folder you pick. This is nxnative's own sync: each game keeps one file there, `<title ID>/save.dmsync`, and one for each other local user, `save_user<N>.dmsync`. The game brings in the cloud's save when it starts and sends its own a few seconds after each save. On the iPhone, pick the same folder in the game app's Cloud saves. When both sides of the user the game opens with changed since they were last the same (you played on both without a sync in between, or this Mac had a save of its own before its first sync), **Play** asks which save to use, this Mac's or the cloud's, with when each was saved and on which device. The other is kept in the save's backups. It can also ask once after a game is rebuilt with nxnative from 2026-12-27 on, or after you pick another cloud folder, even if only one side changed: such a build doesn't count a last sync noted before that. A game built with an nxnative from before 2026-11-08 doesn't ask: the newer save wins. A save made in the last seconds before you quit goes up at the game's next start. From the Terminal: `DM_SAVE_SYNC=icloud nxplay <game folder>`.

**Save folder** (Settings › Saves), for games built on a drive that can't keep saves (exFAT, a network share): a folder on an APFS volume, where each of those games saves in `<title ID>/save`. Other games keep their saves in their builds. At its next play, a game's save is copied there from the build, which keeps its own; when both have one, **Play** asks which to use. Save backup, Transfer Saves and the other save features follow it. A game that plays from the folder stays with it when you move its build, and another folder, or none, takes the save along at the next play. When the folder isn't there, its drive unplugged, Play says so and doesn't start the game. In the Terminal, `NXPLAY_SAVE_ROOT=<folder> nxplay <game folder>` does the same.

### Cheats

nxnative runs Atmosphère-format cheat codes. In a game's window, the **Cheats** menu and its panel (⇧⌘C) turn them on and off while you play, and **Find Cheats…** imports them from Ryujinx, a yuzu-family emulator or a Switch SD card. You can also drop a file onto the panel. **Game › Show in Finder › Cheats** opens `<title ID>_build/cheats`, where they're kept with your choices of which are on. A downloaded file goes there named `<build ID>.txt`, for the exact build of your game (the panel shows it), and loads the next time the game starts. Free Up Space keeps them, like the saves, and so does Remove Game unless you also remove the saves. The same goes for the game's SD card, `<title ID>_build/sdmc`, where a game or mod can keep files of its own; the game's Mac app uses the same one.

### Mods

Mods that replace or add game files (textures, models, text, sounds) load without a rebuild: nxnative layers them over the game's files (its `DM_ROMFS_OVERLAY`). **Game › Show in Finder › Mods** opens the game's `Mods` folder. Put each mod in a folder of its own there, holding the `romfs` folder it comes with. A mod shared for a Switch SD card, with `atmosphere/contents/<title ID>/romfs` inside, works as it is. Or use **Add Mod from Archive…** in Game Settings: pick the `.zip`, `.7z` or `.rar` the mod comes in (or drop it on the Mods tab), and NX Play unpacks it into a folder of its own, named after the archive (or the folder inside it). An archive of several mods side by side, alternatives to each other, adds them all, off. A mod with code plugins or code patches asks first, and an archive that could write outside the `Mods` folder (a `..` or absolute path, a symbolic link) is refused. Game Settings' **Mods** tab lists them: turn each one on or off, and drag them into order. When two mods change the same file, the higher one wins, and the lower one's row says how many of its files come from the one above. A new mod is on, and while Game Settings is open, a mod added, removed or changed in Finder shows there at once. NX Play keeps the order in `Mods/order.txt`. **Move to Trash** in a mod's context menu moves its folder to the Trash and out of the order, except for a mod that's on while its game plays or builds. Mods load the next time the game starts, and the log lists them. They load in the game's Mac app too, through Play or from Finder. An IPA or a device install made afterwards carries their game files too, with an nxnative that can pack them (its `--romfs-overlay`); otherwise the build's log says it's made without them.

A mod's code plugins (`exefs/subsdk<N>`, made with exlaunch, such as Pokémon Compass) load on the Mac, beside its `romfs` or on their own. Before the first play with one on, NX Play has nxnative rewrite them (its `prepare_mod.py`, into the mod's `exefs/nxnative`), and again after an nxnative update changes its rewriter. A mod's code patches (`.ips` or `.pchtxt` files, such as a 60 fps patch, in `exefs_patches/<name>` or `atmosphere/exefs_patches/<name>`) go into the game's code when nxnative builds it (its `DM_EXEFS_PATCHES`). Turning such a mod on or off, or changing its patches, rebuilds the game at its next play, and its Mac app too, except a build you keep (**Keep This Build**), which plays as it is until you rebuild it; an IPA or a device install made afterwards has them as well. A patch is for one exact build of the game, named by its build ID: one for another version is left out. A malformed patch, or two that change the same bytes, stop the build, and its log says which. A mod that replaces the game's own code (`exefs/main`) can't work: nxnative rewrites the game's code when it builds it. Its row says so, and its `romfs` still loads. A mod with new shaders may not draw them, since nxnative translates the game's shaders when it builds it too. A mod made for another version or release of the game may not fit yours.

### Testing an nxnative branch

A `nxnative` link in a game's folder pins the game to that checkout, either a fork or a branch as a worktree of the same clone, so one game can try new code while the rest follow upstream:

```sh
ln -s ~/src/nxnative-fork "<game folder>/nxnative"
```

Everything the game runs uses it (extract, play, rebuild, IPA, Mac app, device install, its settings list), and so do its badges and Get Info. The pre-play update pulls that checkout, so a branch with no upstream stays frozen. The job's log says which checkout a game used, or that it ignored a link that isn't a checkout. A purple branch badge marks such a game in the library, with the checkout and its branch in its tooltip (Console Mode names the branch), and an orange one marks a link that isn't a checkout. Remove the link to go back to the shared one.

### Tools

**Tools › Update All Builds…** builds every game with the current nxnative, one after another, so none of them makes you wait when you want to play. A build after an nxnative update can take from a few minutes to an hour, mostly the game's shaders. After an Xcode update every game recompiles them once. A game that's already current takes seconds. Kept builds and games with nothing to build from (no game files, and a build that can't stand in for them) are skipped. With **Only while plugged in**, the next build waits while the Mac is on battery. While a build runs, NX Play keeps the Mac awake (the display can sleep), so it can run overnight.

**Tools › Free Up Space** (⇧⌘K) lists, per game and with their sizes, what you can delete. At the top, a storage bar for each drive they're on shows, as System Settings › Storage does, how much of it each kind takes, the rest of what's used and what's free. Hover a part for its name and size. Below, the kinds are on the left, each with its colour in the bars, and the games on the right.

- **Game files:** each game's NSP, NSZ, XCI, XCZ and NUP files, plus the NSPs an older build converted from NSZ and kept. Only games already built for the Mac qualify, since they keep playing from their build. Without these files a game builds from what its build extracted of them (`<title ID>_build/extract`), as nxnative can: nxnative updates, Update Mac App, Install on Device and Build IPA go on as before, with no keys needed. A new update or DLC of the game needs its files back, and so do one program of a multi-program collection and a Switch 2 game with DLC images in `aoc/`: those keep their current build when nxnative updates. If your games folder holds your only copy, keep a backup.
- **Builds:** each game's `<title ID>_build` folder: the extracted game, its rewritten code and its shaders. The game goes back under **Not Extracted**, and **Extract** builds it again from the game files, which takes as long as the first build. Its saves, cheats and SD card stay, and so do when you last played it, the shaders it compiled while you played, and its name, icon, version and languages. A game whose game files are gone keeps its build, since that's how it still plays; a kept build stays too. A game's build and its game files can't be deleted together.
- **Shader compile caches:** `<title ID>_build/shader/cache/cas-<chain>.db` (`cas.db` from builds before 2026-11-15), where a build keeps its compiled shaders for the next rebuild. Games play without them; the next rebuild compiles every shader again.
- **No longer used:** `<title ID>_build/obsolete`, where nxnative puts what a build or a play stops using: the shader libraries and compile caches of an older shader chain, and pipeline files no pipeline is taken from anymore. A successful build removes what earlier ones put there, but keeps its own until the next build, so it can hold tens of GB per game. Nothing reads it again. Also here: the extracted game of older updates (`<title ID>_build/extract/v<N>`). nxnative extracts each new update as a full copy of the game beside the old one and never removes the old one. The version the game starts from isn't listed, nor one an IPA built without its game files still needs.
- **IPAs:** the ones built for sideloading. Build IPA makes them again.
- **Xcode builds:** `<title ID>_build/xcode-derived-data`, which Install on Device keeps to make the next install fast. It's a full copy of the game. Without it the next install works, but compiles and copies everything again.
- **Device install copies:** for each device, Xcode's device service keeps a copy of the app it last installed, so the next install sends only what changed. A game's app holds the whole game, so each copy is as big as the game, and it's on the Mac's own disk wherever your games folder is. Without them the next install copies the whole game again. After each Install on Device, NX Play also removes the game's copies from older builds, which the service keeps too. The copies are in `~/Library/Containers/com.apple.CoreDevice.CoreDeviceService`, which macOS opens only to apps with Full Disk Access. Without it, Free Up Space offers **Give Access…**: System Settings opens at Full Disk Access, with a small window beside it holding NX Play's icon to drag into the list. That window says when the access is on. If an earlier NX Play is already in the list, remove it first: its entry looks switched on but doesn't count for this one.
- **Mac apps:** the ones Make Mac App packed into the game folder, with nxnative's `.app.key` beside each. An app is made of APFS clones of its build's files, so Finder may show it at several GB while deleting it frees only what the app alone takes, usually tens of MB. That's the size listed. Make Mac App makes it again, and the app's own save in `~/Library/Application Support/nxnative` stays.
- **Metal's leftovers:** not one game's. When a game plays, nxnative captures its pipelines through Metal, and Metal keeps compiler state for each capture in a `gpuarchiver-*` folder of about 45 MB in the user cache folder (`com.apple.gpuarchiver`). It never removes them, and nothing reads them again, so weeks of play can leave tens of gigabytes. Only folders untouched for a day are listed, since other apps' Metal state lives there too, and none can go while a game runs. The newer ones are counted under it, with when the first of them can go: after building your games on a new Mac, that's gigabytes the next day.
- **Left in the build folder:** not one game's either. With a [build folder](#settings) set, what no game has there any more: a build whose game folder was removed in Finder (it goes as a game's build does, its saves and cheats staying), or one a stopped first build left unnamed, and Mac apps, IPAs and surveys of no game's build. A build naming a folder that is still there, or one on a drive that isn't connected, isn't listed. Nothing here can go while a build or game runs.

Pick files one by one, a whole game, or a whole kind. Search (⌘F) finds games by name, title ID or folder name; a kind's checkbox then selects it only in the games shown, and what you picked before stays picked. Nothing is selected until you pick it, and deleting needs you to type “yes, I'm sure”. Everything is deleted for good, not moved to the Trash.

![Free Up Space: a storage bar for each drive side by side, the kinds of files with their colours and totals on the left, and each game's files with their sizes on the right](docs/free-up-space.webp)

nxnative unpacks an NSZ or XCZ only while it extracts the game, then deletes the unpacked copy, so your compressed files stay as they are and a rebuild doesn't unpack them again. Builds from before nxnative's 2026-12-18 kept that copy in `<title ID>_build/nsp`: it's listed with the game files, and the next build removes it.

**Tools › Activity Log** (⌥⌘L) lists what you did in NX Play and what it did by itself, the latest first, with how long each took and how it ended. A build says how long it waited in the queue, a play how long you played, and a failure why it failed. The background work covers update checks, save backups, artwork downloads, new nxnative code, drives, devices and paired Macs that came and went, and the Mac's sleep. Search it, show only one side, or copy lines for a bug report. The last 5,000 entries are kept, as text in `~/Library/Logs/NX Play/Activity.log`. They name your games, folders and devices, and nothing is sent anywhere. Each game's own output stays in the log panel.

![Activity Log: plays, builds and settings beside update checks, save backups and devices found, by day, each with its result and how long it took](docs/activity-log.webp)

### Settings

Settings has a tab for each subject: **General** (the games folders, the build folder, the keys file, the nxnative folder and what happens when it has new code, the Metal compiler check, shaders missing from a build, prewarm contributions, Setup), **Games** (the settings every game gets unless it has its own, in tabs by section, and the controllers), **Saves** (the backup repository, cloud saves), **Devices** (the Apple team for device installs, and the [iPhone & iPad app](#iphone-and-ipad)), **Remote** ([building on another Mac](#building-on-another-mac)) and **Updates**. **Game Controls** (in the menu bar, and the keyboard button in the toolbar) shows the keyboard controls, with the keys as your keyboard layout labels them. While builds run, the Dock icon shows their progress.

**Contribute prewarm lists to nxnative** (General, on by default, as nxnative's own switch): a game's Mac app and iPhone app send nxnative the list of pipelines the game prepared while you played (`pso_user.tsv`), with its title ID and version, so later builds of the game prepare them ahead and stutter less for everyone. A list is sent again only when it changed, and nxnative's maintainers review the lists before using them. Turned off, a Mac app stops sending at its next play, and an iPhone app once it's installed again (its in-game gear menu has the same switch).

<img src="docs/settings.webp" alt="NX Play's Settings" width="560">

### Console Mode

**On the couch:** a game controller drives the library. The D-pad or left stick chooses a game, A plays it, and Menu switches to **Console Mode** (also ⇧⌘F): full screen. A, B and Y are the Switch's, as the games read them: on an Xbox or PlayStation controller A is the right button and B the bottom one, unless the game setting **Buttons by letter** is on in Settings › Games (a game built with nxnative from 2026-12-07 on), and the hints show the button to press. The selected game's eShop banner fills the top half, with its name and badges. Below it, the games ready to play sit in a row of their artwork (those the main window's filter and genre show), the one you played last first, with the clock and the controller's button hints. Games started from it open full screen; Settings › Games can make every game start that way. B or Esc goes back. Any connected controller drives it. In a game each controller is a player of its own, in the order they connected (player 1 shares with the keyboard), up to 8; the top bar shows each one's player number. Settings › Games › Controllers can make the keyboard player 1 on its own, the keyboards players of their own that join at a key press, or every controller player 1.

![Console Mode: the selected game's banner across the top with its name and badges, the playable games in a row below, and the controller's button hints](docs/console.webp)

Down (or a click on the game's name) opens the game's details: the banner and the name slide up, and the eShop's description, facts (publisher, release date, players, genre, age rating) and screenshots take the row's place. Down scrolls the description, then moves to the screenshots, where left and right choose one and A shows it full screen. Left and right on the description move to the next game. Up at the top, B or Esc close the details. A trackpad or mouse scrolls and clicks too. The artwork and details come from [blawar/titledb](https://github.com/blawar/titledb), the community list NX2Apple uses too. A game it doesn't have, such as every Switch 2 game and the newest Switch ones, gets them from its page on Nintendo's US store. The images come only from Nintendo's servers. A game whose files have no icon of its own (one packed from a `.nup` may not) shows the eShop's icon, and its Mac app or iPhone app gets that icon too.

![Console Mode's details: the eShop description, facts and screenshots under the game's name](docs/console-details.webp)

## Command line

`nxplay` does what the app does, from a terminal:

```sh
./nxplay ~/Games/MetroidDread              # start the game, or build it first if needed
./nxplay --rebuild ~/Games/MetroidDread    # force a rebuild
./nxplay --build-only ~/Games/MetroidDread # build if needed, don't start
./nxplay --ipa ~/Games/MetroidDread        # build the iOS IPA into the game folder, to sideload
./nxplay --ipa --without-game-files ~/Games/MetroidDread   # the same, without the game files: copy the RomFS.img it names to the device
NXPLAY_P12_PASSWORD=… ./nxplay --ipa --sign-p12 me.p12 --sign-profile me.mobileprovision [--install-on <udid>] ~/Games/MetroidDread   # sign it with a certificate (and install it)
./nxplay --mac-app ~/Games/MetroidDread    # pack a standalone Mac app of the game into its folder
./nxplay --device <udid> ~/Games/MetroidDread --team-id <team>   # build with Xcode, install and start on a device
./nxplay --device <udid> --without-game-files ~/Games/MetroidDread --team-id <team>   # the same, the game files copied on their own
./nxplay --fps ~/Games/MetroidDread        # show the Metal performance HUD
./nxplay --fullscreen ~/Games/MetroidDread # start the game in full screen
./nxplay --lang ja ~/Games/MetroidDread    # play in another language (DM_LANG), no rebuild
./nxplay --settings ~/Games/MetroidDread   # write the game's settings list (<title ID>_build/nxplay-settings.json)
DM_FPS_TARGET=30 ./nxplay ~/Games/MetroidDread   # any of the game's settings, for one start
./nxplay --allow-other-metal ~/Games/MetroidDread   # build with a Metal compiler older than nxnative needs
./nxplay ~/Games/MetroidDread -l ja        # extra options go to build_ipa_from_nsp.py
```

`xcrun devicectl list devices` lists the device UDIDs.

Each run starts by updating nxnative and lists any new commits. A game is rebuilt when its Mac build was made with other nxnative code than the checkout has now, whichever run pulled the update. A kept build is the exception: NX Play's Keep This Build puts a `keep` file in `<title ID>_build`, and that build then plays as it is until an explicit `--rebuild`, while `--ipa`, `--mac-app` and `--device` refuse to run for it. Before a play, `NXPLAY_UPDATE` decides what happens to a game built with older code: `update` (the default) pulls and rebuilds, `current` plays the build as it is and leaves the checkout alone, and `ask` first shows what the update brings (the commit count, the game's own commits, whether every shader is translated again, how long the last update took) and asks. NX Play asks by default; Settings › General changes it. The `./nxnative` clone is only for following upstream: when upstream rewrites its history, nxplay follows it, so keep your own nxnative changes in another clone (`NXNATIVE=/path/to/it`).

Some games compile shaders while they play, after the boot nxnative's build captures, and a scene that needs one draws without it (the log says `shader … is not in the shader map`). Every play saves what the game compiles in `<title ID>_build/glslc_play/<version>` (nxnative's `DM_GLSLC_CAPTURE`), and every later build of the game adds those shaders (`--glslc-play`): the Mac build, the IPA, the Mac app and a device install. After a play that compiled new ones, the log says how many; Rebuild adds them now, or the next nxnative update does. Shaders the game files already have keep theirs, and a game that compiles none while it plays builds as before.

With **Settings › General › Translate missing shaders while playing** on (`NXPLAY_NVN_RUNTIME=1`; off by default while nxnative tests it), a shader the build lacks doesn't have to wait for a rebuild: nxnative's runtime translator makes it the first time the game uses it, with the same code and Metal compiler as a build, and that scene waits for it once. It's for NVN games on the Mac, which most games are, and only for a build made with the checkout's shader chain: after an nxnative update that changed it, a build you keep playing (Play Current Build, a kept build) plays without it until it's rebuilt, and the log says so.

The run command is saved in `<game folder>/<title ID>_build/start_mac.sh`, or in the build folder's `<title ID>_build` with `NXPLAY_BUILD_ROOT=<folder>` (NX Play's Build folder setting). It holds absolute paths, so after you move a game folder (or nxnative), the next run rewrites them to the new location.

Environment variables: `NXNATIVE` (the nxnative checkout; default `./nxnative`, else `../nxnative`), `NX_KEYS` (default `~/.switch/prod.keys`), `NXPLAY_VENV` (default `./.venv`).

## Controls

| Key | Switch button |
| --- | --- |
| W A S D | Left stick |
| Arrow keys | D-pad |
| J / K / U / I | A / B / X / Y |
| Q / E | L / R |
| Z / C | ZL / ZR |
| F / G | Press left stick / press right stick |
| Return / Tab | + / − |
| Space | Shake the controller (while held) |
| Left mouse button | Touchscreen |
| ⌃⌘F | Toggle full screen |
| ⌘Q | Quit the game |

Controllers are detected automatically, with buttons by position (right A, bottom B, top X, left Y). **Buttons by letter**, a game setting from nxnative's 2026-12-07 on, makes an Xbox or PlayStation controller press the letters printed on it instead (its bottom button is A) and leaves Nintendo controllers as they are; set in Settings › Games, Console Mode goes by it too. Extra controllers become extra players for local co-op, in the order they connected. **Settings › Games › Controllers** can make the keyboard a player of its own or every controller player 1. With a game built with nxnative from 2026-12-05 on, the keyboards can also join at their first key press instead, as one more player or each keyboard a player of its own; each keyboard needs Input Monitoring, which NX Play asks for when you choose it (allow NX Play in System Settings; Settings shows whether it's allowed). Once a game built with a recent nxnative offers it, **Press a button to join** lets players choose their numbers instead: a controller becomes a player at its first button press, taking the lowest player free. Press on every controller before the game asks how many play. **Controls › Reassign Players** (⌘⇧P) in a playing game frees every player, so the controllers and keyboards join again in the order their buttons are pressed, even with Press a button to join off; not with every controller player 1 (a game built with nxnative from 2026-12-05 on). **Controllers work while another app is in front** keeps a game's controllers, and the game running, when you switch to another app with the game's window still in view: the keyboard and mouse go to the app in front, and minimizing the game still pauses it (a game built with nxnative from 2026-12-01 on). It wins over the game setting Pause when the game window loses focus, which Game Settings greys out while it's on. **Settings › Games › Buttons** remaps the controllers' buttons: **Swap A/B and X/Y** makes an Xbox or PlayStation controller go by its labels (its bottom button is A), and **Custom** chooses what each button presses, or nothing. Custom also gives the GL and GR back buttons of a Switch 2 Pro Controller or Joy-Con 2 charging grip a button to press, which otherwise press nothing (a game built with nxnative from 2026-12-09 on). A game can have its own in Game Settings › Controls, which its Mac app uses too; the keyboard keeps its keys (a game built with nxnative from 2026-12-04 on; Game Settings says when a game's build is older).

## Troubleshooting

### Where to report a problem

NX Play builds and runs games with [nxnative](https://github.com/seedds/nxnative). It doesn't touch the games themselves, so most game problems belong there:

- **Report to [nxnative's issues](https://github.com/seedds/nxnative/issues):** a game that crashes, freezes, shows a black screen or glitches. Also a game that doesn't boot on the Mac or on an iPhone or iPad, and a build or IPA that fails in one of nxnative's steps (extract, rewrite, shader split, shaders, Mac host, Xcode project). Search first, and check nxnative's [tested games](https://github.com/seedds/nxnative/blob/main/dm/games/README.md#games) and the community [Game Compatibility List](https://heyflorin.github.io/nx-game-list/): the game may be known, or not supported yet. Include the game's title ID and version, your Mac or device, and the step's log from **Show in Finder › Build Logs**.
- **Report [here](https://github.com/varyform/nx-native-wrapper/issues):** NX Play's own windows and buttons, Setup, updates, Install on Device and Build IPA, Transfer Saves, Save backup, Console Mode and the controller, Free Up Space, and `nxplay` itself.

When a build or a game fails, a card above the log says which part stopped and what can help. A failure nxnative is known to print gets its own explanation: a game profile that's out of date, macOS's Metal compiler crashing while shaders are prepared, keys that can't open the game files, a full drive, a game nxnative doesn't know yet. Otherwise the card says whether nxnative's build stopped or the game ended in nxnative's host. For nxnative's failures it lists nxnative's newer changes for the game (**Update and Rebuild** brings them) and nxnative's issues that name the game. **Copy Details** puts what an nxnative issue needs on the clipboard: the game, nxnative's commit, the Mac and the end of the log. Finding those issues asks GitHub's public search for the game's title ID and sends nothing else. It runs at most once an hour per game and backs off when GitHub says so; **Look up nxnative's issues when a game fails** in Settings turns it off.

Not sure? Run nxnative's build script on the game yourself (`python3 scripts/build_ipa_from_nsp.py <game folder> -k ~/.switch/prod.keys` in the nxnative folder; `--platform mac` for the Mac). If it fails the same way, it's nxnative's.

### Common problems

- **Start with `bin/setup --check`.** It finds most problems.
- **A game that played well breaks after an nxnative update:** report it to nxnative, Rebuild once a fix lands, and use Keep This Build on games that work to avoid it. When the update's rebuild itself fails, or you cancel it, the build from before it comes back. On an APFS drive, nxplay clones the build before rebuilding it, which is instant and takes no space until files change. The card's **Play Current Build** then plays it as it was, and **Keep This Build** stops the next update from trying again. On other drives (exFAT, a network share), or without free space for the clone, the rebuild goes ahead without one and says so.
- **A build fails:** the panel shows the error, and **Show in Finder › Build Logs** has each step's full output. A build that finishes without part of what it makes says **done, with a warning** in orange, with that step's line in the log in orange too. So far that's a Mac app or an IPA whose pipeline archive failed: it's packed without one and builds the pipelines on its first start, which makes that start slower. Games and the build steps themselves are nxnative's: see its [README](https://github.com/seedds/nxnative#readme) and [known issues](https://github.com/seedds/nxnative#known-issues).
- **No device in Install on Device:** connect it once by cable, trust the Mac, and turn on Developer Mode (Settings › Privacy & Security). **Look Again** refreshes the list.
- **Games on an exFAT drive:** a save needs APFS, as nxnative swaps in each save by cloning its folder. On exFAT, progress isn't saved, and a game whose shaders are captured while it runs (Super Mario Galaxy) fails to build. To keep the builds on the drive too, choose a folder on an APFS volume for their saves in **Settings › Saves › Save folder** ([Saves](#saves)). Or keep the game files on the drive and the builds on an APFS volume: **Settings › General › Build folder** does that for new builds, and **Game › Move Build to Build Folder** for one you have. Or use an APFS disk image on the same drive, for example: move a game's `<title ID>_build` folder there and put a symbolic link to it in the game folder (`ln -s "/Volumes/Builds/<title ID>_build" "<game folder>/"`). NX Play and `nxplay` use the linked folder as the build. Remove Game and Free Up Space empty it and leave the link. From the Terminal, `DM_SAVE=<folder on an APFS volume> nxplay <game folder>` plays with a save folder of your own instead, for that play only; NX Play's save backups and Transfer Saves don't follow it. A play whose save is on a drive that isn't APFS says so when it starts.
- **"No Apple developer team":** sign in under Xcode › Settings › Apple Accounts. A free Personal Team works, but without the Increased Memory Limit, so bigger games may be closed by iOS.

## Development

```sh
bin/build        # build/Build/Products/Release/NX Play.app
bin/install      # build and install into /Applications (or: bin/install ~/Applications)
mise run app     # open it, building it first (signed) only when the code changed
mise run test    # NXPlayKit tests (swift test --package-path Packages/NXPlayKit)
mise run stats   # lines of code, types and functions per part of the repo, as rails stats (bin/stats)
bin/release 1.7.12 "Stair Climber"  # release (the name is optional): sign, notarize, DMG, then (after you confirm, or at once with -y) commit, tag and publish
```

`bin/release` needs a Developer ID Application certificate and a notarytool profile (`xcrun notarytool store-credentials nxplay-notary`). It moves the changelog's Unreleased notes under the new version and bumps the version in `project.yml`. It builds with the hardened runtime and without the checkout's paths, so the release keeps everything in its own folder. The app and the DMG are notarized and stapled. Nothing is committed, pushed or published until you confirm (`-y` publishes without asking once the DMG is notarized), and the DMG stays in `build/release`. Released apps update from the latest GitHub release's DMG, using the SHA-256 digest GitHub records for each uploaded asset.

A checkout build doesn't update itself. To see the update notices anyway, open it with `open -a "NX Play" --args -NXPlayPreviewUpdate ready` (or `waiting` for the reminder after a few days, or `problem` for the move-into-Applications banner). It fakes an update with the changelog's Unreleased notes. Restart to Update then only quits, and released apps ignore the argument.

When NX Play is running, `bin/install` asks it to quit once no game, build or file work is running, waits for that, replaces it and opens it again.

To work in Xcode, run `xcodegen generate` (or `mise run generate`) and open `NXPlay.xcodeproj`. The code lives in the `Packages/NXPlayKit` Swift package; `project.yml` describes the app.

`Package.swift` in the root exists only so SourceKit-LSP (Zed, VS Code, …) understands the app's sources; build and test with the Xcode project and `Packages/NXPlayKit`.

`bin/screenshots [games folder]` regenerates the screenshots in `docs/`. It needs a folder with at least one extracted game (default `~/Games/Switch`), and it shows the folder's real games, with their names and icons. Everything else is sample data: paths under `~`, an example team, devices and controller, a scripted build log. `bin/screenshots ~/Games/Switch console` redoes just one scene (library, list, console, console-details, free-up-space, settings, devices, transfer-saves, install-ipa, activity-log). `NXPLAY_SCREENSHOT_GAME="Breath of the Wild"` (a title ID or part of a name) picks the game Console Mode shows. The data lives in `Screenshots.swift`, which only Debug builds include. It needs `cwebp` (`brew install webp`) and Screen Recording permission for your terminal.

## License

MIT, see [LICENSE](LICENSE). nxnative has its own license.

NX Play isn't affiliated with, endorsed by or sponsored by Nintendo. Nintendo Switch is a trademark of Nintendo. Game names, icons and artwork belong to their owners.
