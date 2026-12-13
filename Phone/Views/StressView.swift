import Charts
import SwiftUI

/// Aba `Stress` — Reformulação Editorial Premium + Pixel Art 8-Bits:
/// - Atmosfera dinâmica de topo (RadialGradient + LinearGradient) tingida pela cor exata da zona atual, sem caixa pesada
/// - Palco Hero centralizado com 1 bonequinho 8-bits dinâmico (`.interpolation(.none)`), aura em 2 camadas e título 8-bits
/// - Fonte única de verdade (`StressAnalyticsEngine.classify(score:)`) unificando Hero, card `Atual`, Matriz e Donut
/// - Matriz de blocos de 2h com as 3 carinhas pixeladas interativas + legenda 8-bits
/// - Card `Distribuição de Níveis` com donut escultórico + 3 itens empilhados com carinhas, labels 8-bits e micro-barra
struct StressView: View {
    @Bindable var appState: AppState
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.vitalTheme) private var theme
    @Namespace private var rangeNamespace

    @State private var selectedHour: Double?
    @State private var showDetailed24hChart: Bool = false
    @State private var isScaleGuidePresented: Bool = false

    private var activeHeroClassification: StressZoneClassification? {
        guard let summary = appState.computedSummary else { return nil }
        let latest = StressAnalyticsEngine.latestMeasurement(from: summary.stress)
        return classifyHero(score: latest?.score ?? summary.stress.current)
    }

    /// Classificação do palco hero; `-stressMockZone` (só com `-useMockData`) força uma zona para auditoria visual.
    private func classifyHero(score: Int?) -> StressZoneClassification? {
        if let forced = appState.stressMockZoneOverride {
            return StressAnalyticsEngine.classify(score: forced.mockRepresentativeScore)
        }
        return StressAnalyticsEngine.classify(score: score)
    }

    var body: some View {
        let heroClassification = activeHeroClassification
        let ambientColor = theme.stressAmbientColor(for: heroClassification?.mood)

        ZStack(alignment: .top) {
            VitalScreenBackground()

            stressTopAtmosphere(color: ambientColor)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .animation(
                    reduceMotion ? nil : .easeInOut(duration: 0.55),
                    value: heroClassification?.mood
                )

            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                        headerSection
                        patternRangePicker

                        if let summary = appState.computedSummary, let raw = appState.rawMetrics {
                            let pattern = appState.buildStressPatternSummary()
                            let latest = StressAnalyticsEngine.latestMeasurement(from: summary.stress)
                            let currentScore = latest?.score ?? summary.stress.current
                            let currentClassification = classifyHero(score: currentScore)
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
                                // Bloco A: Palco Hero Centralizado + Barra Translúcida de 3 Métricas
                                StressHeroStageView(
                                    classification: currentClassification,
                                    latestDate: latest?.date,
                                    onOpenGuide: { isScaleGuidePresented = true }
                                )
                                .padding(.horizontal, -Theme.Spacing.md)
                                .padding(.vertical, -Theme.Spacing.xs)

                                metricsSummaryBar(
                                    stress: summary.stress,
                                    series: series24h,
                                    currentClassification: currentClassification
                                )

                                // Bloco B: Matriz de Blocos de 2 Horas com Carinhas Pixeladas
                                StressPatternMatrixView(pattern: pattern)
                                    .id("stress_matrix_section")

                                // Bloco C: Distribuição de Níveis (Donut Escultórico + 3 Carinhas + Labels 8-Bits)
                                StressLevelsDonutView(
                                    levelCounts: pattern.levelCounts,
                                    totalMeasuredPeriods: pattern.totalMeasuredPeriods,
                                    rangeLabel: pattern.range.rawValue
                                )
                                .id("stress_levels_section")

                                // Bloco D: Insight de Horários + Curva 24h Detalhada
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
                    .padding(.horizontal, Theme.Spacing.md)
                    .padding(.top, Theme.Spacing.xs)
                    .padding(.bottom, Theme.Sizes.nativeTabScrollBottomPadding + 24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .safeAreaInset(edge: .top, spacing: 0) {
                    TopNavigationBarView(appState: appState)
                }
                .refreshable {
                    await appState.refreshCurrentTab()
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
        }
        .sensoryFeedback(.selection, trigger: appState.selectedStressPatternRange)
        .onChange(of: appState.selectedDayKey) { _, _ in
            selectedHour = nil
        }
        .task(id: appState.reloadKey) {
            await appState.ensureHistoryLoaded(days: 30)
        }
        .sheet(isPresented: $isScaleGuidePresented) {
            StressScaleGuideSheet(activeMood: heroClassification?.mood)
                .environment(\.vitalTheme, appState.themePalette)
                .preferredColorScheme(appState.selectedTheme.preferredColorScheme)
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
                proxy.scrollTo("stress_matrix_section", anchor: .top)
            }
            appState.shouldScrollStressToMatrix = false
        }
    }

    // MARK: - Atmosfera Ambiente Dinâmica de Topo

    private func stressTopAtmosphere(color: Color) -> some View {
        let topLinearOpacity: Double = switch theme.mode {
        case .light: 0.14
        case .darkGray: 0.19
        case .megaDark: 0.22
        case .eightBit: 0.12
        case .pitWall: 0.14
        case .solarpunk: 0.16
        case .artDeco: 0.15
        case .californiaSurf: 0.15
        }
        let radialCoreOpacity: Double = switch theme.mode {
        case .light: 0.20
        case .darkGray: 0.27
        case .megaDark: 0.32
        case .eightBit: 0.16
        case .pitWall: 0.20
        case .solarpunk: 0.22
        case .artDeco: 0.20
        case .californiaSurf: 0.20
        }
        let radialMidOpacity: Double = switch theme.mode {
        case .light: 0.07
        case .darkGray: 0.10
        case .megaDark: 0.13
        case .eightBit: 0.06
        case .pitWall: 0.08
        case .solarpunk: 0.09
        case .artDeco: 0.08
        case .californiaSurf: 0.08
        }

        return ZStack(alignment: .top) {
            LinearGradient(
                stops: [
                    .init(color: color.opacity(topLinearOpacity), location: 0.0),
                    .init(color: color.opacity(topLinearOpacity * 0.38), location: 0.42),
                    .init(color: theme.background.opacity(0.0), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 460)

            RadialGradient(
                stops: [
                    .init(color: color.opacity(radialCoreOpacity), location: 0.0),
                    .init(color: color.opacity(radialMidOpacity), location: 0.46),
                    .init(color: color.opacity(0.0), location: 1.0)
                ],
                center: UnitPoint(x: 0.5, y: 0.42),
                startRadius: 16,
                endRadius: 320
            )
            .frame(height: 520)
        }
    }

    // MARK: - Cabeçalho Enxuto + Seletor Segmentado Glass

    private var headerSection: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.xs) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: Theme.Spacing.xs) {
                    Text("Stress")
                        .vitalFont(.screenTitle)
                        .tracking(theme.isEightBit ? 0 : -0.5)
                        .foregroundStyle(theme.textPrimary)

                    if appState.isLoadingRawMetrics || appState.isLoadingHistory {
                        if theme.isEightBit {
                            PixelSpriteView(.stateLoading, size: 22)
                                .accessibilityLabel("Atualizando padrões de estresse")
                        } else {
                            ProgressView()
                                .tint(theme.accent)
                                .scaleEffect(0.82)
                                .accessibilityLabel("Atualizando padrões de estresse")
                        }
                    }
                }
                Text("Ritmo autonômico • \(appState.formattedSelectedDate)")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
            }

            Spacer(minLength: Theme.Spacing.xs)

            Button {
                isScaleGuidePresented = true
            } label: {
                Image(systemName: "info")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary)
                    .frame(width: 34, height: 34)
                    .vitalGlassCircle(interactive: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Entender a escala de estresse")
            .accessibilityHint("Abre a lista dos 4 níveis de estresse e suas faixas de pontuação")
        }
    }

    private var patternRangePicker: some View {
        VitalGlassContainer {
            HStack(spacing: Theme.Spacing.xxs) {
                ForEach(StressPatternRange.allCases) { option in
                    let isSelected = (option == appState.selectedStressPatternRange)
                    Button {
                        appState.playEightBitSound(.tap)
                        withAnimation(theme.standardAnimation(reduceMotion: reduceMotion)) {
                            appState.selectedStressPatternRange = option
                        }
                    } label: {
                        Text(option.rawValue)
                            .vitalFont(.segmentedControl)
                            .foregroundStyle(
                                isSelected
                                    ? (theme.isEightBit ? theme.onAccent : theme.textPrimary)
                                    : (theme.isEightBit ? theme.textPrimary.opacity(0.86) : theme.textSecondary)
                            )
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Theme.Spacing.xs)
                            .background {
                                if isSelected {
                                    RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                                        .fill(theme.isEightBit ? theme.accent : theme.segmentedActivePillFill)
                                        .matchedGeometryEffect(id: "stressRangePill", in: rangeNamespace)
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(Theme.Spacing.xxs)
            .vitalGlassCapsule(interactive: true)
        }
    }

    // MARK: - Barra Horizontal Translúcida de 3 Métricas (`Mínimo` | `Atual` | `Pico`)

    private func metricsSummaryBar(
        stress: StressDayResult,
        series: StressSeriesData,
        currentClassification: StressZoneClassification?
    ) -> some View {
        let lowestLevel = StressAnalyticsEngine.classify(score: stress.lowest)?.matrixLevel
        let highestLevel = StressAnalyticsEngine.classify(score: stress.highest)?.matrixLevel
        let currentMood = currentClassification?.mood
        let currentColor = currentMood.map { theme.moodColor(for: $0) } ?? theme.textSecondary
        let barFill: Color = switch theme.mode {
        case .light: Color.white.opacity(0.84)
        case .darkGray: theme.surface.opacity(0.88)
        case .megaDark: theme.surface.opacity(0.92)
        case .eightBit, .pitWall, .solarpunk, .artDeco, .californiaSurf: theme.surface
        }

        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 0) {
                    minMetricColumn(stress: stress, series: series, faceLevel: lowestLevel)
                    VitalHairlineDivider()
                    currentMetricColumn(stress: stress, classification: currentClassification, color: currentColor)
                    VitalHairlineDivider()
                    peakMetricColumn(stress: stress, series: series, faceLevel: highestLevel)
                }
            } else {
                HStack(spacing: 0) {
                    minMetricColumn(stress: stress, series: series, faceLevel: lowestLevel)
                    verticalMetricDivider
                    currentMetricColumn(stress: stress, classification: currentClassification, color: currentColor)
                    verticalMetricDivider
                    peakMetricColumn(stress: stress, series: series, faceLevel: highestLevel)
                }
            }
        }
        .pixelCardStyle(
            fillColor: barFill,
            horizontalPadding: 0,
            verticalPadding: 0,
            cornerRadius: 24,
            borderLineWidth: 0.75
        )
    }

    private var verticalMetricDivider: some View {
        Rectangle()
            .fill(theme.border.opacity(0.75))
            .frame(width: 0.75)
            .padding(.vertical, 14)
            .accessibilityHidden(true)
    }

    private func minMetricColumn(
        stress: StressDayResult,
        series: StressSeriesData,
        faceLevel: StressMatrixLevel?
    ) -> some View {
        let timeLabel = series.lowestTime.map(Self.formatTime) ?? "Sem leitura"
        let valueStr = stress.lowest.map(String.init) ?? "--"
        return Button {
            appState.openHistory(for: .stressDailyLowest, inputs: stress.inputsBreakdown)
        } label: {
            VStack(spacing: 5) {
                Text("Mínimo")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary)

                Text(valueStr)
                    .vitalFont(.metricValue)
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .contentTransition(reduceMotion ? .identity : .numericText())

                HStack(spacing: 4) {
                    if let faceLevel {
                        StressPixelFaceView(level: faceLevel, size: 15)
                    }
                    Text(timeLabel)
                        .vitalFont(.microLabel)
                        .foregroundStyle(theme.textSecondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Stress Mínimo")
        .accessibilityValue("\(valueStr), \(timeLabel)")
        .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
    }

    private func currentMetricColumn(
        stress: StressDayResult,
        classification: StressZoneClassification?,
        color: Color
    ) -> some View {
        let valueStr = classification.map { String($0.score) } ?? stress.current.map(String.init) ?? "--"
        let zoneText = classification.map { theme.assetResolver.stressZoneSubtitle(for: $0.mood) } ?? "SEM LEITURA"
        return Button {
            appState.openHistory(for: .stressDailyAverage, inputs: stress.inputsBreakdown)
        } label: {
            VStack(spacing: 5) {
                Text("Atual")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary)

                Text(valueStr)
                    .vitalFont(.metricValue)
                    .foregroundStyle(color)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .contentTransition(reduceMotion ? .identity : .numericText())

                if theme.isPitWall {
                    Text(zoneText)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else if theme.isSolarpunk || theme.isCaliforniaSurf {
                    Text(zoneText)
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .tracking(0.6)
                        .foregroundStyle(color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.62)
                } else if theme.isArtDeco {
                    Text(zoneText)
                        .font(.system(size: 9.5, weight: .semibold, design: .serif))
                        .tracking(1.1)
                        .foregroundStyle(theme.artDecoGold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.62)
                } else {
                    PixelLabel(
                        text: zoneText,
                        size: 10,
                        color: color,
                        bold: !theme.isEightBit,
                        tracking: 0.7,
                        lineLimit: 1,
                        relativeTo: .caption2
                    )
                }
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .background(color.opacity(theme.mode == .light ? 0.06 : 0.09))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Stress Atual")
        .accessibilityValue("\(valueStr), \(classification?.mood.title ?? "Sem leitura")")
        .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
    }

    private func peakMetricColumn(
        stress: StressDayResult,
        series: StressSeriesData,
        faceLevel: StressMatrixLevel?
    ) -> some View {
        let timeLabel = series.highestTime.map(Self.formatTime) ?? "Sem leitura"
        let valueStr = stress.highest.map(String.init) ?? "--"
        return Button {
            appState.openHistory(for: .stressDailyPeak, inputs: stress.inputsBreakdown)
        } label: {
            VStack(spacing: 5) {
                Text("Pico")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary)

                Text(valueStr)
                    .vitalFont(.metricValue)
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .contentTransition(reduceMotion ? .identity : .numericText())

                HStack(spacing: 4) {
                    if let faceLevel {
                        StressPixelFaceView(level: faceLevel, size: 15)
                    }
                    Text(timeLabel)
                        .vitalFont(.microLabel)
                        .foregroundStyle(theme.textSecondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Stress Pico")
        .accessibilityValue("\(valueStr), \(timeLabel)")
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

                            if theme.isSolarpunk {
                                RuleMark(y: .value("BaseLatão", 0))
                                    .lineStyle(StrokeStyle(lineWidth: 1.0))
                                    .foregroundStyle(theme.solarpunkBrass.opacity(0.60))
                            } else if theme.isArtDeco {
                                RuleMark(y: .value("BaseOuro", 0))
                                    .lineStyle(StrokeStyle(lineWidth: 1.15))
                                    .foregroundStyle(theme.artDecoGold.opacity(0.80))
                            } else if theme.isCaliforniaSurf {
                                RuleMark(y: .value("BaseMostarda", 0))
                                    .lineStyle(StrokeStyle(lineWidth: 1.15))
                                    .foregroundStyle(theme.californiaSurfMustard.opacity(0.72))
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
                                        .interpolationMethod(theme.isEightBit ? .stepCenter : (theme.isPitWall ? .linear : ((theme.isSolarpunk || theme.isCaliforniaSurf) ? .catmullRom : .monotone)))
                                        .foregroundStyle(theme.stressAreaGradient())
                                    }

                                    LineMark(
                                        x: .value("Hora", point.hourOfDay),
                                        y: .value("Stress", point.value),
                                        series: .value("Segmento", segment.segmentID)
                                    )
                                    .interpolationMethod(theme.isEightBit ? .stepCenter : (theme.isPitWall ? .linear : ((theme.isSolarpunk || theme.isCaliforniaSurf) ? .catmullRom : .monotone)))
                                    .lineStyle(
                                        segment.isInterpolated
                                            ? StrokeStyle(
                                                lineWidth: Theme.Sizes.chartLineWidth,
                                                lineCap: theme.isEightBit ? .square : .round,
                                                dash: Theme.Sizes.chartDashPattern
                                            )
                                            : StrokeStyle(
                                                lineWidth: Theme.Sizes.chartLineWidth,
                                                lineCap: theme.isEightBit ? .square : .round,
                                                lineJoin: theme.isEightBit ? .miter : .round
                                            )
                                    )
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
                                    if theme.isEightBit {
                                        PointMark(
                                            x: .value("Selecionado", centerHour),
                                            y: .value("Stress", val)
                                        )
                                        .symbol {
                                            Rectangle()
                                                .fill(theme.moodColor(for: classification.mood))
                                                .frame(width: 9, height: 9)
                                                .overlay(Rectangle().strokeBorder(theme.pixelOuterBorder, lineWidth: 1.25))
                                        }
                                    } else if theme.isSolarpunk {
                                        PointMark(
                                            x: .value("Selecionado", centerHour),
                                            y: .value("Stress", val)
                                        )
                                        .symbol {
                                            Circle()
                                                .fill(
                                                    RadialGradient(
                                                        colors: [SolarpunkPaletteTokens.creamInk, theme.moodColor(for: classification.mood)],
                                                        center: UnitPoint(x: 0.35, y: 0.30),
                                                        startRadius: 0.5,
                                                        endRadius: 5.5
                                                    )
                                                )
                                                .frame(width: 10, height: 10)
                                                .overlay(Circle().strokeBorder(theme.solarpunkBrass, lineWidth: 1.25))
                                        }
                                    } else if theme.isArtDeco {
                                        PointMark(
                                            x: .value("Selecionado", centerHour),
                                            y: .value("Stress", val)
                                        )
                                        .symbol {
                                            ArtDecoDiamondShape()
                                                .fill(ArtDecoPaletteTokens.goldHighlight)
                                                .frame(width: 11, height: 11)
                                                .overlay(
                                                    ArtDecoDiamondShape()
                                                        .strokeBorder(ArtDecoPaletteTokens.obsidianInk, lineWidth: 1.25)
                                                )
                                        }
                                    } else if theme.isCaliforniaSurf {
                                        PointMark(
                                            x: .value("Selecionado", centerHour),
                                            y: .value("Stress", val)
                                        )
                                        .symbol {
                                            CaliforniaSurfSunMarker(size: 16, core: theme.moodColor(for: classification.mood))
                                        }
                                    } else {
                                        PointMark(
                                            x: .value("Selecionado", centerHour),
                                            y: .value("Stress", val)
                                        )
                                        .symbolSize(Theme.Sizes.chartPointSymbolSize)
                                        .foregroundStyle(theme.moodColor(for: classification.mood))
                                    }
                                }
                            }
                        }
                        .chartXScale(domain: 0...24)
                        .chartYScale(domain: 0...100)
                        .chartXSelection(value: $selectedHour)
                        .chartXAxis {
                            AxisMarks(values: [0, 6, 12, 18, 24]) { value in
                                AxisGridLine(
                                    stroke: StrokeStyle(
                                        lineWidth: Theme.Sizes.borderWidth,
                                        dash: theme.isEightBit ? [2, 3] : []
                                    )
                                )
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
                            AxisMarks(position: .leading, values: [0, 33, 66, 100]) { value in
                                AxisGridLine(
                                    stroke: StrokeStyle(
                                        lineWidth: Theme.Sizes.borderWidth,
                                        dash: theme.isEightBit ? [2, 3] : []
                                    )
                                )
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
                    Label("Curva 24h Detalhada (Hoje)", vitalSymbol: "waveform.path.ecg")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(theme.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    Text("VFC (SDNN)")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.textSecondary)
                }
            }
            .tint(theme.accent)
        }
        .stressElevatedCard()
    }

    private func inspectionCard(for slot: StressInspectionSlot) -> some View {
        let classification = StressAnalyticsEngine.classify(score: slot.value)
        return VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            HStack(spacing: Theme.Spacing.xs) {
                Text("\(Self.formatTime(slot.startDate))–\(Self.formatTime(slot.endDate))")
                    .font(Theme.Typography.mono)
                    .foregroundStyle(theme.textSecondary)
                Spacer(minLength: Theme.Spacing.xs)
                if let classification {
                    HStack(spacing: 6) {
                        StressPixelFaceView(level: classification.matrixLevel, size: 16)
                        Text("\(classification.score)")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.moodColor(for: classification.mood))
                            .monospacedDigit()
                        PixelLabel(
                            text: classification.mood.pixelTitle,
                            size: 10,
                            color: theme.moodColor(for: classification.mood),
                            bold: true,
                            tracking: 0.7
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
                    Text("VFC (SDNN): \(String(format: "%.1f", hrv)) ms")
                        .monospacedDigit()
                }
            }
            .font(Theme.Typography.caption)
            .foregroundStyle(theme.textSecondary)
        }
        .padding(Theme.Spacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: VitalTheme.Radii.nestedTile, style: .continuous))
    }

    private static func formatTime(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened))
    }
}

// MARK: - Modificador de Cartão Elevado Refinado (`cornerRadius: 24`, sem borda grossa)

private struct StressElevatedCardModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let padding: CGFloat

    func body(content: Content) -> some View {
        if theme.isEightBit || theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf {
            content.pixelCardStyle(
                horizontalPadding: padding,
                verticalPadding: padding,
                cornerRadius: 24
            )
        } else {
            let shadow = theme.cardShadow
            let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
            content
                .padding(padding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    shape
                        .fill(theme.surface)
                        .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
                }
                .overlay(
                    shape.strokeBorder(
                        theme.border.opacity(theme.mode == .light ? 0.65 : 0.75),
                        lineWidth: 0.75
                    )
                )
        }
    }
}

private extension View {
    func stressElevatedCard(padding: CGFloat = 16) -> some View {
        modifier(StressElevatedCardModifier(padding: padding))
    }
}

// MARK: - B. Matriz de Blocos de 2 Horas com as 3 Carinhas Pixeladas Interativas

struct StressPatternMatrixView: View {
    @Environment(\.vitalTheme) private var theme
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
                                .frame(height: VitalTheme.Layout.matrixRowConnectorHeight)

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

            // Legenda no rodapé com as 3 carinhas + labels 8-bits (`LOW` | `NORMAL` | `HIGH`)
            VitalHairlineDivider()
                .padding(.top, 4)

            HStack(spacing: Theme.Spacing.md) {
                ForEach(StressMatrixLevel.allCases) { level in
                    HStack(spacing: 6) {
                        StressPixelFaceView(level: level, size: 18)
                        if theme.isPitWall {
                            Text(theme.assetResolver.stressMatrixSubtitle(for: level))
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .tracking(0.9)
                                .foregroundStyle(theme.matrixColor(for: level))
                        } else if theme.isSolarpunk || theme.isCaliforniaSurf {
                            Text(theme.assetResolver.stressMatrixSubtitle(for: level))
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .tracking(0.8)
                                .foregroundStyle(theme.matrixColor(for: level))
                        } else if theme.isArtDeco {
                            Text(theme.assetResolver.stressMatrixSubtitle(for: level))
                                .font(.system(size: 10.2, weight: .semibold, design: .serif))
                                .tracking(1.1)
                                .foregroundStyle(theme.matrixColor(for: level))
                        } else {
                            PixelLabel(
                                text: level.pixelTitle,
                                size: 10.5,
                                color: theme.matrixColor(for: level),
                                bold: !theme.isEightBit,
                                tracking: 0.9,
                                relativeTo: .caption2
                            )
                        }
                    }
                    if level != StressMatrixLevel.allCases.last {
                        Spacer(minLength: 4)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 4)
            .padding(.top, 2)
        }
        .stressElevatedCard()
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

            PixelLabel(
                text: block.level.pixelTitle,
                size: 10,
                color: color,
                bold: true,
                tracking: 0.8,
                relativeTo: .caption2
            )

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
            .accessibilityValue("Nível \(level.title), média \(avgScore)")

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

// MARK: - C. Card `Distribuição de Níveis` (Anel Escultórico + 3 Carinhas + Labels 8-Bits)

struct StressLevelsDonutView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.vitalTheme) private var theme

    let levelCounts: [StressLevelCount]
    let totalMeasuredPeriods: Int
    var rangeLabel: String = "7 Dias"

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Text("Distribuição de Níveis")
                    .vitalFont(.sectionHeader)
                    .foregroundStyle(theme.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Text(rangeLabel)
                    .vitalFont(.badge)
                    .foregroundStyle(theme.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(
                        theme.surfaceElevated,
                        in: RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                    )
            }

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
        .stressElevatedCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Distribuição de períodos de estresse por nível")
    }

    private var donutChart: some View {
        let size: CGFloat = 152
        return ZStack {
            if totalMeasuredPeriods > 0 {
                Chart(levelCounts.filter { $0.periodCount > 0 }) { item in
                    SectorMark(
                        angle: .value("Períodos", item.periodCount),
                        innerRadius: .ratio(0.70),
                        angularInset: 3.5
                    )
                    .cornerRadius(7)
                    .foregroundStyle(theme.matrixColor(for: item.level))
                }
                .chartLegend(.hidden)
                .frame(width: size, height: size)
                .shadow(
                    color: theme.matrixNormal.opacity(theme.mode == .light ? 0.14 : 0.24),
                    radius: 12,
                    x: 0,
                    y: 2
                )
            } else {
                Circle()
                    .stroke(theme.ringTrack, lineWidth: 20)
                    .frame(width: size - 20, height: size - 20)
            }

            VStack(spacing: 2) {
                Text("\(totalMeasuredPeriods)")
                    .vitalFont(.metricHero)
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()
                Text("PERÍODOS")
                    .vitalFont(.badge)
                    .tracking(theme.isEightBit ? 0.3 : 0.9)
                    .foregroundStyle(theme.textSecondary)
            }
        }
        .frame(width: size, height: size)
    }

    private var levelCardsStack: some View {
        VStack(spacing: 8) {
            ForEach(levelCounts) { item in
                let color = theme.matrixColor(for: item.level)
                let fraction = max(0.0, min(1.0, item.percentage / 100.0))
                let pctInt = Int(item.percentage.rounded())

                VStack(alignment: .leading, spacing: 7) {
                    HStack(alignment: .center, spacing: 10) {
                        StressPixelFaceView(level: item.level, size: 26)

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                if theme.isPitWall {
                                    Text(theme.assetResolver.stressMatrixSubtitle(for: item.level))
                                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                        .tracking(0.85)
                                        .foregroundStyle(color)
                                        .lineLimit(1)
                                } else if theme.isSolarpunk || theme.isCaliforniaSurf {
                                    Text(theme.assetResolver.stressMatrixSubtitle(for: item.level))
                                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                        .tracking(0.75)
                                        .foregroundStyle(color)
                                        .lineLimit(1)
                                } else if theme.isArtDeco {
                                    Text(theme.assetResolver.stressMatrixSubtitle(for: item.level))
                                        .font(.system(size: 10.2, weight: .semibold, design: .serif))
                                        .tracking(1.0)
                                        .foregroundStyle(color)
                                        .lineLimit(1)
                                } else {
                                    PixelLabel(
                                        text: item.level.pixelTitle,
                                        size: 10.5,
                                        color: color,
                                        bold: !theme.isEightBit,
                                        tracking: 0.85,
                                        alignment: .leading,
                                        relativeTo: .caption2
                                    )
                                }
                                Spacer(minLength: 4)
                                Text("\(pctInt)%")
                                    .vitalFont(.microBold)
                                    .foregroundStyle(theme.textSecondary)
                                    .monospacedDigit()
                            }

                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text("\(item.periodCount)")
                                    .vitalFont(.compactMetricValue)
                                    .foregroundStyle(theme.textPrimary)
                                    .monospacedDigit()
                                Text(item.periodCount == 1 ? "período" : "períodos")
                                    .vitalFont(.microLabel)
                                    .foregroundStyle(theme.textSecondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                            }
                        }
                    }

                    // Micro-barra proporcional na base de cada nível (blocos HP no .eightBit / setores no .pitWall)
                    if theme.isEightBit {
                        PixelLinearHPBarView(
                            progress: fraction,
                            tint: color,
                            segmentCount: 10,
                            height: 5
                        )
                    } else if theme.isPitWall {
                        PitWallSectorProgressBarView(
                            progress: fraction,
                            tint: color,
                            sectors: 3,
                            height: 4.5
                        )
                    } else if theme.isSolarpunk {
                        SolarpunkOrganicProgressBarView(
                            progress: fraction,
                            tint: color,
                            endTint: theme.solarpunkPollen,
                            height: 4.5
                        )
                    } else if theme.isArtDeco {
                        ArtDecoSteppedProgressBarView(
                            progress: fraction,
                            tint: color,
                            endTint: theme.artDecoGold,
                            height: 4.5
                        )
                    } else if theme.isCaliforniaSurf {
                        CaliforniaSurfStripedProgressBarView(
                            progress: fraction,
                            tint: color,
                            endTint: theme.californiaSurfMustard,
                            height: 4.5
                        )
                    } else {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(theme.ringTrack.opacity(0.65))
                                Capsule()
                                    .fill(color)
                                    .frame(width: max(fraction > 0 ? 6 : 0, geo.size.width * fraction))
                            }
                        }
                        .frame(height: 4)
                    }
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    ZStack {
                        theme.surfaceElevated.opacity(theme.mode == .light ? 0.88 : (theme.isEightBit ? 1.0 : 0.82))
                        color.opacity(theme.mode == .light ? 0.05 : 0.07)
                    }
                )
                .clipShape(RoundedRectangle(cornerRadius: VitalTheme.Radii.adaptive(16, for: theme.mode), style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: VitalTheme.Radii.adaptive(16, for: theme.mode), style: .continuous)
                        .strokeBorder(
                            theme.isEightBit ? theme.pixelInnerHighlight : theme.border.opacity(0.75),
                            lineWidth: theme.isEightBit ? 1.5 : 0.75
                        )
                )
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - D. Insight de Horários Mais Estressantes

struct MostStressfulHoursView: View {
    @Environment(\.vitalTheme) private var theme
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
        .stressElevatedCard()
        .accessibilityElement(children: .combine)
    }
}
