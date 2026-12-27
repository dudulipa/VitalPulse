import SwiftUI

/// Seletor segmentado de período em cápsula de vidro, igual em Stress, Activity e Histórico.
struct PeriodPicker<Option: Hashable & Identifiable>: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var namespace

    let options: [Option]
    let selection: Option
    let title: (Option) -> String
    let onSelect: (Option) -> Void

    var body: some View {
        VitalGlassContainer {
            HStack(spacing: Theme.Spacing.xxs) {
                ForEach(options) { option in
                    let isSelected = option == selection
                    Button {
                        withAnimation(theme.standardAnimation(reduceMotion: reduceMotion)) {
                            onSelect(option)
                        }
                    } label: {
                        Text(title(option))
                            .vitalFont(.segmentedControl)
                            .foregroundStyle(labelColor(isSelected: isSelected))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                            .padding(.horizontal, Theme.Spacing.xxs)
                            .padding(.vertical, Theme.Spacing.xs)
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background {
                                if isSelected {
                                    indicator.matchedGeometryEffect(id: "selected", in: namespace)
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(Theme.Spacing.xxs)
            .vitalGlassCapsule(interactive: true)
        }
    }

    private func labelColor(isSelected: Bool) -> Color {
        if theme.isEightBit { return isSelected ? theme.onAccent : theme.textPrimary.opacity(0.86) }
        return isSelected ? theme.textPrimary : theme.textSecondary
    }

    @ViewBuilder
    private var indicator: some View {
        let shape = theme.pillShape
        switch theme.mode {
        case .light, .darkGray, .megaDark:
            shape.fill(theme.segmentedActivePillFill)
        case .eightBit:
            shape
                .fill(theme.accent)
                .overlay { shape.strokeBorder(theme.pixelOuterBorder, lineWidth: 1.5) }
        case .pitWall, .solarpunk, .artDeco, .californiaSurf:
            shape
                .fill(theme.accent.opacity(0.22))
                .overlay { shape.strokeBorder(theme.controlBorder, lineWidth: 1.1) }
        }
    }
}
