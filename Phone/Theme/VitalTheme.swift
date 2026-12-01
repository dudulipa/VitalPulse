import SwiftUI
import UIKit

/// Sistema visual concêntrico e squircle do VitalPulse (Fase A9).
/// Centraliza superfícies foscas de alta legibilidade, raios concêntricos (28pt / 20pt / 14pt),
/// cores dinâmicas de Readiness, personagens/matriz de Stress e badges circulares de Vitals.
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

        // Floating Liquid Glass Dock
        static let floatingDockHeight: CGFloat = 64
        static let floatingDockBottomInset: CGFloat = 116
        static let glassSpecularStrokeWidth: CGFloat = 0.75
        static let glassControlSize: CGFloat = 40
    }

    enum Palette {
        private static func dynamic(light: UInt32, dark: UInt32, alpha: CGFloat = 1.0) -> Color {
            Color(
                uiColor: UIColor { traits in
                    let hex = traits.userInterfaceStyle == .dark ? dark : light
                    let r = CGFloat((hex >> 16) & 0xFF) / 255.0
                    let g = CGFloat((hex >> 8) & 0xFF) / 255.0
                    let b = CGFloat(hex & 0xFF) / 255.0
                    return UIColor(red: r, green: g, blue: b, alpha: alpha)
                }
            )
        }

        private static func dynamicWhiteAlpha(lightHex: UInt32, lightAlpha: CGFloat, darkWhiteAlpha: CGFloat) -> Color {
            Color(
                uiColor: UIColor { traits in
                    if traits.userInterfaceStyle == .dark {
                        return UIColor(white: 1.0, alpha: darkWhiteAlpha)
                    } else {
                        let r = CGFloat((lightHex >> 16) & 0xFF) / 255.0
                        let g = CGFloat((lightHex >> 8) & 0xFF) / 255.0
                        let b = CGFloat(lightHex & 0xFF) / 255.0
                        return UIColor(red: r, green: g, blue: b, alpha: lightAlpha)
                    }
                }
            )
        }

        // Matte Dark & Crisp Light Surfaces (nunca aplicar Liquid Glass em cards de conteúdo)
        static let canvasBackground = dynamic(light: 0xF2F5FA, dark: 0x070A12)
        static let outerSectionSurface = dynamicWhiteAlpha(lightHex: 0xE6ECF5, lightAlpha: 0.90, darkWhiteAlpha: 0.05)
        static let innerCardSurface = dynamicWhiteAlpha(lightHex: 0xFFFFFF, lightAlpha: 1.0, darkWhiteAlpha: 0.06)
        static let nestedTileSurface = dynamicWhiteAlpha(lightHex: 0xF0F4FA, lightAlpha: 1.0, darkWhiteAlpha: 0.05)
        static let subtleBorder = dynamicWhiteAlpha(lightHex: 0xCBD5E1, lightAlpha: 0.65, darkWhiteAlpha: 0.08)

        // Liquid Glass Fallback Tints & Specular Stroke
        static let glassFallbackTint = dynamicWhiteAlpha(lightHex: 0xFFFFFF, lightAlpha: 0.35, darkWhiteAlpha: 0.06)
        static let glassSpecularTop = dynamicWhiteAlpha(lightHex: 0xFFFFFF, lightAlpha: 0.85, darkWhiteAlpha: 0.28)
        static let glassSpecularBottom = dynamicWhiteAlpha(lightHex: 0x94A3B8, lightAlpha: 0.22, darkWhiteAlpha: 0.06)
        static let dockActivePillFill = dynamicWhiteAlpha(lightHex: 0x0369A1, lightAlpha: 0.14, darkWhiteAlpha: 0.14)

        // Body Battery Arc & Readiness Dynamic Colors
        static let arcTrack = dynamicWhiteAlpha(lightHex: 0x0F172A, lightAlpha: 0.10, darkWhiteAlpha: 0.12)
        static let readinessReady = dynamic(light: 0x059669, dark: 0x2DD4A0)
        static let readinessModerate = dynamic(light: 0xD97706, dark: 0xFB923C)
        static let readinessRecover = dynamic(light: 0xE11D48, dark: 0xFB7185)

        // Vitals Circular Icon Badges (28x28pt)
        static let badgeSleep = dynamic(light: 0x4F46E5, dark: 0x6366F1)
        static let badgeFatigue = dynamic(light: 0xEA580C, dark: 0xFB923C)
        static let badgeHRV = dynamic(light: 0x059669, dark: 0x2DD4A0)
        static let badgeSleepHR = dynamic(light: 0xE11D48, dark: 0xFB7185)
        static let badgeRespRate = dynamic(light: 0x0284C7, dark: 0x38BDF8)
        static let badgeWristTemp = dynamic(light: 0xD97706, dark: 0xFBBF24)
        static let badgeForeground = dynamic(light: 0xFFFFFF, dark: 0xFFFFFF)

        // Stress Mood Vector Characters ("Bonequinhos")
        static let moodGreat = dynamic(light: 0x38B87C, dark: 0x5AD69D)
        static let moodNormal = dynamic(light: 0x7C89D6, dark: 0x9DA8E8)
        static let moodPayAttention = dynamic(light: 0xEE9254, dark: 0xFFA870)
        static let moodOverload = dynamic(light: 0xE85175, dark: 0xFF6B8B)
        static let moodFeatureInk = dynamic(light: 0x1E222E, dark: 0x161922)
        static let moodHeartHighlight = dynamicWhiteAlpha(lightHex: 0xFFFFFF, lightAlpha: 0.34, darkWhiteAlpha: 0.28)
        static let moodGlassesGlint = dynamic(light: 0xFFFFFF, dark: 0xFFFFFF)

        // Stress Weekly Matrix & Donut Levels
        static let matrixLow = dynamic(light: 0xA3B814, dark: 0xD8E84A)
        static let matrixNormal = dynamic(light: 0x7A87D6, dark: 0xA0ABF2)
        static let matrixHigh = dynamic(light: 0xEA580C, dark: 0xFF754C)
        static let matrixEmptyDot = dynamicWhiteAlpha(lightHex: 0x64748B, lightAlpha: 0.42, darkWhiteAlpha: 0.28)
        static let matrixFutureRing = dynamicWhiteAlpha(lightHex: 0x64748B, lightAlpha: 0.55, darkWhiteAlpha: 0.38)
        static let matrixConnectorLine = dynamicWhiteAlpha(lightHex: 0x0F172A, lightAlpha: 0.08, darkWhiteAlpha: 0.08)

        static func readinessColor(for score: Int?) -> Color {
            guard let score else { return Theme.Colors.textSecondary }
            if score >= 80 { return readinessReady }
            if score >= 55 { return readinessModerate }
            return readinessRecover
        }

        static func readinessColor(for status: ReadinessStatus) -> Color {
            switch status {
            case .ready: return readinessReady
            case .moderate: return readinessModerate
            case .recover: return readinessRecover
            }
        }

        static func moodColor(for mood: StressMoodLevel) -> Color {
            switch mood {
            case .great: return moodGreat
            case .normal: return moodNormal
            case .payAttention: return moodPayAttention
            case .overload: return moodOverload
            }
        }

        static func matrixColor(for level: StressMatrixLevel) -> Color {
            switch level {
            case .low: return matrixLow
            case .normal: return matrixNormal
            case .high: return matrixHigh
            }
        }
    }
}

// MARK: - Concentric Squircle Card Modifiers

private struct VitalOuterSectionModifier: ViewModifier {
    let padding: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(VitalTheme.Palette.outerSectionSurface)
            .clipShape(RoundedRectangle(cornerRadius: VitalTheme.Radii.outerSection, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: VitalTheme.Radii.outerSection, style: .continuous)
                    .strokeBorder(VitalTheme.Palette.subtleBorder, lineWidth: Theme.Sizes.borderWidth)
            )
    }
}

private struct VitalInnerCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let padding: CGFloat
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shadow = Theme.Shadow.card(for: colorScheme)
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(VitalTheme.Palette.innerCardSurface)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(VitalTheme.Palette.subtleBorder, lineWidth: Theme.Sizes.borderWidth)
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
