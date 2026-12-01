import Charts
import SwiftUI

struct MetricHistoryModalView: View {
    @Bindable var appState: AppState
    let request: HistoryModalRequest

    @Environment(\.dismiss) private var dismiss
    @State private var selectedDate: Date?
    @State private var isTodayDetailsExpanded: Bool = false

    private struct SummaryRow: Identifiable {
        let id: String
        let label: String
        let value: String
        let valueColor: Color
    }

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
                chartCard(series: series, inspectedPoint: inspectedPoint)
                summaryRowsCard(series: series)

                if !request.currentDayInputs.isEmpty {
                    todayDetailsDisclosure(inputs: request.currentDayInputs)
                }
            }
            .padding(Theme.Spacing.md)
        }
        .background(Theme.Colors.background.ignoresSafeArea())
        .presentationCornerRadius(Theme.Radius.sheet)
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.selection, trigger: appState.selectedHistoryRange)
        .onChange(of: appState.selectedHistoryRange) { _, _ in
            selectedDate = nil
        }
        .task {
            await appState.ensureHistoryLoaded(days: HistoryRange.days90.rawValue)
        }
    }

    // MARK: - 1. Cabeçalho Ultra-Limpo (Apenas Título + Fechar Circular)

    private var topBar: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.sm) {
            Text(displayTitle)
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

    // MARK: - 2. Seletor de Período em Pílula (7d | 30d | 90d)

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

    // MARK: - 3. Card do Gráfico Arredondado (Foco Principal)

    private func chartCard(
        series: MetricHistorySeries,
        inspectedPoint: HistoryDataPoint?
    ) -> some View {
        let hasValidPoints = series.points.contains { $0.value != nil }

        return VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            heroReadout(series: series, inspectedPoint: inspectedPoint)

            if !hasValidPoints || (!request.metric.isBinaryHabit && series.stats.validDaysCount == 0) {
                VitalEmptyStateView(
                    icon: "chart.xyaxis.line",
                    title: "Sem leituras neste período",
                    message: "Não há dados suficientes de \(displayTitle) nos últimos \(series.range.rawValue) dias."
                )
            } else {
                historyChart(series: series, inspectedPoint: inspectedPoint)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Gráfico histórico de \(displayTitle) em \(series.range.label)")
                    .accessibilityValue(
                        "Média \(series.stats.formattedAverage), mínimo \(series.stats.formattedMin), máximo \(series.stats.formattedMax)."
                    )
            }

            if series.stats.referenceBand != nil || series.stats.goalLineValue != nil {
                minimalLegend(series: series)
            }
        }
        .vitalCardStyle(padding: Theme.Spacing.md, cornerRadius: Theme.Radius.grouped)
    }

    private func heroReadout(
        series: MetricHistorySeries,
        inspectedPoint: HistoryDataPoint?
    ) -> some View {
        let label: String
        let value: String
        let tint: Color

        if let point = inspectedPoint {
            label = Self.formatDayMonthLong(point.date)
            value = point.formattedValue
            tint = point.value == nil ? Theme.Colors.textSecondary : metricAccentColor
        } else {
            label = request.metric.isBinaryHabit
                ? "Frequência \(shortRangeLabel(series.range))"
                : "Média \(shortRangeLabel(series.range))"
            value = series.stats.formattedAverage
            tint = metricAccentColor
        }

        return VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(label)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .monospacedDigit()

            Text(value)
                .font(Theme.Typography.metricHero)
                .foregroundStyle(tint)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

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
                        let metGoal: Bool = if request.metric.isBinaryHabit {
                            val >= 0.5
                        } else if let goal = series.stats.goalLineValue {
                            val >= goal
                        } else {
                            false
                        }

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
        .chartPlotStyle { plotArea in
            plotArea.padding(.trailing, Theme.Sizes.chartTrailingPlotPadding)
        }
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
                    Text("Baseline 30d (\(HistoryEngine.formatValue(refBand.lowerBound, for: request.metric)) – \(HistoryEngine.formatValue(refBand.upperBound, for: request.metric)))")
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

    // MARK: - 4. Resumo em Linhas Simples (Substitui os 4 Blocos Quadrados)

    private func summaryRowsCard(series: MetricHistorySeries) -> some View {
        let rows = buildSummaryRows(stats: series.stats)

        return VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                HStack(alignment: .center, spacing: Theme.Spacing.sm) {
                    Text(row.label)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.textSecondary)

                    Spacer(minLength: Theme.Spacing.xs)

                    Text(row.value)
                        .font(Theme.Typography.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(row.valueColor)
                        .monospacedDigit()
                        .multilineTextAlignment(.trailing)
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.vertical, Theme.Spacing.rowVertical)
                .accessibilityElement(children: .combine)

                if index < rows.count - 1 {
                    VitalHairlineDivider(leadingInset: Theme.Spacing.md)
                }
            }
        }
        .vitalGroupedContainer(cornerRadius: Theme.Radius.grouped)
    }

    private func buildSummaryRows(stats: HistorySummaryStats) -> [SummaryRow] {
        var rows: [SummaryRow] = [
            SummaryRow(
                id: "avg",
                label: request.metric.isBinaryHabit ? "Frequência" : "Média",
                value: stats.formattedAverage,
                valueColor: Theme.Colors.textPrimary
            ),
            SummaryRow(
                id: "minmax",
                label: "Mínimo e Máximo",
                value: "\(stats.formattedMin) – \(stats.formattedMax)",
                valueColor: Theme.Colors.textPrimary
            ),
            SummaryRow(
                id: "trend",
                label: "Tendência",
                value: stats.trendDeltaText ?? "--",
                valueColor: trendColor(stats.trendDeltaText)
            )
        ]

        if let refBand = stats.referenceBand {
            let lowText = HistoryEngine.formatValue(refBand.lowerBound, for: request.metric)
            let highText = HistoryEngine.formatValue(refBand.upperBound, for: request.metric)
            rows.append(
                SummaryRow(
                    id: "baseline",
                    label: "Baseline 30d",
                    value: "\(lowText) – \(highText)",
                    valueColor: Theme.Colors.textPrimary
                )
            )
        } else if let goal = stats.goalLineValue {
            rows.append(
                SummaryRow(
                    id: "goal",
                    label: "Meta",
                    value: HistoryEngine.formatValue(goal, for: request.metric),
                    valueColor: Theme.Colors.statusGood
                )
            )
        }

        if stats.validDaysCount < stats.totalDaysCount {
            rows.append(
                SummaryRow(
                    id: "coverage",
                    label: "Cobertura",
                    value: "\(stats.validDaysCount) de \(stats.totalDaysCount) dias",
                    valueColor: Theme.Colors.textSecondary
                )
            )
        }

        return rows
    }

    // MARK: - 5. Detalhes de Hoje (Recolhido por Padrão, em Linhas Limpas)

    private func todayDetailsDisclosure(inputs: [MetricInputItem]) -> some View {
        DisclosureGroup(isExpanded: $isTodayDetailsExpanded) {
            VStack(spacing: 0) {
                ForEach(Array(inputs.enumerated()), id: \.element.id) { index, item in
                    if index == 0 {
                        VitalHairlineDivider()
                    }
                    HStack(alignment: .center, spacing: Theme.Spacing.sm) {
                        Text(item.label)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)

                        Spacer(minLength: Theme.Spacing.xs)

                        Text(item.value)
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .monospacedDigit()
                            .multilineTextAlignment(.trailing)
                    }
                    .padding(.vertical, Theme.Spacing.sm)

                    if index < inputs.count - 1 {
                        VitalHairlineDivider()
                    }
                }
            }
            .padding(.top, Theme.Spacing.xs)
        } label: {
            Text("Detalhes de hoje")
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.textPrimary)
        }
        .tint(Theme.Colors.textSecondary)
        .vitalCardStyle(padding: Theme.Spacing.md, cornerRadius: Theme.Radius.grouped)
    }

    // MARK: - Helpers

    private var displayTitle: String {
        switch request.metric {
        case .fatigueATL: "Fadiga (ATL)"
        default: request.metric.title
        }
    }

    private func shortRangeLabel(_ range: HistoryRange) -> String {
        "\(range.rawValue)d"
    }

    /// Seleciona 3 a 4 datas bem espaçadas no interior da janela (nunca encostando na borda direita).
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
        let fractions: [Double] = [0.12, 0.37, 0.62, 0.85]
        let indices = fractions.map { frac in
            min(count - 2, max(1, Int((Double(count - 1) * frac).rounded())))
        }
        return Array(Set(indices)).sorted().map { points[$0].date }
    }

    private var metricAccentColor: Color {
        switch request.metric {
        case .bodyBatteryLeft, .bodyBatteryCharged, .hrvSdnn:
            Theme.Colors.statusGood
        case .bodyBatteryDrained, .sleepHeartRate, .stressDailyPeak:
            Theme.Colors.statusAlert
        case .fatigueATL, .wristTemperature, .activeEnergy, .workoutActiveCalories, .stressDailyAverage:
            Theme.Colors.statusHigh
        case .respiratoryRate, .stressDailyLowest:
            Theme.Colors.stressCalm
        default:
            Theme.Colors.accent
        }
    }

    private func trendColor(_ text: String?) -> Color {
        guard let text else { return Theme.Colors.textSecondary }
        if text.hasPrefix("+") { return Theme.Colors.statusGood }
        if text.hasPrefix("-") { return Theme.Colors.statusHigh }
        return Theme.Colors.textSecondary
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
