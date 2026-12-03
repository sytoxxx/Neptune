# Neptune

<img src="iOS/Assets.xcassets/AppIcon.appiconset/Icon.png" alt="Neptune app icon" width="104">

**Your information. Within reach.**

Neptune puts documents from your iPhone on your Apple Watch for offline reading. Import a PDF or image, preview it on iPhone, and send a tiled copy to the Watch. Watch delivery is confirmed after the companion app stores the document and acknowledges it.

[Install in English](INSTALLATION.md) · [Installation auf Deutsch](INSTALLATION-DE.md) · [Troubleshooting](TROUBLESHOOTING.md) · [Changelog](CHANGELOG.md)

## App screenshots

| iPhone library | Watch library, 42 mm | Watch library, 49 mm |
| :---: | :---: | :---: |
| <img src="docs/screenshots/iphone-library-empty.jpg" width="190" alt="Neptune iPhone library"> | <img src="docs/screenshots/watch-series12-42mm-library.png" width="155" alt="Neptune empty library on Apple Watch Series 12 simulator"> | <img src="docs/screenshots/watch-ultra4-49mm-library.png" width="165" alt="Neptune empty library on Apple Watch Ultra 4 simulator"> |

Captured in the iOS 27.2 and watchOS 27.2 simulators. See [verification](TESTING.md) for what was exercised.

[Watch reader on 42 mm](docs/screenshots/watch-series12-42mm-reader.png) · [Watch reader on 49 mm](docs/screenshots/watch-ultra4-49mm-reader.png) · [Watch privacy screen on 42 mm](docs/screenshots/watch-series12-42mm-privacy.png)

## Features

- Import PDFs and images from Files or Photos. Organize originals in one-level folders, search, rename and preview.
- Prepare documents for Watch viewing with size and format checks. Monitor delivery and removal in the iPhone Watch tab.
- Read stored Watch documents without an internet connection. Zoom with the Digital Crown, pan, turn pages and resume from a saved reading position.
- Use the optional iPhone App Lock and Watch privacy settings for controls such as inactivity and wrist motion.

## Install from source

The repository is public, so anyone can clone or download the source without an invitation. Xcode 27.2 is the verified toolchain, and [Apple's compatibility table](https://developer.apple.com/xcode/system-requirements) lists compatible macOS versions. Neptune deploys to iOS 17 and watchOS 10 or later on compatible devices. Physical installation uses your own Apple signing team and a Watch paired to the iPhone.

After accepting the invitation and authenticating Git, open Terminal and run:

```bash
git clone https://github.com/sytoxxx/Neptune.git
cd Neptune
open Neptune.xcodeproj
```

Choose **Neptune** with an iPhone simulator and select **Product → Run**. Choose **Neptune Watch** for a Watch simulator. For signing, device pairing, app updates and GitHub Desktop or ZIP downloads, follow the [English](INSTALLATION.md) or [German](INSTALLATION-DE.md) guide.

## Build and test

Run from the repository root. Simulator builds use the two shared schemes with signing disabled. SwiftPM exercises the shared logic and renderer on macOS.

```bash
swift test
xcodebuild -project Neptune.xcodeproj -scheme Neptune -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Neptune.xcodeproj -scheme 'Neptune Watch' -destination 'generic/platform=watchOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

## How it works

The iPhone renders pages as JPEG tiles and builds a versioned archive with integrity checks. WatchConnectivity carries the archive. The Watch stages and checks the contents, writes its local library state, then acknowledges the stored revision. It uses a bounded tile cache and decodes at a resolution suited to the viewer. See [architecture](ARCHITECTURE.md) and [design system](DESIGN-SYSTEM.md).

## Privacy and limitations

Neptune has no service accounts, analytics or backend. Application files use platform file protection and are excluded from system backups. Keep important originals somewhere you back up. Local deletion on iPhone preserves the copy stored on Watch. Remove Watch copies from the Watch library or the iPhone Watch tab.

watchOS schedules file delivery. A paired iPhone and Watch are required to validate real delivery, reconnects, motion and wrist triggers, device signing, biometrics and performance. A document can also exceed the transfer archive size limit before reaching the page limit. See [verification and hardware checklist](TESTING.md) and [known work](TASKS.md).

## Development and releases

- [Agent rules](AGENTS.md), [Claude instructions](CLAUDE.md) and [handoff](HANDOFF.md)
- [Product specification](SPECIFICATION.md), [architecture](ARCHITECTURE.md) and [design system](DESIGN-SYSTEM.md)
- [Test results](TESTING.md), [task list](TASKS.md) and [progress](PROGRESS.md)
- [Changelog](CHANGELOG.md) and [release checklist](RELEASE-CHECKLIST.md)

The repository is public. Anyone can inspect the source, clone the project and follow the installation guides. A public source release is not the same as an App Store distribution.
