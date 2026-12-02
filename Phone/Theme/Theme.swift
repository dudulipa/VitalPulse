import SwiftUI
import UIKit

enum Theme {
    enum Colors {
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

        static let background = VitalTheme.Palette.canvasBackground
        static let surface = VitalTheme.Palette.innerCardSurface
        static let surfaceElevated = VitalTheme.Palette.nestedTileSurface
        static let textPrimary = dynamic(light: 0x0F172A, dark: 0xF8FAFC)
        static let textSecondary = dynamic(light: 0x475569, dark: 0xA3B3C8)
        static let border = VitalTheme.Palette.subtleBorder
        static let accent = dynamic(light: 0x0284C7, dark: 0x38BDF8)
        static let accentSoft = dynamic(light: 0x0284C7, dark: 0x38BDF8, alpha: 0.16)
        static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x06101B)

        // MARK: - Vibrant Semantic Metric Palette (Apple Fitness Inspired — Light & Dark Calibrated)

        /// Amarelo/ouro vibrante (tempo de treino / duração).
        static let metricTime = dynamic(light: 0xB86E00, dark: 0xFFD60A)
        /// Ciano/azul elétrico vibrante (distância, passos e ritmo).
        static let metricDistance = dynamic(light: 0x0284C7, dark: 0x22D3EE)
        /// Rosa-coral / vermelho Fitness vibrante (calorias ativas/totais).
        static let metricCalories = dynamic(light: 0xE11D48, dark: 0xFF375F)
        /// Vermelho vivo / carmesim (frequência cardíaca).
        static let metricHeartRate = dynamic(light: 0xDC2626, dark: 0xFF453A)
        /// Verde-lima neon vibrante (destaque hero de distância, rota GPS, elevação e recuperação).
        static let metricHeroLime = dynamic(light: 0x458F00, dark: 0xA8F724)
        /// Contraste interno sobre marcadores preenchidos em verde-lima.
        static let onHeroLime = dynamic(light: 0xFFFFFF, dark: 0x071204)
        /// Índigo/violeta luminoso (sono).
        static let metricSleep = dynamic(light: 0x4F46E5, dark: 0x818CF8)
        /// Verde-menta/esmeralda vibrante (VFC SDNN e recuperação).
        static let metricHRV = dynamic(light: 0x059669, dark: 0x2EE8A5)
        /// Azul celeste vibrante (respiração e natação).
        static let metricResp = dynamic(light: 0x0284C7, dark: 0x38BDF8)
        /// Âmbar quente luminoso (temperatura do pulso).
        static let metricTemp = dynamic(light: 0xC27803, dark: 0xFBBF24)
        /// Laranja vivo (fadiga ATL e ciclismo).
        static let metricFatigue = dynamic(light: 0xEA580C, dark: 0xFF7A1A)

        // Sport-specific vibrant accents
        static let sportStrength = dynamic(light: 0x6D28D9, dark: 0xA78BFA)
        static let sportYoga = dynamic(light: 0x7C3AED, dark: 0xC4B5FD)

        // Body Battery & Arc gradient stops
        static let batteryHigh = dynamic(light: 0x059669, dark: 0x2EE8A5)
        static let batteryHighStart = dynamic(light: 0x047857, dark: 0x10B981)
        static let batteryHighEnd = dynamic(light: 0x10B981, dark: 0x7CF7C4)
        static let batteryMedium = dynamic(light: 0xD97706, dark: 0xFF9F0A)
        static let batteryMediumStart = dynamic(light: 0xEA580C, dark: 0xFF6B00)
        static let batteryMediumEnd = dynamic(light: 0xF59E0B, dark: 0xFFD60A)
        static let batteryLow = dynamic(light: 0xE11D48, dark: 0xFF453A)
        static let batteryLowStart = dynamic(light: 0xBE123C, dark: 0xFF2D55)
        static let batteryLowEnd = dynamic(light: 0xF43F5E, dark: 0xFF758F)
        static let arcThumbRing = dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, alpha: 0.92)

        static let stressCalm = dynamic(light: 0x0E7490, dark: 0x22D3EE)
        static let stressModerate = dynamic(light: 0xB45309, dark: 0xFBBF24)
        static let stressHigh = dynamic(light: 0xDC2626, dark: 0xFF453A)

        static let ringTrack = dynamic(light: 0xDCE5F0, dark: 0x233046)
        static let mockBadgeBackground = dynamic(light: 0x6D28D9, dark: 0xA78BFA, alpha: 0.18)
        static let mockBadgeForeground = dynamic(light: 0x5B21B6, dark: 0xDDD6FE)
        static let liveBadgeBackground = dynamic(light: 0x059669, dark: 0x2EE8A5, alpha: 0.18)
        static let liveBadgeForeground = dynamic(light: 0x047857, dark: 0x6EE7B7)
        static let errorSoft = dynamic(light: 0xBE123C, dark: 0xFF375F, alpha: 0.16)
        static let errorForeground = dynamic(light: 0x9F1239, dark: 0xFDA4AF)
        static let warningSoft = dynamic(light: 0xEA580C, dark: 0xFF7A1A, alpha: 0.16)
        static let warningForeground = dynamic(light: 0xC2410C, dark: 0xFDBA74)
        static let dockBackground = dynamic(light: 0xFFFFFF, dark: 0x101724, alpha: 0.96)
        static let headerBackground = dynamic(light: 0xF2F5FA, dark: 0x070A12, alpha: 0.96)
        static let skeletonFill = dynamic(light: 0xD8E2EE, dark: 0x26344B)

        // Hero Overlay & Floating Controls
        static let heroFloatingButtonForeground = dynamic(light: 0x0F172A, dark: 0xF8FAFC)
        static let heroFloatingButtonBorder = dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, alpha: 0.30)
        static let heroOverlaySecondaryText = dynamic(light: 0x334155, dark: 0xCBD5E1)
        static let heroTopScrimDark = dynamic(light: 0x0F172A, dark: 0x04060B, alpha: 0.36)
        static let heroTopScrimLight = dynamic(light: 0xF2F5FA, dark: 0x04060B, alpha: 0.28)

        // Chart semantic tokens
        static let chartGridLine = dynamic(light: 0xCBD5E1, dark: 0x334155, alpha: 0.55)
        static let chartAxisLabel = dynamic(light: 0x64748B, dark: 0x94A3B8)
        static let chartSelectionLine = dynamic(light: 0x0F172A, dark: 0xF8FAFC, alpha: 0.65)
        static let chartNoDataFill = dynamic(light: 0x94A3B8, dark: 0x64748B, alpha: 0.18)
        static let chartSleepBandFill = dynamic(light: 0x4F46E5, dark: 0x818CF8, alpha: 0.16)
        static let chartWorkoutBandFill = dynamic(light: 0xEA580C, dark: 0xFF7A1A, alpha: 0.20)
        static let timelineLine = dynamic(light: 0x059669, dark: 0x2EE8A5)
        static let timelineAreaTop = dynamic(light: 0x059669, dark: 0x2EE8A5, alpha: 0.36)
        static let timelineAreaBottom = dynamic(light: 0x059669, dark: 0x2EE8A5, alpha: 0.02)
        static let stressZoneCalmFill = dynamic(light: 0x0891B2, dark: 0x22D3EE, alpha: 0.08)
        static let stressZoneModerateFill = dynamic(light: 0xD97706, dark: 0xFBBF24, alpha: 0.08)
        static let stressZoneHighFill = dynamic(light: 0xDC2626, dark: 0xFF453A, alpha: 0.09)

        // Heart rate zone tokens (Z1-Z5) & GPS map tokens
        static let zone1 = dynamic(light: 0x0284C7, dark: 0x38BDF8)
        static let zone2 = dynamic(light: 0x059669, dark: 0x2EE8A5)
        static let zone3 = dynamic(light: 0xCA8A04, dark: 0xFFD60A)
        static let zone4 = dynamic(light: 0xEA580C, dark: 0xFF7A1A)
        static let zone5 = dynamic(light: 0xE11D48, dark: 0xFF375F)

        static let mapRouteStroke = dynamic(light: 0x65C800, dark: 0xA8F724)
        static let mapStartPin = dynamic(light: 0x458F00, dark: 0xA8F724)
        static let mapEndPin = dynamic(light: 0xE11D48, dark: 0xFF375F)

        static let hrCurveLine = dynamic(light: 0xDC2626, dark: 0xFF375F)
        static let hrCurveAreaTop = dynamic(light: 0xDC2626, dark: 0xFF375F, alpha: 0.32)
        static let hrCurveAreaBottom = dynamic(light: 0xDC2626, dark: 0xFF375F, alpha: 0.02)

        // Universal History chart tokens (7/30/90d)
        static let historyReferenceBandFill = dynamic(light: 0x059669, dark: 0x2EE8A5, alpha: 0.12)
        static let historyGoalLine = dynamic(light: 0x059669, dark: 0x2EE8A5, alpha: 0.82)
        static let historyBarMuted = dynamic(light: 0x94A3B8, dark: 0x475569, alpha: 0.35)

        // Vertical baseline gauge, semantic status & modern Journal tokens
        static let gaugeTrack = dynamic(light: 0xE2E8F0, dark: 0x121926)
        static let gaugeTick = dynamic(light: 0x94A3B8, dark: 0x475569, alpha: 0.72)
        static let statusGood = dynamic(light: 0x059669, dark: 0x2EE8A5)
        static let statusLow = dynamic(light: 0x0284C7, dark: 0x38BDF8)
        static let statusHigh = dynamic(light: 0xEA580C, dark: 0xFF7A1A)
        static let statusAlert = dynamic(light: 0xE11D48, dark: 0xFF375F)
        static let statusNeutral = dynamic(light: 0x64748B, dark: 0x94A3B8)
        static let chipInactiveBackground = Color(
            uiColor: UIColor { traits in
                if traits.userInterfaceStyle == .dark {
                    return UIColor(white: 1.0, alpha: 0.05)
                } else {
                    return UIColor(white: 1.0, alpha: 0.88)
                }
            }
        )
        static let chipInactiveBorder = VitalTheme.Palette.subtleBorder
        static let modalCloseBackground = dynamic(light: 0xE2E8F0, dark: 0x1E293B, alpha: 0.85)
        static let noteFieldBackground = VitalTheme.Palette.innerCardSurface

        // MARK: - Semantic Color Helpers

        static func batteryColor(for value: Int?) -> Color {
            VitalTheme.Palette.readinessColor(for: value)
        }

        /// Gradiente luminoso para o trecho preenchido do arco da Bateria Corporal.
        static func batteryGradient(for value: Int?) -> LinearGradient {
            guard let value else {
                return LinearGradient(
                    colors: [textSecondary.opacity(0.45), textSecondary.opacity(0.25)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
            if value >= 80 {
                return LinearGradient(
                    colors: [batteryHighStart, batteryHigh, batteryHighEnd],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
            if value >= 55 {
                return LinearGradient(
                    colors: [batteryMediumStart, batteryMedium, batteryMediumEnd],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
            return LinearGradient(
                colors: [batteryLowStart, batteryLow, batteryLowEnd],
                startPoint: .leading,
                endPoint: .trailing
            )
        }

        /// Brilho radial ambiente suave para profundidade atrás do arco da Bateria Corporal e Hero indoor.
        static func heroAmbientGlow(for color: Color, colorScheme: ColorScheme = .dark) -> RadialGradient {
            let centerOpacity = colorScheme == .dark ? 0.17 : 0.11
            let midOpacity = colorScheme == .dark ? 0.06 : 0.04
            return RadialGradient(
                stops: [
                    .init(color: color.opacity(centerOpacity), location: 0.0),
                    .init(color: color.opacity(midOpacity), location: 0.48),
                    .init(color: color.opacity(0.0), location: 1.0)
                ],
                center: .center,
                startRadius: 8,
                endRadius: Theme.Sizes.arcAmbientGlowSize * 0.52
            )
        }

        /// Fundo atmosférico radial para o Hero de treinos indoor sem GPS.
        static func indoorHeroBackground(for sportColor: Color, colorScheme: ColorScheme) -> RadialGradient {
            let topOpacity = colorScheme == .dark ? 0.34 : 0.22
            let midOpacity = colorScheme == .dark ? 0.14 : 0.09
            return RadialGradient(
                stops: [
                    .init(color: sportColor.opacity(topOpacity), location: 0.0),
                    .init(color: sportColor.opacity(midOpacity), location: 0.48),
                    .init(color: background, location: 1.0)
                ],
                center: UnitPoint(x: 0.5, y: 0.34),
                startRadius: 12,
                endRadius: Theme.Sizes.workoutHeroHeight * 0.85
            )
        }

        /// Degradê de fusão inferior sobre o Hero (Mapa ou Indoor) para garantir contraste impecável.
        static func heroBottomScrim() -> LinearGradient {
            LinearGradient(
                stops: [
                    .init(color: background.opacity(0.0), location: 0.0),
                    .init(color: background.opacity(0.28), location: 0.34),
                    .init(color: background.opacity(0.84), location: 0.72),
                    .init(color: background, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }

        /// Proteção superior sutil para legibilidade dos controles flutuantes sobre mapas claros/escuros.
        static func heroTopScrim(for colorScheme: ColorScheme) -> LinearGradient {
            let topColor = colorScheme == .dark ? heroTopScrimDark : heroTopScrimLight
            return LinearGradient(
                colors: [topColor, topColor.opacity(0.0)],
                startPoint: .top,
                endPoint: .bottom
            )
        }

        /// Cor vibrante por modalidade esportiva (rawValue de `HKWorkoutActivityType`).
        static func sportAccent(for activityTypeCode: UInt) -> Color {
            switch activityTypeCode {
            case 37: return metricHeroLime            // Corrida (running)
            case 50, 20: return sportStrength         // Musculação / Força funcional
            case 52, 24: return metricDistance        // Caminhada / Trilha
            case 13: return metricFatigue             // Ciclismo
            case 63, 59, 44, 16, 35: return metricCalories // HIIT / Funcional / Core / Cardio intenso
            case 46: return metricResp                // Natação
            case 57, 66, 80: return sportYoga         // Yoga / Pilates / Cooldown
            default: return accent
            }
        }

        /// Cor de destaque semântica para a aba ativa no Dock flutuante inferior.
        static func tabAccent(for tab: VitalTab) -> Color {
            switch tab {
            case .vitals: return metricHRV
            case .journal: return metricSleep
            case .timeline: return metricHeroLime
            case .stress: return metricFatigue
            case .activity: return metricCalories
            }
        }

        /// Preenchimento translúcido da pílula ativa no Dock flutuante inferior.
        static func tabAccentSoft(for tab: VitalTab, colorScheme: ColorScheme) -> Color {
            let opacity = colorScheme == .dark
                ? Theme.Sizes.dockActivePillOpacityDark
                : Theme.Sizes.dockActivePillOpacityLight
            return tabAccent(for: tab).opacity(opacity)
        }

        static func zoneColor(for level: HeartRateZoneLevel) -> Color {
            switch level {
            case .z1: return zone1
            case .z2: return zone2
            case .z3: return zone3
            case .z4: return zone4
            case .z5: return zone5
            }
        }

        static func timelineAreaGradient() -> LinearGradient {
            LinearGradient(
                colors: [timelineAreaTop, timelineAreaBottom],
                startPoint: .top,
                endPoint: .bottom
            )
        }

        static func hrCurveAreaGradient() -> LinearGradient {
            LinearGradient(
                colors: [hrCurveAreaTop, hrCurveAreaBottom],
                startPoint: .top,
                endPoint: .bottom
            )
        }

        static func stressCurveGradient() -> LinearGradient {
            LinearGradient(
                stops: [
                    .init(color: VitalTheme.Palette.matrixLow, location: 0.0),
                    .init(color: VitalTheme.Palette.matrixNormal, location: 0.5),
                    .init(color: VitalTheme.Palette.matrixHigh, location: 1.0)
                ],
                startPoint: .bottom,
                endPoint: .top
            )
        }

        static func stressAreaGradient() -> LinearGradient {
            LinearGradient(
                stops: [
                    .init(color: VitalTheme.Palette.matrixHigh.opacity(0.24), location: 0.0),
                    .init(color: VitalTheme.Palette.matrixNormal.opacity(0.14), location: 0.5),
                    .init(color: VitalTheme.Palette.matrixLow.opacity(0.03), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }

        static func verticalGaugeGradient(for tint: Color) -> LinearGradient {
            LinearGradient(
                colors: [
                    tint.opacity(Theme.Sizes.verticalGaugeFillTopOpacity),
                    tint.opacity(Theme.Sizes.verticalGaugeFillBottomOpacity)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }

        static func tintedCardFill(for tint: Color, colorScheme: ColorScheme) -> LinearGradient {
            let topAlpha = colorScheme == .dark ? 0.11 : 0.06
            let midAlpha = colorScheme == .dark ? 0.03 : 0.015
            return LinearGradient(
                stops: [
                    .init(color: tint.opacity(topAlpha), location: 0.0),
                    .init(color: tint.opacity(midAlpha), location: 0.45),
                    .init(color: tint.opacity(0.0), location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }

        static func tintedCardBorder(for tint: Color, colorScheme: ColorScheme) -> LinearGradient {
            let topAlpha = colorScheme == .dark ? 0.34 : 0.24
            return LinearGradient(
                stops: [
                    .init(color: tint.opacity(topAlpha), location: 0.0),
                    .init(color: border, location: 0.55),
                    .init(color: border, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    enum Typography {
        static let largeTitle = Font.system(.largeTitle, design: .rounded, weight: .bold)
        static let title = Font.system(.title2, design: .rounded, weight: .bold)
        static let headline = Font.system(.headline, design: .rounded, weight: .semibold)
        static let subheadline = Font.system(.subheadline, design: .default, weight: .medium)
        static let body = Font.system(.body, design: .default, weight: .regular)
        static let caption = Font.system(.caption, design: .default, weight: .medium)
        static let captionBold = Font.system(.caption2, design: .rounded, weight: .bold)
        static let metricValue = Font.system(.title2, design: .rounded, weight: .bold)
        static let metricHero = Font.system(.largeTitle, design: .rounded, weight: .bold)
        static let workoutHeroMetric = Font.system(
            size: Theme.Sizes.workoutHeroMetricFontSize,
            weight: .bold,
            design: .rounded
        )
        static let workoutDetailValue = Font.system(.title2, design: .rounded, weight: .bold)
        static let metricUnit = Font.system(.caption, design: .rounded, weight: .medium)
        static let ringValue = Font.system(.title3, design: .rounded, weight: .bold)
        static let mono = Font.system(.footnote, design: .monospaced, weight: .regular)
    }

    enum Spacing {
        static let xxs: CGFloat = 4
        static let tight: CGFloat = 6
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let cardVertical: CGFloat = 12
        static let rowVertical: CGFloat = 13
        static let cardHorizontal: CGFloat = 14
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let dividerLeadingInset: CGFloat = 56
    }

    enum Radius {
        static let sm: CGFloat = VitalTheme.Radii.nestedTile
        static let md: CGFloat = VitalTheme.Radii.innerCard
        static let card: CGFloat = 22
        static let note: CGFloat = 22
        static let grouped: CGFloat = 24
        static let lg: CGFloat = VitalTheme.Radii.outerSection
        static let sheet: CGFloat = 32
        static let pill: CGFloat = VitalTheme.Radii.pill
    }

    enum Sizes {
        static let borderWidth: CGFloat = 1
        static let ringDiameter: CGFloat = 76
        static let ringLineWidth: CGFloat = 7
        static let compactRingDiameter: CGFloat = 46
        static let compactRingLineWidth: CGFloat = 5
        static let ringStartAngleDegrees: Double = -90
        static let ringSpringResponse: Double = 0.45
        static let ringSpringDamping: Double = 0.8
        static let headerSideSlotWidth: CGFloat = 72
        static let iconButtonDiameter: CGFloat = 38
        static let dateNavButtonSize: CGFloat = 34
        static let dockIconHeight: CGFloat = 20
        static let dockMinScaleFactor: CGFloat = 0.55
        static let dockActivePillOpacityDark: Double = 0.20
        static let dockActivePillOpacityLight: Double = 0.14
        static let dockActivePillBorderOpacity: Double = 0.34
        static let chartPlaceholderHeight: CGFloat = 152
        static let vitalCardMinHeight: CGFloat = 112
        static let minGridColumnWidth: CGFloat = 152
        static let minCompactColumnWidth: CGFloat = 100
        static let minActionColumnWidth: CGFloat = 220
        static let minScaleFactor: CGFloat = 0.65
        static let accentDotSize: CGFloat = 8
        static let skeletonBarHeight: CGFloat = 10
        static let skeletonTitleHeight: CGFloat = 14
        static let skeletonValueHeight: CGFloat = 24
        static let skeletonSecondaryWidthFactor: CGFloat = 0.68
        static let skeletonTitleWidthFactor: CGFloat = 0.48
        static let skeletonPulseDuration: Double = 1.0
        static let emptyStateIconCircleSize: CGFloat = 56
        static let buttonMinHeight: CGFloat = 44
        static let disabledOpacity: Double = 0.35
        static let subtleFillOpacity: Double = 0.22
        static let mediumFillOpacity: Double = 0.65
        static let sportBadgeBackgroundOpacity: Double = 0.16
        static let badgeSoftBackgroundOpacity: Double = 0.16
        static let badgeBorderOpacity: Double = 0.38
        static let barBaseHeight: CGFloat = 104
        static let progressBarHeight: CGFloat = 6
        static let noteMinHeight: CGFloat = 88
        static let chartHeight: CGFloat = 224
        static let chartLineWidth: CGFloat = 2.5
        static let chartRuleLineWidth: CGFloat = 1.5
        static let chartPointSymbolSize: CGFloat = 44
        static let chartLegendSwatchWidth: CGFloat = 14
        static let chartLegendSwatchHeight: CGFloat = 8
        static let chartLegendLineHeight: CGFloat = 3
        static let chartDashPattern: [CGFloat] = [4, 4]
        static let mapPreviewHeight: CGFloat = 220
        static let mapRouteLineWidth: CGFloat = 4.5
        static let mapPinSize: CGFloat = 24
        static let mapPinBorderWidth: CGFloat = 2
        static let mapRegionPaddingFactor: Double = 1.35
        static let mapMinimumSpanDelta: Double = 0.004
        static let zoneBarHeight: CGFloat = 10
        static let zoneBarGlowRadius: CGFloat = 5
        static let zoneBarGlowOpacity: Double = 0.35
        static let miniChartHeight: CGFloat = 160
        static let minWorkoutStatColumnWidth: CGFloat = 104
        static let historyChartHeight: CGFloat = 228
        static let historyPointSymbolSize: CGFloat = 28
        static let historyDensePointSymbolSize: CGFloat = 14
        static let historyStatMinColumnWidth: CGFloat = 136
        static let historyHintIconSize: CGFloat = 12
        static let historyChartXAxisEdgePadding: CGFloat = 6
        static let chartTrailingPlotPadding: CGFloat = 12
        static let hairlineDividerHeight: CGFloat = 0.75

        // Body Battery Hero Arc depth & glow (Rodada 4)
        static let arcAmbientGlowSize: CGFloat = 256
        static let arcGlowShadowRadius: CGFloat = 10
        static let arcGlowShadowOpacity: Double = 0.34
        static let arcThumbRingWidth: CGFloat = 2
        static let arcThumbHaloOpacity: Double = 0.28
        static let arcThumbShadowRadius: CGFloat = 6
        static let arcThumbShadowOpacity: Double = 0.65

        // Workout Detail Hero & 2-Column Details Grid (Rodada 4)
        static let workoutHeroHeight: CGFloat = 348
        static let workoutHeroMetricFontSize: CGFloat = 40
        static let workoutHeroTopScrimHeight: CGFloat = 96
        static let workoutHeroBottomScrimHeight: CGFloat = 204
        static let heroFloatingButtonSize: CGFloat = 38
        static let workoutMapMarkerSize: CGFloat = 34
        static let workoutMapMarkerBorderWidth: CGFloat = 2.5
        static let workoutMapMarkerGlowRadius: CGFloat = 8
        static let workoutMapRegionPaddingFactor: Double = 1.68
        static let workoutMapRegionVerticalShiftFactor: Double = 0.14
        static let indoorHeroEmblemSize: CGFloat = 84
        static let indoorHeroEmblemIconSize: CGFloat = 34
        static let indoorHeroRingInnerSize: CGFloat = 136
        static let indoorHeroRingMiddleSize: CGFloat = 206
        static let indoorHeroRingOuterSize: CGFloat = 278
        static let indoorHeroRingStrokeWidth: CGFloat = 1.25
        static let indoorHeroEmblemOffsetY: CGFloat = -44
        static let indoorHeroRingOpacityInner: Double = 0.28
        static let indoorHeroRingOpacityMiddle: Double = 0.18
        static let indoorHeroRingOpacityOuter: Double = 0.10
        static let workoutGridTileMinHeight: CGFloat = 64

        // Vertical baseline capsule gauge & compact Vitals cards (Rodada 3+)
        static let verticalGaugeWidth: CGFloat = 17
        static let verticalGaugeHeight: CGFloat = 70
        static let verticalGaugeFillWidth: CGFloat = 9
        static let verticalGaugeMarkerSize: CGFloat = 10
        static let verticalGaugeHaloSize: CGFloat = 18
        static let verticalGaugeTickWidth: CGFloat = 8
        static let verticalGaugeTickHeight: CGFloat = 1.5
        static let verticalGaugeTickInset: CGFloat = 11
        static let verticalGaugeFillInset: CGFloat = 3.5
        static let verticalGaugeMinFillHeight: CGFloat = 10
        static let verticalGaugeFillOpacity: Double = 0.36
        static let verticalGaugeFillTopOpacity: Double = 0.48
        static let verticalGaugeFillBottomOpacity: Double = 0.14
        static let verticalGaugeHaloOpacity: Double = 0.30
        static let verticalGaugeGlowRadius: CGFloat = 4.5
        static let vitalMinimalCardMinHeight: CGFloat = 94
        static let vitalGridColumnMinWidth: CGFloat = 156

        // Modern Journal grouped rows & streamlined modal controls
        static let goalRowRingDiameter: CGFloat = 30
        static let goalRowRingLineWidth: CGFloat = 3.5
        static let goalRingDiameter: CGFloat = 44
        static let goalRingLineWidth: CGFloat = 5
        static let goalCardMinHeight: CGFloat = 128
        static let chipHorizontalPadding: CGFloat = 14
        static let chipVerticalPadding: CGFloat = 10
        static let modalCloseButtonSize: CGFloat = 32
        static let floatingDockSafeBottomPadding: CGFloat = 116
    }

    enum Shadow {
        struct Style {
            let color: Color
            let radius: CGFloat
            let x: CGFloat
            let y: CGFloat
        }

        static func card(for colorScheme: ColorScheme) -> Style {
            if colorScheme == .dark {
                return Style(
                    color: Color(uiColor: UIColor(white: 0, alpha: 0.35)),
                    radius: 10,
                    x: 0,
                    y: 4
                )
            } else {
                return Style(
                    color: Color(uiColor: UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 0.06)),
                    radius: 12,
                    x: 0,
                    y: 4
                )
            }
        }
    }
}

private struct VitalCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let horizontalPadding: CGFloat
    let verticalPadding: CGFloat
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shadow = Theme.Shadow.card(for: colorScheme)
        content
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Theme.Colors.border, lineWidth: Theme.Sizes.borderWidth)
            )
            .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
    }
}

private struct VitalTintedCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let tint: Color
    let horizontalPadding: CGFloat
    let verticalPadding: CGFloat
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shadow = Theme.Shadow.card(for: colorScheme)
        content
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                ZStack {
                    Theme.Colors.surface
                    Theme.Colors.tintedCardFill(for: tint, colorScheme: colorScheme)
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        Theme.Colors.tintedCardBorder(for: tint, colorScheme: colorScheme),
                        lineWidth: Theme.Sizes.borderWidth
                    )
            )
            .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
    }
}

private struct VitalGroupedContainerModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shadow = Theme.Shadow.card(for: colorScheme)
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Theme.Colors.border, lineWidth: Theme.Sizes.borderWidth)
            )
            .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
    }
}

struct VitalHairlineDivider: View {
    var leadingInset: CGFloat = 0

    var body: some View {
        Rectangle()
            .fill(Theme.Colors.border)
            .frame(height: Theme.Sizes.hairlineDividerHeight)
            .padding(.leading, leadingInset)
            .accessibilityHidden(true)
    }
}

extension View {
    func vitalCardStyle(
        padding: CGFloat = Theme.Spacing.md,
        cornerRadius: CGFloat = Theme.Radius.card
    ) -> some View {
        modifier(
            VitalCardModifier(
                horizontalPadding: padding,
                verticalPadding: padding,
                cornerRadius: cornerRadius
            )
        )
    }

    func vitalCardStyle(
        horizontalPadding: CGFloat,
        verticalPadding: CGFloat,
        cornerRadius: CGFloat = Theme.Radius.card
    ) -> some View {
        modifier(
            VitalCardModifier(
                horizontalPadding: horizontalPadding,
                verticalPadding: verticalPadding,
                cornerRadius: cornerRadius
            )
        )
    }

    func vitalTintedCardStyle(
        tint: Color,
        padding: CGFloat = Theme.Spacing.md,
        cornerRadius: CGFloat = Theme.Radius.card
    ) -> some View {
        modifier(
            VitalTintedCardModifier(
                tint: tint,
                horizontalPadding: padding,
                verticalPadding: padding,
                cornerRadius: cornerRadius
            )
        )
    }

    func vitalTintedCardStyle(
        tint: Color,
        horizontalPadding: CGFloat,
        verticalPadding: CGFloat,
        cornerRadius: CGFloat = Theme.Radius.card
    ) -> some View {
        modifier(
            VitalTintedCardModifier(
                tint: tint,
                horizontalPadding: horizontalPadding,
                verticalPadding: verticalPadding,
                cornerRadius: cornerRadius
            )
        )
    }

    func vitalGroupedContainer(
        cornerRadius: CGFloat = Theme.Radius.grouped
    ) -> some View {
        modifier(VitalGroupedContainerModifier(cornerRadius: cornerRadius))
    }

    func vitalCard(
        padding: CGFloat = Theme.Spacing.md,
        cornerRadius: CGFloat = Theme.Radius.card
    ) -> some View {
        vitalCardStyle(padding: padding, cornerRadius: cornerRadius)
    }
}
