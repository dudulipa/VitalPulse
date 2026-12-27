import SwiftUI
import UIKit

/// Utilitário de tipografia 8-bits autêntica (`Silkscreen`, licença SIL OFL) empacotada no bundle.
/// Faz fallback seguro para monoespaçada negrito caso o SwiftUI Preview não carregue `UIAppFonts`.
enum PixelFont {
    static let boldPostScriptName = "Silkscreen-Bold"
    static let regularPostScriptName = "Silkscreen-Regular"
    static let bundledFileNames: [String] = [
        "Silkscreen-Bold.ttf",
        "Silkscreen-Regular.ttf"
    ]

    /// Verifica em tempo de execução se a fonte 8-bits foi registrada no processo via `UIAppFonts`.
    static func isLoaded(bold: Bool = true) -> Bool {
        let name = bold ? boldPostScriptName : regularPostScriptName
        return UIFont(name: name, size: 16) != nil
    }

    static func font(size: CGFloat, bold: Bool = true, relativeTo textStyle: Font.TextStyle = .body) -> Font {
        let preferred = bold ? boldPostScriptName : regularPostScriptName
        if UIFont(name: preferred, size: size) != nil {
            return .custom(preferred, size: size, relativeTo: textStyle)
        }
        let alternate = bold ? regularPostScriptName : boldPostScriptName
        if UIFont(name: alternate, size: size) != nil {
            return .custom(alternate, size: size, relativeTo: textStyle)
        }
        return .system(size: size, weight: bold ? .black : .bold, design: .monospaced)
    }
}

/// Rótulo curto em caixa-alta dos níveis de Stress, na fonte de cada tema (`Silkscreen` só no 8-Bit).
struct ZoneLabel: View {
    @Environment(\.vitalTheme) private var theme
    @ScaledMetric(relativeTo: .caption) private var typeScale: CGFloat = 1
    let text: String
    let size: CGFloat
    let color: Color
    var alignment: TextAlignment = .center

    var body: some View {
        Text(text)
            .font(font)
            .textCase(.uppercase)
            .tracking(theme.isEightBit || theme.isArtDeco ? 1 : 0.6)
            .foregroundStyle(color)
            .multilineTextAlignment(alignment)
            .lineLimit(1)
            .minimumScaleFactor(0.68)
    }

    private var font: Font {
        let scaled = size * min(typeScale, Theme.Typography.maxTypeScale)
        switch theme.mode {
        case .eightBit: return PixelFont.font(size: size, bold: false, relativeTo: .caption)
        case .pitWall: return .system(size: scaled, weight: .bold, design: .monospaced)
        case .artDeco: return .system(size: scaled, weight: .semibold, design: .serif)
        case .solarpunk, .californiaSurf: return .system(size: scaled, weight: .bold, design: .rounded)
        case .light, .darkGray, .megaDark: return .system(size: scaled * 1.12, weight: .heavy, design: .rounded)
        }
    }
}
