import SwiftUI

/// Página 2 — Sono, VFC (rótulo explícito RMSSD/SDNN), FC Noturna e Radar Fisiológico 2×2.
struct WatchVitalsRadarPageView: View {
    @EnvironmentObject private var sync: WatchSyncManager
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption2) private var dotSize = WatchTheme.Metric.statusDot

    var body: some View {
        ScrollViewReader { proxy in
            scrollContent
                .onAppear {
                    if let anchor = WatchLaunchOptions.scrollAnchor {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            proxy.scrollTo(anchor, anchor: .top)
                        }
                    }
                }
        }
        .containerBackground(WatchTheme.background, for: .tabView)
        .accessibilityIdentifier("watch.page.vitals")
    }

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.m) {
                WatchSyncBanner()
                WatchPageTitle(title: "Vitals & Radar", systemImage: "waveform.path.ecg", tint: WatchTheme.hrv)
                if let snapshot = sync.snapshot {
                    content(snapshot)
                } else {
                    WatchWaitingForPhoneView()
                }
            }
            .padding(.horizontal, WatchTheme.Spacing.xs)
        }
    }

    @ViewBuilder
    private func content(_ s: WatchSyncSnapshot) -> some View {
        metricCard(
            title: "Sono",
            icon: "moon.zzz.fill",
            tint: WatchTheme.sleep,
            value: s.sleepScore.map { "\($0)" } ?? "--",
            unit: "pts",
            detail: s.formattedSleepDuration
        )

        metricCard(
            title: s.hrvLabel,
            icon: "waveform.path.ecg",
            tint: WatchTheme.hrv,
            value: s.hrvValueMs.map { String(format: "%.0f", $0) } ?? "--",
            unit: "ms",
            detail: s.hrvStatusLabel
        )

        metricCard(
            title: "FC Noturna",
            icon: "heart.fill",
            tint: WatchTheme.heart,
            value: s.nocturnalLowestHRBpm.map { "\(Int($0.rounded()))" } ?? "--",
            unit: "bpm",
            detail: s.restingHRBpm.map { "Repouso \(Int($0.rounded())) bpm" }
        )

        radarSection(s)
            .id("radar")

        Text("Indicadores de bem-estar comparados à sua faixa pessoal. Não é diagnóstico médico.")
            .font(.caption2)
            .foregroundStyle(WatchTheme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func metricCard(
        title: String,
        icon: String,
        tint: Color,
        value: String,
        unit: String,
        detail: String?
    ) -> some View {
        WatchCard {
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.xxs) {
                Label {
                    Text(title)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(WatchTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: icon)
                        .font(.caption2)
                        .foregroundStyle(tint)
                }
                HStack(alignment: .firstTextBaseline, spacing: WatchTheme.Spacing.xs) {
                    Text(value)
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(WatchTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(unit)
                        .font(.caption2)
                        .foregroundStyle(WatchTheme.textSecondary)
                        .fixedSize()
                }
                if let detail {
                    Text(detail)
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(tint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func radarSection(_ s: WatchSyncSnapshot) -> some View {
        VStack(alignment: .leading, spacing: WatchTheme.Spacing.s) {
            Text("Radar Fisiológico")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(WatchTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            WatchPill(
                text: s.radarStatusIsElevated
                    ? "Carga elevada • \(s.radarConsecutiveNights) noites"
                    : "Estável",
                tint: s.radarStatusIsElevated ? WatchTheme.drain : WatchTheme.charge
            )

            if let headline = s.radarHeadline, s.radarStatusIsElevated {
                Text(headline)
                    .font(.caption2)
                    .foregroundStyle(WatchTheme.drain)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Dynamic Type muito grande: lista vertical 1×4; senão 2×2 se couber na largura (42mm).
            if dynamicTypeSize >= .xxxLarge {
                radarList(s.radarCells)
            } else {
                ViewThatFits(in: .horizontal) {
                    radarGrid(s.radarCells)
                    radarList(s.radarCells)
                }
            }
        }
    }

    private func radarGrid(_ cells: [WatchRadarCell]) -> some View {
        Grid(horizontalSpacing: WatchTheme.Spacing.s, verticalSpacing: WatchTheme.Spacing.s) {
            ForEach(Array(stride(from: 0, to: cells.count, by: 2)), id: \.self) { start in
                GridRow {
                    radarCell(cells[start])
                    if start + 1 < cells.count {
                        radarCell(cells[start + 1])
                    } else {
                        Color.clear
                    }
                }
            }
        }
    }

    private func radarList(_ cells: [WatchRadarCell]) -> some View {
        VStack(spacing: WatchTheme.Spacing.s) {
            ForEach(cells) { cell in
                radarCell(cell)
            }
        }
    }

    private func radarCell(_ cell: WatchRadarCell) -> some View {
        let tint: Color = !cell.hasData
            ? WatchTheme.textSecondary
            : (cell.isDeviating ? WatchTheme.drain : WatchTheme.charge)
        return WatchCard(fill: WatchTheme.surfaceElevated) {
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.xxs) {
                Text(cell.title)
                    .font(.caption2)
                    .foregroundStyle(WatchTheme.textSecondary)
                    .fixedSize()
                Text(cell.valueText)
                    .font(.footnote.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(WatchTheme.textPrimary)
                    .fixedSize()
                HStack(spacing: WatchTheme.Spacing.xxs) {
                    Circle()
                        .fill(tint)
                        .frame(width: dotSize, height: dotSize)
                    Text(cell.statusText)
                        .font(.caption2)
                        .foregroundStyle(tint)
                        .fixedSize()
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
