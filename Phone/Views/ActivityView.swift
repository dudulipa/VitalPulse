import SwiftUI

struct ActivityView: View {
    @Bindable var appState: AppState
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var summaryColumns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible(), spacing: Theme.Spacing.xs)]
        }
        return [GridItem(.adaptive(minimum: Theme.Sizes.minCompactColumnWidth), spacing: Theme.Spacing.xs)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            headerSection
            periodSelector
            periodSummaryCard
            workoutsListCard
        }
        .sensoryFeedback(.selection, trigger: appState.selectedActivityPeriod)
        .task(id: appState.activityReloadKey) {
            await appState.loadActivityWorkouts()
        }
        .sheet(item: $appState.selectedWorkoutForDetail) { workout in
            WorkoutDetailView(appState: appState, workout: workout)
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text("Activity")
                    .font(Theme.Typography.largeTitle)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text("Treinos, baseline por esporte, GPS e zonas Z1–Z5")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            Spacer(minLength: Theme.Spacing.xs)

            if appState.isLoadingActivityWorkouts {
                ProgressView()
                    .tint(Theme.Colors.accent)
            }
        }
    }

    // MARK: - Filtro de Período

    private var periodSelector: some View {
        VitalGlassContainer {
            HStack(spacing: Theme.Spacing.xxs) {
                ForEach(ActivityPeriodFilter.allCases) { period in
                    let isSelected = period == appState.selectedActivityPeriod
                    Button {
                        appState.selectedActivityPeriod = period
                    } label: {
                        Text(period.rawValue)
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(
                                isSelected ? Theme.Colors.textPrimary : Theme.Colors.textSecondary
                            )
                            .lineLimit(1)
                            .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Theme.Spacing.xs)
                            .padding(.horizontal, Theme.Spacing.xxs)
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(VitalTheme.Palette.dockActivePillFill)
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(Theme.Spacing.xxs)
            .vitalLiquidGlass(in: Capsule(), interactive: true)
        }
    }

    // MARK: - Resumo Compacto do Período

    private var periodSummaryCard: some View {
        let workouts = appState.activityWorkouts
        let totalDurationMinutes = Int(
            (workouts.reduce(0.0) { $0 + $1.durationSeconds } / 60.0).rounded()
        )
        let totalKcal = Int(
            workouts.compactMap(\.activeEnergyKcal).reduce(0.0, +).rounded()
        )

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.xs) {
                Text("Resumo (\(appState.selectedActivityPeriod.rawValue))")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Text(appState.modeLabel)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(
                        appState.isMockMode
                            ? Theme.Colors.mockBadgeForeground
                            : Theme.Colors.liveBadgeForeground
                    )
                    .padding(.horizontal, Theme.Spacing.xs)
                    .padding(.vertical, Theme.Spacing.xxs)
                    .background(
                        appState.isMockMode
                            ? Theme.Colors.mockBadgeBackground
                            : Theme.Colors.liveBadgeBackground
                    )
                    .clipShape(Capsule())
            }

            LazyVGrid(columns: summaryColumns, spacing: Theme.Spacing.sm) {
                summaryTile(
                    title: "Treinos",
                    value: "\(workouts.count)",
                    icon: "figure.run",
                    tint: Theme.Colors.metricDistance,
                    historyMetric: .workoutCount
                )
                summaryTile(
                    title: "Tempo",
                    value: DurationFormatter.formatHoursMinutes(totalMinutes: totalDurationMinutes),
                    icon: "clock.fill",
                    tint: Theme.Colors.metricTime,
                    historyMetric: .workoutDuration
                )
                summaryTile(
                    title: "Calorias",
                    value: "\(Self.formatInt(totalKcal)) kcal",
                    icon: "flame.fill",
                    tint: Theme.Colors.metricCalories,
                    historyMetric: .workoutActiveCalories
                )
            }
        }
    }

    private func summaryTile(
        title: String,
        value: String,
        icon: String,
        tint: Color,
        historyMetric: HistoryMetricKind
    ) -> some View {
        Button {
            appState.openHistory(for: historyMetric)
        } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                HStack(spacing: Theme.Spacing.xxs) {
                    VitalSymbol(icon)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(tint)
                    Text(title)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }

                Text(value)
                    .font(Theme.Typography.headline)
                    .foregroundStyle(tint)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            }
            .vitalTintedCardStyle(
                tint: tint,
                horizontalPadding: Theme.Spacing.sm,
                verticalPadding: Theme.Spacing.cardVertical,
                cornerRadius: Theme.Radius.card
            )
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) no período")
        .accessibilityValue(value)
        .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
    }

    // MARK: - Lista de Treinos (Linhas Agrupadas Modernas)

    private var workoutsListCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.xs) {
                Text("Treinos Recentes")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Text("\(appState.activityWorkouts.count) registro(s)")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .monospacedDigit()
            }

            if appState.isLoadingActivityWorkouts && appState.activityWorkouts.isEmpty {
                LoadingStateView(
                    message: "Carregando treinos do período...",
                    cardCount: 2
                )
            } else if appState.activityWorkouts.isEmpty {
                VitalEmptyStateView(
                    icon: "figure.run.circle",
                    title: "Nenhum treino em \(appState.selectedActivityPeriod.rawValue)",
                    message: "Nenhum treino foi registrado no Apple Saúde durante esta janela. Tente ampliar o filtro ou verifique as permissões.",
                    actionTitle: appState.selectedActivityPeriod == .all ? "Recarregar" : "Ver Tudo",
                    actionIcon: appState.selectedActivityPeriod == .all ? "arrow.clockwise" : "calendar",
                    action: {
                        if appState.selectedActivityPeriod == .all {
                            Task { await appState.refreshCurrentTab() }
                        } else {
                            appState.selectedActivityPeriod = .all
                        }
                    }
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(appState.activityWorkouts.enumerated()), id: \.element.id) { index, workout in
                        workoutRowButton(workout)
                        if index < appState.activityWorkouts.count - 1 {
                            VitalHairlineDivider(leadingInset: Theme.Spacing.dividerLeadingInset)
                        }
                    }
                }
                .vitalGroupedContainer(cornerRadius: Theme.Radius.grouped)
            }
        }
    }

    private func workoutRowButton(_ workout: RawWorkoutSummary) -> some View {
        let sportColor = Theme.Colors.sportAccent(for: workout.activityTypeCode)

        return Button {
            appState.selectedWorkoutForDetail = workout
        } label: {
            HStack(spacing: Theme.Spacing.sm) {
                VitalSymbol(workout.sportSymbolName)
                    .font(Theme.Typography.headline)
                    .foregroundStyle(sportColor)
                    .frame(
                        width: Theme.Sizes.iconButtonDiameter,
                        height: Theme.Sizes.iconButtonDiameter
                    )
                    .background(sportColor.opacity(Theme.Sizes.sportBadgeBackgroundOpacity))
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    HStack(spacing: Theme.Spacing.xs) {
                        Text(workout.activityName)
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .lineLimit(1)

                        gpsBadge(hasGPS: workout.hasGPSRoute, sportColor: sportColor)
                    }

                    Text(Self.formatWorkoutDate(workout.startDate))
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .monospacedDigit()

                    HStack(spacing: Theme.Spacing.sm) {
                        if let dist = workout.distanceMeters, dist > 0 {
                            Label(Self.formatDistance(dist), vitalSymbol: "point.topleft.down.curvedto.point.bottomright.up")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Colors.metricDistance)
                                .monospacedDigit()
                        }

                        if let avgHR = workout.avgHeartRateBpm {
                            Label("\(Int(avgHR.rounded())) bpm", vitalSymbol: "heart.fill")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Colors.metricHeartRate)
                                .monospacedDigit()
                        }
                    }
                }

                Spacer(minLength: Theme.Spacing.xs)

                VStack(alignment: .trailing, spacing: Theme.Spacing.xxs) {
                    Text(workout.formattedDuration)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .monospacedDigit()
                        .lineLimit(1)

                    if let kcal = workout.activeEnergyKcal {
                        Text("\(Self.formatInt(Int(kcal.rounded()))) kcal")
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(Theme.Colors.metricCalories)
                            .monospacedDigit()
                            .lineLimit(1)
                    } else {
                        Text("-- kcal")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                }

                VitalSymbol("chevron.right")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            .padding(.horizontal, Theme.Spacing.cardHorizontal)
            .padding(.vertical, Theme.Spacing.rowVertical)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(workout.activityName), \(Self.formatWorkoutDate(workout.startDate))")
        .accessibilityValue("Duração \(workout.formattedDuration), \(workout.hasGPSRoute ? "com GPS" : "treino indoor")")
        .accessibilityHint("Toque para ver mapa GPS, zonas cardíacas e baseline do esporte")
    }

    private func gpsBadge(hasGPS: Bool, sportColor: Color) -> some View {
        let fgColor = hasGPS ? Theme.Colors.metricHeroLime : sportColor
        let bgColor = hasGPS
            ? Theme.Colors.metricHeroLime.opacity(Theme.Sizes.badgeSoftBackgroundOpacity)
            : sportColor.opacity(Theme.Sizes.badgeSoftBackgroundOpacity)
        return Text(hasGPS ? "GPS" : "Indoor")
            .font(Theme.Typography.captionBold)
            .foregroundStyle(fgColor)
            .padding(.horizontal, Theme.Spacing.xs)
            .padding(.vertical, Theme.Spacing.xxs)
            .background(bgColor)
            .clipShape(Capsule())
    }

    // MARK: - Formatters

    private static let dateTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "dd MMM • HH:mm"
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

    private static func formatWorkoutDate(_ date: Date) -> String {
        dateTimeFormatter.string(from: date).replacingOccurrences(of: ".", with: "")
    }

    private static func formatInt(_ value: Int) -> String {
        intFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    private static func formatDistance(_ meters: Double) -> String {
        let km = meters / 1000.0
        let formatted = distanceFormatter.string(from: NSNumber(value: km)) ?? String(format: "%.2f", km)
        return "\(formatted) km"
    }
}
