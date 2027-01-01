import SwiftUI

/// One of the saves a play asks about: what it is, when it was saved, and whether it's the newer one.
struct SaveRow: View {
    let title: String
    let detail: String
    let newer: Bool
    /// The controller's row.
    let highlighted: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(detail).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                if newer {
                    Text("Newer").font(.caption.bold()).padding(.horizontal, 6).padding(.vertical, 2)
                        .background(.tint.opacity(0.15), in: Capsule())
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(.tint, lineWidth: 2)
                .opacity(highlighted ? 1 : 0)
        )
        .keyboardShortcut(newer ? .defaultAction : nil)
    }

    static func saved(_ date: Date?) -> String {
        date.map { "Last saved \($0.formatted(date: .abbreviated, time: .shortened))" } ?? "Saved"
    }
}
