import SwiftUI
import UIKit

// MARK: - 8-Theme Appearance Mode (Claro / Escuro Grafite / Mega Escuro / 8-Bit / Pit Wall F1 / Solarpunk / Art Déco 1920 / Califórnia Surf 70)

enum AppThemeMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case light
    case darkGray
    case megaDark
    case eightBit
    case pitWall
    case solarpunk
    case artDeco
    case californiaSurf

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: return "Claro"
        case .darkGray: return "Escuro"
        case .megaDark: return "Mega Escuro"
        case .eightBit: return "8-Bit"
        case .pitWall: return "Pit Wall F1"
        case .solarpunk: return "Solarpunk"
        case .artDeco: return "Art Déco 1920"
        case .californiaSurf: return "Califórnia Surf 70"
        }
    }

    var subtitle: String {
        switch self {
        case .light: return "Branco suave"
        case .darkGray: return "Cinza grafite"
        case .megaDark: return "Preto profundo"
        case .eightBit: return "Dark RPG"
        case .pitWall: return "Telemetria F1"
        case .solarpunk: return "Estufa Bio-Lab"
        case .artDeco: return "Ouro & Obsidiana"
        case .californiaSurf: return "Pôr do Sol Califórnia"
        }
    }

    var symbolName: String {
        switch self {
        case .light: return "sun.max.fill"
        case .darkGray: return "circle.lefthalf.filled"
        case .megaDark: return "moon.stars.fill"
        case .eightBit: return "gamecontroller.fill"
        case .pitWall: return "flag.checkered"
        case .solarpunk: return "leaf.fill"
        case .artDeco: return "diamond.fill"
        case .californiaSurf: return "sun.horizon.fill"
        }
    }

    var preferredColorScheme: ColorScheme {
        switch self {
        case .light: return .light
        case .darkGray, .megaDark, .eightBit, .pitWall, .solarpunk, .artDeco, .californiaSurf: return .dark
        }
    }

    var isDark: Bool {
        self != .light
    }

    var isEightBit: Bool {
        self == .eightBit
    }

    var isPitWall: Bool {
        self == .pitWall
    }

    var isSolarpunk: Bool {
        self == .solarpunk
    }

    var isArtDeco: Bool {
        self == .artDeco
    }

    var isCaliforniaSurf: Bool {
        self == .californiaSurf
    }

    /// Agrupamento oficial da galeria de temas (Clássicos vs Signature Skins).
    static var classicModes: [AppThemeMode] {
        [.light, .darkGray, .megaDark]
    }

    static var signatureModes: [AppThemeMode] {
        [.eightBit, .pitWall, .solarpunk, .artDeco, .californiaSurf]
    }

    static func parse(from raw: String) -> AppThemeMode? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let exact = AppThemeMode(rawValue: trimmed) {
            return exact
        }
        switch trimmed.lowercased() {
        case "light", "claro":
            return .light
        case "darkgray", "dark_gray", "dark-gray", "dark", "escuro", "grafite":
            return .darkGray
        case "megadark", "mega_dark", "mega-dark", "oled", "amoled":
            return .megaDark
        case "eightbit", "eight_bit", "eight-bit", "8bit", "8-bit", "8_bit", "pixel", "rpg":
            return .eightBit
        case "pitwall", "pit_wall", "pit-wall", "pitwallf1", "pit wall f1", "pit wall", "f1", "telemetry":
            return .pitWall
        case "solarpunk", "solar_punk", "solar-punk", "terrario", "terrário", "botanical", "biolab", "bio-lab":
            return .solarpunk
        case "artdeco", "art_deco", "art-deco", "art deco", "art déco", "artdeco1920", "art deco 1920", "art déco 1920", "deco", "gatsby", "1920":
            return .artDeco
        case "californiasurf", "california_surf", "california-surf", "california surf", "california surf 70", "califórnia surf", "califórnia surf 70", "surf", "surf70", "california", "califórnia":
            return .californiaSurf
        default:
            return nil
        }
    }
}

// MARK: - Concrete Reactive Theme Palette

struct ThemePalette: Equatable, Sendable {
    struct ShadowStyle: Equatable, Sendable {
        let color: Color
        let radius: CGFloat
        let x: CGFloat
        let y: CGFloat
    }

    let mode: AppThemeMode

    // Concrete hex anchors for deterministic testing and visual preview consistency
    let backgroundHex: UInt32
    let outerSectionHex: UInt32
    let surfaceHex: UInt32
    let surfaceElevatedHex: UInt32

    // Core Surfaces & Typography
    let background: Color
    let outerSectionSurface: Color
    let surface: Color
    let surfaceElevated: Color
    let textPrimary: Color
    let textSecondary: Color
    let border: Color
    let accent: Color
    let accentSoft: Color
    let onAccent: Color

    // Vibrant Semantic Metric Palette (Apple Fitness Inspired)
    let metricTime: Color
    let metricDistance: Color
    let metricCalories: Color
    let metricHeartRate: Color
    let metricHeroLime: Color
    let onHeroLime: Color
    let metricSleep: Color
    let metricHRV: Color
    let metricResp: Color
    let metricTemp: Color
    let metricFatigue: Color

    // Sport-specific accents
    let sportStrength: Color
    let sportYoga: Color

    // Body Battery & Readiness
    let arcTrack: Color
    let batteryHigh: Color
    let batteryHighStart: Color
    let batteryHighEnd: Color
    let batteryMedium: Color
    let batteryMediumStart: Color
    let batteryMediumEnd: Color
    let batteryLow: Color
    let batteryLowStart: Color
    let batteryLowEnd: Color
    let arcThumbRing: Color

    // Stress & Mood
    let stressCalm: Color
    let stressModerate: Color
    let stressHigh: Color
    let moodGreat: Color
    let moodNormal: Color
    let moodPayAttention: Color
    let moodOverload: Color
    let moodFeatureInk: Color
    let moodHeartHighlight: Color
    let moodGlassesGlint: Color
    let matrixLow: Color
    let matrixNormal: Color
    let matrixHigh: Color
    let matrixEmptyDot: Color
    let matrixFutureRing: Color
    let matrixConnectorLine: Color

    // Controls, Badges & Glass Fallbacks
    let ringTrack: Color
    let mockBadgeBackground: Color
    let mockBadgeForeground: Color
    let liveBadgeBackground: Color
    let liveBadgeForeground: Color
    let errorSoft: Color
    let errorForeground: Color
    let warningSoft: Color
    let warningForeground: Color
    let headerBackground: Color
    let skeletonFill: Color
    let glassFallbackTint: Color
    let glassSpecularTop: Color
    let glassSpecularBottom: Color
    let segmentedActivePillFill: Color
    let heroFloatingButtonForeground: Color
    let heroFloatingButtonBorder: Color
    let heroOverlaySecondaryText: Color
    let heroTopScrimColor: Color

    // Charts & Maps
    let chartGridLine: Color
    let chartAxisLabel: Color
    let chartSelectionLine: Color
    let chartNoDataFill: Color
    let chartSleepBandFill: Color
    let chartWorkoutBandFill: Color
    let timelineLine: Color
    let timelineAreaTop: Color
    let timelineAreaBottom: Color
    let stressZoneCalmFill: Color
    let stressZoneModerateFill: Color
    let stressZoneHighFill: Color

    let zone1: Color
    let zone2: Color
    let zone3: Color
    let zone4: Color
    let zone5: Color

    let mapRouteStroke: Color
    let mapStartPin: Color
    let mapEndPin: Color

    let hrCurveLine: Color
    let hrCurveAreaTop: Color
    let hrCurveAreaBottom: Color

    let historyReferenceBandFill: Color
    let historyGoalLine: Color
    let historyBarMuted: Color

    // Gauges, Status & Journal
    let gaugeTrack: Color
    let gaugeTick: Color
    let statusGood: Color
    let statusLow: Color
    let statusHigh: Color
    let statusAlert: Color
    let statusNeutral: Color
    let chipInactiveBackground: Color
    let chipInactiveBorder: Color
    let modalCloseBackground: Color
    let noteFieldBackground: Color
    let badgeForeground: Color

    // v4 Editorial Home Rings, Activity Status, Energy Detail, AI Chat & Biology
    let strainStart: Color
    let strainEnd: Color
    let batteryRingStart: Color
    let batteryRingEnd: Color
    let sleepRingStart: Color
    let sleepRingEnd: Color
    let statusActiveMint: Color
    let statusSickAmber: Color
    let statusInjuredCoral: Color
    let statusBreakBlue: Color
    let chartNapBandFill: Color
    let chartSleepBar: Color
    let chartWorkoutBar: Color
    let chartNapBar: Color
    let chargeStripActive: Color
    let chargeStripTrack: Color
    let chartCurveLime: Color
    let chartCurveAmber: Color
    let chatAmbientTop: Color
    let chatAmbientMid: Color
    let chatComposerStripBg: Color
    let chatAccent: Color
    let chatOrbCore: Color
    let chatOrbHalo: Color
    let biologyYoungStart: Color
    let biologyYoungEnd: Color
    let biologyAlignedStart: Color
    let biologyAlignedEnd: Color
    let biologyOlderStart: Color
    let biologyOlderEnd: Color
    let rangeIndicatorTrack: Color
    let rangeIndicatorTick: Color
    let rangeIndicatorDotCenter: Color

    // Elevation shadow
    let cardShadow: ShadowStyle

    var isEightBit: Bool { mode == .eightBit }
    var isPitWall: Bool { mode == .pitWall }
    var isSolarpunk: Bool { mode == .solarpunk }
    var isArtDeco: Bool { mode == .artDeco }
    var isCaliforniaSurf: Bool { mode == .californiaSurf }

    /// Laranja pôr do sol do tema `.californiaSurf` (`#FF6B35`).
    var californiaSurfOrange: Color { Self.hex(0xFF6B35) }

    /// Mostarda 70s do tema `.californiaSurf` (`#F7B538`).
    var californiaSurfMustard: Color { Self.hex(0xF7B538) }

    /// Turquesa do mar do tema `.californiaSurf` (`#2EC4B6`).
    var californiaSurfTurquoise: Color { Self.hex(0x2EC4B6) }

    /// Coral de alerta do tema `.californiaSurf` (`#FF5A36`).
    var californiaSurfCoral: Color { Self.hex(0xFF5A36) }

    /// Verde palmeira (bateria, recuperação e metas) do tema `.californiaSurf` (`#34D399`).
    var californiaSurfPalm: Color { Self.hex(0x34D399) }

    /// Ouro champanhe clássico do tema `.artDeco` (`#D4AF37`).
    var artDecoGold: Color { Self.hex(0xD4AF37) }

    /// Esmeralda pavão do tema `.artDeco` (`#2DD4BF`).
    var artDecoEmerald: Color { Self.hex(0x2DD4BF) }

    /// Safira clássica do tema `.artDeco` (`#60A5FA`).
    var artDecoSapphire: Color { Self.hex(0x60A5FA) }

    /// Âmbar ouro do tema `.artDeco` (`#F59E0B`).
    var artDecoAmber: Color { Self.hex(0xF59E0B) }

    /// Carmim clássico do tema `.artDeco` (`#D64550`).
    var artDecoCrimson: Color { Self.hex(0xD64550) }

    /// Marfim luxuoso do tema `.artDeco` (`#F5EFE0`).
    var artDecoIvory: Color { Self.hex(0xF5EFE0) }

    /// Acento ciano elétrico de telemetria do tema `.pitWall` (`#00E5FF`).
    var pitWallCyan: Color { Self.hex(0x00E5FF) }

    /// Acento vermelho de corrida do tema `.pitWall` (`#FF4D2E`).
    var pitWallRed: Color { Self.hex(0xFF4D2E) }

    /// Latão/cobre escovado do tema `.solarpunk` (`#C88A3E`).
    var solarpunkBrass: Color { Self.hex(0xC88A3E) }

    /// Clorofila bio-luminescente do tema `.solarpunk` (`#34D399`).
    var solarpunkChlorophyll: Color { Self.hex(0x34D399) }

    /// Ouro pólen do tema `.solarpunk` (`#FBBF24`).
    var solarpunkPollen: Color { Self.hex(0xFBBF24) }

    /// Orvalho azul-celeste do tema `.solarpunk` (`#38BDF8`).
    var solarpunkDew: Color { Self.hex(0x38BDF8) }

    /// Terracota orgânica de alerta do tema `.solarpunk` (`#E86A4A`).
    var solarpunkTerracotta: Color { Self.hex(0xE86A4A) }

    /// Contorno externo escuro das janelas RPG no tema `.eightBit` (`#080A10`).
    var pixelOuterBorder: Color { Self.hex(0x080A10) }

    /// Borda interna de destaque das janelas RPG no tema `.eightBit` (`#3E4E78`).
    var pixelInnerHighlight: Color { Self.hex(0x3E4E78) }

    /// Acento violeta sólido do tema `.eightBit` (`#A578FF`).
    var pixelBiologyViolet: Color { Self.hex(0xA578FF) }

    /// Animação padrão sensível ao tema (snappy/seca no `.eightBit`, precisa no `.pitWall`, orgânica fluida no `.solarpunk` e temas base).
    func standardAnimation(reduceMotion: Bool) -> Animation? {
        guard !reduceMotion else { return nil }
        if isEightBit { return .linear(duration: 0.12) }
        if isPitWall { return .easeOut(duration: 0.22) }
        return .spring(response: 0.35, dampingFraction: 0.84)
    }

    /// Interpolação de linhas/áreas em `Swift Charts` (`.stepCenter` no `.eightBit`).
    var usesStepChartInterpolation: Bool { isEightBit }

    /// Raio de barras em `Swift Charts` (`0` no `.eightBit`, `1.5` técnico no `.pitWall`, orgânico `5` no `.solarpunk`, simétrico `1` no `.artDeco`).
    func chartBarCornerRadius(default radius: CGFloat = 4) -> CGFloat {
        if isEightBit { return 0 }
        if isCaliforniaSurf { return max(radius, 6) }
        if isPitWall { return 1.5 }
        if isArtDeco { return 1.0 }
        if isSolarpunk { return max(radius, 5) }
        return radius
    }

    private static func hex(_ value: UInt32, alpha: Double = 1.0) -> Color {
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return Color(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    static func forMode(_ mode: AppThemeMode) -> ThemePalette {
        switch mode {
        case .light: return .light
        case .darkGray: return .darkGray
        case .megaDark: return .megaDark
        case .eightBit: return .eightBit
        case .pitWall: return .pitWall
        case .solarpunk: return .solarpunk
        case .artDeco: return .artDeco
        case .californiaSurf: return .californiaSurf
        }
    }

    // MARK: - 1. Claro (Light)

    static let light = ThemePalette(
        mode: .light,
        backgroundHex: 0xF2F5FA,
        outerSectionHex: 0xE6ECF5,
        surfaceHex: 0xFFFFFF,
        surfaceElevatedHex: 0xF0F4FA,
        background: hex(0xF2F5FA),
        outerSectionSurface: hex(0xE6ECF5, alpha: 0.92),
        surface: hex(0xFFFFFF),
        surfaceElevated: hex(0xF0F4FA),
        textPrimary: hex(0x0F172A),
        textSecondary: hex(0x475569),
        border: hex(0xCBD5E1, alpha: 0.65),
        accent: hex(0x0284C7),
        accentSoft: hex(0x0284C7, alpha: 0.14),
        onAccent: hex(0xFFFFFF),
        metricTime: hex(0xB86E00),
        metricDistance: hex(0x0284C7),
        metricCalories: hex(0xE11D48),
        metricHeartRate: hex(0xDC2626),
        metricHeroLime: hex(0x458F00),
        onHeroLime: hex(0xFFFFFF),
        metricSleep: hex(0x4F46E5),
        metricHRV: hex(0x059669),
        metricResp: hex(0x0284C7),
        metricTemp: hex(0xC27803),
        metricFatigue: hex(0xEA580C),
        sportStrength: hex(0x6D28D9),
        sportYoga: hex(0x7C3AED),
        arcTrack: hex(0x0F172A, alpha: 0.10),
        batteryHigh: hex(0x059669),
        batteryHighStart: hex(0x047857),
        batteryHighEnd: hex(0x10B981),
        batteryMedium: hex(0xD97706),
        batteryMediumStart: hex(0xEA580C),
        batteryMediumEnd: hex(0xF59E0B),
        batteryLow: hex(0xE11D48),
        batteryLowStart: hex(0xBE123C),
        batteryLowEnd: hex(0xF43F5E),
        arcThumbRing: hex(0xFFFFFF, alpha: 0.94),
        stressCalm: hex(0x0E7490),
        stressModerate: hex(0xB45309),
        stressHigh: hex(0xDC2626),
        moodGreat: hex(0x14B86A),
        moodNormal: hex(0x5576F2),
        moodPayAttention: hex(0xDF7A1C),
        moodOverload: hex(0xE03140),
        moodFeatureInk: hex(0x1E222E),
        moodHeartHighlight: hex(0xFFFFFF, alpha: 0.34),
        moodGlassesGlint: hex(0xFFFFFF),
        matrixLow: hex(0xC99700),
        matrixNormal: hex(0x3B7EF0),
        matrixHigh: hex(0xE03140),
        matrixEmptyDot: hex(0x64748B, alpha: 0.42),
        matrixFutureRing: hex(0x64748B, alpha: 0.55),
        matrixConnectorLine: hex(0x0F172A, alpha: 0.08),
        ringTrack: hex(0xDCE5F0),
        mockBadgeBackground: hex(0x6D28D9, alpha: 0.16),
        mockBadgeForeground: hex(0x5B21B6),
        liveBadgeBackground: hex(0x059669, alpha: 0.16),
        liveBadgeForeground: hex(0x047857),
        errorSoft: hex(0xBE123C, alpha: 0.14),
        errorForeground: hex(0x9F1239),
        warningSoft: hex(0xEA580C, alpha: 0.14),
        warningForeground: hex(0xC2410C),
        headerBackground: hex(0xF2F5FA, alpha: 0.92),
        skeletonFill: hex(0xD8E2EE),
        glassFallbackTint: hex(0xFFFFFF, alpha: 0.42),
        glassSpecularTop: hex(0xFFFFFF, alpha: 0.85),
        glassSpecularBottom: hex(0x94A3B8, alpha: 0.22),
        segmentedActivePillFill: hex(0x0284C7, alpha: 0.14),
        heroFloatingButtonForeground: hex(0x0F172A),
        heroFloatingButtonBorder: hex(0xFFFFFF, alpha: 0.45),
        heroOverlaySecondaryText: hex(0x334155),
        heroTopScrimColor: hex(0xF2F5FA, alpha: 0.32),
        chartGridLine: hex(0xCBD5E1, alpha: 0.55),
        chartAxisLabel: hex(0x64748B),
        chartSelectionLine: hex(0x0F172A, alpha: 0.65),
        chartNoDataFill: hex(0x94A3B8, alpha: 0.18),
        chartSleepBandFill: hex(0x4F46E5, alpha: 0.16),
        chartWorkoutBandFill: hex(0xEA580C, alpha: 0.20),
        timelineLine: hex(0x059669),
        timelineAreaTop: hex(0x059669, alpha: 0.34),
        timelineAreaBottom: hex(0x059669, alpha: 0.02),
        stressZoneCalmFill: hex(0x0891B2, alpha: 0.08),
        stressZoneModerateFill: hex(0xD97706, alpha: 0.08),
        stressZoneHighFill: hex(0xDC2626, alpha: 0.09),
        zone1: hex(0x0284C7),
        zone2: hex(0x059669),
        zone3: hex(0xCA8A04),
        zone4: hex(0xEA580C),
        zone5: hex(0xE11D48),
        mapRouteStroke: hex(0x65C800),
        mapStartPin: hex(0x458F00),
        mapEndPin: hex(0xE11D48),
        hrCurveLine: hex(0xDC2626),
        hrCurveAreaTop: hex(0xDC2626, alpha: 0.30),
        hrCurveAreaBottom: hex(0xDC2626, alpha: 0.02),
        historyReferenceBandFill: hex(0x059669, alpha: 0.12),
        historyGoalLine: hex(0x059669, alpha: 0.82),
        historyBarMuted: hex(0x94A3B8, alpha: 0.35),
        gaugeTrack: hex(0xE2E8F0),
        gaugeTick: hex(0x94A3B8, alpha: 0.72),
        statusGood: hex(0x059669),
        statusLow: hex(0x0284C7),
        statusHigh: hex(0xEA580C),
        statusAlert: hex(0xE11D48),
        statusNeutral: hex(0x64748B),
        chipInactiveBackground: hex(0xFFFFFF, alpha: 0.90),
        chipInactiveBorder: hex(0xCBD5E1, alpha: 0.65),
        modalCloseBackground: hex(0xE2E8F0, alpha: 0.85),
        noteFieldBackground: hex(0xFFFFFF),
        badgeForeground: hex(0xFFFFFF),
        strainStart: hex(0xF5B800),
        strainEnd: hex(0xF97316),
        batteryRingStart: hex(0x65C800),
        batteryRingEnd: hex(0x059669),
        sleepRingStart: hex(0x38BDF8),
        sleepRingEnd: hex(0x6366F1),
        statusActiveMint: hex(0x10B981),
        statusSickAmber: hex(0xF59E0B),
        statusInjuredCoral: hex(0xEF4444),
        statusBreakBlue: hex(0x3B82F6),
        chartNapBandFill: hex(0x6366F1, alpha: 0.16),
        chartSleepBar: hex(0x4F46E5),
        chartWorkoutBar: hex(0xF97316),
        chartNapBar: hex(0x6366F1),
        chargeStripActive: hex(0x22C55E),
        chargeStripTrack: hex(0xCBD5E1, alpha: 0.45),
        chartCurveLime: hex(0x52B700),
        chartCurveAmber: hex(0xEA8C00),
        chatAmbientTop: hex(0xA78BFA, alpha: 0.24),
        chatAmbientMid: hex(0xC4B5FD, alpha: 0.10),
        chatComposerStripBg: hex(0xEDE9FE, alpha: 0.92),
        chatAccent: hex(0x7C3AED),
        chatOrbCore: hex(0xA78BFA),
        chatOrbHalo: hex(0x6366F1, alpha: 0.45),
        biologyYoungStart: hex(0x38BDF8),
        biologyYoungEnd: hex(0x818CF8),
        biologyAlignedStart: hex(0x10B981),
        biologyAlignedEnd: hex(0x06B6D4),
        biologyOlderStart: hex(0xF59E0B),
        biologyOlderEnd: hex(0xF43F5E),
        rangeIndicatorTrack: hex(0xE2E8F0, alpha: 0.85),
        rangeIndicatorTick: hex(0x94A3B8, alpha: 0.65),
        rangeIndicatorDotCenter: hex(0xFFFFFF),
        cardShadow: ShadowStyle(
            color: hex(0x0F172A, alpha: 0.06),
            radius: 12,
            x: 0,
            y: 4
        )
    )

    // MARK: - 2. Escuro (Cinza Grafite / Carvão Elegante — Estilo Apple Moderno)

    static let darkGray = ThemePalette(
        mode: .darkGray,
        backgroundHex: 0x1C1D21,
        outerSectionHex: 0x23252A,
        surfaceHex: 0x292B31,
        surfaceElevatedHex: 0x33363E,
        background: hex(0x1C1D21),
        outerSectionSurface: hex(0x23252A),
        surface: hex(0x292B31),
        surfaceElevated: hex(0x33363E),
        textPrimary: hex(0xF8FAFC),
        textSecondary: hex(0xAEBACB),
        border: hex(0xFFFFFF, alpha: 0.10),
        accent: hex(0x38BDF8),
        accentSoft: hex(0x38BDF8, alpha: 0.18),
        onAccent: hex(0x06101B),
        metricTime: hex(0xFFD60A),
        metricDistance: hex(0x22D3EE),
        metricCalories: hex(0xFF375F),
        metricHeartRate: hex(0xFF453A),
        metricHeroLime: hex(0xA8F724),
        onHeroLime: hex(0x071204),
        metricSleep: hex(0x818CF8),
        metricHRV: hex(0x2EE8A5),
        metricResp: hex(0x38BDF8),
        metricTemp: hex(0xFBBF24),
        metricFatigue: hex(0xFF7A1A),
        sportStrength: hex(0xA78BFA),
        sportYoga: hex(0xC4B5FD),
        arcTrack: hex(0xFFFFFF, alpha: 0.14),
        batteryHigh: hex(0x2EE8A5),
        batteryHighStart: hex(0x10B981),
        batteryHighEnd: hex(0x7CF7C4),
        batteryMedium: hex(0xFF9F0A),
        batteryMediumStart: hex(0xFF6B00),
        batteryMediumEnd: hex(0xFFD60A),
        batteryLow: hex(0xFF453A),
        batteryLowStart: hex(0xFF2D55),
        batteryLowEnd: hex(0xFF758F),
        arcThumbRing: hex(0xFFFFFF, alpha: 0.94),
        stressCalm: hex(0x22D3EE),
        stressModerate: hex(0xFBBF24),
        stressHigh: hex(0xFF453A),
        moodGreat: hex(0x2EE58B),
        moodNormal: hex(0x7C9BFF),
        moodPayAttention: hex(0xFF9F43),
        moodOverload: hex(0xFF4D5A),
        moodFeatureInk: hex(0x161922),
        moodHeartHighlight: hex(0xFFFFFF, alpha: 0.28),
        moodGlassesGlint: hex(0xFFFFFF),
        matrixLow: hex(0xFFD23F),
        matrixNormal: hex(0x5E9EFF),
        matrixHigh: hex(0xFF4D5A),
        matrixEmptyDot: hex(0xFFFFFF, alpha: 0.28),
        matrixFutureRing: hex(0xFFFFFF, alpha: 0.38),
        matrixConnectorLine: hex(0xFFFFFF, alpha: 0.10),
        ringTrack: hex(0x3B3F4A),
        mockBadgeBackground: hex(0xA78BFA, alpha: 0.20),
        mockBadgeForeground: hex(0xDDD6FE),
        liveBadgeBackground: hex(0x2EE8A5, alpha: 0.18),
        liveBadgeForeground: hex(0x6EE7B7),
        errorSoft: hex(0xFF375F, alpha: 0.18),
        errorForeground: hex(0xFDA4AF),
        warningSoft: hex(0xFF7A1A, alpha: 0.18),
        warningForeground: hex(0xFDBA74),
        headerBackground: hex(0x1C1D21, alpha: 0.88),
        skeletonFill: hex(0x3B3F4A),
        glassFallbackTint: hex(0xFFFFFF, alpha: 0.08),
        glassSpecularTop: hex(0xFFFFFF, alpha: 0.30),
        glassSpecularBottom: hex(0xFFFFFF, alpha: 0.07),
        segmentedActivePillFill: hex(0xFFFFFF, alpha: 0.16),
        heroFloatingButtonForeground: hex(0xF8FAFC),
        heroFloatingButtonBorder: hex(0xFFFFFF, alpha: 0.28),
        heroOverlaySecondaryText: hex(0xD5DCE6),
        heroTopScrimColor: hex(0x141519, alpha: 0.42),
        chartGridLine: hex(0xFFFFFF, alpha: 0.12),
        chartAxisLabel: hex(0xA3B1C4),
        chartSelectionLine: hex(0xF8FAFC, alpha: 0.72),
        chartNoDataFill: hex(0x94A3B8, alpha: 0.18),
        chartSleepBandFill: hex(0x818CF8, alpha: 0.18),
        chartWorkoutBandFill: hex(0xFF7A1A, alpha: 0.22),
        timelineLine: hex(0x2EE8A5),
        timelineAreaTop: hex(0x2EE8A5, alpha: 0.36),
        timelineAreaBottom: hex(0x2EE8A5, alpha: 0.02),
        stressZoneCalmFill: hex(0x22D3EE, alpha: 0.09),
        stressZoneModerateFill: hex(0xFBBF24, alpha: 0.09),
        stressZoneHighFill: hex(0xFF453A, alpha: 0.10),
        zone1: hex(0x38BDF8),
        zone2: hex(0x2EE8A5),
        zone3: hex(0xFFD60A),
        zone4: hex(0xFF7A1A),
        zone5: hex(0xFF375F),
        mapRouteStroke: hex(0xA8F724),
        mapStartPin: hex(0xA8F724),
        mapEndPin: hex(0xFF375F),
        hrCurveLine: hex(0xFF375F),
        hrCurveAreaTop: hex(0xFF375F, alpha: 0.34),
        hrCurveAreaBottom: hex(0xFF375F, alpha: 0.02),
        historyReferenceBandFill: hex(0x2EE8A5, alpha: 0.14),
        historyGoalLine: hex(0x2EE8A5, alpha: 0.84),
        historyBarMuted: hex(0x94A3B8, alpha: 0.32),
        gaugeTrack: hex(0x1E2026),
        gaugeTick: hex(0x94A3B8, alpha: 0.55),
        statusGood: hex(0x2EE8A5),
        statusLow: hex(0x38BDF8),
        statusHigh: hex(0xFF7A1A),
        statusAlert: hex(0xFF375F),
        statusNeutral: hex(0xA3B1C4),
        chipInactiveBackground: hex(0x32353D),
        chipInactiveBorder: hex(0xFFFFFF, alpha: 0.10),
        modalCloseBackground: hex(0x363A44, alpha: 0.88),
        noteFieldBackground: hex(0x292B31),
        badgeForeground: hex(0xFFFFFF),
        strainStart: hex(0xFFD60A),
        strainEnd: hex(0xFF7A1A),
        batteryRingStart: hex(0xA8F724),
        batteryRingEnd: hex(0x2EE8A5),
        sleepRingStart: hex(0x5AC8FA),
        sleepRingEnd: hex(0x818CF8),
        statusActiveMint: hex(0x34D399),
        statusSickAmber: hex(0xFBBF24),
        statusInjuredCoral: hex(0xFB7185),
        statusBreakBlue: hex(0x60A5FA),
        chartNapBandFill: hex(0x818CF8, alpha: 0.22),
        chartSleepBar: hex(0x818CF8),
        chartWorkoutBar: hex(0xFF8A2B),
        chartNapBar: hex(0xA5B4FC),
        chargeStripActive: hex(0x34D399),
        chargeStripTrack: hex(0xFFFFFF, alpha: 0.12),
        chartCurveLime: hex(0x8CE82C),
        chartCurveAmber: hex(0xFFA726),
        chatAmbientTop: hex(0x8B5CF6, alpha: 0.26),
        chatAmbientMid: hex(0x6D28D9, alpha: 0.10),
        chatComposerStripBg: hex(0x3B2F63, alpha: 0.62),
        chatAccent: hex(0xA78BFA),
        chatOrbCore: hex(0xC4B5FD),
        chatOrbHalo: hex(0x8B5CF6, alpha: 0.50),
        biologyYoungStart: hex(0x5AC8FA),
        biologyYoungEnd: hex(0xA78BFA),
        biologyAlignedStart: hex(0x2EE8A5),
        biologyAlignedEnd: hex(0x38BDF8),
        biologyOlderStart: hex(0xFBBF24),
        biologyOlderEnd: hex(0xFB7185),
        rangeIndicatorTrack: hex(0x1E2026, alpha: 0.92),
        rangeIndicatorTick: hex(0x94A3B8, alpha: 0.50),
        rangeIndicatorDotCenter: hex(0xF8FAFC),
        cardShadow: ShadowStyle(
            color: hex(0x000000, alpha: 0.24),
            radius: 10,
            x: 0,
            y: 4
        )
    )

    // MARK: - 3. Mega Escuro (Preto Profundo / AMOLED)

    static let megaDark = ThemePalette(
        mode: .megaDark,
        backgroundHex: 0x06080E,
        outerSectionHex: 0x0D111A,
        surfaceHex: 0x121722,
        surfaceElevatedHex: 0x1A2130,
        background: hex(0x06080E),
        outerSectionSurface: hex(0x0D111A),
        surface: hex(0x121722),
        surfaceElevated: hex(0x1A2130),
        textPrimary: hex(0xF8FAFC),
        textSecondary: hex(0x9FB0C6),
        border: hex(0xFFFFFF, alpha: 0.08),
        accent: hex(0x38BDF8),
        accentSoft: hex(0x38BDF8, alpha: 0.16),
        onAccent: hex(0x06101B),
        metricTime: hex(0xFFD60A),
        metricDistance: hex(0x22D3EE),
        metricCalories: hex(0xFF375F),
        metricHeartRate: hex(0xFF453A),
        metricHeroLime: hex(0xA8F724),
        onHeroLime: hex(0x071204),
        metricSleep: hex(0x818CF8),
        metricHRV: hex(0x2EE8A5),
        metricResp: hex(0x38BDF8),
        metricTemp: hex(0xFBBF24),
        metricFatigue: hex(0xFF7A1A),
        sportStrength: hex(0xA78BFA),
        sportYoga: hex(0xC4B5FD),
        arcTrack: hex(0xFFFFFF, alpha: 0.12),
        batteryHigh: hex(0x2EE8A5),
        batteryHighStart: hex(0x10B981),
        batteryHighEnd: hex(0x7CF7C4),
        batteryMedium: hex(0xFF9F0A),
        batteryMediumStart: hex(0xFF6B00),
        batteryMediumEnd: hex(0xFFD60A),
        batteryLow: hex(0xFF453A),
        batteryLowStart: hex(0xFF2D55),
        batteryLowEnd: hex(0xFF758F),
        arcThumbRing: hex(0xFFFFFF, alpha: 0.92),
        stressCalm: hex(0x22D3EE),
        stressModerate: hex(0xFBBF24),
        stressHigh: hex(0xFF453A),
        moodGreat: hex(0x2EE58B),
        moodNormal: hex(0x7C9BFF),
        moodPayAttention: hex(0xFF9F43),
        moodOverload: hex(0xFF4D5A),
        moodFeatureInk: hex(0x161922),
        moodHeartHighlight: hex(0xFFFFFF, alpha: 0.28),
        moodGlassesGlint: hex(0xFFFFFF),
        matrixLow: hex(0xFFD23F),
        matrixNormal: hex(0x5E9EFF),
        matrixHigh: hex(0xFF4D5A),
        matrixEmptyDot: hex(0xFFFFFF, alpha: 0.28),
        matrixFutureRing: hex(0xFFFFFF, alpha: 0.38),
        matrixConnectorLine: hex(0xFFFFFF, alpha: 0.08),
        ringTrack: hex(0x222E42),
        mockBadgeBackground: hex(0xA78BFA, alpha: 0.18),
        mockBadgeForeground: hex(0xDDD6FE),
        liveBadgeBackground: hex(0x2EE8A5, alpha: 0.18),
        liveBadgeForeground: hex(0x6EE7B7),
        errorSoft: hex(0xFF375F, alpha: 0.16),
        errorForeground: hex(0xFDA4AF),
        warningSoft: hex(0xFF7A1A, alpha: 0.16),
        warningForeground: hex(0xFDBA74),
        headerBackground: hex(0x06080E, alpha: 0.88),
        skeletonFill: hex(0x222E42),
        glassFallbackTint: hex(0xFFFFFF, alpha: 0.06),
        glassSpecularTop: hex(0xFFFFFF, alpha: 0.28),
        glassSpecularBottom: hex(0xFFFFFF, alpha: 0.06),
        segmentedActivePillFill: hex(0xFFFFFF, alpha: 0.14),
        heroFloatingButtonForeground: hex(0xF8FAFC),
        heroFloatingButtonBorder: hex(0xFFFFFF, alpha: 0.28),
        heroOverlaySecondaryText: hex(0xCBD5E1),
        heroTopScrimColor: hex(0x04060B, alpha: 0.42),
        chartGridLine: hex(0x334155, alpha: 0.55),
        chartAxisLabel: hex(0x94A3B8),
        chartSelectionLine: hex(0xF8FAFC, alpha: 0.65),
        chartNoDataFill: hex(0x64748B, alpha: 0.18),
        chartSleepBandFill: hex(0x818CF8, alpha: 0.16),
        chartWorkoutBandFill: hex(0xFF7A1A, alpha: 0.20),
        timelineLine: hex(0x2EE8A5),
        timelineAreaTop: hex(0x2EE8A5, alpha: 0.36),
        timelineAreaBottom: hex(0x2EE8A5, alpha: 0.02),
        stressZoneCalmFill: hex(0x22D3EE, alpha: 0.08),
        stressZoneModerateFill: hex(0xFBBF24, alpha: 0.08),
        stressZoneHighFill: hex(0xFF453A, alpha: 0.09),
        zone1: hex(0x38BDF8),
        zone2: hex(0x2EE8A5),
        zone3: hex(0xFFD60A),
        zone4: hex(0xFF7A1A),
        zone5: hex(0xFF375F),
        mapRouteStroke: hex(0xA8F724),
        mapStartPin: hex(0xA8F724),
        mapEndPin: hex(0xFF375F),
        hrCurveLine: hex(0xFF375F),
        hrCurveAreaTop: hex(0xFF375F, alpha: 0.32),
        hrCurveAreaBottom: hex(0xFF375F, alpha: 0.02),
        historyReferenceBandFill: hex(0x2EE8A5, alpha: 0.12),
        historyGoalLine: hex(0x2EE8A5, alpha: 0.82),
        historyBarMuted: hex(0x475569, alpha: 0.35),
        gaugeTrack: hex(0x0D121D),
        gaugeTick: hex(0x475569, alpha: 0.72),
        statusGood: hex(0x2EE8A5),
        statusLow: hex(0x38BDF8),
        statusHigh: hex(0xFF7A1A),
        statusAlert: hex(0xFF375F),
        statusNeutral: hex(0x94A3B8),
        chipInactiveBackground: hex(0x131823),
        chipInactiveBorder: hex(0xFFFFFF, alpha: 0.08),
        modalCloseBackground: hex(0x1E293B, alpha: 0.85),
        noteFieldBackground: hex(0x121722),
        badgeForeground: hex(0xFFFFFF),
        strainStart: hex(0xFFD60A),
        strainEnd: hex(0xFF7A1A),
        batteryRingStart: hex(0xA8F724),
        batteryRingEnd: hex(0x2EE8A5),
        sleepRingStart: hex(0x5AC8FA),
        sleepRingEnd: hex(0x818CF8),
        statusActiveMint: hex(0x34D399),
        statusSickAmber: hex(0xFBBF24),
        statusInjuredCoral: hex(0xFB7185),
        statusBreakBlue: hex(0x60A5FA),
        chartNapBandFill: hex(0x818CF8, alpha: 0.20),
        chartSleepBar: hex(0x818CF8),
        chartWorkoutBar: hex(0xFF8A2B),
        chartNapBar: hex(0xA5B4FC),
        chargeStripActive: hex(0x34D399),
        chargeStripTrack: hex(0xFFFFFF, alpha: 0.10),
        chartCurveLime: hex(0x8CE82C),
        chartCurveAmber: hex(0xFFA726),
        chatAmbientTop: hex(0x7C3AED, alpha: 0.28),
        chatAmbientMid: hex(0x4C1D95, alpha: 0.11),
        chatComposerStripBg: hex(0x261E42, alpha: 0.78),
        chatAccent: hex(0xA78BFA),
        chatOrbCore: hex(0xC4B5FD),
        chatOrbHalo: hex(0x7C3AED, alpha: 0.52),
        biologyYoungStart: hex(0x5AC8FA),
        biologyYoungEnd: hex(0xA78BFA),
        biologyAlignedStart: hex(0x2EE8A5),
        biologyAlignedEnd: hex(0x38BDF8),
        biologyOlderStart: hex(0xFBBF24),
        biologyOlderEnd: hex(0xFB7185),
        rangeIndicatorTrack: hex(0x0D121D, alpha: 0.95),
        rangeIndicatorTick: hex(0x64748B, alpha: 0.58),
        rangeIndicatorDotCenter: hex(0xF8FAFC),
        cardShadow: ShadowStyle(
            color: hex(0x000000, alpha: 0.38),
            radius: 10,
            x: 0,
            y: 4
        )
    )

    // MARK: - 4. 8-Bit (Dark RPG / SNES)

    static let eightBit = ThemePalette(
        mode: .eightBit,
        backgroundHex: 0x121521,
        outerSectionHex: 0x171B2B,
        surfaceHex: 0x1C2233,
        surfaceElevatedHex: 0x252D44,
        background: hex(0x121521),
        outerSectionSurface: hex(0x171B2B),
        surface: hex(0x1C2233),
        surfaceElevated: hex(0x252D44),
        textPrimary: hex(0xF5F7FF),
        textSecondary: hex(0xA6B5D6),
        border: hex(0x3E4E78),
        accent: hex(0x48B8FF),
        accentSoft: hex(0x48B8FF, alpha: 0.20),
        onAccent: hex(0x080A10),
        metricTime: hex(0xFFCC33),
        metricDistance: hex(0x48B8FF),
        metricCalories: hex(0xFF4D5E),
        metricHeartRate: hex(0xFF4D5E),
        metricHeroLime: hex(0x38E57C),
        onHeroLime: hex(0x080A10),
        metricSleep: hex(0x48B8FF),
        metricHRV: hex(0x38E57C),
        metricResp: hex(0x48B8FF),
        metricTemp: hex(0xFFCC33),
        metricFatigue: hex(0xFFCC33),
        sportStrength: hex(0xA578FF),
        sportYoga: hex(0xA578FF),
        arcTrack: hex(0x2C3652),
        batteryHigh: hex(0x38E57C),
        batteryHighStart: hex(0x38E57C),
        batteryHighEnd: hex(0x38E57C),
        batteryMedium: hex(0xFFCC33),
        batteryMediumStart: hex(0xFFCC33),
        batteryMediumEnd: hex(0xFFCC33),
        batteryLow: hex(0xFF4D5E),
        batteryLowStart: hex(0xFF4D5E),
        batteryLowEnd: hex(0xFF4D5E),
        arcThumbRing: hex(0xF5F7FF),
        stressCalm: hex(0x48B8FF),
        stressModerate: hex(0xFFCC33),
        stressHigh: hex(0xFF4D5E),
        moodGreat: hex(0x38E57C),
        moodNormal: hex(0x48B8FF),
        moodPayAttention: hex(0xFFCC33),
        moodOverload: hex(0xFF4D5E),
        moodFeatureInk: hex(0x080A10),
        moodHeartHighlight: hex(0xFFFFFF, alpha: 0.30),
        moodGlassesGlint: hex(0xFFFFFF),
        matrixLow: hex(0xFFCC33),
        matrixNormal: hex(0x48B8FF),
        matrixHigh: hex(0xFF4D5E),
        matrixEmptyDot: hex(0x7B8EB8, alpha: 0.45),
        matrixFutureRing: hex(0x7B8EB8, alpha: 0.60),
        matrixConnectorLine: hex(0x3E4E78, alpha: 0.55),
        ringTrack: hex(0x2B3550),
        mockBadgeBackground: hex(0xA578FF, alpha: 0.24),
        mockBadgeForeground: hex(0xD8C2FF),
        liveBadgeBackground: hex(0x38E57C, alpha: 0.22),
        liveBadgeForeground: hex(0x38E57C),
        errorSoft: hex(0xFF4D5E, alpha: 0.20),
        errorForeground: hex(0xFF4D5E),
        warningSoft: hex(0xFFCC33, alpha: 0.20),
        warningForeground: hex(0xFFCC33),
        headerBackground: hex(0x121521),
        skeletonFill: hex(0x2B3550),
        glassFallbackTint: hex(0x252D44),
        glassSpecularTop: hex(0x3E4E78),
        glassSpecularBottom: hex(0x080A10),
        segmentedActivePillFill: hex(0x3E4E78),
        heroFloatingButtonForeground: hex(0xF5F7FF),
        heroFloatingButtonBorder: hex(0x3E4E78),
        heroOverlaySecondaryText: hex(0xC8D4EE),
        heroTopScrimColor: hex(0x080A10, alpha: 0.50),
        chartGridLine: hex(0x3E4E78, alpha: 0.55),
        chartAxisLabel: hex(0xA6B5D6),
        chartSelectionLine: hex(0xFFCC33),
        chartNoDataFill: hex(0x3E4E78, alpha: 0.22),
        chartSleepBandFill: hex(0x48B8FF, alpha: 0.18),
        chartWorkoutBandFill: hex(0xFFCC33, alpha: 0.20),
        timelineLine: hex(0x38E57C),
        timelineAreaTop: hex(0x38E57C, alpha: 0.30),
        timelineAreaBottom: hex(0x38E57C, alpha: 0.04),
        stressZoneCalmFill: hex(0x48B8FF, alpha: 0.10),
        stressZoneModerateFill: hex(0xFFCC33, alpha: 0.10),
        stressZoneHighFill: hex(0xFF4D5E, alpha: 0.11),
        zone1: hex(0x48B8FF),
        zone2: hex(0x38E57C),
        zone3: hex(0xFFCC33),
        zone4: hex(0xFF9F1C),
        zone5: hex(0xFF4D5E),
        mapRouteStroke: hex(0x38E57C),
        mapStartPin: hex(0x38E57C),
        mapEndPin: hex(0xFF4D5E),
        hrCurveLine: hex(0xFF4D5E),
        hrCurveAreaTop: hex(0xFF4D5E, alpha: 0.28),
        hrCurveAreaBottom: hex(0xFF4D5E, alpha: 0.04),
        historyReferenceBandFill: hex(0x38E57C, alpha: 0.16),
        historyGoalLine: hex(0x38E57C),
        historyBarMuted: hex(0x3E4E78, alpha: 0.45),
        gaugeTrack: hex(0x121521),
        gaugeTick: hex(0x5A6E9E),
        statusGood: hex(0x38E57C),
        statusLow: hex(0x48B8FF),
        statusHigh: hex(0xFFCC33),
        statusAlert: hex(0xFF4D5E),
        statusNeutral: hex(0xA6B5D6),
        chipInactiveBackground: hex(0x252D44),
        chipInactiveBorder: hex(0x3E4E78),
        modalCloseBackground: hex(0x252D44),
        noteFieldBackground: hex(0x1C2233),
        badgeForeground: hex(0x080A10),
        strainStart: hex(0xFFCC33),
        strainEnd: hex(0xFFCC33),
        batteryRingStart: hex(0x38E57C),
        batteryRingEnd: hex(0x38E57C),
        sleepRingStart: hex(0x48B8FF),
        sleepRingEnd: hex(0x48B8FF),
        statusActiveMint: hex(0x38E57C),
        statusSickAmber: hex(0xFFCC33),
        statusInjuredCoral: hex(0xFF4D5E),
        statusBreakBlue: hex(0x48B8FF),
        chartNapBandFill: hex(0xA578FF, alpha: 0.22),
        chartSleepBar: hex(0x48B8FF),
        chartWorkoutBar: hex(0xFFCC33),
        chartNapBar: hex(0xA578FF),
        chargeStripActive: hex(0x38E57C),
        chargeStripTrack: hex(0x2B3550),
        chartCurveLime: hex(0x38E57C),
        chartCurveAmber: hex(0xFFCC33),
        chatAmbientTop: hex(0xA578FF, alpha: 0.22),
        chatAmbientMid: hex(0x252D44, alpha: 0.16),
        chatComposerStripBg: hex(0x252D44),
        chatAccent: hex(0xA578FF),
        chatOrbCore: hex(0xA578FF),
        chatOrbHalo: hex(0xA578FF, alpha: 0.40),
        biologyYoungStart: hex(0xA578FF),
        biologyYoungEnd: hex(0xA578FF),
        biologyAlignedStart: hex(0x38E57C),
        biologyAlignedEnd: hex(0x38E57C),
        biologyOlderStart: hex(0xFFCC33),
        biologyOlderEnd: hex(0xFF4D5E),
        rangeIndicatorTrack: hex(0x121521),
        rangeIndicatorTick: hex(0x5A6E9E),
        rangeIndicatorDotCenter: hex(0xF5F7FF),
        cardShadow: ShadowStyle(
            color: hex(0x080A10, alpha: 0.95),
            radius: 0,
            x: 3,
            y: 3
        )
    )

    // MARK: - 5. Pit Wall F1 (Telemetria Motorsport / Carbon Graphite)

    static let pitWall = ThemePalette(
        mode: .pitWall,
        backgroundHex: 0x0B0D11,
        outerSectionHex: 0x10141C,
        surfaceHex: 0x141820,
        surfaceElevatedHex: 0x1B202B,
        background: hex(0x0B0D11),
        outerSectionSurface: hex(0x10141C),
        surface: hex(0x141820),
        surfaceElevated: hex(0x1B202B),
        textPrimary: hex(0xF3F6FA),
        textSecondary: hex(0x8D9BB0),
        border: hex(0x2A3548),
        accent: hex(0x00E5FF),
        accentSoft: hex(0x00E5FF, alpha: 0.16),
        onAccent: hex(0x071018),
        metricTime: hex(0xFFD12E),
        metricDistance: hex(0x00E5FF),
        metricCalories: hex(0xFF4D2E),
        metricHeartRate: hex(0xFF4D2E),
        metricHeroLime: hex(0x22E584),
        onHeroLime: hex(0x07120B),
        metricSleep: hex(0x38BDF8),
        metricHRV: hex(0x22E584),
        metricResp: hex(0x00E5FF),
        metricTemp: hex(0xFFD12E),
        metricFatigue: hex(0xFF7A2F),
        sportStrength: hex(0x00E5FF),
        sportYoga: hex(0x38BDF8),
        arcTrack: hex(0x202836),
        batteryHigh: hex(0x22E584),
        batteryHighStart: hex(0x00E5FF),
        batteryHighEnd: hex(0x22E584),
        batteryMedium: hex(0xFFD12E),
        batteryMediumStart: hex(0xFF8A1F),
        batteryMediumEnd: hex(0xFFD12E),
        batteryLow: hex(0xFF4D2E),
        batteryLowStart: hex(0xDC2626),
        batteryLowEnd: hex(0xFF4D2E),
        arcThumbRing: hex(0xF3F6FA),
        stressCalm: hex(0x00E5FF),
        stressModerate: hex(0xFFD12E),
        stressHigh: hex(0xFF4D2E),
        moodGreat: hex(0x22E584),
        moodNormal: hex(0x00E5FF),
        moodPayAttention: hex(0xFFD12E),
        moodOverload: hex(0xFF4D2E),
        moodFeatureInk: hex(0x0B0D11),
        moodHeartHighlight: hex(0xFFFFFF, alpha: 0.28),
        moodGlassesGlint: hex(0xFFFFFF),
        matrixLow: hex(0x22E584),
        matrixNormal: hex(0x00E5FF),
        matrixHigh: hex(0xFF4D2E),
        matrixEmptyDot: hex(0x6C7B93, alpha: 0.42),
        matrixFutureRing: hex(0x6C7B93, alpha: 0.56),
        matrixConnectorLine: hex(0x2A3548, alpha: 0.65),
        ringTrack: hex(0x232B3A),
        mockBadgeBackground: hex(0x00E5FF, alpha: 0.16),
        mockBadgeForeground: hex(0x7CF4FF),
        liveBadgeBackground: hex(0x22E584, alpha: 0.18),
        liveBadgeForeground: hex(0x22E584),
        errorSoft: hex(0xFF4D2E, alpha: 0.18),
        errorForeground: hex(0xFF6E54),
        warningSoft: hex(0xFFD12E, alpha: 0.16),
        warningForeground: hex(0xFFD12E),
        headerBackground: hex(0x0B0D11, alpha: 0.94),
        skeletonFill: hex(0x1E2532),
        glassFallbackTint: hex(0x1B202B, alpha: 0.92),
        glassSpecularTop: hex(0x00E5FF, alpha: 0.38),
        glassSpecularBottom: hex(0x2A3548, alpha: 0.85),
        segmentedActivePillFill: hex(0x00E5FF, alpha: 0.20),
        heroFloatingButtonForeground: hex(0xF3F6FA),
        heroFloatingButtonBorder: hex(0x00E5FF, alpha: 0.40),
        heroOverlaySecondaryText: hex(0xB9C6D8),
        heroTopScrimColor: hex(0x07090C, alpha: 0.52),
        chartGridLine: hex(0x2A3548, alpha: 0.65),
        chartAxisLabel: hex(0x8D9BB0),
        chartSelectionLine: hex(0x00E5FF, alpha: 0.90),
        chartNoDataFill: hex(0x334155, alpha: 0.20),
        chartSleepBandFill: hex(0x00E5FF, alpha: 0.12),
        chartWorkoutBandFill: hex(0xFF4D2E, alpha: 0.15),
        timelineLine: hex(0x00E5FF),
        timelineAreaTop: hex(0x00E5FF, alpha: 0.28),
        timelineAreaBottom: hex(0x00E5FF, alpha: 0.02),
        stressZoneCalmFill: hex(0x00E5FF, alpha: 0.08),
        stressZoneModerateFill: hex(0xFFD12E, alpha: 0.08),
        stressZoneHighFill: hex(0xFF4D2E, alpha: 0.10),
        zone1: hex(0x00E5FF),
        zone2: hex(0x22E584),
        zone3: hex(0xFFD12E),
        zone4: hex(0xFF8A1F),
        zone5: hex(0xFF4D2E),
        mapRouteStroke: hex(0x00E5FF),
        mapStartPin: hex(0x22E584),
        mapEndPin: hex(0xFF4D2E),
        hrCurveLine: hex(0xFF4D2E),
        hrCurveAreaTop: hex(0xFF4D2E, alpha: 0.30),
        hrCurveAreaBottom: hex(0xFF4D2E, alpha: 0.02),
        historyReferenceBandFill: hex(0x22E584, alpha: 0.14),
        historyGoalLine: hex(0x22E584, alpha: 0.88),
        historyBarMuted: hex(0x334155, alpha: 0.45),
        gaugeTrack: hex(0x0F131B),
        gaugeTick: hex(0x475569, alpha: 0.72),
        statusGood: hex(0x22E584),
        statusLow: hex(0x00E5FF),
        statusHigh: hex(0xFFD12E),
        statusAlert: hex(0xFF4D2E),
        statusNeutral: hex(0x8D9BB0),
        chipInactiveBackground: hex(0x181D27),
        chipInactiveBorder: hex(0x2A3548),
        modalCloseBackground: hex(0x1B202B),
        noteFieldBackground: hex(0x141820),
        badgeForeground: hex(0x071018),
        strainStart: hex(0xFFD12E),
        strainEnd: hex(0xFF4D2E),
        batteryRingStart: hex(0x00E5FF),
        batteryRingEnd: hex(0x22E584),
        sleepRingStart: hex(0x38BDF8),
        sleepRingEnd: hex(0x00E5FF),
        statusActiveMint: hex(0x22E584),
        statusSickAmber: hex(0xFFD12E),
        statusInjuredCoral: hex(0xFF4D2E),
        statusBreakBlue: hex(0x00E5FF),
        chartNapBandFill: hex(0x22E584, alpha: 0.14),
        chartSleepBar: hex(0x00E5FF),
        chartWorkoutBar: hex(0xFF4D2E),
        chartNapBar: hex(0x22E584),
        chargeStripActive: hex(0x22E584),
        chargeStripTrack: hex(0x202836),
        chartCurveLime: hex(0x22E584),
        chartCurveAmber: hex(0xFFD12E),
        chatAmbientTop: hex(0x00E5FF, alpha: 0.20),
        chatAmbientMid: hex(0xFF4D2E, alpha: 0.08),
        chatComposerStripBg: hex(0x181E2B),
        chatAccent: hex(0x00E5FF),
        chatOrbCore: hex(0x00E5FF),
        chatOrbHalo: hex(0x00E5FF, alpha: 0.42),
        biologyYoungStart: hex(0x00E5FF),
        biologyYoungEnd: hex(0x22E584),
        biologyAlignedStart: hex(0x22E584),
        biologyAlignedEnd: hex(0x00E5FF),
        biologyOlderStart: hex(0xFFD12E),
        biologyOlderEnd: hex(0xFF4D2E),
        rangeIndicatorTrack: hex(0x0F131B),
        rangeIndicatorTick: hex(0x64748B, alpha: 0.65),
        rangeIndicatorDotCenter: hex(0xF3F6FA),
        cardShadow: ShadowStyle(
            color: hex(0x000000, alpha: 0.44),
            radius: 10,
            x: 0,
            y: 4
        )
    )

    // MARK: - 6. Solarpunk (Terrário Bio-Lab / Estufa Botânica de Vidro & Latão)

    static let solarpunk = ThemePalette(
        mode: .solarpunk,
        backgroundHex: 0x0B1712,
        outerSectionHex: 0x0F1F18,
        surfaceHex: 0x13241C,
        surfaceElevatedHex: 0x1A3126,
        background: hex(0x0B1712),
        outerSectionSurface: hex(0x0F1F18),
        surface: hex(0x13241C),
        surfaceElevated: hex(0x1A3126),
        textPrimary: hex(0xF3F7F2),
        textSecondary: hex(0xA6BEB0),
        border: hex(0xC88A3E, alpha: 0.55),
        accent: hex(0x34D399),
        accentSoft: hex(0x34D399, alpha: 0.16),
        onAccent: hex(0x07140E),
        metricTime: hex(0xFBBF24),
        metricDistance: hex(0x38BDF8),
        metricCalories: hex(0xE86A4A),
        metricHeartRate: hex(0xE86A4A),
        metricHeroLime: hex(0x34D399),
        onHeroLime: hex(0x07140E),
        metricSleep: hex(0x38BDF8),
        metricHRV: hex(0x34D399),
        metricResp: hex(0x38BDF8),
        metricTemp: hex(0xFBBF24),
        metricFatigue: hex(0xE86A4A),
        sportStrength: hex(0xC88A3E),
        sportYoga: hex(0x34D399),
        arcTrack: hex(0x1E382C),
        batteryHigh: hex(0x34D399),
        batteryHighStart: hex(0x10B981),
        batteryHighEnd: hex(0x6EE7B7),
        batteryMedium: hex(0xFBBF24),
        batteryMediumStart: hex(0xC88A3E),
        batteryMediumEnd: hex(0xFBBF24),
        batteryLow: hex(0xE86A4A),
        batteryLowStart: hex(0xD95338),
        batteryLowEnd: hex(0xF08B6E),
        arcThumbRing: hex(0xF3F7F2),
        stressCalm: hex(0x38BDF8),
        stressModerate: hex(0xFBBF24),
        stressHigh: hex(0xE86A4A),
        moodGreat: hex(0x34D399),
        moodNormal: hex(0x38BDF8),
        moodPayAttention: hex(0xFBBF24),
        moodOverload: hex(0xE86A4A),
        moodFeatureInk: hex(0x0B1712),
        moodHeartHighlight: hex(0xFFFFFF, alpha: 0.30),
        moodGlassesGlint: hex(0xFFFFFF),
        matrixLow: hex(0x34D399),
        matrixNormal: hex(0x38BDF8),
        matrixHigh: hex(0xE86A4A),
        matrixEmptyDot: hex(0x88A596, alpha: 0.42),
        matrixFutureRing: hex(0xC88A3E, alpha: 0.50),
        matrixConnectorLine: hex(0xC88A3E, alpha: 0.28),
        ringTrack: hex(0x1E362B),
        mockBadgeBackground: hex(0xC88A3E, alpha: 0.20),
        mockBadgeForeground: hex(0xFBBF24),
        liveBadgeBackground: hex(0x34D399, alpha: 0.18),
        liveBadgeForeground: hex(0x34D399),
        errorSoft: hex(0xE86A4A, alpha: 0.18),
        errorForeground: hex(0xF28C72),
        warningSoft: hex(0xFBBF24, alpha: 0.16),
        warningForeground: hex(0xFBBF24),
        headerBackground: hex(0x0B1712, alpha: 0.94),
        skeletonFill: hex(0x1D3329),
        glassFallbackTint: hex(0x1A3126, alpha: 0.90),
        glassSpecularTop: hex(0xC88A3E, alpha: 0.52),
        glassSpecularBottom: hex(0x34D399, alpha: 0.22),
        segmentedActivePillFill: hex(0x34D399, alpha: 0.22),
        heroFloatingButtonForeground: hex(0xF3F7F2),
        heroFloatingButtonBorder: hex(0xC88A3E, alpha: 0.58),
        heroOverlaySecondaryText: hex(0xCBDAD1),
        heroTopScrimColor: hex(0x07110D, alpha: 0.52),
        chartGridLine: hex(0xC88A3E, alpha: 0.24),
        chartAxisLabel: hex(0xA6BEB0),
        chartSelectionLine: hex(0xC88A3E, alpha: 0.88),
        chartNoDataFill: hex(0x284336, alpha: 0.24),
        chartSleepBandFill: hex(0x38BDF8, alpha: 0.13),
        chartWorkoutBandFill: hex(0xFBBF24, alpha: 0.15),
        timelineLine: hex(0x34D399),
        timelineAreaTop: hex(0x34D399, alpha: 0.30),
        timelineAreaBottom: hex(0x38BDF8, alpha: 0.03),
        stressZoneCalmFill: hex(0x38BDF8, alpha: 0.08),
        stressZoneModerateFill: hex(0xFBBF24, alpha: 0.08),
        stressZoneHighFill: hex(0xE86A4A, alpha: 0.10),
        zone1: hex(0x38BDF8),
        zone2: hex(0x34D399),
        zone3: hex(0xFBBF24),
        zone4: hex(0xC88A3E),
        zone5: hex(0xE86A4A),
        mapRouteStroke: hex(0x34D399),
        mapStartPin: hex(0x34D399),
        mapEndPin: hex(0xE86A4A),
        hrCurveLine: hex(0xE86A4A),
        hrCurveAreaTop: hex(0xE86A4A, alpha: 0.28),
        hrCurveAreaBottom: hex(0xE86A4A, alpha: 0.02),
        historyReferenceBandFill: hex(0x34D399, alpha: 0.14),
        historyGoalLine: hex(0xC88A3E, alpha: 0.88),
        historyBarMuted: hex(0x2B4437, alpha: 0.48),
        gaugeTrack: hex(0x0E1D17),
        gaugeTick: hex(0xC88A3E, alpha: 0.60),
        statusGood: hex(0x34D399),
        statusLow: hex(0x38BDF8),
        statusHigh: hex(0xFBBF24),
        statusAlert: hex(0xE86A4A),
        statusNeutral: hex(0xA6BEB0),
        chipInactiveBackground: hex(0x172B22),
        chipInactiveBorder: hex(0xC88A3E, alpha: 0.42),
        modalCloseBackground: hex(0x1A3126),
        noteFieldBackground: hex(0x13241C),
        badgeForeground: hex(0x07140E),
        strainStart: hex(0xFBBF24),
        strainEnd: hex(0xE86A4A),
        batteryRingStart: hex(0x34D399),
        batteryRingEnd: hex(0xFBBF24),
        sleepRingStart: hex(0x38BDF8),
        sleepRingEnd: hex(0x34D399),
        statusActiveMint: hex(0x34D399),
        statusSickAmber: hex(0xFBBF24),
        statusInjuredCoral: hex(0xE86A4A),
        statusBreakBlue: hex(0x38BDF8),
        chartNapBandFill: hex(0x34D399, alpha: 0.14),
        chartSleepBar: hex(0x38BDF8),
        chartWorkoutBar: hex(0xE86A4A),
        chartNapBar: hex(0x34D399),
        chargeStripActive: hex(0x34D399),
        chargeStripTrack: hex(0x1E362B),
        chartCurveLime: hex(0x34D399),
        chartCurveAmber: hex(0xFBBF24),
        chatAmbientTop: hex(0x34D399, alpha: 0.22),
        chatAmbientMid: hex(0xC88A3E, alpha: 0.09),
        chatComposerStripBg: hex(0x172D23),
        chatAccent: hex(0x34D399),
        chatOrbCore: hex(0x34D399),
        chatOrbHalo: hex(0xFBBF24, alpha: 0.42),
        biologyYoungStart: hex(0x34D399),
        biologyYoungEnd: hex(0x38BDF8),
        biologyAlignedStart: hex(0x34D399),
        biologyAlignedEnd: hex(0xFBBF24),
        biologyOlderStart: hex(0xFBBF24),
        biologyOlderEnd: hex(0xE86A4A),
        rangeIndicatorTrack: hex(0x0D1B15),
        rangeIndicatorTick: hex(0xC88A3E, alpha: 0.65),
        rangeIndicatorDotCenter: hex(0xF3F7F2),
        cardShadow: ShadowStyle(
            color: hex(0x020A07, alpha: 0.44),
            radius: 10,
            x: 0,
            y: 4
        )
    )

    // MARK: - 7. Art Déco 1920 (Obsidiana, Ouro Champanhe, Esmeralda Pavão, Safira & Marfim)

    static let artDeco = ThemePalette(
        mode: .artDeco,
        backgroundHex: 0x09090C,
        outerSectionHex: 0x0E0F14,
        surfaceHex: 0x121319,
        surfaceElevatedHex: 0x1A1C25,
        background: hex(0x09090C),
        outerSectionSurface: hex(0x0E0F14),
        surface: hex(0x121319),
        surfaceElevated: hex(0x1A1C25),
        textPrimary: hex(0xF5EFE0),
        textSecondary: hex(0xB8AE9A),
        border: hex(0xD4AF37, alpha: 0.65),
        accent: hex(0xD4AF37),
        accentSoft: hex(0xD4AF37, alpha: 0.16),
        onAccent: hex(0x09090C),
        metricTime: hex(0xD4AF37),
        metricDistance: hex(0x60A5FA),
        metricCalories: hex(0xD64550),
        metricHeartRate: hex(0xD64550),
        metricHeroLime: hex(0x2DD4BF),
        onHeroLime: hex(0x09090C),
        metricSleep: hex(0x60A5FA),
        metricHRV: hex(0x2DD4BF),
        metricResp: hex(0x2DD4BF),
        metricTemp: hex(0xF59E0B),
        metricFatigue: hex(0xF59E0B),
        sportStrength: hex(0xD4AF37),
        sportYoga: hex(0x60A5FA),
        arcTrack: hex(0x1F222E),
        batteryHigh: hex(0x2DD4BF),
        batteryHighStart: hex(0x0D9488),
        batteryHighEnd: hex(0xD4AF37),
        batteryMedium: hex(0xF59E0B),
        batteryMediumStart: hex(0xD4AF37),
        batteryMediumEnd: hex(0xF59E0B),
        batteryLow: hex(0xD64550),
        batteryLowStart: hex(0xB91C1C),
        batteryLowEnd: hex(0xD64550),
        arcThumbRing: hex(0xD4AF37),
        stressCalm: hex(0x2DD4BF),
        stressModerate: hex(0xF59E0B),
        stressHigh: hex(0xD64550),
        moodGreat: hex(0x2DD4BF),
        moodNormal: hex(0x60A5FA),
        moodPayAttention: hex(0xF59E0B),
        moodOverload: hex(0xD64550),
        moodFeatureInk: hex(0x09090C),
        moodHeartHighlight: hex(0xF3DE8A, alpha: 0.36),
        moodGlassesGlint: hex(0xF5EFE0),
        matrixLow: hex(0x2DD4BF),
        matrixNormal: hex(0x60A5FA),
        matrixHigh: hex(0xD64550),
        matrixEmptyDot: hex(0xD4AF37, alpha: 0.28),
        matrixFutureRing: hex(0xD4AF37, alpha: 0.44),
        matrixConnectorLine: hex(0xD4AF37, alpha: 0.14),
        ringTrack: hex(0x1E212B),
        mockBadgeBackground: hex(0xD4AF37, alpha: 0.16),
        mockBadgeForeground: hex(0xF3DE8A),
        liveBadgeBackground: hex(0x0D9488, alpha: 0.22),
        liveBadgeForeground: hex(0x2DD4BF),
        errorSoft: hex(0xD64550, alpha: 0.18),
        errorForeground: hex(0xFDA4AF),
        warningSoft: hex(0xF59E0B, alpha: 0.18),
        warningForeground: hex(0xFCD34D),
        headerBackground: hex(0x09090C, alpha: 0.92),
        skeletonFill: hex(0x1F222E),
        glassFallbackTint: hex(0x121319, alpha: 0.92),
        glassSpecularTop: hex(0xD4AF37, alpha: 0.50),
        glassSpecularBottom: hex(0xD4AF37, alpha: 0.14),
        segmentedActivePillFill: hex(0xD4AF37, alpha: 0.22),
        heroFloatingButtonForeground: hex(0xF5EFE0),
        heroFloatingButtonBorder: hex(0xD4AF37, alpha: 0.65),
        heroOverlaySecondaryText: hex(0xE6DCC4),
        heroTopScrimColor: hex(0x09090C, alpha: 0.56),
        chartGridLine: hex(0xD4AF37, alpha: 0.14),
        chartAxisLabel: hex(0xB8AE9A),
        chartSelectionLine: hex(0xD4AF37, alpha: 0.92),
        chartNoDataFill: hex(0x232634, alpha: 0.35),
        chartSleepBandFill: hex(0x3B82F6, alpha: 0.16),
        chartWorkoutBandFill: hex(0xF59E0B, alpha: 0.18),
        timelineLine: hex(0x2DD4BF),
        timelineAreaTop: hex(0x0D9488, alpha: 0.34),
        timelineAreaBottom: hex(0xD4AF37, alpha: 0.03),
        stressZoneCalmFill: hex(0x0D9488, alpha: 0.09),
        stressZoneModerateFill: hex(0xF59E0B, alpha: 0.09),
        stressZoneHighFill: hex(0xD64550, alpha: 0.10),
        zone1: hex(0x60A5FA),
        zone2: hex(0x2DD4BF),
        zone3: hex(0xD4AF37),
        zone4: hex(0xF59E0B),
        zone5: hex(0xD64550),
        mapRouteStroke: hex(0xD4AF37),
        mapStartPin: hex(0x2DD4BF),
        mapEndPin: hex(0xD64550),
        hrCurveLine: hex(0xD64550),
        hrCurveAreaTop: hex(0xD64550, alpha: 0.32),
        hrCurveAreaBottom: hex(0xD4AF37, alpha: 0.03),
        historyReferenceBandFill: hex(0x0D9488, alpha: 0.14),
        historyGoalLine: hex(0xD4AF37, alpha: 0.88),
        historyBarMuted: hex(0x2A2D3A, alpha: 0.55),
        gaugeTrack: hex(0x0D0E14),
        gaugeTick: hex(0xD4AF37, alpha: 0.68),
        statusGood: hex(0x2DD4BF),
        statusLow: hex(0x60A5FA),
        statusHigh: hex(0xF59E0B),
        statusAlert: hex(0xD64550),
        statusNeutral: hex(0xB8AE9A),
        chipInactiveBackground: hex(0x161820),
        chipInactiveBorder: hex(0xD4AF37, alpha: 0.42),
        modalCloseBackground: hex(0x1A1C25),
        noteFieldBackground: hex(0x121319),
        badgeForeground: hex(0x09090C),
        strainStart: hex(0xF59E0B),
        strainEnd: hex(0xD4AF37),
        batteryRingStart: hex(0x0D9488),
        batteryRingEnd: hex(0x2DD4BF),
        sleepRingStart: hex(0x3B82F6),
        sleepRingEnd: hex(0x60A5FA),
        statusActiveMint: hex(0x2DD4BF),
        statusSickAmber: hex(0xF59E0B),
        statusInjuredCoral: hex(0xD64550),
        statusBreakBlue: hex(0x60A5FA),
        chartNapBandFill: hex(0x3B82F6, alpha: 0.16),
        chartSleepBar: hex(0x60A5FA),
        chartWorkoutBar: hex(0xF59E0B),
        chartNapBar: hex(0x3B82F6),
        chargeStripActive: hex(0x2DD4BF),
        chargeStripTrack: hex(0x1F222E),
        chartCurveLime: hex(0x2DD4BF),
        chartCurveAmber: hex(0xD4AF37),
        chatAmbientTop: hex(0xD4AF37, alpha: 0.20),
        chatAmbientMid: hex(0x0D9488, alpha: 0.10),
        chatComposerStripBg: hex(0x171922),
        chatAccent: hex(0xD4AF37),
        chatOrbCore: hex(0xF3DE8A),
        chatOrbHalo: hex(0xD4AF37, alpha: 0.44),
        biologyYoungStart: hex(0x2DD4BF),
        biologyYoungEnd: hex(0xD4AF37),
        biologyAlignedStart: hex(0x0D9488),
        biologyAlignedEnd: hex(0xD4AF37),
        biologyOlderStart: hex(0xF59E0B),
        biologyOlderEnd: hex(0xD64550),
        rangeIndicatorTrack: hex(0x0A0B10),
        rangeIndicatorTick: hex(0xD4AF37, alpha: 0.72),
        rangeIndicatorDotCenter: hex(0xF3DE8A),
        cardShadow: ShadowStyle(
            color: hex(0x000000, alpha: 0.54),
            radius: 10,
            x: 0,
            y: 4
        )
    )

    // MARK: - 8. Califórnia Surf 70 (Índigo Crepúsculo, Laranja Pôr do Sol, Mostarda, Turquesa & Creme)

    static let californiaSurf = ThemePalette(
        mode: .californiaSurf,
        backgroundHex: 0x161221,
        outerSectionHex: 0x1B1628,
        surfaceHex: 0x211B2E,
        surfaceElevatedHex: 0x2B233D,
        background: hex(0x161221),
        outerSectionSurface: hex(0x1B1628),
        surface: hex(0x211B2E),
        surfaceElevated: hex(0x2B233D),
        textPrimary: hex(0xFAF3E6),
        textSecondary: hex(0xC9B8A6),
        border: hex(0xFF6B35, alpha: 0.42),
        accent: hex(0xFF6B35),
        accentSoft: hex(0xFF6B35, alpha: 0.16),
        onAccent: hex(0x161221),
        metricTime: hex(0xFF6B35),
        metricDistance: hex(0x2EC4B6),
        metricCalories: hex(0xF7B538),
        metricHeartRate: hex(0xFF5A36),
        metricHeroLime: hex(0x34D399),
        onHeroLime: hex(0x161221),
        metricSleep: hex(0x2EC4B6),
        metricHRV: hex(0x2EC4B6),
        metricResp: hex(0x2EC4B6),
        metricTemp: hex(0xF7B538),
        metricFatigue: hex(0xFF6B35),
        sportStrength: hex(0xFF6B35),
        sportYoga: hex(0x2EC4B6),
        arcTrack: hex(0x342A4A),
        batteryHigh: hex(0x34D399),
        batteryHighStart: hex(0x1FA77A),
        batteryHighEnd: hex(0x34D399),
        batteryMedium: hex(0xF7B538),
        batteryMediumStart: hex(0xF7B538),
        batteryMediumEnd: hex(0xFF6B35),
        batteryLow: hex(0xFF5A36),
        batteryLowStart: hex(0xD9431F),
        batteryLowEnd: hex(0xFF5A36),
        arcThumbRing: hex(0xFF6B35),
        stressCalm: hex(0x34D399),
        stressModerate: hex(0xF7B538),
        stressHigh: hex(0xFF5A36),
        moodGreat: hex(0x34D399),
        moodNormal: hex(0x2EC4B6),
        moodPayAttention: hex(0xF7B538),
        moodOverload: hex(0xFF5A36),
        moodFeatureInk: hex(0x161221),
        moodHeartHighlight: hex(0xFFD27A, alpha: 0.36),
        moodGlassesGlint: hex(0xFAF3E6),
        matrixLow: hex(0x34D399),
        matrixNormal: hex(0x2EC4B6),
        matrixHigh: hex(0xFF5A36),
        matrixEmptyDot: hex(0xF7B538, alpha: 0.28),
        matrixFutureRing: hex(0xF7B538, alpha: 0.44),
        matrixConnectorLine: hex(0xF7B538, alpha: 0.14),
        ringTrack: hex(0x30273F),
        mockBadgeBackground: hex(0xF7B538, alpha: 0.16),
        mockBadgeForeground: hex(0xFFD27A),
        liveBadgeBackground: hex(0x34D399, alpha: 0.20),
        liveBadgeForeground: hex(0x34D399),
        errorSoft: hex(0xFF5A36, alpha: 0.18),
        errorForeground: hex(0xFFA59B),
        warningSoft: hex(0xF7B538, alpha: 0.18),
        warningForeground: hex(0xFFD27A),
        headerBackground: hex(0x161221, alpha: 0.92),
        skeletonFill: hex(0x342A4A),
        glassFallbackTint: hex(0x211B2E, alpha: 0.92),
        glassSpecularTop: hex(0xF7B538, alpha: 0.50),
        glassSpecularBottom: hex(0xF7B538, alpha: 0.14),
        segmentedActivePillFill: hex(0xF7B538, alpha: 0.22),
        heroFloatingButtonForeground: hex(0xFAF3E6),
        heroFloatingButtonBorder: hex(0xF7B538, alpha: 0.65),
        heroOverlaySecondaryText: hex(0xF2E2C4),
        heroTopScrimColor: hex(0x161221, alpha: 0.56),
        chartGridLine: hex(0xF7B538, alpha: 0.14),
        chartAxisLabel: hex(0xC9B8A6),
        chartSelectionLine: hex(0xFF6B35, alpha: 0.92),
        chartNoDataFill: hex(0x372D4C, alpha: 0.35),
        chartSleepBandFill: hex(0x1A9E93, alpha: 0.16),
        chartWorkoutBandFill: hex(0xF7B538, alpha: 0.18),
        timelineLine: hex(0x2EC4B6),
        timelineAreaTop: hex(0x1A9E93, alpha: 0.34),
        timelineAreaBottom: hex(0xF7B538, alpha: 0.03),
        stressZoneCalmFill: hex(0x34D399, alpha: 0.09),
        stressZoneModerateFill: hex(0xF7B538, alpha: 0.09),
        stressZoneHighFill: hex(0xFF5A36, alpha: 0.10),
        zone1: hex(0x2EC4B6),
        zone2: hex(0x34D399),
        zone3: hex(0xF7B538),
        zone4: hex(0xFF6B35),
        zone5: hex(0xFF5A36),
        mapRouteStroke: hex(0xFF6B35),
        mapStartPin: hex(0x34D399),
        mapEndPin: hex(0xFF5A36),
        hrCurveLine: hex(0xFF5A36),
        hrCurveAreaTop: hex(0xFF5A36, alpha: 0.32),
        hrCurveAreaBottom: hex(0xF7B538, alpha: 0.03),
        historyReferenceBandFill: hex(0x34D399, alpha: 0.14),
        historyGoalLine: hex(0xFF6B35, alpha: 0.88),
        historyBarMuted: hex(0x3C3252, alpha: 0.55),
        gaugeTrack: hex(0x120E1C),
        gaugeTick: hex(0xF7B538, alpha: 0.68),
        statusGood: hex(0x34D399),
        statusLow: hex(0x2EC4B6),
        statusHigh: hex(0xFF6B35),
        statusAlert: hex(0xFF5A36),
        statusNeutral: hex(0xC9B8A6),
        chipInactiveBackground: hex(0x241D33),
        chipInactiveBorder: hex(0xF7B538, alpha: 0.42),
        modalCloseBackground: hex(0x2B233D),
        noteFieldBackground: hex(0x211B2E),
        badgeForeground: hex(0x161221),
        strainStart: hex(0xF7B538),
        strainEnd: hex(0xFF6B35),
        batteryRingStart: hex(0x1FA77A),
        batteryRingEnd: hex(0x34D399),
        sleepRingStart: hex(0x1A9E93),
        sleepRingEnd: hex(0x2EC4B6),
        statusActiveMint: hex(0x34D399),
        statusSickAmber: hex(0xF7B538),
        statusInjuredCoral: hex(0xFF5A36),
        statusBreakBlue: hex(0x2EC4B6),
        chartNapBandFill: hex(0x1A9E93, alpha: 0.16),
        chartSleepBar: hex(0x2EC4B6),
        chartWorkoutBar: hex(0xF7B538),
        chartNapBar: hex(0x1A9E93),
        chargeStripActive: hex(0x34D399),
        chargeStripTrack: hex(0x342A4A),
        chartCurveLime: hex(0x34D399),
        chartCurveAmber: hex(0xFF6B35),
        chatAmbientTop: hex(0xF7B538, alpha: 0.20),
        chatAmbientMid: hex(0x1A9E93, alpha: 0.10),
        chatComposerStripBg: hex(0x1E1829),
        chatAccent: hex(0xFF6B35),
        chatOrbCore: hex(0xFFD27A),
        chatOrbHalo: hex(0xF7B538, alpha: 0.44),
        biologyYoungStart: hex(0x2EC4B6),
        biologyYoungEnd: hex(0xF7B538),
        biologyAlignedStart: hex(0x1A9E93),
        biologyAlignedEnd: hex(0xF7B538),
        biologyOlderStart: hex(0xFF6B35),
        biologyOlderEnd: hex(0xFF5A36),
        rangeIndicatorTrack: hex(0x110D1B),
        rangeIndicatorTick: hex(0xF7B538, alpha: 0.72),
        rangeIndicatorDotCenter: hex(0xFFD27A),
        cardShadow: ShadowStyle(
            color: hex(0x08060E, alpha: 0.54),
            radius: 12,
            x: 0,
            y: 5
        )
    )

    // MARK: - Semantic Helper Methods

    func batteryColor(for value: Int?) -> Color {
        readinessColor(for: value)
    }

    func readinessColor(for score: Int?) -> Color {
        guard let score else { return textSecondary }
        if score >= 80 { return batteryHigh }
        if score >= 55 { return batteryMedium }
        return batteryLow
    }

    func readinessColor(for status: ReadinessStatus) -> Color {
        switch status {
        case .ready: return batteryHigh
        case .moderate: return batteryMedium
        case .recover: return batteryLow
        }
    }

    func batteryGradient(for value: Int?) -> LinearGradient {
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

    func heroAmbientGlow(for color: Color) -> RadialGradient {
        let centerOpacity: Double = switch mode {
        case .light: 0.11
        case .darkGray: 0.16
        case .megaDark: 0.18
        case .eightBit: 0.08
        case .pitWall: 0.14
        case .solarpunk: 0.16
        case .artDeco: 0.15
        case .californiaSurf: 0.15
        }
        let midOpacity: Double = switch mode {
        case .light: 0.04
        case .darkGray: 0.06
        case .megaDark: 0.07
        case .eightBit: 0.02
        case .pitWall: 0.05
        case .solarpunk: 0.06
        case .artDeco: 0.055
        case .californiaSurf: 0.055
        }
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

    func indoorHeroBackground(for sportColor: Color) -> RadialGradient {
        let topOpacity: Double = switch mode {
        case .light: 0.22
        case .darkGray: 0.30
        case .megaDark: 0.34
        case .eightBit: 0.22
        case .pitWall: 0.28
        case .solarpunk: 0.28
        case .artDeco: 0.26
        case .californiaSurf: 0.26
        }
        let midOpacity: Double = switch mode {
        case .light: 0.09
        case .darkGray: 0.13
        case .megaDark: 0.14
        case .eightBit: 0.08
        case .pitWall: 0.11
        case .solarpunk: 0.12
        case .artDeco: 0.11
        case .californiaSurf: 0.11
        }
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

    /// Degradê inferior reforçado suavemente para leitura impecável sobre o mapa nos 3 temas.
    func heroBottomScrim() -> LinearGradient {
        LinearGradient(
            stops: [
                .init(color: background.opacity(0.0), location: 0.0),
                .init(color: background.opacity(0.42), location: 0.32),
                .init(color: background.opacity(0.88), location: 0.68),
                .init(color: background, location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    func heroTopScrim() -> LinearGradient {
        LinearGradient(
            colors: [heroTopScrimColor, heroTopScrimColor.opacity(0.0)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    func sportAccent(for activityTypeCode: UInt) -> Color {
        switch activityTypeCode {
        case 37: return metricHeroLime
        case 50, 20: return sportStrength
        case 52, 24: return metricDistance
        case 13: return metricFatigue
        case 63, 59, 44, 16, 35: return metricCalories
        case 46: return metricResp
        case 57, 66, 80: return sportYoga
        default: return accent
        }
    }

    func zoneColor(for level: HeartRateZoneLevel) -> Color {
        switch level {
        case .z1: return zone1
        case .z2: return zone2
        case .z3: return zone3
        case .z4: return zone4
        case .z5: return zone5
        }
    }

    func moodColor(for mood: StressMoodLevel) -> Color {
        switch mood {
        case .great: return moodGreat
        case .normal: return moodNormal
        case .payAttention: return moodPayAttention
        case .overload: return moodOverload
        }
    }

    func stressAmbientColor(for mood: StressMoodLevel?) -> Color {
        guard let mood else { return accent }
        return moodColor(for: mood)
    }

    func matrixColor(for level: StressMatrixLevel) -> Color {
        switch level {
        case .low: return matrixLow
        case .normal: return matrixNormal
        case .high: return matrixHigh
        }
    }

    func timelineAreaGradient() -> LinearGradient {
        LinearGradient(
            colors: [timelineAreaTop, timelineAreaBottom],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    func hrCurveAreaGradient() -> LinearGradient {
        LinearGradient(
            colors: [hrCurveAreaTop, hrCurveAreaBottom],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    func stressCurveGradient() -> LinearGradient {
        LinearGradient(
            stops: [
                .init(color: matrixLow, location: 0.0),
                .init(color: matrixNormal, location: 0.5),
                .init(color: matrixHigh, location: 1.0)
            ],
            startPoint: .bottom,
            endPoint: .top
        )
    }

    func stressAreaGradient() -> LinearGradient {
        LinearGradient(
            stops: [
                .init(color: matrixHigh.opacity(0.24), location: 0.0),
                .init(color: matrixNormal.opacity(0.14), location: 0.5),
                .init(color: matrixLow.opacity(0.03), location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    func verticalGaugeGradient(for tint: Color) -> LinearGradient {
        LinearGradient(
            colors: [
                tint.opacity(Theme.Sizes.verticalGaugeFillTopOpacity),
                tint.opacity(Theme.Sizes.verticalGaugeFillBottomOpacity)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    func tintedCardFill(for tint: Color) -> LinearGradient {
        if mode == .eightBit {
            return LinearGradient(
                colors: [tint.opacity(0.10), tint.opacity(0.10)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        let topAlpha: Double = switch mode {
        case .light: 0.06
        case .darkGray: 0.10
        case .megaDark: 0.11
        case .eightBit: 0.10
        case .pitWall: 0.12
        case .solarpunk: 0.11
        case .artDeco: 0.10
        case .californiaSurf: 0.10
        }
        let midAlpha: Double = switch mode {
        case .light: 0.015
        case .darkGray: 0.025
        case .megaDark: 0.03
        case .eightBit: 0.10
        case .pitWall: 0.04
        case .solarpunk: 0.035
        case .artDeco: 0.03
        case .californiaSurf: 0.03
        }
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

    func tintedCardBorder(for tint: Color) -> LinearGradient {
        if mode == .eightBit {
            return LinearGradient(
                colors: [tint, tint],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        let topAlpha: Double = switch mode {
        case .light: 0.24
        case .darkGray: 0.30
        case .megaDark: 0.34
        case .eightBit: 0.85
        case .pitWall: 0.55
        case .solarpunk: 0.55
        case .artDeco: 0.68
        case .californiaSurf: 0.68
        }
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

    /// Brilho muito suave para os cards modernos individuais de Detalhes do Treino (sem bordas duras).
    func softMetricCardFill(for tint: Color) -> LinearGradient {
        if mode == .eightBit {
            return LinearGradient(
                colors: [tint.opacity(0.08), tint.opacity(0.08)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        let topAlpha: Double = switch mode {
        case .light: 0.055
        case .darkGray: 0.09
        case .megaDark: 0.10
        case .eightBit: 0.08
        case .pitWall: 0.10
        case .solarpunk: 0.10
        case .artDeco: 0.09
        case .californiaSurf: 0.09
        }
        return LinearGradient(
            stops: [
                .init(color: tint.opacity(topAlpha), location: 0.0),
                .init(color: tint.opacity(0.0), location: 0.65)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    func softMetricCardBorder(for tint: Color) -> LinearGradient {
        if mode == .eightBit {
            return LinearGradient(
                colors: [pixelInnerHighlight, pixelInnerHighlight],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        let topAlpha: Double = switch mode {
        case .light: 0.18
        case .darkGray: 0.22
        case .megaDark: 0.24
        case .eightBit: 0.70
        case .pitWall: 0.45
        case .solarpunk: 0.48
        case .artDeco: 0.62
        case .californiaSurf: 0.62
        }
        return LinearGradient(
            stops: [
                .init(color: tint.opacity(topAlpha), location: 0.0),
                .init(color: border.opacity(0.55), location: 1.0)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    func activityStatusColor(for status: ActivityStatus) -> Color {
        switch status {
        case .active: return statusActiveMint
        case .sick: return statusSickAmber
        case .injured: return statusInjuredCoral
        case .onABreak: return statusBreakBlue
        }
    }

    func chatAmbientBackground() -> LinearGradient {
        LinearGradient(
            stops: [
                .init(color: chatAmbientTop, location: 0.0),
                .init(color: chatAmbientMid, location: 0.26),
                .init(color: background, location: 0.60),
                .init(color: background, location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    func biologyArcGradient(for deltaYears: Double) -> LinearGradient {
        if deltaYears < -0.25 {
            return LinearGradient(
                colors: [biologyYoungStart, biologyYoungEnd],
                startPoint: .leading,
                endPoint: .trailing
            )
        } else if deltaYears > 0.25 {
            return LinearGradient(
                colors: [biologyOlderStart, biologyOlderEnd],
                startPoint: .leading,
                endPoint: .trailing
            )
        } else {
            return LinearGradient(
                colors: [biologyAlignedStart, biologyAlignedEnd],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
    }

    /// Gradiente angular multi-stop rico ao longo do arco escultórico de 270° da tela Biology.
    /// - Mais jovem: lavanda suave → azul-safira → ciano luminoso
    /// - Alinhada: azul-petróleo suave → esmeralda vibrante → ciano luminoso
    /// - Mais velho: âmbar dourado → laranja-coral → coral rosado
    func biologySculpturalArcGradient(for deltaYears: Double) -> AngularGradient {
        if mode == .eightBit {
            let solid = biologyAccentColor(for: deltaYears)
            return AngularGradient(
                gradient: Gradient(stops: [
                    .init(color: solid, location: 0.0),
                    .init(color: solid, location: 1.0)
                ]),
                center: .center,
                startAngle: .degrees(0),
                endAngle: .degrees(270)
            )
        }
        let stops: [Gradient.Stop]
        if deltaYears < -0.25 {
            switch mode {
            case .light:
                stops = [
                    .init(color: Color(.sRGB, red: 0.62, green: 0.56, blue: 0.96, opacity: 1.0), location: 0.0),
                    .init(color: Color(.sRGB, red: 0.20, green: 0.46, blue: 0.94, opacity: 1.0), location: 0.45),
                    .init(color: Color(.sRGB, red: 0.06, green: 0.68, blue: 0.92, opacity: 1.0), location: 0.82),
                    .init(color: Color(.sRGB, red: 0.14, green: 0.80, blue: 0.94, opacity: 1.0), location: 1.0)
                ]
            case .darkGray, .megaDark, .eightBit, .pitWall:
                stops = [
                    .init(color: Color(.sRGB, red: 0.67, green: 0.60, blue: 0.98, opacity: 1.0), location: 0.0),
                    .init(color: Color(.sRGB, red: 0.24, green: 0.52, blue: 0.98, opacity: 1.0), location: 0.46),
                    .init(color: Color(.sRGB, red: 0.22, green: 0.78, blue: 0.98, opacity: 1.0), location: 0.84),
                    .init(color: Color(.sRGB, red: 0.40, green: 0.90, blue: 0.99, opacity: 1.0), location: 1.0)
                ]
            case .solarpunk:
                stops = [
                    .init(color: solarpunkDew, location: 0.0),
                    .init(color: solarpunkChlorophyll, location: 0.50),
                    .init(color: solarpunkPollen, location: 1.0)
                ]
            case .artDeco:
                stops = [
                    .init(color: artDecoSapphire, location: 0.0),
                    .init(color: artDecoEmerald, location: 0.52),
                    .init(color: artDecoGold, location: 1.0)
                ]
            case .californiaSurf:
                stops = [
                    .init(color: californiaSurfTurquoise, location: 0.0),
                    .init(color: californiaSurfMustard, location: 0.55),
                    .init(color: californiaSurfOrange, location: 1.0)
                ]
            }
        } else if deltaYears > 0.25 {
            stops = [
                .init(color: biologyOlderStart, location: 0.0),
                .init(color: Color(.sRGB, red: 0.98, green: 0.45, blue: 0.28, opacity: 1.0), location: 0.52),
                .init(color: biologyOlderEnd, location: 1.0)
            ]
        } else {
            stops = [
                .init(color: Color(.sRGB, red: 0.18, green: 0.72, blue: 0.82, opacity: 1.0), location: 0.0),
                .init(color: biologyAlignedStart, location: 0.50),
                .init(color: biologyAlignedEnd, location: 1.0)
            ]
        }

        return AngularGradient(
            gradient: Gradient(stops: stops),
            center: .center,
            startAngle: .degrees(0),
            endAngle: .degrees(270)
        )
    }

    /// Gradiente editorial para o número gigante central da Idade Biológica.
    func biologyHeroNumberGradient(for deltaYears: Double) -> LinearGradient {
        if mode == .eightBit {
            let solid = biologyAccentColor(for: deltaYears)
            return LinearGradient(colors: [solid, solid], startPoint: .top, endPoint: .bottom)
        }
        if deltaYears < -0.25 {
            if mode == .solarpunk {
                return LinearGradient(colors: [solarpunkChlorophyll, solarpunkDew], startPoint: .top, endPoint: .bottom)
            }
            if mode == .artDeco {
                return LinearGradient(colors: [artDecoIvory, artDecoGold], startPoint: .top, endPoint: .bottom)
            }
            if mode == .californiaSurf {
                return LinearGradient(colors: [californiaSurfMustard, californiaSurfTurquoise], startPoint: .top, endPoint: .bottom)
            }
            let topColor = mode == .light
                ? Color(.sRGB, red: 0.05, green: 0.58, blue: 0.88, opacity: 1.0)
                : Color(.sRGB, red: 0.44, green: 0.88, blue: 1.0, opacity: 1.0)
            let bottomColor = mode == .light
                ? Color(.sRGB, red: 0.22, green: 0.42, blue: 0.88, opacity: 1.0)
                : Color(.sRGB, red: 0.36, green: 0.64, blue: 0.98, opacity: 1.0)
            return LinearGradient(colors: [topColor, bottomColor], startPoint: .top, endPoint: .bottom)
        } else if deltaYears > 0.25 {
            return LinearGradient(colors: [biologyOlderStart, biologyOlderEnd], startPoint: .top, endPoint: .bottom)
        } else {
            return LinearGradient(colors: [biologyAlignedEnd, biologyAlignedStart], startPoint: .top, endPoint: .bottom)
        }
    }

    /// Atmosfera editorial de topo para a aba Biology, dissolvendo suavemente no fundo do tema ativo.
    func biologyTopAmbientColor(for deltaYears: Double) -> Color {
        if mode == .eightBit {
            return biologyAccentColor(for: deltaYears)
        }
        if deltaYears < -0.25 {
            if mode == .solarpunk {
                return solarpunkChlorophyll
            }
            if mode == .artDeco {
                return artDecoGold
            }
            return mode == .light
                ? Color(.sRGB, red: 0.14, green: 0.58, blue: 0.94, opacity: 1.0)
                : Color(.sRGB, red: 0.20, green: 0.62, blue: 0.98, opacity: 1.0)
        } else if deltaYears > 0.25 {
            return biologyOlderStart
        } else {
            return biologyAlignedStart
        }
    }

    func biologyAccentColor(for deltaYears: Double) -> Color {
        if deltaYears < -0.25 { return biologyYoungStart }
        if deltaYears > 0.25 { return biologyOlderEnd }
        return biologyAlignedStart
    }
}

private struct VitalThemeEnvironmentKey: EnvironmentKey {
    static let defaultValue: ThemePalette = .megaDark
}

extension EnvironmentValues {
    var vitalTheme: ThemePalette {
        get { self[VitalThemeEnvironmentKey.self] }
        set { self[VitalThemeEnvironmentKey.self] = newValue }
    }
}

// MARK: - Design Tokens (Typography, Spacing, Radius, Sizes)

enum Theme {
    enum Typography {
        static let largeTitle = Font.system(.largeTitle, design: .rounded, weight: .bold)
        static let title = Font.system(.title2, design: .rounded, weight: .bold)
        static let workoutHeroTitle = Font.system(.title, design: .rounded, weight: .bold)
        static let headline = Font.system(.headline, design: .rounded, weight: .semibold)
        static let subheadline = Font.system(.subheadline, design: .default, weight: .medium)
        static let body = Font.system(.body, design: .default, weight: .regular)
        static let caption = Font.system(.caption, design: .default, weight: .medium)
        static let captionBold = Font.system(.caption2, design: .rounded, weight: .bold)
        static let metricValue = Font.system(.title2, design: .rounded, weight: .bold)
        static let metricHero = Font.system(.largeTitle, design: .rounded, weight: .bold)
        /// Fonte refinada (~28pt bold) para a métrica hero sobre o mapa/treino sem competir com o nome das ruas.
        static let workoutHeroMetric = Font.system(
            size: Theme.Sizes.workoutHeroMetricFontSize,
            weight: .bold,
            design: .rounded
        )
        /// Fonte proporcionada e limpa para os valores nos cards individuais de Detalhes do Treino.
        static let workoutDetailValue = Font.system(.title3, design: .rounded, weight: .bold)
        static let metricUnit = Font.system(.caption, design: .rounded, weight: .medium)
        static let ringValue = Font.system(.title3, design: .rounded, weight: .bold)
        static let mono = Font.system(.footnote, design: .monospaced, weight: .regular)

        // MARK: - Tokens Adaptativos por Tema (`Silkscreen` seletivo no `.eightBit`)

        /// Papéis tipográficos que se adaptam ao tema ativo:
        /// - `Silkscreen-Bold` APENAS em títulos grandes de tela e cabeçalhos hero (`ACTIVITY`, `BIOLOGY`, `STRESS`, `BOA NOITE!`).
        /// - `Silkscreen-Regular` em números, percentuais (`%`), durações (`Xh YYm`), badges, cabeçalhos de seção e seletores.
        /// - Textos longos, parágrafos explicativos, chat IA e rótulos muito pequenos permanecem na fonte padrão legível.
        enum AdaptiveRole: Sendable {
            // Silkscreen-Bold no `.eightBit` (apenas títulos grandes de tela e saudação hero)
            case screenTitle          // largeTitle ("Biology", "Stress", "Activity")
            case screenGreeting       // saudação Home (30pt)

            // Silkscreen-Regular no `.eightBit` (números, %, durações, badges, seções e seletores abertos/nítidos)
            case sectionTitle         // title2 ("Timeline", headline de Biology)
            case sectionHeader        // headline ("Metas Diárias", "Monitor de Saúde", títulos de seção)
            case cardTitle            // 14-17pt bold (títulos de card de insight / PhenoAge / pilares)
            case dateHeader           // 20pt bold ("12 dez")
            case heroGiantNumber      // 58pt heavy (Biology "-3.3")
            case metricHero           // 28pt bold (Bateria "78%", Donut "42")
            case metricValue          // 22-24pt bold (Monitor 2x3, Stress Min/Atual/Pico, Idade Bio)
            case compactMetricValue   // 15-18pt bold (Metas Diárias, resumo Activity)
            case ringValue            // 20pt bold (Anéis Hero Home "86%", "25%", "97%")
            case badge                // badges curtos ("MOCK", "EDITAR", "OUTDOOR", "NÍVEL DE ENERGIA")
            case segmentedControl     // seletores ("7 DIAS", "30 DIAS", "4 SEMANAS")

            // SEMPRE legíveis (nunca Silkscreen, mesmo no `.eightBit`)
            case subheadline          // descrições curtas e subtítulos
            case body                 // parágrafos explicativos, chat IA, textos longos
            case caption              // metadados, disclaimers, rodapés
            case microLabel           // rótulos muito pequenos (10-12pt: legendas, unidades, horários)
            case microBold            // rótulos pequenos em destaque (11-12pt: nomes de métricas no grid)
            case mono                 // horários tabulares / URLs
        }

        static func font(_ role: AdaptiveRole, for mode: AppThemeMode) -> Font {
            let isPixel = (mode == .eightBit)
            let isPitWall = (mode == .pitWall)
            let isSolarpunk = (mode == .solarpunk)
            let isArtDeco = (mode == .artDeco)
            let isCaliforniaSurf = (mode == .californiaSurf)
            switch role {
            case .screenTitle:
                if isPixel { return PixelFont.font(size: 26, bold: true, relativeTo: .largeTitle) }
                if isPitWall { return Font.system(.largeTitle, design: .default, weight: .heavy) }
                if isSolarpunk { return Font.system(.largeTitle, design: .serif, weight: .bold) }
                if isArtDeco { return Font.system(.largeTitle, design: .serif).weight(.semibold) }
                if isCaliforniaSurf { return Font.system(.largeTitle, design: .rounded, weight: .bold) }
                return largeTitle
            case .screenGreeting:
                if isPixel { return PixelFont.font(size: 21, bold: true, relativeTo: .largeTitle) }
                if isPitWall { return Font.system(size: 27, weight: .bold, design: .default) }
                if isSolarpunk { return Font.system(size: 29, weight: .bold, design: .serif) }
                if isArtDeco { return Font.system(size: 28, weight: .semibold, design: .serif) }
                return Font.system(size: 30, weight: .bold, design: .rounded)
            case .sectionTitle:
                if isPixel { return PixelFont.font(size: 18, bold: false, relativeTo: .title2) }
                if isPitWall { return Font.system(.title3, design: .monospaced, weight: .bold) }
                if isSolarpunk { return Font.system(.title2, design: .serif, weight: .bold) }
                if isArtDeco { return Font.system(.title2, design: .serif).weight(.semibold) }
                if isCaliforniaSurf { return Font.system(.title2, design: .rounded, weight: .bold) }
                return title
            case .sectionHeader:
                if isPixel { return PixelFont.font(size: 14, bold: false, relativeTo: .headline) }
                if isPitWall { return Font.system(size: 14.5, weight: .bold, design: .monospaced) }
                if isSolarpunk { return Font.system(.headline, design: .serif, weight: .semibold) }
                if isArtDeco { return Font.system(size: 15, weight: .semibold, design: .serif) }
                return headline
            case .cardTitle:
                if isPixel { return PixelFont.font(size: 13.5, bold: false, relativeTo: .headline) }
                if isPitWall { return Font.system(size: 14.5, weight: .bold, design: .default) }
                if isSolarpunk { return Font.system(size: 15, weight: .semibold, design: .rounded) }
                if isArtDeco { return Font.system(size: 15, weight: .semibold, design: .serif) }
                return Font.system(size: 15, weight: .bold, design: .rounded)
            case .dateHeader:
                if isPixel { return PixelFont.font(size: 16, bold: false, relativeTo: .title3) }
                if isPitWall { return Font.system(size: 19, weight: .bold, design: .monospaced) }
                if isSolarpunk { return Font.system(size: 20, weight: .bold, design: .serif) }
                if isArtDeco { return Font.system(size: 19, weight: .semibold, design: .serif) }
                return Font.system(size: 20, weight: .bold, design: .rounded)
            case .heroGiantNumber:
                if isPixel { return PixelFont.font(size: 44, bold: false, relativeTo: .largeTitle) }
                if isPitWall { return Font.system(size: 54, weight: .bold, design: .monospaced) }
                if isArtDeco { return Font.system(size: 54, weight: .bold, design: .serif) }
                if isCaliforniaSurf { return Font.system(size: 58, weight: .bold, design: .rounded).monospacedDigit() }
                return Font.system(size: 58, weight: .heavy, design: .rounded)
            case .metricHero:
                if isPixel { return PixelFont.font(size: 24, bold: false, relativeTo: .title) }
                if isPitWall { return Font.system(size: 27, weight: .bold, design: .monospaced) }
                if isArtDeco { return Font.system(size: 28, weight: .semibold, design: .serif) }
                if isCaliforniaSurf { return Font.system(size: 28, weight: .bold, design: .rounded).monospacedDigit() }
                return Font.system(size: 28, weight: .bold, design: .rounded)
            case .metricValue:
                if isPixel { return PixelFont.font(size: 18, bold: false, relativeTo: .title2) }
                if isPitWall { return Font.system(size: 21, weight: .bold, design: .monospaced) }
                if isArtDeco { return Font.system(size: 22, weight: .semibold, design: .default) }
                return Font.system(size: 22, weight: .bold, design: .rounded)
            case .compactMetricValue:
                if isPixel { return PixelFont.font(size: 13.5, bold: false, relativeTo: .headline) }
                if isPitWall { return Font.system(size: 14.5, weight: .bold, design: .monospaced) }
                if isArtDeco { return Font.system(size: 15, weight: .semibold, design: .default) }
                return Font.system(size: 15, weight: .bold, design: .rounded)
            case .ringValue:
                if isPixel { return PixelFont.font(size: 15, bold: false, relativeTo: .title3) }
                if isPitWall { return Font.system(size: 19, weight: .bold, design: .monospaced) }
                if isArtDeco { return Font.system(size: 20, weight: .semibold, design: .serif) }
                return Font.system(size: 20, weight: .bold, design: .rounded)
            case .badge:
                if isPixel { return PixelFont.font(size: 10.5, bold: false, relativeTo: .caption2) }
                if isPitWall { return Font.system(size: 10.5, weight: .bold, design: .monospaced) }
                if isArtDeco { return Font.system(size: 10.5, weight: .semibold, design: .serif) }
                return captionBold
            case .segmentedControl:
                if isPixel { return PixelFont.font(size: 11.5, bold: false, relativeTo: .caption) }
                if isPitWall { return Font.system(size: 11.5, weight: .bold, design: .monospaced) }
                if isArtDeco { return Font.system(size: 11.5, weight: .semibold, design: .serif) }
                return captionBold
            case .subheadline:
                return subheadline
            case .body:
                return body
            case .caption:
                return caption
            case .microLabel:
                return Font.system(size: 11, weight: .medium, design: .rounded)
            case .microBold:
                return Font.system(size: 12, weight: .semibold, design: .rounded)
            case .mono:
                return mono
            }
        }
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
        static let softBorderWidth: CGFloat = 0.75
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

        // Body Battery Hero Arc depth & glow
        static let arcAmbientGlowSize: CGFloat = 256
        static let arcGlowShadowRadius: CGFloat = 10
        static let arcGlowShadowOpacity: Double = 0.34
        static let arcThumbRingWidth: CGFloat = 2
        static let arcThumbHaloOpacity: Double = 0.28
        static let arcThumbShadowRadius: CGFloat = 6
        static let arcThumbShadowOpacity: Double = 0.65

        // Workout Detail Hero & Modern Rounded Metric Cards (Rodada 5)
        static let workoutHeroHeight: CGFloat = 344
        static let workoutHeroMetricFontSize: CGFloat = 28
        static let workoutHeroTopScrimHeight: CGFloat = 96
        static let workoutHeroBottomScrimHeight: CGFloat = 216
        static let heroFloatingButtonSize: CGFloat = 40
        static let workoutMapMarkerSize: CGFloat = 34
        static let workoutMapMarkerBorderWidth: CGFloat = 2.5
        static let workoutMapMarkerGlowRadius: CGFloat = 8
        static let workoutMapRegionPaddingFactor: Double = 1.68
        static let workoutMapRegionVerticalShiftFactor: Double = 0.14
        static let indoorHeroEmblemSize: CGFloat = 84
        static let indoorHeroRingInnerSize: CGFloat = 136
        static let indoorHeroRingMiddleSize: CGFloat = 206
        static let indoorHeroRingOuterSize: CGFloat = 278
        static let indoorHeroRingStrokeWidth: CGFloat = 1.25
        static let indoorHeroEmblemOffsetY: CGFloat = -44
        static let indoorHeroRingOpacityInner: Double = 0.28
        static let indoorHeroRingOpacityMiddle: Double = 0.18
        static let indoorHeroRingOpacityOuter: Double = 0.10
        static let workoutMetricIconCircleSize: CGFloat = 28
        static let workoutMetricCardMinHeight: CGFloat = 88

        // Theme picker preview swatch (Rodada 5)
        static let themeSwatchHeight: CGFloat = 52
        static let themeSwatchCardHeight: CGFloat = 24
        static let themeSwatchBarHeight: CGFloat = 4
        static let themeSwatchSelectedBorderWidth: CGFloat = 2

        // Vertical baseline capsule gauge & compact Vitals cards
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
        static let feelingScoreButtonSize: CGFloat = 34
        static let hooperScoreMinHeight: CGFloat = 30
        static let modalCloseButtonSize: CGFloat = 32
        /// Espaço inferior suave para o conteúdo respirar ao fim da rolagem sem bloquear a refração sob a TabView nativa.
        static let nativeTabScrollBottomPadding: CGFloat = 28
    }
}

// MARK: - Reactive Surface Modifiers (consuming @Environment(\.vitalTheme))

/// Fundo de caixa RPG com sombra dura geométrica (`Rectangle().offset(x:y:)`) atrás do preenchimento sólido.
/// Nunca usa `.shadow(...)` no container externo, eliminando 100% qualquer vazamento de sombra nos textos internos.
struct PixelHardShadowBoxBackground: View {
    let surface: Color
    let shadowColor: Color
    var tintOverlay: Color? = nil
    var offsetX: CGFloat = 3
    var offsetY: CGFloat = 3

    var body: some View {
        ZStack {
            Rectangle()
                .fill(shadowColor)
                .offset(x: offsetX, y: offsetY)
            Rectangle()
                .fill(surface)
            if let tintOverlay {
                Rectangle()
                    .fill(tintOverlay)
            }
        }
        .allowsHitTesting(false)
    }
}

/// Moldura RPG 8-Bit (raio 0, contorno externo `#080A10` 2pt, borda interna `#3E4E78` 1.5pt
/// e sombra dura geométrica `x: 3, y: 3` desenhada exclusivamente atrás da caixa) quando `theme.isEightBit == true`.
/// Nos temas Claro, Escuro e Mega Escuro mantém o estilo arredondado original intacto.
struct PixelCardModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let fillColor: Color?
    let tintBorder: Color?
    let horizontalPadding: CGFloat
    let verticalPadding: CGFloat
    let cornerRadius: CGFloat
    let borderLineWidth: CGFloat

    init(
        fillColor: Color? = nil,
        tintBorder: Color? = nil,
        horizontalPadding: CGFloat = Theme.Spacing.md,
        verticalPadding: CGFloat = Theme.Spacing.md,
        cornerRadius: CGFloat = Theme.Radius.card,
        borderLineWidth: CGFloat = Theme.Sizes.borderWidth
    ) {
        self.fillColor = fillColor
        self.tintBorder = tintBorder
        self.horizontalPadding = horizontalPadding
        self.verticalPadding = verticalPadding
        self.cornerRadius = cornerRadius
        self.borderLineWidth = borderLineWidth
    }

    func body(content: Content) -> some View {
        let surface = fillColor ?? theme.surface
        let shadow = theme.cardShadow

        if theme.isEightBit {
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    PixelHardShadowBoxBackground(
                        surface: surface,
                        shadowColor: shadow.color
                    )
                }
                .overlay(
                    Rectangle()
                        .inset(by: 2)
                        .strokeBorder(tintBorder ?? theme.pixelInnerHighlight, lineWidth: 1.5)
                        .allowsHitTesting(false)
                )
                .overlay(
                    Rectangle()
                        .strokeBorder(theme.pixelOuterBorder, lineWidth: 2)
                        .allowsHitTesting(false)
                )
        } else if theme.isPitWall {
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    PitWallCardBackground(
                        surface: surface,
                        borderColor: tintBorder ?? theme.border,
                        cut: 10,
                        borderLineWidth: 1.0,
                        shadowColor: shadow.color,
                        showCrosshairs: true,
                        crosshairColor: theme.accent.opacity(0.30)
                    )
                }
        } else if theme.isSolarpunk {
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    SolarpunkCardBackground(
                        surface: surface,
                        borderColor: tintBorder ?? theme.border,
                        cornerRadius: min(cornerRadius, 18),
                        borderLineWidth: 1.2,
                        shadowColor: shadow.color,
                        showCornerOrnaments: true
                    )
                }
        } else if theme.isArtDeco {
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    ArtDecoCardBackground(
                        surface: surface,
                        borderColor: tintBorder ?? theme.border,
                        step: 7,
                        borderLineWidth: 1.0,
                        shadowColor: shadow.color,
                        showTopDiamond: true,
                        diamondColor: tintBorder ?? theme.artDecoGold
                    )
                }
        } else if theme.isCaliforniaSurf {
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    CaliforniaSurfCardBackground(
                        surface: surface,
                        borderColor: tintBorder ?? theme.border,
                        cornerRadius: min(cornerRadius, 20),
                        shadowColor: shadow.color
                    )
                }
        } else {
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(surface)
                        .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(tintBorder ?? theme.border, lineWidth: borderLineWidth)
                )
        }
    }
}

/// Fundo de tela reativo ao tema: cor pura nos 3 temas base, scanline no `.eightBit`
/// e micro-grade milimetrada + fibra de carbono ultrafina no `.pitWall`.
struct VitalScreenBackground: View {
    @Environment(\.vitalTheme) private var theme

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            if theme.isEightBit {
                Canvas(rendersAsynchronously: false) { context, size in
                    var lines = Path()
                    var y: CGFloat = 0
                    while y < size.height {
                        lines.addRect(CGRect(x: 0, y: y, width: size.width, height: 1))
                        y += 4
                    }
                    context.fill(lines, with: .color(Color.white.opacity(0.03)))
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            } else if theme.isPitWall {
                PitWallCarbonGridBackground()
            } else if theme.isSolarpunk {
                SolarpunkConservatoryBackground()
            } else if theme.isArtDeco {
                ArtDecoPatternBackground()
            } else if theme.isCaliforniaSurf {
                CaliforniaSurfSunsetBackground()
            }
        }
    }
}

private struct VitalAdaptiveFontModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let role: Theme.Typography.AdaptiveRole

    func body(content: Content) -> some View {
        let base = content.font(Theme.Typography.font(role, for: theme.mode))
        if theme.isArtDeco {
            switch role {
            case .screenTitle, .sectionHeader:
                base.tracking(1.6).textCase(.uppercase)
            case .sectionTitle, .dateHeader:
                base.tracking(1.2)
            case .screenGreeting:
                base.tracking(0.9)
            case .badge, .segmentedControl:
                base.tracking(1.1)
            case .heroGiantNumber, .metricHero, .metricValue, .compactMetricValue, .ringValue:
                base.monospacedDigit()
            default:
                base
            }
        } else {
            base
        }
    }
}

private struct VitalCardModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let horizontalPadding: CGFloat
    let verticalPadding: CGFloat
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content.modifier(
            PixelCardModifier(
                horizontalPadding: horizontalPadding,
                verticalPadding: verticalPadding,
                cornerRadius: cornerRadius
            )
        )
    }
}

private struct VitalTintedCardModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let tint: Color
    let horizontalPadding: CGFloat
    let verticalPadding: CGFloat
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shadow = theme.cardShadow
        if theme.isEightBit {
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    PixelHardShadowBoxBackground(
                        surface: theme.surface,
                        shadowColor: shadow.color,
                        tintOverlay: tint.opacity(0.10)
                    )
                }
                .overlay(
                    Rectangle()
                        .inset(by: 2)
                        .strokeBorder(tint.opacity(0.85), lineWidth: 1.5)
                        .allowsHitTesting(false)
                )
                .overlay(
                    Rectangle()
                        .strokeBorder(theme.pixelOuterBorder, lineWidth: 2)
                        .allowsHitTesting(false)
                )
        } else if theme.isPitWall {
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    PitWallCardBackground(
                        surface: theme.surface,
                        borderColor: tint.opacity(0.55),
                        tintOverlay: tint.opacity(0.11),
                        cut: 10,
                        borderLineWidth: 1.0,
                        shadowColor: shadow.color,
                        showCrosshairs: true,
                        crosshairColor: tint.opacity(0.45)
                    )
                }
        } else if theme.isSolarpunk {
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    SolarpunkCardBackground(
                        surface: theme.surface,
                        borderColor: tint.opacity(0.62),
                        tintOverlay: tint.opacity(0.10),
                        cornerRadius: min(cornerRadius, 18),
                        borderLineWidth: 1.2,
                        shadowColor: shadow.color,
                        showCornerOrnaments: true,
                        ornamentColor: tint.opacity(0.65)
                    )
                }
        } else if theme.isArtDeco {
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    ArtDecoCardBackground(
                        surface: theme.surface,
                        borderColor: theme.artDecoGold.opacity(0.70),
                        tintOverlay: tint.opacity(0.09),
                        step: 7,
                        borderLineWidth: 1.0,
                        shadowColor: shadow.color,
                        showTopDiamond: true,
                        diamondColor: tint.opacity(0.90)
                    )
                }
        } else if theme.isCaliforniaSurf {
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    CaliforniaSurfCardBackground(
                        surface: theme.surface,
                        borderColor: tint.opacity(0.55),
                        tintOverlay: tint.opacity(0.10),
                        cornerRadius: min(cornerRadius, 20),
                        shadowColor: shadow.color
                    )
                }
        } else {
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    ZStack {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(theme.surface)
                            .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(theme.tintedCardFill(for: tint))
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(
                            theme.tintedCardBorder(for: tint),
                            lineWidth: Theme.Sizes.borderWidth
                        )
                )
        }
    }
}

private struct VitalSoftMetricCardModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let tint: Color
    let horizontalPadding: CGFloat
    let verticalPadding: CGFloat
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shadow = theme.cardShadow
        if theme.isEightBit {
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    PixelHardShadowBoxBackground(
                        surface: theme.surface,
                        shadowColor: shadow.color,
                        tintOverlay: tint.opacity(0.08)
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
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    PitWallCardBackground(
                        surface: theme.surface,
                        borderColor: tint.opacity(0.42),
                        tintOverlay: tint.opacity(0.09),
                        cut: 10,
                        borderLineWidth: 1.0,
                        shadowColor: shadow.color,
                        showCrosshairs: true,
                        crosshairColor: tint.opacity(0.38)
                    )
                }
        } else if theme.isSolarpunk {
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    SolarpunkCardBackground(
                        surface: theme.surface,
                        borderColor: theme.solarpunkBrass.opacity(0.55),
                        tintOverlay: tint.opacity(0.08),
                        cornerRadius: min(cornerRadius, 18),
                        borderLineWidth: 1.2,
                        shadowColor: shadow.color,
                        showCornerOrnaments: true
                    )
                }
        } else if theme.isArtDeco {
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    ArtDecoCardBackground(
                        surface: theme.surface,
                        borderColor: theme.artDecoGold.opacity(0.64),
                        tintOverlay: tint.opacity(0.08),
                        step: 7,
                        borderLineWidth: 1.0,
                        shadowColor: shadow.color,
                        showTopDiamond: true,
                        diamondColor: theme.artDecoGold
                    )
                }
        } else if theme.isCaliforniaSurf {
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    CaliforniaSurfCardBackground(
                        surface: theme.surface,
                        borderColor: theme.border,
                        tintOverlay: tint.opacity(0.08),
                        cornerRadius: min(cornerRadius, 20),
                        shadowColor: shadow.color
                    )
                }
        } else {
            content
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    ZStack {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(theme.surface)
                            .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(theme.softMetricCardFill(for: tint))
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(
                            theme.softMetricCardBorder(for: tint),
                            lineWidth: Theme.Sizes.softBorderWidth
                        )
                )
        }
    }
}

private struct VitalGroupedContainerModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content.modifier(
            PixelCardModifier(
                horizontalPadding: 0,
                verticalPadding: 0,
                cornerRadius: cornerRadius
            )
        )
    }
}

struct VitalHairlineDivider: View {
    @Environment(\.vitalTheme) private var theme
    var leadingInset: CGFloat = 0

    var body: some View {
        Rectangle()
            .fill(theme.border)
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

    func vitalSoftMetricCardStyle(
        tint: Color,
        horizontalPadding: CGFloat = Theme.Spacing.md,
        verticalPadding: CGFloat = Theme.Spacing.cardHorizontal,
        cornerRadius: CGFloat = Theme.Radius.grouped
    ) -> some View {
        modifier(
            VitalSoftMetricCardModifier(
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

    func pixelCardStyle(
        fillColor: Color? = nil,
        tintBorder: Color? = nil,
        horizontalPadding: CGFloat = Theme.Spacing.md,
        verticalPadding: CGFloat = Theme.Spacing.md,
        cornerRadius: CGFloat = Theme.Radius.card,
        borderLineWidth: CGFloat = Theme.Sizes.borderWidth
    ) -> some View {
        modifier(
            PixelCardModifier(
                fillColor: fillColor,
                tintBorder: tintBorder,
                horizontalPadding: horizontalPadding,
                verticalPadding: verticalPadding,
                cornerRadius: cornerRadius,
                borderLineWidth: borderLineWidth
            )
        )
    }

    func vitalFont(_ role: Theme.Typography.AdaptiveRole) -> some View {
        modifier(VitalAdaptiveFontModifier(role: role))
    }
}
