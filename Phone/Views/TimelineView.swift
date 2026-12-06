import Charts
import SwiftUI

struct TimelineView: View {
    let appState: AppState
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.vitalTheme) private var theme

    @State private var selectedHour: Double?
    @State private var showBatteryDetails: Bool = false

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
                    topContributorsCard(summary.bodyBattery)
                    eventsCard(summary: summary, raw: raw)
                    batteryDetailsCard(summary.bodyBattery)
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
                    .foregroundStyle(theme.textPrimary)
                Text("Bateria Corporal 24h • \(appState.formattedSelectedDate)")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
            }
            Spacer(minLength: Theme.Spacing.xs)
            if appState.isLoadingRawMetrics {
                ProgressView()
                    .tint(theme.accent)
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
                accent: theme.metricHRV,
                historyMetric: .bodyBatteryCharged,
                inputs: battery.inputsBreakdown
            )
            balanceTile(
                title: "Drained",
                value: "-\(battery.drained)",
                subtitle: "Treinos e stress",
                icon: "arrow.down.right.circle.fill",
                accent: theme.metricCalories,
                historyMetric: .bodyBatteryDrained,
                inputs: battery.inputsBreakdown
            )
            balanceTile(
                title: "Left",
                value: "\(battery.left)",
                subtitle: "Saldo (5–100)",
                icon: "bolt.circle.fill",
                accent: theme.batteryColor(for: battery.left),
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
                        .foregroundStyle(theme.textSecondary)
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
                    .foregroundStyle(theme.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
            .vitalTintedCardStyle(tint: accent, padding: Theme.Spacing.sm, cornerRadius: Theme.Radius.card)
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
                        .foregroundStyle(theme.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    Text("Toque ou arraste para inspecionar")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                }
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Curva de 24 Horas")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(theme.textPrimary)
                    Text("Toque ou arraste para inspecionar")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                }
            }

            HStack(spacing: Theme.Spacing.xs) {
                confidenceBadge(summary.bodyBattery.confidenceLevel)

                if summary.bodyBattery.sleepGain > 0 {
                    Text("Sono +\(summary.bodyBattery.sleepGain)")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.metricSleep)
                        .monospacedDigit()
                        .padding(.horizontal, Theme.Spacing.xs)
                        .padding(.vertical, Theme.Spacing.xxs)
                        .background(theme.metricSleep.opacity(Theme.Sizes.badgeSoftBackgroundOpacity))
                        .clipShape(Capsule())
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
                        .foregroundStyle(theme.chartSleepBandFill)
                    }

                    ForEach(series.workoutIntervals) { band in
                        RectangleMark(
                            xStart: .value("Início Treino", band.startHour),
                            xEnd: .value("Fim Treino", band.endHour),
                            yStart: .value("Min", 0),
                            yEnd: .value("Max", 100)
                        )
                        .foregroundStyle(theme.chartWorkoutBandFill)
                    }

                    ForEach(series.points) { point in
                        AreaMark(
                            x: .value("Hora", point.hourOfDay),
                            yStart: .value("Base", 0),
                            yEnd: .value("Bateria", point.batteryValue)
                        )
                        .interpolationMethod(.monotone)
                        .foregroundStyle(theme.timelineAreaGradient())

                        LineMark(
                            x: .value("Hora", point.hourOfDay),
                            y: .value("Bateria", point.batteryValue)
                        )
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: Theme.Sizes.chartLineWidth, lineCap: .round, lineJoin: .round))
                        .foregroundStyle(theme.timelineLine)
                    }

                    if let pt = inspectedPoint {
                        RuleMark(x: .value("Selecionado", pt.hourOfDay))
                            .lineStyle(StrokeStyle(lineWidth: Theme.Sizes.chartRuleLineWidth, dash: Theme.Sizes.chartDashPattern))
                            .foregroundStyle(theme.chartSelectionLine)

                        PointMark(
                            x: .value("Selecionado", pt.hourOfDay),
                            y: .value("Bateria", pt.batteryValue)
                        )
                        .symbolSize(Theme.Sizes.chartPointSymbolSize)
                        .foregroundStyle(theme.batteryColor(for: pt.batteryValue))
                    }
                }
                .chartXScale(domain: 0...24)
                .chartYScale(domain: 0...100)
                .chartXSelection(value: $selectedHour)
                .chartXAxis {
                    AxisMarks(values: [0, 6, 12, 18, 24]) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: Theme.Sizes.borderWidth))
                            .foregroundStyle(theme.chartGridLine)
                        if let hour = value.as(Int.self) {
                            AxisValueLabel {
                                Text(String(format: "%02dh", hour))
                                    .font(Theme.Typography.captionBold)
                                    .foregroundStyle(theme.chartAxisLabel)
                            }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: [0, 25, 50, 75, 100]) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: Theme.Sizes.borderWidth))
                            .foregroundStyle(theme.chartGridLine)
                        if let level = value.as(Int.self) {
                            AxisValueLabel {
                                Text("\(level)")
                                    .font(Theme.Typography.captionBold)
                                    .foregroundStyle(theme.chartAxisLabel)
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
                    .foregroundStyle(theme.textSecondary)
                Text("Fase: \(point.phase.label)")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textPrimary)
            }

            Spacer(minLength: Theme.Spacing.xs)

            VStack(alignment: .trailing, spacing: Theme.Spacing.xxs) {
                Text("\(point.batteryValue)%")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(theme.batteryColor(for: point.batteryValue))
                    .monospacedDigit()
                let sign = point.deltaFromStart >= 0 ? "+" : ""
                Text("\(sign)\(point.deltaFromStart) vs início")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .monospacedDigit()
            }
        }
        .padding(Theme.Spacing.sm)
        .background(theme.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
    }

    private var emptyChartPlaceholder: some View {
        VStack(alignment: .center, spacing: Theme.Spacing.xs) {
            VitalSymbol("chart.xyaxis.line")
                .font(Theme.Typography.title)
                .foregroundStyle(theme.textSecondary)
            Text("Sem registros suficientes para traçar a curva de 24h neste dia.")
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: Theme.Sizes.chartPlaceholderHeight)
        .padding(Theme.Spacing.md)
        .background(theme.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
    }

    private func timelineLegend(_ series: TimelineSeriesData) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(spacing: Theme.Spacing.md) {
                swatchItem(label: "Sono", color: theme.chartSleepBandFill)
                swatchItem(label: "Treino", color: theme.chartWorkoutBandFill)
            }

            HStack(spacing: Theme.Spacing.md) {
                if let peak = series.peakValue, let peakTime = series.peakTime {
                    Text("Pico: \(peak) (\(Self.formatTime(peakTime)))")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.batteryHigh)
                }
                if let trough = series.troughValue, let troughTime = series.troughTime {
                    Text("Mínimo: \(trough) (\(Self.formatTime(troughTime)))")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.textSecondary)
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
                        .strokeBorder(theme.border, lineWidth: Theme.Sizes.borderWidth)
                )
            Text(label)
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
        }
    }

    // MARK: - 2B. Principais Fatores e Divergência (Saída Explicável v3)

    private func confidenceBadge(_ level: SignalConfidenceLevel) -> some View {
        let fg: Color
        let bg: Color
        let symbol: String
        switch level {
        case .high:
            fg = theme.liveBadgeForeground
            bg = theme.liveBadgeBackground
            symbol = "checkmark.seal.fill"
        case .medium:
            fg = theme.accent
            bg = theme.accentSoft
            symbol = "info.circle.fill"
        case .low:
            fg = theme.warningForeground
            bg = theme.warningSoft
            symbol = "exclamationmark.circle.fill"
        case .calibrating:
            fg = theme.warningForeground
            bg = theme.warningSoft
            symbol = "gauge.with.dots.needle.33percent"
        }

        return HStack(spacing: Theme.Spacing.xxs) {
            VitalSymbol(symbol)
                .font(Theme.Typography.caption)
                .foregroundStyle(fg)
            Text(level.badgeText)
                .font(Theme.Typography.captionBold)
                .foregroundStyle(fg)
                .monospacedDigit()
        }
        .padding(.horizontal, Theme.Spacing.sm)
        .padding(.vertical, Theme.Spacing.xxs)
        .background(bg)
        .clipShape(Capsule())
    }

    @ViewBuilder
    private func topContributorsCard(_ battery: BodyBatteryResult) -> some View {
        if !battery.topContributors.isEmpty || battery.divergenceHighlight != nil {
            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                    Text("Principais Fatores")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(theme.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    Text("Ganho no sono: +\(battery.sleepGain)")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.metricSleep)
                        .monospacedDigit()
                }

                if !battery.topContributors.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(battery.topContributors.enumerated()), id: \.element.id) { index, item in
                            let accent = contributorAccent(for: item)
                            HStack(spacing: Theme.Spacing.sm) {
                                VitalSymbol(item.symbolName)
                                    .font(Theme.Typography.subheadline)
                                    .foregroundStyle(accent)
                                    .frame(
                                        width: Theme.Sizes.dateNavButtonSize,
                                        height: Theme.Sizes.dateNavButtonSize
                                    )
                                    .background(accent.opacity(Theme.Sizes.sportBadgeBackgroundOpacity))
                                    .clipShape(Circle())

                                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                                    Text(item.label)
                                        .font(Theme.Typography.subheadline)
                                        .foregroundStyle(theme.textPrimary)
                                    if let detail = item.detailText {
                                        Text(detail)
                                            .font(Theme.Typography.caption)
                                            .foregroundStyle(theme.textSecondary)
                                            .monospacedDigit()
                                    }
                                }

                                Spacer(minLength: Theme.Spacing.xs)

                                Text(item.formattedDelta)
                                    .font(Theme.Typography.headline)
                                    .foregroundStyle(accent)
                                    .monospacedDigit()
                            }
                            .padding(.horizontal, Theme.Spacing.cardHorizontal)
                            .padding(.vertical, Theme.Spacing.rowVertical)

                            if index < battery.topContributors.count - 1 {
                                VitalHairlineDivider(leadingInset: Theme.Spacing.dividerLeadingInset)
                            }
                        }
                    }
                    .vitalGroupedContainer(cornerRadius: Theme.Radius.grouped)
                }

                if let divergence = battery.divergenceHighlight {
                    HStack(alignment: .top, spacing: Theme.Spacing.xs) {
                        VitalSymbol("info.circle.fill")
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(theme.accent)
                        Text(divergence)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .vitalCardStyle(padding: Theme.Spacing.sm, cornerRadius: Theme.Radius.md)
                }
            }
        }
    }

    private func contributorAccent(for item: BatteryContributor) -> Color {
        switch item.id {
        case "sleep", "nap": return theme.metricSleep
        case "rest": return theme.metricHRV
        case "workout": return theme.metricCalories
        case "stress": return theme.metricFatigue
        default: return item.pointsDelta >= 0 ? theme.batteryHigh : theme.textSecondary
        }
    }

    // MARK: - 3. Eventos do Dia (Linhas Agrupadas Modernas)

    private func eventsCard(summary: ComputedDaySummary, raw: RawDayMetrics) -> some View {
        let hasSleep = raw.sleepSummary.totalAsleepMinutes > 0
        let hasWorkouts = !raw.workouts.isEmpty

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Eventos do Dia")
                .font(Theme.Typography.headline)
                .foregroundStyle(theme.textPrimary)

            if !hasSleep && !hasWorkouts {
                Text("Nenhum bloco de sono ou treino registrado para \(appState.formattedSelectedDate).")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .vitalCardStyle(padding: Theme.Spacing.md, cornerRadius: Theme.Radius.grouped)
            } else {
                VStack(spacing: 0) {
                    if hasSleep {
                        eventRow(
                            icon: "bed.double.fill",
                            accent: theme.metricSleep,
                            title: "Sono • \(raw.sleepSummary.formattedTotalAsleep)",
                            subtitle: sleepWindowText(raw.sleepSummary),
                            trailing: "+\(summary.bodyBattery.sleepGain)"
                        )
                        if hasWorkouts {
                            VitalHairlineDivider(leadingInset: Theme.Spacing.dividerLeadingInset)
                        }
                    }

                    ForEach(Array(raw.workouts.enumerated()), id: \.element.id) { index, workout in
                        let kcalText = workout.activeEnergyKcal.map { "\(Int($0.rounded())) kcal" } ?? "-- kcal"
                        eventRow(
                            icon: workout.sportSymbolName,
                            accent: theme.sportAccent(for: workout.activityTypeCode),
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
                .background(accent.opacity(Theme.Sizes.sportBadgeBackgroundOpacity))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(title)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()
                Text(subtitle)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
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

    // MARK: - 4. Detalhes da Bateria & Aviso de Bem-estar

    private func batteryDetailsCard(_ battery: BodyBatteryResult) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            DisclosureGroup(isExpanded: $showBatteryDetails) {
                VStack(spacing: 0) {
                    ForEach(Array(battery.inputsBreakdown.enumerated()), id: \.element.id) { index, item in
                        if index == 0 {
                            VitalHairlineDivider()
                        }
                        HStack(alignment: .top, spacing: Theme.Spacing.sm) {
                            Text(item.label)
                                .font(Theme.Typography.caption)
                                .foregroundStyle(theme.textSecondary)
                            Spacer(minLength: Theme.Spacing.xs)
                            Text(item.value)
                                .font(Theme.Typography.captionBold)
                                .foregroundStyle(theme.textPrimary)
                                .monospacedDigit()
                                .multilineTextAlignment(.trailing)
                        }
                        .padding(.vertical, Theme.Spacing.xs)

                        if index < battery.inputsBreakdown.count - 1 {
                            VitalHairlineDivider()
                        }
                    }
                }
                .padding(.top, Theme.Spacing.xs)
            } label: {
                HStack(spacing: Theme.Spacing.xs) {
                    Text("Detalhes do cálculo (Stock-and-Flow 5m)")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    if let source = battery.hrvSourceUsed {
                        Text(source)
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(theme.metricHRV)
                            .padding(.horizontal, Theme.Spacing.xs)
                            .padding(.vertical, Theme.Spacing.xxs)
                            .background(theme.metricHRV.opacity(Theme.Sizes.badgeSoftBackgroundOpacity))
                            .clipShape(Capsule())
                    }
                }
            }
            .tint(theme.textSecondary)

            Text("O VitalPulse não é um dispositivo médico e não substitui orientação profissional.")
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .vitalCardStyle(padding: Theme.Spacing.md, cornerRadius: Theme.Radius.grouped)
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
