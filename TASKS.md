# Tasks

Prioritized backlog for phase 2. P0 means the task blocks a trustworthy release. Items marked
"(review)" come from the independent code review on 2026-12-03; HANDOFF.md has the details.

## Before device or TestFlight delivery

- [ ] Run the paired-device checklist in TESTING.md, including memory and energy in Instruments.
- [ ] Verify Face ID, system picker coverage and accessibility on hardware.
- [ ] Exercise transport interruptions, reconnect, cancel, removal and relaunch with real WatchConnectivity.
- [ ] Review dense documents that can hit the archive size limit before the page limit.
- [ ] Add end-to-end UI test coverage and review Swift 6 language mode separately.

## P2: product and polish

- [ ] **Watch simulator screenshots.** Review viewer, privacy clock and settings on additional screen sizes.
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
