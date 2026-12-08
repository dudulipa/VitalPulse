import SwiftUI

/// Página 1 — Bateria Corporal v3: anel 5–100, +Carga / -Dreno, confiança e Top 3 Fatores.
struct WatchBatteryPageView: View {
    @EnvironmentObject private var sync: WatchSyncManager
    @ScaledMetric(relativeTo: .title) private var ringDiameter = WatchTheme.Metric.ringDiameter
    @ScaledMetric(relativeTo: .title) private var ringLineWidth = WatchTheme.Metric.ringLineWidth

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.m) {
                WatchSyncBanner()
                WatchPageTitle(title: "Bateria Corporal", systemImage: "bolt.heart.fill", tint: WatchTheme.charge)
                if let snapshot = sync.snapshot {
                    content(snapshot)
                } else {
                    WatchWaitingForPhoneView()
                }
            }
            .padding(.horizontal, WatchTheme.Spacing.xs)
        }
        .containerBackground(WatchTheme.background, for: .tabView)
        .accessibilityIdentifier("watch.page.battery")
    }

    @ViewBuilder
    private func content(_ s: WatchSyncSnapshot) -> some View {
        let tint = s.hasBiometricData ? WatchTheme.batteryColor(for: s.batteryLevel) : WatchTheme.textSecondary

        // Arranque Bayesiano visível já na 1ª tela, acima do anel (valor provisório nunca oculto).
        if s.isCalibrating {
            calibrationPill(s)
        }

        ring(s, tint: tint)
            .frame(maxWidth: .infinity)

        ViewThatFits(in: .horizontal) {
            HStack(spacing: WatchTheme.Spacing.s) {
                badge(value: "+\(s.batteryCharged)", label: "Carga", tint: WatchTheme.charge)
                badge(value: "-\(s.batteryDrained)", label: "Dreno", tint: WatchTheme.drain)
            }
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.xs) {
                badge(value: "+\(s.batteryCharged)", label: "Carga", tint: WatchTheme.charge)
                badge(value: "-\(s.batteryDrained)", label: "Dreno", tint: WatchTheme.drain)
            }
        }

        if s.isCalibrating {
            calibrationBadge(s)
        } else {
            WatchPill(text: s.confidenceBadge, tint: WatchTheme.sleep)
        }

        if !s.topContributors.isEmpty {
            WatchCard {
                VStack(alignment: .leading, spacing: WatchTheme.Spacing.s) {
                    Text("Top 3 Fatores")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(WatchTheme.textSecondary)
                    ForEach(s.topContributors) { contributor in
                        contributorRow(contributor)
                    }
                }
            }
        }

        Text("Atualizado às \(WatchFormat.clock(s.generatedAt))")
            .font(.caption2)
            .foregroundStyle(WatchTheme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func ring(_ s: WatchSyncSnapshot, tint: Color) -> some View {
        let diameter = min(ringDiameter, WatchTheme.Metric.ringMaxDiameter)
        let lineWidth = min(ringLineWidth, diameter * 0.12)
        let progress = s.hasBiometricData ? Double(s.batteryLevel) / 100.0 : 0
        return ZStack {
            Circle()
                .stroke(WatchTheme.surfaceElevated, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(s.hasBiometricData ? "\(s.batteryLevel)" : "--")
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(WatchTheme.textPrimary)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text("de 100")
                    .font(.caption2)
                    .foregroundStyle(WatchTheme.textSecondary)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
            }
            .padding(lineWidth)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bateria Corporal")
        .accessibilityValue(s.hasBiometricData ? "\(s.batteryLevel) de 100" : "Sem dados")
    }

    private func calibrationPill(_ s: WatchSyncSnapshot) -> some View {
        Label {
            Text(s.calibrationProgressText ?? "Calibrando")
                .font(.footnote.weight(.bold))
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "hourglass")
                .font(.footnote)
        }
        .foregroundStyle(WatchTheme.drain)
        .padding(.horizontal, WatchTheme.Spacing.m)
        .padding(.vertical, WatchTheme.Spacing.xxs)
        .background(Capsule(style: .continuous).fill(WatchTheme.drain.opacity(0.18)))
        .accessibilityIdentifier("watch.badge.calibrating")
    }

    /// Arranque Bayesiano: explicação do valor provisório (o selo fica acima do anel).
    private func calibrationBadge(_ s: WatchSyncSnapshot) -> some View {
        WatchCard(fill: WatchTheme.drain.opacity(0.16)) {
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.xxs) {
                Label {
                    Text(s.calibrationProgressText ?? "Calibrando")
                        .font(.footnote.weight(.bold))
                        .monospacedDigit()
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "hourglass")
                        .font(.footnote)
                }
                .foregroundStyle(WatchTheme.drain)
                Text("Valor provisório enquanto sua faixa pessoal é aprendida.")
                    .font(.caption2)
                    .foregroundStyle(WatchTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("watch.badge.calibratingDetail")
    }

    private func badge(value: String, label: String, tint: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: WatchTheme.Spacing.xxs) {
            Text(value)
                .font(.footnote.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(tint)
            Text(label)
                .font(.caption2)
                .foregroundStyle(WatchTheme.textSecondary)
        }
        .fixedSize()
        .padding(.horizontal, WatchTheme.Spacing.m)
        .padding(.vertical, WatchTheme.Spacing.xs)
        .background(
            Capsule(style: .continuous)
                .fill(WatchTheme.surface)
        )
        .accessibilityElement(children: .combine)
    }

    private func contributorRow(_ c: BatteryContributor) -> some View {
        let tint = c.pointsDelta >= 0 ? WatchTheme.charge : WatchTheme.drain
        return HStack(alignment: .firstTextBaseline, spacing: WatchTheme.Spacing.s) {
            Image(systemName: c.symbolName)
                .font(.caption2)
                .foregroundStyle(tint)
            Text(c.label)
                .font(.caption2)
                .foregroundStyle(WatchTheme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            Text(c.formattedDelta)
                .font(.caption2.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(tint)
                .fixedSize()
        }
        .accessibilityElement(children: .combine)
    }
}
