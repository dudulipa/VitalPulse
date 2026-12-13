import SwiftUI

/// Aliases semânticos para o roteamento extensível de assets por tema.
typealias StressZone = StressMoodLevel
typealias StressLevelBucket = StressMatrixLevel

/// Chaves lógicas de ícones biométricos e de interface resolvidas por tema.
enum VitalIconKey: String, CaseIterable, Sendable {
    case heart
    case battery
    case sleep
    case lungs
    case hrv
    case temperature
    case spo2
    case flame
    case dumbbell
    case steps
    case timer
    case goal
    case dna
    case hourglass
    case vial
    case aiCoach

    /// Resolve a chave lógica a partir de um `SF Symbol`.
    static func forSymbol(_ sfSymbol: String) -> VitalIconKey? {
        switch sfSymbol {
        case "heart.fill", "heart.circle.fill", "arrow.down.heart.fill", "heart.text.square.fill":
            return .heart
        case "bolt.fill", "bolt.circle.fill", "bolt.horizontal.fill":
            return .battery
        case "bed.double.fill", "moon.stars.fill", "moon.fill":
            return .sleep
        case "wind":
            return .lungs
        case "lungs.fill":
            return .spo2
        case "waveform.path.ecg":
            return .hrv
        case "thermometer.medium":
            return .temperature
        case "drop.fill":
            return .spo2
        case "flame.fill":
            return .flame
        case "figure.strengthtraining.traditional", "dumbbell.fill", "figure.core.training":
            return .dumbbell
        case "figure.walk", "figure.run", "figure.run.circle", "figure.hiking":
            return .steps
        case "clock", "clock.fill", "timer", "stopwatch.fill":
            return .timer
        case "trophy.fill", "target", "checkmark.seal.fill", "checkmark.circle.fill", "flag.checkered":
            return .goal
        case "camera.macro", "figure.mind.and.body":
            return .dna
        case "speedometer", "hourglass":
            return .hourglass
        case "cross.vial.fill", "testtube.2":
            return .vial
        case "sparkles", "antenna.radiowaves.left.and.right", "headphones":
            return .aiCoach
        default:
            return nil
        }
    }

    /// Converte um `PixelAsset` legado para sua chave lógica unificada.
    static func from(pixelAsset: PixelAsset) -> VitalIconKey? {
        switch pixelAsset {
        case .iconHeart: return .heart
        case .iconBattery: return .battery
        case .iconSleep: return .sleep
        case .iconLungs: return .lungs
        case .iconHRV: return .hrv
        case .iconTemp: return .temperature
        case .iconSpO2: return .spo2
        case .iconFlame: return .flame
        case .iconDumbbell: return .dumbbell
        case .iconSteps: return .steps
        case .iconTimer: return .timer
        case .iconTrophy: return .goal
        case .iconDNA: return .dna
        case .iconHourglass: return .hourglass
        case .iconVial: return .vial
        case .iconAI: return .aiCoach
        case .tabHome, .tabBiology, .tabStress, .tabActivity,
             .stateMascot, .stateEmpty, .stateLoading, .appIconCandidate:
            return nil
        }
    }
}

/// Catálogo tipado dos 25 assets do tema `.pitWall` em `Phone/Assets.xcassets/PitWallTheme/`.
enum PitWallAsset: String, CaseIterable, Sendable {
    // 4 Pilotos F1 de Stress (512×512)
    case stressCharGreat = "pw_stress_char_great"
    case stressCharNormal = "pw_stress_char_normal"
    case stressCharPayAttention = "pw_stress_char_pay_attention"
    case stressCharOverload = "pw_stress_char_overload"

    // 3 Mini-Carinhas de Capacete F1 (128×128)
    case stressFaceLow = "pw_stress_face_low"
    case stressFaceNormal = "pw_stress_face_normal"
    case stressFaceHigh = "pw_stress_face_high"

    // 4 Cenários Dinâmicos de Stress (16:9)
    case stressBgGreat = "pw_stress_bg_great"
    case stressBgNormal = "pw_stress_bg_normal"
    case stressBgPayAttention = "pw_stress_bg_pay_attention"
    case stressBgOverload = "pw_stress_bg_overload"

    // 2 Assets do Palco Activity (Engenheiro de Pista + Garagem Pit Wall)
    case activityCoach = "pw_activity_coach"
    case activityBg = "pw_activity_bg"

    // 12 Ícones UI HUD (128×128)
    case iconHeart = "pw_icon_heart"
    case iconERS = "pw_icon_ers"
    case iconSleep = "pw_icon_sleep"
    case iconLungs = "pw_icon_lungs"
    case iconHRV = "pw_icon_hrv"
    case iconTemp = "pw_icon_temp"
    case iconSpO2 = "pw_icon_spo2"
    case iconFlame = "pw_icon_flame"
    case iconTimer = "pw_icon_timer"
    case iconFlag = "pw_icon_flag"
    case iconDNA = "pw_icon_dna"
    case iconRadio = "pw_icon_radio"

    static var iconAssets: [PitWallAsset] {
        [
            .iconHeart, .iconERS, .iconSleep, .iconLungs,
            .iconHRV, .iconTemp, .iconSpO2, .iconFlame,
            .iconTimer, .iconFlag, .iconDNA, .iconRadio
        ]
    }
}

/// Roteador central e extensível de assets, estilos de interpolação e calibração visual por tema.
/// Centraliza o mapeamento de personagens, cenários, ícones e rótulos para suportar múltiplos temas
/// signature (`pitWall` e futuros `solarpunk`, `artDeco`) sem espalhar `switch` pelas views.
struct ThemeAssetResolver: Equatable, Sendable {
    let mode: AppThemeMode

    init(mode: AppThemeMode) {
        self.mode = mode
    }

    init(palette: ThemePalette) {
        self.mode = palette.mode
    }

    // MARK: - Interpolação de Sprites

    /// `true` para `.eightBit` e sprites pixelados legados nos 3 temas base (`light`, `darkGray`, `megaDark`);
    /// `false` para temas ilustrados em alta definição (`.pitWall` e futuros temas ilustrados),
    /// que usam `.interpolation(.high)` + `.antialiased(true)`.
    var usesPixelInterpolation: Bool {
        switch mode {
        case .light, .darkGray, .megaDark, .eightBit:
            return true
        case .pitWall:
            return false
        }
    }

    /// Indica se o tema usa ícones rasterizados dedicados em vez de `SF Symbols`.
    var usesThemedRasterIcons: Bool {
        switch mode {
        case .eightBit, .pitWall:
            return true
        case .light, .darkGray, .megaDark:
            return false
        }
    }

    // MARK: - Stress (Personagens, Carinhas, Cenários, Rótulos & Scrim)

    func stressCharacterAsset(for zone: StressZone) -> String {
        switch mode {
        case .pitWall:
            switch zone {
            case .great: return PitWallAsset.stressCharGreat.rawValue
            case .normal: return PitWallAsset.stressCharNormal.rawValue
            case .payAttention: return PitWallAsset.stressCharPayAttention.rawValue
            case .overload: return PitWallAsset.stressCharOverload.rawValue
            }
        case .light, .darkGray, .megaDark, .eightBit:
            return zone.spriteAssetName
        }
    }

    func stressFaceAsset(for bucket: StressLevelBucket) -> String {
        switch mode {
        case .pitWall:
            switch bucket {
            case .low: return PitWallAsset.stressFaceLow.rawValue
            case .normal: return PitWallAsset.stressFaceNormal.rawValue
            case .high: return PitWallAsset.stressFaceHigh.rawValue
            }
        case .light, .darkGray, .megaDark, .eightBit:
            return bucket.faceAssetName
        }
    }

    func stressBackgroundAsset(for zone: StressZone) -> String {
        switch mode {
        case .pitWall:
            switch zone {
            case .great: return PitWallAsset.stressBgGreat.rawValue
            case .normal: return PitWallAsset.stressBgNormal.rawValue
            case .payAttention: return PitWallAsset.stressBgPayAttention.rawValue
            case .overload: return PitWallAsset.stressBgOverload.rawValue
            }
        case .light, .darkGray, .megaDark, .eightBit:
            return zone.backgroundAssetName
        }
    }

    func stressZoneSubtitle(for zone: StressZone) -> String {
        switch mode {
        case .pitWall:
            switch zone {
            case .great: return "P1 COOL"
            case .normal: return "NOMINAL"
            case .payAttention: return "YELLOW FLAG"
            case .overload: return "OVERHEAT"
            }
        case .light, .darkGray, .megaDark, .eightBit:
            return zone.pixelTitle
        }
    }

    func stressMatrixSubtitle(for bucket: StressLevelBucket) -> String {
        switch mode {
        case .pitWall:
            switch bucket {
            case .low: return "COOL"
            case .normal: return "NOMINAL"
            case .high: return "OVERHEAT"
            }
        case .light, .darkGray, .megaDark, .eightBit:
            return bucket.pixelTitle
        }
    }

    /// Calibração individual de contraste (opacidade do scrim) por cenário de Stress.
    func stressBackgroundScrim(for zone: StressZone, isLight: Bool) -> Double {
        switch mode {
        case .pitWall:
            switch zone {
            case .great: return 0.50
            case .normal: return 0.46
            case .payAttention: return 0.44
            case .overload: return 0.42
            }
        case .light:
            if isLight {
                switch zone {
                case .great: return 0.44
                case .normal: return 0.36
                case .payAttention: return 0.34
                case .overload: return 0.30
                }
            }
            return 0.44
        case .darkGray:
            switch zone {
            case .great: return 0.56
            case .normal: return 0.52
            case .payAttention: return 0.46
            case .overload: return 0.42
            }
        case .megaDark:
            let base: Double = switch zone {
            case .great: 0.56
            case .normal: 0.52
            case .payAttention: 0.46
            case .overload: 0.42
            }
            return min(base + 0.06, 0.66)
        case .eightBit:
            let base: Double = switch zone {
            case .great: 0.56
            case .normal: 0.52
            case .payAttention: 0.46
            case .overload: 0.42
            }
            return min(base + 0.08, 0.68)
        }
    }

    /// Raio de blur do cenário de Stress (3.8pt no Pit Wall F1 para fusão suave cinematográfica).
    var stressBackgroundBlurRadius: CGFloat {
        switch mode {
        case .pitWall: return 3.8
        case .light, .darkGray, .megaDark, .eightBit: return 1.2
        }
    }

    // MARK: - Activity Coach (Personagem & Cenário)

    var activityCoachAsset: String {
        switch mode {
        case .pitWall: return PitWallAsset.activityCoach.rawValue
        case .light, .darkGray, .megaDark, .eightBit: return "activity_coach_avatar"
        }
    }

    var activityBackgroundAsset: String {
        switch mode {
        case .pitWall: return PitWallAsset.activityBg.rawValue
        case .light, .darkGray, .megaDark, .eightBit: return "activity_gym_bg"
        }
    }

    var activityBackgroundBlurRadius: CGFloat {
        switch mode {
        case .pitWall: return 3.2
        case .light, .darkGray, .megaDark, .eightBit: return 1.7
        }
    }

    // MARK: - Ícones UI

    func iconAsset(for key: VitalIconKey) -> String? {
        switch mode {
        case .light, .darkGray, .megaDark:
            return nil
        case .eightBit:
            switch key {
            case .heart: return PixelAsset.iconHeart.rawValue
            case .battery: return PixelAsset.iconBattery.rawValue
            case .sleep: return PixelAsset.iconSleep.rawValue
            case .lungs: return PixelAsset.iconLungs.rawValue
            case .hrv: return PixelAsset.iconHRV.rawValue
            case .temperature: return PixelAsset.iconTemp.rawValue
            case .spo2: return PixelAsset.iconSpO2.rawValue
            case .flame: return PixelAsset.iconFlame.rawValue
            case .dumbbell: return PixelAsset.iconDumbbell.rawValue
            case .steps: return PixelAsset.iconSteps.rawValue
            case .timer: return PixelAsset.iconTimer.rawValue
            case .goal: return PixelAsset.iconTrophy.rawValue
            case .dna: return PixelAsset.iconDNA.rawValue
            case .hourglass: return PixelAsset.iconHourglass.rawValue
            case .vial: return PixelAsset.iconVial.rawValue
            case .aiCoach: return PixelAsset.iconAI.rawValue
            }
        case .pitWall:
            switch key {
            case .heart: return PitWallAsset.iconHeart.rawValue
            case .battery: return PitWallAsset.iconERS.rawValue
            case .sleep: return PitWallAsset.iconSleep.rawValue
            case .lungs: return PitWallAsset.iconLungs.rawValue
            case .hrv: return PitWallAsset.iconHRV.rawValue
            case .temperature: return PitWallAsset.iconTemp.rawValue
            case .spo2: return PitWallAsset.iconSpO2.rawValue
            case .flame: return PitWallAsset.iconFlame.rawValue
            case .dumbbell, .timer, .hourglass: return PitWallAsset.iconTimer.rawValue
            case .steps, .goal: return PitWallAsset.iconFlag.rawValue
            case .dna, .vial: return PitWallAsset.iconDNA.rawValue
            case .aiCoach: return PitWallAsset.iconRadio.rawValue
            }
        }
    }
}

/// Renderiza um sprite ou ícone de tema respeitando a regra de interpolação:
/// - `.interpolation(.none)` exclusivamente quando `usesPixelInterpolation == true` (8-Bit e legados pixelados)
/// - `.interpolation(.high)` + `.antialiased(true)` para temas ilustrados em alta definição (`pitWall`, etc.)
struct ThemedSpriteImage: View {
    let name: String
    let usesPixelInterpolation: Bool

    var body: some View {
        if usesPixelInterpolation {
            Image(name)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
        } else {
            Image(name)
                .interpolation(.high)
                .antialiased(true)
                .resizable()
                .scaledToFit()
        }
    }
}

extension ThemePalette {
    var assetResolver: ThemeAssetResolver {
        ThemeAssetResolver(mode: mode)
    }
}
