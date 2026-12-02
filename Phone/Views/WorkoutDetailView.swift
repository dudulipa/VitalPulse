import Charts
import CoreLocation
import MapKit
import SwiftUI

struct WorkoutDetailView: View {
    @Bindable var appState: AppState
    let workout: RawWorkoutSummary

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var isSatelliteMap: Bool = false
    @State private var mapRecenterNonce: Int = 0
    @State private var resolvedLocationLabel: String?

    private struct DetailMetricCell: Identifiable {
        let id: String
        let label: String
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
        Theme.Colors.sportAccent(for: displaySummary.activityTypeCode)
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
        .background(Theme.Colors.background.ignoresSafeArea())
        .presentationCornerRadius(Theme.Radius.sheet)
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.selection, trigger: isSatelliteMap)
        .task(id: "\(workout.id.uuidString)-\(appState.userGoals.maxHeartRateBpm)") {
            await appState.loadWorkoutDetail(for: workout)
        }
        .task(id: geocodeTaskKey) {
            await resolveLocationNameIfAvailable()
        }
    }

    // MARK: - A) Composição Hero Full-Bleed no Topo (Mapa GPS ou Hero Atmosférico Indoor)

    private var workoutHeroSection: some View {
        ZStack {
            // 1. Fundo: Mapa GPS full-bleed quando há rota, ou Hero Atmosférico para treino Indoor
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

            // 2. Proteção superior sutil para os botões translúcidos
            VStack(spacing: 0) {
                Theme.Colors.heroTopScrim(for: colorScheme)
                    .frame(height: Theme.Sizes.workoutHeroTopScrimHeight)
                    .allowsHitTesting(false)
                Spacer(minLength: 0)
            }

            // 3. Degradê de fusão na metade inferior até Theme.Colors.background
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Theme.Colors.heroBottomScrim()
                    .frame(height: Theme.Sizes.workoutHeroBottomScrimHeight)
                    .allowsHitTesting(false)
            }

            // 4. Botões flutuantes translúcidos no topo + Overlay tipográfico na base esquerda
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
        HStack(alignment: .center, spacing: Theme.Spacing.xs) {
            Button {
                dismiss()
            } label: {
                VitalSymbol("xmark")
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.heroFloatingButtonForeground)
                    .frame(
                        width: Theme.Sizes.heroFloatingButtonSize,
                        height: Theme.Sizes.heroFloatingButtonSize
                    )
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(
                                Theme.Colors.heroFloatingButtonBorder,
                                lineWidth: Theme.Sizes.borderWidth
                            )
                    )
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
                            .foregroundStyle(Theme.Colors.heroFloatingButtonForeground)
                            .frame(
                                width: Theme.Sizes.heroFloatingButtonSize,
                                height: Theme.Sizes.heroFloatingButtonSize
                            )
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        Theme.Colors.heroFloatingButtonBorder,
                                        lineWidth: Theme.Sizes.borderWidth
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Recentralizar rota no mapa")

                    Button {
                        isSatelliteMap.toggle()
                    } label: {
                        VitalSymbol(isSatelliteMap ? "map.fill" : "globe.americas.fill")
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(Theme.Colors.heroFloatingButtonForeground)
                            .frame(
                                width: Theme.Sizes.heroFloatingButtonSize,
                                height: Theme.Sizes.heroFloatingButtonSize
                            )
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        Theme.Colors.heroFloatingButtonBorder,
                                        lineWidth: Theme.Sizes.borderWidth
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isSatelliteMap ? "Alternar para mapa padrão" : "Alternar para mapa satélite")
                }
            }
        }
    }

    private var indoorAtmosphericHero: some View {
        ZStack {
            Theme.Colors.indoorHeroBackground(for: sportColor, colorScheme: colorScheme)

            // Anéis geométricos concêntricos sutis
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

            // Brilho ambiente suave atrás do emblema central
            Circle()
                .fill(Theme.Colors.heroAmbientGlow(for: sportColor, colorScheme: colorScheme))
                .frame(
                    width: Theme.Sizes.indoorHeroRingMiddleSize,
                    height: Theme.Sizes.indoorHeroRingMiddleSize
                )
                .offset(y: Theme.Sizes.indoorHeroEmblemOffsetY)

            // Emblema circular luminoso central com ícone do esporte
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
            // 1. Linha discreta de local/tipo
            HStack(spacing: Theme.Spacing.xxs) {
                VitalSymbol(isOutdoor ? "location.fill" : s.sportSymbolName)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(isOutdoor ? Theme.Colors.metricHeroLime : sportColor)

                Text(isOutdoor ? (resolvedLocationLabel ?? "Treino ao ar livre") : "Treino Indoor")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.heroOverlaySecondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            }

            // 2. Título do Esporte em destaque grande e negrito
            Text(s.activityName)
                .font(Theme.Typography.largeTitle)
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)

            // 3. Métrica Principal Sobreposta (Distância em verde-lima OU Calorias Ativas em rosa-coral)
            if let dist = s.distanceMeters, dist > 0 {
                Text(Self.formatDistance(dist))
                    .font(Theme.Typography.workoutHeroMetric)
                    .foregroundStyle(Theme.Colors.metricHeroLime)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            } else if let kcal = s.activeEnergyKcal {
                Text("\(Self.formatInt(Int(kcal.rounded()))) kcal")
                    .font(Theme.Typography.workoutHeroMetric)
                    .foregroundStyle(Theme.Colors.metricCalories)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            } else {
                Text(s.formattedDuration)
                    .font(Theme.Typography.workoutHeroMetric)
                    .foregroundStyle(Theme.Colors.metricTime)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            }

            // 4. Data, intervalo de horário e fonte com ícone do relógio
            HStack(spacing: Theme.Spacing.xs) {
                Text("\(Self.formatDateOnly(s.startDate)) • \(Self.formatTime(s.startDate))–\(Self.formatTime(s.endDate))")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.heroOverlaySecondaryText)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)

                Text("•")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)

                HStack(spacing: Theme.Spacing.xxs) {
                    VitalSymbol("applewatch")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                    Text(s.sourceName)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.heroOverlaySecondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }
            }
            .padding(.top, Theme.Spacing.xxs)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: - B) Quadros de Dados Totais ("Detalhes do Treino") em Grade Colorida de 2 Colunas

    private var detailsGridSection: some View {
        let cells = buildDetailMetricCells()

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Detalhes do Treino")
                .font(Theme.Typography.headline)
                .foregroundStyle(Theme.Colors.textPrimary)

            LazyVGrid(columns: detailGridColumns, spacing: Theme.Spacing.sm) {
                ForEach(cells) { cell in
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        Text(cell.label)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(Theme.Sizes.minScaleFactor)

                        Text(cell.value)
                            .font(Theme.Typography.workoutDetailValue)
                            .foregroundStyle(cell.accent)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                    }
                    .frame(
                        maxWidth: .infinity,
                        minHeight: Theme.Sizes.workoutGridTileMinHeight,
                        alignment: .leading
                    )
                    .padding(.horizontal, Theme.Spacing.sm)
                    .padding(.vertical, Theme.Spacing.xs)
                    .background(Theme.Colors.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous)
                            .strokeBorder(
                                Theme.Colors.tintedCardBorder(for: cell.accent, colorScheme: colorScheme),
                                lineWidth: Theme.Sizes.borderWidth
                            )
                    )
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(cell.label)
                    .accessibilityValue(cell.value)
                }
            }
            .padding(Theme.Spacing.md)
            .vitalGroupedContainer(cornerRadius: Theme.Radius.grouped)
        }
    }

    private func buildDetailMetricCells() -> [DetailMetricCell] {
        let s = displaySummary
        var cells: [DetailMetricCell] = [
            DetailMetricCell(
                id: "duration",
                label: "Tempo de Treino",
                value: s.formattedDuration,
                accent: Theme.Colors.metricTime
            )
        ]

        if let dist = s.distanceMeters, dist > 0 {
            cells.append(
                DetailMetricCell(
                    id: "distance",
                    label: "Distância",
                    value: Self.formatDistance(dist),
                    accent: Theme.Colors.metricDistance
                )
            )
        }

        cells.append(
            DetailMetricCell(
                id: "calories",
                label: "Calorias Ativas",
                value: s.activeEnergyKcal.map { "\(Self.formatInt(Int($0.rounded()))) kcal" } ?? "--",
                accent: Theme.Colors.metricCalories
            )
        )

        if let avgHR = s.avgHeartRateBpm {
            cells.append(
                DetailMetricCell(
                    id: "avg_hr",
                    label: "FC Média",
                    value: "\(Int(avgHR.rounded())) bpm",
                    accent: Theme.Colors.metricHeartRate
                )
            )
        }

        if let maxHR = s.maxHeartRateBpm {
            cells.append(
                DetailMetricCell(
                    id: "max_hr",
                    label: "FC Máxima",
                    value: "\(Int(maxHR.rounded())) bpm",
                    accent: Theme.Colors.metricCalories
                )
            )
        }

        if let dist = s.distanceMeters, dist > 0, let pace = Self.formatPace(s.paceSecondsPerKm) {
            cells.append(
                DetailMetricCell(
                    id: "pace",
                    label: "Ritmo Médio",
                    value: pace,
                    accent: Theme.Colors.metricDistance
                )
            )
        }

        if let elevation = activeDetail?.elevationGainMeters, elevation > 0 {
            cells.append(
                DetailMetricCell(
                    id: "elevation",
                    label: "Ganho de Elevação",
                    value: "\(Self.formatInt(Int(elevation.rounded()))) m",
                    accent: Theme.Colors.metricHeroLime
                )
            )
        }

        if let recovery = activeDetail?.heartRateRecoveryBpm {
            cells.append(
                DetailMetricCell(
                    id: "recovery",
                    label: "Recuperação (1 min)",
                    value: String(format: "-%.0f bpm", recovery),
                    accent: Theme.Colors.metricHeroLime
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
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                let badgeTint = baseline.hasBaseline ? Theme.Colors.metricHRV : Theme.Colors.metricFatigue
                Text(baseline.hasBaseline ? "\(baseline.sampleWorkoutCount) treinos (90d)" : "Sem baseline")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(badgeTint)
                    .padding(.horizontal, Theme.Spacing.xs)
                    .padding(.vertical, Theme.Spacing.xxs)
                    .background(badgeTint.opacity(Theme.Sizes.badgeSoftBackgroundOpacity))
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
                                .font(Theme.Typography.captionBold)
                                .foregroundStyle(row.deltaColor)
                                .monospacedDigit()
                                .padding(.horizontal, Theme.Spacing.xs)
                                .padding(.vertical, Theme.Spacing.xxs)
                                .background(row.deltaColor.opacity(Theme.Sizes.badgeSoftBackgroundOpacity))
                                .clipShape(Capsule())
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
            return delta > 0 ? Theme.Colors.metricHRV : Theme.Colors.metricFatigue
        } else {
            return delta > 0 ? Theme.Colors.metricFatigue : Theme.Colors.metricHRV
        }
    }

    // MARK: - C2) Zonas Cardíacas (Z1–Z5) em Barras Pílula Vibrantes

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
                Circle()
                    .fill(color)
                    .frame(width: Theme.Sizes.accentDotSize, height: Theme.Sizes.accentDotSize)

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
                    .foregroundStyle(fraction > 0 ? color : Theme.Colors.textSecondary)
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
                    if fraction > 0 {
                        Capsule()
                            .fill(color)
                            .frame(
                                width: max(Theme.Sizes.zoneBarHeight, geo.size.width * fraction),
                                height: Theme.Sizes.zoneBarHeight
                            )
                            .shadow(
                                color: color.opacity(Theme.Sizes.zoneBarGlowOpacity),
                                radius: Theme.Sizes.zoneBarGlowRadius,
                                x: 0,
                                y: 0
                            )
                    }
                }
            }
            .frame(height: Theme.Sizes.zoneBarHeight)
        }
    }

    // MARK: - C3) Curva de FC & Recuperação Pós-Treino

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
                            .foregroundStyle(Theme.Colors.metricHeroLime)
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
                .foregroundStyle(Theme.Colors.hrCurveAreaGradient())

                LineMark(
                    x: .value("Minuto", point.minute),
                    y: .value("FC", point.bpm)
                )
                .interpolationMethod(.catmullRom)
                .lineStyle(StrokeStyle(lineWidth: Theme.Sizes.chartLineWidth, lineCap: .round, lineJoin: .round))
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

    private static let dateOnlyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "dd MMM yyyy"
        return f
    }()

    private static let timeOnlyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "HH:mm"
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

    private static func formatDateOnly(_ date: Date) -> String {
        dateOnlyFormatter.string(from: date).replacingOccurrences(of: ".", with: "")
    }

    private static func formatTime(_ date: Date) -> String {
        timeOnlyFormatter.string(from: date)
    }

    private static func formatInt(_ value: Int) -> String {
        intFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    private static func formatDistance(_ meters: Double) -> String {
        let km = meters / 1000.0
        let formatted = distanceFormatter.string(from: NSNumber(value: km)) ?? String(format: "%.2f", km)
        return "\(formatted) km"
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

    let coordinates: [GeoCoordinate]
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
        self.coordinates = coordinates
        self.sportSymbolName = sportSymbolName
        self.isSatelliteMap = isSatelliteMap
        self.recenterNonce = recenterNonce
        let clCoords = coordinates.map {
            CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)
        }
        _cameraPosition = State(initialValue: .region(Self.heroBoundingRegion(for: clCoords)))
    }

    var body: some View {
        let clCoords = coordinates.map {
            CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)
        }

        Map(position: $cameraPosition) {
            MapPolyline(coordinates: clCoords)
                .stroke(
                    Theme.Colors.mapRouteStroke,
                    style: StrokeStyle(
                        lineWidth: Theme.Sizes.mapRouteLineWidth,
                        lineCap: .round,
                        lineJoin: .round
                    )
                )

            if let markerCoord = clCoords.first {
                Annotation("Início", coordinate: markerCoord) {
                    ZStack {
                        Circle()
                            .fill(Theme.Colors.metricHeroLime)
                            .frame(
                                width: Theme.Sizes.workoutMapMarkerSize,
                                height: Theme.Sizes.workoutMapMarkerSize
                            )
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        Theme.Colors.arcThumbRing,
                                        lineWidth: Theme.Sizes.workoutMapMarkerBorderWidth
                                    )
                            )
                            .shadow(
                                color: Theme.Colors.metricHeroLime.opacity(Theme.Sizes.arcThumbShadowOpacity),
                                radius: Theme.Sizes.workoutMapMarkerGlowRadius,
                                x: 0,
                                y: 0
                            )

                        VitalSymbol(sportSymbolName)
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(Theme.Colors.onHeroLime)
                    }
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(isSatelliteMap ? .hybrid(elevation: .realistic) : .standard(elevation: .realistic))
        .onChange(of: recenterNonce) { _, _ in
            let targetRegion = Self.heroBoundingRegion(for: clCoords)
            if reduceMotion {
                cameraPosition = .region(targetRegion)
            } else {
                withAnimation(.spring(response: Theme.Sizes.ringSpringResponse, dampingFraction: 1.0)) {
                    cameraPosition = .region(targetRegion)
                }
            }
        }
    }

    /// Calcula a região enquadrando toda a rota GPS na porção superior-central do Hero,
    /// deslocando levemente o centro para o sul para não ficar coberta pelo texto inferior.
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
