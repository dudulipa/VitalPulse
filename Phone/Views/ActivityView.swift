import SwiftUI

struct ActivityView: View {
    @Bindable var appState: AppState
    @Bindable var assistant: HealthAssistant
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var coachService = WeeklyActivityCoachSummaryService()
    @Namespace private var periodNamespace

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
                    text: coachService.text,
                    isPlaceholder: coachService.source == .placeholder,
                    isGenerating: coachService.isGenerating,
                    onRefresh: {
                        appState.playEightBitSound(.tap)
                        refreshCoach(force: true)
                    },
                    onOpenChat: openCoachChat
                )
                .padding(.horizontal, -Theme.Spacing.md)
                .padding(.vertical, -Theme.Spacing.xs)

                periodSelector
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
            .onChange(of: appState.activityStatusRecord) { _, _ in
                refreshCoach(force: false)
            }
            .sheet(item: $appState.selectedWorkoutForDetail) { workout in
                WorkoutDetailView(appState: appState, workout: workout)
                    .environment(\.vitalTheme, appState.themePalette)
                    .preferredColorScheme(appState.selectedTheme.preferredColorScheme)
            }
        }
    }

    // MARK: - Coach IA

    private func refreshCoach(force: Bool) {
        guard !appState.isLoadingActivityWorkouts || force else { return }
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

    // MARK: - Filtro de Período (cápsula glass + indicador animado)

    private var periodSelector: some View {
        VitalGlassContainer {
            HStack(spacing: Theme.Spacing.xxs) {
                ForEach(ActivityPeriodFilter.allCases) { period in
                    let isSelected = period == appState.selectedActivityPeriod
                    Button {
                        appState.playEightBitSound(.tap)
                        withAnimation(theme.standardAnimation(reduceMotion: reduceMotion)) {
                            appState.selectedActivityPeriod = period
                        }
                    } label: {
                        Text(period.rawValue)
                            .vitalFont(.segmentedControl)
                            .foregroundStyle(
                                isSelected
                                    ? (theme.isEightBit ? theme.onAccent : theme.textPrimary)
                                    : (theme.isEightBit ? theme.textPrimary.opacity(0.86) : theme.textSecondary)
                            )
                            .lineLimit(1)
                            .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Theme.Spacing.xs)
                            .padding(.horizontal, Theme.Spacing.xxs)
                            .background {
                                if isSelected {
                                    if theme.isPitWall {
                                        ChamferedRectangle(cut: 6)
                                            .fill(theme.accent.opacity(0.22))
                                            .overlay(
                                                ChamferedRectangle(cut: 6)
                                                    .strokeBorder(theme.accent.opacity(0.85), lineWidth: 1.0)
                                            )
                                            .matchedGeometryEffect(id: "activePeriodPill", in: periodNamespace)
                                    } else if theme.isSolarpunk {
                                        Capsule(style: .continuous)
                                            .fill(theme.solarpunkChlorophyll.opacity(0.22))
                                            .overlay(
                                                Capsule(style: .continuous)
                                                    .strokeBorder(theme.solarpunkBrass.opacity(0.85), lineWidth: 1.1)
                                            )
                                            .matchedGeometryEffect(id: "activePeriodPill", in: periodNamespace)
                                    } else if theme.isArtDeco {
                                        ArtDecoSteppedRectangle(step: 4)
                                            .fill(theme.artDecoGold.opacity(0.22))
                                            .overlay(
                                                ArtDecoSteppedRectangle(step: 4)
                                                    .strokeBorder(theme.artDecoGold.opacity(0.90), lineWidth: 1.0)
                                            )
                                            .matchedGeometryEffect(id: "activePeriodPill", in: periodNamespace)
                                    } else if theme.isCaliforniaSurf {
                                        Capsule(style: .continuous)
                                            .fill(theme.californiaSurfOrange.opacity(0.22))
                                            .overlay(
                                                Capsule(style: .continuous)
                                                    .strokeBorder(theme.californiaSurfMustard.opacity(0.85), lineWidth: 1.1)
                                            )
                                            .matchedGeometryEffect(id: "activePeriodPill", in: periodNamespace)
                                    } else {
                                        RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                                            .fill(theme.isEightBit ? theme.accent : theme.segmentedActivePillFill)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                                                    .strokeBorder(theme.isEightBit ? theme.pixelOuterBorder : theme.glassSpecularTop, lineWidth: theme.isEightBit ? 1.5 : 0.5)
                                            )
                                            .shadow(color: theme.isEightBit ? .clear : theme.cardShadow.color.opacity(0.6), radius: 4, x: 0, y: 1)
                                            .matchedGeometryEffect(id: "activePeriodPill", in: periodNamespace)
                                    }
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(Theme.Spacing.xxs)
            .vitalGlassCapsule(interactive: true)
            .overlay {
                if !theme.isEightBit && !theme.isPitWall && !theme.isSolarpunk && !theme.isArtDeco && !theme.isCaliforniaSurf {
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [theme.glassSpecularTop, theme.glassSpecularBottom],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.5
                        )
                        .allowsHitTesting(false)
                }
            }
        }
    }

    // MARK: - Resumo do Período (3 cards hero)

    private var periodSummaryCard: some View {
        let workouts = appState.activityWorkouts
        let totalDurationMinutes = Int(
            (workouts.reduce(0.0) { $0 + $1.durationSeconds } / 60.0).rounded()
        )
        let totalKcal = Int(
            workouts.compactMap(\.activeEnergyKcal).reduce(0.0, +).rounded()
        )
        let kcalSessions = workouts.filter { ($0.activeEnergyKcal ?? 0) > 0 }.count
        let sessions = max(workouts.count, 1)

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
                Text("Resumo (\(appState.selectedActivityPeriod.rawValue))")
                    .vitalFont(.sectionHeader)
                    .foregroundStyle(theme.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                dataSourceIndicator
            }

            LazyVGrid(columns: summaryColumns, spacing: Theme.Spacing.xs) {
                ActivitySummaryHeroCard(
                    title: "Treinos",
                    value: "\(workouts.count)",
                    unit: nil,
                    caption: workouts.isEmpty ? "sem treinos" : Self.weeklyAverageText(count: workouts.count, period: appState.selectedActivityPeriod, workouts: workouts),
                    icon: "figure.run",
                    pixelAsset: .iconDumbbell,
                    tint: theme.metricDistance
                ) {
                    appState.openHistory(for: .workoutCount)
                }
                ActivitySummaryHeroCard(
                    title: "Tempo",
                    value: DurationFormatter.formatHoursMinutes(totalMinutes: totalDurationMinutes),
                    unit: nil,
                    caption: workouts.isEmpty ? "--" : "\(DurationFormatter.formatHoursMinutes(totalMinutes: totalDurationMinutes / sessions))/sessão",
                    icon: "clock.fill",
                    pixelAsset: .iconTimer,
                    tint: theme.metricTime
                ) {
                    appState.openHistory(for: .workoutDuration)
                }
                ActivitySummaryHeroCard(
                    title: "Calorias",
                    value: Self.formatInt(totalKcal),
                    unit: "kcal",
                    caption: kcalSessions == 0 ? "--" : "\(Self.formatInt(totalKcal / kcalSessions)) kcal/sessão",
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

    private static func weeklyAverageText(count: Int, period: ActivityPeriodFilter, workouts: [RawWorkoutSummary]) -> String {
        let days: Double
        if let window = period.dayWindow {
            days = Double(window)
        } else if let oldest = workouts.map(\.startDate).min() {
            days = max(7, Date().timeIntervalSince(oldest) / 86_400)
        } else {
            days = 7
        }
        let perWeek = Double(count) / (days / 7.0)
        let text = perWeek >= 10
            ? "\(Int(perWeek.rounded()))"
            : (decimalFormatter.string(from: NSNumber(value: perWeek)) ?? "\(perWeek)")
        return "~\(text)/sem"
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
                            VitalHairlineDivider(leadingInset: Self.rowDividerInset)
                        }
                    }
                }
                .vitalGroupedContainer(cornerRadius: 24)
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
                    RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                        .fill(sportColor.opacity(theme.mode == .light ? 0.14 : 0.20))
                    RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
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
                            .font(Theme.Typography.headline)
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(1)
                        environmentPill(isOutdoor: workout.hasGPSRoute, sportColor: sportColor)
                    }

                    HStack(spacing: Theme.Spacing.xs) {
                        Text(Self.formatWorkoutDate(workout.startDate))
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
                                in: RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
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
                        Text("\(Self.formatInt(Int(kcal.rounded()))) kcal")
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
        .accessibilityLabel("\(workout.activityName), \(Self.formatWorkoutDate(workout.startDate))")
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
                in: RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
            )
            .lineLimit(1)
            .fixedSize()
    }

    // MARK: - Formatters

    private static let dateTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "d MMM • HH:mm"
        return f
    }()

    private static let intFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        return f
    }()

    private static let decimalFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.numberStyle = .decimal
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = 1
        return f
    }()

    private static func formatWorkoutDate(_ date: Date) -> String {
        dateTimeFormatter.string(from: date).replacingOccurrences(of: ".", with: "")
    }

    private static func formatInt(_ value: Int) -> String {
        intFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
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

    private let radius: CGFloat = 20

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
            .modifier(ActivityHeroCardChromeModifier(radius: radius, tint: tint))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) no período")
        .accessibilityValue(unit.map { "\(value) \($0), \(caption)" } ?? "\(value), \(caption)")
        .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
    }
}

private struct ActivityHeroCardChromeModifier: ViewModifier {
    @Environment(\.vitalTheme) private var theme
    let radius: CGFloat
    let tint: Color

    func body(content: Content) -> some View {
        if theme.isEightBit || theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf {
            content
                .pixelCardStyle(
                    horizontalPadding: 12,
                    verticalPadding: 13,
                    cornerRadius: radius
                )
        } else {
            content
                .padding(.horizontal, 12)
                .padding(.vertical, 13)
                .background {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(theme.activityHeroCardSurface)
                        .overlay {
                            // Glow de topo na cor da métrica.
                            RoundedRectangle(cornerRadius: radius, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [tint.opacity(theme.mode == .light ? 0.13 : 0.18), tint.opacity(0)],
                                        startPoint: .top,
                                        endPoint: .center
                                    )
                                )
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: radius, style: .continuous)
                                .strokeBorder(theme.activityHeroCardStroke, lineWidth: 0.5)
                        }
                        .shadow(
                            color: theme.cardShadow.color.opacity(theme.mode == .light ? 0.7 : 0.4),
                            radius: theme.cardShadow.radius,
                            x: theme.cardShadow.x,
                            y: theme.cardShadow.y
                        )
                }
        }
    }
}
