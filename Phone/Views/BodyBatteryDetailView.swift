import Charts
import SwiftUI

/// Tela de Detalhe da Bateria Corporal aberta ao tocar no anel de Bateria na `Home`.
/// Curva de 24 h com faixas de sono, treino e cochilo; confiança e fatores; e a Timeline do dia.
struct BodyBatteryDetailView: View {
    @Bindable var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedHour: Double?
    @State private var isFullTimelineExpanded: Bool = false
    @State private var expandedEventID: String?
    @State private var showCalculationDetails: Bool = false
    @State private var presentedWorkout: RawWorkoutSummary?

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    if let summary = appState.computedSummary, let raw = appState.rawMetrics, let series = appState.timelineSeries {
                        if !appState.currentDayHasBiometricData {
                            VitalEmptyStateView(
                                icon: "bolt.slash.fill",
                                title: "Sem dados de Bateria em \(appState.formattedSelectedDate)",
                                message: "A curva de 24 horas da Bateria Corporal precisa de registros de sono, frequência cardíaca ou atividade física neste dia."
                            )
                        } else {
                            energyChartCard(battery: summary.bodyBattery, series: series)
                            BatteryFactorsCard(battery: summary.bodyBattery)
                            timelineEventsSection(summary: summary, raw: raw)

                            if isFullTimelineExpanded {
                                calculationSection(summary.bodyBattery)
                                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                            }
                        }
                    } else {
                        LoadingStateView(
                            message: "Calculando curva de energia…",
                            cardCount: 2
                        )
                    }
                }
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.top, Theme.Spacing.xs)
                .padding(.bottom, Theme.Spacing.xl)
            }
            .background { VitalScreenBackground() }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 1) {
                        Text(appState.formattedFullLongDate)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                        Text("Bateria Corporal")
                            .font(Theme.Typography.subheadline)
                            .fontWeight(.bold)
                            .foregroundStyle(theme.textPrimary)
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    SheetCloseButton { dismiss() }
                }
            }
            .sheet(item: $presentedWorkout) { workout in
                WorkoutDetailView(appState: appState, workout: workout)
                    .vitalAppearance(appState.selectedTheme)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
    }

    // MARK: - 1. Card Gráfico NÍVEL DE ENERGIA

    private func energyChartCard(battery: BodyBatteryResult, series: TimelineSeriesData) -> some View {
        let inspectedPoint = selectedHour.flatMap { series.nearestPoint(toHour: $0) }

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .top, spacing: Theme.Spacing.sm) {
                VStack(alignment: .leading, spacing: 5) {
                    SignatureBadge(topic: .energy, accent: theme.accent)
                    Text("Nível de energia")
                        .vitalFont(.sectionHeader)
                        .foregroundStyle(theme.textPrimary)
                }

                Spacer(minLength: Theme.Spacing.xs)

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(battery.left)%")
                        .vitalFont(.metricHero)
                        .foregroundStyle(theme.batteryColor(for: battery.left))
                        .monospacedDigit()
                        .contentTransition(.numericText())

                    HStack(spacing: Theme.Spacing.xs) {
                        Text("+\(battery.charged)")
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(theme.chargeStripActive)
                            .monospacedDigit()
                        Text("−\(battery.drained)")
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(theme.chartWorkoutBar)
                            .monospacedDigit()
                    }
                }
            }

            if let pt = inspectedPoint {
                inspectionPill(for: pt)
            }

            if series.points.isEmpty {
                emptyChartPlaceholder
            } else {
                VStack(spacing: 4) {
                    energyLevelMainChart(series: series, inspectedPoint: inspectedPoint)
                    rechargeBottomStrip(series: series)
                }
            }

            chartLegend(series: series)
        }
        .vitalCard(cornerRadius: Theme.Radius.grouped)
    }

    private func energyLevelMainChart(
        series: TimelineSeriesData,
        inspectedPoint: TimelineChartPoint?
    ) -> some View {
        let currentPoint = series.points.last(where: { !$0.isGap }) ?? series.points.last

        return Chart {
            if let sleep = series.sleepWindowHours {
                episodeMarks(
                    from: sleep.lowerBound,
                    to: sleep.upperBound,
                    symbol: "moon.stars.fill",
                    pixelAsset: .iconSleep,
                    band: theme.chartSleepBandFill,
                    bar: theme.chartSleepBar
                )
            }

            ForEach(series.workoutIntervals) { workout in
                episodeMarks(
                    from: workout.startHour,
                    to: workout.endHour,
                    symbol: workout.symbolName,
                    pixelAsset: PixelAsset.forSymbol(workout.symbolName) ?? .iconSteps,
                    band: theme.chartWorkoutBandFill,
                    bar: theme.chartWorkoutBar
                )
            }

            ForEach(series.napIntervals) { nap in
                episodeMarks(
                    from: nap.startHour,
                    to: nap.endHour,
                    symbol: "moon.fill",
                    pixelAsset: .iconSleep,
                    band: theme.chartNapBandFill,
                    bar: theme.chartNapBar
                )
            }

            if theme.mode.isIllustrated {
                RuleMark(y: .value("Base", 0))
                    .lineStyle(StrokeStyle(lineWidth: 1.15))
                    .foregroundStyle(theme.controlBorder)
            }

            ForEach(series.curveSegments) { segment in
                ForEach(segment.points) { point in
                    if !segment.isGap {
                        AreaMark(
                            x: .value("Hora", point.hourOfDay),
                            yStart: .value("Base", 0),
                            yEnd: .value("Energia", point.batteryValue),
                            series: .value("SegArea", segment.id)
                        )
                        .interpolationMethod(theme.chartInterpolation)
                        .foregroundStyle(
                            LinearGradient(
                                stops: areaGradientStops,
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                        LineMark(
                            x: .value("Hora", point.hourOfDay),
                            y: .value("Energia", point.batteryValue),
                            series: .value("SegLine", segment.id)
                        )
                        .interpolationMethod(theme.chartInterpolation)
                        .lineStyle(theme.chartLineStyle(width: 2.75))
                        .foregroundStyle(curveStroke(for: segment))
                    } else {
                        LineMark(
                            x: .value("Hora", point.hourOfDay),
                            y: .value("Energia", point.batteryValue),
                            series: .value("SegGap", segment.id)
                        )
                        .interpolationMethod(theme.isEightBit ? .stepCenter : .linear)
                        .lineStyle(theme.chartLineStyle(width: 1.8, dash: [4, 4]))
                        .foregroundStyle(theme.chartCurveLime.opacity(0.45))
                    }
                }
            }

            if let current = currentPoint {
                PointMark(
                    x: .value("Atual", current.hourOfDay),
                    y: .value("Energia", current.batteryValue)
                )
                .symbol { ThemedChartMarker(color: theme.chartCurveLime, size: 11, glows: true) }
            }

            if let pt = inspectedPoint {
                RuleMark(x: .value("Inspecionar", pt.hourOfDay))
                    .lineStyle(StrokeStyle(lineWidth: 1.25, dash: [3, 3]))
                    .foregroundStyle(theme.chartSelectionLine)

                PointMark(
                    x: .value("Inspecionar", pt.hourOfDay),
                    y: .value("Energia", pt.batteryValue)
                )
                .symbol { ThemedChartMarker(color: theme.batteryColor(for: pt.batteryValue)) }
            }
        }
        .chartXScale(domain: 0...24)
        .chartYScale(domain: 0...115)
        .chartXSelection(value: $selectedHour)
        .chartXAxis {
            AxisMarks(values: [0, 6, 12, 18, 24]) { value in
                if let hour = value.as(Int.self) {
                    AxisValueLabel {
                        Text(String(format: "%02d:00", hour))
                            .vitalFont(.microLabel)
                            .foregroundStyle(theme.chartAxisLabel)
                            .monospacedDigit()
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: [0, 25, 50, 75, 100]) { value in
                AxisGridLine(stroke: theme.chartGridStyle(dash: [3, 4]))
                .foregroundStyle(theme.chartGridLine)
                if let level = value.as(Int.self) {
                    AxisValueLabel {
                        Text("\(level)")
                            .vitalFont(.microLabel)
                            .foregroundStyle(theme.chartAxisLabel)
                            .monospacedDigit()
                            .frame(width: 24, alignment: .trailing)
                    }
                }
            }
        }
        .frame(height: 236)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Gráfico Nível de Energia de 24 horas")
        .accessibilityValue(chartAccessibilitySummary(series))
    }

    /// Faixa vertical do episódio, tarja no topo e ícone acima dela.
    @ChartContentBuilder
    private func episodeMarks(
        from start: Double,
        to end: Double,
        symbol: String,
        pixelAsset: PixelAsset,
        band: Color,
        bar: Color
    ) -> some ChartContent {
        // Um cochilo de 20 min ocuparia ~4 pt; o mínimo mantém a faixa visível.
        let visibleEnd = max(end, start + 0.35)
        RectangleMark(
            xStart: .value("Início", start),
            xEnd: .value("Fim", visibleEnd),
            yStart: .value("Base", 0),
            yEnd: .value("Topo", 100)
        )
        .foregroundStyle(band)

        RectangleMark(
            xStart: .value("Início", start),
            xEnd: .value("Fim", visibleEnd),
            yStart: .value("Tarja Base", 97),
            yEnd: .value("Tarja Topo", 100)
        )
        .foregroundStyle(bar)
        .cornerRadius(theme.isEightBit ? 0 : 2)

        PointMark(
            x: .value("Meio", (start + end) / 2.0),
            y: .value("Ícone", 107)
        )
        .symbol {
            ThemedIcon(sfSymbol: symbol, pixelAsset: pixelAsset, size: 13, sfSize: 11, weight: .semibold)
                .foregroundStyle(bar)
        }
    }

    private func chartAccessibilitySummary(_ series: TimelineSeriesData) -> String {
        guard let peak = series.peakValue, let trough = series.troughValue else { return "Sem registros" }
        let peakTime = series.peakTime.map { " às \(DateFormat.time.string(from: $0))" } ?? ""
        let troughTime = series.troughTime.map { " às \(DateFormat.time.string(from: $0))" } ?? ""
        return "Máximo \(peak)%\(peakTime), mínimo \(trough)%\(troughTime)"
    }

    /// Faixa de recarga alinhada ao eixo de 24 h: sono, repouso e cochilo.
    private func rechargeBottomStrip(series: TimelineSeriesData) -> some View {
        Chart {
            // Trilha fina horizontal contínua (0h–24h)
            RectangleMark(
                xStart: .value("Início", 0.0),
                xEnd: .value("Fim", 24.0),
                yStart: .value("Min", 0.34),
                yEnd: .value("Max", 0.66)
            )
            .foregroundStyle(theme.chargeStripTrack)
            .cornerRadius(theme.isEightBit ? 0 : 3)

            // Segmentos verdes brilhantes + raio ⚡ exatamente sob os períodos de recarga
            ForEach(series.chargingIntervals) { band in
                let safeEnd = max(band.endHour, band.startHour + 0.35)
                let mid = (band.startHour + safeEnd) / 2.0

                RectangleMark(
                    xStart: .value("Recarga Início", band.startHour),
                    xEnd: .value("Recarga Fim", safeEnd),
                    yStart: .value("Min", 0.24),
                    yEnd: .value("Max", 0.76)
                )
                .foregroundStyle(theme.chargeStripActive)
                .cornerRadius(theme.isEightBit ? 0 : 4)

                PointMark(
                    x: .value("Raio", mid),
                    y: .value("Centro", 0.5)
                )
                .symbol {
                    ZStack {
                        theme.pillShape
                            .fill(theme.surface)
                            .frame(width: 15, height: 15)
                            .overlay(
                                theme.pillShape
                                    .strokeBorder(theme.isEightBit ? theme.pixelOuterBorder : .clear, lineWidth: theme.isEightBit ? 1 : 0)
                            )
                        ThemedIcon(sfSymbol: "bolt.fill", pixelAsset: .iconBattery, size: 11, sfSize: 9, weight: .bold)
                            .foregroundStyle(theme.chargeStripActive)
                    }
                }
            }
        }
        .chartXScale(domain: 0...24)
        .chartYScale(domain: 0...1)
        .chartXAxis(.hidden)
        .chartYAxis {
            // Espaçador invisível à direita para manter alinhamento exato com o eixo Y (0–100) do gráfico acima
            AxisMarks(position: .trailing, values: [0.5]) { _ in
                AxisValueLabel {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(theme.chargeStripActive)
                        .frame(width: 24, alignment: .trailing)
                }
            }
        }
        .frame(height: 22)
        .accessibilityLabel("Faixa de períodos de recarga da Bateria Corporal")
    }

    private func inspectionPill(for point: TimelineChartPoint) -> some View {
        HStack(spacing: Theme.Spacing.sm) {
            Text(DateFormat.time.string(from: point.date))
                .font(Theme.Typography.mono)
                .foregroundStyle(theme.textSecondary)

            Text(point.phase.label)
                .font(Theme.Typography.captionBold)
                .foregroundStyle(theme.textPrimary)

            Spacer(minLength: Theme.Spacing.xs)

            Text("\(point.batteryValue)%")
                .font(Theme.Typography.subheadline)
                .fontWeight(.bold)
                .foregroundStyle(theme.batteryColor(for: point.batteryValue))
                .monospacedDigit()
        }
        .padding(.horizontal, Theme.Spacing.sm)
        .padding(.vertical, Theme.Spacing.xs)
        .background(theme.surfaceElevated, in: theme.pillShape)
    }

    private func chartLegend(series: TimelineSeriesData) -> some View {
        FlowLayout(horizontalSpacing: Theme.Spacing.sm, verticalSpacing: 6) {
            if series.sleepWindowHours != nil {
                legendBadge(icon: "moon.stars.fill", pixelAsset: .iconSleep, label: "Sono", color: theme.chartSleepBar)
            }
            if !series.workoutIntervals.isEmpty {
                legendBadge(icon: "figure.run", pixelAsset: .iconSteps, label: "Treino", color: theme.chartWorkoutBar)
            }
            if !series.napIntervals.isEmpty {
                legendBadge(icon: "moon.fill", pixelAsset: .iconSleep, label: "Cochilo", color: theme.chartNapBar)
            }
            legendBadge(icon: "bolt.fill", pixelAsset: .iconBattery, label: "Recarga", color: theme.chargeStripActive)
        }
        .padding(.top, 2)
        .accessibilityHidden(true)
    }

    private func legendBadge(icon: String, pixelAsset: PixelAsset, label: String, color: Color) -> some View {
        HStack(spacing: 4) {
            ThemedIcon(sfSymbol: icon, pixelAsset: pixelAsset, size: 13, sfSize: 10, weight: .semibold)
                .foregroundStyle(color)
            Text(label)
                .vitalFont(.microLabel)
                .foregroundStyle(theme.textSecondary)
                .lineLimit(1)
        }
    }

    private var emptyChartPlaceholder: some View {
        VStack(spacing: Theme.Spacing.xs) {
            Image(systemName: "chart.xyaxis.line")
                .font(Theme.Typography.title)
                .foregroundStyle(theme.textSecondary)
            Text("Sem registros suficientes para traçar a curva de energia.")
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 160)
        .background(theme.surfaceElevated, in: RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous))
    }

    // MARK: - 2. Card Timeline de Eventos do Dia

    private func timelineEventsSection(summary: ComputedDaySummary, raw: RawDayMetrics) -> some View {
        let allEvents = summary.timelineEvents
        let visibleEvents = isFullTimelineExpanded ? allEvents : Array(allEvents.prefix(5))
        let countText = "\(allEvents.count) \(allEvents.count == 1 ? "evento" : "eventos")"

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text("Timeline")
                    .vitalFont(.sectionTitle)
                    .foregroundStyle(theme.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                Text(countText)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary)
                    .monospacedDigit()
            }

            if allEvents.isEmpty {
                Text("Nenhum episódio de sono, treino ou cochilo registrado em \(appState.formattedSelectedDate).")
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textSecondary)
                    .vitalCard(cornerRadius: Theme.Radius.grouped)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(visibleEvents.enumerated()), id: \.element.id) { index, event in
                        timelineEventRow(event, raw: raw)
                        if index < visibleEvents.count - 1 {
                            VitalHairlineDivider(leadingInset: 64)
                        }
                    }

                    // Botão inferior em pílula macia "Ver timeline completa"
                    VitalHairlineDivider()

                    Button {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.85)) {
                            isFullTimelineExpanded.toggle()
                        }
                    } label: {
                        HStack(spacing: Theme.Spacing.xs) {
                            Text(isFullTimelineExpanded ? "Recolher detalhes" : "Ver timeline completa")
                                .font(Theme.Typography.subheadline)
                                .fontWeight(.semibold)
                                .foregroundStyle(theme.textPrimary)
                            Image(systemName: isFullTimelineExpanded ? "chevron.up" : "chevron.down")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(theme.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(theme.surfaceElevated, in: theme.pillShape)
                        .padding(.horizontal, Theme.Spacing.md)
                        .padding(.vertical, Theme.Spacing.sm)
                    }
                    .buttonStyle(.plain)
                }
                .vitalGroupedContainer()
            }
        }
    }

    private func timelineEventRow(_ event: DailyTimelineEvent, raw: RawDayMetrics) -> some View {
        let accent = eventAccentColor(for: event.kind)
        let isExpanded = expandedEventID == event.id
        let matchedWorkout = event.workoutID.flatMap { id in
            raw.workouts.first(where: { $0.id == id })
        }

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                if let workout = matchedWorkout {
                    presentedWorkout = workout
                } else {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.86)) {
                        expandedEventID = isExpanded ? nil : event.id
                    }
                }
            } label: {
                HStack(alignment: .center, spacing: Theme.Spacing.sm) {
                    // Círculo pastel à esquerda com ícone colorido
                    ZStack {
                        theme.pillShape
                            .fill(accent.opacity(theme.mode == .light ? 0.14 : 0.22))
                        ThemedIcon(
                            sfSymbol: event.symbolName,
                            pixelAsset: PixelAsset.forSymbol(event.symbolName) ?? .iconBattery,
                            size: 22,
                            sfSize: 16,
                            weight: .semibold
                        )
                        .foregroundStyle(accent)
                    }
                    .frame(width: 42, height: 42)

                    // Centro: horário em cinza, título em negrito, métricas inline
                    VStack(alignment: .leading, spacing: 3) {
                        Text(DateFormat.time.string(from: event.displayTimeDate))
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                            .monospacedDigit()

                        Text(event.title)
                            .font(Theme.Typography.headline)
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(1)

                        HStack(spacing: 8) {
                            inlineMetricChip(icon: "clock", text: event.formattedDuration)

                            if let pct = event.scoreOrStrainPercent {
                                let icon = event.kind == .workout ? "flame.fill" : "sparkles"
                                inlineMetricChip(icon: icon, text: "\(pct)%")
                            }

                            if let kcal = event.activeCaloriesKcal, kcal > 0 {
                                inlineMetricChip(icon: "bolt.fill", text: "\(kcal) kcal")
                            }

                            batteryDeltaBadge(delta: event.batteryDelta)
                        }
                    }

                    Spacer(minLength: Theme.Spacing.xs)

                    Image(systemName: matchedWorkout != nil ? "arrow.right" : (isExpanded ? "chevron.up" : "arrow.right"))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(theme.textSecondary.opacity(0.8))
                }
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Intervalo: \(DateFormat.time.string(from: event.startDate)) – \(DateFormat.time.string(from: event.endDate)) (\(event.formattedDuration))")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                        .monospacedDigit()
                    if let detail = event.detailSubtitle, !detail.isEmpty {
                        Text(detail)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textPrimary)
                    }
                }
                .padding(.leading, 70)
                .padding(.trailing, Theme.Spacing.md)
                .padding(.bottom, 12)
                .transition(.opacity)
            }
        }
    }

    private func inlineMetricChip(icon: String, text: String) -> some View {
        HStack(spacing: 3) {
            ThemedIcon(
                sfSymbol: icon,
                pixelAsset: PixelAsset.forSymbol(icon) ?? .iconTimer,
                size: 12,
                sfSize: 10,
                weight: .semibold
            )
            .foregroundStyle(theme.textSecondary)
            Text(text)
                .vitalFont(.microLabel)
                .foregroundStyle(theme.textSecondary)
                .monospacedDigit()
                .lineLimit(1)
        }
    }

    private func batteryDeltaBadge(delta: Int) -> some View {
        let isPositive = delta >= 0
        let tint = isPositive ? theme.chargeStripActive : theme.chartWorkoutBar
        return Text(isPositive ? "+\(delta)" : "−\(abs(delta))")
            .vitalFont(.badge)
            .foregroundStyle(tint)
            .monospacedDigit()
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(
                tint.opacity(0.15),
                in: theme.pillShape
            )
    }

    private func eventAccentColor(for kind: DailyTimelineEventKind) -> Color {
        switch kind {
        case .primarySleep: return theme.chartSleepBar
        case .workout: return theme.chartWorkoutBar
        case .nap: return theme.chartNapBar
        }
    }

    // MARK: - 3. Entradas do cálculo (quando expandido)

    private func calculationSection(_ battery: BodyBatteryResult) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            DisclosureGroup(isExpanded: $showCalculationDetails) {
                VStack(spacing: 0) {
                    ForEach(Array(battery.inputsBreakdown.enumerated()), id: \.element.id) { idx, item in
                        if idx == 0 { VitalHairlineDivider() }
                        HStack {
                            Text(item.label)
                                .font(Theme.Typography.caption)
                                .foregroundStyle(theme.textSecondary)
                            Spacer()
                            Text(item.value)
                                .font(Theme.Typography.captionBold)
                                .foregroundStyle(theme.textPrimary)
                                .monospacedDigit()
                        }
                        .padding(.vertical, 7)
                        if idx < battery.inputsBreakdown.count - 1 { VitalHairlineDivider() }
                    }
                }
                .padding(.top, Theme.Spacing.xs)
            } label: {
                Text("Detalhes do cálculo (Stock-and-Flow 5m)")
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textPrimary)
            }
            .tint(theme.textSecondary)
            .vitalCard(cornerRadius: Theme.Radius.grouped)

            Text("O VitalPulse não é um dispositivo médico e não substitui orientação profissional.")
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
                .padding(.horizontal, Theme.Spacing.xs)
        }
    }

    // MARK: - Helpers

    /// Degradê da área sob a curva: latão no Solarpunk, ouro no Art Déco, turquesa → pôr do sol no Califórnia Surf.
    private var areaGradientStops: [Gradient.Stop] {
        if theme.isSolarpunk {
            return [
                .init(color: theme.solarpunkChlorophyll.opacity(0.36), location: 0.0),
                .init(color: theme.solarpunkDew.opacity(0.16), location: 0.58),
                .init(color: theme.solarpunkDew.opacity(0.02), location: 1.0)
            ]
        }
        if theme.isArtDeco {
            return [
                .init(color: theme.artDecoEmerald.opacity(0.34), location: 0.0),
                .init(color: theme.artDecoGold.opacity(0.16), location: 0.58),
                .init(color: theme.artDecoGold.opacity(0.02), location: 1.0)
            ]
        }
        if theme.isCaliforniaSurf {
            return [
                .init(color: theme.californiaSurfTurquoise.opacity(0.34), location: 0.0),
                .init(color: theme.californiaSurfMustard.opacity(0.14), location: 0.58),
                .init(color: theme.californiaSurfOrange.opacity(0.03), location: 1.0)
            ]
        }
        return [
            .init(color: theme.chartCurveLime.opacity(0.32), location: 0.0),
            .init(color: theme.chartCurveLime.opacity(0.12), location: 0.60),
            .init(color: theme.chartCurveAmber.opacity(0.02), location: 1.0)
        ]
    }

    private func curveStroke(for segment: TimelineCurveSegment) -> LinearGradient {
        let bottomColor = BatteryLevelBand(level: segment.minLevel) == .low ? theme.chartCurveAmber : theme.batteryRingEnd
        return LinearGradient(
            stops: [
                .init(color: theme.chartCurveLime, location: 0.0),
                .init(color: theme.chartCurveLime, location: 0.55),
                .init(color: bottomColor, location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}
