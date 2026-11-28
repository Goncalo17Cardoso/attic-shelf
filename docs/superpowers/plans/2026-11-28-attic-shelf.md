# Attic Shelf Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A free macOS 26 menu bar app (Liquid Glass, monochrome) with Claude plan usage, system stats, battery, clipboard history, window management, window switcher and keyboard cleaning.

**Architecture:** Swift Package with three targets: `AtticShelfCore` (all logic, no SwiftUI, unit-tested), `AtticShelf` (SwiftUI executable: `MenuBarExtra` + views) and `AtticShelfCoreTests`. `scripts/bundle.sh` wraps the release binary into `build/Attic Shelf.app` with an `Info.plist` and ad-hoc signature. Pure logic (parsing, math, history rules) is separated from OS calls so it can be tested without permissions.

**Tech Stack:** Swift 6.3 (strict concurrency), SwiftUI, AppKit, IOKit, ApplicationServices (AX), Carbon (hotkeys), Security (Keychain), ServiceManagement, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-11-28-attic-shelf-design.md`

## Global Constraints

- Deployment target macOS 26 (`.macOS(.v26)`); `LSUIElement = true`; no sandbox; bundle id `pt.atticshelf.app`.
- UI copy in Portuguese (Portugal). No colour anywhere: only `.primary`, `.secondary`, white/black and opacities. No accent colour (`.tint(.primary)` at the root).
- Glass via SwiftUI `glassEffect` / `GlassEffectContainer`; panel width 340 pt.
- No third-party dependencies.
- Idle budget: < 1% CPU, < 80 MB memory. Samplers run only when the panel is open or the menu bar label needs them.
- Never use the Claude refresh token.
- Clipboard: max 50 items, pinned items never evicted, skip `org.nspasteboard.ConcealedType` / `org.nspasteboard.TransientType`, images > 5 MB not persisted.
- Default hotkeys: `⌃⌥←/→/↑/↓` halves, `⌃⌥U/I/J/K` quarters (top-left, top-right, bottom-left, bottom-right), `⌃⌥↩` maximise, `⌃⌥C` centre, `⌃⌥V` clipboard, `⌥Tab` switcher.
- Keyboard cleaning auto-ends after 60 s.
- Claude refresh every 300 s, on panel open at most every 60 s.

## Review Focus

- Multiple displays, including ones left of/above the main display (negative coordinates) and AX's top-left origin vs AppKit's bottom-left: window snaps must land on the window's own screen. Test in Task 7.
- Claude response with `null`/missing `resets_at`, `utilization` above 100 or as an integer, or missing `seven_day`: show what is present, never crash. Test in Task 2.
- Counter resets after sleep/wake or an interface going down (network/CPU counters smaller than previous sample): clamp the rate to 0, never show negative or huge numbers. Test in Task 4.
- Copying the same text repeatedly, or copying an item that already exists in history: it moves to the top, never duplicates. Test in Task 6.
- macOS disabling the keyboard event tap (`tapDisabledByTimeout` / `tapDisabledByUserInput`): the blocker re-enables it, or ends the mode cleanly — the keyboard must never stay blocked after the 60 s limit. Test in Task 9.

---

### Task 1: Package scaffold, app bundle, empty glass panel

**Files:**
- Create: `Package.swift`, `.gitignore` (`.build/`, `build/`)
- Create: `Sources/AtticShelf/AtticShelfApp.swift`, `Sources/AtticShelf/Theme/Theme.swift`, `Sources/AtticShelf/Panel/PanelView.swift`, `Sources/AtticShelf/Panel/ModuleCard.swift`
- Create: `Sources/AtticShelfCore/Formatting/Formatters.swift`
- Create: `Resources/Info.plist`, `scripts/bundle.sh`
- Test: `Tests/AtticShelfCoreTests/FormattersTests.swift`

**Interfaces:**
- Produces: `ModuleCard<Content: View>(title: String, systemImage: String, @ViewBuilder content:)` — glass card used by every module.
- Produces: `enum PanelRoute: Hashable { case home, clipboard, settings }` and `@Observable final class PanelNavigation { var route: PanelRoute }` for in-panel subviews with a back button.
- Produces: `Formatters.bytes(_ value: UInt64) -> String` (e.g. `"1,2 GB"`, locale `pt_PT`), `Formatters.rate(_ bytesPerSecond: Double) -> String` (`"340 KB/s"`), `Formatters.percent(_ value: Double) -> String` (`"42%"`, rounded, 0–100 clamp).

- [ ] **Step 1: Write failing tests** — `bytes(1_288_490_189) == "1,2 GB"`, `bytes(0) == "0 B"`, `rate(348_160) == "340 KB/s"`, `percent(41.6) == "42%"`, `percent(130) == "100%"`, `percent(-3) == "0%"`.
- [ ] **Step 2: Run** `swift test --filter FormattersTests` — expect FAIL (missing symbols).
- [ ] **Step 3: Implement** `Package.swift` (three targets, `.macOS(.v26)`, Swift 6 language mode), `Formatters` (use `ByteCountFormatter` with `.file` style is fine only if output matches the test; otherwise hand-roll with 1024 base and one decimal for GB).
- [ ] **Step 4: Implement the app shell** — `@main struct AtticShelfApp: App` with `MenuBarExtra("Attic Shelf", systemImage: "books.vertical")` using `.menuBarExtraStyle(.window)`; `PanelView` shows a `GlassEffectContainer` with a placeholder `ModuleCard` and a footer (gear → settings route, "Sair" → `NSApp.terminate`). `Theme` holds spacing (12), corner radius (16), and the monochrome text styles.
- [ ] **Step 5: Implement `scripts/bundle.sh`** — `swift build -c release`, create `build/Attic Shelf.app/Contents/{MacOS,Resources}`, copy binary and `Resources/Info.plist` (`CFBundleIdentifier pt.atticshelf.app`, `LSUIElement true`, `LSMinimumSystemVersion 26.0`, `CFBundleName Attic Shelf`), `codesign --force --sign - "build/Attic Shelf.app"`.
- [ ] **Step 6: Verify** `swift test` passes, `./scripts/bundle.sh && open "build/Attic Shelf.app"` shows the icon in the menu bar with no Dock icon and a glass panel on click.
- [ ] **Step 7: Commit** — `feat: scaffold menu bar app with glass panel`.

### Task 2: Claude usage model, parser and reset text

**Files:**
- Create: `Sources/AtticShelfCore/Claude/ClaudeUsage.swift`, `Sources/AtticShelfCore/Claude/ResetText.swift`
- Test: `Tests/AtticShelfCoreTests/ClaudeUsageTests.swift`, `Tests/AtticShelfCoreTests/ResetTextTests.swift`

**Interfaces:**
- Produces: `struct UsageWindow: Equatable, Sendable { let utilization: Double; let resetsAt: Date? }`
- Produces: `struct ClaudeUsage: Equatable, Sendable { let fiveHour: UsageWindow?; let sevenDay: UsageWindow? }` with `static func parse(_ data: Data) throws -> ClaudeUsage`.
- Produces: `ResetText.make(resetsAt: Date?, now: Date, calendar: Calendar) -> String?`

- [ ] **Step 1: Write failing tests**
  - Full JSON `{"five_hour":{"utilization":42.0,"resets_at":"2026-11-28T15:00:00.123456+00:00"},"seven_day":{"utilization":17,"resets_at":"2026-12-04T14:00:00Z"},"seven_day_opus":null}` parses both windows (fractional seconds and no fractional seconds both accepted; integer utilization accepted).
  - `{"five_hour":{"utilization":5,"resets_at":null}}` → `fiveHour.resetsAt == nil`, `sevenDay == nil`.
  - `utilization: 130` is kept as 130 (display clamps via `Formatters.percent`).
  - `ResetText`: 2 h 14 min ahead → `"reinicia em 2 h 14 min"`; 9 min → `"reinicia em 9 min"`; < 1 min or past → `"a reiniciar"`; more than 24 h ahead on a Friday 14:00 → `"reinicia sex. 14:00"` (calendar with `pt_PT` locale and fixed time zone in the test); `nil` → `nil`.
- [ ] **Step 2: Run** `swift test --filter Claude` and `--filter ResetText` — FAIL.
- [ ] **Step 3: Implement** with `JSONDecoder` + custom date decoding trying `ISO8601DateFormatter` with and without `.withFractionalSeconds`; decode `utilization` as `Double` (accepts ints).
- [ ] **Step 4: Run tests** — PASS.
- [ ] **Step 5: Commit** — `feat: parse Claude plan usage`.

### Task 3: Claude credentials, client and card

**Files:**
- Create: `Sources/AtticShelfCore/Claude/ClaudeCredentials.swift`, `Sources/AtticShelfCore/Claude/ClaudeUsageClient.swift`, `Sources/AtticShelfCore/Claude/ClaudeUsageStore.swift`
- Create: `Sources/AtticShelf/Modules/ClaudeCard.swift`
- Test: `Tests/AtticShelfCoreTests/ClaudeCredentialsTests.swift`, `Tests/AtticShelfCoreTests/ClaudeUsageStoreTests.swift`

**Interfaces:**
- Consumes: `ClaudeUsage.parse`, `ResetText.make`, `Formatters.percent`.
- Produces: `struct ClaudeCredentials { let accessToken: String; let expiresAt: Date? ; static func parse(_ data: Data) throws -> ClaudeCredentials; static func readFromKeychain() throws -> ClaudeCredentials }` — keychain generic password, service `"Claude Code-credentials"`; JSON path `claudeAiOauth.accessToken`, `claudeAiOauth.expiresAt` (ms epoch).
- Produces: `protocol UsageFetching: Sendable { func fetch(token: String) async throws -> ClaudeUsage }`; `struct ClaudeUsageClient: UsageFetching` — `GET https://api.anthropic.com/api/oauth/usage`, headers `Authorization: Bearer <token>`, `anthropic-beta: oauth-2025-04-20`; HTTP 401 throws `ClaudeUsageError.unauthorized`.
- Produces: `@MainActor @Observable final class ClaudeUsageStore { var state: ClaudeUsageState; var lastUpdated: Date?; var isStale: Bool; func refresh(force: Bool) async; func start() }` with `enum ClaudeUsageState: Equatable { case loading, loaded(ClaudeUsage), noCredentials, sessionExpired }`. Init takes `credentials: () throws -> ClaudeCredentials`, `fetcher: UsageFetching`, `now: () -> Date`.

- [ ] **Step 1: Write failing tests**
  - Credentials JSON `{"claudeAiOauth":{"accessToken":"sk-ant-oat01-x","refreshToken":"r","expiresAt":1764340000000}}` → token `"sk-ant-oat01-x"`, `expiresAt` = `Date(timeIntervalSince1970: 1_764_340_000)`. Missing `claudeAiOauth` throws.
  - Store with fake fetcher: success → `.loaded`; credentials throwing `ClaudeCredentialsError.notFound` → `.noCredentials`; fetcher throwing `.unauthorized` → `.sessionExpired`; expired `expiresAt` → `.sessionExpired` without calling the fetcher; network error after a success → state stays `.loaded`, `isStale == true`; `refresh(force: false)` twice within 60 s calls the fetcher once.
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implement** credentials (`SecItemCopyMatching` with `kSecClassGenericPassword`, `kSecAttrService`, `kSecReturnData`), client (`URLSession.shared`), store (`start()` schedules refresh every 300 s with a `Task` loop). The store never reads or sends `refreshToken`.
- [ ] **Step 4: Implement `ClaudeCard`** — two rows ("Sessão" / "Semana"): thin capsule bar (filled `.primary`, track `.primary.opacity(0.12)`), percent on the right, reset text below in `.secondary`. Messages: `noCredentials` → "Inicia sessão no Claude Code para ver o uso"; `sessionExpired` → "Sessão expirada — abre o Claude Code"; stale → small "desatualizado" caption. Panel `onAppear` calls `refresh(force: false)`.
- [ ] **Step 5: Run tests** — PASS. Bundle, open, confirm the card shows the same numbers as `/usage` in Claude Code (allow keychain prompt with "Permitir sempre").
- [ ] **Step 6: Commit** — `feat: Claude usage card`.

### Task 4: System stats

**Files:**
- Create: `Sources/AtticShelfCore/System/CPUSampler.swift`, `Sources/AtticShelfCore/System/MemoryReader.swift`, `Sources/AtticShelfCore/System/DiskReader.swift`, `Sources/AtticShelfCore/System/NetworkSampler.swift`, `Sources/AtticShelfCore/System/SystemStatsStore.swift`
- Create: `Sources/AtticShelf/Modules/SystemCard.swift`
- Test: `Tests/AtticShelfCoreTests/SystemMathTests.swift`

**Interfaces:**
- Produces: `struct CPUTicks: Equatable { var user, system, idle, nice: UInt64 }`; `CPUSampler.usage(previous: CPUTicks, current: CPUTicks) -> Double` (0–100); `CPUSampler.readTicks() -> CPUTicks` (summed over cores from `host_processor_info`).
- Produces: `struct MemoryInfo { let used: UInt64; let total: UInt64 }`, `MemoryReader.read() -> MemoryInfo` (used = (active + wired + compressed) pages × page size; total = `ProcessInfo.physicalMemory`).
- Produces: `struct DiskInfo { let free: UInt64; let total: UInt64 }`, `DiskReader.read() -> DiskInfo?` (URL `/`, `volumeAvailableCapacityForImportantUsageKey`, `volumeTotalCapacityKey`).
- Produces: `struct NetCounters { let received: UInt64; let sent: UInt64 }`; `NetworkSampler.rates(previous: NetCounters, current: NetCounters, interval: TimeInterval) -> (down: Double, up: Double)`; `NetworkSampler.readCounters() -> NetCounters` (sum `if_data` over `AF_LINK` interfaces that are up, excluding `lo0`).
- Produces: `@MainActor @Observable final class SystemStatsStore { var cpu: Double; var memory: MemoryInfo?; var disk: DiskInfo?; var down: Double; var up: Double; func setActive(_ active: Bool) }` — samples every 2 s only while active.

- [ ] **Step 1: Write failing tests** — CPU: previous `(100,50,850,0)`, current `(200,100,1650,0)` → `usage ≈ 15.79` (150/950 × 100); identical ticks → 0; current smaller than previous (reset) → 0. Network: 1_048_576 bytes received over 2 s → `down == 524_288`; current smaller than previous → both 0; interval 0 → both 0.
- [ ] **Step 2: Run** `swift test --filter SystemMath` — FAIL.
- [ ] **Step 3: Implement** the pure functions, then the readers and store. Deallocate `host_processor_info` memory with `vm_deallocate`.
- [ ] **Step 4: Implement `SystemCard`** — four compact rows: CPU %, Memória "8,1 / 16 GB", Disco "212 GB livres", Rede "↓ 340 KB/s ↑ 12 KB/s". Store active while the panel is visible (`onAppear`/`onDisappear`) or when the menu bar label shows CPU (Task 10).
- [ ] **Step 5: Run tests** — PASS; bundle and compare CPU/memory with Activity Monitor (within a few %).
- [ ] **Step 6: Commit** — `feat: system stats card`.

### Task 5: Battery

**Files:**
- Create: `Sources/AtticShelfCore/Battery/BatteryState.swift`, `Sources/AtticShelfCore/Battery/BatteryMonitor.swift`
- Create: `Sources/AtticShelf/Modules/BatteryCard.swift`
- Test: `Tests/AtticShelfCoreTests/BatteryStateTests.swift`

**Interfaces:**
- Produces: `struct BatteryState: Equatable { let percent: Int; let status: BatteryStatus; let minutesRemaining: Int?; let cycleCount: Int?; let healthPercent: Int? }`, `enum BatteryStatus { case charging, charged, onBattery }`.
- Produces: `BatteryState.from(powerSource: [String: Any], smartBattery: [String: Any]?) -> BatteryState?` — keys `kIOPSCurrentCapacityKey`, `kIOPSMaxCapacityKey`, `kIOPSIsChargingKey`, `kIOPSPowerSourceStateKey`, `kIOPSTimeToEmptyKey`/`kIOPSTimeToFullChargeKey`; smart battery `CycleCount`, `AppleRawMaxCapacity`, `DesignCapacity`.
- Produces: `@MainActor @Observable final class BatteryMonitor { var state: BatteryState?; func start() }` — reads on start and on `IOPSNotificationCreateRunLoopSource`; `state == nil` on Macs without battery (card hidden).

- [ ] **Step 1: Write failing tests** — charging dict with time-to-full 45 → `.charging`, `minutesRemaining 45`; AC power, not charging, 100% → `.charged`, `minutesRemaining nil`; on battery with time-to-empty `-1` (calculating) → `minutesRemaining nil`; smart battery `AppleRawMaxCapacity 4500`, `DesignCapacity 5000` → `healthPercent 90`; dict without capacity keys → `nil`.
- [ ] **Step 2: Run** — FAIL. **Step 3: Implement.** **Step 4: Run** — PASS.
- [ ] **Step 5: Implement `BatteryCard`** — big percent, status line ("A carregar · 45 min até cheia", "Na bateria · 3 h 10 min", "Carregada"), small caption with cycles and health.
- [ ] **Step 6: Commit** — `feat: battery card`.

### Task 6: Global hotkeys, Accessibility helper, clipboard history

**Files:**
- Create: `Sources/AtticShelfCore/Hotkeys/Hotkey.swift`, `Sources/AtticShelfCore/Hotkeys/HotkeyCenter.swift`
- Create: `Sources/AtticShelfCore/Permissions/Accessibility.swift`
- Create: `Sources/AtticShelfCore/Clipboard/ClipboardItem.swift`, `Sources/AtticShelfCore/Clipboard/ClipboardHistory.swift`, `Sources/AtticShelfCore/Clipboard/ClipboardStore.swift`, `Sources/AtticShelfCore/Clipboard/ClipboardWatcher.swift`
- Create: `Sources/AtticShelf/Modules/ClipboardCard.swift`, `Sources/AtticShelf/Modules/ClipboardListView.swift`, `Sources/AtticShelf/Floating/FloatingPanel.swift`
- Test: `Tests/AtticShelfCoreTests/ClipboardHistoryTests.swift`, `Tests/AtticShelfCoreTests/HotkeyTests.swift`

**Interfaces:**
- Produces: `struct Hotkey: Codable, Hashable, Sendable { let keyCode: UInt32; let modifiers: Modifiers }` (`Modifiers: OptionSet` control/option/command/shift) with `var display: String` (e.g. `"⌃⌥←"`); `enum HotkeyAction: String, CaseIterable, Codable { case leftHalf, rightHalf, topHalf, bottomHalf, topLeft, topRight, bottomLeft, bottomRight, maximize, center, clipboard }` and `static let defaults: [HotkeyAction: Hotkey]`.
- Produces: `@MainActor final class HotkeyCenter { func register(_ bindings: [HotkeyAction: Hotkey], handler: @escaping (HotkeyAction) -> Void) }` using Carbon `RegisterEventHotKey`; re-registering replaces all.
- Produces: `enum Accessibility { static var isTrusted: Bool; static func request(); static func openSettings() }` (`AXIsProcessTrustedWithOptions`, `x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility`).
- Produces: `struct ClipboardItem: Codable, Identifiable, Equatable { let id: UUID; let kind: Kind; let text: String?; let imageFile: String?; let contentHash: String; var pinned: Bool; let copiedAt: Date }`.
- Produces: `struct ClipboardHistory { private(set) var items: [ClipboardItem]; let limit: Int; mutating func add(_ item: ClipboardItem); mutating func togglePin(_ id: UUID); mutating func remove(_ id: UUID); mutating func clearUnpinned(); func search(_ query: String) -> [ClipboardItem] }`; `static func shouldIgnore(types: [String]) -> Bool`.
- Produces: `@MainActor @Observable final class ClipboardStore { var history: ClipboardHistory; func copy(_ item: ClipboardItem); func copyAndPaste(_ item: ClipboardItem) }` — persists to `~/Library/Application Support/Attic Shelf/clipboard.json` and images to `images/<uuid>.png`.
- Produces: `FloatingPanel` — borderless, non-activating `NSPanel` hosting SwiftUI with glass background; reused by Tasks 8 and 9.

- [ ] **Step 1: Write failing tests**
  - History limit 50: adding 51 unpinned drops the oldest; with 3 pinned among them the pinned survive and the oldest unpinned is dropped.
  - Adding an item whose `contentHash` already exists moves the existing item to index 0 (count unchanged, keeps its `pinned`).
  - `clearUnpinned` keeps pinned only; `search("abc")` is case- and diacritic-insensitive (`"Ação"` matches `"acao"`).
  - `shouldIgnore(types: ["public.utf8-plain-text", "org.nspasteboard.ConcealedType"]) == true`; `TransientType` → true; plain text → false.
  - `Hotkey(keyCode: 123, modifiers: [.control, .option]).display == "⌃⌥←"`; `HotkeyAction.defaults[.clipboard]` is `⌃⌥V`.
- [ ] **Step 2: Run** — FAIL. **Step 3: Implement** history, hotkey model. **Step 4: Run** — PASS.
- [ ] **Step 5: Implement OS side** — `ClipboardWatcher` polls `changeCount` every 0.5 s; skips its own writes (remember the changeCount after `copy`); images > 5 MB kept in memory only (`imageFile == nil`, not persisted). `copyAndPaste` writes to the pasteboard, then posts `⌘V` via `CGEvent` after 50 ms; if `!Accessibility.isTrusted`, only copies and calls `Accessibility.request()`.
- [ ] **Step 6: Implement UI** — `ClipboardCard` shows the 3 latest (one line each, truncated) + "Ver tudo" → `.clipboard` route; `ClipboardListView` has search field, pin toggle, delete, "Limpar" button. `⌃⌥V` opens a `FloatingPanel` with the same list near the mouse; `↑/↓` + `↩` pastes, `Esc` closes.
- [ ] **Step 7: Verify** tests pass; manually: copy text, image, and a password from a password manager (must not appear); restart app, history survives.
- [ ] **Step 8: Commit** — `feat: clipboard history and global hotkeys`.

### Task 7: Window management

**Files:**
- Create: `Sources/AtticShelfCore/Windows/WindowLayout.swift`, `Sources/AtticShelfCore/Windows/WindowMover.swift`
- Create: `Sources/AtticShelf/Modules/WindowsCard.swift`
- Test: `Tests/AtticShelfCoreTests/WindowLayoutTests.swift`

**Interfaces:**
- Consumes: `HotkeyAction`, `HotkeyCenter`, `Accessibility`.
- Produces: `enum WindowPosition { case leftHalf, rightHalf, topHalf, bottomHalf, topLeft, topRight, bottomLeft, bottomRight, maximize, center }` with `init?(_ action: HotkeyAction)`.
- Produces: `WindowLayout.frame(for: WindowPosition, visibleFrame: CGRect, current: CGRect) -> CGRect` — all in AX coordinates (top-left origin, y down). `center` keeps current size (clamped to visibleFrame).
- Produces: `WindowLayout.axVisibleFrame(screenVisibleFrame: CGRect, primaryScreenHeight: CGFloat) -> CGRect` — converts AppKit (bottom-left) to AX: `y = primaryHeight - (frame.minY + frame.height)`.
- Produces: `WindowLayout.screenIndex(containing window: CGRect, screens: [CGRect]) -> Int?` — screen with the largest intersection area (AX coordinates).
- Produces: `@MainActor enum WindowMover { static func apply(_ position: WindowPosition) }` — focused window via `AXUIElementCreateSystemWide` → `kAXFocusedApplicationAttribute` → `kAXFocusedWindowAttribute`; set `kAXPositionAttribute` then `kAXSizeAttribute` then position again (apps that clamp size).

- [ ] **Step 1: Write failing tests**
  - visibleFrame `(0, 25, 1440, 875)`: `leftHalf` → `(0, 25, 720, 875)`; `bottomRight` → `(720, 462.5, 720, 437.5)`; `maximize` → visibleFrame; `center` with current `(10, 40, 800, 600)` → `(320, 162.5, 800, 600)`.
  - Odd width 1441: `leftHalf.width + rightHalf.width == 1441` and no overlap.
  - `axVisibleFrame` for a secondary screen above main: AppKit `(0, 900, 1920, 1055)` with primary height 900 → AX `(0, -1055, 1920, 1055)`; screen left of main AppKit `(-1920, 0, 1920, 1080)` → AX x `-1920`.
  - `screenIndex` picks the screen holding most of a window that straddles two screens.
- [ ] **Step 2: Run** — FAIL. **Step 3: Implement.** **Step 4: Run** — PASS.
- [ ] **Step 5: Implement `WindowsCard`** — 2 × 5 grid of small glass buttons with SF Symbols (`rectangle.lefthalf.filled`, etc.), each calling `WindowMover.apply` on the frontmost non-Attic-Shelf window (remember the previously active app when the panel opens). If not trusted: row "Dar acesso de Acessibilidade" → `Accessibility.request()`.
- [ ] **Step 6: Wire default hotkeys** in the app: `HotkeyCenter.register` handler maps window actions to `WindowMover.apply`, `.clipboard` to the floating clipboard.
- [ ] **Step 7: Verify** manually on one display and, if available, two displays.
- [ ] **Step 8: Commit** — `feat: window snapping`.

### Task 8: Window switcher (⌥Tab)

**Files:**
- Create: `Sources/AtticShelfCore/Windows/SwitcherModel.swift`, `Sources/AtticShelfCore/Windows/WindowList.swift`, `Sources/AtticShelfCore/Windows/SwitcherTap.swift`
- Create: `Sources/AtticShelf/Floating/SwitcherView.swift`
- Test: `Tests/AtticShelfCoreTests/SwitcherModelTests.swift`

**Interfaces:**
- Consumes: `FloatingPanel`, `Accessibility`.
- Produces: `struct SwitcherEntry: Identifiable, Equatable { let id: String; let pid: pid_t; let appName: String; let title: String }`.
- Produces: `struct SwitcherModel { var entries: [SwitcherEntry]; private(set) var selected: Int; mutating func next(); mutating func previous() }` — starts at index 1 when there are ≥ 2 entries (like Cmd-Tab), wraps around.
- Produces: `enum WindowList { @MainActor static func current() -> [(SwitcherEntry, AXUIElement)] }` — regular apps from `NSWorkspace.shared.runningApplications` (`activationPolicy == .regular`), windows from `kAXWindowsAttribute`, skip minimised windows; order by app activation recency, focused window first.
- Produces: `final class SwitcherTap` — a `CGEventTap` on `keyDown`/`flagsChanged` that swallows `Tab` while `⌥` is held, calls `onShow/onNext/onPrevious/onCommit/onCancel`. Re-enables itself on `tapDisabledByTimeout`/`tapDisabledByUserInput`.

- [ ] **Step 1: Write failing tests** — 3 entries: initial selected 1; `next` ×2 → 0 (wrap); `previous` from 0 → 2; 1 entry: selected 0, `next` stays 0; 0 entries: no crash, `selected == 0`.
- [ ] **Step 2: Run** — FAIL. **Step 3: Implement model.** **Step 4: Run** — PASS.
- [ ] **Step 5: Implement tap + view** — glass floating panel centred on the screen with the mouse, vertical list (app icon 20 pt + title, selected row with `.primary.opacity(0.15)` fill). Commit: `AXUIElementPerformAction(kAXRaiseAction)` + `NSRunningApplication.activate()`. Without Accessibility the tap is not installed.
- [ ] **Step 6: Verify** manually: ⌥Tab cycles across apps and windows, ⇧ goes back, Esc cancels, releasing ⌥ focuses the chosen window.
- [ ] **Step 7: Commit** — `feat: window switcher`.

### Task 9: Keyboard cleaning

**Files:**
- Create: `Sources/AtticShelfCore/Keyboard/KeyboardCleaner.swift`
- Create: `Sources/AtticShelf/Floating/CleaningOverlay.swift`, `Sources/AtticShelf/Modules/CleaningButton.swift`
- Test: `Tests/AtticShelfCoreTests/KeyboardCleanerTests.swift`

**Interfaces:**
- Produces: `@MainActor @Observable final class KeyboardCleaner { private(set) var isActive: Bool; private(set) var secondsLeft: Int; init(duration: TimeInterval = 60, tap: KeyboardTapping, clock: any Clock<Duration>); func start(); func stop() }`.
- Produces: `protocol KeyboardTapping { func install(onDisabled: @escaping () -> Void) -> Bool; func reenable() -> Bool; func remove() }` with `SystemKeyboardTap` — `CGEventTap` (`.cgSessionEventTap`, `.headInsertEventTap`) for `keyDown`, `keyUp`, `flagsChanged` and `NSEvent.EventType.systemDefined` (raw value 14), returning `nil` to swallow.

- [ ] **Step 1: Write failing tests** with a fake tap and a test clock:
  - `start()` → `isActive`, fake `install` called; after 60 s on the clock → `isActive == false`, `remove` called.
  - `onDisabled` fired and `reenable()` returns true → still active; `reenable()` returns false → `stop()` (inactive, `remove` called).
  - `install` returns false (no permission) → stays inactive.
  - `stop()` twice → `remove` called once.
- [ ] **Step 2: Run** — FAIL. **Step 3: Implement.** **Step 4: Run** — PASS.
- [ ] **Step 5: Implement UI** — card button "Limpar teclado"; overlay is a borderless window per screen at `.screenSaver` level with a glass full-screen material, text "A limpar o teclado", countdown, and a "Terminar" button (mouse/trackpad).
- [ ] **Step 6: Verify** manually: keys, media keys and brightness keys do nothing; overlay ends at 60 s and via button.
- [ ] **Step 7: Commit** — `feat: keyboard cleaning mode`.

### Task 10: Settings, menu bar label, module order, launch at login

**Files:**
- Create: `Sources/AtticShelfCore/Settings/AppSettings.swift`
- Create: `Sources/AtticShelf/Settings/SettingsView.swift`, `Sources/AtticShelf/Settings/HotkeyRecorder.swift`, `Sources/AtticShelf/MenuBarLabel.swift`
- Modify: `Sources/AtticShelf/AtticShelfApp.swift`, `Sources/AtticShelf/Panel/PanelView.swift`
- Test: `Tests/AtticShelfCoreTests/AppSettingsTests.swift`

**Interfaces:**
- Consumes: every store above, `HotkeyAction.defaults`, `HotkeyCenter.register`.
- Produces: `enum Module: String, CaseIterable, Codable { case claude, system, battery, clipboard, windows, cleaning }`; `enum MenuBarText: String, Codable { case none, claudeSession, cpu, battery }`.
- Produces: `struct AppSettings: Codable, Equatable { var modules: [Module]; var hiddenModules: Set<Module>; var menuBarText: MenuBarText; var hotkeys: [HotkeyAction: Hotkey]; static let `default` }` and `@MainActor @Observable final class SettingsStore { var settings: AppSettings }` persisted as JSON in `UserDefaults` key `settings.v1`.

- [ ] **Step 1: Write failing tests** — default order is `[.claude, .system, .battery, .clipboard, .windows, .cleaning]`, `menuBarText == .none`, hotkeys equal `HotkeyAction.defaults`; encode/decode round-trip; decoding JSON missing a module appended later (e.g. only 5 modules) yields all 6 with the missing one at the end; unknown JSON → `.default`.
- [ ] **Step 2: Run** — FAIL. **Step 3: Implement.** **Step 4: Run** — PASS.
- [ ] **Step 5: Implement UI** — `SettingsView` (route `.settings`): module list with toggles and drag to reorder; picker for the menu bar text ("Nada", "Sessão Claude", "CPU", "Bateria"); "Abrir no arranque" toggle via `SMAppService.mainApp.register()/unregister()`; hotkey rows with `HotkeyRecorder` (click, press combo, `Esc` cancels); permissions section (Acessibilidade: "Concedida"/"Dar acesso", Keychain: status from `ClaudeUsageStore.state`). `MenuBarLabel` shows icon + optional monospaced-digit text; `SystemStatsStore.setActive(true)` while `menuBarText == .cpu`.
- [ ] **Step 6: Verify** — all tests pass; bundle; change order, hide a module, set label to "Sessão Claude", rebind a hotkey, restart the app: everything persists.
- [ ] **Step 7: Check idle budget** — with the panel closed for 1 minute, Activity Monitor shows Attic Shelf < 1% CPU and < 80 MB memory.
- [ ] **Step 8: Commit** — `feat: settings and menu bar label`.
