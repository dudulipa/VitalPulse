import Charts
import SwiftUI

struct TimelineView: View {
    let appState: AppState
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var selectedHour: Double?

    private var summaryColumns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible(), spacing: Theme.Spacing.sm)]
        }
        return [GridItem(.adaptive(minimum: Theme.Sizes.minCompactColumnWidth), spacing: Theme.Spacing.sm)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            headerSection

            if let summary = appState.computedSummary, let raw = appState.rawMetrics {
                if !appState.currentDayHasBiometricData {
                    VitalEmptyStateView(
                        icon: "bolt.slash.fill",
                        title: "Sem dados de Bateria em \(appState.formattedSelectedDate)",
                        message: "A curva de 24 horas da Bateria Corporal precisa de registros de sono, frequência cardíaca ou atividade física neste dia.",
                        actionTitle: "Recarregar",
                        actionIcon: "arrow.clockwise",
                        action: {
                            Task { await appState.refreshCurrentTab() }
                        }
                    )
                } else {
                    let series = ChartSeriesBuilder.buildTimeline(summary: summary, rawMetrics: raw)
                    balanceCards(summary.bodyBattery)
                    chartCard(summary: summary, series: series)
                    eventsCard(summary: summary, raw: raw)
                }
            } else {
                LoadingStateView(
                    message: "Carregando curva da Bateria Corporal...",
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
                Text("Timeline")
                    .font(Theme.Typography.largeTitle)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text("Bateria Corporal 24h • \(appState.formattedSelectedDate)")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            Spacer(minLength: Theme.Spacing.xs)
            if appState.isLoadingRawMetrics {
                ProgressView()
                    .tint(Theme.Colors.accent)
                    .accessibilityLabel("Atualizando timeline")
            }
        }
    }

    // MARK: - 1. Balance Cards

    private func balanceCards(_ battery: BodyBatteryResult) -> some View {
        LazyVGrid(columns: summaryColumns, spacing: Theme.Spacing.sm) {
            balanceTile(
                title: "Charged",
                value: "+\(battery.charged)",
                subtitle: "Sono e repouso",
                icon: "arrow.up.right.circle.fill",
                accent: Theme.Colors.batteryHigh,
                historyMetric: .bodyBatteryCharged,
                inputs: battery.inputsBreakdown
            )
            balanceTile(
                title: "Drained",
                value: "-\(battery.drained)",
                subtitle: "Treinos e stress",
                icon: "arrow.down.right.circle.fill",
                accent: Theme.Colors.batteryLow,
                historyMetric: .bodyBatteryDrained,
                inputs: battery.inputsBreakdown
            )
            balanceTile(
                title: "Left",
                value: "\(battery.left)",
                subtitle: "Saldo (0–100)",
                icon: "bolt.circle.fill",
                accent: Theme.Colors.batteryColor(for: battery.left),
                historyMetric: .bodyBatteryLeft,
                inputs: battery.inputsBreakdown
            )
        }
    }

    private func balanceTile(
        title: String,
        value: String,
        subtitle: String,
        icon: String,
        accent: Color,
        historyMetric: HistoryMetricKind,
        inputs: [MetricInputItem]
    ) -> some View {
        Button {
            appState.openHistory(for: historyMetric, inputs: inputs)
        } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                HStack(spacing: Theme.Spacing.xxs) {
                    VitalSymbol(icon)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(accent)
                    Text(title)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }

                Text(value)
                    .font(Theme.Typography.metricValue)
                    .foregroundStyle(accent)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                    .contentTransition(.numericText())

                Text(subtitle)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
            .vitalCardStyle(padding: Theme.Spacing.sm, cornerRadius: Theme.Radius.card)
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Bateria \(title)")
        .accessibilityValue("\(value), \(subtitle)")
        .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
    }

    // MARK: - 2. 24h Battery Chart Card

    private func chartCard(summary: ComputedDaySummary, series: TimelineSeriesData) -> some View {
        let inspectedPoint = selectedHour.flatMap { series.nearestPoint(toHour: $0) }

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                    Text("Curva de 24 Horas")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    Text("Toque ou arraste para inspecionar")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Curva de 24 Horas")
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

            if series.points.isEmpty {
                emptyChartPlaceholder
            } else {
                Chart {
                    if let sleepRange = series.sleepWindowHours {
                        RectangleMark(
                            xStart: .value("Início Sono", sleepRange.lowerBound),
                            xEnd: .value("Fim Sono", sleepRange.upperBound),
                            yStart: .value("Min", 0),
                            yEnd: .value("Max", 100)
                        )
                        .foregroundStyle(Theme.Colors.chartSleepBandFill)
                    }

                    ForEach(series.workoutIntervals) { band in
                        RectangleMark(
                            xStart: .value("Início Treino", band.startHour),
                            xEnd: .value("Fim Treino", band.endHour),
                            yStart: .value("Min", 0),
                            yEnd: .value("Max", 100)
                        )
                        .foregroundStyle(Theme.Colors.chartWorkoutBandFill)
                    }

                    ForEach(series.points) { point in
                        AreaMark(
                            x: .value("Hora", point.hourOfDay),
                            yStart: .value("Base", 0),
                            yEnd: .value("Bateria", point.batteryValue)
                        )
                        .interpolationMethod(.monotone)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Theme.Colors.timelineAreaTop, Theme.Colors.timelineAreaBottom],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                        LineMark(
                            x: .value("Hora", point.hourOfDay),
                            y: .value("Bateria", point.batteryValue)
                        )
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: Theme.Sizes.chartLineWidth, lineCap: .round, lineJoin: .round))
                        .foregroundStyle(Theme.Colors.timelineLine)
                    }

                    if let pt = inspectedPoint {
                        RuleMark(x: .value("Selecionado", pt.hourOfDay))
                            .lineStyle(StrokeStyle(lineWidth: Theme.Sizes.chartRuleLineWidth, dash: Theme.Sizes.chartDashPattern))
                            .foregroundStyle(Theme.Colors.chartSelectionLine)

                        PointMark(
                            x: .value("Selecionado", pt.hourOfDay),
                            y: .value("Bateria", pt.batteryValue)
                        )
                        .symbolSize(Theme.Sizes.chartPointSymbolSize)
                        .foregroundStyle(Theme.Colors.batteryColor(for: pt.batteryValue))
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
                    AxisMarks(position: .leading, values: [0, 25, 50, 75, 100]) { value in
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
                .accessibilityLabel("Gráfico de 24 horas da Bateria Corporal")
                .accessibilityValue(
                    "Saldo atual \(summary.bodyBattery.left) de 100. Recarga \(summary.bodyBattery.charged), drenagem \(summary.bodyBattery.drained)."
                )
            }

            timelineLegend(series)
        }
        .vitalCardStyle()
    }

    private func inspectionBanner(for point: TimelineChartPoint) -> some View {
        HStack(spacing: Theme.Spacing.sm) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(Self.formatTime(point.date))
                    .font(Theme.Typography.mono)
                    .foregroundStyle(Theme.Colors.textSecondary)
                Text("Fase: \(point.phase.label)")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.textPrimary)
            }

            Spacer(minLength: Theme.Spacing.xs)

            VStack(alignment: .trailing, spacing: Theme.Spacing.xxs) {
                Text("\(point.batteryValue)%")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.batteryColor(for: point.batteryValue))
                    .monospacedDigit()
                let sign = point.deltaFromStart >= 0 ? "+" : ""
                Text("\(sign)\(point.deltaFromStart) vs início")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .monospacedDigit()
            }
        }
        .padding(Theme.Spacing.sm)
        .background(Theme.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
    }

    private var emptyChartPlaceholder: some View {
        VStack(alignment: .center, spacing: Theme.Spacing.xs) {
            VitalSymbol("chart.xyaxis.line")
                .font(Theme.Typography.title)
                .foregroundStyle(Theme.Colors.textSecondary)
            Text("Sem registros suficientes para traçar a curva de 24h neste dia.")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: Theme.Sizes.chartPlaceholderHeight)
        .padding(Theme.Spacing.md)
        .background(Theme.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
    }

    private func timelineLegend(_ series: TimelineSeriesData) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(spacing: Theme.Spacing.md) {
                swatchItem(label: "Sono", color: Theme.Colors.chartSleepBandFill)
                swatchItem(label: "Treino", color: Theme.Colors.chartWorkoutBandFill)
            }

            HStack(spacing: Theme.Spacing.md) {
                if let peak = series.peakValue, let peakTime = series.peakTime {
                    Text("Pico: \(peak) (\(Self.formatTime(peakTime)))")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.batteryHigh)
                }
                if let trough = series.troughValue, let troughTime = series.troughTime {
                    Text("Mínimo: \(trough) (\(Self.formatTime(troughTime)))")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }
        }
    }

    private func swatchItem(label: String, color: Color) -> some View {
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
        }
    }

    // MARK: - 3. Eventos do Dia (Linhas Agrupadas Modernas)

    private func eventsCard(summary: ComputedDaySummary, raw: RawDayMetrics) -> some View {
        let hasSleep = raw.sleepSummary.totalAsleepMinutes > 0
        let hasWorkouts = !raw.workouts.isEmpty

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Eventos do Dia")
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.textPrimary)

            if !hasSleep && !hasWorkouts {
                Text("Nenhum bloco de sono ou treino registrado para \(appState.formattedSelectedDate).")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .vitalCardStyle(padding: Theme.Spacing.md, cornerRadius: Theme.Radius.grouped)
            } else {
                VStack(spacing: 0) {
                    if hasSleep {
                        eventRow(
                            icon: "bed.double.fill",
                            accent: Theme.Colors.statusGood,
                            title: "Sono • \(raw.sleepSummary.formattedTotalAsleep)",
                            subtitle: sleepWindowText(raw.sleepSummary),
                            trailing: "+\(summary.bodyBattery.charged)"
                        )
                        if hasWorkouts {
                            VitalHairlineDivider(leadingInset: Theme.Spacing.dividerLeadingInset)
                        }
                    }

                    ForEach(Array(raw.workouts.enumerated()), id: \.element.id) { index, workout in
                        let kcalText = workout.activeEnergyKcal.map { "\(Int($0.rounded())) kcal" } ?? "-- kcal"
                        eventRow(
                            icon: workout.sportSymbolName,
                            accent: Theme.Colors.statusAlert,
                            title: "\(workout.activityName) • \(workout.formattedDuration)",
                            subtitle: "\(Self.formatTime(workout.startDate)) – \(Self.formatTime(workout.endDate)) • \(kcalText)",
                            trailing: workout.hasGPSRoute ? "GPS" : "Indoor"
                        )
                        if index < raw.workouts.count - 1 {
                            VitalHairlineDivider(leadingInset: Theme.Spacing.dividerLeadingInset)
                        }
                    }
                }
                .vitalGroupedContainer(cornerRadius: Theme.Radius.grouped)
            }
        }
    }

    private func eventRow(
        icon: String,
        accent: Color,
        title: String,
        subtitle: String,
        trailing: String
    ) -> some View {
        HStack(spacing: Theme.Spacing.sm) {
            VitalSymbol(icon)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(accent)
                .frame(
                    width: Theme.Sizes.dateNavButtonSize,
                    height: Theme.Sizes.dateNavButtonSize
                )
                .background(Theme.Colors.surfaceElevated)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(title)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .monospacedDigit()
                Text(subtitle)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .monospacedDigit()
            }

            Spacer(minLength: Theme.Spacing.xs)

            Text(trailing)
                .font(Theme.Typography.captionBold)
                .foregroundStyle(accent)
                .monospacedDigit()
        }
        .padding(.horizontal, Theme.Spacing.cardHorizontal)
        .padding(.vertical, Theme.Spacing.rowVertical)
    }

    private func sleepWindowText(_ sleep: RawSleepSummary) -> String {
        if let start = sleep.bedtimeStart, let end = sleep.wakeTimeEnd {
            return "\(Self.formatTime(start)) → \(Self.formatTime(end)) • \(sleep.selectedSourceDescription)"
        }
        return sleep.selectedSourceDescription
    }

    private static func formatTime(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened))
    }
}
