import Charts
import SwiftUI

struct MetricHistoryModalView: View {
    @Bindable var appState: AppState
    let request: HistoryModalRequest

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var selectedDate: Date?
    @State private var showAllRecentRows: Bool = false

    private var statColumns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible(), spacing: Theme.Spacing.xs)]
        }
        return [GridItem(.adaptive(minimum: Theme.Sizes.historyStatMinColumnWidth), spacing: Theme.Spacing.xs)]
    }

    var body: some View {
        let series = appState.buildHistorySeries(
            for: request.metric,
            range: appState.selectedHistoryRange
        )

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    headerAndRangeSection(series: series)
                    summaryStatsCard(series: series)
                    interactiveChartCard(series: series)

                    if !request.currentDayInputs.isEmpty {
                        currentDayInputsCard(inputs: request.currentDayInputs)
                    }

                    recentReadingsCard(series: series)
                }
                .padding(Theme.Spacing.md)
            }
            .background(Theme.Colors.background)
            .navigationTitle(request.metric.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fechar") {
                        dismiss()
                    }
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.accent)
                }
            }
            .sensoryFeedback(.selection, trigger: appState.selectedHistoryRange)
            .onChange(of: appState.selectedHistoryRange) { _, _ in
                selectedDate = nil
            }
            .task {
                await appState.ensureHistoryLoaded(days: HistoryRange.days90.rawValue)
            }
        }
    }

    // MARK: - 1. Topo e Seletor de Janela (7 / 30 / 90 dias)

    private func headerAndRangeSection(series: MetricHistorySeries) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Image(systemName: request.metric.systemImage)
                    .font(Theme.Typography.headline)
                    .foregroundStyle(metricAccentColor)
                    .frame(
                        width: Theme.Sizes.dateNavButtonSize,
                        height: Theme.Sizes.dateNavButtonSize
                    )
                    .background(Theme.Colors.surfaceElevated)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(series.subtitle)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Unidade: \(series.unitLabel) • Referência até \(appState.formattedSelectedDate)")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }

                Spacer(minLength: Theme.Spacing.xs)

                if appState.isLoadingHistory {
                    ProgressView()
                        .tint(Theme.Colors.accent)
                }
            }

            VitalGlassContainer {
                HStack(spacing: Theme.Spacing.xxs) {
                    ForEach(HistoryRange.allCases) { range in
                        let isSelected = range == appState.selectedHistoryRange
                        Button {
                            appState.selectedHistoryRange = range
                        } label: {
                            Text(range.label)
                                .font(Theme.Typography.captionBold)
                                .foregroundStyle(
                                    isSelected ? Theme.Colors.textPrimary : Theme.Colors.textSecondary
                                )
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
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .padding(Theme.Spacing.xxs)
                .vitalLiquidGlass(in: Capsule(), interactive: true)
            }
        }
    }

    // MARK: - 2. Grade de Resumo (4 mini-cards + cobertura)

    private func summaryStatsCard(series: MetricHistorySeries) -> some View {
        let stats = series.stats
        let coverageText: String = request.metric.isBinaryHabit
            ? "Marcada em \(stats.validDaysCount) de \(stats.totalDaysCount) dias"
            : "\(stats.validDaysCount) de \(stats.totalDaysCount) dias com dados"

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.xs) {
                Text("Resumo (\(series.range.label))")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Text(coverageText)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .padding(.horizontal, Theme.Spacing.xs)
                    .padding(.vertical, Theme.Spacing.xxs)
                    .background(Theme.Colors.surfaceElevated)
                    .clipShape(Capsule())
            }

            LazyVGrid(columns: statColumns, spacing: Theme.Spacing.xs) {
                statTile(
                    title: request.metric.isBinaryHabit ? "Frequência" : "Média",
                    value: stats.formattedAverage,
                    tint: metricAccentColor
                )
                statTile(
                    title: "Mínimo",
                    value: stats.formattedMin,
                    tint: Theme.Colors.textPrimary
                )
                statTile(
                    title: "Máximo",
                    value: stats.formattedMax,
                    tint: Theme.Colors.textPrimary
                )
                statTile(
                    title: "Tendência",
                    value: stats.trendDeltaText ?? "--",
                    tint: trendColor(stats.trendDeltaText)
                )
            }
        }
        .vitalCard()
    }

    private func statTile(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(title)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(1)
            Text(value)
                .font(Theme.Typography.headline)
                .foregroundStyle(tint)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.sm)
        .background(Theme.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    // MARK: - 3. Gráfico Interativo (Swift Charts)

    private func interactiveChartCard(series: MetricHistorySeries) -> some View {
        let inspectedPoint = selectedDate.flatMap { nearestPoint(to: $0, in: series.points) }
        let hasValidPoints = series.points.contains { $0.value != nil }

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Spacing.xs) {
                    Text("Evolução (\(series.range.label))")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    Text("Toque ou arraste para inspecionar")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Evolução (\(series.range.label))")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Text("Toque ou arraste para inspecionar")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }

            if let pt = inspectedPoint {
                inspectionBanner(for: pt)
            }

            if !hasValidPoints || (request.metric.isBinaryHabit == false && series.stats.validDaysCount == 0) {
                VitalEmptyStateView(
                    icon: "chart.xyaxis.line",
                    title: "Sem leituras neste período",
                    message: "Não há dados suficientes de \(request.metric.title) nos últimos \(series.range.rawValue) dias para traçar o gráfico."
                )
            } else {
                historyChart(series: series, inspectedPoint: inspectedPoint)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Gráfico histórico de \(request.metric.title) em \(series.range.label)")
                    .accessibilityValue(
                        "Média \(series.stats.formattedAverage), mínimo \(series.stats.formattedMin), máximo \(series.stats.formattedMax). \(series.stats.validDaysCount) de \(series.stats.totalDaysCount) dias com dados."
                    )
            }

            chartLegend(series: series)
        }
        .vitalCard()
    }

    private func historyChart(
        series: MetricHistorySeries,
        inspectedPoint: HistoryDataPoint?
    ) -> some View {
        let yBounds = computeYDomain(series: series)
        let segments = HistoryEngine.lineSegments(from: series.points)
        let showPoints = series.range != .days90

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
            AxisMarks(values: .automatic(desiredCount: series.range == .days7 ? 7 : 5)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: Theme.Sizes.borderWidth))
                    .foregroundStyle(Theme.Colors.chartGridLine)
                if let date = value.as(Date.self) {
                    AxisValueLabel {
                        Text(Self.formatShortAxisDate(date))
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.chartAxisLabel)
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
                    }
                }
            }
        }
        .frame(height: Theme.Sizes.historyChartHeight)
    }

    private func inspectionBanner(for point: HistoryDataPoint) -> some View {
        HStack(spacing: Theme.Spacing.sm) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(Self.formatDayMonth(point.date))
                    .font(Theme.Typography.mono)
                    .foregroundStyle(Theme.Colors.textSecondary)
                Text(point.value == nil ? "Dia sem leitura" : request.metric.title)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            Spacer(minLength: Theme.Spacing.xs)

            Text(point.formattedValue)
                .font(Theme.Typography.headline)
                .foregroundStyle(point.value == nil ? Theme.Colors.textSecondary : metricAccentColor)
                .monospacedDigit()
        }
        .padding(Theme.Spacing.sm)
        .background(Theme.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
    }

    private func chartLegend(series: MetricHistorySeries) -> some View {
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
                    Text("Meta: \(HistoryEngine.formatValue(goal, for: request.metric))")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }
            }
        }
    }

    // MARK: - 4. Entradas do Dia Selecionado

    private func currentDayInputsCard(inputs: [MetricInputItem]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Entradas do Dia Selecionado (\(appState.formattedSelectedDate))")
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.textPrimary)

            ForEach(inputs) { item in
                HStack(alignment: .top, spacing: Theme.Spacing.xs) {
                    Text(item.label)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                    Spacer(minLength: Theme.Spacing.xs)
                    Text(item.value)
                        .font(Theme.Typography.mono)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .multilineTextAlignment(.trailing)
                }
                .padding(.vertical, Theme.Spacing.xxs)
            }
        }
        .vitalCard()
    }

    // MARK: - 5. Lista Recente

    private func recentReadingsCard(series: MetricHistorySeries) -> some View {
        let reversed = Array(series.points.reversed())
        let visibleRows = showAllRecentRows ? reversed : Array(reversed.prefix(10))

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.xs) {
                Text("Registros Recentes")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                if reversed.count > 10 {
                    Button {
                        showAllRecentRows.toggle()
                    } label: {
                        Text(showAllRecentRows ? "Mostrar 10" : "Ver todos (\(reversed.count))")
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(Theme.Colors.accent)
                    }
                    .buttonStyle(.plain)
                }
            }

            VStack(spacing: Theme.Spacing.xxs) {
                ForEach(visibleRows) { point in
                    HStack(spacing: Theme.Spacing.xs) {
                        Text(Self.formatRowDate(point.date))
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                        Spacer(minLength: Theme.Spacing.xs)
                        Text(point.formattedValue)
                            .font(Theme.Typography.mono)
                            .foregroundStyle(
                                point.value == nil
                                    ? Theme.Colors.textSecondary
                                    : Theme.Colors.textPrimary
                            )
                    }
                    .padding(.horizontal, Theme.Spacing.sm)
                    .padding(.vertical, Theme.Spacing.xs)
                    .background(Theme.Colors.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                }
            }
        }
        .vitalCard()
    }

    // MARK: - Helpers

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

    private func trendColor(_ text: String?) -> Color {
        guard let text else { return Theme.Colors.textSecondary }
        if text.hasPrefix("+") { return Theme.Colors.batteryHigh }
        if text.hasPrefix("-") { return Theme.Colors.batteryMedium }
        return Theme.Colors.textPrimary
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

    private static let rowDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "dd MMM"
        return f
    }()

    private static func formatShortAxisDate(_ date: Date) -> String {
        shortAxisFormatter.string(from: date)
    }

    private static func formatDayMonth(_ date: Date) -> String {
        shortAxisFormatter.string(from: date)
    }

    private static func formatRowDate(_ date: Date) -> String {
        rowDateFormatter.string(from: date).replacingOccurrences(of: ".", with: "")
    }
}
