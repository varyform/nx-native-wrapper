import SwiftUI

/// Tabs drawn as the Settings window's toolbar draws its own: an icon over its name, the chosen one on glass. A sheet
/// can't have that toolbar, and its TabView draws segments over a box instead.
struct SettingsTabBar: View {
    struct Tab: Identifiable, Hashable {
        let id: String
        let title: String
        let symbol: String
    }

    let tabs: [Tab]
    @Binding var selection: String

    var body: some View {
        HStack(spacing: 2) {
            ForEach(tabs) { tab in
                let chosen = tab.id == selection
                Button {
                    selection = tab.id
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 18))
                            .frame(height: 22)
                        Text(tab.title).font(.caption)
                    }
                    .frame(minWidth: 64)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 5)
                    .foregroundStyle(chosen ? Color.accentColor : .secondary)
                    .modifier(ChosenTab(chosen: chosen))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
    }
}

/// The chosen tab on glass, as the Settings window's toolbar has it; before macOS 26, on a light tint.
private struct ChosenTab: ViewModifier {
    let chosen: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        if #available(macOS 26, *) {
            content.glassEffect(chosen ? .regular : .identity, in: shape)
        } else {
            content.background(shape.fill(chosen ? Color.primary.opacity(0.08) : .clear))
        }
    }
}
