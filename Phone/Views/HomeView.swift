import SwiftUI

/// Tela principal editorial da aba `Home` (v4):
/// - Cabeçalho (`Hoje` + `"8 dez ⌄"` + cápsula Liquid Glass unificada `Activity Status` | `Perfil`)
/// - Saudação editorial dinâmica (com primeiro nome opcional de Perfil, nunca hardcoded)
/// - 3 Anéis Circulares Hero (`Esforço`, `Bateria`, `Sono`)
/// - Card de Insight da IA (toca para abrir o Chat IA redesenhado)
/// - Seção `Metas Diárias` (transferida do Journal, preservando histórico e edição)
/// - Grade `Monitor de Saúde` 2×3 com indicador vertical de faixa pessoal de 60 dias
struct HomeView: View {
    @Bindable var appState: AppState
    @Environment(\.vitalTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isRadarBannerExpanded: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
            editorialTopHeader
            greetingSection

            if let summary = appState.computedSummary, let raw = appState.rawMetrics {
                if !raw.metricErrors.isEmpty {
                    VitalErrorBannerView(
                        message: raw.metricErrors.values.sorted().first ?? "Erro ao consultar o Apple Saúde.",
                        onRetry: {
                            Task { await appState.refreshCurrentTab() }
                        },
                        onOpenProfile: {
                            appState.isProfileSheetPresented = true
                        }
                    )
                }

                if !appState.currentDayHasBiometricData {
                    heroRingsRow(strain: nil, battery: nil, sleep: nil)

                    VitalEmptyStateView(
                        icon: "applewatch.slash",
                        title: "Sem leituras em \(appState.formattedSelectedDate)",
                        message: "Nenhum dado de sono, frequência cardíaca ou VFC (SDNN) foi encontrado para este dia. Verifique se o Apple Watch registrou leituras ou ajuste as permissões no app Saúde.",
                        actionTitle: "Recarregar Dados",
                        actionIcon: "arrow.clockwise",
                        action: {
                            Task { await appState.refreshCurrentTab() }
                        }
                    )
                } else {
                    heroRingsRow(
                        strain: summary.dailyStrainPercent,
                        battery: summary.bodyBattery.left,
                        sleep: summary.sleepScore.score
                    )

                    aiInsightCard(summary: summary, raw: raw)

                    if case .elevatedLoad(let markers, let consecutiveNights) = summary.physiologicalRadar.status {
                        physiologicalRadarBanner(
                            markers: markers,
                            consecutiveNights: consecutiveNights,
                            message: summary.physiologicalRadar.message
                        )
                    }

                    dailyGoalsSection(raw: raw, summary: summary)

                    HealthMonitorGridView(
                        appState: appState,
                        summary: summary,
                        raw: raw
                    )
                    .id("health_monitor_section")
                }
            } else {
                heroRingsRow(strain: nil, battery: nil, sleep: nil)
                LoadingStateView(
                    message: "Carregando seus dados de \(appState.formattedSelectedDate)…",
                    cardCount: 2
                )
            }
        }
        .sheet(isPresented: $appState.isDatePickerSheetPresented) {
            datePickerSheet
        }
        .sensoryFeedback(.impact(weight: .light), trigger: appState.selectedDayKey)
    }

    // MARK: - 1. Cabeçalho Superior (Data à esquerda + Cápsula Glass Dupla à direita)

    private var editorialTopHeader: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.sm) {
            Button {
                appState.isDatePickerSheetPresented = true
            } label: {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: Theme.Spacing.xs) {
                        Text(appState.formattedHeaderDayLabel)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)

                        if appState.isMockMode {
                            Text("MOCK")
                                .vitalFont(.badge)
                                .foregroundStyle(theme.mockBadgeForeground)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    theme.mockBadgeBackground,
                                    in: RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                                )
                        }
                    }

                    HStack(spacing: 4) {
                        Text(appState.formattedHeaderDayMonth)
                            .vitalFont(.dateHeader)
                            .foregroundStyle(theme.textPrimary)
                            .monospacedDigit()

                        Image(systemName: "chevron.down")
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(theme.textSecondary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Data selecionada: \(appState.formattedFullLongDate)")
            .accessibilityHint("Toque para escolher outro dia")

            Spacer(minLength: Theme.Spacing.xs)

            unifiedTopRightGlassCapsule
        }
        .padding(.top, Theme.Spacing.xxs)
    }

    /// Cápsula Liquid Glass unificada no canto superior direito com 2 botões circulares lado a lado:
    /// esquerda = Activity Status atual colorido; direita = Perfil (iniciais ou ícone de pessoa).
    private var unifiedTopRightGlassCapsule: some View {
        let status = appState.effectiveActivityStatus
        let statusColor = theme.activityStatusColor(for: status)

        return VitalGlassContainer(spacing: Theme.Spacing.xxs) {
            HStack(spacing: 6) {
                Button {
                    appState.isActivityStatusSheetPresented = true
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                            .fill(statusColor.opacity(theme.mode == .light ? 0.16 : 0.24))
                        Image(systemName: status.symbolName)
                            .font(Theme.Typography.subheadline.weight(.semibold))
                            .foregroundStyle(statusColor)
                    }
                    .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Status de atividade: \(status.title)")
                .accessibilityHint("Toque para alterar entre Ativo, Doente, Lesionado ou Em Pausa")

                Button {
                    appState.isProfileSheetPresented = true
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                            .fill(theme.surfaceElevated)
                        if let initials = appState.localProfile.initials {
                            Text(initials)
                                .vitalFont(.badge)
                                .foregroundStyle(theme.textPrimary)
                        } else {
                            Image(systemName: "person.fill")
                                .font(Theme.Typography.subheadline.weight(.semibold))
                                .foregroundStyle(theme.textPrimary)
                        }
                    }
                    .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Perfil, Metas e Backup")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 5)
            .vitalGlassCapsule(interactive: true)
        }
    }

    // MARK: - 2. Saudação Editorial

    private var greetingSection: some View {
        let greetingText = appState.dynamicGreeting()
        let status = appState.effectiveActivityStatus

        return VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Text(greetingText)
                    .vitalFont(.screenGreeting)
                    .tracking(theme.isEightBit ? 0 : -0.6)
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)

                if appState.isLoadingRawMetrics {
                    if theme.isEightBit {
                        PixelSpriteView(.stateLoading, size: 22)
                            .accessibilityLabel("Atualizando dados")
                    } else {
                        ProgressView()
                            .tint(theme.accent)
                            .scaleEffect(0.85)
                            .accessibilityLabel("Atualizando dados")
                    }
                }
            }

            if status != .active {
                let statusColor = theme.activityStatusColor(for: status)
                Button {
                    appState.isActivityStatusSheetPresented = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: status.symbolName)
                            .font(Theme.Typography.captionBold)
                        Text("\(status.title) • \(appState.activityStatusRecord.duration.displayLabel)")
                            .vitalFont(.badge)
                    }
                    .foregroundStyle(statusColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        statusColor.opacity(0.14),
                        in: RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 3. 3 Anéis Circulares Hero Lado a Lado

    private func heroRingsRow(strain: Int?, battery: Int?, sleep: Int?) -> some View {
        HStack(spacing: Theme.Spacing.sm) {
            HomeHeroRingTile(
                title: "Esforço",
                valuePercent: strain,
                gradientColors: [theme.strainStart, theme.strainEnd],
                pitWallMicroTag: "LOAD",
                action: {
                    appState.selectedTab = .activity
                }
            )

            HomeHeroRingTile(
                title: "Bateria",
                valuePercent: battery,
                gradientColors: [theme.batteryRingStart, theme.batteryRingEnd],
                pitWallMicroTag: "ERS",
                action: {
                    appState.isBodyBatteryDetailPresented = true
                }
            )

            HomeHeroRingTile(
                title: "Sono",
                valuePercent: sleep,
                gradientColors: [theme.sleepRingStart, theme.sleepRingEnd],
                pitWallMicroTag: "SLEEP",
                action: {
                    appState.openHistory(
                        for: .sleepDuration,
                        inputs: appState.computedSummary?.sleepScore.inputsBreakdown ?? []
                    )
                }
            )
        }
    }

    // MARK: - 4. Card de Insight da IA

    private func aiInsightCard(summary: ComputedDaySummary, raw: RawDayMetrics) -> some View {
        let insight = buildEditorialInsight(summary: summary, raw: raw)

        return Button {
            appState.isAssistantSheetPresented = true
        } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                HStack(alignment: .center, spacing: 8) {
                    if theme.isEightBit {
                        PixelSpriteView(.stateMascot, size: 38)
                        Text(insight.title)
                            .vitalFont(.cardTitle)
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    } else if theme.isPitWall {
                        ThemedIcon(sfSymbol: "sparkles", pixelAsset: .iconAI, size: 22)
                        VStack(alignment: .leading, spacing: 3) {
                            PitWallTelemetryTag(text: "ERS // CARGA", accent: theme.accent)
                            Text(insight.title)
                                .vitalFont(.cardTitle)
                                .foregroundStyle(theme.textPrimary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                    } else if theme.isSolarpunk {
                        ThemedIcon(sfSymbol: "sparkles", pixelAsset: .iconAI, size: 24)
                        VStack(alignment: .leading, spacing: 3) {
                            SolarpunkBioBadge(text: "BIO-LAB • INSIGHT", accent: theme.solarpunkChlorophyll)
                            Text(insight.title)
                                .vitalFont(.cardTitle)
                                .foregroundStyle(theme.textPrimary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                    } else if theme.isArtDeco {
                        ThemedIcon(sfSymbol: "sparkles", pixelAsset: .iconAI, size: 24)
                        VStack(alignment: .leading, spacing: 3) {
                            ArtDecoGildedBadge(text: "ART DÉCO • INSIGHT", accent: theme.artDecoGold)
                            Text(insight.title)
                                .vitalFont(.cardTitle)
                                .foregroundStyle(theme.textPrimary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                    } else if theme.isCaliforniaSurf {
                        ThemedIcon(sfSymbol: "sparkles", pixelAsset: .iconAI, size: 24)
                        VStack(alignment: .leading, spacing: 3) {
                            CaliforniaSurfBadge(text: "SURF REPORT • INSIGHT")
                            Text(insight.title)
                                .vitalFont(.cardTitle)
                                .foregroundStyle(theme.textPrimary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                    } else {
                        Image(systemName: "sparkles")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(theme.chatAccent)

                        Text(insight.title)
                            .vitalFont(.cardTitle)
                            .foregroundStyle(theme.textPrimary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }

                ZStack(alignment: .bottom) {
                    Text(insight.body)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textSecondary)
                        .lineSpacing(3)
                        .lineLimit(4)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if !theme.isEightBit {
                        LinearGradient(
                            colors: [
                                theme.surface.opacity(0.0),
                                theme.surface.opacity(0.65)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: 18)
                        .allowsHitTesting(false)
                    }
                }

                HStack(alignment: .center) {
                    Text(insight.timestamp)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary.opacity(0.85))
                        .monospacedDigit()

                    Spacer(minLength: Theme.Spacing.xs)

                    ZStack {
                        RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                            .fill(theme.surfaceElevated)
                        Image(systemName: "arrow.right")
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(theme.textPrimary)
                    }
                    .frame(width: 30, height: 30)
                    .overlay(
                        RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                            .strokeBorder(
                                theme.isEightBit ? theme.pixelInnerHighlight : theme.border,
                                lineWidth: theme.isEightBit ? 1.5 : Theme.Sizes.softBorderWidth
                            )
                    )
                }
                .padding(.top, 2)
            }
            .pixelCardStyle(
                horizontalPadding: Theme.Spacing.md,
                verticalPadding: Theme.Spacing.md,
                cornerRadius: Theme.Radius.grouped
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Insight do dia: \(insight.title). \(insight.body)")
        .accessibilityHint("Toque para abrir o chat com o VitalPulse IA")
    }

    private func buildEditorialInsight(
        summary: ComputedDaySummary,
        raw: RawDayMetrics
    ) -> (title: String, body: String, timestamp: String) {
        let status = appState.effectiveActivityStatus
        let battery = summary.bodyBattery.left
        let sleepScore = summary.sleepScore.score ?? 0
        let sleepDur = raw.sleepSummary.formattedTotalAsleep
        let napMinutes = summary.bodyBattery.naps.reduce(0) { $0 + $1.durationMinutes }
        let napGain = summary.bodyBattery.naps.reduce(0) { $0 + $1.batteryGain }
        let strain = summary.dailyStrainPercent

        let title: String
        let body: String

        switch status {
        case .sick:
            title = "Modo recuperação: priorize descanso"
            body = "Com o status Doente ativo e Bateria em \(battery)%, o foco de hoje é sono reparador, hidratação e pausas leves. Evite esforço intenso até sua energia estabilizar."
        case .injured:
            title = "Recuperação protegida para sua lesão"
            body = "Seu sono somou \(sleepDur) (score \(sleepScore)%) e sua Bateria está em \(battery)%. Mantenha a rotina leve, proteja a região lesionada e acompanhe sua evolução com calma."
        case .onABreak:
            title = "Pausa ativa com recarga consistente"
            body = "Durante sua pausa dos treinos, o sono de \(sleepDur) sustentou sua Bateria em \(battery)%. Aproveite para consolidar horários regulares e manter a VFC estável."
        case .active:
            if napMinutes > 0 && napGain > 0 {
                let napFormatted = DurationFormatter.formatHoursMinutes(totalMinutes: napMinutes)
                title = "Cochilo recuperou +\(napGain) na sua energia"
                body = "Após \(sleepDur) de sono principal (score \(sleepScore)%) e \(strain)% de esforço hoje, seu cochilo de \(napFormatted) recarregou a Bateria Corporal para \(battery)%. Excelente ritmo para fechar o dia equilibrado."
            } else if battery >= 75 && sleepScore >= 75 {
                title = "Boa reserva de energia para o dia"
                body = "Você dormiu \(sleepDur) (score \(sleepScore)%) e mantém Bateria Corporal em \(battery)% com esforço de \(strain)%. Um cenário favorável para atividades moderadas a intensas respeitando pausas."
            } else if battery < 45 {
                title = "Energia mais baixa: reduza o ritmo"
                body = "Com Bateria em \(battery)% e esforço acumulado de \(strain)%, vale priorizar refeições leves, desacelerar à noite e buscar um horário consistente para dormir."
            } else {
                title = "Equilíbrio estável entre esforço e carga"
                body = "Seu sono somou \(sleepDur) (score \(sleepScore)%), sustentando Bateria em \(battery)% frente a \(strain)% de esforço hoje. Toque para explorar detalhes com o VitalPulse IA."
            }
        }

        let referenceTime = summary.bodyBattery.timeline.last?.timestamp ?? summary.computedAt
        let timestamp = Self.formatTime24h(referenceTime)
        return (title, body, timestamp)
    }

    // MARK: - 5. Metas Diárias (Transferidas do Journal para a Home)

    private struct HomeGoalItem: Identifiable {
        let id: String
        let title: String
        let icon: String
        let pixelAsset: PixelAsset
        let targetText: String
        let currentValue: String
        let progress: Double
        let achieved: Bool
        let tint: Color
        let historyMetric: HistoryMetricKind
        let inputs: [MetricInputItem]
    }

    private func dailyGoalsSection(raw: RawDayMetrics, summary: ComputedDaySummary) -> some View {
        let goals = appState.userGoals
        let sleepMinutes = raw.sleepSummary.totalAsleepMinutes
        let steps = raw.steps ?? 0
        let activeKcal = Int((raw.activeEnergyKcal ?? 0).rounded())
        let workoutMinutes = Int((raw.workouts.reduce(0.0) { $0 + $1.durationSeconds } / 60.0).rounded())

        let items: [HomeGoalItem] = [
            HomeGoalItem(
                id: "sleep",
                title: "Sono",
                icon: "bed.double.fill",
                pixelAsset: .iconSleep,
                targetText: "Meta \(goals.formattedSleepTarget)",
                currentValue: DurationFormatter.formatHoursMinutes(totalMinutes: sleepMinutes),
                progress: Double(sleepMinutes) / Double(max(1, goals.sleepTargetMinutes)),
                achieved: sleepMinutes >= goals.sleepTargetMinutes,
                tint: theme.metricSleep,
                historyMetric: .sleepDuration,
                inputs: summary.sleepScore.inputsBreakdown
            ),
            HomeGoalItem(
                id: "steps",
                title: "Passos",
                icon: "figure.walk",
                pixelAsset: .iconSteps,
                targetText: "Meta \(Self.formatInt(goals.stepsTarget))",
                currentValue: Self.formatInt(steps),
                progress: Double(steps) / Double(max(1, goals.stepsTarget)),
                achieved: steps >= goals.stepsTarget,
                tint: theme.metricDistance,
                historyMetric: .steps,
                inputs: []
            ),
            HomeGoalItem(
                id: "kcal",
                title: "Calorias Ativas",
                icon: "flame.fill",
                pixelAsset: .iconFlame,
                targetText: "Meta \(Self.formatInt(goals.activeEnergyTargetKcal)) kcal",
                currentValue: "\(Self.formatInt(activeKcal)) kcal",
                progress: Double(activeKcal) / Double(max(1, goals.activeEnergyTargetKcal)),
                achieved: activeKcal >= goals.activeEnergyTargetKcal,
                tint: theme.metricCalories,
                historyMetric: .activeEnergy,
                inputs: []
            ),
            HomeGoalItem(
                id: "workout",
                title: "Treino",
                icon: "figure.run",
                pixelAsset: .iconDumbbell,
                targetText: raw.workouts.isEmpty
                    ? "Sem treino hoje"
                    : "\(raw.workouts.count) \(raw.workouts.count == 1 ? "treino" : "treinos")",
                currentValue: DurationFormatter.formatHoursMinutes(totalMinutes: workoutMinutes),
                progress: raw.workouts.isEmpty ? 0.0 : 1.0,
                achieved: !raw.workouts.isEmpty,
                tint: theme.batteryRingStart,
                historyMetric: .workoutDuration,
                inputs: []
            )
        ]

        let goalColumns = dynamicTypeSize.isAccessibilitySize
            ? [GridItem(.flexible(), spacing: Theme.Spacing.xs)]
            : [
                GridItem(.flexible(), spacing: Theme.Spacing.xs),
                GridItem(.flexible(), spacing: Theme.Spacing.xs)
            ]

        return VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Text(theme.isPitWall ? "METAS DIÁRIAS" : "Metas Diárias")
                    .vitalFont(.sectionHeader)
                    .tracking(theme.isPitWall ? 1.0 : 0)
                    .foregroundStyle(theme.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                Button {
                    appState.isProfileSheetPresented = true
                } label: {
                    Text("Editar")
                        .vitalFont(.badge)
                        .foregroundStyle(theme.accent)
                        .padding(.horizontal, Theme.Spacing.sm)
                        .padding(.vertical, 4)
                        .background(
                            theme.accentSoft,
                            in: RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: VitalTheme.Radii.pill(for: theme.mode), style: .continuous)
                                .strokeBorder(theme.isEightBit ? theme.pixelInnerHighlight : .clear, lineWidth: theme.isEightBit ? 1.5 : 0)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Editar metas diárias")
            }

            LazyVGrid(columns: goalColumns, spacing: Theme.Spacing.xs) {
                ForEach(items) { item in
                    compactGoalTile(item)
                }
            }
        }
    }

    private func compactGoalTile(_ item: HomeGoalItem) -> some View {
        let clamped = min(max(item.progress, 0.0), 1.0)

        return Button {
            appState.openHistory(for: item.historyMetric, inputs: item.inputs)
        } label: {
            VStack(alignment: .leading, spacing: (theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf) ? 8 : 0) {
                HStack(alignment: .center, spacing: 10) {
                    ZStack {
                        if theme.isEightBit {
                            PixelSegmentedRingView(
                                progress: clamped,
                                activeColor: item.tint,
                                segmentCount: 12,
                                thickness: 4,
                                gapDegrees: 7.5,
                                outlineWidth: 0.75
                            )
                        } else if theme.isPitWall {
                            ChamferedRectangle(cut: 6)
                                .fill(theme.surfaceElevated)
                                .overlay(
                                    ChamferedRectangle(cut: 6)
                                        .strokeBorder(item.tint.opacity(0.45), lineWidth: 1)
                                )
                        } else if theme.isSolarpunk {
                            Circle()
                                .fill(theme.surfaceElevated)
                                .overlay(
                                    Circle()
                                        .strokeBorder(theme.solarpunkBrass.opacity(0.45), lineWidth: 1.0)
                                )
                            Circle()
                                .trim(from: 0, to: clamped)
                                .stroke(
                                    LinearGradient(
                                        colors: [theme.solarpunkChlorophyll, theme.solarpunkPollen],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    style: StrokeStyle(lineWidth: 2.8, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .padding(1.5)
                        } else if theme.isArtDeco {
                            Circle()
                                .fill(theme.surfaceElevated)
                                .overlay(
                                    Circle()
                                        .strokeBorder(theme.artDecoGold.opacity(0.75), lineWidth: 1.1)
                                )
                                .overlay(
                                    Circle()
                                        .inset(by: 2.5)
                                        .strokeBorder(theme.artDecoGold.opacity(0.30), lineWidth: 0.65)
                                )
                            Circle()
                                .trim(from: 0, to: clamped)
                                .stroke(
                                    LinearGradient(
                                        colors: [theme.artDecoEmerald, theme.artDecoGold],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    style: StrokeStyle(lineWidth: 2.4, lineCap: .butt)
                                )
                                .rotationEffect(.degrees(-90))
                                .padding(1.5)
                        } else if theme.isCaliforniaSurf {
                            // Ícone emoldurado em anel dourado/turquesa
                            Circle()
                                .fill(theme.surfaceElevated)
                                .overlay(
                                    Circle()
                                        .strokeBorder(theme.californiaSurfMustard.opacity(0.75), lineWidth: 1.1)
                                )
                                .overlay(
                                    Circle()
                                        .inset(by: 2.5)
                                        .strokeBorder(theme.californiaSurfTurquoise.opacity(0.40), lineWidth: 0.7)
                                )
                            Circle()
                                .trim(from: 0, to: clamped)
                                .stroke(
                                    LinearGradient(
                                        colors: [theme.californiaSurfTurquoise, theme.californiaSurfMustard],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    style: StrokeStyle(lineWidth: 2.6, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .padding(1.5)
                        } else {
                            Circle()
                                .stroke(theme.ringTrack, lineWidth: 3.5)

                            Circle()
                                .trim(from: 0, to: clamped)
                                .stroke(
                                    item.tint,
                                    style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .animation(
                                    reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.82),
                                    value: clamped
                                )
                        }

                        ThemedIcon(
                            sfSymbol: item.icon,
                            pixelAsset: item.pixelAsset,
                            size: (theme.isPitWall || theme.isSolarpunk || theme.isArtDeco || theme.isCaliforniaSurf) ? 21 : 16,
                            sfSize: 11,
                            weight: .bold
                        )
                        .foregroundStyle(item.tint)
                    }
                    .frame(width: 34, height: 34)

                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 4) {
                            Text(item.title)
                                .vitalFont(.microBold)
                                .foregroundStyle(theme.textSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)

                            if item.achieved {
                                ThemedIcon(
                                    sfSymbol: "checkmark.circle.fill",
                                    pixelAsset: .iconTrophy,
                                    size: 13,
                                    sfSize: 10,
                                    weight: .regular
                                )
                                .foregroundStyle(item.tint)
                            }
                        }

                        Text(item.currentValue)
                            .vitalFont(.compactMetricValue)
                            .foregroundStyle(theme.textPrimary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.76)

                        Text(item.targetText)
                            .vitalFont(.microLabel)
                            .foregroundStyle(theme.textSecondary.opacity(0.85))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.76)
                    }

                    Spacer(minLength: 0)
                }

                if theme.isPitWall {
                    PitWallSectorProgressBarView(
                        progress: clamped,
                        tint: item.tint,
                        sectors: 3,
                        height: 4
                    )
                } else if theme.isSolarpunk {
                    SolarpunkOrganicProgressBarView(
                        progress: clamped,
                        tint: theme.solarpunkChlorophyll,
                        endTint: theme.solarpunkPollen,
                        height: 4.5
                    )
                } else if theme.isArtDeco {
                    ArtDecoSteppedProgressBarView(
                        progress: clamped,
                        tint: theme.artDecoEmerald,
                        endTint: theme.artDecoGold,
                        height: 4.5
                    )
                } else if theme.isCaliforniaSurf {
                    CaliforniaSurfStripedProgressBarView(
                        progress: clamped,
                        tint: theme.californiaSurfPalm,
                        endTint: theme.californiaSurfTurquoise,
                        height: 4.5
                    )
                }
            }
            .pixelCardStyle(
                horizontalPadding: 12,
                verticalPadding: 10,
                cornerRadius: 16,
                borderLineWidth: Theme.Sizes.softBorderWidth
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Meta de \(item.title)")
        .accessibilityValue("\(item.currentValue), \(item.targetText)")
    }

    // MARK: - Radar de Sobrecarga Fisiológica (Bem-estar, Recolhível)

    private func physiologicalRadarBanner(
        markers: [String],
        consecutiveNights: Int,
        message: String?
    ) -> some View {
        DisclosureGroup(isExpanded: $isRadarBannerExpanded) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                if let message {
                    Text(message)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("Marcadores fora da faixa: \(markers.joined(separator: " • "))")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textPrimary)
                Text("O VitalPulse não é um dispositivo médico e não substitui orientação profissional.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
            }
            .padding(.top, Theme.Spacing.xs)
        } label: {
            HStack(spacing: Theme.Spacing.xs) {
                Image(systemName: "info.circle.fill")
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.warningForeground)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Sinais de sobrecarga fisiológica")
                        .font(Theme.Typography.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(theme.textPrimary)
                    Text("\(markers.count) marcadores fora da faixa há \(consecutiveNights) noites")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                        .monospacedDigit()
                }
            }
        }
        .tint(theme.textSecondary)
        .vitalTintedCardStyle(
            tint: theme.warningForeground,
            padding: Theme.Spacing.sm,
            cornerRadius: Theme.Radius.card
        )
    }

    // MARK: - Date Picker Sheet

    private var datePickerSheet: some View {
        let todayStart = Calendar.current.startOfDay(for: Date())
        let dateBinding = Binding<Date>(
            get: { appState.selectedDate },
            set: { newDate in
                appState.selectedDate = min(Calendar.current.startOfDay(for: newDate), todayStart)
            }
        )

        return NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: Theme.Spacing.sm) {
                    // Barra de atalhos separada do cabeçalho, logo abaixo do título e acima do calendário
                    HStack(spacing: Theme.Spacing.xs) {
                        Button {
                            appState.goToPreviousDay()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.left")
                                    .font(.caption.weight(.semibold))
                                Text("Dia anterior")
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.82)
                            }
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(theme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .padding(.horizontal, 8)
                            .background(theme.surfaceElevated, in: Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(theme.border, lineWidth: Theme.Sizes.softBorderWidth)
                            )
                        }
                        .buttonStyle(.plain)

                        Button {
                            appState.selectedDate = todayStart
                        } label: {
                            Text("Hoje")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(appState.isToday ? theme.onAccent : theme.textPrimary)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .padding(.horizontal, 8)
                                .background(
                                    appState.isToday ? theme.accent : theme.surfaceElevated,
                                    in: Capsule()
                                )
                                .overlay(
                                    Capsule()
                                        .strokeBorder(
                                            appState.isToday ? theme.accent.opacity(0.45) : theme.border,
                                            lineWidth: Theme.Sizes.softBorderWidth
                                        )
                                )
                        }
                        .buttonStyle(.plain)

                        Button {
                            appState.goToNextDay()
                        } label: {
                            HStack(spacing: 4) {
                                Text("Próximo")
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.82)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                            }
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(theme.textPrimary)
                            .opacity(appState.isToday ? Theme.Sizes.disabledOpacity : 1.0)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .padding(.horizontal, 8)
                            .background(theme.surfaceElevated, in: Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(theme.border, lineWidth: Theme.Sizes.softBorderWidth)
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(appState.isToday)
                    }
                    .padding(.horizontal, Theme.Spacing.md)
                    .padding(.top, Theme.Spacing.xs)

                    DatePicker(
                        "Selecionar data",
                        selection: dateBinding,
                        in: ...todayStart,
                        displayedComponents: .date
                    )
                    .datePickerStyle(.graphical)
                    .tint(theme.accent)
                    .padding(.horizontal, Theme.Spacing.md)
                }
                .padding(.bottom, Theme.Spacing.md)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(theme.background.ignoresSafeArea())
            .navigationTitle("Escolher Data")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") {
                        appState.isDatePickerSheetPresented = false
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .environment(\.vitalTheme, appState.themePalette)
        .preferredColorScheme(appState.selectedTheme.preferredColorScheme)
        .presentationDetents([.height(480), .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
    }

    private static let time24hFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "HH:mm"
        return f
    }()

    private static func formatTime24h(_ date: Date) -> String {
        time24hFormatter.string(from: date)
    }

    private static let intFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        return f
    }()

    private static func formatInt(_ value: Int) -> String {
        intFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}

// MARK: - 3 Anéis Circulares Hero

struct HomeHeroRingTile: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let title: String
    let valuePercent: Int?
    let gradientColors: [Color]
    var pitWallMicroTag: String = "SYS"
    let action: () -> Void

    private var progress: Double {
        guard let valuePercent else { return 0 }
        return min(max(Double(valuePercent) / 100.0, 0.04), 1.0)
    }

    private var displayValue: String {
        valuePercent.map { "\($0)%" } ?? "--"
    }

    var body: some View {
        let shadow = theme.cardShadow

        Button(action: action) {
            VStack(spacing: Theme.Spacing.xs) {
                ZStack {
                    // Moldura circular elevada limpa (ou caixa RPG com medidor em 16 blocos HP no tema .eightBit)
                    if theme.isEightBit {
                        PixelHardShadowBoxBackground(
                            surface: theme.surface,
                            shadowColor: shadow.color
                        )
                        .overlay(
                            Rectangle()
                                .inset(by: 2)
                                .strokeBorder(theme.pixelInnerHighlight, lineWidth: 1.5)
                        )
                        .overlay(
                            Rectangle()
                                .strokeBorder(theme.pixelOuterBorder, lineWidth: 2)
                        )

                        PixelSegmentedRingView(
                            progress: valuePercent != nil ? progress : nil,
                            activeColor: gradientColors.first ?? theme.accent,
                            emptyColor: theme.surfaceElevated,
                            outlineColor: theme.pixelOuterBorder,
                            segmentCount: 16,
                            thickness: 8.5,
                            gapDegrees: 5.5,
                            outlineWidth: 1.0
                        )
                        .padding(14)

                        Text(displayValue)
                            .vitalFont(.ringValue)
                            .foregroundStyle(theme.textPrimary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .contentTransition(.numericText())
                            .padding(.horizontal, 18)
                    } else if theme.isPitWall {
                        PitWallTachometerRingView(
                            progress: valuePercent != nil ? progress : nil,
                            activeColor: gradientColors.last ?? theme.accent,
                            secondaryColor: gradientColors.first ?? theme.accent,
                            microTag: pitWallMicroTag,
                            displayValue: displayValue
                        )
                    } else if theme.isSolarpunk {
                        SolarpunkBotanicalRingView(
                            progress: valuePercent != nil ? progress : nil,
                            gradientColors: gradientColors,
                            displayValue: displayValue
                        )
                    } else if theme.isArtDeco {
                        ArtDecoSunburstRingView(
                            progress: valuePercent != nil ? progress : nil,
                            gradientColors: gradientColors,
                            displayValue: displayValue
                        )
                    } else if theme.isCaliforniaSurf {
                        CaliforniaSurfTubeRingView(
                            progress: valuePercent != nil ? progress : nil,
                            gradientColors: gradientColors,
                            displayValue: displayValue
                        )
                    } else {
                        Circle()
                            .fill(theme.surface)
                            .overlay(
                                Circle()
                                    .strokeBorder(theme.border, lineWidth: Theme.Sizes.softBorderWidth)
                            )
                            .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)

                        // Trilha sutil do anel
                        Circle()
                            .stroke(theme.ringTrack, lineWidth: 9)
                            .padding(10)

                        // Arco gradiente suave
                        if valuePercent != nil {
                            Circle()
                                .trim(from: 0, to: progress)
                                .stroke(
                                    AngularGradient(
                                        gradient: Gradient(colors: gradientColors + [gradientColors.first ?? theme.accent]),
                                        center: .center,
                                        startAngle: .degrees(0),
                                        endAngle: .degrees(360)
                                    ),
                                    style: StrokeStyle(lineWidth: 9, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .padding(10)
                                .animation(
                                    reduceMotion ? nil : .spring(response: 0.50, dampingFraction: 0.82),
                                    value: progress
                                )
                        }

                        // Percentual central em negrito .monospacedDigit()
                        Text(displayValue)
                            .vitalFont(.ringValue)
                            .foregroundStyle(theme.textPrimary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .contentTransition(.numericText())
                            .padding(.horizontal, 14)
                    }
                }
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 108)

                Text(theme.isPitWall ? title.uppercased() : title)
                    .vitalFont(.badge)
                    .tracking(theme.isPitWall ? 0.8 : 0)
                    .foregroundStyle(theme.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title): \(displayValue)")
    }
}

// MARK: - Monitor de Saúde (Grade 2×3 com Indicador Vertical de Faixa Pessoal)

struct HealthMonitorGridView: View {
    @Bindable var appState: AppState
    let summary: ComputedDaySummary
    let raw: RawDayMetrics

    @Environment(\.vitalTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private struct MonitorCardItem: Identifiable {
        let id: String
        let title: String
        let icon: String
        let pixelAsset: PixelAsset
        let valueText: String
        let unitText: String
        let statusLabel: String
        let statusSymbol: String
        let statusColor: Color
        let normalizedPosition: Double?
        let historyMetric: HistoryMetricKind
        let inputs: [MetricInputItem]
    }

    private var columns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible(), spacing: Theme.Spacing.sm)]
        }
        return [
            GridItem(.flexible(), spacing: Theme.Spacing.sm),
            GridItem(.flexible(), spacing: Theme.Spacing.sm)
        ]
    }

    var body: some View {
        let cards = buildMonitorCards()

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Text(theme.isPitWall ? "MONITOR DE SAÚDE" : "Monitor de Saúde")
                    .vitalFont(.sectionHeader)
                    .tracking(theme.isPitWall ? 1.0 : 0)
                    .foregroundStyle(theme.textPrimary)

                if theme.isPitWall {
                    PitWallTelemetryTag(text: "SYS.01 // VFC", accent: theme.batteryHigh)
                }

                Spacer(minLength: Theme.Spacing.xs)

                Text(summary.baselines.calibrationStatus.badgeText)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .monospacedDigit()
            }

            LazyVGrid(columns: columns, spacing: Theme.Spacing.sm) {
                ForEach(cards) { card in
                    Button {
                        appState.openHistory(for: card.historyMetric, inputs: card.inputs)
                    } label: {
                        monitorCardView(card)
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(card.title)
                    .accessibilityValue("\(card.valueText)\(card.unitText.isEmpty ? "" : " \(card.unitText)"), \(card.statusLabel)")
                    .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
                }
            }
        }
    }

    private func monitorCardView(_ card: MonitorCardItem) -> some View {
        return HStack(alignment: .center, spacing: Theme.Spacing.xs) {
            // Esquerda: ícone + nome no topo, valor + unidade no meio, badge de status na base
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                HStack(spacing: 5) {
                    ThemedIcon(
                        sfSymbol: card.icon,
                        pixelAsset: card.pixelAsset,
                        size: 18,
                        sfSize: 12,
                        weight: .semibold
                    )
                    .foregroundStyle(theme.textSecondary)

                    Text(card.title)
                        .vitalFont(.microBold)
                        .foregroundStyle(theme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.76)
                }

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(card.valueText)
                        .vitalFont(.metricValue)
                        .foregroundStyle(theme.textPrimary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)

                    if !card.unitText.isEmpty {
                        Text(card.unitText)
                            .vitalFont(.microLabel)
                            .foregroundStyle(theme.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }

                HStack(spacing: 4) {
                    Image(systemName: card.statusSymbol)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(card.statusColor)

                    Text(card.statusLabel)
                        .vitalFont(.microBold)
                        .foregroundStyle(card.statusColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Direita: Barra vertical de faixa pessoal (60 dias)
            VerticalRangeIndicatorView(
                normalizedPosition: card.normalizedPosition,
                tint: card.statusColor
            )
        }
        .frame(minHeight: 80, alignment: .center)
        .pixelCardStyle(
            horizontalPadding: 14,
            verticalPadding: 14,
            cornerRadius: 20
        )
        .contentShape(Rectangle())
    }

    // MARK: - Montagem dos 6 Cards Exatos (2×3)

    private func buildMonitorCards() -> [MonitorCardItem] {
        let isCalibrating = summary.baselines.calibrationStatus.isCalibrating

        // 1. Freq. Resp.
        let respVal = raw.respiratoryRateSummary.avg
        let respBaseline = summary.baselines.respiratoryRate
        let respBadge = resolveBadge(baseline: respBaseline, higherIsPositive: false, isCalibrating: isCalibrating)
        let respCard = MonitorCardItem(
            id: "resp_rate",
            title: "Freq. Resp.",
            icon: "wind",
            pixelAsset: .iconLungs,
            valueText: respVal.map { Self.formatDecimal($0, digits: 1) } ?? "--",
            unitText: respVal != nil ? "rpm" : "",
            statusLabel: respBadge.label,
            statusSymbol: respBadge.symbol,
            statusColor: respBadge.color,
            normalizedPosition: normalizedPosition(value: respVal, baseline: respBaseline),
            historyMetric: .respiratoryRate,
            inputs: [
                MetricInputItem(label: "Média do dia", value: respVal.map { "\(Self.formatDecimal($0, digits: 1)) rpm" } ?? "Sem dados"),
                MetricInputItem(label: "Faixa 60d", value: formatRange(respBaseline, digits: 1))
            ]
        )

        // 2. FC Repouso
        let rhrVal = raw.restingHeartRateBpm ?? raw.sleepHeartRateAvgBpm
        let rhrBaseline = raw.restingHeartRateBpm != nil
            ? summary.baselines.restingHeartRateBpm
            : summary.baselines.sleepHeartRateBpm
        let rhrBadge = resolveBadge(baseline: rhrBaseline, higherIsPositive: false, isCalibrating: isCalibrating)
        let rhrCard = MonitorCardItem(
            id: "resting_hr",
            title: "FC Repouso",
            icon: "heart.fill",
            pixelAsset: .iconHeart,
            valueText: rhrVal.map { Self.formatDecimal($0, digits: 1) } ?? "--",
            unitText: rhrVal != nil ? "bpm" : "",
            statusLabel: rhrBadge.label,
            statusSymbol: rhrBadge.symbol,
            statusColor: rhrBadge.color,
            normalizedPosition: normalizedPosition(value: rhrVal, baseline: rhrBaseline),
            historyMetric: .sleepHeartRate,
            inputs: [
                MetricInputItem(label: "FC Repouso", value: raw.restingHeartRateBpm.map { "\(Self.formatDecimal($0, digits: 1)) bpm" } ?? "Sem dados"),
                MetricInputItem(label: "FC Sono", value: raw.sleepHeartRateAvgBpm.map { "\(Self.formatDecimal($0, digits: 1)) bpm" } ?? "Sem dados"),
                MetricInputItem(label: "Faixa 60d", value: formatRange(rhrBaseline, digits: 0))
            ]
        )

        // 3. VFC (RMSSD) ou VFC (SDNN) — sempre explicitamente rotulada!
        let nightRMSSD = raw.nightRecovery?.nightRMSSDMs
        let hrvTitle = nightRMSSD != nil ? "VFC (RMSSD)" : "VFC (SDNN)"
        let hrvVal = nightRMSSD ?? raw.hrvAverageMs
        let hrvBaseline = summary.baselines.hrvSdnnMs
        let hrvBadge = resolveBadge(baseline: hrvBaseline, higherIsPositive: true, isCalibrating: isCalibrating)
        let hrvCard = MonitorCardItem(
            id: "hrv",
            title: hrvTitle,
            icon: "waveform.path.ecg",
            pixelAsset: .iconHRV,
            valueText: hrvVal.map { Self.formatDecimal($0, digits: 1) } ?? "--",
            unitText: hrvVal != nil ? "ms" : "",
            statusLabel: hrvBadge.label,
            statusSymbol: hrvBadge.symbol,
            statusColor: hrvBadge.color,
            normalizedPosition: normalizedPosition(value: raw.hrvAverageMs ?? hrvVal, baseline: hrvBaseline),
            historyMetric: .hrvSdnn,
            inputs: [
                MetricInputItem(label: hrvTitle, value: hrvVal.map { "\(Self.formatDecimal($0, digits: 1)) ms" } ?? "Sem dados"),
                MetricInputItem(label: "VFC (SDNN) dia", value: raw.hrvAverageMs.map { "\(Self.formatDecimal($0, digits: 1)) ms" } ?? "Sem dados"),
                MetricInputItem(label: "Faixa 60d", value: formatRange(hrvBaseline, digits: 0))
            ]
        )

        // 4. SpO2 (com fallback "--" elegante se ausente)
        let spo2Val = raw.oxygenSaturationPercent
        let spo2Baseline = summary.baselines.oxygenSaturationPercent
        let spo2Badge: (label: String, symbol: String, color: Color)
        let spo2Pos: Double?
        if let spo2Baseline {
            spo2Badge = resolveBadge(baseline: spo2Baseline, higherIsPositive: true, isCalibrating: isCalibrating)
            spo2Pos = normalizedPosition(value: spo2Val, baseline: spo2Baseline)
        } else if let spo2Val {
            if spo2Val >= 95.0 {
                spo2Badge = ("Normal", "checkmark.circle.fill", theme.statusGood)
                spo2Pos = min(max((spo2Val - 92.0) / 8.0, 0.2), 0.85)
            } else {
                spo2Badge = ("Abaixo", "arrow.down.circle.fill", theme.statusHigh)
                spo2Pos = 0.16
            }
        } else {
            spo2Badge = ("Sem dados", "minus.circle.fill", theme.statusNeutral)
            spo2Pos = nil
        }
        let spo2Card = MonitorCardItem(
            id: "spo2",
            title: "SpO2",
            icon: "lungs.fill",
            pixelAsset: .iconSpO2,
            valueText: spo2Val.map { Self.formatDecimal($0, digits: 1) } ?? "--",
            unitText: spo2Val != nil ? "%" : "",
            statusLabel: spo2Badge.label,
            statusSymbol: spo2Badge.symbol,
            statusColor: spo2Badge.color,
            normalizedPosition: spo2Pos,
            historyMetric: .oxygenSaturation,
            inputs: [
                MetricInputItem(label: "SpO2 médio", value: spo2Val.map { "\(Self.formatDecimal($0, digits: 1)) %" } ?? "Sem dados"),
                MetricInputItem(label: "Faixa 60d", value: spo2Baseline.map { formatRange($0, digits: 1) } ?? "95–100 %")
            ]
        )

        // 5. Temp. Pulso
        let tempVal = raw.wristTemperatureCelsius
        let tempBaseline = summary.baselines.wristTemperatureCelsius
        let tempBadge = resolveBadge(baseline: tempBaseline, higherIsPositive: false, isCalibrating: isCalibrating)
        let tempCard = MonitorCardItem(
            id: "wrist_temp",
            title: "Temp. Pulso",
            icon: "thermometer.medium",
            pixelAsset: .iconTemp,
            valueText: tempVal.map { Self.formatDecimal($0, digits: 1) } ?? "--",
            unitText: tempVal != nil ? "°C" : "",
            statusLabel: tempBadge.label,
            statusSymbol: tempBadge.symbol,
            statusColor: tempBadge.color,
            normalizedPosition: normalizedPosition(value: tempVal, baseline: tempBaseline),
            historyMetric: .wristTemperature,
            inputs: [
                MetricInputItem(label: "Temperatura hoje", value: tempVal.map { "\(Self.formatDecimal($0, digits: 2)) °C" } ?? "Sem dados"),
                MetricInputItem(label: "Faixa 60d", value: formatRange(tempBaseline, digits: 2))
            ]
        )

        // 6. Sono (sempre formato "Xh YYm")
        let sleepMins = raw.sleepSummary.totalAsleepMinutes
        let hasSleep = sleepMins > 0
        let sleepBaseline = summary.baselines.sleepMinutes
        let sleepBadge = resolveBadge(baseline: sleepBaseline, higherIsPositive: true, isCalibrating: isCalibrating)
        let sleepCard = MonitorCardItem(
            id: "sleep",
            title: "Sono",
            icon: "bed.double.fill",
            pixelAsset: .iconSleep,
            valueText: hasSleep ? raw.sleepSummary.formattedTotalAsleep : "--",
            unitText: "",
            statusLabel: sleepBadge.label,
            statusSymbol: sleepBadge.symbol,
            statusColor: sleepBadge.color,
            normalizedPosition: hasSleep ? normalizedPosition(value: Double(sleepMins), baseline: sleepBaseline) : nil,
            historyMetric: .sleepDuration,
            inputs: summary.sleepScore.inputsBreakdown
        )

        return [respCard, rhrCard, hrvCard, spo2Card, tempCard, sleepCard]
    }

    private func resolveBadge(
        baseline: MetricBaseline,
        higherIsPositive: Bool,
        isCalibrating: Bool
    ) -> (label: String, symbol: String, color: Color) {
        if baseline.status == .insufficientData {
            return ("Sem dados", "minus.circle.fill", theme.statusNeutral)
        }
        if isCalibrating && baseline.usedPopulationFallback {
            return ("Calibrando", "clock.fill", theme.statusHigh)
        }
        switch baseline.status {
        case .normal:
            return ("Normal", "checkmark.circle.fill", theme.statusGood)
        case .optimal:
            if higherIsPositive, let val = baseline.todayValue, let upper = baseline.upperBound, val > upper {
                return ("Acima", "arrow.up.circle.fill", theme.statusLow)
            }
            return ("Normal", "checkmark.circle.fill", theme.statusGood)
        case .high:
            if higherIsPositive {
                return ("Acima", "arrow.up.circle.fill", theme.statusLow)
            } else {
                return ("Acima", "arrow.up.circle.fill", theme.statusHigh)
            }
        case .low:
            if higherIsPositive {
                return ("Abaixo", "arrow.down.circle.fill", theme.statusHigh)
            } else {
                return ("Abaixo", "arrow.down.circle.fill", theme.statusLow)
            }
        case .insufficientData:
            return ("Sem dados", "minus.circle.fill", theme.statusNeutral)
        }
    }

    private func normalizedPosition(value: Double?, baseline: MetricBaseline) -> Double? {
        guard let value,
              let low = baseline.lowerBound,
              let high = baseline.upperBound,
              high > low else {
            return nil
        }
        let span = high - low
        // Zona central [0.25 ... 0.75] corresponde exatamente a [low ... high];
        // abaixo de 0.25 = abaixo da faixa; acima de 0.75 = acima da faixa.
        let expandedLow = low - span * 0.5
        let expandedHigh = high + span * 0.5
        let normalized = (value - expandedLow) / max(0.0001, expandedHigh - expandedLow)
        return min(max(normalized, 0.08), 0.92)
    }

    private func formatRange(_ baseline: MetricBaseline, digits: Int) -> String {
        guard let low = baseline.lowerBound, let high = baseline.upperBound else { return "--" }
        return "\(Self.formatDecimal(low, digits: digits))–\(Self.formatDecimal(high, digits: digits)) \(baseline.unit)"
    }

    private static func formatDecimal(_ value: Double, digits: Int) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.numberStyle = .decimal
        f.minimumFractionDigits = digits
        f.maximumFractionDigits = digits
        return f.string(from: NSNumber(value: value)) ?? String(format: "%.\(digits)f", value)
    }
}

// MARK: - Barra Vertical de Faixa Pessoal (Vertical Range Indicator)

/// Cápsula vertical editorial mostrando:
/// - Zona central colorida representando o baseline pessoal de 60 dias (25%–75% da altura)
/// - Pequenas marcações horizontais discretas acima e abaixo fora da faixa
/// - Ponto circular branco com borda/miolo colorido posicionado proporcionalmente à leitura atual
struct VerticalRangeIndicatorView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let normalizedPosition: Double?
    let tint: Color

    var body: some View {
        if theme.isEightBit {
            PixelVerticalRangeBarView(
                normalizedPosition: normalizedPosition,
                tint: tint
            )
        } else if theme.isPitWall {
            PitWallThermalSensorBarView(
                normalizedPosition: normalizedPosition,
                tint: tint
            )
        } else if theme.isSolarpunk {
            SolarpunkGraduatedPipetteView(
                normalizedPosition: normalizedPosition,
                tint: tint
            )
        } else if theme.isArtDeco {
            ArtDecoBrassElevatorIndicatorView(
                normalizedPosition: normalizedPosition,
                tint: tint
            )
        } else if theme.isCaliforniaSurf {
            CaliforniaSurfTideGaugeView(
                normalizedPosition: normalizedPosition,
                tint: tint
            )
        } else {
            classicBody
        }
    }

    @ViewBuilder
    private var classicBody: some View {
        let width: CGFloat = 18
        let height: CGFloat = 76
        let bandWidth: CGFloat = 10
        let bandHeight: CGFloat = 34
        let dotDiameter: CGFloat = 11

        ZStack {
            // Trilha vertical em cápsula sutil
            Capsule()
                .fill(theme.rangeIndicatorTrack)
                .overlay(
                    Capsule()
                        .strokeBorder(theme.border.opacity(0.75), lineWidth: 0.75)
                )

            // Marcações discretas fora da faixa (topo e base)
            VStack {
                Capsule()
                    .fill(theme.rangeIndicatorTick)
                    .frame(width: 6, height: 1.5)
                Spacer(minLength: 0)
                Capsule()
                    .fill(theme.rangeIndicatorTick)
                    .frame(width: 6, height: 1.5)
            }
            .padding(.vertical, 9)

            // Zona central de baseline colorida
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [
                            tint.opacity(theme.mode == .light ? 0.34 : 0.44),
                            tint.opacity(theme.mode == .light ? 0.18 : 0.24)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: bandWidth, height: bandHeight)

            // Ponto circular branco com borda/miolo colorido na posição proporcional
            if let position = normalizedPosition {
                let clamped = min(max(position, 0.08), 0.92)
                let usable = height - 12 - dotDiameter
                let yPos = 6 + (dotDiameter / 2) + ((1.0 - clamped) * usable)

                ZStack {
                    Circle()
                        .fill(theme.rangeIndicatorDotCenter)
                        .frame(width: dotDiameter, height: dotDiameter)
                        .overlay(
                            Circle()
                                .strokeBorder(tint, lineWidth: 2.5)
                        )
                        .shadow(color: tint.opacity(0.35), radius: 3, x: 0, y: 1)

                    Circle()
                        .fill(tint)
                        .frame(width: 3.5, height: 3.5)
                }
                .position(x: width / 2, y: yPos)
                .animation(
                    reduceMotion ? nil : .spring(response: 0.40, dampingFraction: 0.84),
                    value: clamped
                )
            }
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }
}
