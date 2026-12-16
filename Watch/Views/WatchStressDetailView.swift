import Charts
import SwiftUI

/// Tela Detalhada de Stress 24h Reformulada (UI v2).
///
/// Hero com gauge semicircular segmentado + badge de zona + Méd/Pico,
/// novo gráfico 24h em curva contínua suave (`LineMark` + `AreaMark` com `.catmullRom`)
/// colorida por gradiente vertical de zona (sem blocos grossos sobrepostos),
/// resumo de 3 zonas em pílulas compactas e botão "Sincronizar Agora".
struct WatchStressDetailView: View {
    @EnvironmentObject private var sync: WatchSyncManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let snapshot = sync.snapshot {
                    content(snapshot)
                    WatchSyncNowButton(tint: ambientAccent)
                    WatchSyncFooter(showRefreshButton: false)
                } else {
                    WatchWaitingForPhoneView()
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 18)
        }
        .navigationTitle("Stress")
        .navigationBarTitleDisplayMode(.inline)
        .containerBackground(for: .navigation) {
            WatchAmbientBackground(accent: ambientAccent, topOpacity: 0.24)
        }
        .accessibilityIdentifier("watch.screen.stressDetail")
    }

    private var ambientAccent: Color {
        guard let snapshot = sync.snapshot, !isEmptyStress(snapshot) else {
            return WatchTheme.StressBand.rest.color
        }
        return WatchTheme.stressAmbientColor(for: snapshot.currentStress)
    }

    private func isEmptyStress(_ s: WatchSyncSnapshot) -> Bool {
        WatchLaunchOptions.mockEmptyStress || s.stressRangeIsEmpty
    }

    @ViewBuilder
    private func content(_ s: WatchSyncSnapshot) -> some View {
        let empty = isEmptyStress(s)
        let current = empty ? nil : s.currentStress
        let avg = empty ? nil : s.averageStress
        let peak = empty ? nil : s.highestStress

        heroSection(current: current, currentTime: empty ? nil : s.currentStressTime, average: avg, peak: peak)

        chartCard(blocks: s.compactStressBlocks, empty: empty)

        if !empty {
            zoneSummaryRow(blocks: s.compactStressBlocks)
        }

        if !empty && s.epocActive {
            HStack(spacing: WatchTheme.Spacing.xs) {
                Image(systemName: "flame.fill")
                    .font(.caption2)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(WatchTheme.workout)
                Text("EPOC ativo: recuperação pós-treino.")
                    .font(.caption2)
                    .foregroundStyle(WatchTheme.workout)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, WatchTheme.Spacing.m)
            .padding(.vertical, WatchTheme.Spacing.xs)
            .watchGlassCard(tint: WatchTheme.workout, cornerRadius: WatchTheme.Radius.pill)
        }
    }

    // MARK: - Hero: Gauge Semicircular + Méd/Pico (sem duplicar rótulo da zona)

    /// "Hoje" (os números são do dia desde a meia-noite, não das últimas 24h) e o horário da leitura atual,
    /// para saber se o número é recente ou de horas atrás (o Watch mostra o que o iPhone calculou no último sync).
    static func heroTimeLabel(currentTime: Date?) -> String {
        guard let currentTime else { return "Hoje" }
        return "Hoje · \(currentTime.formatted(date: .omitted, time: .shortened))"
    }

    private func heroSection(current: Int?, currentTime: Date?, average: Int?, peak: Int?) -> some View {
        HStack(alignment: .center, spacing: 8) {
            WatchSegmentedStressGauge(value: current, size: 76)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    Image(systemName: "clock")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(WatchTheme.textTertiary)
                    Text(Self.heroTimeLabel(currentTime: currentTime))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(WatchTheme.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                VStack(alignment: .leading, spacing: 4) {
                    heroStatRow(label: "Méd", value: WatchFormat.integer(average))
                    heroStatRow(label: "Pico", value: WatchFormat.integer(peak))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
    }

    private func heroStatRow(label: String, value: String) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(WatchTheme.textSecondary)
            Spacer(minLength: 2)
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(WatchTheme.textPrimary)
        }
    }

    // MARK: - Novo Gráfico 24h Suave (LineMark + AreaMark catmullRom)

    private struct ChartSegmentPoint: Identifiable {
        let id: String
        let segmentID: Int
        let hour: Double
        let value: Double
    }

    private func chartCard(blocks: [CompactStressPoint], empty: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return VStack(alignment: .leading, spacing: 6) {
            if empty {
                emptyChartView
            } else {
                smoothStressChart(blocks)
                    .frame(height: 76)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .background(shape.fill(Color.white.opacity(0.07)))
        .overlay(shape.strokeBorder(Color.white.opacity(0.11), lineWidth: 0.75))
    }

    private var emptyChartView: some View {
        HStack(spacing: WatchTheme.Spacing.s) {
            Image(systemName: "waveform.path")
                .font(.footnote)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(WatchTheme.textTertiary)
            Text("Aguardando leituras")
                .font(.caption2.weight(.medium))
                .foregroundStyle(WatchTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, WatchTheme.Spacing.l)
        .accessibilityIdentifier("watch.stress.empty")
    }

    private func smoothStressChart(_ blocks: [CompactStressPoint]) -> some View {
        let (segments, isolated, workoutHours) = buildSegments(from: blocks)
        let lineGradient = LinearGradient(
            stops: [
                .init(color: Color(hex: WatchTheme.Hex.stressHigh), location: 0.0),
                .init(color: Color(hex: WatchTheme.Hex.stressMedium), location: 0.35),
                .init(color: Color(hex: WatchTheme.Hex.stressLow), location: 0.65),
                .init(color: Color(hex: WatchTheme.Hex.stressRest), location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        let areaGradient = LinearGradient(
            stops: [
                .init(color: Color(hex: WatchTheme.Hex.stressHigh).opacity(0.38), location: 0.0),
                .init(color: Color(hex: WatchTheme.Hex.stressMedium).opacity(0.28), location: 0.35),
                .init(color: Color(hex: WatchTheme.Hex.stressRest).opacity(0.16), location: 0.75),
                .init(color: Color(hex: WatchTheme.Hex.stressRest).opacity(0.02), location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )

        return Chart {
            // Faixa discreta de treino (sem blocos sólidos sobrepostos)
            ForEach(workoutHours, id: \.self) { hour in
                RectangleMark(
                    xStart: .value("TreinoInício", hour),
                    xEnd: .value("TreinoFim", min(24.0, hour + 0.5)),
                    yStart: .value("Min", 0.0),
                    yEnd: .value("Max", 100.0)
                )
                .foregroundStyle(WatchTheme.workout.opacity(0.14))
            }

            // Curva contínua suave por segmento contíguo
            ForEach(segments) { pt in
                AreaMark(
                    x: .value("Hora", pt.hour),
                    yStart: .value("Base", 0.0),
                    yEnd: .value("Stress", pt.value),
                    series: .value("Segmento", "s\(pt.segmentID)")
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(areaGradient)

                LineMark(
                    x: .value("Hora", pt.hour),
                    y: .value("Stress", pt.value),
                    series: .value("Segmento", "s\(pt.segmentID)")
                )
                .interpolationMethod(.catmullRom)
                .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                .foregroundStyle(lineGradient)
            }

            // Pontos esparsos isolados (sem sobreposição)
            ForEach(isolated) { pt in
                PointMark(
                    x: .value("Hora", pt.hour),
                    y: .value("Stress", pt.value)
                )
                .symbolSize(24)
                .foregroundStyle(WatchTheme.stressColor(for: Int(pt.value.rounded())))
            }
        }
        .chartXScale(domain: 0.0...24.0)
        .chartYScale(domain: 0.0...100.0)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: [0.0, 6.0, 12.0, 18.0, 24.0]) { value in
                AxisGridLine()
                    .foregroundStyle(Color.white.opacity(0.08))
                AxisValueLabel {
                    if let hour = value.as(Double.self) {
                        Text("\(Int(hour.rounded()))h")
                            .font(.system(size: 9))
                            .monospacedDigit()
                            .foregroundStyle(WatchTheme.textTertiary)
                    }
                }
            }
        }
        .accessibilityLabel("Curva contínua de stress das últimas 24 horas")
    }

    private func buildSegments(
        from blocks: [CompactStressPoint]
    ) -> (segments: [ChartSegmentPoint], isolated: [ChartSegmentPoint], workoutHours: [Double]) {
        let sorted = blocks.sorted { $0.index < $1.index }
        var workouts: [Double] = []
        var groups: [[CompactStressPoint]] = []
        var currentGroup: [CompactStressPoint] = []
        var lastIndex: Int?

        for pt in sorted {
            if pt.isWorkout {
                workouts.append(Double(pt.index) * 0.5)
                if !currentGroup.isEmpty {
                    groups.append(currentGroup)
                    currentGroup = []
                }
                lastIndex = nil
                continue
            }
            guard pt.value != nil else {
                if !currentGroup.isEmpty {
                    groups.append(currentGroup)
                    currentGroup = []
                }
                lastIndex = nil
                continue
            }
            // Se houver lacuna > 2 blocos (1 hora), inicia novo segmento para não distorcer a curva
            if let prev = lastIndex, pt.index - prev > 2 {
                if !currentGroup.isEmpty {
                    groups.append(currentGroup)
                    currentGroup = []
                }
            }
            currentGroup.append(pt)
            lastIndex = pt.index
        }
        if !currentGroup.isEmpty {
            groups.append(currentGroup)
        }

        var segmentPoints: [ChartSegmentPoint] = []
        var isolatedPoints: [ChartSegmentPoint] = []
        for (segIdx, group) in groups.enumerated() {
            if group.count == 1, let single = group.first, let val = single.value {
                isolatedPoints.append(
                    ChartSegmentPoint(
                        id: "iso-\(single.index)",
                        segmentID: segIdx,
                        hour: Double(single.index) * 0.5 + 0.25,
                        value: Double(val)
                    )
                )
            } else {
                for item in group {
                    guard let val = item.value else { continue }
                    segmentPoints.append(
                        ChartSegmentPoint(
                            id: "seg-\(segIdx)-\(item.index)",
                            segmentID: segIdx,
                            hour: Double(item.index) * 0.5 + 0.25,
                            value: Double(val)
                        )
                    )
                }
            }
        }
        return (segmentPoints, isolatedPoints, workouts)
    }

    // MARK: - Resumo de Zonas (3 pílulas horizontais compactas)

    private func zoneSummaryRow(blocks: [CompactStressPoint]) -> some View {
        // Mesma régua das carinhas e da rosca do iPhone (`StressAnalyticsEngine.matrixLevel`).
        let measured = blocks.compactMap { $0.isWorkout ? nil : $0.value }
        let total = max(1, measured.count)
        let restCount = measured.filter { StressAnalyticsEngine.matrixLevel(for: $0) == .low }.count
        let highCount = measured.filter { StressAnalyticsEngine.matrixLevel(for: $0) == .high }.count

        let restPct = measured.isEmpty ? 0 : Int((Double(restCount) / Double(total) * 100.0).rounded())
        let highPct = measured.isEmpty ? 0 : Int((Double(highCount) / Double(total) * 100.0).rounded())
        let modPct = measured.isEmpty ? 0 : max(0, 100 - restPct - highPct)

        return HStack(spacing: 5) {
            zonePill(title: "Baixo", percent: restPct, tint: WatchTheme.StressBand.rest.color)
            zonePill(title: "Normal", percent: modPct, tint: WatchTheme.StressBand.low.color)
            zonePill(title: "Alto", percent: highPct, tint: WatchTheme.StressBand.medium.color)
        }
    }

    private func zonePill(title: String, percent: Int, tint: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return VStack(spacing: 2) {
            Text("\(percent)%")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
            Text(title)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(WatchTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity)
        .background(shape.fill(tint.opacity(0.12)))
        .overlay(shape.strokeBorder(tint.opacity(0.28), lineWidth: 0.7))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) \(percent) por cento")
    }
}
