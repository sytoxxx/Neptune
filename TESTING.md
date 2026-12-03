# Testing

## Commands

All commands run from the repository root. None of them needs signing or an Apple account.

```bash
swift test
```

```bash
xcodebuild -project Neptune.xcodeproj -scheme Neptune -destination "generic/platform=iOS Simulator" CODE_SIGNING_ALLOWED=NO build
```

```bash
xcodebuild -project Neptune.xcodeproj -scheme "Neptune Watch" -destination "generic/platform=watchOS Simulator" CODE_SIGNING_ALLOWED=NO build
```

To run the app on a simulator, use Xcode → scheme **Neptune** → an iPhone simulator → Run.

## Results on December 3, 2026

Xcode 27.2 and iOS/watchOS 27.2 simulator SDKs.

| Check | Result |
|---|---|
| Baseline from a fresh private clone | Both simulator targets built. The baseline Swift package passed 24 tests in the existing checkout. |
| Stabilization build | Both simulator schemes built with signing disabled. AppIntents metadata extraction can emit an informational build warning when Xcode performs a fresh link. |
| Swift package | 38 tests, 0 failures. Coverage includes metadata recovery, archive integrity, persistent transfer retries, Watch revision ordering, image resolution and cache limits, and PDF rendering. |
| PDF rendering | The app renderer produced tiled archives for unrotated and rotated pages, offset crop boxes and a 200-page synthetic document. Malformed and over-limit fixtures were rejected. |
| iPhone 17, iOS 27.2 | Phase 1 screenshots cover onboarding, empty library, Watch tab and settings. Phase 2 opened the Files picker. The synthetic PDF was unavailable in the picker during that attempt. |
| watchOS 27.2 | Series 12 (42 mm) and Ultra 4 (49 mm) launched and the empty library was reviewed on both. Screenshots are in `docs/screenshots/`. End-to-end transfer still requires paired hardware. |

## Release candidate verification on December 3, 2026

Xcode 27.2 with iOS and watchOS 27.2 SDKs. Both unsigned simulator builds succeeded and all 41 Swift package tests passed. Xcode may report skipped AppIntents metadata extraction during a fresh build. New regression coverage verifies PNG and JPEG rendering, rejection of mismatched image payloads, recovery after deletion, and launch cleanup that preserves originals and metadata.

An isolated iPhone 17 simulator test host ran the production library code on iOS 27.2. All 18 scenario assertions passed, covering PDF, PNG and JPEG ingestion, preservation of original PNG photo bytes, corrupt PDF and unsupported file rejection, rename, folder organization, a valid pending Watch archive, process restart, and deletion. The host sent no simulated delivery acknowledgement. Reproduce the checks with `scripts/qa/RunLibrarySimulatorQA.zsh <booted-iPhone-simulator-UUID>`. The System Photos and Files picker flows are separate checks.

On watchOS 27.2 the Series 12 (42 mm) opened a two-page synthetic document without a connected companion. Page navigation, double-tap zoom, pan, simulated Crown rotation, brightness and contrast, and manual hide and resume were exercised. After termination and relaunch, the reader restored page 2 and its framing. The Ultra 4 (49 mm) displayed the fixture and privacy layout. The [fixture setup](docs/WATCH-SIMULATOR-QA.md) seeds simulator-local documents and sends no transfer messages.

## Simulator limits

WatchConnectivity file transfer between paired simulators is unreliable, and Core Motion has no
real sensors there. Face ID can only be simulated through Features → Face ID. None of these replaces
testing on devices.

## Physical-device acceptance checklist (NOT YET EXECUTED)

Nothing below has been run on hardware. Record the device model, OS version, date and result for
each row when you do.

| Area | Acceptance criterion |
|---|---|
| Install | Personal Team signing. The Watch app installs from the iPhone. Both launch. |
| Files import | PDF, PNG, JPG and JPEG from On My iPhone and iCloud Drive. Cancelling the picker works. Files over 150 MiB and over 200 pages are refused. |
| Photos import | Local and iCloud-only photos. EXIF orientation is correct. A large photo does not hit a memory spike. |
| Library | Create, rename and delete folders. Move, rename, reorder, search, sort and delete documents. Everything persists after a relaunch. |
| PDF fidelity | Multi-page PDFs and pages rotated 90/180/270 (**the new fit transform is untested on rotated pages**). Cropped pages, small text readable at 8×, encrypted and corrupt PDFs refused. |
| Transfer | Progress, then "Awaiting confirmation", then "On Watch" after the ack. Airplane-mode interruption, reconnect, app relaunch mid-transfer, Watch app not running. |
| Retry policy | No re-queue while waiting for an ack. Rejected three times leads to a stop. The user can resend. |
| Revisions | Resend after rename. Delete while pending (the send is cancelled). Remove from the Watch, then resend. |
| Offline | After transfer, disable the radios and reopen documents on the Watch. |
| Watch display | 41/42/45/46/49 mm. Crown zoom, pan, double-tap, page buttons, position restore, brightness and contrast. |
| Privacy | Deliberate shake and turn-away trigger; walking does not. Wrist down / Always On hides the document. Inactivity timeout, haptic, explicit resume. No stale content after backgrounding. |
| App Lock | Enable (authenticates first), lock on background, cancel, passcode fallback, App Switcher shield. |
| Performance | Instruments: Watch memory with 20-tile pages at 1× zoom (see TASKS). Energy while the viewer is open. Long documents. |
| Accessibility | VoiceOver on every screen, viewer next/previous actions, Dynamic Type XXL, Reduce Motion. |
