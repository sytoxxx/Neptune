# Design System

All tokens live in `Shared/DesignSystem/Tokens.swift`; all reusable views in
`Shared/DesignSystem/Components.swift`. Both apps use them. **Do not hard-code colors, radii or
spacing in views** — add a token instead.

## Principles
1. OLED black first; depth comes from deep navy surfaces and hairlines, not shadows or gradients.
2. One accent (ocean blue) for action; violet only as a subtle secondary note (icon moon, gradients
   inside the mark).
3. Content first: documents render on white; chrome stays out of the way (glass controls on Watch).
4. Restrained motion: springs for state change, nothing decorative; all animation goes through
   `NeptuneMotion.adaptive` so Reduce Motion disables it.
5. Honest status: every transfer state has a distinct label and tint.

## Color — `NeptuneColor`

| Token | Hex | Use |
|---|---|---|
| `abyss` | #000000 | Root background (OLED) |
| `deep` | #050913 | Watch container background |
| `surface` | #0B1328 | Cards, list rows |
| `surfaceRaised` | #131D3A | Inactive indicators, raised cards |
| `hairline` | white 8 % | Card borders, dividers |
| `ocean` | #3B8CFF | Primary action, tint, selection |
| `oceanSoft` | #8ABEFF | Icons on dark, secondary accent |
| `violet` | #8B6DFF | Subtle secondary accent |
| `textPrimary` | #F2F5FC | Titles, body |
| `textSecondary` | #8F9AB5 | Supporting text |
| `textTertiary` | #5A6480 | De-emphasized glyphs |
| `success` | #3AD5A8 | On Watch / ready |
| `warning` | #FFB84D | Attention (not paired, retrying) |
| `danger` | #FF5C70 | Rejected, destructive |

`NeptuneBackground` (iOS) = black + a single top radial #0D1B3D glow. That is the only gradient
behind content.

## Type — `NeptuneFont`
- System San Francisco for everything; Dynamic Type text styles (`.largeTitle`, `.headline`, `.body`, …).
- `NeptuneFont.eyebrow`: expanded width, semibold, 11 pt (10 pt Watch), uppercase via `Eyebrow`.
- `NeptuneFont.display(_:)`: rounded, light, monospaced digits — clocks and big numbers.

## Spacing — `Space` (4-pt grid)
`xxs 4 · xs 8 · sm 12 · md 16 · lg 24 · xl 32 · xxl 48`

## Radius — `Radius` (continuous corners)
`sm 10 · md 14 · lg 20 · xl 28`

## Motion — `NeptuneMotion`
- `standard`: spring(response 0.42, damping 0.88)
- `quick`: easeOut 0.18
- `adaptive(reduceMotion, _:)` → `nil` when Reduce Motion is on. Always use this.

## Components
| Component | Notes |
|---|---|
| `NeptuneMark(size:)` | Planet + ring logo drawn in SwiftUI; used in onboarding, empty states, privacy clock |
| `Eyebrow(text:color:)` | Small uppercase section label |
| `.neptuneSurface(radius:raised:)` | Navy card with hairline |
| `.neptuneGlass(cornerRadius:tint:interactive:)` / `.neptuneGlassCapsule` | Liquid Glass on iOS/watchOS 26, `.ultraThinMaterial` fallback |
| `PrimaryButtonStyle` / `SecondaryButtonStyle` | Solid ocean capsule / tinted capsule |
| `StatusPill`, `ProgressRing` | Transfer state and progress |
| `EmptyStateView` | Icon (or mark), title, message, optional action |

## Liquid Glass rules
- APIs verified in the SDK: `glassEffect`, `Glass`, `GlassEffectContainer`, `.glass` button style —
  all iOS 26.0 / watchOS 26.0. Gate them with `#available(iOS 26.0, watchOS 26.0, *)` **inside** the
  modifier (see `GlassModifier`), never with a custom `.if` view extension.
- Use glass only for floating controls (send bar, busy bar, Watch viewer buttons, page counter),
  never for content cards.

## App icon
`scripts/render_icon.swift` renders both 1024×1024 opaque icons (iOS: planet, ring and violet moon;
Watch: larger planet, no moon). Run `swift scripts/render_icon.swift` from the repo root after
changing it.

## Screenshots
Simulator screenshots (iPhone 17, iOS 27.2) are in `docs/screenshots/`.
