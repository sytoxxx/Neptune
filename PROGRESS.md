# Progress

Dated log of milestones. Newest first. Commit hashes are on `main` of the private repo.

## 2026-12-03 — Phase 1 (Claude): integration, design, foundation

- **Docs:** README, SPECIFICATION (reconstructed), ARCHITECTURE, DESIGN-SYSTEM, TESTING, TASKS,
  HANDOFF, AGENTS, CLAUDE.
- **Review fixes (5afa1fa):** an independent code review found two high-severity bugs. Both fixed:
  - PDF pages were rendered at about one third size, because `getDrawingTransform` never scales up.
    The renderer now uses its own fit transform, checked by a standalone pixel test.
  - Unacknowledged sends were re-queued every 30 s with no limit. They now wait for the ack (10 min
    timeout), stop after 3 rejections, and don't stack duplicate remove messages.
  - Also polished: stat tiles, the Auto-hide picker and onboarding copy. Screenshots added.
- **Bundle ID (0f9f53d):** a single `NEPTUNE_BUNDLE_ID` build setting drives both targets.
- **Tests (0903f63):** 17 new integrity, validation, compatibility and privacy tests. 24/24 pass.
- **Icons (6d0dad7):** an original planet-and-ring icon for both platforms, rendered by
  `scripts/render_icon.swift`.
- **Design system and redesign (c661667):**
  - Tokens and components.
  - iPhone: library grid, folders, search and sort; document detail with a glass send bar; Watch
    sync screen; Settings; three-page onboarding; App Lock; privacy shield.
  - Watch: list, viewer and settings.
- **Project modernisation (aedce6a):** converted to folder-synchronized groups; fixed the icon
  catalog warning.
- **Import (a5a9f2d):** imported the existing `Neptune-Xcode.zip` project unchanged. It compiled
  against the real SDKs on the first build.
- **Repository (dd04be0):** private GitHub repository created.
- **Environment:**
  - macOS 27.0.1, Xcode 27.2, Swift 6.4.2, iOS/watchOS 27.2 SDKs.
  - The iOS 27.2 simulator runtime is installed. The watchOS runtime download is limited by free
    disk space (about 7 GB).

## Environment facts

- PDFKit is not in the watchOS SDK. The iPhone renders the pages and the Watch only decodes JPEG tiles.
- Deployment targets: **iOS 17.0 / watchOS 10.0**, built with the 27.2 SDKs. Liquid Glass is
  gated at 26.0.
- No third-party dependencies and no project generator. `Neptune.xcodeproj` is committed directly.


## 2026-12-03 — Phase 2 stabilization

- Matched the private remote to the handoff commit and verified the baseline in a fresh clone.
- Added safe recovery for interrupted writes and corrupt metadata.
- Added resolution-aware Watch tile decoding, a 4 MiB cache and debounced reading position saves.
- Persisted retry limits across launches and made Watch acknowledgements follow durable state changes.
- Added rotated, cropped and long PDF regression coverage and strengthened the iPhone privacy shield.
- Installed the watchOS 27.2 simulator runtime. See TESTING.md for verification scope.
- Verified the revised empty Watch library on 42 mm and 49 mm simulators and captured screenshots.

## Release candidate delivery

- Added bilingual installation, troubleshooting, changelog and release checklist documentation.
- Updated original-format imports, deletion recovery, startup cleanup and reader controls.
- Added three focused regression tests and Watch reader screenshots from synthetic fixtures.
