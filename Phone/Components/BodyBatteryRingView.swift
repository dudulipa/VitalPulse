import SwiftUI

struct BodyBatteryRingView: View {
    let value: Int?
    let progress: Double
    let displayText: String

    @ScaledMetric(relativeTo: .body) private var ringDiameter: CGFloat = Theme.Sizes.ringDiameter

    private var ringColor: Color {
        Theme.Colors.batteryColor(for: value)
    }

    var body: some View {
        VStack(spacing: Theme.Spacing.xxs) {
            ZStack {
                Circle()
                    .stroke(Theme.Colors.ringTrack, lineWidth: Theme.Sizes.ringLineWidth)

                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        ringColor,
                        style: StrokeStyle(
                            lineWidth: Theme.Sizes.ringLineWidth,
                            lineCap: .round
                        )
                    )
                    .rotationEffect(.degrees(Theme.Sizes.ringStartAngleDegrees))
                    .animation(.spring(response: 0.45, dampingFraction: 0.8), value: progress)

                VStack(spacing: 0) {
                    Text(displayText)
                        .font(Theme.Typography.ringValue)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                        .lineLimit(1)
                        .contentTransition(.numericText())
                }
                .padding(Theme.Spacing.xs)
            }
            .frame(width: ringDiameter, height: ringDiameter)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Bateria Corporal")
            .accessibilityValue(value.map { "\($0) por cento" } ?? "Indisponível")

            Text("Bateria")
                .font(Theme.Typography.captionBold)
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(1)
        }
    }
}
