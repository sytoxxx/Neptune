# Architecture

## Targets and project structure

| Target | Product | Sources |
|---|---|---|
| Neptune (iOS 17+) | `Neptune.app` | `Shared/`, `iOS/` |
| Neptune Watch (watchOS 10+) | `Neptune Watch.app`, embedded at `Neptune.app/Watch` | `Shared/`, `Watch/` |
| `NeptuneCore` (SwiftPM, macOS, tests only) | — | `Shared/` models, storage, renderer, archive, tile cache and transfer state |

The project uses Xcode 16 **folder-synchronized groups** (`objectVersion 77`). Any file added to
`Shared/`, `iOS/` or `Watch/` is compiled automatically — do not hand-edit `project.pbxproj` to add
files. `Shared/` is a member of both app targets.

Bundle identifiers derive from one project-level build setting, `NEPTUNE_BUNDLE_ID`
(default `com.example.neptune`; Watch = `$(NEPTUNE_BUNDLE_ID).watchkitapp`).

## Modules

| File | Role |
|---|---|
| `Shared/Models.swift` | `Document`, `Folder`, `Position`, `Page` (512 px tiles), `Manifest` (validation), `PrivacySettings`, `NeptuneError`, `GestureDetector` (pure, testable) |
| `Shared/Archive.swift` | `NEPTUNE2` package: magic, length-prefixed manifest JSON + JPEG tile records, CRC32 each, 2 MB/record, 150 MiB cap; strict unpack into a fresh directory |
| `Shared/Storage.swift` | Application Support/Neptune; file protection; backup exclusion; atomic JSON writes, last-known-good recovery and preserved unreadable metadata |
| `Shared/Connectivity.swift` | `WCSession` wrapper: `LinkState`, file queue + progress (iOS polls 0.75 s), user-info messages, cancel, duplicate check |
| `Shared/DesignSystem/` | Tokens and components (see DESIGN-SYSTEM.md) |
| `iOS/Library.swift` | `@MainActor` view model: library state, import, render+send, ack handling, retries, folders |
| `Shared/Renderer.swift` | Core Graphics PDF rasterization / ImageIO downsampling → 512 px JPEG tiles → archive |
| `iOS/AppLock.swift` | LocalAuthentication (`.deviceOwnerAuthentication`) app lock |
| `iOS/NeptuneApp.swift` | App entry, `RootView` tabs, lock screen, privacy shield, busy bar, onboarding gate |
| `iOS/Views/*` | Library grid, document detail + send bar, Watch sync screen, settings, onboarding |
| `Watch/WatchLibrary.swift` | Receives packages, validates, stages, swaps; tombstones; inventory; positions |
| `Watch/DocumentViewer.swift` | Tiled viewer, controls, privacy clock |
| `Watch/Motion.swift` | `PrivacyController`: Core Motion sampling → `GestureDetector`, inactivity timer, haptic |
| `Watch/NeptuneWatchApp.swift` | Watch entry, list, onboarding, settings |

Pattern: SwiftUI + `ObservableObject` view models (`Library`, `WatchLibrary`, `AppLock`,
`PrivacyController`). No third-party code. Swift language mode 5.

## Data flow: import → Watch

```
Files / Photos ─▶ Library.importFile / importPhoto
                    copies original to Application Support/Neptune/<id>.<ext>, validates and commits metadata
User taps Send ─▶ Library.send
                    revision = max(rev+1, now ms)
                    Renderer.build → tiles → Archive.write → <id>-<rev>.neptune
                    state.pending += doc ; flush()
flush() ──────────▶ Connectivity.send (transferFile, metadata {id, revision})
                    skips: queued in WCSession, waiting up to 10 min for ack, or three submissions used; missing packages require a fresh send
watchOS delivers ─▶ WatchLibrary: move file synchronously, unpack into stage-*, verify
                    manifest/tiles/revision/tombstone, install revision directory, commit metadata, reply "ack"
                    (or "reject")
iPhone ◀─ ack ───── Library.receive: drop from pending, delete package, record on-Watch copy
```

### Messages (`transferUserInfo`, key `kind`)

| kind | Direction | Payload | Meaning |
|---|---|---|---|
| `ack` | W → P | id, revision | Revision stored on Watch |
| `reject` | W → P | id, revision | Package refused (corrupt, stale, storage) |
| `inventory` | W → P | data: `[Document]` JSON | What is on the Watch |
| `inventoryRequest` | P → W | — | Ask for inventory |
| `remove` | P → W | id, revision | Delete; revision becomes tombstone |
| `removed` | W → P | id, revision | Removal done |
| `settings` | P → W | data: `PrivacySettings` JSON | Replace Watch privacy settings |

Each file submission reserves one of three attempts in the phone metadata before queuing the file.
The reservation survives relaunch and expires after ten minutes if callbacks are lost. An explicit
Retry resets the budget. A stale response cannot confirm or reject a newer pending revision.
Removal retains its own retry queue until the Watch confirms durable removal.

## Storage

Both devices: `Application Support/Neptune/`, excluded from backup,
`FileProtectionType.completeUntilFirstUserAuthentication` (so queued transfers can be handled while
the device is locked after first unlock).

- Failed imports leave the library unchanged. The photo picker preserves supported original encodings and embedded orientation.
- Recovery snapshots advance before destructive deletion. Launch cleanup removes only recognized staging names.
- iPhone: `library.json` (`LibraryState`), originals `<id>.<ext>`, packages `<id>-<rev>.neptune`.
- Watch: `watch.json` (`WatchState`) selects `<id>-<revision>.tiles/` with its manifest and tiles. Existing `<id>/` directories remain readable. The previous revision survives metadata commit for backup recovery. Explicit removal deletes tile revisions up to the tombstone.

## Key decisions

- **Rasterize on iPhone**: PDFKit does not exist on watchOS; tiles keep Watch memory bounded.
- **Own archive format** instead of a directory transfer: one file per transfer, integrity checks,
  no attacker-controlled paths.
- **Ack-based delivery**: local "sent" is never shown as "on Watch".
- **Liquid Glass gated** at iOS 26 / watchOS 26 with `.ultraThinMaterial` fallback.
- **`.tabItem` TabView** kept (not the iOS 18 `Tab` API) for iOS 17 support.

## Known API limitations

- watchOS schedules `transferFile`; delivery can take minutes and needs the Watch app to run to process.
- Motion detection runs only while the viewer is in the foreground; no background mode is requested.
- The Watch can always show its own system UI (notifications, Control Center) over the app.
- CRC32 detects corruption; it is not authentication.
