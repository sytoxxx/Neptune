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

## Results as of 2026-12-03 (Xcode 27.2, macOS 27.0.1)

| Check | Result |
|---|---|
| `swift test` | **24 tests, 0 failures**: 7 in CoreTests, 17 in IntegrityTests |
| iOS scheme build (includes the embedded Watch app) | **Succeeded, 0 warnings** (the only output is appintents processor noise) |
| Watch scheme build | **Succeeded** (see HANDOFF for the latest run) |
| Built Info.plists | `com.example.neptune` / `com.example.neptune.watchkitapp` / matching `WKCompanionAppBundleIdentifier` |
| iPhone 17 simulator (iOS 27.2) | App launches. Onboarding, empty Library, Watch tab ("No Apple Watch paired") and Settings checked visually. Screenshots are in `docs/screenshots/` |
| Renderer fit transform | Standalone pixel test: a 612×792 pt page fills an 1800×2470 canvas with correct orientation |
| Watch simulator | **Not run.** The watchOS runtime is not installed because of disk space |

### What the unit tests cover (`Tests/`)

- **Archive integrity:**
  - Rejects: a flipped byte (and leaves no partial directory), trailing data, a non-JPEG tile, wrong
    magic, and an existing output directory.
  - The round trip writes `manifest.json`.
- **Validation:**
  - The revision must be > 0.
  - Pages are limited to ≤ 200, with a maximum page size and name length.
  - Tile-name order is checked.
  - Settings ranges are checked, including NaN.
- **Persistence compatibility:** `Document` decodes without `importedAt`, and `importedAt` survives
  a round trip.
- **Privacy state:** shake is ignored when disabled, the cooldown works, and the rotation resets when
  the wrist returns.
- **Original CoreTests:** archive round trip, geometry, and gesture detection.

### Not covered by automated tests (needs work)

- The `Library` ack/retry state machine.
- The renderer, and anything else that needs the iOS SDK. Add an XCTest bundle target for these
  (see TASKS.md).
- UI tests.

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
