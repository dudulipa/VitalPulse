import Charts
import SwiftUI

struct StressView: View {
    @Bindable var appState: AppState
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var rangeNamespace

    @State private var selectedHour: Double?
    @State private var showDetailed24hChart: Bool = false

    private var summaryColumns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible(), spacing: Theme.Spacing.xs)]
        }
        return [GridItem(.adaptive(minimum: Theme.Sizes.minCompactColumnWidth), spacing: Theme.Spacing.xs)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            headerSection
            patternRangePicker

            if let summary = appState.computedSummary, let raw = appState.rawMetrics {
                let pattern = appState.buildStressPatternSummary()
                let latest = StressAnalyticsEngine.latestMeasurement(from: summary.stress)
                let series24h = ChartSeriesBuilder.buildStress(stress: summary.stress, rawMetrics: raw)

                if series24h.segments.isEmpty && series24h.workoutBands.isEmpty && pattern.totalMeasuredPeriods == 0 {
                    VitalEmptyStateView(
                        icon: "waveform.path.ecg",
                        title: "Sem leituras de Stress em \(appState.formattedSelectedDate)",
                        message: "Os padrões de estresse utilizam frequência cardíaca fora de treinos e VFC (SDNN). Nenhuma amostra suficiente foi encontrada neste período.",
                        actionTitle: "Recarregar",
                        actionIcon: "arrow.clockwise",
                        action: {
                            Task { await appState.refreshCurrentTab() }
                        }
                    )
                } else {
                    // 1. Status da Última Medição ("Bonequinhos") + resumo clicável
                    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                        StressMoodPreviewCard(
                            latestScore: latest?.score,
                            latestDate: latest?.date,
                            activeMood: latest?.mood
                        )

                        summaryCards(stress: summary.stress, series: series24h)
                    }
                    .vitalOuterSection()

                    // 2. Matriz Semanal (7 linhas x 12 blocos de 2h)
                    StressPatternMatrixView(pattern: pattern)

                    // 3. Círculo de Períodos por Nível (SectorMark) + 3 Cards de Contagem
                    StressLevelsDonutView(
                        levelCounts: pattern.levelCounts,
                        totalMeasuredPeriods: pattern.totalMeasuredPeriods
                    )

                    // 4. Insight de Horários Mais Estressantes
                    MostStressfulHoursView(pattern: pattern)

                    // 5. Curva Detalhada de 24h (expansível para inspeção minuto a minuto)
                    detailed24hSection(stress: summary.stress, series: series24h)
                }
            } else {
                LoadingStateView(
                    message: "Carregando padrões e níveis de Stress...",
                    cardCount: 3
                )
            }
        }
        .sensoryFeedback(.selection, trigger: appState.selectedStressPatternRange)
        .onChange(of: appState.selectedDayKey) { _, _ in
            selectedHour = nil
        }
        .task(id: appState.reloadKey) {
            await appState.ensureHistoryLoaded(days: 30)
        }
    }

    // MARK: - Header & Liquid Glass Range Picker

    private var headerSection: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.xs) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text("Stress")
                    .font(Theme.Typography.largeTitle)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text("Padrões autonômicos e níveis • \(appState.formattedSelectedDate)")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            Spacer(minLength: Theme.Spacing.xs)
            if appState.isLoadingRawMetrics || appState.isLoadingHistory {
                ProgressView()
                    .tint(Theme.Colors.accent)
                    .accessibilityLabel("Atualizando padrões de estresse")
            }
        }
    }

    private var patternRangePicker: some View {
        VitalGlassContainer {
            HStack(spacing: Theme.Spacing.xxs) {
                ForEach(StressPatternRange.allCases) { option in
                    let isSelected = (option == appState.selectedStressPatternRange)
                    Button {
                        if reduceMotion {
                            appState.selectedStressPatternRange = option
                        } else {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                                appState.selectedStressPatternRange = option
                            }
                        }
                    } label: {
                        Text(option.rawValue)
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
                                        .matchedGeometryEffect(id: "stressRangePill", in: rangeNamespace)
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

    // MARK: - Summary Cards (Lowest / Atual / Highest -> Histórico Universal)

    private func summaryCards(stress: StressDayResult, series: StressSeriesData) -> some View {
        let currentZone = stressZoneLabel(for: stress.current)
        return LazyVGrid(columns: summaryColumns, spacing: Theme.Spacing.xs) {
            statTile(
                title: "Lowest",
                value: stress.lowest.map(String.init) ?? "--",
                badge: series.lowestTime.map(Self.formatTime) ?? "Sem leitura",
                color: VitalTheme.Palette.matrixLow,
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
                color: VitalTheme.Palette.matrixHigh,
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
                    VitalSymbol("chevron.right")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }

                Text(value)
                    .font(Theme.Typography.metricValue)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                    .contentTransition(reduceMotion ? .identity : .numericText())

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
            .vitalInnerCard(padding: Theme.Spacing.sm, cornerRadius: Theme.Radius.card)
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Stress \(title)")
        .accessibilityValue("\(value), \(badge)")
        .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
    }

    // MARK: - 5. Curva Detalhada 24h (Preserva inspeção por toque/arrasto + VFC SDNN)

    private func detailed24hSection(stress: StressDayResult, series: StressSeriesData) -> some View {
        let inspectedSlot = selectedHour.flatMap { series.slot(forHour: $0) }
        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            DisclosureGroup(isExpanded: $showDetailed24hChart) {
                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    if let slot = inspectedSlot {
                        inspectionCard(for: slot)
                    }

                    if !series.segments.isEmpty || !series.workoutBands.isEmpty {
                        Chart {
                            ForEach(series.noDataBands) { band in
                                RectangleMark(
                                    xStart: .value("Início Sem Dados", band.startHour),
                                    xEnd: .value("Fim Sem Dados", band.endHour),
                                    yStart: .value("YMin", 0),
                                    yEnd: .value("YMax", 100)
                                )
                                .foregroundStyle(Theme.Colors.chartNoDataFill)
                            }

                            ForEach(series.workoutBands) { band in
                                RectangleMark(
                                    xStart: .value("Início Treino", band.startHour),
                                    xEnd: .value("Fim Treino", band.endHour),
                                    yStart: .value("YMin", 0),
                                    yEnd: .value("YMax", 100)
                                )
                                .foregroundStyle(Theme.Colors.chartWorkoutBandFill)
                            }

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
                                                        .init(color: VitalTheme.Palette.matrixLow, location: 0.0),
                                                        .init(color: VitalTheme.Palette.matrixNormal, location: 0.5),
                                                        .init(color: VitalTheme.Palette.matrixHigh, location: 1.0)
                                                    ],
                                                    startPoint: .bottom,
                                                    endPoint: .top
                                                )
                                            )
                                    )
                                }
                            }

                            if let slot = inspectedSlot {
                                let centerHour = (slot.startHour + slot.endHour) / 2.0
                                RuleMark(x: .value("Selecionado", centerHour))
                                    .lineStyle(
                                        StrokeStyle(
                                            lineWidth: Theme.Sizes.chartRuleLineWidth,
                                            dash: Theme.Sizes.chartDashPattern
                                        )
                                    )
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
                        .accessibilityLabel("Curva detalhada de 24 horas de Stress")
                        .accessibilityValue("VFC (SDNN): \(stress.hrvSamplesUsedCount) amostras usadas.")
                    }

                    Text("VFC (SDNN): \(stress.hrvSamplesUsedCount) amostra(s) modulando os blocos de 30 min do dia.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .padding(.top, Theme.Spacing.xs)
            } label: {
                HStack(spacing: Theme.Spacing.xs) {
                    Label("Curva 24h Detalhada (Hoje)", vitalSymbol: "waveform.path.ecg")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    Text("VFC (SDNN)")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }
            .tint(Theme.Colors.accent)
        }
        .vitalInnerCard()
    }

    private func inspectionCard(for slot: StressInspectionSlot) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            HStack(spacing: Theme.Spacing.xs) {
                Text("\(Self.formatTime(slot.startDate))–\(Self.formatTime(slot.endDate))")
                    .font(Theme.Typography.mono)
                    .foregroundStyle(Theme.Colors.textSecondary)
                Spacer(minLength: Theme.Spacing.xs)
                if let val = slot.value {
                    Text("\(val) • \(stressZoneLabel(for: val))")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(stressColor(for: val))
                        .monospacedDigit()
                } else {
                    Text(slot.state.label)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }

            HStack(spacing: Theme.Spacing.md) {
                if let hr = slot.heartRateBpm {
                    Text("FC média: \(Int(hr.rounded())) bpm")
                        .monospacedDigit()
                }
                if let hrv = slot.hrvSdnnMs {
                    Text("VFC (SDNN): \(String(format: "%.1f", hrv)) ms")
                        .monospacedDigit()
                }
            }
            .font(Theme.Typography.caption)
            .foregroundStyle(Theme.Colors.textSecondary)
        }
        .padding(Theme.Spacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: VitalTheme.Radii.nestedTile, style: .continuous))
    }

    // MARK: - Helpers

    private func stressColor(for value: Int?) -> Color {
        guard let value else { return Theme.Colors.textSecondary }
        if value <= 33 { return VitalTheme.Palette.matrixLow }
        if value <= 66 { return VitalTheme.Palette.matrixNormal }
        return VitalTheme.Palette.matrixHigh
    }

    private func stressZoneLabel(for value: Int?) -> String {
        guard let value else { return "Sem leitura" }
        if value <= 33 { return "Low" }
        if value <= 66 { return "Normal" }
        return "High"
    }

    private static func formatTime(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened))
    }
}

// MARK: - 2. Matriz Semanal de Estresse por Dia e Horário (7x12)

struct StressPatternMatrixView: View {
    let pattern: StressPatternSummary

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(pattern.dateRangeLabel)
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .monospacedDigit()
                Text("Blocos de 2 horas • \(pattern.range.rawValue)")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            // Cabeçalho de horas (00, 02, ..., 22)
            HStack(spacing: Theme.Spacing.xxs) {
                Color.clear
                    .frame(width: VitalTheme.Layout.matrixWeekdayWidth, height: 1)

                ForEach(StressAnalyticsEngine.twoHourSlots, id: \.self) { hour in
                    Text(String(format: "%02d", hour))
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.dockMinScaleFactor)
                        .frame(maxWidth: .infinity)
                }
            }

            // 7 linhas (dias da semana) x 12 colunas
            VStack(spacing: Theme.Spacing.sm) {
                ForEach(pattern.rows) { row in
                    HStack(spacing: Theme.Spacing.xxs) {
                        Text(row.weekdayLabel)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .frame(width: VitalTheme.Layout.matrixWeekdayWidth, alignment: .leading)
                            .lineLimit(1)

                        ZStack {
                            Rectangle()
                                .fill(VitalTheme.Palette.matrixConnectorLine)
                                .frame(height: VitalTheme.Layout.matrixRowConnectorHeight)

                            HStack(spacing: Theme.Spacing.xxs) {
                                ForEach(row.cells) { cell in
                                    matrixCellView(cell)
                                        .frame(maxWidth: .infinity)
                                }
                            }
                        }
                    }
                }
            }
        }
        .vitalInnerCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Matriz semanal de estresse (\(pattern.dateRangeLabel))")
        .accessibilityValue("\(pattern.totalMeasuredPeriods) períodos medidos em 7 dias por blocos de 2 horas.")
    }

    @ViewBuilder
    private func matrixCellView(_ cell: StressMatrixCell) -> some View {
        switch cell.state {
        case .measured(let level, _):
            let color = VitalTheme.Palette.matrixColor(for: level)
            Circle()
                .fill(color)
                .frame(width: VitalTheme.Layout.matrixDotSize, height: VitalTheme.Layout.matrixDotSize)
                .shadow(color: color.opacity(0.60), radius: 4, x: 0, y: 0)
        case .empty:
            Circle()
                .fill(VitalTheme.Palette.matrixEmptyDot)
                .frame(width: VitalTheme.Layout.matrixEmptyDotSize, height: VitalTheme.Layout.matrixEmptyDotSize)
        case .future:
            Circle()
                .stroke(VitalTheme.Palette.matrixFutureRing, lineWidth: VitalTheme.Layout.matrixFutureRingStroke)
                .frame(width: VitalTheme.Layout.matrixFutureRingSize, height: VitalTheme.Layout.matrixFutureRingSize)
        }
    }
}

// MARK: - 3. Círculo de Períodos por Nível (Swift Charts SectorMark) + 3 Cards de Contagem

struct StressLevelsDonutView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let levelCounts: [StressLevelCount]
    let totalMeasuredPeriods: Int

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: Theme.Spacing.md) {
                    donutChart
                    levelCardsStack
                }
            } else {
                HStack(alignment: .center, spacing: Theme.Spacing.md) {
                    donutChart
                    levelCardsStack
                }
            }
        }
        .vitalInnerCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Distribuição de períodos de estresse por nível")
    }

    private var donutChart: some View {
        ZStack {
            if totalMeasuredPeriods > 0 {
                Chart(levelCounts.filter { $0.periodCount > 0 }) { item in
                    SectorMark(
                        angle: .value("Períodos", item.periodCount),
                        innerRadius: .ratio(VitalTheme.Layout.donutInnerRatio),
                        angularInset: VitalTheme.Layout.donutAngularInset
                    )
                    .cornerRadius(VitalTheme.Layout.donutCornerRadius)
                    .foregroundStyle(VitalTheme.Palette.matrixColor(for: item.level))
                }
                .chartLegend(.hidden)
                .frame(width: VitalTheme.Layout.donutSize, height: VitalTheme.Layout.donutSize)
                .shadow(color: VitalTheme.Palette.matrixNormal.opacity(0.18), radius: 10, x: 0, y: 0)
            } else {
                Circle()
                    .stroke(Theme.Colors.ringTrack, lineWidth: VitalTheme.Layout.arcLineWidth)
                    .frame(
                        width: VitalTheme.Layout.donutSize - VitalTheme.Layout.arcLineWidth,
                        height: VitalTheme.Layout.donutSize - VitalTheme.Layout.arcLineWidth
                    )
            }

            Text("Levels")
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.textPrimary)
        }
        .frame(width: VitalTheme.Layout.donutSize, height: VitalTheme.Layout.donutSize)
    }

    private var levelCardsStack: some View {
        VStack(spacing: Theme.Spacing.xs) {
            ForEach(levelCounts) { item in
                let color = VitalTheme.Palette.matrixColor(for: item.level)
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    HStack(spacing: Theme.Spacing.xs) {
                        Circle()
                            .fill(color)
                            .frame(width: VitalTheme.Layout.matrixDotSize, height: VitalTheme.Layout.matrixDotSize)
                        Text(item.level.title)
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }

                    HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xxs) {
                        Text("\(item.periodCount)")
                            .font(Theme.Typography.title)
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .monospacedDigit()
                        Text(item.periodCount == 1 ? "período" : "períodos")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                    }
                }
                .padding(Theme.Spacing.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(VitalTheme.Palette.nestedTileSurface)
                .clipShape(RoundedRectangle(cornerRadius: VitalTheme.Radii.nestedTile, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: VitalTheme.Radii.nestedTile, style: .continuous)
                        .strokeBorder(VitalTheme.Palette.subtleBorder, lineWidth: Theme.Sizes.borderWidth)
                )
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 4. Insight de Horários Mais Estressantes

struct MostStressfulHoursView: View {
    let pattern: StressPatternSummary

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Label("Horários mais estressantes", vitalSymbol: "scalemass.fill")
                .font(Theme.Typography.captionBold)
                .foregroundStyle(Theme.Colors.textSecondary)

            if !pattern.mostStressfulHoursFormatted.isEmpty {
                Text(pattern.mostStressfulHoursFormatted)
                    .font(Theme.Typography.title)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .monospacedDigit()
            } else {
                Text("Sem pico recorrente")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
            }

            Text(pattern.insightMessage)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .vitalInnerCard()
        .accessibilityElement(children: .combine)
    }
}
