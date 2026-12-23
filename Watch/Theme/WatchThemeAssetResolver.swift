import SwiftUI

/// Zona de estresse (mesma fonte de verdade do iPhone: `StressAnalyticsEngine.classify`).
typealias StressZone = StressMoodLevel

/// Biomarcadores com ícone temático no relógio (Sinais + mini-medidores da Energia).
enum BiomarkerKey: String, CaseIterable, Sendable {
    case respiration = "respiration"
    case nocturnalHR = "nocturnal_hr"
    case hrv = "hrv"
    case wristTemp = "wrist_temp"
    case sleep = "sleep"
    case spo2 = "spo2"
    case battery = "battery"
    case effort = "effort"

    /// Fallback para os temas base (Claro / Escuro / Mega Escuro), que usam SF Symbols no relógio.
    var fallbackSymbol: String {
        switch self {
        case .respiration: return "lungs.fill"
        case .nocturnalHR: return "heart.fill"
        case .hrv: return "waveform.path.ecg"
        case .wristTemp: return "thermometer.medium"
        case .sleep: return "moon.zzz.fill"
        case .spo2: return "drop.fill"
        case .battery: return "bolt.fill"
        case .effort: return "flame.fill"
        }
    }
}

/// Resolve sprites/ícones de `Watch/Assets.xcassets/WatchThemeSprites/` a partir do tema sincronizado
/// (`snapshot.themeAccentModeRaw`). Nenhuma imagem trafega pelo WatchConnectivity: só o nome do tema.
struct WatchThemeAssetResolver: Equatable, Sendable {
    let visualTheme: WatchVisualTheme

    init(visualTheme: WatchVisualTheme) {
        self.visualTheme = visualTheme
    }

    init(themeAccentModeRaw: String?) {
        self.init(visualTheme: WatchVisualTheme(themeAccentModeRaw: themeAccentModeRaw))
    }

    /// Prefixo do lote de sprites: `df` = bonecos/cenários modernos dos temas base; `px` = pixel art do 8-Bit.
    private var prefix: String {
        switch visualTheme {
        case .classic: return "df"
        case .eightBit: return "px"
        case .pitWall: return "pw"
        case .solarpunk: return "sp"
        case .artDeco: return "ad"
        case .californiaSurf: return "cs"
        }
    }

    /// `.interpolation(.none)` só para a pixel art do 8-Bit.
    var usesPixelInterpolation: Bool {
        visualTheme == .eightBit
    }

    func stressCharacterAsset(for zone: StressZone) -> String {
        "wt_stress_\(prefix)_\(Self.zoneSuffix(zone))"
    }

    /// Cenário 500x360 de `Watch/Assets.xcassets/WatchThemeBackgrounds/` (mesmo lote do iPhone, crop central).
    /// Temas base usam os cenários modernos `default_stress_bg_*`; o 8-Bit usa os `stress_bg_*` originais, como no iPhone.
    func stressBackgroundAsset(for zone: StressZone) -> String {
        "wt_stress_bg_\(prefix)_\(Self.zoneSuffix(zone))"
    }

    /// Treinador e cenário da página Energia (mesma arte da aba Atividade do iPhone).
    var coachAsset: String { "wt_coach_\(prefix)" }
    var energyBackgroundAsset: String { "wt_energy_bg_\(prefix)" }

    private static func zoneSuffix(_ zone: StressZone) -> String {
        switch zone {
        case .great: return "great"
        case .normal: return "normal"
        case .payAttention: return "pay_attention"
        case .overload: return "overload"
        }
    }

    /// `nil` nos temas base: a view usa `BiomarkerKey.fallbackSymbol` (OLED limpo).
    func iconAsset(for key: BiomarkerKey) -> String? {
        visualTheme == .classic ? nil : "wt_icon_\(prefix)_\(key.rawValue)"
    }

    static let allSpriteNames: [String] = {
        var names = Set<String>()
        for theme in WatchVisualTheme.allCases {
            let resolver = WatchThemeAssetResolver(visualTheme: theme)
            names.insert(resolver.coachAsset)
            StressZone.allCases.forEach { names.insert(resolver.stressCharacterAsset(for: $0)) }
            BiomarkerKey.allCases.forEach { if let name = resolver.iconAsset(for: $0) { names.insert(name) } }
        }
        return names.sorted()
    }()
}

/// Ícone de biomarcador do tema ativo (sprite) ou SF Symbol nos temas base.
struct WatchBiomarkerIcon: View {
    @Environment(\.watchVisualTheme) private var visualTheme
    let key: BiomarkerKey
    var size: CGFloat = 18
    var tint: Color = WatchTheme.textSecondary

    var body: some View {
        let resolver = WatchThemeAssetResolver(visualTheme: visualTheme)
        if let name = resolver.iconAsset(for: key) {
            WatchThemedSprite(name: name, pixel: resolver.usesPixelInterpolation)
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        } else {
            Image(systemName: key.fallbackSymbol)
                .font(.system(size: size * 0.78, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(tint)
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        }
    }
}

/// Sprite com a interpolação correta: `.none` para pixel art, `.high` + antialias para ilustrados.
struct WatchThemedSprite: View {
    let name: String
    let pixel: Bool

    var body: some View {
        if pixel {
            Image(name)
                .resizable()
                .interpolation(.none)
                .scaledToFit()
        } else {
            Image(name)
                .resizable()
                .interpolation(.high)
                .antialiased(true)
                .scaledToFit()
        }
    }
}
