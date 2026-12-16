import Charts
import SwiftUI

struct MetricHistoryModalView: View {
    @Bindable var appState: AppState
    let request: HistoryModalRequest

    @Environment(\.dismiss) private var dismiss
    @Environment(\.vitalTheme) private var theme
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
                contextualInsightsSection

                if !request.currentDayInputs.isEmpty {
                    todayDetailsDisclosure(inputs: request.currentDayInputs)
                }
            }
            .padding(Theme.Spacing.md)
        }
        .background(theme.background.ignoresSafeArea())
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

    // MARK: - 1. Cabeçalho Ultra-Limpo (Título + Fechar Circular em Liquid Glass)

    private var topBar: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.sm) {
            Text(displayTitle)
                .font(Theme.Typography.title)
                .foregroundStyle(theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)

            if appState.isLoadingHistory {
                ProgressView()
                    .tint(theme.accent)
                    .accessibilityLabel("Carregando histórico")
            }

            Spacer(minLength: Theme.Spacing.xs)

            Button {
                dismiss()
            } label: {
                VitalSymbol("xmark")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textPrimary)
                    .frame(
                        width: Theme.Sizes.modalCloseButtonSize,
                        height: Theme.Sizes.modalCloseButtonSize
                    )
                    .vitalGlassCircle(interactive: true)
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
                                isSelected ? theme.textPrimary : theme.textSecondary
                            )
                            .monospacedDigit()
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Theme.Spacing.xs)
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(theme.segmentedActivePillFill)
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
            .vitalGlassCapsule(interactive: true)
        }
    }

    // MARK: - 3. Card do Gráfico Arredondado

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
            tint = point.value == nil ? theme.textSecondary : metricAccentColor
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
                .foregroundStyle(theme.textSecondary)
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
            if let refBand = series.stats.referenceBand,
               let firstDate = series.points.first?.date,
               let lastDate = series.points.last?.date {
                RectangleMark(
                    xStart: .value("Início", firstDate),
                    xEnd: .value("Fim", lastDate),
                    yStart: .value("MinRef", refBand.lowerBound),
                    yEnd: .value("MaxRef", refBand.upperBound)
                )
                .foregroundStyle(theme.historyReferenceBandFill)
            }

            if let goalVal = series.stats.goalLineValue {
                RuleMark(y: .value("Meta", goalVal))
                    .lineStyle(
                        StrokeStyle(
                            lineWidth: Theme.Sizes.chartRuleLineWidth,
                            dash: Theme.Sizes.chartDashPattern
                        )
                    )
                    .foregroundStyle(theme.historyGoalLine)
            }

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
                                ? (val >= 0.5 ? theme.batteryHigh : theme.historyBarMuted)
                                : (metGoal ? theme.batteryHigh : metricAccentColor)
                        )
                        .cornerRadius(theme.isEightBit ? 0 : Theme.Radius.sm)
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
                            .interpolationMethod(theme.isEightBit ? .stepCenter : .monotone)
                            .lineStyle(
                                StrokeStyle(
                                    lineWidth: Theme.Sizes.chartLineWidth,
                                    lineCap: theme.isEightBit ? .square : .round,
                                    lineJoin: theme.isEightBit ? .miter : .round
                                )
                            )
                            .foregroundStyle(metricAccentColor)

                            if showPoints || segment.count == 1 {
                                if theme.isEightBit {
                                    PointMark(
                                        x: .value("Data", point.date, unit: .day),
                                        y: .value("Valor", val)
                                    )
                                    .symbol {
                                        let side: CGFloat = series.range == .days7 ? 7 : 5
                                        Rectangle()
                                            .fill(metricAccentColor)
                                            .frame(width: side, height: side)
                                            .overlay(Rectangle().strokeBorder(theme.pixelOuterBorder, lineWidth: 1))
                                    }
                                } else {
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
            }

            if let pt = inspectedPoint {
                RuleMark(x: .value("Selecionado", pt.date, unit: .day))
                    .lineStyle(
                        StrokeStyle(
                            lineWidth: Theme.Sizes.chartRuleLineWidth,
                            dash: Theme.Sizes.chartDashPattern
                        )
                    )
                    .foregroundStyle(theme.chartSelectionLine)

                if let val = pt.value {
                    if theme.isEightBit {
                        PointMark(
                            x: .value("Selecionado", pt.date, unit: .day),
                            y: .value("Valor", val)
                        )
                        .symbol {
                            Rectangle()
                                .fill(metricAccentColor)
                                .frame(width: 9, height: 9)
                                .overlay(Rectangle().strokeBorder(theme.pixelOuterBorder, lineWidth: 1.25))
                        }
                    } else {
                        PointMark(
                            x: .value("Selecionado", pt.date, unit: .day),
                            y: .value("Valor", val)
                        )
                        .symbolSize(Theme.Sizes.chartPointSymbolSize)
                        .foregroundStyle(metricAccentColor)
                    }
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
                AxisGridLine(
                    stroke: StrokeStyle(
                        lineWidth: Theme.Sizes.borderWidth,
                        dash: theme.isEightBit ? [2, 3] : []
                    )
                )
                    .foregroundStyle(theme.chartGridLine)
                if let date = value.as(Date.self) {
                    AxisValueLabel(centered: true) {
                        Text(Self.formatShortAxisDate(date))
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.chartAxisLabel)
                            .monospacedDigit()
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(
                    stroke: StrokeStyle(
                        lineWidth: Theme.Sizes.borderWidth,
                        dash: theme.isEightBit ? [2, 3] : []
                    )
                )
                    .foregroundStyle(theme.chartGridLine)
                if let num = value.as(Double.self) {
                    AxisValueLabel {
                        Text(formatYAxisTick(num))
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.chartAxisLabel)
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
                        .fill(theme.historyReferenceBandFill)
                        .frame(
                            width: Theme.Sizes.chartLegendSwatchWidth,
                            height: Theme.Sizes.chartLegendSwatchHeight
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                                .strokeBorder(theme.border, lineWidth: Theme.Sizes.borderWidth)
                        )
                    Text("Baseline 60d (\(HistoryEngine.formatValue(refBand.lowerBound, for: request.metric)) – \(HistoryEngine.formatValue(refBand.upperBound, for: request.metric)))")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }
            }

            if let goal = series.stats.goalLineValue {
                HStack(spacing: Theme.Spacing.xxs) {
                    Capsule()
                        .fill(theme.historyGoalLine)
                        .frame(
                            width: Theme.Sizes.chartLegendSwatchWidth,
                            height: Theme.Sizes.chartLegendLineHeight
                        )
                    Text("Meta \(HistoryEngine.formatValue(goal, for: request.metric))")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }
            }
        }
    }

    // MARK: - 4. Resumo em Linhas Simples

    private func summaryRowsCard(series: MetricHistorySeries) -> some View {
        let rows = buildSummaryRows(stats: series.stats)

        return VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                HStack(alignment: .center, spacing: Theme.Spacing.sm) {
                    Text(row.label)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textSecondary)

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
                valueColor: theme.textPrimary
            ),
            SummaryRow(
                id: "minmax",
                label: "Mínimo e Máximo",
                value: "\(stats.formattedMin) – \(stats.formattedMax)",
                valueColor: theme.textPrimary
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
                    label: "Baseline 60d",
                    value: "\(lowText) – \(highText)",
                    valueColor: theme.textPrimary
                )
            )
        } else if let goal = stats.goalLineValue {
            rows.append(
                SummaryRow(
                    id: "goal",
                    label: "Meta",
                    value: HistoryEngine.formatValue(goal, for: request.metric),
                    valueColor: theme.statusGood
                )
            )
        }

        if stats.validDaysCount < stats.totalDaysCount {
            rows.append(
                SummaryRow(
                    id: "coverage",
                    label: "Cobertura",
                    value: "\(stats.validDaysCount) de \(stats.totalDaysCount) dias",
                    valueColor: theme.textSecondary
                )
            )
        }

        return rows
    }

    // MARK: - 4B. Destaques Explicáveis (Bateria Corporal e Sono)

    @ViewBuilder
    private var contextualInsightsSection: some View {
        if let summary = appState.computedSummary {
            if request.metric == .bodyBatteryLeft
                || request.metric == .bodyBatteryCharged
                || request.metric == .bodyBatteryDrained {
                batteryExplainabilityCard(summary.bodyBattery)
            } else if request.metric == .sleepDuration {
                sleepRecoveryAndRegularityCard(summary.sleepScore)
            }
        }
    }

    private func batteryExplainabilityCard(_ battery: BodyBatteryResult) -> some View {
        let badgeFG: Color
        let badgeBG: Color
        switch battery.confidenceLevel {
        case .high:
            badgeFG = theme.liveBadgeForeground
            badgeBG = theme.liveBadgeBackground
        case .medium:
            badgeFG = theme.accent
            badgeBG = theme.accentSoft
        case .low, .calibrating:
            badgeFG = theme.warningForeground
            badgeBG = theme.warningSoft
        }

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Text("Fatores do Dia")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(theme.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Text(battery.confidenceLevel.badgeText)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(badgeFG)
                    .monospacedDigit()
                    .padding(.horizontal, Theme.Spacing.xs)
                    .padding(.vertical, Theme.Spacing.xxs)
                    .background(badgeBG)
                    .clipShape(Capsule())
            }

            // Motivo real da confiança (cobertura de FC, sono, VFC, baseline) — nunca escondido.
            if battery.confidenceLevel != .high, let reason = battery.confidenceReason {
                Text(reason)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !battery.topContributors.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(battery.topContributors.enumerated()), id: \.element.id) { index, item in
                        HStack(spacing: Theme.Spacing.sm) {
                            VitalSymbol(item.symbolName)
                                .font(Theme.Typography.caption)
                                .foregroundStyle(item.pointsDelta >= 0 ? theme.batteryHigh : theme.metricFatigue)
                            Text(item.label)
                                .font(Theme.Typography.subheadline)
                                .foregroundStyle(theme.textPrimary)
                            if let detail = item.detailText {
                                Text("• \(detail)")
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(theme.textSecondary)
                                    .monospacedDigit()
                            }
                            Spacer(minLength: Theme.Spacing.xs)
                            Text(item.formattedDelta)
                                .font(Theme.Typography.subheadline)
                                .fontWeight(.semibold)
                                .foregroundStyle(item.pointsDelta >= 0 ? theme.batteryHigh : theme.metricCalories)
                                .monospacedDigit()
                        }
                        .padding(.vertical, Theme.Spacing.xs)

                        if index < battery.topContributors.count - 1 {
                            VitalHairlineDivider()
                        }
                    }
                }
            }

            if let divergence = battery.divergenceHighlight {
                Text(divergence)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .vitalCardStyle(padding: Theme.Spacing.md, cornerRadius: Theme.Radius.grouped)
    }

    @ViewBuilder
    private func sleepRecoveryAndRegularityCard(_ sleep: SleepScoreResult) -> some View {
        let hasRecovery = sleep.minSleepHRTime != nil && sleep.hoursAfterMinHR != nil
        let hasRegularity = sleep.regularityScore != nil && sleep.bedtimeDeviationMinutes != nil

        if hasRecovery || hasRegularity {
            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                Text("Recuperação & Regularidade")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(theme.textPrimary)

                VStack(spacing: 0) {
                    if let minTime = sleep.minSleepHRTime, let remH = sleep.hoursAfterMinHR {
                        let remMins = Int((remH * 60.0).rounded())
                        let bpmPrefix = sleep.minSleepHRBpm.map { "\(Int($0.rounded())) bpm às " } ?? "às "
                        HStack(alignment: .center, spacing: Theme.Spacing.sm) {
                            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                                Text("Índice de Recuperação")
                                    .font(Theme.Typography.subheadline)
                                    .foregroundStyle(theme.textPrimary)
                                Text("Mínimo FC \(bpmPrefix)\(Self.formatClock(minTime))")
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(theme.textSecondary)
                                    .monospacedDigit()
                            }
                            Spacer(minLength: Theme.Spacing.xs)
                            VStack(alignment: .trailing, spacing: Theme.Spacing.xxs) {
                                Text(DurationFormatter.formatHoursMinutes(totalMinutes: remMins))
                                    .font(Theme.Typography.subheadline)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(theme.metricSleep)
                                    .monospacedDigit()
                                Text("restantes dormindo")
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(theme.textSecondary)
                            }
                        }
                        .padding(.vertical, Theme.Spacing.xs)

                        if hasRegularity {
                            VitalHairlineDivider()
                        }
                    }

                    if let regScore = sleep.regularityScore, let devMin = sleep.bedtimeDeviationMinutes {
                        let devFormatted = DurationFormatter.formatHoursMinutes(totalMinutes: Int(devMin.rounded()))
                        HStack(alignment: .center, spacing: Theme.Spacing.sm) {
                            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                                Text("Regularidade Circadiana")
                                    .font(Theme.Typography.subheadline)
                                    .foregroundStyle(theme.textPrimary)
                                Text("Desvio vs. mediana de 14 dias")
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(theme.textSecondary)
                            }
                            Spacer(minLength: Theme.Spacing.xs)
                            VStack(alignment: .trailing, spacing: Theme.Spacing.xxs) {
                                Text("\(regScore)/100")
                                    .font(Theme.Typography.subheadline)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(theme.accent)
                                    .monospacedDigit()
                                Text("±\(devFormatted)")
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(theme.textSecondary)
                                    .monospacedDigit()
                            }
                        }
                        .padding(.vertical, Theme.Spacing.xs)
                    }
                }
            }
            .vitalCardStyle(padding: Theme.Spacing.md, cornerRadius: Theme.Radius.grouped)
        }
    }

    // MARK: - 5. Detalhes de Hoje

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
                            .foregroundStyle(theme.textSecondary)

                        Spacer(minLength: Theme.Spacing.xs)

                        Text(item.value)
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(theme.textPrimary)
                            .monospacedDigit()
                            .multilineTextAlignment(.trailing)
                    }
                    .padding(.vertical, Theme.Spacing.sm)

                    if index < inputs.count - 1 {
                        VitalHairlineDivider()
                    }
                }

                if request.metric == .bodyBatteryLeft
                    || request.metric == .bodyBatteryCharged
                    || request.metric == .bodyBatteryDrained {
                    VitalHairlineDivider()
                    Text("O VitalPulse não é um dispositivo médico e não substitui orientação profissional.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, Theme.Spacing.sm)
                }
            }
            .padding(.top, Theme.Spacing.xs)
        } label: {
            Text("Detalhes de hoje")
                .font(Theme.Typography.subheadline)
                .foregroundStyle(theme.textPrimary)
        }
        .tint(theme.textSecondary)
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
            theme.metricHRV
        case .bodyBatteryDrained, .sleepHeartRate, .stressDailyPeak:
            theme.metricHeartRate
        case .sleepDuration:
            theme.metricSleep
        case .fatigueATL, .stressDailyAverage:
            theme.metricFatigue
        case .wristTemperature:
            theme.metricTemp
        case .activeEnergy, .workoutActiveCalories:
            theme.metricCalories
        case .workoutDuration:
            theme.metricTime
        case .respiratoryRate, .oxygenSaturation, .stressDailyLowest, .steps, .workoutCount:
            theme.metricDistance
        default:
            theme.accent
        }
    }

    private func trendColor(_ text: String?) -> Color {
        guard let text else { return theme.textSecondary }
        if text.hasPrefix("+") { return theme.statusGood }
        if text.hasPrefix("-") { return theme.statusHigh }
        return theme.textSecondary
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

        if request.metric == .oxygenSaturation {
            let low = min(92.0, floor(minV - 1.0))
            return low...100.0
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
        if request.metric == .oxygenSaturation {
            return "\(Int(value.rounded()))%"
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

    private static func formatClock(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened))
    }
}
