# Neptune
**Your information. Within reach.**

Native SwiftUI iPhone and Apple Watch companion application. No servers, accounts, analytics, third-party packages or internet requirement for local viewing.

## Build and installation

Requirements: Mac with Xcode 16 or newer (use the current App Store-accepted Xcode version for distribution), iOS 17+, watchOS 10+, compatible paired physical devices for transfer and motion testing. The included project is a single-target watchOS app embedded in the iOS app, not an old WatchKit extension.

1. Unzip the complete folder and open `Neptune.xcodeproj` in Xcode.
2. In both targets, select your Apple developer Team under Signing & Capabilities. Change `com.example.neptune` to your own unique bundle identifier and the watch identifier to that exact identifier plus `.watchkitapp`. Also update the Watch target's `WKCompanionAppBundleIdentifier` in Build Settings to match the iPhone ID. The identifiers in the source are examples, not registered IDs. Automatic signing is enabled. No iCloud entitlement is needed for document-picker access, nor is a photo-library permission required for the system PhotosPicker. No special WatchConnectivity entitlement is needed.
3. Select the **Neptune** scheme and the connected iPhone. Build/Run (Cmd+R). Make sure the paired Watch has Developer Mode enabled where required and install the companion through the Watch app if necessary. Select **Neptune Watch** and the paired Watch destination to debug the watch app.
4. Open both apps. Finish onboarding. On the iPhone tap +, import a document, long-press its row and select Send to Watch (or use the preview's Send button). The Watch tab reports progress and confirmed inventory. Transfers may be delayed by watchOS.
5. On the watch, tap a document; rotate the Digital Crown to zoom, drag to pan, double-tap to zoom, single-tap to toggle controls. Tap the arrows for page navigation. The lock button hides the document; resume requires an explicit tap. Brightness and contrast affect the rendered content only, not hardware display brightness.
6. Configure privacy under Settings. Shake detection requires two distinct acceleration/rotation peaks; rotation uses gravity relative to the initial viewing orientation. A lifecycle transition always hides content. The wrist-down option also latches privacy on Always On luminance reduction. The document is never drawn in a non-active or reduced-luminance scene.

### Commands (macOS)

```sh
xcodebuild -list -project Neptune.xcodeproj
xcodebuild -project Neptune.xcodeproj -scheme Neptune -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Neptune.xcodeproj -scheme 'Neptune Watch' -destination 'generic/platform=watchOS' CODE_SIGNING_ALLOWED=NO build
swift test
```

For TestFlight, first complete physical-device validation below. Then choose the iOS scheme, a generic iOS device, Product > Archive, Validate App, and Distribute App through App Store Connect. Register the identifiers and create the app record in your own developer account. This archive is source code, not a signed IPA or a TestFlight upload.

## Architecture

- `Shared/Models.swift`: value models, page geometry, configurable motion detector.
- `Shared/Archive.swift`: bounded, versioned binary package; manifest and canonical JPEG tiles, CRC32 integrity per record, exact-length and trailing-data validation; no archive-controlled file paths. CRC is corruption detection, not a cryptographic signature.
- `Shared/Storage.swift`: local Application Support storage, excluded from backup; Apple file protection after first unlock (not an additional password vault). Both devices use their own sandbox.
- `Shared/Connectivity.swift`: WatchConnectivity background file queue, progress polling, receiver staging, durable user-info messages.
- `iOS/Renderer.swift`: Core Graphics PDF rasterization (crop box/rotation), ImageIO image downsampling and EXIF orientation, 512px tile generation; bounded 1800×2400 page render and high-quality JPEG output.
- `iOS/Library.swift`: MVVM library, originals, folder/order persistence, pending sends, acknowledgment and retries, Watch inventory and revisioned removal.
- `iOS/NeptuneApp.swift`: library, PDFKit native preview, file and photo pickers, onboarding, Watch management and settings.
- `Watch/WatchLibrary.swift`: validates archive and tile dimensions, stages before replacing local document, prevents stale transfers from restoring deleted revisions, stores last reading position.
- `Watch/Motion.swift`: Core Motion foreground-only sampling and privacy controller, inactivity timer, optional haptics.
- `Watch/NeptuneWatchApp.swift`: visible-tile decoding, page navigation, zoom/pan, in-app clock, local settings.
- `Tests/`: portable XCTest suite via Swift Package Manager. Both Xcode app targets compile shared sources directly. The package is for testing the portable core, not a third-party dependency.

## Decisions and platform limitations

- PDF content is rasterized rather than rendering PDFs natively on watchOS. Limits: 200 pages, 150 MiB per imported file/transfer archive, 1800×2400 maximum rendered page, zoom up to 8×. Large or intricate diagrams can lose detail; password-protected PDFs are rejected. Photos imported from the photo picker are converted to JPEG. Folder support is one level deep. Document deletion from the iPhone does not automatically delete the independent Watch copy; use the Watch tab to remove it. Rename/move changes are propagated to Watch when explicitly sent again. Watch privacy changes are local; iPhone settings pushed to Watch replace local preferences.
- The in-app clock is not a replacement for the watch face. watchOS can suspend/terminate the app or display its own UI; this cannot be overridden. Motion detection is best effort, requires available sensors and foreground execution, and needs calibration on real devices. No special background mode is requested. The viewer respects system-controlled safe areas; brightness is a software image effect.
- At-rest file protection uses completeUntilFirstUserAuthentication to permit queued transfer handling while locked after initial unlock. This is not equivalent to biometric access control or protection against an unlocked-device user. For stricter protection a separate product/security design and device testing would be needed. No telemetry is included. Files are excluded from device backups; deleting the app can remove local documents.
- A transfer is considered confirmed after the receiving app acknowledges its stored revision. The retry policy requeues unconfirmed files on activation and periodic foreground timer ticks; watchOS controls actual delivery. WatchConnectivity is not a realtime protocol. Pairing changes and background termination during file staging still require device verification. A pending package is retained for retries; older unreferenced packages are cleaned during sync.
- Branding includes an opaque 1024×1024 Neptune icon and native dark UI. This delivery does not include App Store screenshots or marketing metadata. App name and trademark availability have not been checked.

## Validation performed in the supplied environment

The environment is Linux with Swift 6.2.1, not macOS. All Swift source files were parsed with `swiftc -frontend -parse`, the OpenStep project was linted with `plutil`, and the portable XCTest suite was executed: **7 tests passed**. See `TEST-RESULTS.txt`. Parsing is not Apple SDK type-checking or linking. Xcode project loading, SDK availability checks by actual compilation, simulator UI, signing, install, rendering fidelity, WatchConnectivity and sensors were not run. This is an implementation intended for further development/testing, not a verified production release.

### Required physical-device acceptance tests (not yet executed)

| Workflow | Acceptance criterion |
|---|---|
| Build both targets | No compiler or linker errors, correct companion embedding, asset catalogs and privacy manifests validate. |
| Files/iCloud import | PDF, PNG, JPG, JPEG including Files-provider access and cancellation. |
| Photo import | Local and cloud-backed photos, orientation and large photo memory behavior. |
| Library | Create/move/rename/reorder/delete, restart, verify persistence. |
| PDF | Multiple pages, rotated/cropped pages, text quality, large page limits, corrupt/password protected files. |
| Transfer | Paired device transfer, progress, airplane mode interruption, reconnect, acknowledgment, app relaunch. |
| Revisions | Re-send renamed document, delete during pending delivery, stale/out-of-order operations, watch replacement. |
| Offline | Disable Wi-Fi/cellular after transfer and reopen stored documents. |
| Watch display | 40/41/42/44/45/46/49mm where available, crown focus, pan and double-tap, page controls, position restoration. |
| Privacy | Deliberate shake/rotation, normal walking, wrist down, Always On, app switching, lock, background, settings changes, no stale content exposed. |
| Performance | Instruments allocations/energy, long documents, storage pressure, cancellation and repeated opening. |
| Distribution | App Store Connect validation, privacy questionnaire, accessibility, device passcode/backup checks and review compliance. |

## Apple API reference

- WatchConnectivity file transfer: https://developer.apple.com/documentation/watchconnectivity/wcsession/transferfile(_:metadata:)
- Received file lifetime: https://developer.apple.com/documentation/watchconnectivity/wcsessionfile/fileurl
- Always On: https://developer.apple.com/documentation/watchos-apps/designing-your-app-for-the-always-on-state
- Core Motion: https://developer.apple.com/documentation/coremotion/cmmotionmanager
- Watch project setup: https://developer.apple.com/documentation/watchos-apps/setting-up-a-watchos-project
- Core Graphics PDFs: https://developer.apple.com/documentation/coregraphics/cgpdfdocument
- Privacy manifest: https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype
