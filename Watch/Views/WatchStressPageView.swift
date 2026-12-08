import Charts
import SwiftUI

/// Página 3 — Stress 24h: Hero Header compacto, gráfico 24h em Swift Charts em cartão translúcido
/// único com estado vazio limpo sem recorte no 42mm e botão "Sincronizar Agora".
struct WatchStressPageView: View {
    @EnvironmentObject private var sync: WatchSyncManager
    @ScaledMetric(relativeTo: .largeTitle) private var heroNumberSize: CGFloat = 38
    @ScaledMetric(relativeTo: .body) private var chartHeight = WatchTheme.Metric.chartHeight

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: WatchTheme.Spacing.m) {
                    WatchOfflineMicroBadge()
                    if let snapshot = sync.snapshot {
                        content(snapshot)
                        WatchSyncNowButton(tint: ambientAccent)
                        WatchSyncFooter(showRefreshButton: false)
                    } else {
                        WatchWaitingForPhoneView()
                    }
                }
                .padding(.horizontal, WatchTheme.Spacing.xs)
                .padding(.bottom, WatchTheme.Spacing.scrollBottom)
            }
            .navigationTitle("Stress")
            .navigationBarTitleDisplayMode(.inline)
        }
        .containerBackground(for: .tabView) {
            WatchAmbientBackground(accent: ambientAccent)
        }
        .accessibilityIdentifier("watch.page.stress")
    }

    private var ambientAccent: Color {
        guard let snapshot = sync.snapshot, !isEmptyStress(snapshot) else {
            return WatchTheme.StressBand.rest.color
        }
        return WatchTheme.stressAmbientColor(for: snapshot.currentStress)
    }

    private func isEmptyStress(_ s: WatchSyncSnapshot) -> Bool {
        WatchLaunchOptions.mockEmptyStress || s.stressRangeIsEmpty
    }

    @ViewBuilder
    private func content(_ s: WatchSyncSnapshot) -> some View {
        let empty = isEmptyStress(s)
        let current = empty ? nil : s.currentStress
        let avg = empty ? nil : s.averageStress
        let peak = empty ? nil : s.highestStress

        heroHeader(current: current, average: avg, peak: peak)

        WatchCard {
            VStack(alignment: .leading, spacing: WatchTheme.Spacing.s) {
                if empty {
                    emptyChartView
                } else {
                    stressChart(s.compactStressBlocks)
                        .frame(height: min(max(chartHeight, 66), 78))
                }
                legend(hasWorkout: !empty && s.compactStressBlocks.contains(where: \.isWorkout))
            }
        }

        if !empty && s.epocActive {
            HStack(spacing: WatchTheme.Spacing.xs) {
                Image(systemName: "flame.fill")
                    .font(.caption2)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(WatchTheme.workout)
                Text("EPOC ativo: recuperação pós-treino.")
                    .font(.caption2)
                    .foregroundStyle(WatchTheme.workout)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, WatchTheme.Spacing.m)
            .padding(.vertical, WatchTheme.Spacing.xs)
            .watchGlassCard(tint: WatchTheme.workout, cornerRadius: WatchTheme.Radius.pill)
        }
    }

    // MARK: - Hero Header (sem 3 caixas cinzas)

    private func heroHeader(current: Int?, average: Int?, peak: Int?) -> some View {
        let currentColor = WatchTheme.stressColor(for: current)
        let band = current.map(WatchTheme.StressBand.init(value:))

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: WatchTheme.Spacing.m) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(current.map(String.init) ?? "--")
                        .font(.system(size: min(heroNumberSize, 40), weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(currentColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    if let band {
                        WatchPill(text: band.label, tint: band.color)
                    } else {
                        Text("Sem leitura")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(WatchTheme.textTertiary)
                    }
                }

                Spacer(minLength: WatchTheme.Spacing.xs)

                VStack(alignment: .trailing, spacing: WatchTheme.Spacing.xs) {
                    compactStat(label: "Méd", value: average)
                    compactStat(label: "Pico", value: peak)
                }
            }

            VStack(alignment: .leading, spacing: WatchTheme.Spacing.xs) {
                HStack(alignment: .firstTextBaseline, spacing: WatchTheme.Spacing.s) {
                    Text(current.map(String.init) ?? "--")
                        .font(.system(size: min(heroNumberSize, 40), weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(currentColor)
                    if let band {
                        WatchPill(text: band.label, tint: band.color)
                    }
                }
                HStack(spacing: WatchTheme.Spacing.l) {
                    compactStat(label: "Méd", value: average)
                    compactStat(label: "Pico", value: peak)
                }
            }
        }
        .padding(.horizontal, WatchTheme.Spacing.xxs)
        .accessibilityElement(children: .combine)
    }

    private func compactStat(label: String, value: Int?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: WatchTheme.Spacing.xs) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(WatchTheme.textTertiary)
                .fixedSize()
            Text(WatchFormat.integer(value))
                .font(.system(.footnote, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(WatchTheme.textPrimary)
                .fixedSize()
        }
    }

    // MARK: - Gráfico 24h & Estado Vazio

    private var emptyChartView: some View {
        HStack(spacing: WatchTheme.Spacing.s) {
            Image(systemName: "waveform.path")
                .font(.footnote)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(WatchTheme.textTertiary)
            Text("Aguardando leituras")
                .font(.caption2.weight(.medium))
                .foregroundStyle(WatchTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, WatchTheme.Spacing.l)
        .accessibilityIdentifier("watch.stress.empty")
    }

    private func stressChart(_ points: [CompactStressPoint]) -> some View {
        Chart {
            ForEach(points) { point in
                if point.isWorkout {
                    BarMark(
                        x: .value("Bloco", point.index),
                        y: .value("Stress", 100)
                    )
                    .foregroundStyle(WatchTheme.workout.opacity(0.28))
                    .cornerRadius(2)
                } else if let value = point.value {
                    BarMark(
                        x: .value("Bloco", point.index),
                        y: .value("Stress", max(value, 3))
                    )
                    .foregroundStyle(WatchTheme.stressColor(for: value))
                    .cornerRadius(2)
                }
            }
        }
        .chartXScale(domain: 0...WatchSyncSnapshot.maxStressBlocks)
        .chartYScale(domain: 0...100)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: [0, 12, 24, 36, 48]) { value in
                AxisGridLine()
                    .foregroundStyle(Color.white.opacity(0.10))
                AxisValueLabel {
                    if let index = value.as(Int.self) {
                        Text("\(index / 2)h")
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(WatchTheme.textTertiary)
                            .minimumScaleFactor(0.75)
                    }
                }
            }
        }
        .accessibilityLabel("Gráfico de stress das últimas 24 horas em blocos de 30 minutos")
    }

    private func legend(hasWorkout: Bool) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: WatchTheme.Spacing.m) {
                legendItem("Repouso", WatchTheme.StressBand.rest.color)
                legendItem("Alto", WatchTheme.StressBand.high.color)
                if hasWorkout {
                    legendItem("Treino", WatchTheme.workout)
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)

            HStack(spacing: WatchTheme.Spacing.m) {
                legendItem("Repouso", WatchTheme.StressBand.rest.color)
                legendItem("Alto", WatchTheme.StressBand.high.color)
            }
            .frame(maxWidth: .infinity, alignment: .center)

            VStack(alignment: .leading, spacing: WatchTheme.Spacing.xxs) {
                legendItem("Repouso", WatchTheme.StressBand.rest.color)
                legendItem("Alto", WatchTheme.StressBand.high.color)
            }
        }
    }

    private func legendItem(_ text: String, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: WatchTheme.Metric.statusDot, height: WatchTheme.Metric.statusDot)
            Text(text)
                .font(.caption2)
                .foregroundStyle(WatchTheme.textSecondary)
                .fixedSize()
        }
    }
}
