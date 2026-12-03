# HANDOFF: Phase 1 (Claude) → Phase 2 (Codex)

Date: 2026-12-03. Repository: https://github.com/sytoxxx/Neptune (**private**, branch `main`).
Rules for agents: [AGENTS.md](AGENTS.md). Backlog: [TASKS.md](TASKS.md).

## 1. Status in one paragraph

Neptune is a working-in-code iPhone and Apple Watch app. It imports PDFs and images, renders them
into tiles, transfers them with an ack-based WatchConnectivity protocol, and shows them in a
privacy-aware tiled viewer on the Watch. This phase did four things:
- imported the existing project;
- proved it compiles against real Apple SDKs;
- rebuilt the UI on a central design system (OLED/navy, ocean/violet, gated Liquid Glass);
- added tests and fixed two high-severity bugs found in an independent review.

**Both targets build with 0 warnings and all 24 unit tests pass. The iPhone UI was checked in
the iOS 27.2 simulator. Nothing has been tested on physical devices. The Watch UI has not been
seen in a simulator** (the watchOS runtime could not be installed: not enough disk space).

## 2. Verified results (actually run on 2026-12-03, Xcode 27.2 / Swift 6.4.2 / macOS 27.0.1)

| Command | Result |
|---|---|
| `swift test` | 24 tests, 0 failures |
| `xcodebuild … -scheme Neptune -destination "generic/platform=iOS Simulator" CODE_SIGNING_ALLOWED=NO build` | BUILD SUCCEEDED, 0 warnings, Watch app embedded |
| `xcodebuild … -scheme "Neptune Watch" -destination "generic/platform=watchOS Simulator" CODE_SIGNING_ALLOWED=NO build` | BUILD SUCCEEDED |
| Launched on iPhone 17 simulator | Onboarding, Library (empty), Watch tab (not paired state), Settings: screenshots in `docs/screenshots/` |
| Renderer fit transform (standalone pixel test) | A full page fills the canvas, orientation correct (0° only) |

**Not verified:**
- Import of real files in the simulator (no file-picker automation was run).
- The send pipeline end to end.
- Any WatchConnectivity transfer.
- Core Motion gestures, App Lock with Face ID, and the Watch UI.
- **Any physical device.**

## 3. Repository structure

```
Neptune.xcodeproj/          shared schemes "Neptune", "Neptune Watch"; folder-synchronized groups
Package.swift               SwiftPM test harness for the portable core (not an app dependency)
Shared/                     both targets: Models, Archive, Storage, Connectivity
Shared/DesignSystem/        Tokens.swift, Components.swift
iOS/                        NeptuneApp, Library, Renderer, AppLock, PrivacyInfo, Assets
iOS/Views/                  LibraryView, DocumentDetailView, WatchSyncView, SettingsView, OnboardingView
Watch/                      NeptuneWatchApp, WatchLibrary, DocumentViewer, Motion, PrivacyInfo, Assets
Tests/                      CoreTests (7), IntegrityTests (17)
scripts/render_icon.swift   generates both 1024 px icons
docs/screenshots/           simulator screenshots
docs/history/               imported README + Linux test log (provenance)
*.md                        README, SPECIFICATION, ARCHITECTURE, DESIGN-SYSTEM, TESTING, TASKS,
                            PROGRESS, HANDOFF, AGENTS, CLAUDE
```

## 4. Features

### Implemented and compiling (simulator-visible parts checked)
- **Onboarding:** three pages on iPhone, one page on the Watch.
- **Library:**
  - grid with Quick Look thumbnails, stats header, search, and sort (persisted);
  - folders: create, rename, delete;
  - drag-to-reorder;
  - rename, move and delete documents.
- **Import:** Files (PDF/PNG/JPG/JPEG) and PhotosPicker. Validation: 150 MiB, 200 pages, encrypted
  PDFs refused.
- **Document detail:** PDFKit preview or zoomable image, plus a glass send bar with phase and
  progress.
- **Watch screen:**
  - link state: unsupported / activating / not paired / app not installed / ready;
  - transfers in flight with cancel;
  - on-Watch inventory with remove.
- **Settings:** Watch privacy settings synced to the Watch, App Lock (Face ID/Touch ID/passcode),
  storage, About.
- **Privacy shield** in the app switcher.
- **Watch app:**
  - list with reading progress and swipe to remove;
  - tiled viewer: Crown zoom 1–8×, pan, double-tap, page buttons, brightness/contrast, position
    restore;
  - privacy clock with explicit resume;
  - hides on shake, turn-away, wrist-down/Always On, inactivity and inactive scene; optional haptic.
- **Transfer protocol:** NEPTUNE2 archive with CRC; revisions and tombstones; delivery is confirmed
  only by the Watch's ack.

### Incomplete or limited
- Folders are one level deep.
- Deleting on iPhone does **not** delete the Watch copy. Remove it from the Watch tab; this is
  intentional and documented in the UI.
- No UI tests, and no XCTest target for iOS-only code.
- Swift 6 language mode has not been adopted.
- No localization.
- No App Store metadata.

## 5. Known bugs and risks (from the independent review, not yet fixed)

Fixed in this phase (commit 5afa1fa):
- PDF pages rendered at about ⅓ size.
- Unlimited re-sends while waiting for an ack.
- Unlimited retries after a reject.
- Duplicate `remove` messages piling up.
- Flush deleting packages that were still being built.
- Deleted documents still being delivered.
- `removeWatch` not cancelling its transfer.

Still open:

| Severity | Issue | Location |
|---|---|---|
| Medium-high | Watch decodes full-resolution tiles at any zoom (~20 MB/page at 1×), no cache | `Watch/DocumentViewer.swift` `TileImage` |
| Medium | A decode failure loads an empty state, and the next save overwrites the library | `Shared/Storage.swift` `load`, `Library.init`, `WatchLibrary.init` |
| Medium | Each 0.1 Crown step writes `watch.json` and republishes | `DocumentViewer` `.onChange(of: position.zoom)` |
| Medium | Swift 6 concurrency issues: non-isolated `Connectivity` with `@Published`, unannotated callbacks | `Shared/Connectivity.swift`, `Watch/Motion.swift` |
| Low-medium | App Lock overlay does not cover alerts/pickers or hide content from VoiceOver; it re-prompts on every activation | `iOS/NeptuneApp.swift` |
| Low | Temp `stage-*` and render folders are not swept after a crash | `WatchLibrary`, `Renderer` |
| Low | A stale-revision race shows an error alert on the Watch | `WatchLibrary.swift` |
| Low | `deliveredAt` and `rejections` are in memory only, so a relaunch re-sends once | `iOS/Library.swift` |
| Unverified | Rotated PDF pages (/Rotate 90/180/270) with the new fit transform | `iOS/Renderer.swift` `fit` |

## 6. Architecture decisions to keep
- The iPhone rasterizes; the Watch only decodes JPEG tiles (watchOS has no PDFKit).
- The custom archive format with strict validation. Tile names come from the manifest, never from
  archive paths.
- A document is "on Watch" only after the Watch acks. Never show local send success as delivery.
- The Watch moves the received file synchronously in `didReceive file` (the system deletes it when
  the method returns).
- The viewer never draws a document while hidden, dimmed or inactive.
- One `NEPTUNE_BUNDLE_ID` setting drives all identifiers.
- iOS 17 / watchOS 10 floor; Liquid Glass gated in `GlassModifier`.
- No third-party dependencies.

## 7. Files and components Codex should preserve
- `Shared/Archive.swift`: format and validation. Change only with tests, and bump the magic if the
  format changes.
- `Shared/Models.swift`: `Manifest.valid`, `Page` geometry, `GestureDetector`.
- `Shared/DesignSystem/*`: extend it rather than bypass it.
- `Watch/WatchLibrary.swift`: the staging, tombstone and revision re-check logic.
- `Connectivity.session(_:didReceive:)`: keep the synchronous move.
- `iOS/Renderer.swift` `fit`: keep it, and add the rotated-page tests.
- `Tests/`: extend, never weaken.

## 8. Signing and API limitations
- Simulator builds need no account (`CODE_SIGNING_ALLOWED=NO`).
- Devices: set `NEPTUNE_BUNDLE_ID` once, then choose a Team in both targets. A Personal Team works,
  with these limits:
  - apps expire after 7 days;
  - 3 apps per device;
  - no TestFlight.
- No capabilities or entitlements are required.
- watchOS controls when `transferFile` runs. Motion works only in the foreground. Users can always
  see system UI over the app.

## 9. Next steps, in order
1. Free about 10 GB of disk, then run `xcodebuild -downloadPlatform watchOS`. Run the Watch app in
   a simulator and review the list, viewer, privacy clock and settings at 41/45/49 mm.
2. Fix the open Medium items in §5, starting with tile decoding and corrupt-state handling, with
   tests.
3. Add an iOS XCTest target with `Renderer` fixtures (rotated and cropped PDFs) and a `Library`
   state-machine test behind a `Connectivity` protocol.
4. Run the physical-device checklist in TESTING.md and record the results there.
5. Migrate to Swift 6 language mode.
6. Prepare for the App Store: see TASKS.md P2.

## 10. Physical-device verification requirements
Before anyone claims a feature works on hardware, run the TESTING.md checklist on a real iPhone
paired with a real Apple Watch, and record the device, OS, date and result for each row. At
minimum, before any TestFlight build:
- transfer, ack, reconnect and relaunch;
- every privacy trigger, plus no false positives while walking;
- App Lock;
- rotated PDFs;
- Watch memory under Instruments.

## 11. Collaborator access
The owner invites collaborators with:

```bash
gh api -X PUT repos/sytoxxx/Neptune/collaborators/USERNAME -f permission=push
```

Keep the repository private.
