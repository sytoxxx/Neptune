# Neptune

**Your information. Within reach.**

Neptune is a native iPhone app with a companion Apple Watch app. You import a PDF or image on
the iPhone, Neptune renders each page into watch-sized tiles, and the Watch stores them for
offline reading with Digital Crown zoom and privacy gestures. There is no account, no server, no
analytics and no third-party dependency.

> **Status (2026-12-03):** See [TESTING.md](TESTING.md) for build, test and simulator results.
> Physical-device verification is pending.
> Read [HANDOFF.md](HANDOFF.md) before changing anything.

## Requirements

| | |
|---|---|
| Xcode | 26 or newer (built and tested with Xcode 27.2, Swift 6.4.2, iOS/watchOS 27.2 SDKs) |
| Deployment targets | iOS 17.0, watchOS 10.0 |
| Swift language mode | 5 (see [TASKS.md](TASKS.md) for the Swift 6 migration) |
| Apple account | **None** for simulator builds. Physical devices need a (free) Personal Team or a paid team. |
| Dependencies | None. Apple frameworks only. |

## Build from a fresh clone

```bash
git clone https://github.com/sytoxxx/Neptune.git
cd Neptune
open Neptune.xcodeproj
```

Accept the private repository invitation and authenticate Git with an account that has access.
In Xcode choose the **Neptune** scheme and any iPhone simulator, then Run. The Watch app is
embedded in the iPhone app; use the **Neptune Watch** scheme with a paired Watch simulator to run
it directly.

Command line (no signing, no Apple account):

```bash
xcodebuild -project Neptune.xcodeproj -scheme Neptune -destination "generic/platform=iOS Simulator" CODE_SIGNING_ALLOWED=NO build
```

```bash
xcodebuild -project Neptune.xcodeproj -scheme "Neptune Watch" -destination "generic/platform=watchOS Simulator" CODE_SIGNING_ALLOWED=NO build
```

```bash
swift test
```

`swift test` runs the portable core (models, archive format, storage, gesture detector) on macOS
through `Package.swift`. It is a test harness, not a dependency of the app.

## Running on your own devices

1. Pick a bundle identifier you own, e.g. `com.yourname.neptune`.
2. Project navigator → **Neptune** project (not a target) → Build Settings → search
   `NEPTUNE_BUNDLE_ID` → set it once. Both targets derive from it:
   - iPhone app: `$(NEPTUNE_BUNDLE_ID)`
   - Watch app: `$(NEPTUNE_BUNDLE_ID).watchkitapp`
   - `WKCompanionAppBundleIdentifier`: `$(NEPTUNE_BUNDLE_ID)`
3. Add your Apple Account in Xcode → Settings → Accounts. In **both** targets → Signing & Capabilities → choose your Team. Automatic signing is on.
4. Run the **Neptune** scheme on the iPhone. Install the Watch app from the iPhone's Watch app if
   it does not appear automatically. Enable Developer Mode on both devices when asked.

No capabilities or entitlements beyond the defaults are required (no iCloud, no App Groups, no
background modes, no photo-library permission — the system PhotosPicker is used).

### Personal Team (free account) limitations

- Apps expire after 7 days and must be reinstalled from Xcode.
- At most 3 registered devices, 3 apps per device and 10 App IDs. Device and App ID registrations expire after 7 days.
- No TestFlight or App Store distribution.
- See [Apple Developer account overview](https://developer.apple.com/help/account/basics/about-your-developer-account) for Apple’s limits.

Never commit your Team ID or signing changes you do not want shared. Local overrides belong in an
untracked `LocalOverrides.xcconfig` (already in `.gitignore`).

## Repository layout

| Path | Contents |
|---|---|
| `Neptune.xcodeproj` | Project with shared schemes **Neptune** and **Neptune Watch** (folder-synchronized groups) |
| `Shared/` | Compiled into both apps: models, archive format, storage, WatchConnectivity |
| `Shared/DesignSystem/` | Design tokens and reusable SwiftUI components |
| `iOS/` | iPhone app: library, renderer, app lock, views |
| `Watch/` | Watch app: library, tiled viewer, motion privacy |
| `Tests/` | Portable XCTest suite run by `swift test` |
| `scripts/render_icon.swift` | Regenerates both app icons (`swift scripts/render_icon.swift`) |
| `docs/history/` | The imported project's original README and Linux test log |

## Documentation

| File | Purpose |
|---|---|
| [HANDOFF.md](HANDOFF.md) | Current state, verified results, what to do next — **start here** |
| [SPECIFICATION.md](SPECIFICATION.md) | Product requirements (reconstructed) |
| [ARCHITECTURE.md](ARCHITECTURE.md) | Modules, data flow, transfer protocol |
| [DESIGN-SYSTEM.md](DESIGN-SYSTEM.md) | Colors, type, spacing, components, Liquid Glass rules |
| [TESTING.md](TESTING.md) | Test commands, results, physical-device checklist |
| [TASKS.md](TASKS.md) | Prioritized backlog |
| [PROGRESS.md](PROGRESS.md) | Dated log of milestones |
| [AGENTS.md](AGENTS.md) / [CLAUDE.md](CLAUDE.md) | Rules for coding agents |

## Collaborators

The repository is **private** and must stay private unless the owner explicitly decides
otherwise. To invite a collaborator with write access:

```bash
gh api -X PUT repos/sytoxxx/Neptune/collaborators/THEIR_GITHUB_USERNAME -f permission=push
```

Or on GitHub: repository → Settings → Collaborators → Add people.
