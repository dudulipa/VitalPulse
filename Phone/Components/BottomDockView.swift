import SwiftUI

struct BottomDockView: View {
    @Binding var selectedTab: VitalTab

    var body: some View {
        HStack(spacing: Theme.Spacing.xxs) {
            ForEach(VitalTab.allCases) { tab in
                let isSelected = tab == selectedTab
                Button {
                    selectedTab = tab
                } label: {
                    VStack(spacing: Theme.Spacing.xxs) {
                        Image(systemName: tab.systemImage)
                            .font(Theme.Typography.subheadline)
                            .frame(height: Theme.Sizes.dockIconHeight)

                        Text(tab.title)
                            .font(Theme.Typography.captionBold)
                            .lineLimit(1)
                            .minimumScaleFactor(Theme.Sizes.dockMinScaleFactor)
                            .allowsTightening(true)
                    }
                    .foregroundStyle(
                        isSelected ? Theme.Colors.accent : Theme.Colors.textSecondary
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.Spacing.xs)
                    .padding(.horizontal, Theme.Spacing.xxs)
                    .background(
                        isSelected ? Theme.Colors.accentSoft : Color.clear
                    )
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Aba \(tab.title)")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityHint(isSelected ? "Aba selecionada" : "Toque para abrir \(tab.title)")
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, Theme.Spacing.sm)
        .padding(.vertical, Theme.Spacing.xs)
        .background(Theme.Colors.dockBackground)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.Colors.border)
                .frame(height: Theme.Sizes.borderWidth)
        }
        .sensoryFeedback(.selection, trigger: selectedTab)
    }
}
