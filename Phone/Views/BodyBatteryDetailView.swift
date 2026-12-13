import Charts
import SwiftUI

/// Tela de Detalhe da Bateria Corporal aberta ao tocar no anel de Bateria na `Home`.
/// Reúne o gráfico `NÍVEL DE ENERGIA` (bandas de Sono Principal, Treinos e Cochilos, curva suave
/// com ponto luminoso atual e barra inferior de recarga `⚡`) e o card `Timeline` de eventos do dia.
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
                    if let summary = appState.computedSummary, let raw = appState.rawMetrics {
                        if !appState.currentDayHasBiometricData {
                            VitalEmptyStateView(
                                icon: "bolt.slash.fill",
                                title: "Sem dados de Bateria em \(appState.formattedSelectedDate)",
                                message: "A curva de 24 horas da Bateria Corporal precisa de registros de sono, frequência cardíaca ou atividade física neste dia."
                            )
                        } else {
                            let series = ChartSeriesBuilder.buildTimeline(summary: summary, rawMetrics: raw)
                            energyChartCard(summary: summary, series: series)
                            timelineEventsSection(summary: summary, raw: raw)

                            if isFullTimelineExpanded {
                                contributorsAndFormulaSection(summary.bodyBattery)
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
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(theme.textPrimary)
                            .frame(width: 32, height: 32)
                            .vitalGlassCircle(interactive: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Fechar Bateria Corporal")
                }
            }
            .sheet(item: $presentedWorkout) { workout in
                WorkoutDetailView(appState: appState, workout: workout)
                    .environment(\.vitalTheme, appState.themePalette)
                    .preferredColorScheme(appState.selectedTheme.preferredColorScheme)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
    }

    // MARK: - 1. Card Gráfico NÍVEL DE ENERGIA

    private func energyChartCard(summary: ComputedDaySummary, series: TimelineSeriesData) -> some View {
        let battery = summary.bodyBattery
        let inspectedPoint = selectedHour.flatMap { series.nearestPoint(toHour: $0) }

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            // Cabeçalho editorial: data por extenso + "NÍVEL DE ENERGIA" + saldo atual
            HStack(alignment: .top, spacing: Theme.Spacing.sm) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(appState.formattedFullLongDate)
                        .font(Theme.Typography.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(theme.textPrimary)

                    HStack(spacing: 6) {
                        Text(
                            theme.isPitWall ? "ERS // NÍVEL DE ENERGIA" :
                            (theme.isSolarpunk ? "BIO-LAB • NÍVEL DE ENERGIA" :
                            (theme.isArtDeco ? "ART DÉCO • NÍVEL DE ENERGIA" :
                            (theme.isCaliforniaSurf ? "SURF REPORT • NÍVEL DE ENERGIA" : "NÍVEL DE ENERGIA")))
                        )
                            .vitalFont(.badge)
                            .tracking(theme.isEightBit ? 0.4 : (theme.isArtDeco ? 1.5 : 1.1))
                            .foregroundStyle((theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf) ? theme.accent : theme.textSecondary)
                    }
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
                        Text("-\(battery.drained)")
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
                    if theme.isPitWall {
                        HStack(spacing: 4) {
                            Text("ERS HARVEST ⚡")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .tracking(0.9)
                                .foregroundStyle(theme.chargeStripActive)
                            Spacer()
                            Text("TELEMETRY 24H")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .tracking(0.8)
                                .foregroundStyle(theme.textSecondary.opacity(0.85))
                        }
                        .padding(.top, 1)
                    }
                }
            }

            // Legenda limpa das faixas + recarga
            chartLegendRow(series: series, battery: battery)
        }
        .pixelCardStyle(
            horizontalPadding: Theme.Spacing.md,
            verticalPadding: Theme.Spacing.md,
            cornerRadius: Theme.Radius.grouped
        )
    }

    private func energyLevelMainChart(
        series: TimelineSeriesData,
        inspectedPoint: TimelineChartPoint?
    ) -> some View {
        let curveSegments = splitSegments(points: series.points)
        let currentPoint = series.points.last(where: { !$0.isGap }) ?? series.points.last

        return Chart {
            // 1. Faixa vertical do Sono Principal + barra azul no topo + ícone moon.stars.fill
            if let sleepRange = series.sleepWindowHours {
                let mid = (sleepRange.lowerBound + sleepRange.upperBound) / 2.0
                RectangleMark(
                    xStart: .value("Sono Início", sleepRange.lowerBound),
                    xEnd: .value("Sono Fim", sleepRange.upperBound),
                    yStart: .value("Base", 0),
                    yEnd: .value("Topo", 100)
                )
                .foregroundStyle(theme.chartSleepBandFill)

                RectangleMark(
                    xStart: .value("Sono Cap Início", sleepRange.lowerBound),
                    xEnd: .value("Sono Cap Fim", sleepRange.upperBound),
                    yStart: .value("Cap Base", 97),
                    yEnd: .value("Cap Topo", 100)
                )
                .foregroundStyle(theme.chartSleepBar)
                .cornerRadius(theme.isEightBit ? 0 : 2)

                PointMark(
                    x: .value("Sono Ícone", mid),
                    y: .value("Ícone Y", 107)
                )
                .symbol {
                    if theme.isPitWall {
                        Text("S1 SONO")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(theme.chartSleepBar)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(theme.surface, in: Rectangle())
                    } else {
                        ThemedIcon(sfSymbol: "moon.stars.fill", pixelAsset: .iconSleep, size: 13, sfSize: 11, weight: .semibold)
                            .foregroundStyle(theme.chartSleepBar)
                    }
                }
            }

            // 2. Faixas verticais de Treinos + barra laranja no topo + ícone do esporte
            ForEach(series.workoutIntervals) { band in
                let mid = (band.startHour + band.endHour) / 2.0
                let widthSafeEnd = max(band.endHour, band.startHour + 0.35)
                RectangleMark(
                    xStart: .value("Treino Início", band.startHour),
                    xEnd: .value("Treino Fim", widthSafeEnd),
                    yStart: .value("Base", 0),
                    yEnd: .value("Topo", 100)
                )
                .foregroundStyle(theme.chartWorkoutBandFill)

                RectangleMark(
                    xStart: .value("Treino Cap Início", band.startHour),
                    xEnd: .value("Treino Cap Fim", widthSafeEnd),
                    yStart: .value("Cap Base", 97),
                    yEnd: .value("Cap Topo", 100)
                )
                .foregroundStyle(theme.chartWorkoutBar)
                .cornerRadius(theme.isEightBit ? 0 : 2)

                PointMark(
                    x: .value("Treino Ícone", mid),
                    y: .value("Ícone Y", 107)
                )
                .symbol {
                    if theme.isPitWall {
                        Text("S2 TREINO")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(theme.chartWorkoutBar)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(theme.surface, in: Rectangle())
                    } else {
                        ThemedIcon(
                            sfSymbol: band.symbolName,
                            pixelAsset: PixelAsset.forSymbol(band.symbolName) ?? .iconSteps,
                            size: 13,
                            sfSize: 11,
                            weight: .semibold
                        )
                        .foregroundStyle(theme.chartWorkoutBar)
                    }
                }
            }

            // 3. Faixas verticais de Cochilos (Naps) + barra índigo-azul no topo + ícone moon.fill
            ForEach(series.napIntervals) { nap in
                let mid = (nap.startHour + nap.endHour) / 2.0
                let widthSafeEnd = max(nap.endHour, nap.startHour + 0.35)
                RectangleMark(
                    xStart: .value("Cochilo Início", nap.startHour),
                    xEnd: .value("Cochilo Fim", widthSafeEnd),
                    yStart: .value("Base", 0),
                    yEnd: .value("Topo", 100)
                )
                .foregroundStyle(theme.chartNapBandFill)

                RectangleMark(
                    xStart: .value("Cochilo Cap Início", nap.startHour),
                    xEnd: .value("Cochilo Cap Fim", widthSafeEnd),
                    yStart: .value("Cap Base", 97),
                    yEnd: .value("Cap Topo", 100)
                )
                .foregroundStyle(theme.chartNapBar)
                .cornerRadius(theme.isEightBit ? 0 : 2)

                PointMark(
                    x: .value("Cochilo Ícone", mid),
                    y: .value("Ícone Y", 107)
                )
                .symbol {
                    if theme.isPitWall {
                        Text("S3 COCHILO")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(theme.chartNapBar)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(theme.surface, in: Rectangle())
                    } else {
                        ThemedIcon(sfSymbol: "moon.fill", pixelAsset: .iconSleep, size: 13, sfSize: 11, weight: .semibold)
                            .foregroundStyle(theme.chartNapBar)
                    }
                }
            }

                    // Linha de base fina em latão no tema Solarpunk ou ouro champanhe no Art Déco
                    if theme.isSolarpunk {
                        RuleMark(y: .value("BaseLatão", 0))
                            .lineStyle(StrokeStyle(lineWidth: 1.1))
                            .foregroundStyle(theme.solarpunkBrass.opacity(0.65))
                    } else if theme.isArtDeco {
                        RuleMark(y: .value("BaseOuro", 0))
                            .lineStyle(StrokeStyle(lineWidth: 1.2))
                            .foregroundStyle(theme.artDecoGold.opacity(0.85))
                    } else if theme.isCaliforniaSurf {
                        RuleMark(y: .value("BaseMostarda", 0))
                            .lineStyle(StrokeStyle(lineWidth: 1.2))
                            .foregroundStyle(theme.californiaSurfMustard.opacity(0.75))
                    }

            // 4. Área suave em gradiente + curva lime → âmbar (ou .stepCenter no .eightBit / .catmullRom no .solarpunk)
            ForEach(curveSegments) { segment in
                ForEach(segment.points) { point in
                    if !segment.isGap {
                        AreaMark(
                            x: .value("Hora", point.hourOfDay),
                            yStart: .value("Base", 0),
                            yEnd: .value("Energia", point.batteryValue),
                            series: .value("SegArea", segment.id)
                        )
                        .interpolationMethod(theme.isEightBit ? .stepCenter : (theme.isPitWall ? .linear : ((theme.isSolarpunk || theme.isCaliforniaSurf) ? .catmullRom : .monotone)))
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
                        .interpolationMethod(theme.isEightBit ? .stepCenter : (theme.isPitWall ? .linear : ((theme.isSolarpunk || theme.isCaliforniaSurf) ? .catmullRom : .monotone)))
                        .lineStyle(
                            StrokeStyle(
                                lineWidth: theme.isPitWall ? 2.4 : 2.75,
                                lineCap: (theme.isEightBit || theme.isPitWall) ? .square : .round,
                                lineJoin: (theme.isEightBit || theme.isPitWall) ? .miter : .round
                            )
                        )
                        .foregroundStyle(curveStroke(for: segment))
                    } else {
                        LineMark(
                            x: .value("Hora", point.hourOfDay),
                            y: .value("Energia", point.batteryValue),
                            series: .value("SegGap", segment.id)
                        )
                        .interpolationMethod(theme.isEightBit ? .stepCenter : .linear)
                        .lineStyle(StrokeStyle(lineWidth: 1.8, lineCap: theme.isEightBit ? .square : .round, dash: [4, 4]))
                        .foregroundStyle(theme.chartCurveLime.opacity(0.45))
                    }
                }
            }

            // 5. Ponto verde luminoso no valor atual (quadrado pixelado no .eightBit)
            if let current = currentPoint {
                PointMark(
                    x: .value("Atual", current.hourOfDay),
                    y: .value("Energia", current.batteryValue)
                )
                .symbol {
                    if theme.isEightBit {
                        Rectangle()
                            .fill(theme.chartCurveLime)
                            .frame(width: 11, height: 11)
                            .overlay(
                                Rectangle()
                                    .inset(by: 1.5)
                                    .strokeBorder(theme.rangeIndicatorDotCenter, lineWidth: 1.75)
                            )
                            .overlay(
                                Rectangle()
                                    .strokeBorder(theme.pixelOuterBorder, lineWidth: 1.25)
                            )
                    } else if theme.isPitWall {
                        ZStack {
                            Rectangle()
                                .fill(theme.accent.opacity(0.24))
                                .frame(width: 15, height: 15)
                                .rotationEffect(.degrees(45))
                            Rectangle()
                                .fill(theme.surface)
                                .frame(width: 9, height: 9)
                                .overlay(Rectangle().strokeBorder(theme.accent, lineWidth: 1.75))
                                .rotationEffect(.degrees(45))
                            Text("+")
                                .font(.system(size: 8, weight: .bold, design: .monospaced))
                                .foregroundStyle(theme.textPrimary)
                        }
                    } else if theme.isSolarpunk {
                        ZStack {
                            Circle()
                                .fill(theme.solarpunkChlorophyll.opacity(0.30))
                                .frame(width: 20, height: 20)
                            Circle()
                                .fill(
                                    RadialGradient(
                                        colors: [SolarpunkPaletteTokens.creamInk, theme.solarpunkDew],
                                        center: UnitPoint(x: 0.35, y: 0.30),
                                        startRadius: 0.5,
                                        endRadius: 6
                                    )
                                )
                                .frame(width: 11, height: 11)
                                .overlay(
                                    Circle()
                                        .strokeBorder(theme.solarpunkBrass, lineWidth: 1.5)
                                )
                        }
                    } else if theme.isArtDeco {
                        ZStack {
                            ArtDecoDiamondShape()
                                .fill(theme.artDecoGold.opacity(0.30))
                                .frame(width: 20, height: 20)
                            ArtDecoDiamondShape()
                                .fill(ArtDecoPaletteTokens.goldHighlight)
                                .frame(width: 12, height: 12)
                                .overlay(
                                    ArtDecoDiamondShape()
                                        .strokeBorder(ArtDecoPaletteTokens.obsidianInk, lineWidth: 1.4)
                                )
                        }
                    } else if theme.isCaliforniaSurf {
                        CaliforniaSurfSunMarker(size: 18, core: theme.chartCurveLime)
                    } else {
                        ZStack {
                            Circle()
                                .fill(theme.chartCurveLime.opacity(0.28))
                                .frame(width: 18, height: 18)
                            Circle()
                                .fill(theme.chartCurveLime)
                                .frame(width: 9, height: 9)
                                .overlay(
                                    Circle()
                                        .strokeBorder(theme.rangeIndicatorDotCenter, lineWidth: 1.75)
                                )
                        }
                    }
                }
            }

            // 6. Regra interativa de inspeção ao arrastar
            if let pt = inspectedPoint {
                RuleMark(x: .value("Inspecionar", pt.hourOfDay))
                    .lineStyle(StrokeStyle(lineWidth: 1.25, dash: [3, 3]))
                    .foregroundStyle(theme.chartSelectionLine)

                if theme.isEightBit {
                    PointMark(
                        x: .value("Inspecionar", pt.hourOfDay),
                        y: .value("Energia", pt.batteryValue)
                    )
                    .symbol {
                        Rectangle()
                            .fill(theme.batteryColor(for: pt.batteryValue))
                            .frame(width: 10, height: 10)
                            .overlay(Rectangle().strokeBorder(theme.pixelOuterBorder, lineWidth: 1.25))
                    }
                } else {
                    PointMark(
                        x: .value("Inspecionar", pt.hourOfDay),
                        y: .value("Energia", pt.batteryValue)
                    )
                    .symbolSize(48)
                    .foregroundStyle(theme.batteryColor(for: pt.batteryValue))
                }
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
            // Grade horizontal tracejada (0, 25, 50, 75, 100) com rótulos à DIREITA
            AxisMarks(position: .trailing, values: [0, 25, 50, 75, 100]) { value in
                AxisGridLine(
                    stroke: StrokeStyle(lineWidth: 0.85, dash: theme.isEightBit ? [2, 3] : [3, 4])
                )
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
    }

    /// Barra inferior de recarga diretamente abaixo da linha `0`, alinhada ao eixo X 0–24h,
    /// destacando em verde brilhante + ícone `⚡` todos os períodos de recarga (Sono Principal, repouso e Cochilo).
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
                        RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                            .fill(theme.surface)
                            .frame(width: 15, height: 15)
                            .overlay(
                                RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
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
            Text(Self.formatTime(point.date))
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
        .background(theme.surfaceElevated, in: Capsule())
    }

    private func chartLegendRow(series: TimelineSeriesData, battery: BodyBatteryResult) -> some View {
        HStack(spacing: Theme.Spacing.sm) {
            legendBadge(icon: "moon.stars.fill", pixelAsset: .iconSleep, label: theme.isPitWall ? "S1 SONO" : "Sono", color: theme.chartSleepBar)
            if !series.workoutIntervals.isEmpty {
                legendBadge(icon: "figure.run", pixelAsset: .iconSteps, label: theme.isPitWall ? "S2 TREINO" : "Treino", color: theme.chartWorkoutBar)
            }
            if !series.napIntervals.isEmpty {
                legendBadge(icon: "moon.fill", pixelAsset: .iconSleep, label: theme.isPitWall ? "S3 COCHILO" : "Cochilo", color: theme.chartNapBar)
            }
            legendBadge(icon: "bolt.fill", pixelAsset: .iconBattery, label: theme.isPitWall ? "ERS HARVEST ⚡" : "Recarga", color: theme.chargeStripActive)
            Spacer(minLength: 0)
        }
        .padding(.top, 2)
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
                    .vitalCardStyle(padding: Theme.Spacing.md, cornerRadius: Theme.Radius.grouped)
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
                        .background(theme.surfaceElevated, in: Capsule())
                        .padding(.horizontal, Theme.Spacing.md)
                        .padding(.vertical, Theme.Spacing.sm)
                    }
                    .buttonStyle(.plain)
                }
                .vitalGroupedContainer(cornerRadius: Theme.Radius.grouped)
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
                        RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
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
                        Text(Self.formatTime(event.displayTimeDate))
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
                    Text("Intervalo: \(Self.formatTime(event.startDate)) – \(Self.formatTime(event.endDate)) (\(event.formattedDuration))")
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
        return Text(delta >= 0 ? "+\(delta)" : "\(delta)")
            .vitalFont(.badge)
            .foregroundStyle(tint)
            .monospacedDigit()
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(
                tint.opacity(0.15),
                in: RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
            )
    }

    private func eventAccentColor(for kind: DailyTimelineEventKind) -> Color {
        switch kind {
        case .primarySleep: return theme.chartSleepBar
        case .workout: return theme.chartWorkoutBar
        case .nap: return theme.chartNapBar
        }
    }

    // MARK: - 3. Detalhes Stock-and-Flow & Contribuidores (quando expandido)

    private func contributorsAndFormulaSection(_ battery: BodyBatteryResult) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            if !battery.topContributors.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text("Principais Fatores do Dia")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(theme.textPrimary)

                    VStack(spacing: 0) {
                        ForEach(Array(battery.topContributors.enumerated()), id: \.element.id) { idx, item in
                            HStack(spacing: Theme.Spacing.sm) {
                                Image(systemName: item.symbolName)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(item.pointsDelta >= 0 ? theme.chargeStripActive : theme.chartWorkoutBar)
                                    .frame(width: 28, height: 28)
                                    .background(
                                        (item.pointsDelta >= 0 ? theme.chargeStripActive : theme.chartWorkoutBar).opacity(0.14),
                                        in: Circle()
                                    )

                                VStack(alignment: .leading, spacing: 1) {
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

                                Spacer()

                                Text(item.formattedDelta)
                                    .font(Theme.Typography.subheadline)
                                    .fontWeight(.bold)
                                    .foregroundStyle(item.pointsDelta >= 0 ? theme.chargeStripActive : theme.chartWorkoutBar)
                                    .monospacedDigit()
                            }
                            .padding(.horizontal, Theme.Spacing.md)
                            .padding(.vertical, 10)

                            if idx < battery.topContributors.count - 1 {
                                VitalHairlineDivider(leadingInset: 54)
                            }
                        }
                    }
                    .vitalGroupedContainer(cornerRadius: Theme.Radius.grouped)
                }
            }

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
            .vitalCardStyle(padding: Theme.Spacing.md, cornerRadius: Theme.Radius.grouped)

            Text("O VitalPulse não é um dispositivo médico e não substitui orientação profissional.")
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
                .padding(.horizontal, Theme.Spacing.xs)
        }
    }

    // MARK: - Helpers

    private struct CurveSegment: Identifiable {
        let id: Int
        let isGap: Bool
        let points: [TimelineChartPoint]
        let minLevel: Int
    }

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

    private func curveStroke(for segment: CurveSegment) -> LinearGradient {
        let bottomColor = segment.minLevel < 45 ? theme.chartCurveAmber : theme.batteryRingEnd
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

    private func splitSegments(points: [TimelineChartPoint]) -> [CurveSegment] {
        guard !points.isEmpty else { return [] }
        var result: [CurveSegment] = []
        var currentIsGap = points[0].isGap
        var buffer: [TimelineChartPoint] = [points[0]]
        var nextID = 0

        for idx in 1..<points.count {
            let pt = points[idx]
            if pt.isGap == currentIsGap {
                buffer.append(pt)
            } else {
                // Conecta visualmente o ponto de fronteira para não deixar fenda abrupta
                buffer.append(pt)
                let minVal = buffer.map(\.batteryValue).min() ?? 50
                result.append(CurveSegment(id: nextID, isGap: currentIsGap, points: buffer, minLevel: minVal))
                nextID += 1
                currentIsGap = pt.isGap
                buffer = [pt]
            }
        }
        if !buffer.isEmpty {
            let minVal = buffer.map(\.batteryValue).min() ?? 50
            result.append(CurveSegment(id: nextID, isGap: currentIsGap, points: buffer, minLevel: minVal))
        }
        return result
    }

    private static let time24hFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "HH:mm"
        return f
    }()

    private static func formatTime(_ date: Date) -> String {
        time24hFormatter.string(from: date)
    }
}
