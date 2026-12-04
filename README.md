<p align="center">
  <img src="assets/logo.png" width="160" alt="Attic Shelf logo">
</p>

<h1 align="center">Attic Shelf</h1>

<p align="center">
  A free macOS menu bar app that puts the small tools you use every day on one shelf — and shows how much of your Claude plan you've used.
</p>

<p align="center">
  Liquid Glass, minimal, black and white only. Built with Swift and SwiftUI.
</p>

<p align="center">
  <a href="https://github.com/Goncalo17Cardoso/attic-shelf/releases/download/v0.1.7/Attic-Shelf-0.1.7.zip"><b>Download Attic Shelf 0.1.7</b></a>
  ·
  <a href="https://github.com/Goncalo17Cardoso/attic-shelf/releases/tag/v0.1.7">Release notes</a>
  ·
  <a href="https://github.com/Goncalo17Cardoso/attic-shelf/releases">All releases</a>
</p>

## Screenshots

<p align="center">
  <img src="assets/screenshots/panel.png" width="340" alt="Main panel with the Claude, System, Battery, Clipboard, Windows, Keyboard and Disk cleanup cards">
</p>

<p align="center">
  <img src="assets/screenshots/switcher.png" width="420" alt="⌥Tab window switcher">
  <img src="assets/screenshots/clipboard.png" width="380" alt="Clipboard history opened with ⌃⌥V">
</p>

<p align="center">
  <img src="assets/screenshots/cleanup.png" width="340" alt="Disk cleanup list grouped by category">
</p>

<p align="center">
  <img src="assets/screenshots/notch.png" width="560" alt="Notch island open, with media controls, Claude usage, the file shelf and the disk root button">
  <br>
  <img src="assets/screenshots/notch-notice.png" width="480" alt="Notch island showing a charging notice">
</p>

<p align="center"><sub>Main panel · <code>⌥Tab</code> window switcher · <code>⌃⌥V</code> clipboard history · disk cleanup · notch island</sub></p>

## Features

| Module | What it shows / does |
| --- | --- |
| **Claude** | Usage of the 5-hour session and the weekly limit, with the time until each reset. Keeps working while Claude Code is closed, and either limit (or both) can show in the menu bar. |
| **System** | CPU, memory, free disk space and network speed. |
| **Battery** | Charge, state (charging, charged, on battery), time remaining, cycle count and health. |
| **Clipboard** | History of the last 50 items (text and images), with search and pinned items. |
| **Windows** | Snap the active window to halves or quarters, maximize it or center it. |
| **Switcher** | `⌥Tab` shows every open window, across all apps. |
| **Keyboard cleaning** | Blocks the keyboard for up to 60 seconds so you can wipe it. Ends early if the Mac goes to sleep. |
| **Notch island** | On MacBooks with a camera notch but without Apple's Dynamic Island, the notch becomes an island. Closed, it shows what's playing and short notices (charger, low battery, Bluetooth devices, Claude near its limit, copies, cleanup). Hover to open it: media controls, Claude usage, a file shelf to drop files on and drag them anywhere, and a button that opens the root of the disk. Spotify and Music are controlled directly, even before anything is playing. Turn it on or off in Settings ▸ Notch island. |
| **Disk cleanup** | Finds app caches, logs, temporary files older than 3 days and developer caches (Xcode DerivedData, simulator caches, npm, `~/.cache`). You review the list, pick what goes, and it moves to the Trash. **Empty Trash** asks for confirmation first. |

Everything lives in one panel that opens from the menu bar icon; clicking outside closes it, like a menu. In the settings you can hide or reorder modules, choose the text next to the icon (Claude session, week or both, CPU or battery), change shortcuts and launch the app at login.

## Requirements

- macOS 26 (Tahoe) or later — Apple Silicon and Intel
- Xcode 26 / Swift 6.2 or later, to build from source
- For the Claude module: signed in to [Claude Code](https://claude.com/claude-code) on this Mac at least once

## Install

1. Download [`Attic-Shelf-0.1.7.zip`](https://github.com/Goncalo17Cardoso/attic-shelf/releases/download/v0.1.7/Attic-Shelf-0.1.7.zip) (latest release: [v0.1.7](https://github.com/Goncalo17Cardoso/attic-shelf/releases/tag/v0.1.7)).
2. Unzip it and drag **Attic Shelf** to `/Applications`.
3. The app is not notarized by Apple, so macOS blocks the first launch. Open it once with right-click ▸ **Open**, or run:

   ```bash
   xattr -dr com.apple.quarantine "/Applications/Attic Shelf.app"
   ```

4. Grant **Accessibility** access when asked (see [Permissions](#permissions)). Updating from 0.1.5 or earlier? Remove Attic Shelf from the Accessibility list with – and add it again, once.

## Build from source

```bash
git clone https://github.com/Goncalo17Cardoso/attic-shelf.git
cd attic-shelf
./scripts/bundle.sh
open "build/Attic Shelf.app"
```

The script builds a universal release binary and assembles `build/Attic Shelf.app`. It signs with the code signing identity named in `SIGNING_IDENTITY` (default `Attic Shelf Local Signing`) when your keychain has it, and with an ad-hoc signature otherwise. `./scripts/bundle.sh --zip` also creates the `.zip` for a release.

Run the tests:

```bash
swift test
```

## Permissions

macOS asks for a few permissions. The app only asks when a feature needs one.

| Permission | Used for |
| --- | --- |
| **Keychain** | Reading the Claude Code session (`Claude Code-credentials`). The app reads it through `/usr/bin/security`, the same tool Claude Code uses to save it, so macOS normally doesn't ask for your password. |
| **Accessibility** | Moving windows, the `⌥Tab` switcher, pasting from the clipboard history, blocking the keyboard and closing the panel with a click outside it. Enable it in System Settings ▸ Privacy & Security ▸ Accessibility. |
| **Automation (Finder, Spotify, Music)** | **Empty Trash** in Disk cleanup, and reading and controlling Spotify or Music from the notch island. Asked the first time each is used. |
| **Bluetooth** | Notch notices when headphones or other devices connect. |

Builds are signed with a stable local certificate when one is available, so Accessibility access carries over between versions. With an ad-hoc signature, macOS asks again after each new build.

## Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌃⌥←` `⌃⌥→` `⌃⌥↑` `⌃⌥↓` | Left, right, top, bottom half |
| `⌃⌥U` `⌃⌥I` `⌃⌥J` `⌃⌥K` | Quarters: top left, top right, bottom left, bottom right |
| `⌃⌥↩` | Maximize |
| `⌃⌥C` | Center |
| `⌃⌥V` | Clipboard history next to the pointer (`↑` `↓` to choose, `↩` to paste, `⎋` to close) |
| `⌥Tab` | Switch windows (`⌥⇧Tab` starts on the last one, `⇧` goes back, releasing `⌥` picks, `⎋` cancels) |

Every shortcut except `⌥Tab` can be changed in the settings. While the switcher is active, `⌥Tab` is always reserved for Attic Shelf, even when there are no windows to show.

## How Claude usage works

The app reads the access token that Claude Code stores in the keychain and asks Anthropic for the same numbers the `/usage` command shows. It refreshes every 5 minutes and whenever you open the panel.

- Usage keeps showing while Claude Code is closed. When the session expires, Attic Shelf renews it and saves the new session back to the keychain, so Claude Code keeps working.
- It never renews while Claude Code is running — Claude Code does that itself, and two apps renewing at once could sign one of them out.
- The usage and renewal endpoints are not officially documented and may change without notice. The code that depends on them is in `Sources/AtticShelfCore/Claude/`.

## Privacy

- No accounts, no telemetry, no sync. The only network requests go to Anthropic (reading Claude usage and, when needed, renewing the Claude Code session) and to Spotify, for the artwork of the song that's playing.
- Clipboard history is stored in `~/Library/Application Support/Attic Shelf/`, readable only by your user. Items that password managers mark as sensitive (`org.nspasteboard.ConcealedType`, `TransientType`, `AutoGeneratedType` and 1Password items) are never saved. Images over 5 MB and text over 1 MB are not written to disk.
- Disk cleanup only looks inside your home folder and never touches system folders or anything that needs an administrator password. Nothing is deleted without your choice: items go to the Trash first.

## Project structure

```
Sources/
  AtticShelfCore/   UI-free logic, one folder per feature (tested):
                    Claude, System, Battery, Clipboard, Windows, Hotkeys,
                    Keyboard, Cleanup, Notch, Panel, Settings
  AtticShelf/       SwiftUI app: menu bar, panel, cards, floating windows,
                    settings and theme
Tests/
  AtticShelfCoreTests/
Resources/          Info.plist and app icon (AppIcon.icns)
assets/             Logo (SVG and PNG) and README images
scripts/bundle.sh   Builds and signs the .app
```

## License

Released under the MIT License. See [`LICENSE`](LICENSE).
