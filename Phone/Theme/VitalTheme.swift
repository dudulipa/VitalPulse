import SwiftUI

/// Tokens estruturais concêntricos e de layout do VitalPulse (raios squircle,
/// dimensões do arco da Bateria Corporal, matriz de Stress e controles flutuantes).
/// Todas as cores dinâmicas reativas aos 3 temas vivem em `ThemePalette` (`@Environment(\.vitalTheme)`).
enum VitalTheme {
    enum Radii {
        static let outerSection: CGFloat = 28
        static let innerCard: CGFloat = 22
        static let nestedTile: CGFloat = 14
        static let pill: CGFloat = 999
    }

    enum Layout {
        static let outerSectionPadding: CGFloat = 12
        static let innerCardPadding: CGFloat = 14
        static let vitalBadgeSize: CGFloat = 28
        static let statusIconSize: CGFloat = 18
        static let rangeBarHeight: CGFloat = 6
        static let rangeDotSize: CGFloat = 10

        // Body Battery Arc (235° open arc)
        static let arcWidth: CGFloat = 230
        static let arcHeight: CGFloat = 184
        static let arcLineWidth: CGFloat = 26
        static let arcCenterYOffset: CGFloat = 28
        static let arcSweepDegrees: Double = 235
        static let arcDotDiameter: CGFloat = 14
        static let arcHaloDiameter: CGFloat = 34
        static let arcNumberFontSize: CGFloat = 64
        static let readinessHeroFontSize: CGFloat = 48
        static let arcCompactWidth: CGFloat = 58
        static let arcCompactLineWidth: CGFloat = 7

        // Stress Matrix & Mood Characters
        static let moodCharacterSize: CGFloat = 56
        static let moodCharacterCompactSize: CGFloat = 46
        static let matrixDotSize: CGFloat = 11
        static let matrixEmptyDotSize: CGFloat = 3.5
        static let matrixFutureRingSize: CGFloat = 10
        static let matrixFutureRingStroke: CGFloat = 1.6
        static let matrixRowConnectorHeight: CGFloat = 1
        static let matrixWeekdayWidth: CGFloat = 32
        static let donutSize: CGFloat = 164
        static let donutInnerRatio: Double = 0.66
        static let donutAngularInset: Double = 4
        static let donutCornerRadius: CGFloat = 6

        // Floating Liquid Glass Controls
        static let glassSpecularStrokeWidth: CGFloat = 0.75
        static let glassControlSize: CGFloat = 40
    }
}

// MARK: - Concentric Squircle Card Modifiers (consuming @Environment(\.vitalTheme))

private struct VitalOuterSectionModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let padding: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.outerSectionSurface)
            .clipShape(RoundedRectangle(cornerRadius: VitalTheme.Radii.outerSection, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: VitalTheme.Radii.outerSection, style: .continuous)
                    .strokeBorder(theme.border, lineWidth: Theme.Sizes.borderWidth)
            )
    }
}

private struct VitalInnerCardModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let padding: CGFloat
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shadow = theme.cardShadow
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(theme.border, lineWidth: Theme.Sizes.borderWidth)
            )
            .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
    }
}

extension View {
    func vitalOuterSection(padding: CGFloat = VitalTheme.Layout.outerSectionPadding) -> some View {
        modifier(VitalOuterSectionModifier(padding: padding))
    }

    func vitalInnerCard(
        padding: CGFloat = VitalTheme.Layout.innerCardPadding,
        cornerRadius: CGFloat = VitalTheme.Radii.innerCard
    ) -> some View {
        modifier(VitalInnerCardModifier(padding: padding, cornerRadius: cornerRadius))
    }
}
