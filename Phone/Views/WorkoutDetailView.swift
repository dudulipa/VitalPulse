import Charts
import MapKit
import SwiftUI

struct WorkoutDetailView: View {
    @Bindable var appState: AppState
    let workout: RawWorkoutSummary

    @Environment(\.dismiss) private var dismiss

    private var activeDetail: WorkoutDetailData? {
        guard let loaded = appState.activeWorkoutDetail, loaded.summary.id == workout.id else {
            return nil
        }
        return loaded
    }

    private var displaySummary: RawWorkoutSummary {
        activeDetail?.summary ?? workout
    }

    private var statColumns: [GridItem] {
        [GridItem(.adaptive(minimum: Theme.Sizes.minWorkoutStatColumnWidth), spacing: Theme.Spacing.xs)]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    workoutHeaderCard

                    if let detail = activeDetail {
                        sportBaselineCard(detail.sportBaseline, sportName: detail.summary.activityName)
                        mapCard(coordinates: detail.routeCoordinates)
                        heartRateZonesCard(detail: detail)
                        heartRateCurveAndRecoveryCard(detail: detail)

                        if !detail.detailErrors.isEmpty {
                            detailErrorsCard(detail.detailErrors)
                        }
                    } else {
                        loadingCard
                    }
                }
                .padding(Theme.Spacing.md)
            }
            .background(Theme.Colors.background)
            .navigationTitle(displaySummary.activityName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fechar") {
                        dismiss()
                    }
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.accent)
                }
            }
            .task(id: "\(workout.id.uuidString)-\(appState.userGoals.maxHeartRateBpm)") {
                await appState.loadWorkoutDetail(for: workout)
            }
        }
    }

    // MARK: - 1. Cabeçalho do Treino

    private var workoutHeaderCard: some View {
        let s = displaySummary
        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.sm) {
                Image(systemName: s.sportSymbolName)
                    .font(Theme.Typography.title)
                    .foregroundStyle(Theme.Colors.accent)
                    .frame(
                        width: Theme.Sizes.buttonMinHeight,
                        height: Theme.Sizes.buttonMinHeight
                    )
                    .background(Theme.Colors.accentSoft)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    HStack(spacing: Theme.Spacing.xs) {
                        Text(s.activityName)
                            .font(Theme.Typography.title)
                            .foregroundStyle(Theme.Colors.textPrimary)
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
                }
            }

            LazyVGrid(columns: statColumns, spacing: Theme.Spacing.xs) {
                kpiTile(title: "Duração", value: s.formattedDuration)
                kpiTile(
                    title: "Calorias",
                    value: s.activeEnergyKcal.map { "\(Self.formatInt(Int($0.rounded()))) kcal" } ?? "--"
                )
                if let dist = s.distanceMeters, dist > 0 {
                    kpiTile(title: "Distância", value: Self.formatDistance(dist))
                }
                if let pace = s.formattedPaceMinPerKm {
                    kpiTile(title: "Ritmo Médio", value: pace)
                }
                kpiTile(
                    title: "FC Média",
                    value: s.avgHeartRateBpm.map { "\(Int($0.rounded())) bpm" } ?? "--"
                )
                kpiTile(
                    title: "FC Máxima",
                    value: s.maxHeartRateBpm.map { "\(Int($0.rounded())) bpm" } ?? "--"
                )
            }
        }
        .vitalCard()
    }

    private func kpiTile(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(title)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(1)
            Text(value)
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.sm)
        .background(Theme.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
    }

    // MARK: - 2. Baseline por Esporte

    private func sportBaselineCard(_ baseline: SportBaselineComparison, sportName: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.xs) {
                Label("Baseline do Esporte", systemImage: "chart.line.uptrend.xyaxis")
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
                Text("Comparado à média dos últimos \(baseline.sampleWorkoutCount) treinos anteriores de \(sportName) nos últimos 90 dias.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: Theme.Spacing.xs) {
                    if let avgDur = baseline.avgDurationSeconds {
                        baselineRow(
                            title: "Duração",
                            baselineText: "Média \(RawSleepSummary.formatDuration(minutes: Int((avgDur / 60.0).rounded())))",
                            deltaText: Self.formatPercentDelta(baseline.durationDeltaPercent),
                            isPositiveGood: true,
                            rawDelta: baseline.durationDeltaPercent
                        )
                    }

                    if let avgEnergy = baseline.avgActiveEnergyKcal {
                        baselineRow(
                            title: "Calorias Ativas",
                            baselineText: "Média \(Self.formatInt(Int(avgEnergy.rounded()))) kcal",
                            deltaText: Self.formatPercentDelta(baseline.energyDeltaPercent),
                            isPositiveGood: true,
                            rawDelta: baseline.energyDeltaPercent
                        )
                    }

                    if let avgHR = baseline.avgHeartRateBpm {
                        baselineRow(
                            title: "FC Média",
                            baselineText: "Média \(Int(avgHR.rounded())) bpm",
                            deltaText: Self.formatBpmDelta(baseline.heartRateDeltaBpm),
                            isPositiveGood: false,
                            rawDelta: baseline.heartRateDeltaBpm
                        )
                    }

                    if let avgDist = baseline.avgDistanceMeters, avgDist > 0 {
                        baselineRow(
                            title: "Distância",
                            baselineText: "Média \(Self.formatDistance(avgDist))",
                            deltaText: Self.formatPercentDelta(baseline.distanceDeltaPercent),
                            isPositiveGood: true,
                            rawDelta: baseline.distanceDeltaPercent
                        )
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Sem baseline")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.warningForeground)

                    Text("\(baseline.sampleWorkoutCount) de \(baseline.minimumRequiredCount) treinos anteriores de \(sportName) necessários nos últimos 90 dias para calcular comparações confiáveis.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.Spacing.sm)
                .background(Theme.Colors.warningSoft)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
            }
        }
        .vitalCard()
    }

    private func baselineRow(
        title: String,
        baselineText: String,
        deltaText: String,
        isPositiveGood: Bool,
        rawDelta: Double?
    ) -> some View {
        let deltaColor: Color = {
            guard let delta = rawDelta else { return Theme.Colors.textSecondary }
            if abs(delta) < 1.0 { return Theme.Colors.textSecondary }
            if isPositiveGood {
                return delta > 0 ? Theme.Colors.batteryHigh : Theme.Colors.batteryMedium
            } else {
                return delta > 0 ? Theme.Colors.batteryMedium : Theme.Colors.batteryHigh
            }
        }()

        return HStack(spacing: Theme.Spacing.xs) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(title)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text(baselineText)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            Spacer(minLength: Theme.Spacing.xs)

            Text(deltaText)
                .font(Theme.Typography.captionBold)
                .foregroundStyle(deltaColor)
                .padding(.horizontal, Theme.Spacing.xs)
                .padding(.vertical, Theme.Spacing.xxs)
                .background(Theme.Colors.surface)
                .clipShape(Capsule())
        }
        .padding(Theme.Spacing.sm)
        .background(Theme.Colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
    }

    // MARK: - 3. Mapa GPS (ou estado indoor)

    private func mapCard(coordinates: [GeoCoordinate]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.xs) {
                Label("Mapa GPS", systemImage: "map.fill")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                if !coordinates.isEmpty {
                    Text("\(coordinates.count) pontos")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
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
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                        .strokeBorder(Theme.Colors.border, lineWidth: Theme.Sizes.borderWidth)
                )
            } else {
                HStack(spacing: Theme.Spacing.sm) {
                    Image(systemName: "location.slash.fill")
                        .font(Theme.Typography.title)
                        .foregroundStyle(Theme.Colors.textSecondary)
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        Text("Treino indoor / Sem rota GPS registrada")
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(Theme.Colors.textPrimary)
                        Text("Este treino não possui coordenadas de trajeto gravadas no Apple Saúde.")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.Spacing.md)
                .background(Theme.Colors.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
            }
        }
        .vitalCard()
    }

    private func mapPin(systemImage: String, tint: Color) -> some View {
        Image(systemName: systemImage)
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

    // MARK: - 4. Zonas Cardíacas (Z1 a Z5)

    private func heartRateZonesCard(detail: WorkoutDetailData) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.xs) {
                Label("Zonas Cardíacas (Z1–Z5)", systemImage: "heart.circle.fill")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Text("FC Máx \(appState.userGoals.maxHeartRateBpm) bpm")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            if detail.heartRateSamples.isEmpty {
                Text("Sem amostras de frequência cardíaca neste treino")
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Theme.Spacing.md)
                    .background(Theme.Colors.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
            } else {
                VStack(spacing: Theme.Spacing.sm) {
                    ForEach(detail.zones) { slice in
                        zoneBarRow(slice)
                    }
                }
            }
        }
        .vitalCard()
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
                Spacer(minLength: Theme.Spacing.xs)
                Text(slice.formattedDuration)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text(String(format: "%.0f%%", slice.percentage))
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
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

    // MARK: - 5. Curva de FC do Treino & Recuperação Cardíaca

    private func heartRateCurveAndRecoveryCard(detail: WorkoutDetailData) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Label("Curva de FC & Recuperação Pós-Treino", systemImage: "waveform.path.ecg")
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.textPrimary)

            if detail.heartRateSamples.count >= 2 {
                workoutHeartRateChart(samples: detail.heartRateSamples, startDate: detail.summary.startDate)
            } else {
                Text("Amostras insuficientes para desenhar a curva contínua de FC.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                HStack(spacing: Theme.Spacing.xs) {
                    Text("Recuperação Cardíaca (1 min)")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    Text(detail.heartRateRecoverySource)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(
                            detail.heartRateRecoveryBpm != nil
                                ? Theme.Colors.liveBadgeForeground
                                : Theme.Colors.textSecondary
                        )
                        .padding(.horizontal, Theme.Spacing.xs)
                        .padding(.vertical, Theme.Spacing.xxs)
                        .background(
                            detail.heartRateRecoveryBpm != nil
                                ? Theme.Colors.liveBadgeBackground
                                : Theme.Colors.surfaceElevated
                        )
                        .clipShape(Capsule())
                }

                if let recovery = detail.heartRateRecoveryBpm {
                    HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
                        Text(String(format: "-%.0f bpm", recovery))
                            .font(Theme.Typography.metricValue)
                            .foregroundStyle(Theme.Colors.batteryHigh)
                        Text("em 1 min após o encerramento")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                } else {
                    Text("Sem leitura pós-treino disponível no Apple Saúde para este treino.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(Theme.Spacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.Colors.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
        }
        .vitalCard()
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
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: Theme.Sizes.borderWidth))
                    .foregroundStyle(Theme.Colors.chartGridLine)
                AxisValueLabel {
                    if let minDouble = value.as(Double.self) {
                        Text("\(Int(minDouble.rounded()))m")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.chartAxisLabel)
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
                    }
                }
            }
        }
        .frame(height: Theme.Sizes.miniChartHeight)
    }

    // MARK: - Loading & Error Cards

    private var loadingCard: some View {
        HStack(spacing: Theme.Spacing.sm) {
            ProgressView()
                .tint(Theme.Colors.accent)
            Text("Carregando rota GPS, zonas Z1–Z5 e baseline do esporte...")
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .vitalCard()
    }

    private func detailErrorsCard(_ errors: [String]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Label("Observações de Leitura", systemImage: "exclamationmark.triangle.fill")
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.warningForeground)
            ForEach(errors, id: \.self) { err in
                Text("• \(err)")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
        }
        .vitalCard()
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
