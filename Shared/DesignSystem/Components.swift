import SwiftUI

// Reusable Neptune components shared by iPhone and Apple Watch.

/// The Neptune brand mark: a planet with a tilted ring passing in front of and behind it.
/// The only place in the interface that uses a multi-stop gradient.
struct NeptuneMark: View {
    var size: CGFloat = 64

    var body: some View {
        let ringWidth = max(1, size * 0.034)
        let ring = Ellipse()
        ZStack {
            ring.stroke(NeptuneColor.oceanSoft.opacity(0.35), lineWidth: ringWidth)
                .frame(width: size, height: size * 0.3)
                .rotationEffect(.degrees(-18))
            Circle()
                .fill(LinearGradient(colors: [NeptuneColor.oceanSoft, NeptuneColor.ocean, Color(hex: 0x2A3BB0), NeptuneColor.violet],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay {
                    Circle().fill(RadialGradient(colors: [.white.opacity(0.32), .clear],
                                                 center: UnitPoint(x: 0.3, y: 0.24),
                                                 startRadius: 0, endRadius: size * 0.3))
                }
                .frame(width: size * 0.6, height: size * 0.6)
            ring.trim(from: 0, to: 0.5)
                .stroke(Color(hex: 0xD6E6FF), style: StrokeStyle(lineWidth: ringWidth, lineCap: .round))
                .frame(width: size, height: size * 0.3)
                .rotationEffect(.degrees(-18))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Uppercase, expanded label used above titles and sections.
struct Eyebrow: View {
    let text: String
    var color: Color = NeptuneColor.ocean

    var body: some View {
        Text(text.uppercased())
            .font(NeptuneFont.eyebrow)
            .tracking(1.4)
            .foregroundStyle(color)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Solid card surface with a hairline border.
struct SurfaceModifier: ViewModifier {
    var radius: CGFloat = Radius.lg
    var raised = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background { shape.fill(raised ? NeptuneColor.surfaceRaised : NeptuneColor.surface) }
            .overlay { shape.strokeBorder(NeptuneColor.hairline, lineWidth: 1) }
    }
}

/// Liquid Glass on iOS 26 / watchOS 26; an ultra-thin material on earlier systems.
/// Use only for controls that float above content, never for content itself.
struct GlassModifier: ViewModifier {
    var shape: AnyShape
    var tint: Color?
    var interactive: Bool

    func body(content: Content) -> some View {
        if #available(iOS 26.0, watchOS 26.0, *) {
            content.glassEffect(glass, in: shape)
        } else {
            content.background(.ultraThinMaterial, in: shape)
        }
    }

    @available(iOS 26.0, watchOS 26.0, *)
    private var glass: Glass {
        var value = Glass.regular
        if let tint { value = value.tint(tint) }
        if interactive { value = value.interactive() }
        return value
    }
}

extension View {
    func neptuneSurface(radius: CGFloat = Radius.lg, raised: Bool = false) -> some View {
        modifier(SurfaceModifier(radius: radius, raised: raised))
    }

    func neptuneGlass(cornerRadius: CGFloat, tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(GlassModifier(shape: AnyShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)),
                               tint: tint, interactive: interactive))
    }

    func neptuneGlassCapsule(tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(GlassModifier(shape: AnyShape(Capsule()), tint: tint, interactive: interactive))
    }
}

/// Full-width primary action. Solid ocean capsule, the strongest call to action on a screen.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            #if os(watchOS)
            .padding(.vertical, 10)
            #else
            .padding(.vertical, 16)
            #endif
            .background { Capsule().fill(NeptuneColor.ocean.opacity(isEnabled ? 1 : 0.35)) }
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.82 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(NeptuneMotion.quick, value: configuration.isPressed)
    }
}

/// Secondary action: ocean text on a raised surface capsule.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(NeptuneColor.oceanSoft)
            .padding(.horizontal, Space.md)
            .padding(.vertical, Space.xs + 2)
            .background { Capsule().fill(NeptuneColor.surfaceRaised) }
            .overlay { Capsule().strokeBorder(NeptuneColor.hairline, lineWidth: 1) }
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(NeptuneMotion.quick, value: configuration.isPressed)
    }
}

/// Compact status label: icon plus text on a tinted capsule.
struct StatusPill: View {
    let text: String
    let systemImage: String
    var tint: Color = NeptuneColor.ocean

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .labelStyle(.titleAndIcon)
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background { Capsule().fill(tint.opacity(0.14)) }
            .accessibilityElement(children: .combine)
    }
}

/// Circular determinate progress.
struct ProgressRing: View {
    let progress: Double
    var lineWidth: CGFloat = 3
    var tint: Color = NeptuneColor.ocean

    var body: some View {
        ZStack {
            Circle().stroke(tint.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.02, min(1, progress)))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(NeptuneMotion.standard, value: progress)
        }
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int(progress * 100)) percent")
    }
}

/// Empty, error and first-run states: a quiet glyph, a title, one sentence, an optional action.
struct EmptyStateView<Action: View>: View {
    let systemImage: String?
    let title: String
    let message: String
    @ViewBuilder var action: () -> Action

    var body: some View {
        VStack(spacing: Space.sm) {
            Group {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: iconSize, weight: .light))
                        .foregroundStyle(NeptuneColor.oceanSoft)
                        .frame(width: iconSize * 2, height: iconSize * 2)
                        .background { Circle().fill(NeptuneColor.surfaceRaised) }
                } else {
                    NeptuneMark(size: iconSize * 2.2)
                }
            }
            .padding(.bottom, Space.xs)
            Text(title)
                .font(.headline)
                .foregroundStyle(NeptuneColor.textPrimary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(NeptuneColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            action().padding(.top, Space.xs)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.lg)
    }

    private var iconSize: CGFloat {
        #if os(watchOS)
        20
        #else
        28
        #endif
    }
}

extension EmptyStateView where Action == EmptyView {
    init(systemImage: String?, title: String, message: String) {
        self.init(systemImage: systemImage, title: title, message: message) { EmptyView() }
    }
}
