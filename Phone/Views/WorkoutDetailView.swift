import Charts
import MapKit
import SwiftUI

struct WorkoutDetailView: View {
    @Bindable var appState: AppState
    let workout: RawWorkoutSummary

    @Environment(\.dismiss) private var dismiss

    private struct MetricLineItem: Identifiable {
        let id: String
        let label: String
        let value: String
    }

    private struct BaselineLineItem: Identifiable {
        let id: String
        let title: String
        let baselineText: String
        let deltaText: String
        let deltaColor: Color
    }

    private var activeDetail: WorkoutDetailData? {
        guard let loaded = appState.activeWorkoutDetail, loaded.summary.id == workout.id else {
            return nil
        }
        return loaded
    }

    private var displaySummary: RawWorkoutSummary {
        activeDetail?.summary ?? workout
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                topBar
                metricsRowsSection

                if let detail = activeDetail {
                    sportBaselineSection(detail.sportBaseline, sportName: detail.summary.activityName)
                    mapSection(coordinates: detail.routeCoordinates)
                    heartRateZonesSection(detail: detail)
                    heartRateCurveAndRecoverySection(detail: detail)

                    if !detail.detailErrors.isEmpty {
                        detailErrorsCard(detail.detailErrors)
                    }
                } else {
                    loadingCard
                }
            }
            .padding(Theme.Spacing.md)
        }
        .background(Theme.Colors.background.ignoresSafeArea())
        .presentationCornerRadius(Theme.Radius.sheet)
        .presentationDragIndicator(.visible)
        .task(id: "\(workout.id.uuidString)-\(appState.userGoals.maxHeartRateBpm)") {
            await appState.loadWorkoutDetail(for: workout)
        }
    }

    // MARK: - 1. Cabeçalho Ultra-Limpo

    private var topBar: some View {
        let s = displaySummary
        return HStack(alignment: .top, spacing: Theme.Spacing.sm) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                HStack(spacing: Theme.Spacing.xs) {
                    Text(s.activityName)
                        .font(Theme.Typography.title)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)

                    Text(s.hasGPSRoute ? "GPS" : "Indoor")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(
                            s.hasGPSRoute ? Theme.Colors.liveBadgeForeground : Theme.Colors.textSecondary
                        )
                        .padding(.horizontal, Theme.Spacing.xs)
                        .padding(.vertical, Theme.Spacing.xxs)
                        .background(
                            s.hasGPSRoute ? Theme.Colors.liveBadgeBackground : Theme.Colors.surfaceElevated
                        )
                        .clipShape(Capsule())
                }

                Text("\(Self.formatFullDate(s.startDate)) • \(s.sourceName)")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .monospacedDigit()
            }

            Spacer(minLength: Theme.Spacing.xs)

            Button {
                dismiss()
            } label: {
                VitalSymbol("xmark")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .frame(
                        width: Theme.Sizes.modalCloseButtonSize,
                        height: Theme.Sizes.modalCloseButtonSize
                    )
                    .background(Theme.Colors.modalCloseBackground)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Fechar detalhes do treino")
        }
    }

    // MARK: - 2. Resumo do Treino em Linhas Simples

    private var metricsRowsSection: some View {
        let rows = buildMetricLines(from: displaySummary)

        return VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                HStack(alignment: .center, spacing: Theme.Spacing.sm) {
                    Text(row.label)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.textSecondary)

                    Spacer(minLength: Theme.Spacing.xs)

                    Text(row.value)
                        .font(Theme.Typography.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .monospacedDigit()
                        .lineLimit(1)
                }
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.vertical, Theme.Spacing.rowVertical)
                .accessibilityElement(children: .combine)

                if index < rows.count - 1 {
                    VitalHairlineDivider(leadingInset: Theme.Spacing.md)
                }
            }
        }
        .vitalGroupedContainer(cornerRadius: Theme.Radius.grouped)
    }

    private func buildMetricLines(from summary: RawWorkoutSummary) -> [MetricLineItem] {
        var rows: [MetricLineItem] = [
            MetricLineItem(id: "duration", label: "Duração", value: summary.formattedDuration),
            MetricLineItem(
                id: "energy",
                label: "Calorias Ativas",
                value: summary.activeEnergyKcal.map { "\(Self.formatInt(Int($0.rounded()))) kcal" } ?? "--"
            )
        ]

        if let dist = summary.distanceMeters, dist > 0 {
            rows.append(MetricLineItem(id: "distance", label: "Distância", value: Self.formatDistance(dist)))
        }
        if let pace = summary.formattedPaceMinPerKm {
            rows.append(MetricLineItem(id: "pace", label: "Ritmo Médio", value: pace))
        }

        rows.append(
            MetricLineItem(
                id: "avg_hr",
                label: "FC Média",
                value: summary.avgHeartRateBpm.map { "\(Int($0.rounded())) bpm" } ?? "--"
            )
        )
        rows.append(
            MetricLineItem(
                id: "max_hr",
                label: "FC Máxima",
                value: summary.maxHeartRateBpm.map { "\(Int($0.rounded())) bpm" } ?? "--"
            )
        )
        return rows
    }

    // MARK: - 3. Baseline por Esporte em Linhas Simples

    private func sportBaselineSection(_ baseline: SportBaselineComparison, sportName: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Text("Baseline do Esporte")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                Text(baseline.hasBaseline ? "\(baseline.sampleWorkoutCount) treinos (90d)" : "Sem baseline")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(
                        baseline.hasBaseline ? Theme.Colors.liveBadgeForeground : Theme.Colors.warningForeground
                    )
                    .padding(.horizontal, Theme.Spacing.xs)
                    .padding(.vertical, Theme.Spacing.xxs)
                    .background(
                        baseline.hasBaseline ? Theme.Colors.liveBadgeBackground : Theme.Colors.warningSoft
                    )
                    .clipShape(Capsule())
            }

            if baseline.hasBaseline {
                let rows = buildBaselineLines(from: baseline)
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        HStack(alignment: .center, spacing: Theme.Spacing.sm) {
                            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                                Text(row.title)
                                    .font(Theme.Typography.subheadline)
                                    .foregroundStyle(Theme.Colors.textPrimary)
                                Text(row.baselineText)
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(Theme.Colors.textSecondary)
                                    .monospacedDigit()
                            }

                            Spacer(minLength: Theme.Spacing.xs)

                            Text(row.deltaText)
                                .font(Theme.Typography.subheadline)
                                .fontWeight(.semibold)
                                .foregroundStyle(row.deltaColor)
                                .monospacedDigit()
                        }
                        .padding(.horizontal, Theme.Spacing.md)
                        .padding(.vertical, Theme.Spacing.rowVertical)
                        .accessibilityElement(children: .combine)

                        if index < rows.count - 1 {
                            VitalHairlineDivider(leadingInset: Theme.Spacing.md)
                        }
                    }
                }
                .vitalGroupedContainer(cornerRadius: Theme.Radius.grouped)
            } else {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("\(baseline.sampleWorkoutCount) de \(baseline.minimumRequiredCount) treinos anteriores de \(sportName) nos últimos 90 dias.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .vitalCardStyle(padding: Theme.Spacing.md, cornerRadius: Theme.Radius.grouped)
            }
        }
    }

    private func buildBaselineLines(from baseline: SportBaselineComparison) -> [BaselineLineItem] {
        var rows: [BaselineLineItem] = []

        if let avgDur = baseline.avgDurationSeconds {
            rows.append(
                BaselineLineItem(
                    id: "dur",
                    title: "Duração",
                    baselineText: "Média 90d: \(DurationFormatter.formatHoursMinutes(totalMinutes: Int((avgDur / 60.0).rounded())))",
                    deltaText: Self.formatPercentDelta(baseline.durationDeltaPercent),
                    deltaColor: deltaColor(for: baseline.durationDeltaPercent, isPositiveGood: true)
                )
            )
        }
        if let avgEnergy = baseline.avgActiveEnergyKcal {
            rows.append(
                BaselineLineItem(
                    id: "energy",
                    title: "Calorias Ativas",
                    baselineText: "Média 90d: \(Self.formatInt(Int(avgEnergy.rounded()))) kcal",
                    deltaText: Self.formatPercentDelta(baseline.energyDeltaPercent),
                    deltaColor: deltaColor(for: baseline.energyDeltaPercent, isPositiveGood: true)
                )
            )
        }
        if let avgHR = baseline.avgHeartRateBpm {
            rows.append(
                BaselineLineItem(
                    id: "hr",
                    title: "FC Média",
                    baselineText: "Média 90d: \(Int(avgHR.rounded())) bpm",
                    deltaText: Self.formatBpmDelta(baseline.heartRateDeltaBpm),
                    deltaColor: deltaColor(for: baseline.heartRateDeltaBpm, isPositiveGood: false)
                )
            )
        }
        if let avgDist = baseline.avgDistanceMeters, avgDist > 0 {
            rows.append(
                BaselineLineItem(
                    id: "dist",
                    title: "Distância",
                    baselineText: "Média 90d: \(Self.formatDistance(avgDist))",
                    deltaText: Self.formatPercentDelta(baseline.distanceDeltaPercent),
                    deltaColor: deltaColor(for: baseline.distanceDeltaPercent, isPositiveGood: true)
                )
            )
        }
        return rows
    }

    private func deltaColor(for rawDelta: Double?, isPositiveGood: Bool) -> Color {
        guard let delta = rawDelta, abs(delta) >= 1.0 else { return Theme.Colors.textSecondary }
        if isPositiveGood {
            return delta > 0 ? Theme.Colors.statusGood : Theme.Colors.statusHigh
        } else {
            return delta > 0 ? Theme.Colors.statusHigh : Theme.Colors.statusGood
        }
    }

    // MARK: - 4. Mapa GPS

    private func mapSection(coordinates: [GeoCoordinate]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.xs) {
                Text("Mapa GPS")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                if !coordinates.isEmpty {
                    Text("\(coordinates.count) pontos")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .monospacedDigit()
                }
            }

            if !coordinates.isEmpty {
                let clCoords = coordinates.map {
                    CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)
                }
                let region = Self.boundingRegion(for: clCoords)

                Map(initialPosition: .region(region)) {
                    MapPolyline(coordinates: clCoords)
                        .stroke(
                            Theme.Colors.mapRouteStroke,
                            lineWidth: Theme.Sizes.mapRouteLineWidth
                        )

                    if let startCoord = clCoords.first {
                        Annotation("Início", coordinate: startCoord) {
                            mapPin(systemImage: "play.fill", tint: Theme.Colors.mapStartPin)
                        }
                    }

                    if let endCoord = clCoords.last, clCoords.count > 1 {
                        Annotation("Fim", coordinate: endCoord) {
                            mapPin(systemImage: "flag.fill", tint: Theme.Colors.mapEndPin)
                        }
                    }
                }
                .mapStyle(.standard)
                .frame(height: Theme.Sizes.mapPreviewHeight)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.grouped, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.grouped, style: .continuous)
                        .strokeBorder(Theme.Colors.border, lineWidth: Theme.Sizes.borderWidth)
                )
            } else {
                HStack(spacing: Theme.Spacing.sm) {
                    VitalSymbol("location.slash.fill")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(Theme.Colors.textSecondary)

                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        Text("Treino indoor")
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(Theme.Colors.textPrimary)
                        Text("Sem rota GPS registrada no Apple Saúde.")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                }
                .vitalCardStyle(padding: Theme.Spacing.md, cornerRadius: Theme.Radius.grouped)
            }
        }
    }

    private func mapPin(systemImage: String, tint: Color) -> some View {
        VitalSymbol(systemImage)
            .font(Theme.Typography.captionBold)
            .foregroundStyle(Theme.Colors.onAccent)
            .frame(width: Theme.Sizes.mapPinSize, height: Theme.Sizes.mapPinSize)
            .background(tint)
            .clipShape(Circle())
            .overlay(
                Circle()
                    .strokeBorder(Theme.Colors.surface, lineWidth: Theme.Sizes.mapPinBorderWidth)
            )
    }

    // MARK: - 5. Zonas Cardíacas (Z1–Z5) em Barras Pílula

    private func heartRateZonesSection(detail: WorkoutDetailData) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.xs) {
                Text("Zonas Cardíacas")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Text("FC Máx \(appState.userGoals.maxHeartRateBpm) bpm")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .monospacedDigit()
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                if detail.heartRateSamples.isEmpty {
                    Text("Sem amostras de frequência cardíaca neste treino.")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.textSecondary)
                } else {
                    ForEach(detail.zones) { slice in
                        zoneBarRow(slice)
                    }
                }
            }
            .vitalCardStyle(padding: Theme.Spacing.md, cornerRadius: Theme.Radius.grouped)
        }
    }

    private func zoneBarRow(_ slice: HeartRateZoneSlice) -> some View {
        let fraction = min(max(slice.percentage / 100.0, 0.0), 1.0)
        let color = Theme.Colors.zoneColor(for: slice.zone)

        return VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            HStack(spacing: Theme.Spacing.xs) {
                Text(slice.zone.title)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text(slice.bpmRangeLabel)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .monospacedDigit()
                Spacer(minLength: Theme.Spacing.xs)
                Text(slice.formattedDuration)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .monospacedDigit()
                Text(String(format: "%.0f%%", slice.percentage))
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .monospacedDigit()
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Theme.Colors.ringTrack)
                        .frame(height: Theme.Sizes.zoneBarHeight)
                    Capsule()
                        .fill(color)
                        .frame(
                            width: max(fraction > 0 ? Theme.Sizes.zoneBarHeight : 0, geo.size.width * fraction),
                            height: Theme.Sizes.zoneBarHeight
                        )
                }
            }
            .frame(height: Theme.Sizes.zoneBarHeight)
        }
    }

    // MARK: - 6. Curva de FC & Recuperação Pós-Treino

    private func heartRateCurveAndRecoverySection(detail: WorkoutDetailData) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Frequência Cardíaca")
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.textPrimary)

            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                if detail.heartRateSamples.count >= 2 {
                    workoutHeartRateChart(samples: detail.heartRateSamples, startDate: detail.summary.startDate)
                } else {
                    Text("Amostras insuficientes para desenhar a curva contínua de FC.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }

                VitalHairlineDivider()

                HStack(alignment: .center, spacing: Theme.Spacing.sm) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        Text("Recuperação (1 min)")
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(Theme.Colors.textPrimary)
                        Text(detail.heartRateRecoverySource)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }

                    Spacer(minLength: Theme.Spacing.xs)

                    if let recovery = detail.heartRateRecoveryBpm {
                        Text(String(format: "-%.0f bpm", recovery))
                            .font(Theme.Typography.headline)
                            .foregroundStyle(Theme.Colors.statusGood)
                            .monospacedDigit()
                    } else {
                        Text("Indisponível")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                }
            }
            .vitalCardStyle(padding: Theme.Spacing.md, cornerRadius: Theme.Radius.grouped)
        }
    }

    private func workoutHeartRateChart(samples: [TimedMetricSample], startDate: Date) -> some View {
        let points: [(minute: Double, bpm: Double)] = samples.map { sample in
            (max(0.0, sample.date.timeIntervalSince(startDate) / 60.0), sample.value)
        }
        let minVal = max(40.0, (points.map(\.bpm).min() ?? 90.0) - 10.0)
        let maxVal = min(220.0, (points.map(\.bpm).max() ?? 180.0) + 10.0)
        let totalMinutes = max(1.0, points.last?.minute ?? 1.0)

        return Chart {
            ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                AreaMark(
                    x: .value("Minuto", point.minute),
                    yStart: .value("Base", minVal),
                    yEnd: .value("FC", point.bpm)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Theme.Colors.hrCurveAreaTop, Theme.Colors.hrCurveAreaBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                LineMark(
                    x: .value("Minuto", point.minute),
                    y: .value("FC", point.bpm)
                )
                .interpolationMethod(.catmullRom)
                .lineStyle(StrokeStyle(lineWidth: Theme.Sizes.chartLineWidth))
                .foregroundStyle(Theme.Colors.hrCurveLine)
            }
        }
        .chartXScale(domain: 0...totalMinutes)
        .chartYScale(domain: minVal...maxVal)
        .chartPlotStyle { plotArea in
            plotArea.padding(.trailing, Theme.Sizes.chartTrailingPlotPadding)
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: Theme.Sizes.borderWidth))
                    .foregroundStyle(Theme.Colors.chartGridLine)
                AxisValueLabel {
                    if let minDouble = value.as(Double.self) {
                        Text("\(Int(minDouble.rounded()))m")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.chartAxisLabel)
                            .monospacedDigit()
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: Theme.Sizes.borderWidth))
                    .foregroundStyle(Theme.Colors.chartGridLine)
                AxisValueLabel {
                    if let bpmDouble = value.as(Double.self) {
                        Text("\(Int(bpmDouble.rounded()))")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.chartAxisLabel)
                            .monospacedDigit()
                    }
                }
            }
        }
        .frame(height: Theme.Sizes.miniChartHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Curva de frequência cardíaca do treino")
        .accessibilityValue("\(samples.count) amostras registradas durante \(displaySummary.formattedDuration)")
    }

    // MARK: - Loading & Error Cards

    private var loadingCard: some View {
        LoadingStateView(
            message: "Carregando rota GPS, zonas Z1–Z5 e baseline do esporte...",
            cardCount: 2
        )
    }

    private func detailErrorsCard(_ errors: [String]) -> some View {
        VitalErrorBannerView(
            title: "Observações de Leitura",
            message: errors.joined(separator: " • "),
            onRetry: {
                Task { await appState.loadWorkoutDetail(for: workout) }
            }
        )
    }

    // MARK: - Map & Formatting Helpers

    private static func boundingRegion(for coords: [CLLocationCoordinate2D]) -> MKCoordinateRegion {
        guard let first = coords.first else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 0, longitude: 0),
                span: MKCoordinateSpan(
                    latitudeDelta: Theme.Sizes.mapMinimumSpanDelta,
                    longitudeDelta: Theme.Sizes.mapMinimumSpanDelta
                )
            )
        }

        var minLat = first.latitude
        var maxLat = first.latitude
        var minLon = first.longitude
        var maxLon = first.longitude

        for c in coords {
            minLat = min(minLat, c.latitude)
            maxLat = max(maxLat, c.latitude)
            minLon = min(minLon, c.longitude)
            maxLon = max(maxLon, c.longitude)
        }

        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2.0,
            longitude: (minLon + maxLon) / 2.0
        )
        let latDelta = max(
            Theme.Sizes.mapMinimumSpanDelta,
            (maxLat - minLat) * Theme.Sizes.mapRegionPaddingFactor
        )
        let lonDelta = max(
            Theme.Sizes.mapMinimumSpanDelta,
            (maxLon - minLon) * Theme.Sizes.mapRegionPaddingFactor
        )

        return MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
        )
    }

    private static let fullDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "dd MMM yyyy • HH:mm"
        return f
    }()

    private static let intFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        return f
    }()

    private static let distanceFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f
    }()

    private static func formatFullDate(_ date: Date) -> String {
        fullDateFormatter.string(from: date).replacingOccurrences(of: ".", with: "")
    }

    private static func formatInt(_ value: Int) -> String {
        intFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    private static func formatDistance(_ meters: Double) -> String {
        let km = meters / 1000.0
        let formatted = distanceFormatter.string(from: NSNumber(value: km)) ?? String(format: "%.2f", km)
        return "\(formatted) km"
    }

    private static func formatPercentDelta(_ delta: Double?) -> String {
        guard let delta, delta.isFinite else { return "--" }
        let rounded = Int(delta.rounded())
        return rounded >= 0 ? "+\(rounded)%" : "\(rounded)%"
    }

    private static func formatBpmDelta(_ delta: Double?) -> String {
        guard let delta, delta.isFinite else { return "--" }
        let rounded = Int(delta.rounded())
        return rounded >= 0 ? "+\(rounded) bpm" : "\(rounded) bpm"
    }
}
