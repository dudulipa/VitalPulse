import SwiftUI

/// Geometria única do medidor de Idade Biológica (ferradura de `270°` aberta na base, `0.0` às 12h).
/// Os 8 temas desenham o arco com estes valores; ornamentos de tema ficam no próprio traço
/// ou na margem externa, nunca encolhendo o arco nem invadindo o miolo do texto.
struct BiologicalAgeGaugeMetrics: Equatable {
    /// Diâmetro da linha média do traço (borda externa = `arcDiameter + lineWidth`).
    let arcDiameter: CGFloat
    let lineWidth: CGFloat
    /// Faixa fora do traço reservada a ticks, losango, sol e anéis de cada tema.
    let ornamentMargin: CGFloat
    /// Folga mínima entre o texto central e a borda interna do traço.
    let labelClearance: CGFloat
    let startDegrees: Double
    let sweepDegrees: Double

    static let hero = BiologicalAgeGaugeMetrics(
        arcDiameter: 242,
        lineWidth: 28,
        ornamentMargin: 14,
        labelClearance: 18,
        startDegrees: 135,
        sweepDegrees: 270
    )

    /// Os 8 temas compartilham a mesma geometria hero do modo padrão.
    static func forTheme(_ mode: AppThemeMode) -> BiologicalAgeGaugeMetrics { .hero }

    var radius: CGFloat { arcDiameter / 2 }
    var outerDiameter: CGFloat { arcDiameter + lineWidth }
    var innerClearDiameter: CGFloat { arcDiameter - lineWidth }
    /// Caixa quadrada comum aos 8 temas (traço + margem de ornamentos).
    var boxSide: CGFloat { outerDiameter + 2 * ornamentMargin }
    /// Altura útil da caixa: o vão inferior da ferradura não ocupa layout.
    var visibleHeight: CGFloat { boxSide / 2 * (1 + CGFloat(sin(startDegrees * .pi / 180))) }
    var labelMaxWidth: CGFloat { innerClearDiameter - 2 * labelClearance }

    /// Ângulo a partir do topo (`0°` = 12h, `-135°` = `-10 anos`, `+135°` = `+10 anos`).
    func indicatorAngle(for deltaYears: Double) -> Double {
        min(max(deltaYears, -10), 10) / 10 * (sweepDegrees / 2)
    }
}

/// Valor central (`-3.0`) + subtítulo do medidor, o mesmo nos 8 temas (só fonte e cor mudam via tema).
struct BiologicalAgeCenterLabel: View {
    @ActiveTheme private var theme
    @State private var signWidth: CGFloat = 0

    let deltaYears: Double
    let formattedDelta: String
    let subtitleUppercase: String

    /// Fração da largura do sinal devolvida à direita: o `-` pesa pouco, então o bloco anda ~20% do sinal para a esquerda.
    static let opticalSignBalance: CGFloat = 0.4

    var body: some View {
        let metrics = BiologicalAgeGaugeMetrics.forTheme(theme.mode)
        let numberFont = Theme.Typography.font(.heroGiantNumber, for: theme.mode)
        let sign = formattedDelta.first.map(String.init) ?? ""
        let hasSign = sign == "-" || sign == "+"
        let tracking: CGFloat = theme.isEightBit ? 0.4 : 1.4

        VStack(spacing: 6) {
            Text(formattedDelta)
                .font(numberFont)
                .monospacedDigit()
                .foregroundStyle(theme.biologyHeroNumberGradient(for: deltaYears))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .contentTransition(.numericText())
                .padding(.trailing, hasSign ? signWidth * Self.opticalSignBalance : 0)
                .background(alignment: .leading) {
                    Text(sign)
                        .font(numberFont)
                        .hidden()
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { signWidth = $0 }
                }

            Text(subtitleUppercase)
                .font(Theme.Typography.font(.badge, for: theme.mode))
                .tracking(tracking)
                // `.tracking` também soma após o último glifo: devolve o espaço à esquerda para centrar a palavra.
                .padding(.leading, tracking)
                .foregroundStyle(theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: metrics.labelMaxWidth)
        // Micro-ajuste pela abertura inferior da ferradura.
        .offset(y: 4)
        .frame(width: metrics.innerClearDiameter, height: metrics.innerClearDiameter)
        // Acalma o cenário atrás do número.
        .background(theme.background.opacity(0.62), in: Circle())
    }
}
