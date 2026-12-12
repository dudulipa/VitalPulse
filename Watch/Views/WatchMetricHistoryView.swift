import Charts
import SwiftUI

/// Tela de Drill-Down de Histórico por Métrica (UI v2 — 14 dias + Faixa + Análise de Tendências).
struct WatchMetricHistoryView: View {
    @EnvironmentObject private var sync: WatchSyncManager
    let metricID: String

    var body: some View {
        let history = resolvedHistory
        let accent = statusAccent(for: history)

        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let history {
                    heroHeader(history, accent: accent)

                    WatchHistoryChartCard(history: history, accent: accent, chartHeight: 84)

                    if let rangeText = history.rangeDisplayText {
                        rangePill(rangeText: rangeText, accent: accent)
                    }

                    if !history.trends.isEmpty {
                        trendsSection(history.trends)
                    }

                    Text("Comparação à sua faixa pessoal. Não é diagnóstico médico.")
                        .font(.system(size: 10))
                        .foregroundStyle(WatchTheme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 2)
                } else {
                    WatchCard(tint: WatchTheme.sleep) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Histórico indisponível")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(WatchTheme.textPrimary)
                            Text("Sincronize com o iPhone para carregar os últimos 14 dias.")
                                .font(.caption2)
                                .foregroundStyle(WatchTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    WatchSyncNowButton(tint: WatchTheme.sleep)
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 18)
        }
        .navigationTitle(history?.title ?? fallbackTitle)
        .navigationBarTitleDisplayMode(.inline)
        .containerBackground(for: .navigation) {
            WatchAmbientBackground(accent: accent, topOpacity: 0.22)
        }
        .accessibilityIdentifier("watch.screen.history.\(metricID)")
    }

    private var resolvedHistory: WatchMetricHistory? {
        guard let snapshot = sync.snapshot else { return nil }
        if let found = snapshot.history(for: metricID) {
            return found
        }
        return fallbackHistory(from: snapshot)
    }

    private var fallbackTitle: String {
        switch metricID {
        case WatchMetricHistory.sleepID: return "Sono"
        case WatchMetricHistory.hrvID: return sync.snapshot?.hrvLabel ?? WatchSyncSnapshot.sdnnLabel
        case WatchMetricHistory.restingHRID: return "FC Noturna"
        case WatchMetricHistory.respiratoryRateID: return "Resp."
        case WatchMetricHistory.wristTempID: return "Temp."
        case WatchMetricHistory.batteryID: return "Bateria"
        case WatchMetricHistory.stressID: return "Stress"
        default: return "Histórico"
        }
    }

    private func statusAccent(for history: WatchMetricHistory?) -> Color {
        guard let history else { return WatchTheme.sleep }
        switch history.statusToneRaw.lowercased() {
        case WatchMetricHistory.toneOptimal: return WatchTheme.sleep
        case WatchMetricHistory.toneNormal: return WatchTheme.charge
        case WatchMetricHistory.toneWarning: return WatchTheme.drain
        default: return WatchTheme.metricAccentColor(for: history.metricID, statusToneRaw: history.statusToneRaw)
        }
    }

    // MARK: - Hero

    private func heroHeader(_ h: WatchMetricHistory, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(h.currentDisplayValue)
                    .font(.system(size: 27, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(WatchTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)

                Image(systemName: WatchTheme.metricSymbol(for: h.metricID))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(accent)
            }

            Text(h.statusText)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Card Pílula Faixa

    private func rangePill(rangeText: String, accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return HStack(spacing: 6) {
            Text("Faixa")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(WatchTheme.textSecondary)

            Spacer(minLength: 4)

            Image(systemName: "arrow.up.and.down")
                .font(.system(size: 9.5, weight: .bold))
                .foregroundStyle(accent)

            Text(rangeText)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(WatchTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(shape.fill(Color.white.opacity(0.07)))
        .overlay(shape.strokeBorder(Color.white.opacity(0.11), lineWidth: 0.75))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Faixa pessoal \(rangeText)")
    }

    // MARK: - Análise de Tendências

    private func trendsSection(_ trends: [WatchMetricTrendDelta]) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return VStack(alignment: .leading, spacing: 6) {
            Text("Análise de Tendências")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(WatchTheme.textSecondary)
                .padding(.horizontal, 2)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 0) {
                ForEach(Array(trends.enumerated()), id: \.element.id) { index, trend in
                    trendRow(trend)
                    if index < trends.count - 1 {
                        Rectangle()
                            .fill(Color.white.opacity(0.08))
                            .frame(height: 0.5)
                            .padding(.horizontal, 10)
                    }
                }
            }
            .background(shape.fill(Color.white.opacity(0.07)))
            .overlay(shape.strokeBorder(Color.white.opacity(0.11), lineWidth: 0.75))
        }
    }

    private func trendRow(_ trend: WatchMetricTrendDelta) -> some View {
        let color = WatchTheme.trendColor(for: trend)
        let symbol = WatchTheme.trendSymbol(for: trend)

        return HStack(spacing: 6) {
            Text(trend.windowLabel)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(WatchTheme.textSecondary)
                .lineLimit(1)

            Spacer(minLength: 4)

            Text(trend.deltaText)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(WatchTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            ZStack {
                Circle()
                    .fill(color.opacity(0.20))
                Circle()
                    .strokeBorder(color.opacity(0.55), lineWidth: 0.75)
                Image(systemName: symbol)
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(color)
            }
            .frame(width: 18, height: 18)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .accessibilityElement(children: .combine)
    }

    /// Fallback leve caso o snapshot tenha vindo de um iPhone antes da UI v2 (sem `metricHistories`).
    private func fallbackHistory(from s: WatchSyncSnapshot) -> WatchMetricHistory? {
        switch metricID {
        case WatchMetricHistory.sleepID:
            return WatchMetricHistory(
                metricID: metricID,
                title: "Sono",
                unit: "h",
                currentDisplayValue: s.formattedSleepDuration,
                statusText: s.sleepScore != nil ? "Na faixa" : "Sem leitura",
                statusToneRaw: s.sleepScore != nil ? WatchMetricHistory.toneNormal : WatchMetricHistory.toneNeutral,
                recentPoints: []
            )
        case WatchMetricHistory.hrvID:
            return WatchMetricHistory(
                metricID: metricID,
                title: s.hrvLabel,
                unit: "ms",
                currentDisplayValue: s.hrvValueMs.map { String(format: "%.1f ms", $0) } ?? "--",
                statusText: s.hrvStatusLabel,
                statusToneRaw: s.hrvValueMs != nil ? WatchMetricHistory.toneNormal : WatchMetricHistory.toneNeutral,
                recentPoints: []
            )
        case WatchMetricHistory.restingHRID:
            let hr = s.nocturnalLowestHRBpm ?? s.restingHRBpm
            return WatchMetricHistory(
                metricID: metricID,
                title: "FC Noturna",
                unit: "bpm",
                currentDisplayValue: hr.map { String(format: "%.1f bpm", $0) } ?? "--",
                statusText: hr != nil ? "Na faixa" : "Sem leitura",
                statusToneRaw: hr != nil ? WatchMetricHistory.toneNormal : WatchMetricHistory.toneNeutral,
                recentPoints: []
            )
        case WatchMetricHistory.respiratoryRateID:
            return WatchMetricHistory(
                metricID: metricID,
                title: "Resp.",
                unit: "rpm",
                currentDisplayValue: s.respiratoryRateBrpm.map { String(format: "%.1f rpm", $0) } ?? "--",
                statusText: s.respiratoryRateBrpm != nil ? "Na faixa" : "Sem leitura",
                statusToneRaw: s.respiratoryRateBrpm != nil ? WatchMetricHistory.toneNormal : WatchMetricHistory.toneNeutral,
                recentPoints: []
            )
        case WatchMetricHistory.wristTempID:
            let display: String = {
                if let t = s.wristTempCelsius { return String(format: "%.1f °C", t) }
                if let d = s.wristTempDeltaCelsius { return String(format: "%+.1f °C", d) }
                return "--"
            }()
            return WatchMetricHistory(
                metricID: metricID,
                title: "Temp.",
                unit: "°C",
                currentDisplayValue: display,
                statusText: display == "--" ? "Sem leitura" : "Na faixa",
                statusToneRaw: display == "--" ? WatchMetricHistory.toneNeutral : WatchMetricHistory.toneNormal,
                recentPoints: []
            )
        default:
            return nil
        }
    }
}

// MARK: - Gráfico de Histórico 14 dias reutilizável (Swift Charts)

struct WatchHistoryChartCard: View {
    @Environment(\.watchEightBitTheme) private var isEightBit
    let history: WatchMetricHistory
    let accent: Color
    var chartHeight: CGFloat = 94

    private struct IndexedPoint: Identifiable {
        let index: Int
        let value: Double
        var id: Int { index }
    }

    var body: some View {
        let indexed: [IndexedPoint] = history.recentPoints.enumerated().compactMap { idx, val in
            guard let val, val.isFinite else { return nil }
            return IndexedPoint(index: idx, value: val)
        }
        let maxX = max(13, history.recentPoints.count - 1)
        let latestIndex = indexed.last?.index
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)

        VStack(alignment: .leading, spacing: 4) {
            if indexed.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "chart.xyaxis.line")
                        .font(.footnote)
                        .foregroundStyle(WatchTheme.textTertiary)
                    Text("Coletando histórico de 14 dias")
                        .font(.caption2)
                        .foregroundStyle(WatchTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, minHeight: 56)
            } else {
                let domain = yDomain(points: indexed)
                let maxXDouble = Double(maxX)
                Chart {
                    if let lo = history.baselineMin, let hi = history.baselineMax, hi > lo {
                        RectangleMark(
                            xStart: .value("Início", 0.0),
                            xEnd: .value("Fim", maxXDouble),
                            yStart: .value("BaseMin", lo),
                            yEnd: .value("BaseMax", hi)
                        )
                        .foregroundStyle(accent.opacity(0.16))

                        RuleMark(y: .value("BaseMinLine", lo))
                            .lineStyle(StrokeStyle(lineWidth: 0.75, dash: [3, 3]))
                            .foregroundStyle(accent.opacity(0.45))

                        RuleMark(y: .value("BaseMaxLine", hi))
                            .lineStyle(StrokeStyle(lineWidth: 0.75, dash: [3, 3]))
                            .foregroundStyle(accent.opacity(0.45))
                    }

                    ForEach(indexed) { pt in
                        LineMark(
                            x: .value("Dia", Double(pt.index)),
                            y: .value("Valor", pt.value)
                        )
                        .interpolationMethod(isEightBit ? .stepCenter : .linear)
                        .foregroundStyle(accent.opacity(0.92))
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: isEightBit ? .square : .round, lineJoin: isEightBit ? .miter : .round))
                    }

                    ForEach(indexed) { pt in
                        let isLatest = pt.index == latestIndex
                        PointMark(
                            x: .value("Dia", Double(pt.index)),
                            y: .value("Valor", pt.value)
                        )
                        .symbol {
                            if isEightBit {
                                if isLatest {
                                    Rectangle()
                                        .fill(accent)
                                        .frame(width: 7, height: 7)
                                        .overlay(Rectangle().stroke(Color.white, lineWidth: 1.2))
                                } else {
                                    Rectangle()
                                        .fill(WatchTheme.eightBitBackground)
                                        .frame(width: 5.5, height: 5.5)
                                        .overlay(Rectangle().stroke(accent, lineWidth: 1.5))
                                }
                            } else if isLatest {
                                Circle()
                                    .fill(accent)
                                    .frame(width: 7, height: 7)
                                    .overlay(Circle().stroke(Color.white, lineWidth: 1.2))
                                    .shadow(color: accent.opacity(0.6), radius: 3)
                            } else {
                                Circle()
                                    .fill(WatchTheme.background)
                                    .frame(width: 5.5, height: 5.5)
                                    .overlay(Circle().stroke(accent, lineWidth: 1.5))
                            }
                        }
                    }
                }
                .chartXScale(domain: -0.4...(maxXDouble + 0.4))
                .chartYScale(domain: domain)
                .chartYAxis(.hidden)
                .chartXAxis {
                    AxisMarks(values: [0.0, Double(maxX / 2), maxXDouble]) { value in
                        AxisValueLabel {
                            if let raw = value.as(Double.self) {
                                Text(xAxisLabel(index: Int(raw.rounded()), maxX: maxX))
                                    .font(.system(size: 9))
                                    .foregroundStyle(WatchTheme.textTertiary)
                            }
                        }
                    }
                }
                .frame(height: chartHeight)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .background {
            if isEightBit {
                Rectangle().fill(WatchTheme.eightBitSurface)
            } else {
                shape.fill(Color.white.opacity(0.07))
            }
        }
        .overlay {
            if isEightBit {
                Rectangle().strokeBorder(WatchTheme.eightBitBorder, lineWidth: 2)
            } else {
                shape.strokeBorder(Color.white.opacity(0.11), lineWidth: 0.75)
            }
        }
        .accessibilityLabel("Histórico de 14 dias de \(history.title)")
    }

    private func xAxisLabel(index: Int, maxX: Int) -> String {
        if index == maxX { return "Hoje" }
        let daysAgo = maxX - index
        return "-\(daysAgo)d"
    }

    private func yDomain(points: [IndexedPoint]) -> ClosedRange<Double> {
        var allValues = points.map(\.value)
        if let lo = history.baselineMin { allValues.append(lo) }
        if let hi = history.baselineMax { allValues.append(hi) }
        let minV = allValues.min() ?? 0
        let maxV = allValues.max() ?? 100
        let span = max(maxV - minV, max(abs(maxV) * 0.08, 0.5))
        let pad = span * 0.18
        return (minV - pad)...(maxV + pad)
    }
}
