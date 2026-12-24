import SwiftUI
import UIKit
import WidgetKit

/// O que o cartão desenha: humor do Stress quando há leitura de hoje; senão, o treinador do tema.
struct WatchCardArt: Equatable {
    let scene: String
    let character: String
    let pixel: Bool

    init(state: WatchCardState?, date: Date) {
        let resolver = WatchThemeAssetResolver(themeAccentModeRaw: state?.themeRaw)
        if let state, state.isCurrent(at: date), let zone = StressAnalyticsEngine.moodLevel(for: state.stress) {
            scene = resolver.stressBackgroundAsset(for: zone)
            character = resolver.stressCharacterAsset(for: zone)
            pixel = resolver.usesPixelInterpolation
        } else {
            scene = resolver.energyBackgroundAsset
            character = resolver.coachAsset
            pixel = false
        }
    }

    /// Imagens já no tamanho exato em que aparecem: o WidgetKit recusa bitmaps maiores que o cartão.
    func sceneImage(size: CGSize) -> UIImage? {
        Self.draw(scene, canvas: size, pixel: pixel) { image in
            let scale = max(size.width / image.width, size.height / image.height)
            let fitted = CGSize(width: image.width * scale, height: image.height * scale)
            return CGRect(origin: CGPoint(x: (size.width - fitted.width) / 2, y: (size.height - fitted.height) / 2), size: fitted)
        }
    }

    /// Personagem em close: maior que o cartão, cortado embaixo. Poses largas (surfe, rede) encostam na base.
    func characterImage(size: CGSize) -> UIImage? {
        Self.draw(character, canvas: size, pixel: pixel) { image in
            let scale = min(size.height * 1.5 / image.height, size.width / image.width)
            let fitted = CGSize(width: image.width * scale, height: image.height * scale)
            return CGRect(origin: CGPoint(x: (size.width - fitted.width) / 2, y: max(0, size.height - fitted.height)), size: fitted)
        }
    }

    private static func draw(_ name: String, canvas: CGSize, pixel: Bool, frame: (CGSize) -> CGRect) -> UIImage? {
        guard canvas.width > 0, canvas.height > 0, let image = UIImage(named: name) else { return nil }
        UIGraphicsBeginImageContextWithOptions(canvas, false, 2)
        defer { UIGraphicsEndImageContext() }
        UIGraphicsGetCurrentContext()?.interpolationQuality = pixel ? .none : .high
        image.draw(in: frame(image.size))
        return UIGraphicsGetImageFromCurrentImageContext()
    }
}

/// Cenário do cartão. Fica no fundo do widget: o sistema o remove no mostrador e nos modos tingidos.
struct WatchSmartStackCardBackground: View {
    let state: WatchCardState?
    let date: Date

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black
                if let image = WatchCardArt(state: state, date: date).sceneImage(size: geo.size) {
                    Image(uiImage: image)
                }
                LinearGradient(
                    stops: [.init(color: .black.opacity(0.78), location: 0.38), .init(color: .clear, location: 0.76)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

struct WatchSmartStackCardView: View {
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    let state: WatchCardState?
    let date: Date

    private var theme: WatchVisualTheme { WatchVisualTheme(themeAccentModeRaw: state?.themeRaw) }
    private var current: WatchCardState? { state.flatMap { $0.isCurrent(at: date) ? $0 : nil } }

    var body: some View {
        GeometryReader { geo in
            let characterSize = CGSize(width: geo.size.width * 0.50, height: geo.size.height * 0.95)
            ZStack(alignment: .leading) {
                if let image = WatchCardArt(state: state, date: date).characterImage(size: characterSize) {
                    Image(uiImage: image)
                        .widgetAccentedRenderingMode(.fullColor)
                        .frame(width: geo.size.width, height: geo.size.height, alignment: .bottomTrailing)
                        .offset(x: geo.size.width * 0.03)
                }
                content
                    .frame(width: geo.size.width * 0.54, alignment: .leading)
                    .padding(.leading, showsBackground ? 11 : 2)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
        }
        .environment(\.watchVisualTheme, theme)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("VitalPulse")
        .accessibilityValue(spokenValue)
    }

    /// No tamanho do cartão, a letra pixelada confunde 8 com 3 e 9 com 3.
    private var numberFont: Font {
        theme == .eightBit ? .system(size: 31, weight: .heavy, design: .monospaced) : theme.numberFont(31)
    }

    @ViewBuilder
    private var content: some View {
        if let current, let level = current.batteryLevel {
            let accent = WatchTheme.batteryColor(for: level, visualTheme: theme)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .center, spacing: 5) {
                    Text("\(level)")
                        .font(numberFont)
                        .monospacedDigit()
                        .foregroundStyle(theme.primaryText)
                        .fixedSize()
                    VStack(alignment: .leading, spacing: 0) {
                        Text(theme.label(WatchTheme.batteryStatusLabel(for: level)))
                            .font(theme.labelFont(13).weight(.bold))
                            .foregroundStyle(accent)
                            .widgetAccentable()
                        Text(DateFormat.time.string(from: current.dataTime))
                            .font(theme.labelFont(11))
                            .foregroundStyle(theme.primaryText.opacity(0.85))
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                }
                .fixedSize(horizontal: false, vertical: true)
                if let stress = current.stress {
                    Text(theme.label("Stress \(stress)"))
                        .font(theme.labelFont(12).weight(.semibold))
                        .foregroundStyle(theme.primaryText.opacity(0.92))
                        .lineLimit(1)
                }
                HStack(spacing: 4) {
                    WatchBiomarkerIcon(key: .battery, size: 11, tint: accent)
                    WatchBatteryBar(level: level, tint: accent)
                        .frame(height: 7)
                }
                .widgetAccentable()
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text("VitalPulse")
                    .font(theme.labelFont(17).weight(.bold))
                    .foregroundStyle(theme.primaryText)
                    .widgetAccentable()
                Text("Toque para abrir")
                    .font(theme.labelFont(12))
                    .foregroundStyle(theme.primaryText.opacity(0.85))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
    }

    private var spokenValue: String {
        guard let current, let level = current.batteryLevel else { return "Toque para abrir" }
        let stress = current.stress.map { ", stress \($0)" } ?? ""
        return "Bateria Corporal \(level) de 100, \(WatchTheme.batteryStatusLabel(for: level))\(stress), dados das \(DateFormat.time.string(from: current.dataTime))"
    }
}
