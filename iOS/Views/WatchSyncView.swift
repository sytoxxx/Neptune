import SwiftUI

/// The iPhone's view of the Apple Watch: connection, transfers in flight, confirmed copies.
/// Every state shown here comes from WatchConnectivity or the Watch's own acknowledgements.
struct WatchSyncView: View {
    @EnvironmentObject var library: Library

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.lg) {
                ConnectionCard(link: library.connection.link,
                               watchCount: library.state.watch.count,
                               pageCount: library.state.watch.reduce(0) { $0 + $1.pages }) {
                    library.refreshWatch()
                }
                if !library.state.pending.isEmpty { transfers }
                onWatch
                Text("watchOS decides when transfers run. They continue in the background and finish fastest with both devices nearby and Neptune open on your Watch.")
                    .font(.footnote)
                    .foregroundStyle(NeptuneColor.textTertiary)
                    .padding(.horizontal, Space.xxs)
            }
            .padding(.horizontal, Space.md)
            .padding(.bottom, Space.xxl)
        }
        .background { NeptuneBackground() }
        .navigationTitle("Apple Watch")
        .refreshable { library.refreshWatch() }
    }

    private var transfers: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Eyebrow(text: "Sending", color: NeptuneColor.textSecondary)
            VStack(spacing: 0) {
                ForEach(Array(library.state.pending.enumerated()), id: \.element.id) { index, d in
                    if index > 0 { RowDivider() }
                    TransferRow(document: d, phase: library.phase(for: d), retry: { library.retryTransfer(d) }, cancel: { library.cancelTransfer(d) })
                }
            }
            .neptuneSurface()
        }
    }

    private var onWatch: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Eyebrow(text: "On Apple Watch", color: NeptuneColor.textSecondary)
            if library.state.watch.isEmpty {
                EmptyStateView(systemImage: "applewatch",
                               title: "Nothing on your Watch yet",
                               message: "Open a document in your library and tap Send.")
                    .neptuneSurface()
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(library.state.watch.enumerated()), id: \.element.id) { index, d in
                        if index > 0 { RowDivider() }
                        WatchCopyRow(document: d, isCurrent: isCurrent(d)) { library.removeWatch(d) }
                    }
                }
                .neptuneSurface()
            }
        }
    }

    private func isCurrent(_ copy: Document) -> Bool {
        guard let local = library.state.documents.first(where: { $0.id == copy.id }) else { return true }
        return copy.revision >= local.revision
    }
}

struct ConnectionCard: View {
    let link: LinkState
    let watchCount: Int
    let pageCount: Int
    let refresh: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            HStack(spacing: Space.md) {
                ZStack {
                    Circle().fill(tint.opacity(0.14))
                    Circle().strokeBorder(tint.opacity(0.45), lineWidth: 1)
                    Image(systemName: "applewatch")
                        .font(.title2.weight(.medium))
                        .foregroundStyle(tint)
                        .symbolEffect(.pulse, isActive: link == .activating)
                }
                .frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(NeptuneColor.textPrimary)
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(NeptuneColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if link == .ready {
                HStack(spacing: Space.lg) {
                    metric("\(watchCount)", watchCount == 1 ? "document" : "documents")
                    metric("\(pageCount)", pageCount == 1 ? "page" : "pages")
                    Spacer()
                    Button("Refresh", systemImage: "arrow.clockwise", action: refresh)
                        .buttonStyle(SecondaryButtonStyle())
                }
            } else if link != .unsupported {
                Button("Check Again", systemImage: "arrow.clockwise", action: refresh)
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(Space.md + 2)
        .neptuneSurface(radius: Radius.xl)
        .padding(.top, Space.xs)
        .accessibilityElement(children: .contain)
    }

    private func metric(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .font(.title3.weight(.semibold).monospacedDigit())
                .foregroundStyle(NeptuneColor.textPrimary)
            Text(label)
                .font(.caption)
                .foregroundStyle(NeptuneColor.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var tint: Color {
        switch link {
        case .ready: return NeptuneColor.success
        case .activating: return NeptuneColor.oceanSoft
        case .notPaired, .appNotInstalled: return NeptuneColor.warning
        case .unsupported: return NeptuneColor.textTertiary
        }
    }

    private var title: String {
        switch link {
        case .ready: return "Apple Watch connected"
        case .activating: return "Connecting…"
        case .notPaired: return "No Apple Watch paired"
        case .appNotInstalled: return "Neptune isn't on your Watch"
        case .unsupported: return "Apple Watch not supported"
        }
    }

    private var message: String {
        switch link {
        case .ready: return "Documents you send are stored on the Watch for offline reading."
        case .activating: return "Waiting for WatchConnectivity to start."
        case .notPaired: return "Pair an Apple Watch in the Watch app on this iPhone."
        case .appNotInstalled: return "Open the Watch app on iPhone, find Neptune under Available Apps and tap Install."
        case .unsupported: return "This device can't pair with an Apple Watch."
        }
    }
}

struct TransferRow: View {
    let document: Document
    let phase: SyncPhase
    let retry: () -> Void
    let cancel: () -> Void

    var body: some View {
        HStack(spacing: Space.sm) {
            if case .inFlight(_, let progress) = phase {
                ProgressRing(progress: progress).frame(width: 26, height: 26)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(document.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NeptuneColor.textPrimary)
                    .lineLimit(1)
                Text(statusText)
                    .font(.caption)
                    .foregroundStyle(NeptuneColor.textSecondary)
            }
            Spacer()
            if case .inFlight(.rejected, _) = phase {
                Button("Retry", action: retry)
                    .accessibilityLabel("Retry transfer")
            }
            Button(role: .destructive, action: cancel) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(NeptuneColor.textSecondary)
                    .frame(width: 30, height: 30)
                    .background { Circle().fill(NeptuneColor.surfaceRaised) }
            }
            .accessibilityLabel("Cancel sending \(document.name)")
        }
        .padding(.horizontal, Space.md)
        .padding(.vertical, Space.sm)
    }

    private var statusText: String {
        guard case .inFlight(let status, let progress) = phase else { return "" }
        if status == .transferring && progress > 0 { return "Sending · \(Int(progress * 100))%" }
        return status.label
    }
}

struct WatchCopyRow: View {
    let document: Document
    let isCurrent: Bool
    let remove: () -> Void

    var body: some View {
        HStack(spacing: Space.sm) {
            Image(systemName: document.ext == "pdf" ? "doc.text.fill" : "photo.fill")
                .font(.body)
                .foregroundStyle(NeptuneColor.ocean)
                .frame(width: 32, height: 32)
                .background { RoundedRectangle(cornerRadius: Radius.sm, style: .continuous).fill(NeptuneColor.ocean.opacity(0.12)) }
            VStack(alignment: .leading, spacing: 3) {
                Text(document.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NeptuneColor.textPrimary)
                    .lineLimit(1)
                Text(isCurrent ? "\(document.pages) \(document.pages == 1 ? "page" : "pages") · Up to date" : "Older version · resend from Library")
                    .font(.caption)
                    .foregroundStyle(isCurrent ? NeptuneColor.textSecondary : NeptuneColor.warning)
            }
            Spacer()
            Menu {
                Button("Remove from Apple Watch", systemImage: "trash", role: .destructive, action: remove)
            } label: {
                Image(systemName: "ellipsis")
                    .foregroundStyle(NeptuneColor.textSecondary)
                    .frame(width: 30, height: 30)
            }
            .accessibilityLabel("Actions for \(document.name)")
        }
        .padding(.horizontal, Space.md)
        .padding(.vertical, Space.sm)
    }
}

struct RowDivider: View {
    var body: some View {
        Rectangle().fill(NeptuneColor.hairline).frame(height: 1).padding(.leading, Space.md)
    }
}
