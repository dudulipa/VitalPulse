import Charts
import SwiftUI

/// Aba Stress: palco com o personagem da zona atual, mínimo/atual/pico, matriz de blocos de 2 h,
/// distribuição de níveis e curva de 24 h. Todas as zonas vêm de `StressAnalyticsEngine.classify(score:)`.
struct StressView: View {
    @Bindable var appState: AppState
    @ActiveTheme private var theme

    @State private var selectedHour: Double?
    @State private var showDetailed24hChart: Bool = false
    @State private var isScaleGuidePresented: Bool = false

    var body: some View {
        let hero = appState.heroStressReading

        ScrollViewReader { proxy in
            LiveScenePage(
                backdrop: theme.assetResolver.stressBackgroundAsset(for: hero?.classification.mood ?? .normal),
                onRefresh: { await appState.refreshCurrentTab() }
            ) {
                TopNavigationBarView(appState: appState)
            } hero: {
                StressHeroStageView(
                    classification: hero?.classification,
                    latestDate: hero?.date,
                    onOpenGuide: { isScaleGuidePresented = true }
                )
            } content: {
                if let summary = appState.computedSummary, let series24h = appState.stressSeries {
                    let pattern = appState.buildStressPatternSummary()

                    if series24h.segments.isEmpty && series24h.workoutBands.isEmpty && pattern.totalMeasuredPeriods == 0 {
                        patternRangePicker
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
                        metricTiles(stress: summary.stress, series: series24h, current: hero?.classification)

                        StressWeekView(pattern: pattern) { patternRangePicker }
                            .id("stress_levels_section")

                        StressPatternMatrixView(pattern: pattern)

                        MostStressfulHoursView(pattern: pattern)

                        detailed24hSection(stress: summary.stress, series: series24h)
                    }
                } else {
                    LoadingStateView(
                        message: "Carregando padrões e níveis de Stress...",
                        cardCount: 3
                    )
                }
            }
            .onAppear {
                scrollToMatrixIfNeeded(proxy: proxy)
            }
            .onChange(of: appState.computedSummary?.dayKey) { _, _ in
                scrollToMatrixIfNeeded(proxy: proxy)
            }
            .onChange(of: appState.historyBaselineSamples.count) { _, _ in
                scrollToMatrixIfNeeded(proxy: proxy)
            }
        }
        .sensoryFeedback(.selection, trigger: appState.selectedStressPatternRange)
        .onChange(of: appState.selectedDayKey) { _, _ in
            selectedHour = nil
        }
        .task(id: appState.reloadKey) {
            await appState.ensureHistoryLoaded(days: 30)
        }
        .sheet(isPresented: $isScaleGuidePresented) {
            StressScaleGuideSheet(activeMood: hero?.classification.mood)
                .vitalAppearance(appState.selectedTheme, scene: .stress(hero?.classification.mood))
        }
    }

    private func scrollToMatrixIfNeeded(proxy: ScrollViewProxy) {
        guard appState.shouldScrollStressToMatrix,
              appState.computedSummary != nil,
              !appState.historyBaselineSamples.isEmpty else {
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            withAnimation(.easeInOut(duration: 0.25)) {
                proxy.scrollTo("stress_levels_section", anchor: .top)
            }
            appState.shouldScrollStressToMatrix = false
        }
    }

    private var patternRangePicker: some View {
        PeriodPicker(
            options: StressPatternRange.allCases,
            selection: appState.selectedStressPatternRange,
            title: \.rawValue
        ) { option in
            appState.playEightBitSound(.tap)
            appState.selectedStressPatternRange = option
        }
    }

    // MARK: - Mínimo, atual e pico do dia

    private func metricTiles(
        stress: StressDayResult,
        series: StressSeriesData,
        current: StressZoneClassification?
    ) -> some View {
        // `-stressMockZone` força o Atual; os extremos acompanham para a captura manter Mínimo ≤ Atual ≤ Pico.
        let forced = appState.stressMockZoneOverride?.mockRepresentativeScore
        let forcedTime = StressAnalyticsEngine.latestMeasurement(from: stress)?.date
        let isForcedLowest = forced.map { $0 < stress.lowest ?? 100 } ?? false
        let isForcedPeak = forced.map { $0 > stress.highest ?? 0 } ?? false

        return LiveTileRow {
            metricTile(
                "Mínimo",
                score: isForcedLowest ? forced : stress.lowest,
                time: isForcedLowest ? forcedTime : series.lowestTime,
                metric: .stressDailyLowest, inputs: stress.inputsBreakdown
            )
            metricTile(
                "Atual",
                score: current?.score ?? stress.current,
                time: forcedTime,
                metric: .stressDailyAverage, inputs: stress.inputsBreakdown
            )
            metricTile(
                "Pico",
                score: isForcedPeak ? forced : stress.highest,
                time: isForcedPeak ? forcedTime : series.highestTime,
                metric: .stressDailyPeak, inputs: stress.inputsBreakdown
            )
        }
    }

    private func metricTile(
        _ title: String,
        score: Int?,
        time: Date?,
        metric: HistoryMetricKind,
        inputs: [MetricInputItem]
    ) -> some View {
        let classification = StressAnalyticsEngine.classify(score: score)
        let timeLabel = time.map(DateFormat.time.string) ?? "Sem leitura"
        return LiveTile(
            title: title,
            value: score.map(String.init) ?? "--",
            caption: timeLabel,
            symbol: "waveform.path.ecg",
            sprite: classification.map { theme.assetResolver.stressFaceAsset(for: $0.matrixLevel) },
            // A cor é a do nível, a mesma do cenário: 86 em "Atual" não pode ficar amarelo.
            tint: LiveScene.stress(classification?.mood).tint,
            progress: score.map { Double($0) / 100 }
        ) {
            appState.openHistory(for: metric, inputs: inputs)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Stress \(title)")
        .accessibilityValue("\(score.map(String.init) ?? "--"), \(classification?.mood.liveWord ?? "Sem leitura"), \(timeLabel)")
        .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
    }

    // MARK: - Curva Detalhada 24h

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
                                .foregroundStyle(theme.chartNoDataFill)
                            }

                            ForEach(series.workoutBands) { band in
                                RectangleMark(
                                    xStart: .value("Início Treino", band.startHour),
                                    xEnd: .value("Fim Treino", band.endHour),
                                    yStart: .value("YMin", 0),
                                    yEnd: .value("YMax", 100)
                                )
                                .foregroundStyle(theme.chartWorkoutBandFill)
                            }

                            if theme.mode.isIllustrated {
                                RuleMark(y: .value("Base", 0))
                                    .lineStyle(StrokeStyle(lineWidth: 1.15))
                                    .foregroundStyle(theme.controlBorder)
                            }

                            ForEach(series.segments) { segment in
                                ForEach(segment.points) { point in
                                    if !segment.isInterpolated {
                                        AreaMark(
                                            x: .value("Hora", point.hourOfDay),
                                            yStart: .value("Base", 0),
                                            yEnd: .value("Stress", point.value),
                                            series: .value("Segmento", segment.segmentID)
                                        )
                                        .interpolationMethod(theme.chartInterpolation)
                                        .foregroundStyle(theme.stressAreaGradient())
                                    }

                                    LineMark(
                                        x: .value("Hora", point.hourOfDay),
                                        y: .value("Stress", point.value),
                                        series: .value("Segmento", segment.segmentID)
                                    )
                                    .interpolationMethod(theme.chartInterpolation)
                                    .lineStyle(theme.chartLineStyle(dash: segment.isInterpolated ? Theme.Sizes.chartDashPattern : []))
                                    .foregroundStyle(
                                        segment.isInterpolated
                                            ? AnyShapeStyle(theme.mockBadgeForeground)
                                            : AnyShapeStyle(theme.stressCurveGradient())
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
                                    .foregroundStyle(theme.chartSelectionLine)

                                if let val = slot.value,
                                   let classification = StressAnalyticsEngine.classify(score: val) {
                                    PointMark(
                                        x: .value("Selecionado", centerHour),
                                        y: .value("Stress", val)
                                    )
                                    .symbol { ThemedChartMarker(color: theme.moodColor(for: classification.mood)) }
                                }
                            }
                        }
                        .chartXScale(domain: 0...24)
                        .chartYScale(domain: 0...100)
                        .chartXSelection(value: $selectedHour)
                        .chartXAxis {
                            AxisMarks(values: [0, 6, 12, 18, 24]) { value in
                                AxisGridLine(stroke: theme.chartGridStyle())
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
                                AxisGridLine(stroke: theme.chartGridStyle())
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
                        .accessibilityLabel("Curva detalhada de 24 horas de Stress")
                        .accessibilityValue("VFC (SDNN): \(stress.hrvSamplesUsedCount) amostras usadas.")
                    }

                    Text("VFC (SDNN): \(stress.hrvSamplesUsedCount) amostra(s) modulando os blocos de 30 min do dia.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                }
                .padding(.top, Theme.Spacing.xs)
            } label: {
                HStack(spacing: Theme.Spacing.xs) {
                    Label("Curva de 24h", vitalSymbol: "waveform.path.ecg")
                        .vitalFont(.sectionHeader)
                        .foregroundStyle(theme.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    Text("VFC (SDNN)")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.textSecondary)
                }
            }
            .tint(theme.accent)
        }
        .vitalCard(cornerRadius: Theme.Radius.grouped)
    }

    private func inspectionCard(for slot: StressInspectionSlot) -> some View {
        let classification = StressAnalyticsEngine.classify(score: slot.value)
        return VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            HStack(spacing: Theme.Spacing.xs) {
                Text("\(DateFormat.time.string(from: slot.startDate))–\(DateFormat.time.string(from: slot.endDate))")
                    .font(Theme.Typography.mono)
                    .foregroundStyle(theme.textSecondary)
                Spacer(minLength: Theme.Spacing.xs)
                if let classification {
                    HStack(spacing: 6) {
                        StressPixelFaceView(level: classification.matrixLevel, size: 16)
                        Text("\(classification.score)")
                            .vitalFont(.compactMetricValue)
                            .foregroundStyle(theme.moodColor(for: classification.mood))
                            .monospacedDigit()
                        ZoneLabel(
                            text: theme.stressSignatureName(for: classification.mood) ?? classification.mood.liveWord,
                            size: 10,
                            color: theme.moodColor(for: classification.mood)
                        )
                    }
                } else {
                    Text(slot.state.label)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.textSecondary)
                }
            }

            HStack(spacing: Theme.Spacing.md) {
                if let hr = slot.heartRateBpm {
                    Text("FC média: \(Int(hr.rounded())) bpm")
                        .monospacedDigit()
                }
                if let hrv = slot.hrvSdnnMs {
                    Text("VFC (SDNN): \(DecimalFormat.string(hrv, digits: 1)) ms")
                        .monospacedDigit()
                }
            }
            .font(Theme.Typography.caption)
            .foregroundStyle(theme.textSecondary)
        }
        .padding(Theme.Spacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: VitalTheme.Radii.adaptive(Theme.Radius.sm, for: theme.mode), style: .continuous))
    }
}

// MARK: - B. Matriz de Blocos de 2 Horas com as 3 Carinhas Pixeladas Interativas

struct StressPatternMatrixView: View {
    @ActiveTheme private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let pattern: StressPatternSummary

    private struct SelectedMatrixBlock: Equatable {
        let cellID: String
        let weekdayLabel: String
        let hourSlot: Int
        let level: StressMatrixLevel
        let score: Int

        var intervalLabel: String {
            let endHour = (hourSlot + 2) % 24
            return String(format: "%02d:00–%02d:00", hourSlot, endHour)
        }
    }

    @State private var selectedBlock: SelectedMatrixBlock?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            // Cabeçalho do card
            HStack(alignment: .top, spacing: Theme.Spacing.xs) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(pattern.dateRangeLabel)
                        .vitalFont(.sectionHeader)
                        .foregroundStyle(theme.textPrimary)
                        .monospacedDigit()
                    Text("Blocos de 2 horas • \(pattern.range.rawValue)")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                }
                Spacer(minLength: Theme.Spacing.xs)
                if selectedBlock == nil {
                    Text("Toque p/ detalhes")
                        .vitalFont(.microLabel)
                        .foregroundStyle(theme.textSecondary.opacity(0.75))
                }
            }

            // Barrinha compacta de detalhe do bloco selecionado
            if let block = selectedBlock {
                selectedBlockBanner(block)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            // Cabeçalho tabular de horas (00 02 04 ... 22)
            HStack(spacing: 2) {
                Color.clear
                    .frame(width: 30, height: 1)

                ForEach(StressAnalyticsEngine.twoHourSlots, id: \.self) { hour in
                    Text(String(format: "%02d", hour))
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(theme.textSecondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 2)

            // Grade 7x12 com as 3 carinhas pixeladas
            VStack(spacing: 10) {
                ForEach(pattern.rows) { row in
                    HStack(spacing: 2) {
                        Text(row.weekdayLabel)
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(theme.textSecondary)
                            .frame(width: 30, alignment: .leading)
                            .lineLimit(1)

                        ZStack {
                            Rectangle()
                                .fill(theme.matrixConnectorLine)
                                .frame(height: 1)

                            HStack(spacing: 2) {
                                ForEach(row.cells) { cell in
                                    matrixCellView(row: row, cell: cell)
                                        .frame(maxWidth: .infinity)
                                }
                            }
                        }
                    }
                }
            }

            // Legenda das 3 carinhas
            VitalHairlineDivider()
                .padding(.top, 4)

            HStack(spacing: Theme.Spacing.xs) {
                ForEach(StressMatrixLevel.allCases) { level in
                    HStack(spacing: 4) {
                        StressPixelFaceView(level: level, size: 18)
                        ZoneLabel(text: theme.stressLevelName(for: level), size: 9.5, color: theme.textPrimary)
                    }
                    if level != StressMatrixLevel.allCases.last {
                        Spacer(minLength: 0)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 4)
            .padding(.top, 2)
        }
        .vitalCard(cornerRadius: Theme.Radius.grouped)
        .sensoryFeedback(.impact(weight: .light), trigger: selectedBlock?.cellID)
        .onChange(of: pattern.dateRangeLabel) { _, _ in
            selectedBlock = nil
        }
        .onChange(of: pattern.range) { _, _ in
            selectedBlock = nil
        }
    }

    private func selectedBlockBanner(_ block: SelectedMatrixBlock) -> some View {
        let color = theme.matrixColor(for: block.level)
        return HStack(spacing: Theme.Spacing.xs) {
            StressPixelFaceView(level: block.level, size: 20)

            Text("\(block.weekdayLabel) • \(block.intervalLabel) • \(block.score)")
                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                .foregroundStyle(theme.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Spacer(minLength: 4)

            ZoneLabel(text: theme.stressLevelName(for: block.level), size: 10, color: color)

            Button {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                    selectedBlock = nil
                }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(theme.textSecondary.opacity(0.75))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Fechar detalhe do bloco")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            color.opacity(theme.mode == .light ? 0.11 : 0.14),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(color.opacity(0.35), lineWidth: 0.75)
        )
    }

    @ViewBuilder
    private func matrixCellView(row: StressMatrixRow, cell: StressMatrixCell) -> some View {
        switch cell.state {
        case .measured(let level, let avgScore):
            let isSelected = (selectedBlock?.cellID == cell.id)
            let color = theme.matrixColor(for: level)
            Button {
                let target = SelectedMatrixBlock(
                    cellID: cell.id,
                    weekdayLabel: row.weekdayLabel,
                    hourSlot: cell.hourSlot,
                    level: level,
                    score: avgScore
                )
                withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.8)) {
                    selectedBlock = isSelected ? nil : target
                }
            } label: {
                ZStack {
                    if isSelected {
                        Circle()
                            .fill(color.opacity(0.24))
                            .frame(width: 24, height: 24)
                            .overlay(
                                Circle()
                                    .strokeBorder(color, lineWidth: 1.5)
                            )
                    }
                    StressPixelFaceView(level: level, size: 17)
                        .scaleEffect(isSelected ? 1.14 : 1.0)
                }
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(row.weekdayLabel), \(String(format: "%02d", cell.hourSlot)) horas")
            .accessibilityValue("Nível \(theme.stressLevelName(for: level)), média \(avgScore)")

        case .empty:
            Circle()
                .fill(theme.matrixEmptyDot.opacity(0.65))
                .frame(width: 3, height: 3)
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)

        case .future:
            Circle()
                .stroke(theme.matrixFutureRing.opacity(0.65), lineWidth: 1.25)
                .frame(width: 8.5, height: 8.5)
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - C. Distribuição dos períodos por nível

struct StressWeekView<Picker: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ActiveTheme private var theme

    let pattern: StressPatternSummary
    @ViewBuilder var picker: () -> Picker

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            LiveSectionTitle(text: pattern.range == .days7 ? "Sua semana" : "Suas 4 semanas") {
                Text(Self.periodsText(pattern.totalMeasuredPeriods))
                    .liveLabel(14)
                    .foregroundStyle(theme.textSecondary)
                    .monospacedDigit()
            }

            picker()

            Group {
                levelBar
                let layout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.sm))
                    : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Spacing.xs))
                layout {
                    ForEach(pattern.levelCounts) { item in
                        levelColumn(item)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Distribuição de períodos de estresse por nível")
            .accessibilityValue(
                pattern.levelCounts
                    .map { "\(theme.stressLevelName(for: $0.level)): \(Int($0.percentage.rounded()))%, \(Self.periodsText($0.periodCount))" }
                    .joined(separator: "; ")
            )
        }
        .vitalCard(cornerRadius: Theme.Radius.grouped)
    }

    private static func periodsText(_ count: Int) -> String { "\(count) \(count == 1 ? "período" : "períodos")" }

    private var levelBar: some View {
        let measured = pattern.levelCounts.filter { $0.periodCount > 0 }
        let gap: CGFloat = 4
        return GeometryReader { geo in
            let usable = geo.size.width - gap * CGFloat(max(measured.count - 1, 0))
            if measured.isEmpty {
                theme.pillShape.fill(theme.ringTrack)
            } else {
                HStack(spacing: gap) {
                    ForEach(measured) { item in
                        theme.pillShape
                            .fill(theme.matrixColor(for: item.level))
                            .frame(width: max(8, usable * item.percentage / 100))
                    }
                }
            }
        }
        .frame(height: 22)
        .clipped()
    }

    private func levelColumn(_ item: StressLevelCount) -> some View {
        HStack(spacing: Theme.Spacing.xs) {
            StressPixelFaceView(level: item.level, size: 36)
            VStack(alignment: .leading, spacing: 0) {
                theme.liveValue("\(Int(item.percentage.rounded()))%", size: 20)
                    .liveDisplay(20)
                    .foregroundStyle(theme.matrixColor(for: item.level))
                    .monospacedDigit()
                // Duas linhas: "Onda perfeita" e "Caldo gigante" não cabem em uma.
                Text(theme.stressLevelName(for: item.level))
                    .liveLabel(12)
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(Self.periodsText(item.periodCount))
                    .liveLabel(12, weight: .semibold)
                    .foregroundStyle(theme.textSecondary)
                    .monospacedDigit()
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - D. Insight de Horários Mais Estressantes

struct MostStressfulHoursView: View {
    @ActiveTheme private var theme
    let pattern: StressPatternSummary

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Label("Horários mais estressantes", vitalSymbol: "scalemass.fill")
                .font(Theme.Typography.captionBold)
                .foregroundStyle(theme.textSecondary)

            if !pattern.mostStressfulHoursFormatted.isEmpty {
                Text(pattern.mostStressfulHoursFormatted)
                    .vitalFont(.sectionTitle)
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()
            } else {
                Text("Sem pico recorrente")
                    .vitalFont(.sectionHeader)
                    .foregroundStyle(theme.textPrimary)
            }

            Text(pattern.insightMessage)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .vitalCard(cornerRadius: Theme.Radius.grouped)
        .accessibilityElement(children: .combine)
    }
}
