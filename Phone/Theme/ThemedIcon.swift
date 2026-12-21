import SwiftUI

/// Catálogo tipado dos 24 assets pixel art do tema `.eightBit` em `Phone/Assets.xcassets/PixelTheme/`.
enum PixelAsset: String, CaseIterable, Sendable {
    // 16 Ícones UI 8-Bit (grid base 32×32)
    case iconHeart = "px_icon_heart"
    case iconBattery = "px_icon_battery"
    case iconSleep = "px_icon_sleep"
    case iconLungs = "px_icon_lungs"
    case iconHRV = "px_icon_hrv"
    case iconTemp = "px_icon_temp"
    case iconSpO2 = "px_icon_spo2"
    case iconFlame = "px_icon_flame"
    case iconDumbbell = "px_icon_dumbbell"
    case iconSteps = "px_icon_steps"
    case iconTimer = "px_icon_timer"
    case iconTrophy = "px_icon_trophy"
    case iconDNA = "px_icon_dna"
    case iconHourglass = "px_icon_hourglass"
    case iconVial = "px_icon_vial"
    case iconAI = "px_icon_ai"

    // 4 Ícones do Dock / TabView (grid base 32×32)
    case tabHome = "px_tab_home"
    case tabBiology = "px_tab_biology"
    case tabStress = "px_tab_stress"
    case tabActivity = "px_tab_activity"

    // 4 Sprites de Estado & Candidato a AppIcon (grid base 64×64)
    case stateMascot = "px_state_mascot"
    case stateEmpty = "px_state_empty"
    case stateLoading = "px_state_loading"
    case appIconCandidate = "px_app_icon_candidate"

    /// Mapeia símbolos de esporte/métrica para o ícone pixel art correspondente no tema `.eightBit`.
    static func forSymbol(_ sfSymbol: String) -> PixelAsset? {
        switch sfSymbol {
        case "heart.fill", "heart.circle.fill", "arrow.down.heart.fill", "heart.text.square.fill":
            return .iconHeart
        case "bolt.fill", "bolt.circle.fill", "bolt.horizontal.fill":
            return .iconBattery
        case "bed.double.fill", "moon.stars.fill", "moon.fill":
            return .iconSleep
        case "wind", "lungs.fill":
            return .iconLungs
        case "waveform.path.ecg":
            return .iconHRV
        case "thermometer.medium":
            return .iconTemp
        case "drop.fill":
            return .iconSpO2
        case "flame.fill":
            return .iconFlame
        case "figure.strengthtraining.traditional", "dumbbell.fill", "figure.core.training":
            return .iconDumbbell
        case "figure.walk", "figure.run", "figure.run.circle", "figure.hiking":
            return .iconSteps
        case "clock", "clock.fill", "timer", "stopwatch.fill":
            return .iconTimer
        case "trophy.fill", "target", "checkmark.seal.fill":
            return .iconTrophy
        case "camera.macro", "figure.mind.and.body":
            return .iconDNA
        case "speedometer", "hourglass":
            return .iconHourglass
        case "cross.vial.fill", "testtube.2":
            return .iconVial
        case "sparkles":
            return .iconAI
        default:
            return nil
        }
    }
}

/// Exibe o ícone do tema ativo via `ThemeAssetResolver`:
/// - `.eightBit`: ícone pixel art `px_icon_*` com `.interpolation(.none)`
/// - `.pitWall`: ícone HUD `pw_icon_*` com `.interpolation(.high)` + `.antialiased(true)`
/// - Temas padrão (`light`, `darkGray`, `megaDark`): `SF Symbol` original preservado.
struct ThemedIcon: View {
    @Environment(\.vitalTheme) private var theme

    let sfSymbol: String
    let pixelAsset: String
    let iconKey: VitalIconKey?
    let size: CGFloat
    let sfSize: CGFloat
    let weight: Font.Weight
    let hierarchical: Bool

    init(
        sfSymbol: String,
        pixelAsset: String,
        iconKey: VitalIconKey? = nil,
        size: CGFloat = 16,
        sfSize: CGFloat? = nil,
        weight: Font.Weight = .semibold,
        hierarchical: Bool = false
    ) {
        self.sfSymbol = sfSymbol
        self.pixelAsset = pixelAsset
        self.iconKey = iconKey ?? PixelAsset(rawValue: pixelAsset).flatMap(VitalIconKey.from(pixelAsset:)) ?? VitalIconKey.forSymbol(sfSymbol)
        self.size = size
        self.sfSize = sfSize ?? size
        self.weight = weight
        self.hierarchical = hierarchical
    }

    init(
        sfSymbol: String,
        pixelAsset: PixelAsset,
        size: CGFloat = 16,
        sfSize: CGFloat? = nil,
        weight: Font.Weight = .semibold,
        hierarchical: Bool = false
    ) {
        self.init(
            sfSymbol: sfSymbol,
            pixelAsset: pixelAsset.rawValue,
            iconKey: VitalIconKey.from(pixelAsset: pixelAsset) ?? VitalIconKey.forSymbol(sfSymbol),
            size: size,
            sfSize: sfSize,
            weight: weight,
            hierarchical: hierarchical
        )
    }

    var body: some View {
        let resolver = theme.assetResolver
        if theme.isEightBit {
            ThemedSpriteImage(name: pixelAsset, usesPixelInterpolation: true)
                .frame(width: size, height: size)
        } else if let key = iconKey, let resolvedAsset = resolver.iconAsset(for: key) {
            // Passos e treino caem nos vetores do app; aí vale o do símbolo pedido (corrida ≠ caminhada).
            let vector = VitalIcon(rawValue: resolvedAsset).map { VitalIcon.forSymbol(sfSymbol) ?? $0 }
            ThemedSpriteImage(name: vector?.rawValue ?? resolvedAsset, usesPixelInterpolation: resolver.usesPixelInterpolation)
                .frame(width: size, height: size)
        } else if hierarchical {
            Image(systemName: sfSymbol)
                .symbolRenderingMode(.hierarchical)
                .font(.system(size: sfSize, weight: weight))
        } else {
            Image(systemName: sfSymbol)
                .font(.system(size: sfSize, weight: weight))
        }
    }
}

/// Renderiza um sprite pixel art (`px_state_*`, `px_icon_*`, etc.) garantindo sempre `.interpolation(.none)`
/// antes de `.resizable().scaledToFit()`.
struct PixelSpriteView: View {
    let asset: PixelAsset
    let size: CGFloat

    init(_ asset: PixelAsset, size: CGFloat) {
        self.asset = asset
        self.size = size
    }

    var body: some View {
        Image(asset.rawValue)
            .interpolation(.none)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
