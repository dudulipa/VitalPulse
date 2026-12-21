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

/// Catálogo tipado dos 13 assets ilustrados modernos dos temas padrão (`light`, `darkGray`, `megaDark`)
/// em `Phone/Assets.xcassets/DefaultModernTheme/`. O tema `.eightBit` segue com a pixel art original.
enum DefaultModernAsset: String, CaseIterable, Sendable {
    // 4 Bonecos de Stress (512×512, alinhados pela base)
    case stressCharGreat = "default_stress_char_great"
    case stressCharNormal = "default_stress_char_normal"
    case stressCharPayAttention = "default_stress_char_pay_attention"
    case stressCharOverload = "default_stress_char_overload"

    // 3 Cabecinhas da matriz de 2h (128×128)
    case stressFaceLow = "default_stress_face_low"
    case stressFaceNormal = "default_stress_face_normal"
    case stressFaceHigh = "default_stress_face_high"

    // 4 Cenários de Stress (16:9)
    case stressBgGreat = "default_stress_bg_great"
    case stressBgNormal = "default_stress_bg_normal"
    case stressBgPayAttention = "default_stress_bg_pay_attention"
    case stressBgOverload = "default_stress_bg_overload"

    // Palco Activity (Coach + academia contemporânea)
    case activityCoach = "default_activity_coach"
    case activityBg = "default_activity_bg"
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

/// Catálogo tipado dos 25 assets do tema `.solarpunk` em `Phone/Assets.xcassets/SolarpunkTheme/`.
enum SolarpunkAsset: String, CaseIterable, Sendable {
    // 4 Espíritos Botânicos de Stress (512×512)
    case stressCharGreat = "sp_stress_char_great"
    case stressCharNormal = "sp_stress_char_normal"
    case stressCharPayAttention = "sp_stress_char_pay_attention"
    case stressCharOverload = "sp_stress_char_overload"

    // 3 Mini-Carinhas Orbes Botânicos de Stress (128×128)
    case stressFaceLow = "sp_stress_face_low"
    case stressFaceNormal = "sp_stress_face_normal"
    case stressFaceHigh = "sp_stress_face_high"

    // 4 Cenários Dinâmicos de Estufa Botânica (16:9)
    case stressBgGreat = "sp_stress_bg_great"
    case stressBgNormal = "sp_stress_bg_normal"
    case stressBgPayAttention = "sp_stress_bg_pay_attention"
    case stressBgOverload = "sp_stress_bg_overload"

    // 2 Assets do Palco Activity (Bio-Coach + Academia Estufa)
    case activityCoach = "sp_activity_coach"
    case activityBg = "sp_activity_bg"

    // 12 Ícones UI Bio-Lab (128×128)
    case iconHeart = "sp_icon_heart"
    case iconEnergy = "sp_icon_energy"
    case iconSleep = "sp_icon_sleep"
    case iconLungs = "sp_icon_lungs"
    case iconHRV = "sp_icon_hrv"
    case iconTemp = "sp_icon_temp"
    case iconSpO2 = "sp_icon_spo2"
    case iconFlame = "sp_icon_flame"
    case iconTimer = "sp_icon_timer"
    case iconGoal = "sp_icon_goal"
    case iconDNA = "sp_icon_dna"
    case iconAI = "sp_icon_ai"

    static var iconAssets: [SolarpunkAsset] {
        [
            .iconHeart, .iconEnergy, .iconSleep, .iconLungs,
            .iconHRV, .iconTemp, .iconSpO2, .iconFlame,
            .iconTimer, .iconGoal, .iconDNA, .iconAI
        ]
    }
}

/// Catálogo tipado dos 25 assets do tema `.artDeco` em `Phone/Assets.xcassets/ArtDecoTheme/`.
enum ArtDecoAsset: String, CaseIterable, Sendable {
    // 4 Autômatos Dourados Art Déco de Stress (512×512)
    case stressCharGreat = "ad_stress_char_great"
    case stressCharNormal = "ad_stress_char_normal"
    case stressCharPayAttention = "ad_stress_char_pay_attention"
    case stressCharOverload = "ad_stress_char_overload"

    // 3 Medalhões Esmaltados Art Déco de Stress (128×128)
    case stressFaceLow = "ad_stress_face_low"
    case stressFaceNormal = "ad_stress_face_normal"
    case stressFaceHigh = "ad_stress_face_high"

    // 4 Cenários Dinâmicos 1920 de Stress (paisagem)
    case stressBgGreat = "ad_stress_bg_great"
    case stressBgNormal = "ad_stress_bg_normal"
    case stressBgPayAttention = "ad_stress_bg_pay_attention"
    case stressBgOverload = "ad_stress_bg_overload"

    // 2 Assets do Palco Activity (Treinador do Clube Atlético 1920 + Clube Atlético)
    case activityCoach = "ad_activity_coach"
    case activityBg = "ad_activity_bg"

    // 12 Ícones UI Art Déco Esmaltados & Ouro (128×128)
    case iconHeart = "ad_icon_heart"
    case iconEnergy = "ad_icon_energy"
    case iconSleep = "ad_icon_sleep"
    case iconLungs = "ad_icon_lungs"
    case iconHRV = "ad_icon_hrv"
    case iconTemp = "ad_icon_temp"
    case iconSpO2 = "ad_icon_spo2"
    case iconFlame = "ad_icon_flame"
    case iconTimer = "ad_icon_timer"
    case iconGoal = "ad_icon_goal"
    case iconDNA = "ad_icon_dna"
    case iconAI = "ad_icon_ai"

    static var iconAssets: [ArtDecoAsset] {
        [
            .iconHeart, .iconEnergy, .iconSleep, .iconLungs,
            .iconHRV, .iconTemp, .iconSpO2, .iconFlame,
            .iconTimer, .iconGoal, .iconDNA, .iconAI
        ]
    }
}

/// Catálogo tipado dos 25 assets do tema `.californiaSurf` em `Phone/Assets.xcassets/CaliforniaSurfTheme/`.
enum CaliforniaSurfAsset: String, CaseIterable, Sendable {
    // 4 Surfistas de Stress (512×512): rede, prancha em pé, equilíbrio na onda, vaca
    case stressCharGreat = "cs_stress_char_great"
    case stressCharNormal = "cs_stress_char_normal"
    case stressCharPayAttention = "cs_stress_char_pay_attention"
    case stressCharOverload = "cs_stress_char_overload"

    // 3 Medalhões do Surfista (128×128)
    case stressFaceLow = "cs_stress_face_low"
    case stressFaceNormal = "cs_stress_face_normal"
    case stressFaceHigh = "cs_stress_face_high"

    // 4 Cenários de Praia 70s de Stress (paisagem): palmeiras, píer, onda ao pôr do sol, tubo sob céu vermelho
    case stressBgGreat = "cs_stress_bg_great"
    case stressBgNormal = "cs_stress_bg_normal"
    case stressBgPayAttention = "cs_stress_bg_pay_attention"
    case stressBgOverload = "cs_stress_bg_overload"

    // 2 Assets do Palco Activity (Surf Coach com prancheta + Deck Fitness do Surf Shack)
    case activityCoach = "cs_activity_coach"
    case activityBg = "cs_activity_bg"

    // 12 Ícones UI Retro Surf (128×128)
    case iconHeart = "cs_icon_heart"
    case iconBattery = "cs_icon_battery"
    case iconSleep = "cs_icon_sleep"
    case iconLungs = "cs_icon_lungs"
    case iconHRV = "cs_icon_hrv"
    case iconTemp = "cs_icon_temp"
    case iconSpO2 = "cs_icon_spo2"
    case iconFlame = "cs_icon_flame"
    case iconTimer = "cs_icon_timer"
    case iconTrophy = "cs_icon_trophy"
    case iconDNA = "cs_icon_dna"
    case iconAI = "cs_icon_ai"

    static var iconAssets: [CaliforniaSurfAsset] {
        [
            .iconHeart, .iconBattery, .iconSleep, .iconLungs,
            .iconHRV, .iconTemp, .iconSpO2, .iconFlame,
            .iconTimer, .iconTrophy, .iconDNA, .iconAI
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

    /// `true` só para `.eightBit` (pixel art); os temas padrão e os ilustrados usam
    /// `.interpolation(.high)` + `.antialiased(true)`.
    var usesPixelInterpolation: Bool {
        mode == .eightBit
    }

    /// Temas padrão (`Claro`, `Escuro`, `Mega Escuro`) com os assets modernos de `DefaultModernTheme`.
    var usesDefaultModernAssets: Bool {
        switch mode {
        case .light, .darkGray, .megaDark: return true
        default: return false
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
        case .solarpunk:
            switch zone {
            case .great: return SolarpunkAsset.stressCharGreat.rawValue
            case .normal: return SolarpunkAsset.stressCharNormal.rawValue
            case .payAttention: return SolarpunkAsset.stressCharPayAttention.rawValue
            case .overload: return SolarpunkAsset.stressCharOverload.rawValue
            }
        case .artDeco:
            switch zone {
            case .great: return ArtDecoAsset.stressCharGreat.rawValue
            case .normal: return ArtDecoAsset.stressCharNormal.rawValue
            case .payAttention: return ArtDecoAsset.stressCharPayAttention.rawValue
            case .overload: return ArtDecoAsset.stressCharOverload.rawValue
            }
        case .californiaSurf:
            switch zone {
            case .great: return CaliforniaSurfAsset.stressCharGreat.rawValue
            case .normal: return CaliforniaSurfAsset.stressCharNormal.rawValue
            case .payAttention: return CaliforniaSurfAsset.stressCharPayAttention.rawValue
            case .overload: return CaliforniaSurfAsset.stressCharOverload.rawValue
            }
        case .light, .darkGray, .megaDark:
            switch zone {
            case .great: return DefaultModernAsset.stressCharGreat.rawValue
            case .normal: return DefaultModernAsset.stressCharNormal.rawValue
            case .payAttention: return DefaultModernAsset.stressCharPayAttention.rawValue
            case .overload: return DefaultModernAsset.stressCharOverload.rawValue
            }
        case .eightBit:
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
        case .solarpunk:
            switch bucket {
            case .low: return SolarpunkAsset.stressFaceLow.rawValue
            case .normal: return SolarpunkAsset.stressFaceNormal.rawValue
            case .high: return SolarpunkAsset.stressFaceHigh.rawValue
            }
        case .artDeco:
            switch bucket {
            case .low: return ArtDecoAsset.stressFaceLow.rawValue
            case .normal: return ArtDecoAsset.stressFaceNormal.rawValue
            case .high: return ArtDecoAsset.stressFaceHigh.rawValue
            }
        case .californiaSurf:
            switch bucket {
            case .low: return CaliforniaSurfAsset.stressFaceLow.rawValue
            case .normal: return CaliforniaSurfAsset.stressFaceNormal.rawValue
            case .high: return CaliforniaSurfAsset.stressFaceHigh.rawValue
            }
        case .light, .darkGray, .megaDark:
            switch bucket {
            case .low: return DefaultModernAsset.stressFaceLow.rawValue
            case .normal: return DefaultModernAsset.stressFaceNormal.rawValue
            case .high: return DefaultModernAsset.stressFaceHigh.rawValue
            }
        case .eightBit:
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
        case .solarpunk:
            switch zone {
            case .great: return SolarpunkAsset.stressBgGreat.rawValue
            case .normal: return SolarpunkAsset.stressBgNormal.rawValue
            case .payAttention: return SolarpunkAsset.stressBgPayAttention.rawValue
            case .overload: return SolarpunkAsset.stressBgOverload.rawValue
            }
        case .artDeco:
            switch zone {
            case .great: return ArtDecoAsset.stressBgGreat.rawValue
            case .normal: return ArtDecoAsset.stressBgNormal.rawValue
            case .payAttention: return ArtDecoAsset.stressBgPayAttention.rawValue
            case .overload: return ArtDecoAsset.stressBgOverload.rawValue
            }
        case .californiaSurf:
            switch zone {
            case .great: return CaliforniaSurfAsset.stressBgGreat.rawValue
            case .normal: return CaliforniaSurfAsset.stressBgNormal.rawValue
            case .payAttention: return CaliforniaSurfAsset.stressBgPayAttention.rawValue
            case .overload: return CaliforniaSurfAsset.stressBgOverload.rawValue
            }
        case .light, .darkGray, .megaDark:
            switch zone {
            case .great: return DefaultModernAsset.stressBgGreat.rawValue
            case .normal: return DefaultModernAsset.stressBgNormal.rawValue
            case .payAttention: return DefaultModernAsset.stressBgPayAttention.rawValue
            case .overload: return DefaultModernAsset.stressBgOverload.rawValue
            }
        case .eightBit:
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
        case .solarpunk:
            switch zone {
            case .great: return "FLORESCENDO // GREAT"
            case .normal: return "EQUILÍBRIO // NORMAL"
            case .payAttention: return "ESTUFA QUENTE // PAY ATTENTION"
            case .overload: return "VAPOR CRÍTICO // OVERLOAD"
            }
        case .artDeco:
            switch zone {
            case .great: return "ESPLENDOR // GREAT"
            case .normal: return "HARMONIA // NORMAL"
            case .payAttention: return "ATENÇÃO // PAY ATTENTION"
            case .overload: return "SOBRECARGA // OVERLOAD"
            }
        case .californiaSurf:
            switch zone {
            case .great: return "ONDA PERFEITA // GREAT"
            case .normal: return "MARÉ CALMA // NORMAL"
            case .payAttention: return "VENTO FORTE // PAY ATTENTION"
            case .overload: return "CALDO GIGANTE // OVERLOAD"
            }
        case .light, .darkGray, .megaDark, .eightBit:
            return zone.pixelTitle
        }
    }

    /// Só o nome temático ("FLORESCENDO"), para colunas estreitas onde "FLORESCENDO // GREAT" ficaria ilegível.
    func stressZoneShortTitle(for zone: StressZone) -> String {
        stressZoneSubtitle(for: zone).components(separatedBy: " // ").first ?? zone.pixelTitle
    }

    func stressMatrixSubtitle(for bucket: StressLevelBucket) -> String {
        switch mode {
        case .pitWall:
            switch bucket {
            case .low: return "COOL"
            case .normal: return "NOMINAL"
            case .high: return "OVERHEAT"
            }
        case .solarpunk:
            switch bucket {
            case .low: return "CALMO"
            case .normal: return "EQUILÍBRIO"
            case .high: return "VAPOR"
            }
        case .artDeco:
            switch bucket {
            case .low: return "ESPLENDOR"
            case .normal: return "HARMONIA"
            case .high: return "SOBRECARGA"
            }
        case .californiaSurf:
            switch bucket {
            case .low: return "ONDA PERFEITA"
            case .normal: return "MARÉ CALMA"
            case .high: return "CALDO GIGANTE"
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
        case .solarpunk:
            // Scrim reforçado especialmente para o cenário ensolarado `GREAT` (golden hour)
            switch zone {
            case .great: return 0.58
            case .normal: return 0.48
            case .payAttention: return 0.50
            case .overload: return 0.44
            }
        case .artDeco:
            // Scrim calibrado por cenário Art Déco (terraço crepúsculo, observatório, relógio âmbar, turbina carmim)
            switch zone {
            case .great: return 0.52
            case .normal: return 0.44
            case .payAttention: return 0.50
            case .overload: return 0.46
            }
        case .californiaSurf:
            // Cenários de pôr do sol bem claros (céu laranja/mostarda) pedem scrim um pouco mais forte.
            switch zone {
            case .great: return 0.56
            case .normal: return 0.48
            case .payAttention: return 0.54
            case .overload: return 0.48
            }
        case .light:
            if isLight {
                // Cenários modernos: piscina/lounge claros pedem véu leve; crepúsculo/tempestade, véu forte.
                switch zone {
                case .great: return 0.42
                case .normal: return 0.38
                case .payAttention: return 0.54
                case .overload: return 0.56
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

    /// Raio de blur dos cenários de fundo (Stress e Activity): 1.1 nos temas padrão e no 8-Bit,
    /// 0.4 nos temas ilustrados (Pit Wall, Solarpunk, Art Déco, Califórnia Surf).
    var stageBackgroundBlurRadius: CGFloat {
        switch mode {
        case .light, .darkGray, .megaDark, .eightBit: return 1.1
        case .pitWall, .solarpunk, .artDeco, .californiaSurf: return 0.4
        }
    }

    var stressBackgroundBlurRadius: CGFloat { stageBackgroundBlurRadius }

    // MARK: - Activity Coach (Personagem & Cenário)

    var activityCoachAsset: String {
        switch mode {
        case .pitWall: return PitWallAsset.activityCoach.rawValue
        case .solarpunk: return SolarpunkAsset.activityCoach.rawValue
        case .artDeco: return ArtDecoAsset.activityCoach.rawValue
        case .californiaSurf: return CaliforniaSurfAsset.activityCoach.rawValue
        case .light, .darkGray, .megaDark: return DefaultModernAsset.activityCoach.rawValue
        case .eightBit: return "activity_coach_avatar"
        }
    }

    var activityBackgroundAsset: String {
        switch mode {
        case .pitWall: return PitWallAsset.activityBg.rawValue
        case .solarpunk: return SolarpunkAsset.activityBg.rawValue
        case .artDeco: return ArtDecoAsset.activityBg.rawValue
        case .californiaSurf: return CaliforniaSurfAsset.activityBg.rawValue
        case .light, .darkGray, .megaDark: return DefaultModernAsset.activityBg.rawValue
        case .eightBit: return "activity_gym_bg"
        }
    }

    var activityBackgroundBlurRadius: CGFloat { stageBackgroundBlurRadius }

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
            case .timer, .hourglass: return PitWallAsset.iconTimer.rawValue
            case .goal: return PitWallAsset.iconFlag.rawValue
            case .dna, .vial: return PitWallAsset.iconDNA.rawValue
            // Os 12 ícones do tema não têm caminhada nem halteres: usa os vetores do app, na cor da métrica.
            case .steps: return VitalIcon.walk.rawValue
            case .dumbbell: return VitalIcon.dumbbell.rawValue
            case .aiCoach: return PitWallAsset.iconRadio.rawValue
            }
        case .solarpunk:
            switch key {
            case .heart: return SolarpunkAsset.iconHeart.rawValue
            case .battery: return SolarpunkAsset.iconEnergy.rawValue
            case .sleep: return SolarpunkAsset.iconSleep.rawValue
            case .lungs: return SolarpunkAsset.iconLungs.rawValue
            case .hrv: return SolarpunkAsset.iconHRV.rawValue
            case .temperature: return SolarpunkAsset.iconTemp.rawValue
            case .spo2: return SolarpunkAsset.iconSpO2.rawValue
            case .flame: return SolarpunkAsset.iconFlame.rawValue
            case .timer, .hourglass: return SolarpunkAsset.iconTimer.rawValue
            case .goal: return SolarpunkAsset.iconGoal.rawValue
            case .dna, .vial: return SolarpunkAsset.iconDNA.rawValue
            // Os 12 ícones do tema não têm caminhada nem halteres: usa os vetores do app, na cor da métrica.
            case .steps: return VitalIcon.walk.rawValue
            case .dumbbell: return VitalIcon.dumbbell.rawValue
            case .aiCoach: return SolarpunkAsset.iconAI.rawValue
            }
        case .artDeco:
            switch key {
            case .heart: return ArtDecoAsset.iconHeart.rawValue
            case .battery: return ArtDecoAsset.iconEnergy.rawValue
            case .sleep: return ArtDecoAsset.iconSleep.rawValue
            case .lungs: return ArtDecoAsset.iconLungs.rawValue
            case .hrv: return ArtDecoAsset.iconHRV.rawValue
            case .temperature: return ArtDecoAsset.iconTemp.rawValue
            case .spo2: return ArtDecoAsset.iconSpO2.rawValue
            case .flame: return ArtDecoAsset.iconFlame.rawValue
            case .timer, .hourglass: return ArtDecoAsset.iconTimer.rawValue
            case .goal: return ArtDecoAsset.iconGoal.rawValue
            case .dna, .vial: return ArtDecoAsset.iconDNA.rawValue
            // Os 12 ícones do tema não têm caminhada nem halteres: usa os vetores do app, na cor da métrica.
            case .steps: return VitalIcon.walk.rawValue
            case .dumbbell: return VitalIcon.dumbbell.rawValue
            case .aiCoach: return ArtDecoAsset.iconAI.rawValue
            }
        case .californiaSurf:
            switch key {
            case .heart: return CaliforniaSurfAsset.iconHeart.rawValue
            case .battery: return CaliforniaSurfAsset.iconBattery.rawValue
            case .sleep: return CaliforniaSurfAsset.iconSleep.rawValue
            case .lungs: return CaliforniaSurfAsset.iconLungs.rawValue
            case .hrv: return CaliforniaSurfAsset.iconHRV.rawValue
            case .temperature: return CaliforniaSurfAsset.iconTemp.rawValue
            case .spo2: return CaliforniaSurfAsset.iconSpO2.rawValue
            case .flame: return CaliforniaSurfAsset.iconFlame.rawValue
            case .timer, .hourglass: return CaliforniaSurfAsset.iconTimer.rawValue
            case .goal: return CaliforniaSurfAsset.iconTrophy.rawValue
            case .dna, .vial: return CaliforniaSurfAsset.iconDNA.rawValue
            // Os 12 ícones do tema não têm caminhada nem halteres: usa os vetores do app, na cor da métrica.
            case .steps: return VitalIcon.walk.rawValue
            case .dumbbell: return VitalIcon.dumbbell.rawValue
            case .aiCoach: return CaliforniaSurfAsset.iconAI.rawValue
            }
        }
    }
}

/// Renderiza um sprite ou ícone de tema respeitando a regra de interpolação:
/// - `.interpolation(.none)` exclusivamente quando `usesPixelInterpolation == true` (8-Bit)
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
