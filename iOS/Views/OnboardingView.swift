import SwiftUI

/// Three-page introduction shown on first launch (and from Settings → Show Introduction).
struct OnboardingView: View {
    let finish: () -> Void
    @State private var page = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let pages: [OnboardingPage] = [
        OnboardingPage(eyebrow: "Welcome", title: "Your information.\nWithin reach.",
                       message: "Neptune puts the documents you need on your Apple Watch — boarding passes, notes, manuals, tickets — readable anywhere, even offline.",
                       systemImage: nil),
        OnboardingPage(eyebrow: "Import", title: "Bring in any PDF or image.",
                       message: "Import from Files or Photos. Neptune checks every file and renders each page sharply for your Watch's display.",
                       systemImage: "square.and.arrow.down.on.square"),
        OnboardingPage(eyebrow: "Private by design", title: "Yours alone.",
                       message: "No account, no servers, no tracking. Documents stay on your iPhone and Watch, and hide with a shake or a turn of the wrist.",
                       systemImage: "hand.raised"),
    ]

    var body: some View {
        ZStack {
            NeptuneBackground()
            VStack(spacing: 0) {
                TabView(selection: $page) {
                    ForEach(pages.indices, id: \.self) { index in
                        pageView(pages[index]).tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: Space.xs) {
                    ForEach(pages.indices, id: \.self) { index in
                        Capsule()
                            .fill(index == page ? NeptuneColor.ocean : NeptuneColor.surfaceRaised)
                            .frame(width: index == page ? 22 : 8, height: 8)
                    }
                }
                .animation(NeptuneMotion.adaptive(reduceMotion), value: page)
                .accessibilityElement()
                .accessibilityLabel("Page \(page + 1) of \(pages.count)")
                .padding(.bottom, Space.lg)

                Button(page == pages.count - 1 ? "Get Started" : "Continue") {
                    if page == pages.count - 1 { finish() } else {
                        withAnimation(NeptuneMotion.adaptive(reduceMotion)) { page += 1 }
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, Space.lg)

                Button("Skip", action: finish)
                    .font(.subheadline)
                    .foregroundStyle(NeptuneColor.textSecondary)
                    .padding(.vertical, Space.md)
                    .opacity(page == pages.count - 1 ? 0 : 1)
                    .disabled(page == pages.count - 1)
            }
        }
    }

    private func pageView(_ page: OnboardingPage) -> some View {
        VStack(alignment: .leading, spacing: Space.md) {
            Spacer()
            Group {
                if let systemImage = page.systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 40, weight: .light))
                        .foregroundStyle(NeptuneColor.oceanSoft)
                        .frame(width: 96, height: 96)
                        .neptuneSurface(radius: Radius.xl)
                } else {
                    NeptuneMark(size: 150)
                        .padding(.leading, -Space.md)
                }
            }
            .padding(.bottom, Space.lg)
            Eyebrow(text: page.eyebrow)
            Text(page.title)
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(NeptuneColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(page.message)
                .font(.body)
                .foregroundStyle(NeptuneColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Spacer()
        }
        .padding(.horizontal, Space.lg + Space.xs)
        .frame(maxWidth: 560, alignment: .leading)
        .frame(maxWidth: .infinity)
    }
}

struct OnboardingPage {
    let eyebrow: String
    let title: String
    let message: String
    let systemImage: String?
}
