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

        static func adaptive(_ radius: CGFloat, for mode: AppThemeMode) -> CGFloat {
            switch mode {
            case .eightBit: return 0
            case .pitWall: return min(radius, 4)
            case .solarpunk:
                if radius >= pill { return pill }
                return min(radius, 18)
            case .artDeco:
                return min(radius, 4)
            case .light, .darkGray, .megaDark, .californiaSurf: return radius
            }
        }

        static func outerSection(for mode: AppThemeMode) -> CGFloat {
            adaptive(outerSection, for: mode)
        }

        static func innerCard(for mode: AppThemeMode) -> CGFloat {
            adaptive(innerCard, for: mode)
        }

        static func nestedTile(for mode: AppThemeMode) -> CGFloat {
            adaptive(nestedTile, for: mode)
        }

        static func pill(for mode: AppThemeMode) -> CGFloat {
            adaptive(pill, for: mode)
        }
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
        if theme.isEightBit {
            content
                .padding(padding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    PixelHardShadowBoxBackground(
                        surface: theme.outerSectionSurface,
                        shadowColor: theme.cardShadow.color
                    )
                }
                .overlay(
                    Rectangle()
                        .inset(by: 2)
                        .strokeBorder(theme.pixelInnerHighlight, lineWidth: 1.5)
                        .allowsHitTesting(false)
                )
                .overlay(
                    Rectangle()
                        .strokeBorder(theme.pixelOuterBorder, lineWidth: 2)
                        .allowsHitTesting(false)
                )
        } else if theme.isPitWall {
            content
                .padding(padding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    PitWallCardBackground(
                        surface: theme.outerSectionSurface,
                        borderColor: theme.border,
                        cut: 12,
                        borderLineWidth: 1.0,
                        shadowColor: theme.cardShadow.color,
                        showCrosshairs: true,
                        crosshairColor: theme.accent.opacity(0.28)
                    )
                }
        } else if theme.isSolarpunk {
            content
                .padding(padding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    SolarpunkCardBackground(
                        surface: theme.outerSectionSurface,
                        borderColor: theme.border,
                        cornerRadius: 20,
                        borderLineWidth: 1.2,
                        shadowColor: theme.cardShadow.color,
                        showCornerOrnaments: true
                    )
                }
        } else if theme.isArtDeco {
            content
                .padding(padding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    ArtDecoCardBackground(
                        surface: theme.outerSectionSurface,
                        borderColor: theme.border,
                        step: 8,
                        borderLineWidth: 1.0,
                        shadowColor: theme.cardShadow.color,
                        showTopDiamond: true,
                        diamondColor: theme.artDecoGold
                    )
                }
        } else if theme.isCaliforniaSurf {
            content
                .padding(padding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    CaliforniaSurfCardBackground(
                        surface: theme.outerSectionSurface,
                        borderColor: theme.border,
                        cornerRadius: VitalTheme.Radii.outerSection,
                        shadowColor: theme.cardShadow.color,
                        showStripes: false
                    )
                }
        } else {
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
}

private struct VitalInnerCardModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let padding: CGFloat
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content.modifier(
            PixelCardModifier(
                horizontalPadding: padding,
                verticalPadding: padding,
                cornerRadius: cornerRadius
            )
        )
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
