import Charts
import SwiftUI

struct MetricHistoryModalView: View {
    @Bindable var appState: AppState
    let request: HistoryModalRequest

    @Environment(\.dismiss) private var dismiss
    @State private var selectedDate: Date?
    @State private var isTodayDetailsExpanded: Bool = false

    var body: some View {
        let series = appState.buildHistorySeries(
            for: request.metric,
            range: appState.selectedHistoryRange
        )
        let inspectedPoint = selectedDate.flatMap { nearestPoint(to: $0, in: series.points) }

        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                topBar
                rangePicker
                summaryAndChartCard(series: series, inspectedPoint: inspectedPoint)

                if !request.currentDayInputs.isEmpty {
                    todayDetailsDisclosure(inputs: request.currentDayInputs)
                }
            }
            .padding(Theme.Spacing.md)
        }
        .background(Theme.Colors.background.ignoresSafeArea())
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.selection, trigger: appState.selectedHistoryRange)
        .onChange(of: appState.selectedHistoryRange) { _, _ in
            selectedDate = nil
        }
        .task {
            await appState.ensureHistoryLoaded(days: HistoryRange.days90.rawValue)
        }
    }

    // MARK: - 1. Topo Ultra-Limpo (Título + Fechar Circular)

    private var topBar: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.sm) {
            Text(request.metric.title)
                .font(Theme.Typography.title)
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)

            if appState.isLoadingHistory {
                ProgressView()
                    .tint(Theme.Colors.accent)
                    .accessibilityLabel("Carregando histórico")
            }

            Spacer(minLength: Theme.Spacing.xs)

            Button {
                dismiss()
            } label: {
                VitalSymbol("xmark")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .frame(
                        width: Theme.Sizes.modalCloseButtonSize,
                        height: Theme.Sizes.modalCloseButtonSize
                    )
                    .background(Theme.Colors.modalCloseBackground)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Fechar histórico")
        }
    }

    // MARK: - 2. Seletor Compacto (7d | 30d | 90d)

    private var rangePicker: some View {
        VitalGlassContainer {
            HStack(spacing: Theme.Spacing.xxs) {
                ForEach(HistoryRange.allCases) { range in
                    let isSelected = range == appState.selectedHistoryRange
                    Button {
                        appState.selectedHistoryRange = range
                    } label: {
                        Text(shortRangeLabel(range))
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(
                                isSelected ? Theme.Colors.textPrimary : Theme.Colors.textSecondary
                            )
                            .monospacedDigit()
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Theme.Spacing.xs)
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(VitalTheme.Palette.dockActivePillFill)
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(range.label)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(Theme.Spacing.xxs)
            .vitalLiquidGlass(in: Capsule(), interactive: true)
        }
    }

    // MARK: - 3. Faixa Única de Resumo + Gráfico Interativo

    private func summaryAndChartCard(
        series: MetricHistorySeries,
        inspectedPoint: HistoryDataPoint?
    ) -> some View {
        let hasValidPoints = series.points.contains { $0.value != nil }

        return VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            singleBandSummary(series: series, inspectedPoint: inspectedPoint)

            if !hasValidPoints || (request.metric.isBinaryHabit == false && series.stats.validDaysCount == 0) {
                VitalEmptyStateView(
                    icon: "chart.xyaxis.line",
                    title: "Sem leituras neste período",
                    message: "Não há dados suficientes de \(request.metric.title) nos últimos \(series.range.rawValue) dias."
                )
            } else {
                historyChart(series: series, inspectedPoint: inspectedPoint)
                    .padding(.horizontal, Theme.Sizes.historyChartXAxisEdgePadding)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Gráfico histórico de \(request.metric.title) em \(series.range.label)")
                    .accessibilityValue(
                        "Média \(series.stats.formattedAverage), mínimo \(series.stats.formattedMin), máximo \(series.stats.formattedMax)."
                    )
            }

            if series.stats.referenceBand != nil || series.stats.goalLineValue != nil {
                minimalLegend(series: series)
            }
        }
        .vitalCardStyle(padding: Theme.Spacing.md, cornerRadius: Theme.Radius.card)
    }

    private func singleBandSummary(
        series: MetricHistorySeries,
        inspectedPoint: HistoryDataPoint?
    ) -> some View {
        let stats = series.stats
        let heroLabel: String
        let heroValue: String
        let heroColor: Color

        if let point = inspectedPoint {
            heroLabel = Self.formatDayMonthLong(point.date)
            heroValue = point.formattedValue
            heroColor = point.value == nil ? Theme.Colors.textSecondary : metricAccentColor
        } else {
            heroLabel = request.metric.isBinaryHabit
                ? "Frequência • \(shortRangeLabel(series.range))"
                : "Média • \(shortRangeLabel(series.range))"
            heroValue = stats.formattedAverage
            heroColor = metricAccentColor
        }

        return VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(heroLabel)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .monospacedDigit()

            Text(heroValue)
                .font(Theme.Typography.metricHero)
                .foregroundStyle(heroColor)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)

            Text(summaryFooterLine(stats: stats))
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .monospacedDigit()
                .lineLimit(2)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func summaryFooterLine(stats: HistorySummaryStats) -> String {
        var parts: [String] = [
            "Mín \(stats.formattedMin)",
            "Máx \(stats.formattedMax)"
        ]
        if let trend = stats.trendDeltaText {
            parts.append(trend)
        }
        if stats.validDaysCount < stats.totalDaysCount {
            parts.append("\(stats.validDaysCount)/\(stats.totalDaysCount)d")
        }
        return parts.joined(separator: " • ")
    }

    // MARK: - 4. Gráfico Swift Charts (Eixo X Sem Truncamento)

    private func historyChart(
        series: MetricHistorySeries,
        inspectedPoint: HistoryDataPoint?
    ) -> some View {
        let yBounds = computeYDomain(series: series)
        let segments = HistoryEngine.lineSegments(from: series.points)
        let showPoints = series.range != .days90
        let xAxisDates = computeXAxisDates(from: series.points)

        return Chart {
            // Faixa de referência (baseline 30d)
            if let refBand = series.stats.referenceBand,
               let firstDate = series.points.first?.date,
               let lastDate = series.points.last?.date {
                RectangleMark(
                    xStart: .value("Início", firstDate),
                    xEnd: .value("Fim", lastDate),
                    yStart: .value("MinRef", refBand.lowerBound),
                    yEnd: .value("MaxRef", refBand.upperBound)
                )
                .foregroundStyle(Theme.Colors.historyReferenceBandFill)
            }

            // Linha de meta do usuário (quando aplicável)
            if let goalVal = series.stats.goalLineValue {
                RuleMark(y: .value("Meta", goalVal))
                    .lineStyle(
                        StrokeStyle(
                            lineWidth: Theme.Sizes.chartRuleLineWidth,
                            dash: Theme.Sizes.chartDashPattern
                        )
                    )
                    .foregroundStyle(Theme.Colors.historyGoalLine)
            }

            // Série principal: BarMark ou LineMark segmentado
            if series.chartStyle == .bar {
                ForEach(series.points) { point in
                    if let val = point.value {
                        let metGoal: Bool = {
                            if request.metric.isBinaryHabit { return val >= 0.5 }
                            if let goal = series.stats.goalLineValue { return val >= goal }
                            return false
                        }()

                        BarMark(
                            x: .value("Data", point.date, unit: .day),
                            y: .value("Valor", val)
                        )
                        .foregroundStyle(
                            request.metric.isBinaryHabit
                                ? (val >= 0.5 ? Theme.Colors.batteryHigh : Theme.Colors.historyBarMuted)
                                : (metGoal ? Theme.Colors.batteryHigh : metricAccentColor)
                        )
                        .cornerRadius(Theme.Radius.sm)
                    }
                }
            } else {
                ForEach(Array(segments.enumerated()), id: \.offset) { segIndex, segment in
                    ForEach(segment) { point in
                        if let val = point.value {
                            LineMark(
                                x: .value("Data", point.date, unit: .day),
                                y: .value("Valor", val),
                                series: .value("Segmento", segIndex)
                            )
                            .interpolationMethod(.monotone)
                            .lineStyle(
                                StrokeStyle(
                                    lineWidth: Theme.Sizes.chartLineWidth,
                                    lineCap: .round,
                                    lineJoin: .round
                                )
                            )
                            .foregroundStyle(metricAccentColor)

                            if showPoints || segment.count == 1 {
                                PointMark(
                                    x: .value("Data", point.date, unit: .day),
                                    y: .value("Valor", val)
                                )
                                .symbolSize(
                                    series.range == .days7
                                        ? Theme.Sizes.historyPointSymbolSize
                                        : Theme.Sizes.historyDensePointSymbolSize
                                )
                                .foregroundStyle(metricAccentColor)
                            }
                        }
                    }
                }
            }

            // Seleção interativa
            if let pt = inspectedPoint {
                RuleMark(x: .value("Selecionado", pt.date, unit: .day))
                    .lineStyle(
                        StrokeStyle(
                            lineWidth: Theme.Sizes.chartRuleLineWidth,
                            dash: Theme.Sizes.chartDashPattern
                        )
                    )
                    .foregroundStyle(Theme.Colors.chartSelectionLine)

                if let val = pt.value {
                    PointMark(
                        x: .value("Selecionado", pt.date, unit: .day),
                        y: .value("Valor", val)
                    )
                    .symbolSize(Theme.Sizes.chartPointSymbolSize)
                    .foregroundStyle(metricAccentColor)
                }
            }
        }
        .chartYScale(domain: yBounds)
        .chartXSelection(value: $selectedDate)
        .chartXAxis {
            AxisMarks(values: xAxisDates) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: Theme.Sizes.borderWidth))
                    .foregroundStyle(Theme.Colors.chartGridLine)
                if let date = value.as(Date.self) {
                    AxisValueLabel(centered: true) {
                        Text(Self.formatShortAxisDate(date))
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.chartAxisLabel)
                            .monospacedDigit()
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: Theme.Sizes.borderWidth))
                    .foregroundStyle(Theme.Colors.chartGridLine)
                if let num = value.as(Double.self) {
                    AxisValueLabel {
                        Text(formatYAxisTick(num))
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.chartAxisLabel)
                            .monospacedDigit()
                    }
                }
            }
        }
        .frame(height: Theme.Sizes.historyChartHeight)
    }

    private func minimalLegend(series: MetricHistorySeries) -> some View {
        HStack(spacing: Theme.Spacing.md) {
            if let refBand = series.stats.referenceBand {
                HStack(spacing: Theme.Spacing.xxs) {
                    RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                        .fill(Theme.Colors.historyReferenceBandFill)
                        .frame(
                            width: Theme.Sizes.chartLegendSwatchWidth,
                            height: Theme.Sizes.chartLegendSwatchHeight
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                                .strokeBorder(Theme.Colors.border, lineWidth: Theme.Sizes.borderWidth)
                        )
                    Text("Faixa 30d (\(HistoryEngine.formatValue(refBand.lowerBound, for: request.metric))–\(HistoryEngine.formatValue(refBand.upperBound, for: request.metric)))")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }
            }

            if let goal = series.stats.goalLineValue {
                HStack(spacing: Theme.Spacing.xxs) {
                    Capsule()
                        .fill(Theme.Colors.historyGoalLine)
                        .frame(
                            width: Theme.Sizes.chartLegendSwatchWidth,
                            height: Theme.Sizes.chartLegendLineHeight
                        )
                    Text("Meta \(HistoryEngine.formatValue(goal, for: request.metric))")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }
            }
        }
    }

    // MARK: - 5. Detalhes de Hoje (Recolhido por Padrão)

    private func todayDetailsDisclosure(inputs: [MetricInputItem]) -> some View {
        DisclosureGroup(isExpanded: $isTodayDetailsExpanded) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                ForEach(inputs) { item in
                    HStack(alignment: .top, spacing: Theme.Spacing.xs) {
                        Text(item.label)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                        Spacer(minLength: Theme.Spacing.xs)
                        Text(item.value)
                            .font(Theme.Typography.mono)
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .monospacedDigit()
                            .multilineTextAlignment(.trailing)
                    }
                    .padding(.vertical, Theme.Spacing.xxs)
                }
            }
            .padding(.top, Theme.Spacing.xs)
        } label: {
            Text("Detalhes de hoje")
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.textPrimary)
        }
        .tint(Theme.Colors.textSecondary)
        .vitalCardStyle(padding: Theme.Spacing.md, cornerRadius: Theme.Radius.card)
    }

    // MARK: - Helpers

    private func shortRangeLabel(_ range: HistoryRange) -> String {
        "\(range.rawValue)d"
    }

    /// Seleciona 3 a 4 datas bem espaçadas no interior da janela para evitar truncamento no eixo X.
    private func computeXAxisDates(from points: [HistoryDataPoint]) -> [Date] {
        let count = points.count
        guard count > 0 else { return [] }
        if count <= 3 {
            return points.map(\.date)
        }
        if count <= 7 {
            let indices = [1, count / 2, count - 2]
            return Array(Set(indices)).sorted().map { points[$0].date }
        }
        let fractions: [Double] = [0.12, 0.38, 0.64, 0.88]
        let indices = fractions.map { frac in
            min(count - 1, max(0, Int((Double(count - 1) * frac).rounded())))
        }
        return Array(Set(indices)).sorted().map { points[$0].date }
    }

    private var metricAccentColor: Color {
        switch request.metric {
        case .bodyBatteryLeft, .bodyBatteryCharged, .hrvSdnn:
            return Theme.Colors.batteryHigh
        case .bodyBatteryDrained, .sleepHeartRate, .stressDailyPeak:
            return Theme.Colors.batteryLow
        case .fatigueATL, .wristTemperature, .activeEnergy, .workoutActiveCalories, .stressDailyAverage:
            return Theme.Colors.batteryMedium
        case .respiratoryRate, .stressDailyLowest:
            return Theme.Colors.stressCalm
        default:
            return Theme.Colors.accent
        }
    }

    private func nearestPoint(to date: Date, in points: [HistoryDataPoint]) -> HistoryDataPoint? {
        points.min { lhs, rhs in
            abs(lhs.date.timeIntervalSince(date)) < abs(rhs.date.timeIntervalSince(date))
        }
    }

    private func computeYDomain(series: MetricHistorySeries) -> ClosedRange<Double> {
        if request.metric.isBinaryHabit {
            return 0...1.2
        }

        let vals = series.points.compactMap(\.value).filter(\.isFinite)
        guard var minV = vals.min(), var maxV = vals.max() else {
            return 0...100
        }

        if let ref = series.stats.referenceBand {
            minV = min(minV, ref.lowerBound)
            maxV = max(maxV, ref.upperBound)
        }
        if let goal = series.stats.goalLineValue {
            maxV = max(maxV, goal)
            if series.chartStyle == .line {
                minV = min(minV, goal)
            }
        }

        if series.chartStyle == .bar {
            let upper = max(maxV * 1.15, 1.0)
            return 0...upper
        }

        if request.metric == .bodyBatteryLeft
            || request.metric == .stressDailyAverage
            || request.metric == .stressDailyPeak
            || request.metric == .stressDailyLowest {
            return 0...100
        }

        let span = max(maxV - minV, request.metric == .wristTemperature ? 0.4 : 4.0)
        let pad = span * 0.18
        let lower = request.metric == .wristTemperature ? (minV - pad) : max(0.0, minV - pad)
        return lower...(maxV + pad)
    }

    private func formatYAxisTick(_ value: Double) -> String {
        if request.metric.isDurationMinutes {
            return DurationFormatter.formatHoursMinutes(totalMinutes: Int(value.rounded()))
        }
        if request.metric == .wristTemperature {
            return String(format: "%.1f", value)
        }
        if request.metric.isBinaryHabit {
            return value >= 0.5 ? "Sim" : "0"
        }
        if value >= 1000 {
            return String(format: "%.1fk", value / 1000.0)
        }
        return "\(Int(value.rounded()))"
    }

    private static let shortAxisFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "dd/MM"
        return f
    }()

    private static let dayMonthLongFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "dd MMM"
        return f
    }()

    private static func formatShortAxisDate(_ date: Date) -> String {
        shortAxisFormatter.string(from: date)
    }

    private static func formatDayMonthLong(_ date: Date) -> String {
        dayMonthLongFormatter.string(from: date).replacingOccurrences(of: ".", with: "")
    }
}
