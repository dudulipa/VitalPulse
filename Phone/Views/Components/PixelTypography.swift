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

/// Rótulo dos estados de estresse (`GREAT`, `NORMAL`, `PAY ATTENTION`, `OVERLOAD`, `LOW`, `HIGH`):
/// `Silkscreen` 8-bits no tema `8-Bit`; `SF Pro Rounded` limpa nos temas padrão (Claro / Escuro / Mega Escuro).
struct PixelLabel: View {
    @Environment(\.vitalTheme) private var theme
    let text: String
    var size: CGFloat = 18
    var color: Color
    var bold: Bool = true
    var tracking: CGFloat = 1.2
    var glowRadius: CGFloat = 0
    var glowOpacity: Double = 0.42
    var alignment: TextAlignment = .center
    var lineLimit: Int? = 1
    var relativeTo: Font.TextStyle = .headline

    var body: some View {
        let modern = theme.assetResolver.usesDefaultModernAssets
        Text(text)
            .font(modern
                ? Font.system(size: size * 1.12, weight: bold ? .heavy : .bold, design: .rounded)
                : PixelFont.font(size: size, bold: bold, relativeTo: relativeTo))
            .textCase(.uppercase)
            .tracking(modern ? min(tracking, 0.6) : tracking)
            .foregroundStyle(color)
            .multilineTextAlignment(alignment)
            .lineLimit(lineLimit)
            .minimumScaleFactor(0.68)
            .shadow(
                color: glowRadius > 0 ? color.opacity(glowOpacity) : .clear,
                radius: glowRadius,
                x: 0,
                y: 0
            )
    }
}

/// Modifier reutilizável para aplicar estilo 8-bits a qualquer `Text`.
struct PixelTextModifier: ViewModifier {
    var size: CGFloat = 16
    var color: Color
    var bold: Bool = true
    var tracking: CGFloat = 1.2
    var glowRadius: CGFloat = 0
    var glowOpacity: Double = 0.42

    func body(content: Content) -> some View {
        content
            .font(PixelFont.font(size: size, bold: bold))
            .textCase(.uppercase)
            .tracking(tracking)
            .foregroundStyle(color)
            .shadow(
                color: glowRadius > 0 ? color.opacity(glowOpacity) : .clear,
                radius: glowRadius,
                x: 0,
                y: 0
            )
    }
}

extension View {
    func pixelTextStyle(
        size: CGFloat = 16,
        color: Color,
        bold: Bool = true,
        tracking: CGFloat = 1.2,
        glowRadius: CGFloat = 0,
        glowOpacity: Double = 0.42
    ) -> some View {
        modifier(
            PixelTextModifier(
                size: size,
                color: color,
                bold: bold,
                tracking: tracking,
                glowRadius: glowRadius,
                glowOpacity: glowOpacity
            )
        )
    }
}
