import SwiftUI

struct ActivityView: View {
    @Bindable var appState: AppState
    @Bindable var assistant: HealthAssistant
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.vitalTheme) private var theme
    @State private var coachService = WeeklyActivityCoachSummaryService()
    @State private var isReloadingCoach = false

    private static let summarySectionID = "activity_summary_section"

    private var summaryColumns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible(), spacing: Theme.Spacing.xs)]
        }
        return Array(repeating: GridItem(.flexible(), spacing: Theme.Spacing.xs), count: 3)
    }

    var body: some View {
        ScrollViewReader { proxy in
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                headerSection

                ActivityCoachStageView(
                    text: hasNoReadableWorkouts
                        ? "Não consegui ler seus treinos no Saúde agora. Toque em atualizar para tentar de novo."
                        : coachService.text,
                    isPlaceholder: coachService.source == .placeholder && !hasNoReadableWorkouts,
                    isGenerating: coachService.isGenerating || isReloadingCoach,
                    onRefresh: {
                        appState.playEightBitSound(.tap)
                        Task { await reloadCoach() }
                    },
                    onOpenChat: openCoachChat
                )
                .padding(.horizontal, -Theme.Spacing.md)
                .padding(.vertical, -Theme.Spacing.xs)

                PeriodPicker(
                    options: ActivityPeriodFilter.allCases,
                    selection: appState.selectedActivityPeriod,
                    title: \.rawValue
                ) { period in
                    appState.playEightBitSound(.tap)
                    appState.selectedActivityPeriod = period
                }
                periodSummaryCard
                    .id(Self.summarySectionID)
                workoutsListCard
                    .padding(.bottom, 28)
            }
            .sensoryFeedback(.selection, trigger: appState.selectedActivityPeriod)
            .task(id: appState.activityReloadKey) {
                await appState.loadActivityWorkouts()
                guard !Task.isCancelled else { return }
                refreshCoach(force: false)
                scrollToListIfRequested(proxy)
            }
            .onChange(of: appState.activityWorkouts) { _, _ in
                refreshCoach(force: false)
            }
            .onChange(of: appState.activityStatusRecord) { _, _ in
                refreshCoach(force: false)
            }
            .sheet(item: $appState.selectedWorkoutForDetail) { workout in
                WorkoutDetailView(appState: appState, workout: workout)
                    .vitalAppearance(appState.selectedTheme)
            }
        }
    }

    // MARK: - Coach IA

    /// Sem lista na tela e com erro de leitura: "nenhum treino na semana" seria uma afirmação falsa.
    private var hasNoReadableWorkouts: Bool {
        appState.activityWorkouts.isEmpty && appState.activityWorkoutsError != nil
    }

    private func reloadCoach() async {
        guard !isReloadingCoach else { return }
        isReloadingCoach = true
        defer { isReloadingCoach = false }
        await appState.loadActivityWorkouts(force: true)
        refreshCoach(force: true)
    }

    private func refreshCoach(force: Bool) {
        let isFirstLoad = appState.isLoadingActivityWorkouts && appState.activityWorkouts.isEmpty
        guard !isFirstLoad, !hasNoReadableWorkouts else { return }
        let digest = WeeklyActivityDigest.build(
            workouts: appState.activityWorkouts,
            referenceDate: Date(),
            status: appState.activityStatusRecord.effectiveStatus(on: Date())
        )
        coachService.update(
            digest: digest,
            isMock: appState.isMockMode,
            assistant: assistant,
            force: force,
            canReleaseLocalModel: { [appState] in !appState.isAssistantSheetPresented }
        )
    }

    private func openCoachChat() {
        guard let seed = coachService.chatSeed else { return }
        appState.openCoachChat(with: seed)
    }

    private func scrollToListIfRequested(_ proxy: ScrollViewProxy) {
        guard appState.shouldScrollActivityToList, !appState.activityWorkouts.isEmpty else { return }
        appState.shouldScrollActivityToList = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            withAnimation(.easeInOut(duration: 0.25)) {
                proxy.scrollTo(Self.summarySectionID, anchor: .top)
            }
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text("Activity")
                    .vitalFont(.screenTitle)
                    .foregroundStyle(theme.textPrimary)
                Text("Treinos, baseline por esporte, GPS e zonas Z1–Z5")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
            }

            Spacer(minLength: Theme.Spacing.xs)

            if appState.isLoadingActivityWorkouts {
                if theme.isEightBit {
                    PixelSpriteView(.stateLoading, size: 22)
                } else {
                    ProgressView()
                        .tint(theme.accent)
                }
            }
        }
    }

    // MARK: - Resumo do Período (3 cards hero)

    private var periodSummaryCard: some View {
        let totals = appState.activityTotals

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
                Text("Resumo (\(appState.activityWorkoutsPeriod.rawValue))")
                    .vitalFont(.sectionHeader)
                    .foregroundStyle(theme.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                dataSourceIndicator
            }

            LazyVGrid(columns: summaryColumns, spacing: Theme.Spacing.xs) {
                ActivitySummaryHeroCard(
                    title: "Treinos",
                    value: "\(totals.count)",
                    unit: nil,
                    caption: totals.count == 0 ? "sem treinos" : weeklyAverageText,
                    icon: "figure.run",
                    pixelAsset: .iconDumbbell,
                    tint: theme.metricDistance
                ) {
                    appState.openHistory(for: .workoutCount)
                }
                ActivitySummaryHeroCard(
                    title: "Tempo",
                    value: DurationFormatter.formatHoursMinutes(totalMinutes: totals.minutes),
                    unit: nil,
                    caption: totals.count == 0 ? "--" : "\(DurationFormatter.formatHoursMinutes(totalMinutes: totals.minutesPerSession))/sessão",
                    icon: "clock.fill",
                    pixelAsset: .iconTimer,
                    tint: theme.metricTime
                ) {
                    appState.openHistory(for: .workoutDuration)
                }
                ActivitySummaryHeroCard(
                    title: "Calorias",
                    value: DecimalFormat.string(totals.activeKcal),
                    unit: "kcal",
                    caption: totals.kcalPerSession.map { "\(DecimalFormat.string($0)) kcal/sessão" } ?? "--",
                    icon: "flame.fill",
                    pixelAsset: .iconFlame,
                    tint: theme.metricCalories
                ) {
                    appState.openHistory(for: .workoutActiveCalories)
                }
            }
        }
    }

    private var dataSourceIndicator: some View {
        let isMock = appState.isMockMode
        return HStack(spacing: 5) {
            Circle()
                .fill(isMock ? theme.activityDemoDot : theme.activityLiveDot)
                .frame(width: 6, height: 6)
            Text(isMock ? "Demo" : "HealthKit")
                .font(.caption2.weight(.medium))
                .foregroundStyle(theme.activityTertiaryText)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isMock ? "Fonte: dados de demonstração" : "Fonte: Apple Saúde")
    }

    private var weeklyAverageText: String {
        let days: Int
        if let window = appState.activityWorkoutsPeriod.dayWindow {
            days = window
        } else {
            let oldest = appState.activityWorkouts.map(\.startDate).min() ?? Date()
            days = max(7, Calendar.current.dateComponents([.day], from: oldest, to: Date()).day ?? 7)
        }
        let perWeek = Double(appState.activityTotals.count) * 7 / Double(days)
        let oneDecimal = (perWeek * 10).rounded() / 10
        let digits = perWeek >= 10 || oneDecimal == oneDecimal.rounded() ? 0 : 1
        return "~\(DecimalFormat.string(perWeek, digits: digits))/sem"
    }

    // MARK: - Treinos Recentes

    private var workoutsListCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
                Text("Treinos Recentes")
                    .vitalFont(.sectionHeader)
                    .foregroundStyle(theme.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                let count = appState.activityWorkouts.count
                Text(count == 1 ? "1 registro" : "\(count) registros")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(theme.activityTertiaryText)
                    .monospacedDigit()
            }

            if let error = appState.activityWorkoutsError {
                VitalErrorBannerView(
                    title: "Não foi possível ler os treinos",
                    message: error,
                    onRetry: { Task { await reloadCoach() } }
                )
            }

            if appState.isLoadingActivityWorkouts && appState.activityWorkouts.isEmpty {
                LoadingStateView(
                    message: "Carregando treinos do período...",
                    cardCount: 2
                )
            } else if hasNoReadableWorkouts {
                EmptyView()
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
                // "Tudo" pode ter anos de treinos: só as linhas visíveis são montadas.
                LazyVStack(spacing: 0) {
                    ForEach(appState.activityWorkouts) { workout in
                        workoutRowButton(workout)
                        if workout.id != appState.activityWorkouts.last?.id {
                            VitalHairlineDivider(leadingInset: Self.rowDividerInset)
                        }
                    }
                }
                .vitalGroupedContainer()
            }
        }
    }

    private static let sportBadgeDiameter: CGFloat = 44
    private static let rowDividerInset: CGFloat = Theme.Spacing.cardHorizontal + sportBadgeDiameter + Theme.Spacing.sm

    private func workoutRowButton(_ workout: RawWorkoutSummary) -> some View {
        let sportColor = theme.activitySportBadgeColor(for: workout.activityTypeCode)

        return Button {
            appState.selectedWorkoutForDetail = workout
        } label: {
            HStack(alignment: .center, spacing: Theme.Spacing.sm) {
                ZStack {
                    theme.pillShape
                        .fill(sportColor.opacity(theme.mode == .light ? 0.14 : 0.20))
                    theme.pillShape
                        .strokeBorder(
                            theme.isEightBit ? theme.pixelInnerHighlight : sportColor.opacity(0.22),
                            lineWidth: theme.isEightBit ? 1.5 : 0.5
                        )
                    ThemedIcon(
                        sfSymbol: workout.sportSymbolName,
                        pixelAsset: PixelAsset.forSymbol(workout.sportSymbolName) ?? .iconDumbbell,
                        size: 24,
                        sfSize: 19,
                        weight: .semibold,
                        hierarchical: true
                    )
                    .foregroundStyle(sportColor)
                }
                .frame(width: Self.sportBadgeDiameter, height: Self.sportBadgeDiameter)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: Theme.Spacing.xs) {
                        Text(workout.activityName)
                            .vitalFont(.cardTitle)
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(1)
                        environmentPill(isOutdoor: workout.hasGPSRoute, sportColor: sportColor)
                    }

                    HStack(spacing: Theme.Spacing.xs) {
                        Text(DateFormat.dayMonthTime.string(from: workout.startDate))
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        if let avgHR = workout.avgHeartRateBpm {
                            HStack(spacing: 3) {
                                ThemedIcon(
                                    sfSymbol: "heart.fill",
                                    pixelAsset: .iconHeart,
                                    size: 11,
                                    sfSize: 8,
                                    weight: .bold
                                )
                                Text("\(Int(avgHR.rounded())) bpm")
                                    .vitalFont(.microLabel)
                                    .monospacedDigit()
                            }
                            .foregroundStyle(theme.metricHeartRate)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                theme.metricHeartRate.opacity(0.12),
                                in: theme.pillShape
                            )
                            .lineLimit(1)
                            .fixedSize()
                        }
                    }
                }

                Spacer(minLength: Theme.Spacing.xxs)

                VStack(alignment: .trailing, spacing: 3) {
                    Text(workout.formattedDuration)
                        .vitalFont(.compactMetricValue)
                        .foregroundStyle(theme.textPrimary)
                        .monospacedDigit()
                        .lineLimit(1)

                    if let kcal = workout.activeEnergyKcal {
                        Text("\(DecimalFormat.string(Int(kcal.rounded()))) kcal")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.metricCalories.opacity(0.85))
                            .monospacedDigit()
                            .lineLimit(1)
                    } else {
                        Text("-- kcal")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.activityTertiaryText)
                    }
                }
                .fixedSize()

                Image(systemName: "chevron.right")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.activityTertiaryText.opacity(0.7))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Theme.Spacing.cardHorizontal)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(workout.activityName), \(DateFormat.dayMonthTime.string(from: workout.startDate))")
        .accessibilityValue("Duração \(workout.formattedDuration), \(workout.hasGPSRoute ? "outdoor com GPS" : "treino indoor")")
        .accessibilityHint("Toque para ver mapa GPS, zonas cardíacas e baseline do esporte")
    }

    private func environmentPill(isOutdoor: Bool, sportColor: Color) -> some View {
        Text(isOutdoor ? "Outdoor" : "Indoor")
            .vitalFont(.microLabel)
            .foregroundStyle(isOutdoor ? theme.activityLiveDot : theme.textSecondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(
                (isOutdoor ? theme.activityLiveDot : theme.textSecondary).opacity(0.12),
                in: theme.pillShape
            )
            .lineLimit(1)
            .fixedSize()
    }

}

// MARK: - Card Hero do Resumo

private struct ActivitySummaryHeroCard: View {
    let title: String
    let value: String
    let unit: String?
    let caption: String
    let icon: String
    let pixelAsset: PixelAsset
    let tint: Color
    let action: () -> Void

    @Environment(\.vitalTheme) private var theme

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    ThemedIcon(
                        sfSymbol: icon,
                        pixelAsset: pixelAsset,
                        size: 16,
                        sfSize: 11,
                        weight: .bold,
                        hierarchical: true
                    )
                    .foregroundStyle(tint)
                    Text(title)
                        .vitalFont(.microBold)
                        .foregroundStyle(theme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value)
                        .vitalFont(.metricValue)
                        .foregroundStyle(theme.textPrimary)
                        .monospacedDigit()
                    if let unit {
                        Text(unit)
                            .vitalFont(.microLabel)
                            .foregroundStyle(theme.textSecondary)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)

                Text(caption)
                    .vitalFont(.microLabel)
                    .foregroundStyle(tint.opacity(0.9))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .vitalCard(.soft(tint), horizontalPadding: 12, verticalPadding: 13, cornerRadius: 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) no período")
        .accessibilityValue(unit.map { "\(value) \($0), \(caption)" } ?? "\(value), \(caption)")
        .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
    }
}
