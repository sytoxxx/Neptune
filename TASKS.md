# Tasks

Prioritized backlog for phase 2. P0 means the task blocks a trustworthy release. Items marked
"(review)" come from the independent code review on 2026-12-03; HANDOFF.md has the details.

## P0: correctness and verification

- [ ] **Physical-device pass.** Run the full checklist in TESTING.md on a real iPhone and Apple Watch.
      Nothing has been verified on hardware yet.
- [ ] **Rotated PDF pages.** Verify `Renderer.fit` on pages with /Rotate 90, 180 and 270 and with
      cropped pages. It is only pixel-tested at 0°. Add a test PDF fixture.
- [ ] **Watch tile decoding memory (review).** `TileImage` decodes full 512 px tiles even at 1×
      zoom, which can reach about 20 MB per page. Switch to `CGImageSourceCreateThumbnailAtIndex`
      with `maxPixelSize` set to on-screen size × scale, rounded to a few steps, and add a small
      `NSCache`. Measure with Instruments.
- [ ] **Corrupt state must not wipe the library (review).** `Storage.load` falls back to empty when
      decoding fails, and the next `save` then overwrites `library.json`/`watch.json`.
      - Move unreadable files aside and stop saving.
      - Add a custom `init(from:)` with `decodeIfPresent` to `LibraryState`, `WatchState` and
        `PrivacySettings` so new fields don't break old files.
- [ ] **Throttle Crown persistence (review).** Every 0.1 zoom step writes `watch.json`. Keep the
      position local in the viewer and save it on disappear, on page change, on hide, or after a
      debounce.

## P1: robustness

- [ ] **App Lock coverage (review).**
      - Alerts, sheets and pickers show on top of the lock overlay, and VoiceOver can reach the
        content behind it. Fix with `.accessibilityHidden(lock.isLocked)` and by dismissing
        presented views when locking, or use a separate lock window.
      - Prompt automatically only once per foreground.
- [ ] **Sweep temporary folders at launch (review).** Remove `stage-*` folders on the Watch and
      render temp folders on the iPhone.
- [ ] **Benign stale-revision races (review).** On the Watch, they should not surface an error alert.
- [ ] **Replace the `busy` Bool with a counter or task set.** Imports and sends can overlap. The
      flush clean-up is now time-guarded, but state should be accurate too.
- [ ] **Persist `deliveredAt` and `rejections`.** They are in memory today, so a relaunch re-sends
      once.
- [ ] **XCTest bundle target for iOS-only code.** Cover `Renderer` with fixture PDFs and the
      `Library` ack/retry state machine (mock `Connectivity` behind a protocol).
- [ ] **Swift 6 language mode (review).**
      - Make `Connectivity` `@MainActor` with `nonisolated` delegate methods.
      - Type the callbacks `@MainActor`.
      - Use `MainActor.assumeIsolated` in the motion handler.
      - Then set `SWIFT_VERSION = 6`.
- [ ] **Archive size vs. page limit.** 150 MiB may cut dense PDFs at about 75–100 pages. Consider
      lower JPEG quality for large documents or splitting packages.

## P2: product and polish

- [ ] **Watch simulator screenshots.** Install the watchOS runtime: free about 10 GB, then run
      `xcodebuild -downloadPlatform watchOS`. Review the list, viewer, privacy clock and settings
      on 41/45/49 mm.
- [ ] **UI tests (XCUITest).** Onboarding, empty library, and the import flow with a bundled
      fixture.
- [ ] **Backup exclusion of originals (review).** Decide whether to keep it; if so, say so clearly
      in the app (Settings already mentions it).
- [ ] **Localization.** Extract strings into a String Catalog.
- [ ] **App Store preparation.**
      - Real bundle ID.
      - Privacy nutrition label (no data collected).
      - Screenshots.
      - Check trademark and name availability.
- [ ] **Nested folders and widgets/complications.** Only if the specification asks for them.
