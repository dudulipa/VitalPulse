import SwiftUI

/// Geometria única do medidor de Idade Biológica (ferradura de `270°` aberta na base, `0.0` às 12h).
/// Os 8 temas desenham o arco com estes valores; ornamentos de tema ficam no próprio traço
/// ou na margem externa, nunca encolhendo o arco nem invadindo o miolo do personagem.
struct BiologicalAgeGaugeMetrics: Equatable {
    /// Diâmetro da linha média do traço (borda externa = `arcDiameter + lineWidth`).
    let arcDiameter: CGFloat
    let lineWidth: CGFloat
    /// Faixa fora do traço reservada a ticks, losango, sol e anéis de cada tema.
    let ornamentMargin: CGFloat
    let startDegrees: Double
    let sweepDegrees: Double

    static let hero = BiologicalAgeGaugeMetrics(
        arcDiameter: 242,
        lineWidth: 28,
        ornamentMargin: 14,
        startDegrees: 135,
        sweepDegrees: 270
    )

    /// Os 8 temas compartilham a mesma geometria hero do modo padrão.
    static func forTheme(_ mode: AppThemeMode) -> BiologicalAgeGaugeMetrics { .hero }

    var radius: CGFloat { arcDiameter / 2 }
    var outerDiameter: CGFloat { arcDiameter + lineWidth }
    /// Caixa quadrada comum aos 8 temas (traço + margem de ornamentos).
    var boxSide: CGFloat { outerDiameter + 2 * ornamentMargin }

    /// Ângulo a partir do topo (`0°` = 12h, `-135°` = `-10 anos`, `+135°` = `+10 anos`).
    func indicatorAngle(for deltaYears: Double) -> Double {
        min(max(deltaYears, -10), 10) / 10 * (sweepDegrees / 2)
    }
}
