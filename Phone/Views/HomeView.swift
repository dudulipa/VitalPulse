import SwiftUI

/// Aba Hoje: treinador com o insight do dia, Bateria Corporal, Esforço/Sono/Stress, metas e Monitor de Saúde.
struct HomeView: View {
    @Bindable var appState: AppState
    @Environment(\.vitalTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var isRadarBannerExpanded: Bool = false

    /// Resumo do dia só quando há leitura: sem ela o palco mostra "--".
    private var readableDay: (summary: ComputedDaySummary, raw: RawDayMetrics)? {
        guard let summary = appState.computedSummary, let raw = appState.rawMetrics,
              appState.currentDayHasBiometricData else { return nil }
        return (summary, raw)
    }

    var body: some View {
        LiveScenePage(
            backdrop: theme.assetResolver.activityBackgroundAsset,
            onRefresh: { await appState.refreshCurrentTab() }
        ) {
            TopNavigationBarView(appState: appState)
        } hero: {
            hero
        } content: {
            if let error = appState.dayReadErrorMessage {
                VitalErrorBannerView(
                    message: error,
                    onRetry: {
                        Task { await appState.refreshCurrentTab() }
                    },
                    onOpenProfile: {
                        appState.isProfileSheetPresented = true
                    }
                )
            }

            summaryTiles

            if let (summary, raw) = readableDay {
                insightCard(summary: summary, raw: raw)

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
            } else if appState.computedSummary != nil, appState.rawMetrics != nil {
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
                LoadingStateView(
                    message: "Carregando seus dados de \(appState.formattedSelectedDate)…",
                    cardCount: 2
                )
            }
        }
    }

    // MARK: - 1. Palco: treinador, balão e Bateria

    private var hero: some View {
        LiveStage {
            LiveCoach(pose: .home)
        } top: {
            LiveSpeechColumn {
                coachBubble
                statusPill
            }
        } bottom: {
            batteryBlock
        }
    }

    private var coachBubble: some View {
        let insight = readableDay.map { buildEditorialInsight(summary: $0.summary, raw: $0.raw) }
        let headline = insight?.title
            ?? (appState.computedSummary == nil ? "Buscando suas leituras…" : "Ainda não tenho leituras deste dia")

        return Button {
            appState.isAssistantSheetPresented = true
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(appState.dynamicGreeting())
                    .liveLabel(13, weight: .semibold)
                    .foregroundStyle(theme.liveBubbleSecondary)
                Text(headline)
                    .liveLabel(18, weight: .heavy)
                    .foregroundStyle(theme.liveInk)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if let insight {
                    Text("\(appState.formattedSelectedDate), \(insight.timestamp)")
                        .liveLabel(13, weight: .semibold)
                        .foregroundStyle(theme.liveBubbleSecondary)
                        .monospacedDigit()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .liveSpeechBubble()
        }
        .buttonStyle(LivePressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Toque para abrir o chat com o VitalPulse IA")
    }

    @ViewBuilder
    private var statusPill: some View {
        let status = appState.effectiveActivityStatus
        if status != .active {
            Button {
                appState.isActivityStatusSheetPresented = true
            } label: {
                HStack(spacing: Theme.Spacing.tight) {
                    VitalSymbol(status.symbolName)
                        .font(Theme.Typography.captionBold)
                    Text("\(status.title) • \(appState.activityStatusRecord.duration.displayLabel)")
                        .liveLabel(13)
                        .multilineTextAlignment(.leading)
                }
                .foregroundStyle(theme.liveInk)
                .padding(.horizontal, Theme.Spacing.sm)
                .padding(.vertical, Theme.Spacing.tight)
                .background(theme.liveFill(.orange), in: theme.pillShape)
            }
            .buttonStyle(LivePressStyle())
            .accessibilityHint("Toque para alterar o status de atividade")
        }
    }

    private var batteryBlock: some View {
        let level = readableDay?.summary.bodyBattery.left

        return Button {
            appState.isBodyBatteryDetailPresented = true
        } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                LiveHeroNumber(
                    value: level.map(String.init) ?? "--",
                    word: level.map { BatteryLevelBand(level: $0).label } ?? "Sem leitura"
                ) {
                    HStack(spacing: Theme.Spacing.xxs) {
                        Text("Bateria Corporal")
                        VitalSymbol("chevron.right")
                            .font(Theme.Typography.captionBold)
                    }
                }
                ThemedProgressBar(
                    progress: Double(level ?? 0) / 100,
                    tint: theme.liveFill(.gold),
                    height: 16
                )
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(LivePressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bateria Corporal")
        .accessibilityValue(level.map { "\($0) por cento, \(BatteryLevelBand(level: $0).label)" } ?? "Sem leitura")
        .accessibilityHint("Toque para ver a curva do dia e o que carregou e gastou")
    }

    // MARK: - 2. Esforço, Sono e Stress

    private var summaryTiles: some View {
        let summary = readableDay?.summary
        let strain = summary?.dailyStrainPercent
        let sleep = summary?.sleepScore.score
        let stress = summary.flatMap { StressAnalyticsEngine.latestMeasurement(from: $0.stress)?.score ?? $0.stress.current }

        return LiveTileRow {
            LiveTile(
                title: "Esforço",
                value: strain.map { "\($0)%" } ?? "--",
                symbol: "flame.fill",
                tint: .orange,
                progress: strain.map { Double($0) / 100 }
            ) {
                appState.selectedTab = .activity
            }
            .accessibilityHint("Toque para abrir seus treinos")

            LiveTile(
                title: "Sono",
                value: sleep.map { "\($0)%" } ?? "--",
                symbol: "moon.stars.fill",
                tint: .sky,
                progress: sleep.map { Double($0) / 100 }
            ) {
                appState.openHistory(
                    for: .sleepDuration,
                    inputs: appState.computedSummary?.sleepScore.inputsBreakdown ?? []
                )
            }
            .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")

            LiveTile(
                title: "Stress",
                value: stress.map(String.init) ?? "--",
                symbol: "waveform.path.ecg",
                tint: .mint,
                progress: stress.map { Double($0) / 100 }
            ) {
                appState.selectedTab = .stress
            }
            .accessibilityHint("Toque para abrir a aba Stress")
        }
    }

    // MARK: - 3. Análise da IA

    private func insightCard(summary: ComputedDaySummary, raw: RawDayMetrics) -> some View {
        let insight = buildEditorialInsight(summary: summary, raw: raw)

        return Button {
            appState.isAssistantSheetPresented = true
        } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                SignatureBadge(topic: .insight, accent: theme.accent)
                LiveSectionTitle(text: "Análise do dia") {
                    VitalSymbol("sparkles")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(theme.accent)
                }
                Text(insight.body)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textSecondary)
                    .lineSpacing(3)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: Theme.Spacing.xxs) {
                    Text("Conversar com a IA")
                        .liveLabel(14)
                    VitalSymbol("chevron.right")
                        .font(Theme.Typography.captionBold)
                }
                .foregroundStyle(theme.accent)
            }
            .vitalCard(cornerRadius: Theme.Radius.grouped)
            .contentShape(Rectangle())
        }
        .buttonStyle(LivePressStyle())
        .accessibilityElement(children: .combine)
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
            body = "Seu sono somou \(sleepDur) (nota \(sleepScore)%) e sua Bateria está em \(battery)%. Mantenha a rotina leve, proteja a região lesionada e acompanhe sua evolução com calma."
        case .onABreak:
            title = "Pausa ativa com recarga consistente"
            body = "Durante sua pausa dos treinos, o sono de \(sleepDur) sustentou sua Bateria em \(battery)%. Aproveite para consolidar horários regulares e manter a VFC estável."
        case .active:
            if napMinutes > 0 && napGain > 0 {
                let napFormatted = DurationFormatter.formatHoursMinutes(totalMinutes: napMinutes)
                title = "Cochilo recuperou +\(napGain) na sua energia"
                body = "Após \(sleepDur) de sono principal (nota \(sleepScore)%) e \(strain)% de esforço hoje, seu cochilo de \(napFormatted) devolveu +\(napGain) à Bateria Corporal, agora em \(battery)%. Excelente ritmo para fechar o dia equilibrado."
            } else if battery >= 75 && sleepScore >= 75 {
                title = "Boa reserva de energia para o dia"
                body = "Você dormiu \(sleepDur) (nota \(sleepScore)%) e mantém Bateria Corporal em \(battery)% com esforço de \(strain)%. Um cenário favorável para atividades moderadas a intensas respeitando pausas."
            } else if battery < 45 {
                title = "Energia mais baixa: reduza o ritmo"
                body = "Com Bateria em \(battery)% e esforço acumulado de \(strain)%, vale priorizar refeições leves, desacelerar à noite e buscar um horário consistente para dormir."
            } else {
                title = "Equilíbrio estável entre esforço e carga"
                body = "Seu sono somou \(sleepDur) (nota \(sleepScore)%), sustentando Bateria em \(battery)% frente a \(strain)% de esforço hoje. Toque para explorar detalhes com o VitalPulse IA."
            }
        }

        let referenceTime = summary.bodyBattery.timeline.last?.timestamp ?? summary.computedAt
        let timestamp = DateFormat.time.string(from: referenceTime)
        return (title, body, timestamp)
    }

    // MARK: - 4. Metas Diárias

    private func dailyGoalsSection(raw: RawDayMetrics, summary: ComputedDaySummary) -> some View {
        let goals = appState.userGoals
        let sleepMinutes = raw.sleepSummary.totalAsleepMinutes
        let steps = raw.steps ?? 0
        let activeKcal = Int((raw.activeEnergyKcal ?? 0).rounded())
        let workouts = WorkoutTotals(raw.workouts)
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: Theme.Spacing.xs),
            count: dynamicTypeSize.isAccessibilitySize ? 1 : 2
        )

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            LiveSectionTitle(text: appState.isToday ? "Metas de hoje" : "Metas do dia") {
                Button {
                    appState.isProfileSheetPresented = true
                } label: {
                    Text("Editar")
                        .liveLabel(15)
                        .foregroundStyle(theme.accent)
                        .padding(.vertical, Theme.Spacing.xs)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Editar metas diárias")
            }

            LazyVGrid(columns: columns, spacing: Theme.Spacing.xs) {
                goalTile(
                    "Sono", symbol: "moon.stars.fill", tint: .sky,
                    value: DurationFormatter.formatHoursMinutes(totalMinutes: sleepMinutes),
                    target: "de \(goals.formattedSleepTarget)",
                    progress: Double(sleepMinutes) / Double(max(1, goals.sleepTargetMinutes)),
                    metric: .sleepDuration,
                    inputs: summary.sleepScore.inputsBreakdown
                )
                goalTile(
                    "Passos", symbol: "figure.walk", tint: .orange,
                    value: DecimalFormat.string(steps),
                    target: "de \(DecimalFormat.string(goals.stepsTarget))",
                    progress: Double(steps) / Double(max(1, goals.stepsTarget)),
                    metric: .steps
                )
                goalTile(
                    "Calorias", symbol: "flame.fill", tint: .mint,
                    value: DecimalFormat.string(activeKcal),
                    target: "de \(DecimalFormat.string(goals.activeEnergyTargetKcal)) kcal",
                    progress: Double(activeKcal) / Double(max(1, goals.activeEnergyTargetKcal)),
                    metric: .activeEnergy
                )
                goalTile(
                    "Treino", symbol: "figure.run", tint: .violet,
                    value: DurationFormatter.formatHoursMinutes(totalMinutes: workouts.minutes),
                    target: workouts.count == 0
                        ? "Sem treino no dia"
                        : "\(workouts.count) \(workouts.count == 1 ? "treino" : "treinos")",
                    progress: workouts.count == 0 ? 0 : 1,
                    metric: .workoutDuration
                )
            }
        }
    }

    private func goalTile(
        _ title: String,
        symbol: String,
        tint: LiveTint,
        value: String,
        target: String,
        progress: Double,
        metric: HistoryMetricKind,
        inputs: [MetricInputItem] = []
    ) -> some View {
        let isDone = progress >= 1
        return LiveTile(
            title: title,
            value: value,
            caption: isDone ? "\(target), meta batida" : target,
            symbol: symbol,
            tint: tint,
            progress: progress,
            gauge: .bar,
            isDone: isDone
        ) {
            appState.openHistory(for: metric, inputs: inputs)
        }
        .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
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
        .vitalCard(.tinted(theme.warningForeground), padding: Theme.Spacing.sm)
    }
}

// MARK: - Monitor de Saúde (seis colunas com a faixa pessoal de cada sinal)

struct HealthMonitorGridView: View {
    @Bindable var appState: AppState
    let summary: ComputedDaySummary
    let raw: RawDayMetrics

    @Environment(\.vitalTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private struct MonitorCardItem: Identifiable {
        let id: String
        let title: String
        let shortTitle: String
        let icon: String
        let valueText: String
        let unitText: String
        /// Unidade da coluna estreita, quando ela também diz qual é a métrica ("ms RMSSD").
        var shortUnit: String?
        let statusLabel: String
        let statusSymbol: String
        let statusColor: Color
        let normalizedPosition: Double?
        let historyMetric: HistoryMetricKind
        let inputs: [MetricInputItem]
    }

    var body: some View {
        let cards = buildMonitorCards()
        let inRange = cards.filter { $0.statusLabel == "Normal" }.count

        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            LiveSectionTitle(text: "Monitor de Saúde") {
                Text("\(inRange) de \(cards.count) na faixa")
                    .liveLabel(14)
                    .foregroundStyle(inRange == cards.count ? theme.statusGood : theme.textSecondary)
                    .monospacedDigit()
            }

            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    ForEach(cards) { card in
                        monitorButton(card) { monitorRow(card) }
                    }
                }
            } else {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(cards) { card in
                        monitorButton(card) { monitorColumn(card) }
                    }
                }
            }

            Text("Normal é a sua própria faixa dos últimos 60 dias. \(summary.baselines.calibrationStatus.badgeText).")
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
        }
        .vitalCard(cornerRadius: Theme.Radius.grouped)
    }

    private func monitorButton<Label: View>(_ card: MonitorCardItem, @ViewBuilder label: () -> Label) -> some View {
        Button {
            appState.openHistory(for: card.historyMetric, inputs: card.inputs)
        } label: {
            label().contentShape(Rectangle())
        }
        .buttonStyle(LivePressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(card.title)
        .accessibilityValue("\(card.valueText)\(card.unitText.isEmpty ? "" : " \(card.unitText)"), \(card.statusLabel)")
        .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
    }

    private func monitorColumn(_ card: MonitorCardItem) -> some View {
        VStack(spacing: Theme.Spacing.tight) {
            VitalSymbol(card.icon)
                .font(Theme.Typography.headline)
                .foregroundStyle(theme.liveText(tint(for: card)))
            VerticalRangeIndicatorView(normalizedPosition: card.normalizedPosition, tint: theme.liveText(tint(for: card)))
            VStack(spacing: 1) {
                // O espaço por trás guarda a altura da linha: as seis colunas ficam alinhadas
                // mesmo sem unidade ou com o valor encolhido ("7h 28m").
                ZStack {
                    Text(verbatim: " ")
                    theme.liveValue(card.valueText, size: 15).foregroundStyle(theme.textPrimary)
                }
                .liveDisplay(theme.isEightBit ? 15 : 17)
                .monospacedDigit()
                ZStack {
                    Text(verbatim: " ")
                    Text(card.shortUnit ?? card.unitText).foregroundStyle(theme.textSecondary)
                }
                .liveLabel(11, weight: .semibold)
                Text(card.shortTitle)
                    .liveLabel(12)
                    .foregroundStyle(theme.textPrimary)
                Text(card.statusLabel)
                    .liveLabel(11)
                    .foregroundStyle(card.statusColor)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity)
    }

    private func monitorRow(_ card: MonitorCardItem) -> some View {
        HStack(spacing: Theme.Spacing.sm) {
            LiveIconBadge(symbol: card.icon, tint: tint(for: card))
            VStack(alignment: .leading, spacing: 2) {
                Text(card.title)
                    .liveLabel(15)
                    .foregroundStyle(theme.textSecondary)
                Text("\(card.valueText) \(card.unitText)")
                    .liveDisplay(20)
                    .foregroundStyle(theme.textPrimary)
                HStack(spacing: Theme.Spacing.xxs) {
                    VitalSymbol(card.statusSymbol).font(Theme.Typography.captionBold)
                    Text(card.statusLabel).liveLabel(14)
                }
                .foregroundStyle(card.statusColor)
            }
            Spacer(minLength: 0)
        }
    }

    private func tint(for card: MonitorCardItem) -> LiveTint {
        switch card.id {
        case "resp_rate": return .mint
        case "resting_hr": return .coral
        case "hrv": return .violet
        case "wrist_temp": return .gold
        default: return .sky
        }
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
            title: "Frequência respiratória",
            shortTitle: "Resp.",
            icon: "wind",
            valueText: respVal.map { DecimalFormat.string($0, digits: 1) } ?? "--",
            unitText: respVal != nil ? "rpm" : "",
            statusLabel: respBadge.label,
            statusSymbol: respBadge.symbol,
            statusColor: respBadge.color,
            normalizedPosition: normalizedPosition(value: respVal, baseline: respBaseline),
            historyMetric: .respiratoryRate,
            inputs: [
                MetricInputItem(label: "Média do dia", value: respVal.map { "\(DecimalFormat.string($0, digits: 1)) rpm" } ?? "Sem dados"),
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
            title: "FC de repouso",
            shortTitle: "FC rep.",
            icon: "heart.fill",
            valueText: rhrVal.map { DecimalFormat.string($0, digits: 1) } ?? "--",
            unitText: rhrVal != nil ? "bpm" : "",
            statusLabel: rhrBadge.label,
            statusSymbol: rhrBadge.symbol,
            statusColor: rhrBadge.color,
            normalizedPosition: normalizedPosition(value: rhrVal, baseline: rhrBaseline),
            historyMetric: .sleepHeartRate,
            inputs: [
                MetricInputItem(label: "FC Repouso", value: raw.restingHeartRateBpm.map { "\(DecimalFormat.string($0, digits: 1)) bpm" } ?? "Sem dados"),
                MetricInputItem(label: "FC Sono", value: raw.sleepHeartRateAvgBpm.map { "\(DecimalFormat.string($0, digits: 1)) bpm" } ?? "Sem dados"),
                MetricInputItem(label: "Faixa 60d", value: formatRange(rhrBaseline, digits: 0))
            ]
        )

        // 3. VFC (RMSSD) ou VFC (SDNN): valor, faixa e rótulo da MESMA métrica (mesma função do Watch).
        let monitorHRV = BaselineEngine.monitorHRV(rawMetrics: raw, baselines: summary.baselines)
        let hrvTitle = monitorHRV.label
        let hrvBaseline = monitorHRV.baseline
        let hrvVal = hrvBaseline.todayValue
        let hrvBadge = resolveBadge(baseline: hrvBaseline, higherIsPositive: true, isCalibrating: isCalibrating)
        let hrvCard = MonitorCardItem(
            id: "hrv",
            title: hrvTitle,
            shortTitle: "VFC",
            icon: "waveform.path.ecg",
            valueText: hrvVal.map { DecimalFormat.string($0, digits: 1) } ?? "--",
            unitText: hrvVal != nil ? "ms" : "",
            shortUnit: hrvTitle.contains("RMSSD") ? "ms RMSSD" : "ms SDNN",
            statusLabel: hrvBadge.label,
            statusSymbol: hrvBadge.symbol,
            statusColor: hrvBadge.color,
            normalizedPosition: normalizedPosition(value: hrvVal, baseline: hrvBaseline),
            historyMetric: .hrvSdnn,
            inputs: [
                MetricInputItem(label: hrvTitle, value: hrvVal.map { "\(DecimalFormat.string($0, digits: 1)) ms" } ?? "Sem dados"),
                MetricInputItem(label: "VFC (SDNN) dia", value: raw.hrvAverageMs.map { "\(DecimalFormat.string($0, digits: 1)) ms" } ?? "Sem dados"),
                MetricInputItem(label: "Faixa 60d", value: formatRange(hrvBaseline, digits: 0))
            ]
        )

        // 4. SpO2 (com fallback "--" elegante se ausente)
        let spo2Val = raw.oxygenSaturationPercent
        let spo2Baseline = summary.baselines.oxygenSaturationPercent
        let spo2Badge: (label: String, symbol: String, color: Color)
        if let spo2Baseline {
            spo2Badge = resolveBadge(baseline: spo2Baseline, higherIsPositive: true, isCalibrating: isCalibrating)
        } else if let spo2Val {
            spo2Badge = spo2Val >= 95.0
                ? ("Normal", "checkmark.circle.fill", theme.statusGood)
                : ("Abaixo", "arrow.down.circle.fill", theme.statusHigh)
        } else {
            spo2Badge = ("Sem dados", "minus.circle.fill", theme.statusNeutral)
        }
        let spo2Card = MonitorCardItem(
            id: "spo2",
            title: "Oxigênio no sangue (SpO2)",
            shortTitle: "SpO2",
            icon: "lungs.fill",
            valueText: spo2Val.map { "\(Int($0.rounded()))%" } ?? "--",
            unitText: "",
            statusLabel: spo2Badge.label,
            statusSymbol: spo2Badge.symbol,
            statusColor: spo2Badge.color,
            normalizedPosition: PersonalRangeBar.position(
                of: spo2Val,
                low: spo2Baseline?.lowerBound ?? 95,
                high: spo2Baseline?.upperBound ?? 100
            ),
            historyMetric: .oxygenSaturation,
            inputs: [
                MetricInputItem(label: "SpO2 médio", value: spo2Val.map { "\(Int($0.rounded()))%" } ?? "Sem dados"),
                MetricInputItem(label: "Faixa de referência", value: spo2Baseline.map { formatRange($0, digits: 0) } ?? "95–100%")
            ]
        )

        // 5. Temp. Pulso
        let tempVal = raw.wristTemperatureCelsius
        let tempBaseline = summary.baselines.wristTemperatureCelsius
        let tempBadge = resolveBadge(baseline: tempBaseline, higherIsPositive: false, isCalibrating: isCalibrating)
        let tempCard = MonitorCardItem(
            id: "wrist_temp",
            title: "Temperatura do pulso",
            shortTitle: "Temp.",
            icon: "thermometer.medium",
            valueText: tempVal.map { DecimalFormat.string($0, digits: 1) } ?? "--",
            unitText: tempVal != nil ? "°C" : "",
            statusLabel: tempBadge.label,
            statusSymbol: tempBadge.symbol,
            statusColor: tempBadge.color,
            normalizedPosition: normalizedPosition(value: tempVal, baseline: tempBaseline),
            historyMetric: .wristTemperature,
            inputs: [
                MetricInputItem(label: "Temperatura hoje", value: tempVal.map { "\(DecimalFormat.string($0, digits: 2)) °C" } ?? "Sem dados"),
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
            shortTitle: "Sono",
            icon: "bed.double.fill",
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
              let high = baseline.upperBound else {
            return nil
        }
        return PersonalRangeBar.position(of: value, low: low, high: high)
    }

    private func formatRange(_ baseline: MetricBaseline, digits: Int) -> String {
        guard let low = baseline.lowerBound, let high = baseline.upperBound else { return "--" }
        let separator = baseline.unit == "%" ? "" : " "  // SpO2 "95–100%", sem espaço
        return "\(DecimalFormat.string(low, digits: digits))–\(DecimalFormat.string(high, digits: digits))\(separator)\(baseline.unit)"
    }

}

// MARK: - Tubo de faixa pessoal

/// Tubo da faixa pessoal de 60 dias: a faixa clara é o normal da pessoa e a esfera, a leitura do dia.
/// Cada tema ilustrado tem o seu instrumento (HP, sensor, pipeta, elevador, maré).
struct VerticalRangeIndicatorView: View {
    @Environment(\.vitalTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let normalizedPosition: Double?
    let tint: Color

    private static let size = CGSize(width: 26, height: 112)

    var body: some View {
        Group {
            switch theme.mode {
            case .light, .darkGray, .megaDark:
                tube
            case .eightBit:
                PixelVerticalRangeBarView(normalizedPosition: normalizedPosition, tint: tint).scaleEffect(Self.themedScale)
            case .pitWall:
                PitWallThermalSensorBarView(normalizedPosition: normalizedPosition, tint: tint).scaleEffect(Self.themedScale)
            case .solarpunk:
                SolarpunkGraduatedPipetteView(normalizedPosition: normalizedPosition, tint: tint).scaleEffect(Self.themedScale)
            case .artDeco:
                ArtDecoBrassElevatorIndicatorView(normalizedPosition: normalizedPosition, tint: tint).scaleEffect(Self.themedScale)
            case .californiaSurf:
                CaliforniaSurfTideGaugeView(normalizedPosition: normalizedPosition, tint: tint).scaleEffect(Self.themedScale)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .accessibilityHidden(true)
    }

    /// Os instrumentos dos temas têm 76–78 pt de altura.
    private static let themedScale: CGFloat = size.height / 78

    private var tube: some View {
        let dot: CGFloat = 20
        let position = normalizedPosition.map { min(max($0, 0), 1) }

        return ZStack(alignment: .bottom) {
            Capsule().fill(theme.ringTrack.opacity(0.7))
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(theme.textPrimary.opacity(theme.mode == .light ? 0.16 : 0.26))
                .frame(height: Self.size.height * (PersonalRangeBar.zone.upperBound - PersonalRangeBar.zone.lowerBound))
                .padding(.bottom, Self.size.height * PersonalRangeBar.zone.lowerBound)
            if let position {
                Circle()
                    .fill(tint)
                    .overlay { Circle().strokeBorder(theme.surface, lineWidth: 3) }
                    .frame(width: dot, height: dot)
                    .padding(.bottom, 3 + position * (Self.size.height - dot - 6))
                    .animation(reduceMotion ? nil : .spring(response: 0.40, dampingFraction: 0.84), value: position)
            }
        }
    }
}
