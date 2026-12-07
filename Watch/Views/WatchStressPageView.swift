import Charts
import SwiftUI

/// Página 3 — Stress 24h (atual / médio / pico), gráfico em Swift Charts e "Sincronizar Agora".
struct WatchStressPageView: View {
    @EnvironmentObject private var sync: WatchSyncManager
    @ScaledMetric(relativeTo: .body) private var chartHeight = WatchTheme.Metric.chartHeight

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.m) {
                WatchSyncBanner()
                WatchPageTitle(title: "Stress 24h", systemImage: "gauge.with.needle", tint: WatchTheme.drain)
                if let snapshot = sync.snapshot {
                    content(snapshot)
                } else {
                    WatchWaitingForPhoneView()
                }
                syncButton
            }
            .padding(.horizontal, WatchTheme.Spacing.xs)
        }
        .containerBackground(WatchTheme.background, for: .tabView)
        .accessibilityIdentifier("watch.page.stress")
    }

    @ViewBuilder
    private func content(_ s: WatchSyncSnapshot) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: WatchTheme.Spacing.s) {
                stat("Atual", s.currentStress)
                stat("Média", s.averageStress)
                stat("Pico", s.highestStress)
            }
            VStack(spacing: WatchTheme.Spacing.xs) {
                stat("Atual", s.currentStress)
                stat("Média", s.averageStress)
                stat("Pico", s.highestStress)
            }
        }

        if let current = s.currentStress {
            WatchPill(
                text: "Nível \(WatchTheme.StressBand(value: current).label.lowercased())",
                tint: WatchTheme.stressColor(for: current)
            )
        }

        WatchCard {
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.xs) {
                if s.stressRangeIsEmpty {
                    Text("Sem blocos de stress medidos hoje.")
                        .font(.caption2)
                        .foregroundStyle(WatchTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    stressChart(s.compactStressBlocks)
                        .frame(height: max(chartHeight, WatchTheme.Metric.chartHeight))
                }
                legend
            }
        }

        if s.epocActive {
            Text("EPOC ativo: corpo ainda em recuperação pós-treino.")
                .font(.caption2)
                .foregroundStyle(WatchTheme.workout)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func stat(_ label: String, _ value: Int?) -> some View {
        VStack(spacing: 0) {
            Text(value.map(String.init) ?? "--")
                .font(.system(.title3, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(WatchTheme.stressColor(for: value))
                .lineLimit(1)
                .fixedSize()
            Text(label)
                .font(.caption2)
                .foregroundStyle(WatchTheme.textSecondary)
                .fixedSize()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, WatchTheme.Spacing.xs)
        .background(
            RoundedRectangle(cornerRadius: WatchTheme.Radius.pill, style: .continuous)
                .fill(WatchTheme.surface)
        )
        .accessibilityElement(children: .combine)
    }

    private func stressChart(_ points: [CompactStressPoint]) -> some View {
        Chart {
            ForEach(points) { point in
                if point.isWorkout {
                    BarMark(
                        x: .value("Bloco", point.index),
                        y: .value("Stress", 100)
                    )
                    .foregroundStyle(WatchTheme.workout.opacity(0.35))
                } else if let value = point.value {
                    BarMark(
                        x: .value("Bloco", point.index),
                        y: .value("Stress", max(value, 2))
                    )
                    .foregroundStyle(WatchTheme.stressColor(for: value))
                }
            }
        }
        .chartXScale(domain: 0...WatchSyncSnapshot.maxStressBlocks)
        .chartYScale(domain: 0...100)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: [0, 12, 24, 36, 48]) { value in
                AxisGridLine()
                    .foregroundStyle(WatchTheme.surfaceElevated)
                AxisValueLabel {
                    if let index = value.as(Int.self) {
                        Text("\(index / 2)h")
                            .font(.caption2)
                            .foregroundStyle(WatchTheme.textSecondary)
                    }
                }
            }
        }
        .accessibilityLabel("Gráfico de stress das últimas 24 horas em blocos de 30 minutos")
    }

    private var legend: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: WatchTheme.Spacing.s) {
                legendItem("Repouso", WatchTheme.StressBand.rest.color)
                legendItem("Alto", WatchTheme.StressBand.high.color)
                legendItem("Treino", WatchTheme.workout)
            }
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.xxs) {
                legendItem("Repouso", WatchTheme.StressBand.rest.color)
                legendItem("Alto", WatchTheme.StressBand.high.color)
                legendItem("Treino", WatchTheme.workout)
            }
        }
    }

    private func legendItem(_ text: String, _ color: Color) -> some View {
        HStack(spacing: WatchTheme.Spacing.xxs) {
            Circle()
                .fill(color)
                .frame(width: WatchTheme.Metric.statusDot, height: WatchTheme.Metric.statusDot)
            Text(text)
                .font(.caption2)
                .foregroundStyle(WatchTheme.textSecondary)
                .fixedSize()
        }
    }

    private var syncButton: some View {
        VStack(alignment: .leading, spacing: WatchTheme.Spacing.xs) {
            Button {
                sync.requestSyncFromPhone()
            } label: {
                HStack(spacing: WatchTheme.Spacing.s) {
                    if sync.syncState == .syncing {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.triangle.2.circlepath")
                    }
                    Text("Sincronizar Agora")
                        .font(.footnote.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
                .foregroundStyle(WatchTheme.background)
            }
            .buttonStyle(.borderedProminent)
            .tint(WatchTheme.charge.opacity(0.85))
            .disabled(sync.syncState == .syncing)
            .accessibilityIdentifier("watch.button.syncNow")

            if let message = sync.syncState.message, sync.syncState != .syncing {
                Text(message)
                    .font(.caption2)
                    .foregroundStyle(sync.syncState == .success ? WatchTheme.charge : WatchTheme.drain)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
