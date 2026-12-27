import SwiftUI

/// Pontos da fonte de dados na aba Atividade (Apple Saúde ou demonstração) e do treino ao ar livre.
extension ThemePalette {
    var activityLiveDot: Color { Self.hex(mode == .light ? 0x16A34A : 0x34D399) }
    var activityDemoDot: Color { Self.hex(mode == .light ? 0xD97706 : 0xFBBF24) }
}
