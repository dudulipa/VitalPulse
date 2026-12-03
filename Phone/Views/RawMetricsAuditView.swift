import SwiftUI

struct RawMetricsAuditView: View {
    let appState: AppState
    @Environment(\.vitalTheme) private var theme

    @State private var isHRVExpanded: Bool = false

    private var compactThreeColumns: [GridItem] {
        [GridItem(.adaptive(minimum: Theme.Sizes.minCompactColumnWidth), spacing: Theme.Spacing.sm)]
    }

    private var twoColumns: [GridItem] {
        [GridItem(.adaptive(minimum: Theme.Sizes.minGridColumnWidth), spacing: Theme.Spacing.sm)]
    }

    private var actionColumns: [GridItem] {
        [GridItem(.adaptive(minimum: Theme.Sizes.minGridColumnWidth), spacing: Theme.Spacing.sm)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            headerSection
            quickActionsRow

            if let metrics = appState.rawMetrics {
                activitySection(metrics)
                heartAndRecoverySection(metrics)
                sleepSection(metrics.sleepSummary)
                nocturnalVitalsSection(metrics)
                workoutsSection(metrics)
                errorsSection(metrics.metricErrors)
            } else {
                loadingPlaceholderCard
            }
        }
    }

    // MARK: - Header & Quick Actions

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                Text("Vitals")
                    .font(Theme.Typography.largeTitle)
                    .foregroundStyle(theme.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                if appState.isLoadingRawMetrics || appState.isBusy {
                    ProgressView()
                        .tint(theme.accent)
                        .accessibilityLabel("Carregando métricas")
                } else {
                    modePill
                }
            }

            Text(headerSubtitle)
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
        }
    }

    private var headerSubtitle: String {
        if let fetchedAt = appState.rawMetrics?.fetchedAt {
            let timeText = Self.formatTime(fetchedAt)
            return "Conferência Bruta (Fase A2) • \(appState.formattedSelectedDate) • \(timeText)"
        }
        return "Conferência Bruta (Fase A2) • \(appState.formattedSelectedDate)"
    }

    private var modePill: some View {
        Text(appState.modeLabel)
            .font(Theme.Typography.captionBold)
            .foregroundStyle(
                appState.isMockMode
                    ? theme.mockBadgeForeground
                    : theme.liveBadgeForeground
            )
            .padding(.horizontal, Theme.Spacing.xs)
            .padding(.vertical, Theme.Spacing.xxs)
            .background(
                appState.isMockMode
                    ? theme.mockBadgeBackground
                    : theme.liveBadgeBackground
            )
            .clipShape(Capsule())
    }

    private var quickActionsRow: some View {
        LazyVGrid(columns: actionColumns, spacing: Theme.Spacing.sm) {
            Button {
                Task {
                    await appState.requestAuthorizationAndReload()
                }
            } label: {
                HStack(spacing: Theme.Spacing.xs) {
                    VitalSymbol("heart.text.square.fill")
                    Text("Atualizar Permissões Saúde")
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }
                .font(Theme.Typography.captionBold)
                .foregroundStyle(theme.onAccent)
                .frame(maxWidth: .infinity, minHeight: Theme.Sizes.buttonMinHeight)
                .padding(.horizontal, Theme.Spacing.sm)
                .padding(.vertical, Theme.Spacing.xs)
                .background(theme.batteryLow)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                .opacity(appState.isBusy ? Theme.Sizes.disabledOpacity : 1)
            }
            .buttonStyle(.plain)
            .disabled(appState.isBusy)

            Button {
                appState.triggerManualReload()
            } label: {
                HStack(spacing: Theme.Spacing.xs) {
                    VitalSymbol("arrow.clockwise")
                    Text("Recarregar Dados")
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }
                .font(Theme.Typography.captionBold)
                .foregroundStyle(theme.accent)
                .frame(maxWidth: .infinity, minHeight: Theme.Sizes.buttonMinHeight)
                .padding(.horizontal, Theme.Spacing.sm)
                .padding(.vertical, Theme.Spacing.xs)
                .background(theme.accentSoft)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                .opacity(appState.isLoadingRawMetrics ? Theme.Sizes.disabledOpacity : 1)
            }
            .buttonStyle(.plain)
            .disabled(appState.isLoadingRawMetrics)
        }
    }

    private var loadingPlaceholderCard: some View {
        HStack(spacing: Theme.Spacing.sm) {
            ProgressView()
                .tint(theme.accent)
            Text("Consultando dados brutos para \(appState.formattedSelectedDate)...")
                .font(Theme.Typography.subheadline)
                .foregroundStyle(theme.textSecondary)
        }
        .vitalCard()
    }

    // MARK: - 1. Atividade Acumulada

    private func activitySection(_ metrics: RawDayMetrics) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            sectionTitle("1. Atividade Acumulada", badge: ".cumulativeSum")

            LazyVGrid(columns: compactThreeColumns, spacing: Theme.Spacing.sm) {
                compactMetricTile(
                    title: "Passos",
                    value: metrics.steps.map { Self.formatInt($0) } ?? "--",
                    unit: "passos",
                    icon: "figure.walk",
                    accent: theme.accent
                )
                compactMetricTile(
                    title: "Ativas",
                    value: metrics.activeEnergyKcal.map { Self.formatInt(Int($0.rounded())) } ?? "--",
                    unit: "kcal",
                    icon: "flame.fill",
                    accent: theme.batteryLow
                )
                compactMetricTile(
                    title: "Repouso",
                    value: metrics.basalEnergyKcal.map { Self.formatInt(Int($0.rounded())) } ?? "--",
                    unit: "kcal",
                    icon: "bolt.fill",
                    accent: theme.batteryMedium
                )
            }
        }
    }

    // MARK: - 2. Coração e Recuperação

    private func heartAndRecoverySection(_ metrics: RawDayMetrics) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            sectionTitle("2. Coração e Recuperação", badge: "HealthKit")

            LazyVGrid(columns: twoColumns, spacing: Theme.Spacing.sm) {
                compactMetricTile(
                    title: "FC em Repouso",
                    value: metrics.restingHeartRateBpm.map { Self.formatDecimal($0, digits: 0) } ?? "--",
                    unit: "bpm",
                    icon: "heart.fill",
                    accent: theme.batteryLow
                )

                compactMetricTile(
                    title: "Recuperação 1 min",
                    value: metrics.heartRateRecoveryBpm.map { Self.formatDecimal($0, digits: 0) } ?? "--",
                    unit: "bpm",
                    icon: "arrow.down.heart.fill",
                    accent: theme.batteryHigh
                )
            }

            // Frequência Cardíaca resumo
            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                HStack {
                    Label("Frequência Cardíaca", vitalSymbol: "waveform.path.ecg")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(theme.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    Text("\(metrics.heartRateSummary.sampleCount) amostras")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.textSecondary)
                }

                LazyVGrid(columns: compactThreeColumns, spacing: Theme.Spacing.xs) {
                    miniStatPill(
                        label: "Mín",
                        value: metrics.heartRateSummary.minBpm.map { "\(Self.formatDecimal($0, digits: 0)) bpm" } ?? "--"
                    )
                    miniStatPill(
                        label: "Média",
                        value: metrics.heartRateSummary.avgBpm.map { "\(Self.formatDecimal($0, digits: 0)) bpm" } ?? "--"
                    )
                    miniStatPill(
                        label: "Máx",
                        value: metrics.heartRateSummary.maxBpm.map { "\(Self.formatDecimal($0, digits: 0)) bpm" } ?? "--"
                    )
                }

                HStack {
                    Text("Última leitura")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                    Spacer()
                    Text(
                        metrics.heartRateSummary.latestBpm.map { "\(Self.formatDecimal($0, digits: 0)) bpm" } ?? "--"
                    )
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textPrimary)
                }
            }
            .vitalCard()

            // VFC (SDNN)
            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                HStack {
                    Label("VFC (SDNN)", vitalSymbol: "heart.circle.fill")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(theme.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    Text("\(metrics.hrvSamples.count) amostras")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.textSecondary)
                }

                LazyVGrid(columns: twoColumns, spacing: Theme.Spacing.xs) {
                    miniStatPill(
                        label: "Média do dia",
                        value: metrics.hrvAverageMs.map { "\(Self.formatDecimal($0, digits: 1)) ms" } ?? "--"
                    )
                    miniStatPill(
                        label: "Última amostra",
                        value: metrics.hrvLatestMs.map { "\(Self.formatDecimal($0, digits: 1)) ms" } ?? "--"
                    )
                }

                if !metrics.hrvSamples.isEmpty {
                    DisclosureGroup(isExpanded: $isHRVExpanded) {
                        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                            ForEach(metrics.hrvSamples) { sample in
                                HStack(spacing: Theme.Spacing.xs) {
                                    Text(Self.formatTime(sample.date))
                                        .font(Theme.Typography.mono)
                                        .foregroundStyle(theme.textSecondary)
                                    Text(sample.sourceName)
                                        .font(Theme.Typography.caption)
                                        .foregroundStyle(theme.textSecondary)
                                        .lineLimit(1)
                                    Spacer(minLength: Theme.Spacing.xs)
                                    Text("\(Self.formatDecimal(sample.value, digits: 1)) ms")
                                        .font(Theme.Typography.subheadline)
                                        .foregroundStyle(theme.textPrimary)
                                }
                                .padding(.vertical, Theme.Spacing.xxs)
                            }
                        }
                        .padding(.top, Theme.Spacing.xs)
                    } label: {
                        Text("Ver amostras de VFC (SDNN) (\(metrics.hrvSamples.count))")
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(theme.accent)
                    }
                    .tint(theme.accent)
                } else {
                    Text("Nenhuma amostra de VFC (SDNN) registrada neste dia.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                }
            }
            .vitalCard()
        }
    }

    // MARK: - 3. Sono (Janela Noturna)

    private func sleepSection(_ sleep: RawSleepSummary) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            sectionTitle("3. Sono (Janela Noturna)", badge: "18h → 14h")

            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                        Label("Total Dormido", vitalSymbol: "bed.double.fill")
                            .font(Theme.Typography.headline)
                            .foregroundStyle(theme.textPrimary)
                        Spacer(minLength: Theme.Spacing.xs)
                        sleepSourceBadge(sleep.selectedSourceDescription)
                    }

                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        Label("Total Dormido", vitalSymbol: "bed.double.fill")
                            .font(Theme.Typography.headline)
                            .foregroundStyle(theme.textPrimary)
                        sleepSourceBadge(sleep.selectedSourceDescription)
                    }
                }

                HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.sm) {
                    Text(sleep.rawSampleCount > 0 ? sleep.formattedTotalAsleep : "--")
                        .font(Theme.Typography.metricHero)
                        .foregroundStyle(theme.textPrimary)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                        .lineLimit(1)

                    Spacer(minLength: Theme.Spacing.xs)

                    Text("\(sleep.rawSampleCount) segm.")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.textSecondary)
                }

                if let start = sleep.bedtimeStart, let end = sleep.wakeTimeEnd {
                    Text("Janela detectada: \(Self.formatTime(start)) → \(Self.formatTime(end))")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                }

                LazyVGrid(columns: compactThreeColumns, spacing: Theme.Spacing.xs) {
                    miniStatPill(
                        label: "REM",
                        value: RawSleepSummary.formatDuration(minutes: sleep.remMinutes)
                    )
                    miniStatPill(
                        label: "Essencial",
                        value: RawSleepSummary.formatDuration(minutes: sleep.coreMinutes)
                    )
                    miniStatPill(
                        label: "Profundo",
                        value: RawSleepSummary.formatDuration(minutes: sleep.deepMinutes)
                    )
                    miniStatPill(
                        label: "Acordado",
                        value: RawSleepSummary.formatDuration(minutes: sleep.awakeMinutes)
                    )
                    miniStatPill(
                        label: "Na Cama",
                        value: RawSleepSummary.formatDuration(minutes: sleep.inBedMinutes)
                    )
                    if sleep.unspecifiedMinutes > 0 {
                        miniStatPill(
                            label: "Não especif.",
                            value: RawSleepSummary.formatDuration(minutes: sleep.unspecifiedMinutes)
                        )
                    }
                }
            }
            .vitalCard()
        }
    }

    private func sleepSourceBadge(_ text: String) -> some View {
        Text(text)
            .font(Theme.Typography.captionBold)
            .foregroundStyle(theme.accent)
            .padding(.horizontal, Theme.Spacing.xs)
            .padding(.vertical, Theme.Spacing.xxs)
            .background(theme.accentSoft)
            .clipShape(Capsule())
    }

    // MARK: - 4. Sinais Vitais Noturnos

    private func nocturnalVitalsSection(_ metrics: RawDayMetrics) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            sectionTitle("4. Sinais Vitais Noturnos", badge: "Watch")

            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                HStack {
                    Label("Frequência Respiratória", vitalSymbol: "wind")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(theme.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    Text("\(metrics.respiratoryRateSummary.sampleCount) amostras")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.textSecondary)
                }

                LazyVGrid(columns: compactThreeColumns, spacing: Theme.Spacing.xs) {
                    miniStatPill(
                        label: "Média",
                        value: metrics.respiratoryRateSummary.avg.map { "\(Self.formatDecimal($0, digits: 1)) resp/min" } ?? "--"
                    )
                    miniStatPill(
                        label: "Mín",
                        value: metrics.respiratoryRateSummary.min.map { "\(Self.formatDecimal($0, digits: 1)) resp/min" } ?? "--"
                    )
                    miniStatPill(
                        label: "Máx",
                        value: metrics.respiratoryRateSummary.max.map { "\(Self.formatDecimal($0, digits: 1)) resp/min" } ?? "--"
                    )
                }
            }
            .vitalCard()

            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                HStack {
                    Label("Temperatura do Pulso", vitalSymbol: "thermometer.medium")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(theme.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    if let tempDate = metrics.wristTemperatureDate {
                        Text(Self.formatTime(tempDate))
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(theme.textSecondary)
                    }
                }

                HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xxs) {
                    Text(
                        metrics.wristTemperatureCelsius.map { Self.formatDecimal($0, digits: 2) } ?? "--"
                    )
                    .font(Theme.Typography.metricValue)
                    .foregroundStyle(theme.textPrimary)

                    Text("°C")
                        .font(Theme.Typography.metricUnit)
                        .foregroundStyle(theme.textSecondary)
                }

                Text("Requer Foco Sono ativo durante a noite no Apple Watch (Series 8+ / Ultra).")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .vitalCard()
        }
    }

    // MARK: - 5. Treinos

    private func workoutsSection(_ metrics: RawDayMetrics) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            sectionTitle("5. Treinos", badge: "Dia + 14d")

            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                Text("Treinos de \(appState.formattedSelectedDate) (\(metrics.workouts.count))")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(theme.textPrimary)

                if metrics.workouts.isEmpty {
                    Text("Nenhum treino registrado neste dia.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                } else {
                    ForEach(metrics.workouts) { workout in
                        workoutRow(workout, showDate: false)
                    }
                }
            }
            .vitalCard()

            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                Text("Últimos 5 Treinos (14 dias)")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(theme.textPrimary)

                if metrics.recentWorkouts.isEmpty {
                    Text("Nenhum treino encontrado nos últimos 14 dias.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(theme.textSecondary)
                } else {
                    ForEach(metrics.recentWorkouts) { workout in
                        workoutRow(workout, showDate: true)
                    }
                }
            }
            .vitalCard()
        }
    }

    private func workoutRow(_ workout: RawWorkoutSummary, showDate: Bool) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Spacing.xs) {
                    Text(workout.activityName)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    gpsBadge(hasGPS: workout.hasGPSRoute, points: workout.routePointCount)
                }

                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(workout.activityName)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                    gpsBadge(hasGPS: workout.hasGPSRoute, points: workout.routePointCount)
                }
            }

            Text(workoutSubtitle(workout, showDate: showDate))
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)

            LazyVGrid(columns: compactThreeColumns, spacing: Theme.Spacing.xs) {
                miniStatPill(label: "Duração", value: workout.formattedDuration)
                miniStatPill(
                    label: "Energia",
                    value: workout.activeEnergyKcal.map { "\(Self.formatInt(Int($0.rounded()))) kcal" } ?? "--"
                )
                miniStatPill(
                    label: "Distância",
                    value: workout.distanceMeters.map { "\(Self.formatDecimal($0 / 1000.0, digits: 2)) km" } ?? "--"
                )
            }

            HStack(spacing: Theme.Spacing.md) {
                Text(
                    "FC média: " + (workout.avgHeartRateBpm.map { "\(Self.formatDecimal($0, digits: 0)) bpm" } ?? "--")
                )
                Text(
                    "FC máx: " + (workout.maxHeartRateBpm.map { "\(Self.formatDecimal($0, digits: 0)) bpm" } ?? "--")
                )
            }
            .font(Theme.Typography.caption)
            .foregroundStyle(theme.textSecondary)
        }
        .padding(Theme.Spacing.sm)
        .background(theme.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
    }

    private func workoutSubtitle(_ workout: RawWorkoutSummary, showDate: Bool) -> String {
        if showDate {
            return "\(Self.formatShortDateTime(workout.startDate)) • \(workout.sourceName)"
        }
        return "\(Self.formatTime(workout.startDate)) – \(Self.formatTime(workout.endDate)) • \(workout.sourceName)"
    }

    private func gpsBadge(hasGPS: Bool, points: Int) -> some View {
        Text(hasGPS ? "GPS: Sim (\(points) pts)" : "Sem GPS")
            .font(Theme.Typography.captionBold)
            .foregroundStyle(
                hasGPS ? theme.liveBadgeForeground : theme.textSecondary
            )
            .padding(.horizontal, Theme.Spacing.xs)
            .padding(.vertical, Theme.Spacing.xxs)
            .background(
                hasGPS ? theme.liveBadgeBackground : theme.surface
            )
            .clipShape(Capsule())
    }

    // MARK: - 6. Diagnóstico de Erros

    private func errorsSection(_ errors: [String: String]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            sectionTitle("6. Diagnóstico de Erros por Métrica", badge: "\(errors.count)")

            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                if errors.isEmpty {
                    Label {
                        Text("Nenhum erro de leitura nesta consulta")
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(theme.textPrimary)
                    } icon: {
                        VitalSymbol("checkmark.seal.fill")
                            .foregroundStyle(theme.batteryHigh)
                    }
                } else {
                    ForEach(errors.keys.sorted(), id: \.self) { key in
                        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                            Text(key)
                                .font(Theme.Typography.captionBold)
                                .foregroundStyle(theme.errorForeground)
                            Text(errors[key] ?? "")
                                .font(Theme.Typography.mono)
                                .foregroundStyle(theme.textPrimary)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(Theme.Spacing.sm)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(theme.errorSoft)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
                    }
                }
            }
            .vitalCard()
        }
    }

    // MARK: - Reusable Subviews

    private func sectionTitle(_ title: String, badge: String) -> some View {
        HStack(alignment: .center, spacing: Theme.Spacing.xs) {
            Text(title)
                .font(Theme.Typography.headline)
                .foregroundStyle(theme.textPrimary)
            Spacer(minLength: Theme.Spacing.xs)
            Text(badge)
                .font(Theme.Typography.captionBold)
                .foregroundStyle(theme.textSecondary)
        }
    }

    private func compactMetricTile(
        title: String,
        value: String,
        unit: String,
        icon: String,
        accent: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(spacing: Theme.Spacing.xxs) {
                VitalSymbol(icon)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(accent)
                Text(title)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            }

            Text(value)
                .font(Theme.Typography.metricValue)
                .foregroundStyle(theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)

            Text(unit)
                .font(Theme.Typography.metricUnit)
                .foregroundStyle(theme.textSecondary)
        }
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .vitalCard(padding: Theme.Spacing.sm)
    }

    private func miniStatPill(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(label)
                .font(Theme.Typography.captionBold)
                .foregroundStyle(theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            Text(value)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)
        }
        .padding(Theme.Spacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
    }

    // MARK: - Formatting

    private static let intFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    private static func formatInt(_ value: Int) -> String {
        intFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    private static func formatDecimal(_ value: Double, digits: Int) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = digits
        formatter.maximumFractionDigits = digits
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.\(digits)f", value)
    }

    private static func formatTime(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened))
    }

    private static func formatShortDateTime(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened))
    }
}
