import SwiftUI

struct BodyBatteryRingView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let value: Int?
    let progress: Double
    let displayText: String
    var isCompact: Bool = false

    @ScaledMetric(relativeTo: .body) private var regularRingDiameter: CGFloat = Theme.Sizes.ringDiameter

    private var effectiveDiameter: CGFloat {
        isCompact ? Theme.Sizes.compactRingDiameter : regularRingDiameter
    }

    private var effectiveLineWidth: CGFloat {
        isCompact ? Theme.Sizes.compactRingLineWidth : Theme.Sizes.ringLineWidth
    }

    private var ringColor: Color {
        Theme.Colors.batteryColor(for: value)
    }

    var body: some View {
        VStack(spacing: Theme.Spacing.xxs) {
            ZStack {
                Circle()
                    .stroke(Theme.Colors.ringTrack, lineWidth: effectiveLineWidth)

                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        ringColor,
                        style: StrokeStyle(
                            lineWidth: effectiveLineWidth,
                            lineCap: .round
                        )
                    )
                    .rotationEffect(.degrees(Theme.Sizes.ringStartAngleDegrees))
                    .animation(
                        reduceMotion
                            ? nil
                            : .spring(
                                response: Theme.Sizes.ringSpringResponse,
                                dampingFraction: Theme.Sizes.ringSpringDamping
                            ),
                        value: progress
                    )

                VStack(spacing: 0) {
                    Text(displayText)
                        .font(isCompact ? Theme.Typography.subheadline : Theme.Typography.ringValue)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .monospacedDigit()
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                        .lineLimit(1)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                }
                .padding(isCompact ? Theme.Spacing.xxs : Theme.Spacing.xs)
            }
            .frame(width: effectiveDiameter, height: effectiveDiameter)

            if !isCompact {
                Text("Bateria")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bateria Corporal")
        .accessibilityValue(value.map { "\($0) de 100" } ?? "Indisponível")
    }
}
