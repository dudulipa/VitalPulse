import SwiftUI

struct BottomDockView: View {
    @Binding var selectedTab: VitalTab
    @Namespace private var dockNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VitalGlassContainer {
            HStack(spacing: Theme.Spacing.xxs) {
                ForEach(VitalTab.allCases) { tab in
                    let isSelected = tab == selectedTab
                    let tabColor = Theme.Colors.tabAccent(for: tab)
                    Button {
                        if reduceMotion {
                            selectedTab = tab
                        } else {
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                                selectedTab = tab
                            }
                        }
                    } label: {
                        VStack(spacing: Theme.Spacing.xxs) {
                            VitalSymbol(tab.systemImage)
                                .font(Theme.Typography.subheadline)
                                .frame(height: Theme.Sizes.dockIconHeight)

                            Text(tab.title)
                                .font(Theme.Typography.captionBold)
                                .lineLimit(1)
                                .minimumScaleFactor(Theme.Sizes.dockMinScaleFactor)
                                .allowsTightening(true)
                        }
                        .foregroundStyle(
                            isSelected ? tabColor : Theme.Colors.textSecondary
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Theme.Spacing.xs)
                        .padding(.horizontal, Theme.Spacing.xxs)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(Theme.Colors.tabAccentSoft(for: tab, colorScheme: colorScheme))
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(
                                                tabColor.opacity(Theme.Sizes.dockActivePillBorderOpacity),
                                                lineWidth: Theme.Sizes.borderWidth
                                            )
                                    )
                                    .matchedGeometryEffect(id: "activeTabPill", in: dockNamespace)
                            }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Aba \(tab.title)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .accessibilityHint(isSelected ? "Aba selecionada" : "Toque para abrir \(tab.title)")
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(.horizontal, Theme.Spacing.xs)
            .padding(.vertical, Theme.Spacing.xs)
            .vitalLiquidGlass(in: Capsule(), interactive: true)
            .padding(.horizontal, Theme.Spacing.md)
            .padding(.bottom, Theme.Spacing.xs)
        }
        .sensoryFeedback(.selection, trigger: selectedTab)
    }
}
