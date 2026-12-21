import SwiftUI

/// Free Up Space's kinds, beside the games: a row for each there is something of, with its colour in the drives' bars,
/// its total and what deleting it costs. Its checkbox selects it in every game shown.
struct CleanupKinds: View {
    let cleanup: Cleanup
    let rescan: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(CleanupKind.allCases.filter(isShown)) { row($0) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    /// What isn't a file yet still has something to say: copies macOS hides, and Metal's leftovers too recent to go.
    private func isShown(_ kind: CleanupKind) -> Bool {
        if !cleanup.files(kind).isEmpty { return true }
        guard !cleanup.isSearching else { return false }
        return switch kind {
        case .installCopies: cleanup.installCopiesHidden
        case .metalState: cleanup.metalWaiting != nil
        default: false
        }
    }

    private func row(_ kind: CleanupKind) -> some View {
        let files = cleanup.files(kind)
        let waiting = kind == .metalState && !cleanup.isSearching ? cleanup.metalWaiting : nil
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Checkbox(state: cleanup.isSelected(kind)) { cleanup.toggle(kind) }
                .disabled(files.allSatisfy { !cleanup.isAvailable($0) && !cleanup.selection.contains($0.url) })
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Circle().fill(kind.color).frame(width: 8, height: 8)
                    Text(kind.title).fontWeight(.medium)
                    Spacer()
                    Text(
                        ByteCountFormatter.string(
                            fromByteCount: files.isEmpty ? waiting?.size ?? 0 : cleanup.size(kind), countStyle: .file)
                            + (files.contains(where: \.measuring) ? "\u{2026}" : "")
                    )
                    .monospacedDigit()
                    .foregroundStyle(files.isEmpty ? .tertiary : .primary)
                }
                Group {
                    if kind == .installCopies, cleanup.installCopiesHidden {
                        fullDiskAccess
                    } else {
                        Text(kind.note)
                        if let waiting { Text(waiting.note(more: !files.isEmpty)) }
                    }
                }
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// The device service's folder is open only to apps with Full Disk Access.
    @ViewBuilder private var fullDiskAccess: some View {
        Text("NX Play needs Full Disk Access to see them.")
        Button("Give Access\u{2026}") { FullDiskAccessGuide.shared.show(onGranted: rescan) }
            .buttonStyle(.link)
    }
}
