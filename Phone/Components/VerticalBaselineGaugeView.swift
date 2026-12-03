import SwiftUI

/// Cápsula vertical minimalista indicando a posição da leitura de hoje
/// em relação ao baseline de 30 dias (centro = faixa normal, base = baixo, topo = alto).
struct VerticalBaselineGaugeView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.vitalTheme) private var theme

    let normalizedPosition: Double?
    let tint: Color

    var body: some View {
        let width = Theme.Sizes.verticalGaugeWidth
        let height = Theme.Sizes.verticalGaugeHeight
        let fillInset = Theme.Sizes.verticalGaugeFillInset
        let markerSize = Theme.Sizes.verticalGaugeMarkerSize
        let haloSize = Theme.Sizes.verticalGaugeHaloSize
        let fillWidth = Theme.Sizes.verticalGaugeFillWidth

        ZStack {
            Capsule()
                .fill(theme.gaugeTrack)
                .overlay(
                    Capsule()
                        .strokeBorder(theme.border, lineWidth: Theme.Sizes.borderWidth)
                )

            VStack {
                Capsule()
                    .fill(theme.gaugeTick)
                    .frame(
                        width: Theme.Sizes.verticalGaugeTickWidth,
                        height: Theme.Sizes.verticalGaugeTickHeight
                    )
                Spacer(minLength: 0)
                Capsule()
                    .fill(theme.gaugeTick)
                    .frame(
                        width: Theme.Sizes.verticalGaugeTickWidth,
                        height: Theme.Sizes.verticalGaugeTickHeight
                    )
            }
            .padding(.vertical, Theme.Sizes.verticalGaugeTickInset)

            if let position = normalizedPosition {
                let clamped = min(max(position, 0.08), 0.92)
                let usableHeight = max(1, height - (fillInset * 2) - markerSize)
                let markerY = fillInset + (markerSize / 2) + ((1.0 - clamped) * usableHeight)
                let fillBottomY = height - fillInset
                let fillTopY = max(fillInset, markerY - (fillWidth / 2))
                let fillHeight = max(Theme.Sizes.verticalGaugeMinFillHeight, fillBottomY - fillTopY)
                let fillCenterY = fillBottomY - (fillHeight / 2)

                Capsule()
                    .fill(theme.verticalGaugeGradient(for: tint))
                    .frame(width: fillWidth, height: fillHeight)
                    .position(x: width / 2, y: fillCenterY)

                Circle()
                    .fill(tint.opacity(Theme.Sizes.verticalGaugeHaloOpacity))
                    .frame(width: haloSize, height: haloSize)
                    .position(x: width / 2, y: markerY)

                Circle()
                    .fill(tint)
                    .frame(width: markerSize, height: markerSize)
                    .shadow(
                        color: tint.opacity(Theme.Sizes.mediumFillOpacity),
                        radius: Theme.Sizes.verticalGaugeGlowRadius,
                        x: 0,
                        y: 0
                    )
                    .position(x: width / 2, y: markerY)
            }
        }
        .frame(width: width, height: height)
        .animation(
            reduceMotion
                ? nil
                : .spring(
                    response: Theme.Sizes.ringSpringResponse,
                    dampingFraction: Theme.Sizes.ringSpringDamping
                ),
            value: normalizedPosition
        )
        .accessibilityHidden(true)
    }
}
