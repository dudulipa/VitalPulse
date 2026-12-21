import Charts
import CoreLocation
import MapKit
import SwiftUI

struct WorkoutDetailView: View {
    @Bindable var appState: AppState
    let workout: RawWorkoutSummary

    @Environment(\.dismiss) private var dismiss
    @Environment(\.vitalTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var isSatelliteMap: Bool = false
    @State private var mapRecenterNonce: Int = 0
    @State private var resolvedLocationLabel: String?

    private struct DetailMetricCell: Identifiable {
        let id: String
        let label: String
        let icon: String
        let value: String
        let accent: Color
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

    private var routeCoordinates: [GeoCoordinate] {
        activeDetail?.routeCoordinates ?? []
    }

    private var hasGPSRouteLoaded: Bool {
        !routeCoordinates.isEmpty
    }

    private var sportColor: Color {
        theme.sportAccent(for: displaySummary.activityTypeCode)
    }

    private var detailGridColumns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible(), spacing: Theme.Spacing.sm)]
        }
        return [
            GridItem(.flexible(), spacing: Theme.Spacing.sm),
            GridItem(.flexible(), spacing: Theme.Spacing.sm)
        ]
    }

    private var geocodeTaskKey: String {
        guard let first = routeCoordinates.first else { return "none" }
        return String(format: "%.4f,%.4f", first.latitude, first.longitude)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                workoutHeroSection

                VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                    detailsGridSection

                    if let detail = activeDetail {
                        sportBaselineSection(detail.sportBaseline, sportName: detail.summary.activityName)
                        heartRateZonesSection(detail: detail)
                        heartRateCurveAndRecoverySection(detail: detail)

                        if !detail.detailErrors.isEmpty {
                            detailErrorsCard(detail.detailErrors)
                        }
                    } else {
                        loadingCard
                    }
                }
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.bottom, Theme.Spacing.xl)
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(theme.background.ignoresSafeArea())
        .presentationCornerRadius(Theme.Radius.sheet)
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.selection, trigger: isSatelliteMap)
        .task(id: "\(workout.id.uuidString)-\(appState.effectiveMaxHeartRateBpm)") {
            await appState.loadWorkoutDetail(for: workout)
        }
        .task(id: geocodeTaskKey) {
            await resolveLocationNameIfAvailable()
        }
    }

    // MARK: - A) Composição Hero Full-Bleed no Topo (Mapa GPS ou Hero Atmosférico Indoor)

    private var workoutHeroSection: some View {
        ZStack {
            if hasGPSRouteLoaded {
                WorkoutHeroMapView(
                    coordinates: routeCoordinates,
                    sportSymbolName: displaySummary.sportSymbolName,
                    isSatelliteMap: isSatelliteMap,
                    recenterNonce: mapRecenterNonce
                )
            } else {
                indoorAtmosphericHero
            }

            VStack(spacing: 0) {
                theme.heroTopScrim()
                    .frame(height: Theme.Sizes.workoutHeroTopScrimHeight)
                    .allowsHitTesting(false)
                Spacer(minLength: 0)
            }

            VStack(spacing: 0) {
                Spacer(minLength: 0)
                theme.heroBottomScrim()
                    .frame(height: Theme.Sizes.workoutHeroBottomScrimHeight)
                    .allowsHitTesting(false)
            }

            VStack(alignment: .leading, spacing: 0) {
                heroTopControls
                    .padding(.horizontal, Theme.Spacing.md)
                    .padding(.top, Theme.Spacing.lg)

                Spacer(minLength: 0)

                heroBottomOverlay
                    .padding(.horizontal, Theme.Spacing.md)
                    .padding(.bottom, Theme.Spacing.md)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Theme.Sizes.workoutHeroHeight)
        .clipped()
    }

    private var heroTopControls: some View {
        VitalGlassContainer(spacing: Theme.Spacing.xs) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Button {
                    dismiss()
                } label: {
                    VitalSymbol("xmark")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.heroFloatingButtonForeground)
                        .frame(
                            width: Theme.Sizes.heroFloatingButtonSize,
                            height: Theme.Sizes.heroFloatingButtonSize
                        )
                        .vitalGlassCircle(interactive: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Fechar detalhes do treino")

                Spacer(minLength: Theme.Spacing.xs)

                if hasGPSRouteLoaded {
                    HStack(spacing: Theme.Spacing.xs) {
                        Button {
                            mapRecenterNonce += 1
                        } label: {
                            VitalSymbol("scope")
                                .font(Theme.Typography.subheadline)
                                .foregroundStyle(theme.heroFloatingButtonForeground)
                                .frame(
                                    width: Theme.Sizes.heroFloatingButtonSize,
                                    height: Theme.Sizes.heroFloatingButtonSize
                                )
                                .vitalGlassCircle(interactive: true)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Recentralizar rota no mapa")

                        Button {
                            isSatelliteMap.toggle()
                        } label: {
                            VitalSymbol(isSatelliteMap ? "map.fill" : "globe.americas.fill")
                                .font(Theme.Typography.subheadline)
                                .foregroundStyle(theme.heroFloatingButtonForeground)
                                .frame(
                                    width: Theme.Sizes.heroFloatingButtonSize,
                                    height: Theme.Sizes.heroFloatingButtonSize
                                )
                                .vitalGlassCircle(interactive: true)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(isSatelliteMap ? "Alternar para mapa padrão" : "Alternar para mapa satélite")
                    }
                }
            }
        }
    }

    private var indoorAtmosphericHero: some View {
        ZStack {
            theme.indoorHeroBackground(for: sportColor)

            Circle()
                .strokeBorder(
                    sportColor.opacity(Theme.Sizes.indoorHeroRingOpacityOuter),
                    lineWidth: Theme.Sizes.indoorHeroRingStrokeWidth
                )
                .frame(
                    width: Theme.Sizes.indoorHeroRingOuterSize,
                    height: Theme.Sizes.indoorHeroRingOuterSize
                )
                .offset(y: Theme.Sizes.indoorHeroEmblemOffsetY)

            Circle()
                .strokeBorder(
                    sportColor.opacity(Theme.Sizes.indoorHeroRingOpacityMiddle),
                    lineWidth: Theme.Sizes.indoorHeroRingStrokeWidth
                )
                .frame(
                    width: Theme.Sizes.indoorHeroRingMiddleSize,
                    height: Theme.Sizes.indoorHeroRingMiddleSize
                )
                .offset(y: Theme.Sizes.indoorHeroEmblemOffsetY)

            Circle()
                .strokeBorder(
                    sportColor.opacity(Theme.Sizes.indoorHeroRingOpacityInner),
                    lineWidth: Theme.Sizes.indoorHeroRingStrokeWidth
                )
                .frame(
                    width: Theme.Sizes.indoorHeroRingInnerSize,
                    height: Theme.Sizes.indoorHeroRingInnerSize
                )
                .offset(y: Theme.Sizes.indoorHeroEmblemOffsetY)

            Circle()
                .fill(theme.heroAmbientGlow(for: sportColor))
                .frame(
                    width: Theme.Sizes.indoorHeroRingMiddleSize,
                    height: Theme.Sizes.indoorHeroRingMiddleSize
                )
                .offset(y: Theme.Sizes.indoorHeroEmblemOffsetY)

            ZStack {
                Circle()
                    .fill(sportColor.opacity(Theme.Sizes.sportBadgeBackgroundOpacity))
                    .overlay(
                        Circle()
                            .strokeBorder(
                                sportColor.opacity(Theme.Sizes.badgeBorderOpacity),
                                lineWidth: Theme.Sizes.borderWidth
                            )
                    )
                    .shadow(
                        color: sportColor.opacity(Theme.Sizes.arcGlowShadowOpacity),
                        radius: Theme.Sizes.arcGlowShadowRadius,
                        x: 0,
                        y: 0
                    )

                VitalSymbol(displaySummary.sportSymbolName)
                    .font(Theme.Typography.largeTitle)
                    .foregroundStyle(sportColor)
            }
            .frame(
                width: Theme.Sizes.indoorHeroEmblemSize,
                height: Theme.Sizes.indoorHeroEmblemSize
            )
            .offset(y: Theme.Sizes.indoorHeroEmblemOffsetY)
        }
        .accessibilityHidden(true)
    }

    private var heroBottomOverlay: some View {
        let s = displaySummary
        let isOutdoor = hasGPSRouteLoaded || s.hasGPSRoute

        return VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            HStack(spacing: Theme.Spacing.xxs) {
                VitalSymbol(isOutdoor ? "location.fill" : s.sportSymbolName)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(isOutdoor ? theme.metricHeroLime : sportColor)

                Text(isOutdoor ? (resolvedLocationLabel ?? "Treino ao ar livre") : "Treino Indoor")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.heroOverlaySecondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            }

            Text(s.activityName)
                .font(Theme.Typography.workoutHeroTitle)
                .foregroundStyle(theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)

            // Métrica Principal Sobreposta com proporção equilibrada (~28pt bold)
            if let dist = s.distanceMeters, dist > 0 {
                Text(Self.kilometers(dist))
                    .font(Theme.Typography.workoutHeroMetric)
                    .foregroundStyle(theme.metricHeroLime)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            } else if let kcal = s.activeEnergyKcal {
                Text("\(DecimalFormat.string(Int(kcal.rounded()))) kcal")
                    .font(Theme.Typography.workoutHeroMetric)
                    .foregroundStyle(theme.metricCalories)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            } else {
                Text(s.formattedDuration)
                    .font(Theme.Typography.workoutHeroMetric)
                    .foregroundStyle(theme.metricTime)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            }

            HStack(spacing: Theme.Spacing.xs) {
                Text("\(DateFormat.dayMonthYear.string(from: s.startDate)) • \(DateFormat.time.string(from: s.startDate))–\(DateFormat.time.string(from: s.endDate))")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.heroOverlaySecondaryText)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)

                Text("•")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)

                HStack(spacing: Theme.Spacing.xxs) {
                    VitalSymbol("applewatch")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                    Text(s.sourceName)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.heroOverlaySecondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }
            }
            .padding(.top, Theme.Spacing.xxs)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: - B) Detalhes do Treino (Cards Individuais Modernos 24pt com Emblema Circular)

    private var detailsGridSection: some View {
        let cells = buildDetailMetricCells()
        let hasOddTrailing = !dynamicTypeSize.isAccessibilitySize && !cells.count.isMultiple(of: 2)
        let gridCells = hasOddTrailing ? Array(cells.dropLast()) : cells
        let trailingFullWidthCell = hasOddTrailing ? cells.last : nil

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Detalhes do Treino")
                .vitalFont(.sectionHeader)
                .foregroundStyle(theme.textPrimary)

            LazyVGrid(columns: detailGridColumns, spacing: Theme.Spacing.sm) {
                ForEach(gridCells) { cell in
                    modernMetricCard(cell)
                }
            }

            if let fullCell = trailingFullWidthCell {
                modernFullWidthMetricCard(fullCell)
            }
        }
    }

    private func modernMetricCard(_ cell: DetailMetricCell) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                VitalSymbol(cell.icon)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(cell.accent)
                    .frame(
                        width: Theme.Sizes.workoutMetricIconCircleSize,
                        height: Theme.Sizes.workoutMetricIconCircleSize
                    )
                    .background(cell.accent.opacity(Theme.Sizes.sportBadgeBackgroundOpacity))
                    .clipShape(Circle())

                Text(cell.label)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            }

            Text(cell.value)
                .font(Theme.Typography.workoutDetailValue)
                .foregroundStyle(cell.accent)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)
        }
        .frame(
            maxWidth: .infinity,
            minHeight: Theme.Sizes.workoutMetricCardMinHeight,
            alignment: .topLeading
        )
        .vitalCard(.soft(cell.accent), padding: Theme.Spacing.cardHorizontal, cornerRadius: Theme.Radius.grouped)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(cell.label)
        .accessibilityValue(cell.value)
    }

    private func modernFullWidthMetricCard(_ cell: DetailMetricCell) -> some View {
        HStack(alignment: .center, spacing: Theme.Spacing.sm) {
            VitalSymbol(cell.icon)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(cell.accent)
                .frame(
                    width: Theme.Sizes.workoutMetricIconCircleSize,
                    height: Theme.Sizes.workoutMetricIconCircleSize
                )
                .background(cell.accent.opacity(Theme.Sizes.sportBadgeBackgroundOpacity))
                .clipShape(Circle())

            Text(cell.label)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)

            Spacer(minLength: Theme.Spacing.xs)

            Text(cell.value)
                .font(Theme.Typography.workoutDetailValue)
                .foregroundStyle(cell.accent)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)
        }
        .vitalCard(.soft(cell.accent), horizontalPadding: Theme.Spacing.md, verticalPadding: Theme.Spacing.cardHorizontal, cornerRadius: Theme.Radius.grouped)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(cell.label)
        .accessibilityValue(cell.value)
    }

    private func buildDetailMetricCells() -> [DetailMetricCell] {
        let s = displaySummary
        var cells: [DetailMetricCell] = [
            DetailMetricCell(
                id: "duration",
                label: "Tempo de Treino",
                icon: "timer",
                value: s.formattedDuration,
                accent: theme.metricTime
            )
        ]

        if let dist = s.distanceMeters, dist > 0 {
            cells.append(
                DetailMetricCell(
                    id: "distance",
                    label: "Distância",
                    icon: "point.topleft.down.to.point.bottomright.curvepath.fill",
                    value: Self.kilometers(dist),
                    accent: theme.metricDistance
                )
            )
        }

        cells.append(
            DetailMetricCell(
                id: "calories",
                label: "Calorias Ativas",
                icon: "flame.fill",
                value: s.activeEnergyKcal.map { "\(DecimalFormat.string(Int($0.rounded()))) kcal" } ?? "--",
                accent: theme.metricCalories
            )
        )

        if let avgHR = s.avgHeartRateBpm {
            cells.append(
                DetailMetricCell(
                    id: "avg_hr",
                    label: "FC Média",
                    icon: "heart.fill",
                    value: "\(Int(avgHR.rounded())) bpm",
                    accent: theme.metricHeartRate
                )
            )
        }

        if let maxHR = s.maxHeartRateBpm {
            cells.append(
                DetailMetricCell(
                    id: "max_hr",
                    label: "FC Máxima",
                    icon: "bolt.heart.fill",
                    value: "\(Int(maxHR.rounded())) bpm",
                    accent: theme.metricCalories
                )
            )
        }

        if let dist = s.distanceMeters, dist > 0, let pace = Self.formatPace(s.paceSecondsPerKm) {
            cells.append(
                DetailMetricCell(
                    id: "pace",
                    label: "Ritmo Médio",
                    icon: "speedometer",
                    value: pace,
                    accent: theme.metricDistance
                )
            )
        }

        if let elevation = activeDetail?.elevationGainMeters, elevation > 0 {
            cells.append(
                DetailMetricCell(
                    id: "elevation",
                    label: "Ganho de Elevação",
                    icon: "mountain.2.fill",
                    value: "\(DecimalFormat.string(Int(elevation.rounded()))) m",
                    accent: theme.metricHeroLime
                )
            )
        }

        if let recovery = activeDetail?.heartRateRecoveryBpm {
            cells.append(
                DetailMetricCell(
                    id: "recovery",
                    label: "Recuperação (1 min)",
                    icon: "arrow.down.heart.fill",
                    value: String(format: "-%.0f bpm", recovery),
                    accent: theme.metricHeroLime
                )
            )
        }

        return cells
    }

    // MARK: - C1) Baseline do Esporte (Linhas Simples + Badges Vibrantes)

    private func sportBaselineSection(_ baseline: SportBaselineComparison, sportName: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Text("Baseline do Esporte")
                    .vitalFont(.sectionHeader)
                    .foregroundStyle(theme.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                let badgeTint = baseline.hasBaseline ? theme.metricHRV : theme.metricFatigue
                Text(baseline.hasBaseline ? "\(baseline.sampleWorkoutCount) treinos (90d)" : "Sem baseline")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(badgeTint)
                    .padding(.horizontal, Theme.Spacing.xs)
                    .padding(.vertical, Theme.Spacing.xxs)
                    .background(badgeTint.opacity(Theme.Sizes.badgeSoftBackgroundOpacity))
                    .clipShape(theme.pillShape)
            }

            if baseline.hasBaseline {
                let rows = buildBaselineLines(from: baseline)
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        HStack(alignment: .center, spacing: Theme.Spacing.sm) {
                            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                                Text(row.title)
                                    .font(Theme.Typography.subheadline)
                                    .foregroundStyle(theme.textPrimary)
                                Text(row.baselineText)
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(theme.textSecondary)
                                    .monospacedDigit()
                            }

                            Spacer(minLength: Theme.Spacing.xs)

                            Text(row.deltaText)
                                .font(Theme.Typography.captionBold)
                                .foregroundStyle(row.deltaColor)
                                .monospacedDigit()
                                .padding(.horizontal, Theme.Spacing.xs)
                                .padding(.vertical, Theme.Spacing.xxs)
                                .background(row.deltaColor.opacity(Theme.Sizes.badgeSoftBackgroundOpacity))
                                .clipShape(theme.pillShape)
                        }
                        .padding(.horizontal, Theme.Spacing.md)
                        .padding(.vertical, Theme.Spacing.rowVertical)
                        .accessibilityElement(children: .combine)

                        if index < rows.count - 1 {
                            VitalHairlineDivider(leadingInset: Theme.Spacing.md)
                        }
                    }
                }
                .vitalGroupedContainer()
            } else {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("\(baseline.sampleWorkoutCount) de \(baseline.minimumRequiredCount) treinos anteriores de \(sportName) nos últimos 90 dias.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .vitalCard(cornerRadius: Theme.Radius.grouped)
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
                    baselineText: "Média 90d: \(DecimalFormat.string(Int(avgEnergy.rounded()))) kcal",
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
                    baselineText: "Média 90d: \(Self.kilometers(avgDist))",
                    deltaText: Self.formatPercentDelta(baseline.distanceDeltaPercent),
                    deltaColor: deltaColor(for: baseline.distanceDeltaPercent, isPositiveGood: true)
                )
            )
        }
        return rows
    }

    private func deltaColor(for rawDelta: Double?, isPositiveGood: Bool) -> Color {
        guard let delta = rawDelta, abs(delta) >= 1.0 else { return theme.textSecondary }
        if isPositiveGood {
            return delta > 0 ? theme.metricHRV : theme.metricFatigue
        } else {
            return delta > 0 ? theme.metricFatigue : theme.metricHRV
        }
    }

    // MARK: - C2) Zonas Cardíacas (Z1–Z5) em Barras Pílula Vibrantes

    private func heartRateZonesSection(detail: WorkoutDetailData) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.xs) {
                Text("Zonas Cardíacas")
                    .vitalFont(.sectionHeader)
                    .foregroundStyle(theme.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Text("FC Máx \(appState.effectiveMaxHeartRateBpm) bpm")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .monospacedDigit()
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                if detail.heartRateSamples.isEmpty {
                    Text("Sem amostras de frequência cardíaca neste treino.")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textSecondary)
                } else {
                    ForEach(detail.zones) { slice in
                        zoneBarRow(slice)
                    }
                }
            }
            .vitalCard(cornerRadius: Theme.Radius.grouped)
        }
    }

    private func zoneBarRow(_ slice: HeartRateZoneSlice) -> some View {
        let fraction = min(max(slice.percentage / 100.0, 0.0), 1.0)
        let color = theme.zoneColor(for: slice.zone)

        return VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            HStack(spacing: Theme.Spacing.xs) {
                Circle()
                    .fill(color)
                    .frame(width: Theme.Sizes.accentDotSize, height: Theme.Sizes.accentDotSize)

                Text(slice.zone.title)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textPrimary)
                Text(slice.bpmRangeLabel)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .monospacedDigit()
                Spacer(minLength: Theme.Spacing.xs)
                Text(slice.formattedDuration)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(fraction > 0 ? color : theme.textSecondary)
                    .monospacedDigit()
                Text(String(format: "%.0f%%", slice.percentage))
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .monospacedDigit()
            }

            ThemedProgressBar(progress: fraction, tint: color, height: Theme.Sizes.zoneBarHeight)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - C3) Curva de FC & Recuperação Pós-Treino

    private func heartRateCurveAndRecoverySection(detail: WorkoutDetailData) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Frequência Cardíaca")
                .vitalFont(.sectionHeader)
                .foregroundStyle(theme.textPrimary)

            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                if detail.heartRateSamples.count >= 2 {
                    workoutHeartRateChart(samples: detail.heartRateSamples, startDate: detail.summary.startDate)
                } else {
                    Text("Amostras insuficientes para desenhar a curva contínua de FC.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                }

                VitalHairlineDivider()

                HStack(alignment: .center, spacing: Theme.Spacing.sm) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        Text("Recuperação (1 min)")
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(theme.textPrimary)
                        Text(detail.heartRateRecoverySource)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                    }

                    Spacer(minLength: Theme.Spacing.xs)

                    if let recovery = detail.heartRateRecoveryBpm {
                        Text(String(format: "-%.0f bpm", recovery))
                            .font(Theme.Typography.headline)
                            .foregroundStyle(theme.metricHeroLime)
                            .monospacedDigit()
                    } else {
                        Text("Indisponível")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                }
            }
            .vitalCard(cornerRadius: Theme.Radius.grouped)
        }
    }

    private func workoutHeartRateChart(samples: [TimedMetricSample], startDate: Date) -> some View {
        let points: [(minute: Double, bpm: Double)] = samples.map { sample in
            (max(0.0, sample.date.timeIntervalSince(startDate) / 60.0), sample.value)
        }
        let lowest = points.map(\.bpm).min() ?? 90.0
        let highest = points.map(\.bpm).max() ?? 180.0
        let minVal = lowest - 10.0
        let maxVal = highest + 10.0
        let totalMinutes = max(1.0, points.last?.minute ?? 1.0)

        return Chart {
            ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                AreaMark(
                    x: .value("Minuto", point.minute),
                    yStart: .value("Base", minVal),
                    yEnd: .value("FC", point.bpm)
                )
                .interpolationMethod(theme.chartInterpolation)
                .foregroundStyle(theme.hrCurveAreaGradient())

                LineMark(
                    x: .value("Minuto", point.minute),
                    y: .value("FC", point.bpm)
                )
                .interpolationMethod(theme.chartInterpolation)
                .lineStyle(
                    StrokeStyle(
                        lineWidth: Theme.Sizes.chartLineWidth,
                        lineCap: theme.isEightBit ? .square : .round,
                        lineJoin: theme.isEightBit ? .miter : .round
                    )
                )
                .foregroundStyle(theme.hrCurveLine)
            }
        }
        .chartXScale(domain: 0...totalMinutes)
        .chartYScale(domain: minVal...maxVal)
        .chartPlotStyle { plotArea in
            plotArea.padding(.trailing, Theme.Sizes.chartTrailingPlotPadding)
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(
                    stroke: StrokeStyle(
                        lineWidth: Theme.Sizes.borderWidth,
                        dash: theme.isEightBit ? [2, 3] : []
                    )
                )
                    .foregroundStyle(theme.chartGridLine)
                AxisValueLabel {
                    if let minDouble = value.as(Double.self) {
                        Text("\(Int(minDouble.rounded()))m")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.chartAxisLabel)
                            .monospacedDigit()
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(
                    stroke: StrokeStyle(
                        lineWidth: Theme.Sizes.borderWidth,
                        dash: theme.isEightBit ? [2, 3] : []
                    )
                )
                    .foregroundStyle(theme.chartGridLine)
                AxisValueLabel {
                    if let bpmDouble = value.as(Double.self) {
                        Text("\(Int(bpmDouble.rounded()))")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.chartAxisLabel)
                            .monospacedDigit()
                    }
                }
            }
        }
        .frame(height: Theme.Sizes.miniChartHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Curva de frequência cardíaca do treino")
        .accessibilityValue("De \(Int(lowest)) a \(Int(highest)) bpm em \(displaySummary.formattedDuration)")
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

    // MARK: - Geocodificação Assíncrona Local (Exclusivamente em Phone/)

    private func resolveLocationNameIfAvailable() async {
        guard let first = routeCoordinates.first else {
            resolvedLocationLabel = nil
            return
        }
        let location = CLLocation(latitude: first.latitude, longitude: first.longitude)
        do {
            let placemarks = try await CLGeocoder().reverseGeocodeLocation(location)
            guard !Task.isCancelled else { return }
            if let placemark = placemarks.first {
                let parts = [placemark.subLocality, placemark.locality]
                    .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                if !parts.isEmpty {
                    resolvedLocationLabel = parts.joined(separator: ", ")
                } else if let area = placemark.administrativeArea, !area.isEmpty {
                    resolvedLocationLabel = area
                }
            }
        } catch {
            // Offline ou sem rede: mantém fallback limpo "Treino ao ar livre"
        }
    }

    // MARK: - Formatters

    private static func kilometers(_ meters: Double) -> String {
        "\(DecimalFormat.string(meters / 1000, digits: 2)) km"
    }

    private static func formatPace(_ paceSecondsPerKm: Double?) -> String? {
        guard let pace = paceSecondsPerKm, pace.isFinite, pace > 0 else { return nil }
        let totalSeconds = Int(pace.rounded())
        let mins = totalSeconds / 60
        let secs = totalSeconds % 60
        return String(format: "%d'%02d\"/km", mins, secs)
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

// MARK: - Full-Bleed GPS Hero Map Subview

private struct WorkoutHeroMapView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.vitalTheme) private var theme

    /// Convertida uma vez: mover o mapa reavalia o `body`, e a rota tem centenas de pontos.
    private let route: [CLLocationCoordinate2D]
    let sportSymbolName: String
    let isSatelliteMap: Bool
    let recenterNonce: Int

    @State private var cameraPosition: MapCameraPosition

    init(
        coordinates: [GeoCoordinate],
        sportSymbolName: String,
        isSatelliteMap: Bool,
        recenterNonce: Int
    ) {
        self.sportSymbolName = sportSymbolName
        self.isSatelliteMap = isSatelliteMap
        self.recenterNonce = recenterNonce
        let route = coordinates.map {
            CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)
        }
        self.route = route
        _cameraPosition = State(initialValue: .region(Self.heroBoundingRegion(for: route)))
    }

    var body: some View {
        Map(position: $cameraPosition) {
            MapPolyline(coordinates: route)
                .stroke(
                    theme.mapRouteStroke,
                    style: StrokeStyle(
                        lineWidth: Theme.Sizes.mapRouteLineWidth,
                        lineCap: .round,
                        lineJoin: .round
                    )
                )

            if let markerCoord = route.first {
                Annotation("Início", coordinate: markerCoord) {
                    ZStack {
                        Circle()
                            .fill(theme.metricHeroLime)
                            .frame(
                                width: Theme.Sizes.workoutMapMarkerSize,
                                height: Theme.Sizes.workoutMapMarkerSize
                            )
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        theme.arcThumbRing,
                                        lineWidth: Theme.Sizes.workoutMapMarkerBorderWidth
                                    )
                            )
                            .shadow(
                                color: theme.metricHeroLime.opacity(Theme.Sizes.arcThumbShadowOpacity),
                                radius: Theme.Sizes.workoutMapMarkerGlowRadius,
                                x: 0,
                                y: 0
                            )

                        VitalSymbol(sportSymbolName)
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(theme.onHeroLime)
                    }
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(isSatelliteMap ? .hybrid(elevation: .realistic) : .standard(elevation: .realistic))
        .onChange(of: recenterNonce) { _, _ in
            let targetRegion = Self.heroBoundingRegion(for: route)
            if reduceMotion {
                cameraPosition = .region(targetRegion)
            } else {
                withAnimation(.spring(response: Theme.Sizes.ringSpringResponse, dampingFraction: 1.0)) {
                    cameraPosition = .region(targetRegion)
                }
            }
        }
    }

    private static func heroBoundingRegion(for coords: [CLLocationCoordinate2D]) -> MKCoordinateRegion {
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

        let latDelta = max(
            Theme.Sizes.mapMinimumSpanDelta,
            (maxLat - minLat) * Theme.Sizes.workoutMapRegionPaddingFactor
        )
        let lonDelta = max(
            Theme.Sizes.mapMinimumSpanDelta,
            (maxLon - minLon) * Theme.Sizes.workoutMapRegionPaddingFactor
        )

        let shiftedCenterLat = ((minLat + maxLat) / 2.0) - (latDelta * Theme.Sizes.workoutMapRegionVerticalShiftFactor)
        let center = CLLocationCoordinate2D(
            latitude: shiftedCenterLat,
            longitude: (minLon + maxLon) / 2.0
        )

        return MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
        )
    }
}
