# CLAUDE.md

Project rules live in **[AGENTS.md](AGENTS.md)**: they apply to Claude unchanged. Current state:
**[HANDOFF.md](HANDOFF.md)**.

Quick reference:
- Build: `xcodebuild -project Neptune.xcodeproj -scheme Neptune -destination "generic/platform=iOS Simulator" CODE_SIGNING_ALLOWED=NO build`
- Watch: same with `-scheme "Neptune Watch" -destination "generic/platform=watchOS Simulator"`
- Tests: `swift test`
- Architecture: SwiftUI + ObservableObject view models, Apple frameworks only, Swift 5 mode,
  iOS 17 / watchOS 10 minimum, folder-synchronized Xcode groups.
- Design: tokens in `Shared/DesignSystem/`; see DESIGN-SYSTEM.md.
- Liquid Glass: iOS/watchOS 26 only, gated in `GlassModifier`; `.ultraThinMaterial` fallback.
