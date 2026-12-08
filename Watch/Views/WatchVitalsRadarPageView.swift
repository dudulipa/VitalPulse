import SwiftUI

/// Página 2 — Grade Bento 2×2 compacta (Sono, VFC explícito RMSSD/SDNN, FC Noturna, Radar)
/// acima da dobra no 42mm + detalhamento das 4 células do Radar Fisiológico abaixo.
struct WatchVitalsRadarPageView: View {
    @EnvironmentObject private var sync: WatchSyncManager
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption2) private var dotSize = WatchTheme.Metric.statusDot
    @ScaledMetric(relativeTo: .body) private var tilePadding = WatchTheme.Metric.compactCardPadding

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: WatchTheme.Spacing.m) {
                        WatchOfflineMicroBadge()
                        if let snapshot = sync.snapshot {
                            content(snapshot)
                        } else {
                            WatchWaitingForPhoneView()
                        }
                    }
                    .padding(.horizontal, WatchTheme.Spacing.xs)
                    .padding(.bottom, WatchTheme.Spacing.scrollBottom)
                }
                .onAppear {
                    if let anchor = WatchLaunchOptions.scrollAnchor {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            proxy.scrollTo(anchor, anchor: .top)
                        }
                    }
                }
            }
            .navigationTitle("Vitals")
            .navigationBarTitleDisplayMode(.inline)
        }
        .containerBackground(for: .tabView) {
            WatchAmbientBackground(accent: ambientPrimary, secondary: ambientSecondary)
        }
        .accessibilityIdentifier("watch.page.vitals")
    }

    private var ambientPrimary: Color {
        sync.snapshot?.radarStatusIsElevated == true ? WatchTheme.drain : WatchTheme.vitalsIndigo
    }

    private var ambientSecondary: Color {
        sync.snapshot?.radarStatusIsElevated == true ? WatchTheme.low : WatchTheme.sleep
    }

    @ViewBuilder
    private func content(_ s: WatchSyncSnapshot) -> some View {
        // Grade Bento 2×2 compacta acima da dobra (colapsa para 1 coluna em Dynamic Type muito grande)
        if dynamicTypeSize >= .xxxLarge {
            bentoColumn(s)
        } else {
            ViewThatFits(in: .horizontal) {
                bentoGrid(s)
                bentoColumn(s)
            }
        }

        // Abaixo da dobra: detalhamento do Radar Fisiológico
        radarDetailSection(s)
            .id("radar")
            .padding(.top, WatchTheme.Spacing.xs)

        Text("Indicadores de bem-estar comparados à sua faixa pessoal. Não é diagnóstico médico.")
            .font(.caption2)
            .foregroundStyle(WatchTheme.textTertiary)
            .fixedSize(horizontal: false, vertical: true)

        WatchSyncFooter(showRefreshButton: false)
    }

    // MARK: - Grade Bento 2×2

    private func bentoGrid(_ s: WatchSyncSnapshot) -> some View {
        Grid(horizontalSpacing: WatchTheme.Spacing.s, verticalSpacing: WatchTheme.Spacing.s) {
            GridRow {
                sleepTile(s)
                hrvTile(s)
            }
            GridRow {
                heartRateTile(s)
                radarSummaryTile(s)
            }
        }
    }

    private func bentoColumn(_ s: WatchSyncSnapshot) -> some View {
        VStack(spacing: WatchTheme.Spacing.s) {
            sleepTile(s)
            hrvTile(s)
            heartRateTile(s)
            radarSummaryTile(s)
        }
    }

    private func sleepTile(_ s: WatchSyncSnapshot) -> some View {
        let hasSleep = s.sleepScore != nil || (s.formattedSleepDuration != "0h 00m" && !s.formattedSleepDuration.isEmpty)
        let durationText = hasSleep ? s.formattedSleepDuration : "--"
        let scoreText = s.sleepScore.map { "\($0) pts" } ?? "--"

        return bentoTile(
            icon: "moon.zzz.fill",
            iconTint: WatchTheme.sleep,
            topTrailing: {
                Text(scoreText)
                    .font(.caption2.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(s.sleepScore != nil ? WatchTheme.sleep : WatchTheme.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            },
            value: durationText,
            unit: nil,
            valueColor: WatchTheme.textPrimary,
            label: "Sono"
        )
    }

    private func hrvTile(_ s: WatchSyncSnapshot) -> some View {
        let dotColor = WatchTheme.hrvStatusColor(for: s.hrvStatusLabel, hasValue: s.hrvValueMs != nil)
        let valueText = s.hrvValueMs.map { String(format: "%.0f", $0) } ?? "--"

        return bentoTile(
            icon: "waveform.path.ecg",
            iconTint: WatchTheme.hrv,
            topTrailing: {
                Circle()
                    .fill(dotColor)
                    .frame(width: dotSize, height: dotSize)
                    .shadow(color: dotColor.opacity(0.55), radius: 3)
            },
            value: valueText,
            unit: s.hrvValueMs != nil ? "ms" : nil,
            valueColor: WatchTheme.textPrimary,
            label: s.hrvLabel
        )
    }

    private func heartRateTile(_ s: WatchSyncSnapshot) -> some View {
        let valueText = s.nocturnalLowestHRBpm.map { "\(Int($0.rounded()))" } ?? "--"

        return bentoTile(
            icon: "heart.fill",
            iconTint: WatchTheme.heart,
            topTrailing: { EmptyView() },
            value: valueText,
            unit: s.nocturnalLowestHRBpm != nil ? "bpm" : nil,
            valueColor: WatchTheme.textPrimary,
            label: "FC Noturna"
        )
    }

    private func radarSummaryTile(_ s: WatchSyncSnapshot) -> some View {
        let radarTint = s.radarStatusIsElevated ? WatchTheme.drain : WatchTheme.charge
        let measured = s.radarCells.filter(\.hasData).count
        let total = max(s.radarCells.count, 4)
        let statusTitle = s.radarStatusIsElevated ? "Atenção" : "Estável"

        return bentoTile(
            icon: "dot.radiowaves.left.and.right",
            iconTint: radarTint,
            topTrailing: {
                HStack(spacing: 3) {
                    Text("\(measured)/\(total)")
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(WatchTheme.textSecondary)
                        .lineLimit(1)
                    Circle()
                        .fill(radarTint)
                        .frame(width: dotSize, height: dotSize)
                }
            },
            value: statusTitle,
            unit: nil,
            valueColor: radarTint,
            label: "Radar"
        )
    }

    private func bentoTile<TopTrailing: View>(
        icon: String,
        iconTint: Color,
        @ViewBuilder topTrailing: () -> TopTrailing,
        value: String,
        unit: String?,
        valueColor: Color,
        label: String
    ) -> some View {
        VStack(alignment: .leading, spacing: WatchTheme.Spacing.xs) {
            HStack(alignment: .center, spacing: WatchTheme.Spacing.xs) {
                Image(systemName: icon)
                    .font(.caption.weight(.semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(iconTint)
                Spacer(minLength: 2)
                topTrailing()
            }

            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(valueColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let unit {
                    Text(unit)
                        .font(.caption2)
                        .foregroundStyle(WatchTheme.textSecondary)
                        .lineLimit(1)
                        .fixedSize()
                }
            }

            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(WatchTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .padding(tilePadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .watchGlassCard()
        .accessibilityElement(children: .combine)
    }

    // MARK: - Radar Fisiológico Detalhado (barra lateral 3pt)

    @ViewBuilder
    private func radarDetailSection(_ s: WatchSyncSnapshot) -> some View {
        let radarTint = s.radarStatusIsElevated ? WatchTheme.drain : WatchTheme.charge

        VStack(alignment: .leading, spacing: WatchTheme.Spacing.s) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: WatchTheme.Spacing.s) {
                    Text("Radar Fisiológico")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(WatchTheme.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    WatchPill(
                        text: s.radarStatusIsElevated ? "Atenção • \(s.radarConsecutiveNights)n" : "Estável",
                        tint: radarTint
                    )
                }
                VStack(alignment: .leading, spacing: WatchTheme.Spacing.xs) {
                    Text("Radar Fisiológico")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(WatchTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    WatchPill(
                        text: s.radarStatusIsElevated ? "Atenção • \(s.radarConsecutiveNights)n" : "Estável",
                        tint: radarTint
                    )
                }
            }
            .accessibilityAddTraits(.isHeader)

            if let headline = s.radarHeadline, s.radarStatusIsElevated {
                Text(headline)
                    .font(.caption2)
                    .foregroundStyle(WatchTheme.drain)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: WatchTheme.Spacing.s) {
                ForEach(s.radarCells) { cell in
                    radarDetailRow(cell)
                }
            }
        }
    }

    private func radarDetailRow(_ cell: WatchRadarCell) -> some View {
        let tint: Color = !cell.hasData
            ? WatchTheme.textTertiary
            : (cell.isDeviating ? WatchTheme.drain : WatchTheme.charge)
        let formattedValue = displayValue(for: cell)

        return HStack(spacing: WatchTheme.Spacing.m) {
            Capsule(style: .continuous)
                .fill(tint)
                .frame(width: 3)
                .padding(.vertical, 2)

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: WatchTheme.Spacing.s) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(cell.title)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(WatchTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(cell.statusText)
                            .font(.caption2)
                            .foregroundStyle(tint)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text(formattedValue)
                        .font(.system(.footnote, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(WatchTheme.textPrimary)
                        .fixedSize()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(cell.title)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(WatchTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(formattedValue)
                        .font(.system(.footnote, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(WatchTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(cell.statusText)
                        .font(.caption2)
                        .foregroundStyle(tint)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, WatchTheme.Spacing.m)
        .padding(.vertical, WatchTheme.Spacing.s)
        .watchGlassCard(cornerRadius: WatchTheme.Radius.pill)
        .accessibilityElement(children: .combine)
    }

    private func displayValue(for cell: WatchRadarCell) -> String {
        guard cell.hasData else { return "--" }
        if cell.id == WatchRadarCell.respiratoryID {
            return cell.valueText.replacingOccurrences(of: " rpm", with: " resp/min")
        }
        return cell.valueText
    }
}
