# Agent rules (Codex, Claude and any other coding agent)

Read **HANDOFF.md** first, then ARCHITECTURE.md and DESIGN-SYSTEM.md.

## Non-negotiable
- Repository stays **private**. Never change visibility.
- Never commit credentials, signing certificates, provisioning profiles, Team IDs, `.env` files,
  personal documents or test documents with personal data.
- Never invent APIs. Check the SDK (`xcrun --sdk iphoneos --show-sdk-path`, swiftinterface files)
  when unsure.
- Never simulate successful transfers or present unimplemented features as working.
- Never claim physical-device verification without real hardware testing; record device, OS and date.
- Keep `main` buildable: run both builds and `swift test` before every push.

## Build / test (must pass before commit)
```bash
swift test
xcodebuild -project Neptune.xcodeproj -scheme Neptune -destination "generic/platform=iOS Simulator" CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Neptune.xcodeproj -scheme "Neptune Watch" -destination "generic/platform=watchOS Simulator" CODE_SIGNING_ALLOWED=NO build
```
Target: 0 errors, 0 warnings.

## Conventions
- iOS 17 / watchOS 10 minimum. Newer APIs behind `#available(iOS 26.0, watchOS 26.0, *)` inside a
  modifier/helper; no `.if` view-modifier idiom.
- Colors, spacing, radii, fonts and motion only from `Shared/DesignSystem/Tokens.swift`.
  Reusable UI goes into `Components.swift`.
- All animation through `NeptuneMotion.adaptive(reduceMotion, …)`.
- Every interactive element has an accessibility label; icon-only buttons too.
- New source files: just put them in `Shared/`, `iOS/` or `Watch/` (folder-synchronized groups).
  Portable logic → `Shared/` and add it to `Package.swift` `sources` with a test.
- Persisted models: add new fields as optionals (or custom `init(from:)`), and add a decoding
  compatibility test.
- Transfer protocol changes must stay backward compatible with the message table in ARCHITECTURE.md
  or bump the archive magic.
- No third-party dependencies without a written reason in ARCHITECTURE.md.
- Commits: one milestone per commit, imperative subject, push after each milestone.
- Update PROGRESS.md, TASKS.md and HANDOFF.md when state changes.
