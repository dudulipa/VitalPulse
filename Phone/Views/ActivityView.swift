import SwiftUI

/// Aba Atividade: Coach com o resumo da semana, treinos do período (7, 30, 90 dias ou tudo) e a lista completa.
struct ActivityView: View {
    @Bindable var appState: AppState
    @Bindable var assistant: HealthAssistant
    @Environment(\.vitalTheme) private var theme
    @State private var coachService = WeeklyActivityCoachSummaryService()
    @State private var isReloadingCoach = false

    private static let summarySectionID = "activity_summary_section"

    var body: some View {
        ScrollViewReader { proxy in
            LiveScenePage(
                backdrop: theme.assetResolver.activityBackgroundAsset,
                onRefresh: { await appState.refreshCurrentTab() }
            ) {
                TopNavigationBarView(appState: appState)
            } hero: {
                LiveStage {
                    LiveCoach(pose: .activity)
                } top: {
                    LiveSpeechColumn(width: 214) {
                        ActivityCoachBubble(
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
                    }
                } bottom: {
                    periodNumber
                }
            } content: {
                PeriodPicker(
                    options: ActivityPeriodFilter.allCases,
                    selection: appState.selectedActivityPeriod,
                    title: \.rawValue
                ) { period in
                    appState.playEightBitSound(.tap)
                    appState.selectedActivityPeriod = period
                }
                periodTiles
                    .id(Self.summarySectionID)
                workoutsListCard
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
                    .vitalAppearance(appState.selectedTheme, scene: .activity)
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

    // MARK: - Treinos do período

    /// Primeira carga ou falha de leitura: "0 treinos" seria uma afirmação falsa.
    private var hasPeriodTotals: Bool {
        !hasNoReadableWorkouts && !(appState.isLoadingActivityWorkouts && appState.activityWorkouts.isEmpty)
    }

    private var periodNumber: some View {
        let totals = appState.activityTotals
        let period = appState.activityWorkoutsPeriod
        let window = period == .all ? "em todo o histórico" : "em \(period.rawValue)"
        let time = DurationFormatter.formatHoursMinutes(totalMinutes: totals.minutes)

        return LiveHeroNumber(
            value: hasPeriodTotals ? "\(totals.count)" : "--",
            word: totals.count == 1 ? "treino" : "treinos"
        ) {
            Text(totals.count == 0 ? window : "\(time) e \(DecimalFormat.string(totals.activeKcal)) kcal \(window)")
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private var periodTiles: some View {
        let totals = appState.activityTotals
        let isEmpty = totals.count == 0

        return LiveTileRow {
            LiveTile(
                title: "Treinos",
                value: hasPeriodTotals ? "\(totals.count)" : "--",
                caption: isEmpty ? "sem treinos" : weeklyAverageText,
                symbol: "figure.run",
                tint: .orange,
                gauge: .icon
            ) {
                appState.openHistory(for: .workoutCount)
            }
            .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
            LiveTile(
                title: "Tempo",
                value: hasPeriodTotals ? DurationFormatter.formatHoursMinutes(totalMinutes: totals.minutes) : "--",
                caption: isEmpty ? "--" : "\(DurationFormatter.formatHoursMinutes(totalMinutes: totals.minutesPerSession))/sessão",
                symbol: "clock.fill",
                tint: .sky,
                gauge: .icon
            ) {
                appState.openHistory(for: .workoutDuration)
            }
            .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
            LiveTile(
                title: "Calorias",
                value: hasPeriodTotals ? DecimalFormat.string(totals.activeKcal) : "--",
                caption: totals.kcalPerSession.map { "\(DecimalFormat.string($0)) kcal/sessão" } ?? "--",
                symbol: "flame.fill",
                tint: .mint,
                gauge: .icon
            ) {
                appState.openHistory(for: .workoutActiveCalories)
            }
            .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
        }
    }

    private var dataSourceIndicator: some View {
        let isMock = appState.isMockMode
        return HStack(spacing: 5) {
            Circle()
                .fill(isMock ? theme.activityDemoDot : theme.activityLiveDot)
                .frame(width: 6, height: 6)
            Text(isMock ? "Demo" : "HealthKit")
                .liveLabel(12, weight: .semibold)
                .foregroundStyle(theme.textSecondary)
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
            LiveSectionTitle(text: "Treinos recentes") {
                VStack(alignment: .trailing, spacing: 2) {
                    let count = appState.activityWorkouts.count
                    Text(count == 1 ? "1 registro" : "\(count) registros")
                        .liveLabel(13, weight: .semibold)
                        .foregroundStyle(theme.textSecondary)
                        .monospacedDigit()
                    dataSourceIndicator
                }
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

    private func sportTint(_ activityTypeCode: UInt) -> LiveTint {
        switch activityTypeCode {
        case 50, 20: return .violet // Musculação
        case 37: return .orange     // Corrida
        case 13: return .mint       // Ciclismo
        default: return .sky
        }
    }

    private static let rowDividerInset: CGFloat = Theme.Spacing.cardHorizontal + sportBadgeDiameter + Theme.Spacing.sm

    private func workoutRowButton(_ workout: RawWorkoutSummary) -> some View {
        Button {
            appState.selectedWorkoutForDetail = workout
        } label: {
            HStack(alignment: .center, spacing: Theme.Spacing.sm) {
                LiveIconBadge(
                    symbol: workout.sportSymbolName,
                    tint: sportTint(workout.activityTypeCode),
                    diameter: Self.sportBadgeDiameter
                )

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: Theme.Spacing.xs) {
                        Text(workout.activityName)
                            .vitalFont(.cardTitle)
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(1)
                        environmentPill(isOutdoor: workout.hasGPSRoute)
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
                            .foregroundStyle(theme.textSecondary)
                    }
                }
                .fixedSize()

                Image(systemName: "chevron.right")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary)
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

    private func environmentPill(isOutdoor: Bool) -> some View {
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

// MARK: - Balão do Coach

private struct ActivityCoachBubble: View {
    let text: String
    let isPlaceholder: Bool
    let isGenerating: Bool
    let onRefresh: () -> Void
    let onOpenChat: () -> Void

    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    /// Cada tema mantém a voz do seu treinador.
    private var titles: (idle: String, busy: String) {
        switch theme.mode {
        case .light, .darkGray, .megaDark, .eightBit: return ("Resumo da semana", "Analisando...")
        case .pitWall: return ("TEAM RADIO // RACE ENGINEER", "TEAM RADIO // ANALISANDO...")
        case .solarpunk: return ("BIO-COACH • RESUMO DA SEMANA", "BIO-COACH • ANALISANDO...")
        case .artDeco: return ("CLUBE ATLÉTICO • RESUMO SEMANAL", "CLUBE ATLÉTICO • ANALISANDO...")
        case .californiaSurf: return ("SURF COACH • RESUMO SEMANAL", "SURF COACH • LENDO O MAR...")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            HStack(alignment: .center, spacing: Theme.Spacing.xxs) {
                Text(isGenerating ? titles.busy : titles.idle)
                    .liveLabel(12)
                    .foregroundStyle(theme.liveBubbleSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(isGenerating && pulse ? 0.45 : 1)
                Spacer(minLength: Theme.Spacing.xxs)
                Button(action: onRefresh) {
                    VitalSymbol("arrow.clockwise")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.liveInk)
                        .rotationEffect(.degrees(isGenerating && pulse ? 180 : 0))
                        .frame(width: 26, height: 22)
                        // A área de toque chega a 44 pt sem aumentar a altura do balão.
                        .contentShape(Rectangle().inset(by: -11))
                }
                .buttonStyle(.plain)
                .disabled(isGenerating)
            }

            Text(text)
                .liveLabel(15)
                .foregroundStyle(theme.liveInk.opacity(isPlaceholder && pulse ? 0.45 : 1))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentTransition(.opacity)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: text)
        }
        .liveSpeechBubble()
        .onTapGesture(perform: onOpenChat)
        .onChange(of: isGenerating || isPlaceholder, initial: true) { _, active in
            guard !reduceMotion else { pulse = false; return }
            if active {
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { pulse = true }
            } else {
                withAnimation(.easeOut(duration: 0.2)) { pulse = false }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Coach IA, resumo da semana")
        .accessibilityValue(text)
        .accessibilityHint("Toque para continuar a conversa com a IA")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, onOpenChat)
        .accessibilityAction(named: "Atualizar resumo") {
            if !isGenerating { onRefresh() }
        }
    }
}
