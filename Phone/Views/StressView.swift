import Charts
import SwiftUI

struct StressView: View {
    let appState: AppState
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var selectedHour: Double?

    private var summaryColumns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible(), spacing: Theme.Spacing.sm)]
        }
        return [GridItem(.adaptive(minimum: Theme.Sizes.minCompactColumnWidth), spacing: Theme.Spacing.sm)]
    }

    private var legendColumns: [GridItem] {
        [GridItem(.adaptive(minimum: Theme.Sizes.minCompactColumnWidth), spacing: Theme.Spacing.xs)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            headerSection

            if let summary = appState.computedSummary, let raw = appState.rawMetrics {
                let series = ChartSeriesBuilder.buildStress(stress: summary.stress, rawMetrics: raw)
                if series.segments.isEmpty && series.workoutBands.isEmpty {
                    VitalEmptyStateView(
                        icon: "waveform.path.ecg",
                        title: "Sem leituras de Stress em \(appState.formattedSelectedDate)",
                        message: "A curva de Stress 24h utiliza amostras de frequência cardíaca fora de treinos e VFC (SDNN). Nenhuma amostra suficiente foi encontrada neste dia.",
                        actionTitle: "Recarregar",
                        actionIcon: "arrow.clockwise",
                        action: {
                            Task { await appState.refreshCurrentTab() }
                        }
                    )
                } else {
                    summaryCards(stress: summary.stress, series: series)
                    chartCard(stress: summary.stress, series: series)
                    distributionCard(stress: summary.stress, series: series)
                }
            } else {
                LoadingStateView(
                    message: "Carregando curva de Stress 24h...",
                    cardCount: 2
                )
            }
        }
        .onChange(of: appState.selectedDayKey) { _, _ in
            selectedHour = nil
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.xs) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text("Stress")
                    .font(Theme.Typography.largeTitle)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text("Carga autonômica 24h (0–100) • \(appState.formattedSelectedDate)")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            Spacer(minLength: Theme.Spacing.xs)
            if appState.isLoadingRawMetrics {
                ProgressView()
                    .tint(Theme.Colors.accent)
                    .accessibilityLabel("Atualizando curva de stress")
            }
        }
    }

    // MARK: - 1. Summary Cards (Lowest / Atual / Highest)

    private func summaryCards(stress: StressDayResult, series: StressSeriesData) -> some View {
        let currentZone = stressZoneLabel(for: stress.current)
        return LazyVGrid(columns: summaryColumns, spacing: Theme.Spacing.sm) {
            statTile(
                title: "Lowest",
                value: stress.lowest.map(String.init) ?? "--",
                badge: series.lowestTime.map(Self.formatTime) ?? "Sem leitura",
                color: Theme.Colors.stressCalm,
                historyMetric: .stressDailyLowest,
                inputs: stress.inputsBreakdown
            )
            statTile(
                title: "Atual",
                value: stress.current.map(String.init) ?? "--",
                badge: currentZone,
                color: stressColor(for: stress.current),
                historyMetric: .stressDailyAverage,
                inputs: stress.inputsBreakdown
            )
            statTile(
                title: "Highest",
                value: stress.highest.map(String.init) ?? "--",
                badge: series.highestTime.map(Self.formatTime) ?? "Sem leitura",
                color: Theme.Colors.stressHigh,
                historyMetric: .stressDailyPeak,
                inputs: stress.inputsBreakdown
            )
        }
    }

    private func statTile(
        title: String,
        value: String,
        badge: String,
        color: Color,
        historyMetric: HistoryMetricKind,
        inputs: [MetricInputItem]
    ) -> some View {
        Button {
            appState.openHistory(for: historyMetric, inputs: inputs)
        } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                HStack(spacing: Theme.Spacing.xxs) {
                    Text(title)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                    Spacer(minLength: 0)
                    Image(systemName: "chart.xyaxis.line")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }

                Text(value)
                    .font(Theme.Typography.metricValue)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                    .contentTransition(.numericText())

                HStack(spacing: Theme.Spacing.xxs) {
                    Circle()
                        .fill(color)
                        .frame(width: Theme.Sizes.accentDotSize, height: Theme.Sizes.accentDotSize)
                    Text(badge)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
            .vitalCardStyle(padding: Theme.Spacing.sm)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Stress \(title)")
        .accessibilityValue("\(value), \(badge)")
        .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
    }

    // MARK: - 2. 24h Stress Chart Card

    private func chartCard(stress: StressDayResult, series: StressSeriesData) -> some View {
        let inspectedSlot = selectedHour.flatMap { series.slot(forHour: $0) }
        let hasAnyData = !series.segments.isEmpty

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                    Text("Curva de Stress (0–100)")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    Text("Toque ou arraste no gráfico")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Curva de Stress (0–100)")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Text("Toque ou arraste no gráfico")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }

            if let slot = inspectedSlot {
                inspectionCard(for: slot)
            }

            if !hasAnyData && series.workoutBands.isEmpty {
                emptyStressPlaceholder
            } else {
                Chart {
                    // Faixas horizontais sutis de zonas (Calmo / Moderado / Alto)
                    RectangleMark(
                        xStart: .value("Início", 0),
                        xEnd: .value("Fim", 24),
                        yStart: .value("YMin", 0),
                        yEnd: .value("YMax", 33)
                    )
                    .foregroundStyle(Theme.Colors.stressZoneCalmFill)

                    RectangleMark(
                        xStart: .value("Início", 0),
                        xEnd: .value("Fim", 24),
                        yStart: .value("YMin", 33),
                        yEnd: .value("YMax", 66)
                    )
                    .foregroundStyle(Theme.Colors.stressZoneModerateFill)

                    RectangleMark(
                        xStart: .value("Início", 0),
                        xEnd: .value("Fim", 24),
                        yStart: .value("YMin", 66),
                        yEnd: .value("YMax", 100)
                    )
                    .foregroundStyle(Theme.Colors.stressZoneHighFill)

                    // Faixas explícitas de "Sem dados" (>= 60 min sem leitura)
                    ForEach(series.noDataBands) { band in
                        RectangleMark(
                            xStart: .value("Início Sem Dados", band.startHour),
                            xEnd: .value("Fim Sem Dados", band.endHour),
                            yStart: .value("YMin", 0),
                            yEnd: .value("YMax", 100)
                        )
                        .foregroundStyle(Theme.Colors.chartNoDataFill)
                    }

                    // Faixas explícitas de Treino (excluído do stress)
                    ForEach(series.workoutBands) { band in
                        RectangleMark(
                            xStart: .value("Início Treino", band.startHour),
                            xEnd: .value("Fim Treino", band.endHour),
                            yStart: .value("YMin", 0),
                            yEnd: .value("YMax", 100)
                        )
                        .foregroundStyle(Theme.Colors.chartWorkoutBandFill)
                    }

                    // Segmentos da curva de stress (nunca cruza lacunas .noData nem .workout)
                    ForEach(series.segments) { segment in
                        ForEach(segment.points) { point in
                            LineMark(
                                x: .value("Hora", point.hourOfDay),
                                y: .value("Stress", point.value),
                                series: .value("Segmento", segment.segmentID)
                            )
                            .interpolationMethod(.monotone)
                            .lineStyle(
                                segment.isInterpolated
                                    ? StrokeStyle(
                                        lineWidth: Theme.Sizes.chartLineWidth,
                                        lineCap: .round,
                                        dash: Theme.Sizes.chartDashPattern
                                    )
                                    : StrokeStyle(
                                        lineWidth: Theme.Sizes.chartLineWidth,
                                        lineCap: .round,
                                        lineJoin: .round
                                    )
                            )
                            .foregroundStyle(
                                segment.isInterpolated
                                    ? AnyShapeStyle(Theme.Colors.mockBadgeForeground)
                                    : AnyShapeStyle(
                                        LinearGradient(
                                            stops: [
                                                .init(color: Theme.Colors.stressCalm, location: 0.0),
                                                .init(color: Theme.Colors.stressModerate, location: 0.5),
                                                .init(color: Theme.Colors.stressHigh, location: 1.0)
                                            ],
                                            startPoint: .bottom,
                                            endPoint: .top
                                        )
                                    )
                            )

                            if segment.points.count == 1 {
                                PointMark(
                                    x: .value("Hora", point.hourOfDay),
                                    y: .value("Stress", point.value)
                                )
                                .symbolSize(Theme.Sizes.chartPointSymbolSize)
                                .foregroundStyle(stressColor(for: Int(point.value.rounded())))
                            }
                        }
                    }

                    if let slot = inspectedSlot {
                        let centerHour = (slot.startHour + slot.endHour) / 2.0
                        RuleMark(x: .value("Selecionado", centerHour))
                            .lineStyle(StrokeStyle(lineWidth: Theme.Sizes.chartRuleLineWidth, dash: Theme.Sizes.chartDashPattern))
                            .foregroundStyle(Theme.Colors.chartSelectionLine)

                        if let val = slot.value {
                            PointMark(
                                x: .value("Selecionado", centerHour),
                                y: .value("Stress", val)
                            )
                            .symbolSize(Theme.Sizes.chartPointSymbolSize)
                            .foregroundStyle(stressColor(for: val))
                        }
                    }
                }
                .chartXScale(domain: 0...24)
                .chartYScale(domain: 0...100)
                .chartXSelection(value: $selectedHour)
                .chartXAxis {
                    AxisMarks(values: [0, 6, 12, 18, 24]) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: Theme.Sizes.borderWidth))
                            .foregroundStyle(Theme.Colors.chartGridLine)
                        if let hour = value.as(Int.self) {
                            AxisValueLabel {
                                Text(String(format: "%02dh", hour))
                                    .font(Theme.Typography.captionBold)
                                    .foregroundStyle(Theme.Colors.chartAxisLabel)
                            }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: [0, 33, 66, 100]) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: Theme.Sizes.borderWidth))
                            .foregroundStyle(Theme.Colors.chartGridLine)
                        if let level = value.as(Int.self) {
                            AxisValueLabel {
                                Text("\(level)")
                                    .font(Theme.Typography.captionBold)
                                    .foregroundStyle(Theme.Colors.chartAxisLabel)
                            }
                        }
                    }
                }
                .frame(height: Theme.Sizes.chartHeight)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Gráfico de 24 horas de Stress fisiológico")
                .accessibilityValue(
                    "Mínimo \(stress.lowest.map(String.init) ?? "indisponível"), atual \(stress.current.map(String.init) ?? "indisponível"), máximo \(stress.highest.map(String.init) ?? "indisponível")."
                )
            }

            stressLegend
        }
        .vitalCardStyle()
    }

    private func inspectionCard(for slot: StressInspectionSlot) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            HStack(spacing: Theme.Spacing.xs) {
                Text("\(Self.formatTime(slot.startDate))–\(Self.formatTime(slot.endDate))")
                    .font(Theme.Typography.mono)
                    .foregroundStyle(Theme.Colors.textSecondary)

                Spacer(minLength: Theme.Spacing.xs)

                switch slot.state {
                case .measured:
                    if let val = slot.value {
                        Text("\(val) • \(stressZoneLabel(for: val))")
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(stressColor(for: val))
                    }
                case .interpolated:
                    if let val = slot.value {
                        Text("\(val) • Interpolado (30 min)")
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(Theme.Colors.mockBadgeForeground)
                    }
                case .workout:
                    Text("Treino (excluído do stress)")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.accent)
                case .noData:
                    Text("Sem dados")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }

            if slot.state == .workout, let label = slot.workoutLabel {
                Text("Atividade registrada: \(label)")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            } else if slot.state == .noData {
                Text("Sem leitura de FC por 60 min ou mais neste intervalo (ex.: relógio carregando).")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            } else {
                HStack(spacing: Theme.Spacing.md) {
                    if let hr = slot.heartRateBpm {
                        Text("FC média: \(Self.formatDecimal(hr, digits: 0)) bpm")
                    }
                    if let hrv = slot.hrvSdnnMs {
                        Text("VFC (SDNN): \(Self.formatDecimal(hrv, digits: 1)) ms")
                    }
                }
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
            }
        }
        .padding(Theme.Spacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
    }

    private var emptyStressPlaceholder: some View {
        VStack(alignment: .center, spacing: Theme.Spacing.xs) {
            Image(systemName: "waveform.path.ecg")
                .font(Theme.Typography.title)
                .foregroundStyle(Theme.Colors.textSecondary)
            Text("Sem dados suficientes de frequência cardíaca para gerar a curva de Stress.")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: Theme.Sizes.chartPlaceholderHeight)
        .padding(Theme.Spacing.md)
        .background(Theme.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
    }

    private var stressLegend: some View {
        LazyVGrid(columns: legendColumns, alignment: .leading, spacing: Theme.Spacing.xs) {
            legendDot("Calmo", color: Theme.Colors.stressCalm)
            legendDot("Moderado", color: Theme.Colors.stressModerate)
            legendDot("Alto", color: Theme.Colors.stressHigh)
            legendDot("Interpolado", color: Theme.Colors.mockBadgeForeground)
            legendSwatch("Treino", color: Theme.Colors.chartWorkoutBandFill)
            legendSwatch("Sem dados", color: Theme.Colors.chartNoDataFill)
        }
    }

    private func legendDot(_ label: String, color: Color) -> some View {
        HStack(spacing: Theme.Spacing.xxs) {
            Circle()
                .fill(color)
                .frame(width: Theme.Sizes.accentDotSize, height: Theme.Sizes.accentDotSize)
            Text(label)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(1)
        }
    }

    private func legendSwatch(_ label: String, color: Color) -> some View {
        HStack(spacing: Theme.Spacing.xxs) {
            RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                .fill(color)
                .frame(width: Theme.Sizes.chartLegendSwatchWidth, height: Theme.Sizes.chartLegendSwatchHeight)
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                        .strokeBorder(Theme.Colors.border, lineWidth: Theme.Sizes.borderWidth)
                )
            Text(label)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(1)
        }
    }

    // MARK: - 3. Distribuição e Cobertura do Dia

    private func distributionCard(stress: StressDayResult, series: StressSeriesData) -> some View {
        let totalMinutes = max(
            1,
            series.calmMinutes + series.moderateMinutes + series.highMinutes + series.workoutMinutes + series.noDataMinutes
        )

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack {
                Text("Distribuição e Cobertura")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Text("VFC (SDNN): \(stress.hrvSamplesUsedCount) amostras")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            distributionRow(label: "Calmo (0–33)", minutes: series.calmMinutes, total: totalMinutes, color: Theme.Colors.stressCalm)
            distributionRow(label: "Moderado (34–66)", minutes: series.moderateMinutes, total: totalMinutes, color: Theme.Colors.stressModerate)
            distributionRow(label: "Alto (67–100)", minutes: series.highMinutes, total: totalMinutes, color: Theme.Colors.stressHigh)
            distributionRow(label: "Treino (excluído)", minutes: series.workoutMinutes, total: totalMinutes, color: Theme.Colors.accent)
            distributionRow(label: "Sem dados", minutes: series.noDataMinutes, total: totalMinutes, color: Theme.Colors.textSecondary)
        }
        .vitalCard()
    }

    private func distributionRow(label: String, minutes: Int, total: Int, color: Color) -> some View {
        let fraction = min(max(Double(minutes) / Double(total), 0.0), 1.0)
        return VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            HStack {
                Text(label)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Text(RawSleepSummary.formatDuration(minutes: minutes))
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .monospacedDigit()
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Theme.Colors.ringTrack)
                    Capsule()
                        .fill(color)
                        .frame(width: geo.size.width * fraction)
                }
            }
            .frame(height: Theme.Sizes.progressBarHeight)
        }
    }

    // MARK: - Helpers

    private func stressColor(for value: Int?) -> Color {
        guard let value else { return Theme.Colors.textSecondary }
        if value <= 33 { return Theme.Colors.stressCalm }
        if value <= 66 { return Theme.Colors.stressModerate }
        return Theme.Colors.stressHigh
    }

    private func stressZoneLabel(for value: Int?) -> String {
        guard let value else { return "Sem leitura" }
        if value <= 33 { return "Calmo" }
        if value <= 66 { return "Moderado" }
        return "Alto"
    }

    private static func formatDecimal(_ value: Double, digits: Int) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.numberStyle = .decimal
        f.minimumFractionDigits = digits
        f.maximumFractionDigits = digits
        return f.string(from: NSNumber(value: value)) ?? String(format: "%.\(digits)f", value)
    }

    private static func formatTime(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened))
    }
}
