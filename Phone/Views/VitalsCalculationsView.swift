import SwiftUI

struct VitalsCalculationsView: View {
    let appState: AppState
    @Environment(\.vitalTheme) private var theme

    @State private var showBatteryInputs: Bool = false
    @State private var showSleepInputs: Bool = false
    @State private var showFatigueInputs: Bool = false
    @State private var showStressBlocks: Bool = false

    private var threeColumns: [GridItem] {
        [GridItem(.adaptive(minimum: Theme.Sizes.minCompactColumnWidth), spacing: Theme.Spacing.sm)]
    }

    private var twoColumns: [GridItem] {
        [GridItem(.adaptive(minimum: Theme.Sizes.minGridColumnWidth), spacing: Theme.Spacing.sm)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            if let summary = appState.computedSummary {
                calibrationAndCacheBanner(summary)
                bodyBatteryCard(summary.bodyBattery)
                sleepScoreCard(summary.sleepScore)
                fatigueCard(summary.fatigue)
                stressCard(summary.stress)
                baselinesCard(summary.baselines)
            } else {
                loadingCard
            }
        }
    }

    private var loadingCard: some View {
        HStack(spacing: Theme.Spacing.sm) {
            ProgressView()
                .tint(theme.accent)
            Text("Calculando motores biométricos para \(appState.formattedSelectedDate)...")
                .font(Theme.Typography.subheadline)
                .foregroundStyle(theme.textSecondary)
        }
        .vitalCard()
    }

    // MARK: - 1. Banner de Calibração & Cache

    private func calibrationAndCacheBanner(_ summary: ComputedDaySummary) -> some View {
        let status = summary.baselines.calibrationStatus
        return VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Spacing.xs) {
                    Label("Calibração & Cache (30d)", vitalSymbol: "gauge.with.dots.needle.33percent")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(theme.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    calibrationBadge(status)
                }
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Label("Calibração & Cache (30d)", vitalSymbol: "gauge.with.dots.needle.33percent")
                        .font(Theme.Typography.headline)
                        .foregroundStyle(theme.textPrimary)
                    calibrationBadge(status)
                }
            }

            Text(status.descriptionText)
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: Theme.Spacing.xs) {
                VitalSymbol("internaldrive.fill")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.accent)
                Text(
                    "Histórico 30d: \(summary.cachedHistoryDaysCount) dias do cache • \(summary.fetchedHistoryDaysCount) consultados (\(summary.isMock ? "Mock" : "HealthKit"))"
                )
                .font(Theme.Typography.captionBold)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .vitalCard()
    }

    private func calibrationBadge(_ status: CalibrationStatus) -> some View {
        let fg: Color
        let bg: Color
        switch status {
        case .calibrating:
            fg = theme.warningForeground
            bg = theme.warningSoft
        case .provisional:
            fg = theme.accent
            bg = theme.accentSoft
        case .calibrated:
            fg = theme.liveBadgeForeground
            bg = theme.liveBadgeBackground
        }
        return Text(status.badgeText)
            .font(Theme.Typography.captionBold)
            .foregroundStyle(fg)
            .padding(.horizontal, Theme.Spacing.xs)
            .padding(.vertical, Theme.Spacing.xxs)
            .background(bg)
            .clipShape(Capsule())
    }

    // MARK: - 2. Bateria Corporal

    private func bodyBatteryCard(_ battery: BodyBatteryResult) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack {
                Label("Bateria Corporal", vitalSymbol: "bolt.circle.fill")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(theme.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                if battery.isCalibrating {
                    Text("Calibrando (\(battery.calibrationValidNights)/\(battery.calibrationTargetNights) noites)")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.warningForeground)
                        .padding(.horizontal, Theme.Spacing.xs)
                        .padding(.vertical, Theme.Spacing.xxs)
                        .background(theme.warningSoft)
                        .clipShape(Capsule())
                } else {
                    Text("5–100")
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.textSecondary)
                }
            }

            LazyVGrid(columns: threeColumns, spacing: Theme.Spacing.xs) {
                statPill(
                    label: "Charged",
                    value: "+\(battery.charged)",
                    accent: theme.batteryHigh
                )
                statPill(
                    label: "Drained",
                    value: "-\(battery.drained)",
                    accent: theme.batteryLow
                )
                statPill(
                    label: "Left",
                    value: "\(battery.left)%",
                    accent: theme.batteryColor(for: battery.left)
                )
            }

            inputsDisclosure(
                title: "Entradas usadas",
                items: battery.inputsBreakdown,
                isExpanded: $showBatteryInputs
            )

            Text("O VitalPulse não é um dispositivo médico e não substitui orientação profissional.")
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .vitalCard()
    }

    // MARK: - 3. Sleep Score

    private func sleepScoreCard(_ sleep: SleepScoreResult) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack {
                Label("Sleep Score", vitalSymbol: "bed.double.fill")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(theme.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Text(sleep.statusLabel)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.accent)
                    .padding(.horizontal, Theme.Spacing.xs)
                    .padding(.vertical, Theme.Spacing.xxs)
                    .background(theme.accentSoft)
                    .clipShape(Capsule())
            }

            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
                Text(sleep.score.map(String.init) ?? "--")
                    .font(Theme.Typography.metricHero)
                    .foregroundStyle(theme.textPrimary)
                Text("/ 100")
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textSecondary)
                Spacer(minLength: Theme.Spacing.xs)
                Text(RawSleepSummary.formatDuration(minutes: sleep.totalAsleepMinutes))
                    .font(Theme.Typography.headline)
                    .foregroundStyle(theme.textSecondary)
            }

            LazyVGrid(columns: twoColumns, spacing: Theme.Spacing.xs) {
                statPill(
                    label: "Duração (35%)",
                    value: sleep.durationScore.map { "\($0)/100" } ?? "--",
                    accent: theme.accent
                )
                statPill(
                    label: "Recuperação (20%)",
                    value: sleep.recoveryScore.map { "\($0)/100" } ?? "Redistribuído",
                    accent: theme.batteryMedium
                )
                statPill(
                    label: "Eficiência (15%)",
                    value: sleep.efficiencyScore.map { "\($0)/100" } ?? "--",
                    accent: theme.stressCalm
                )
                statPill(
                    label: "Estágios (15%)",
                    value: sleep.architectureScore.map { "\($0)/100" } ?? "Redistribuído",
                    accent: theme.batteryHigh
                )
                statPill(
                    label: "Regularidade (15%)",
                    value: sleep.regularityScore.map { "\($0)/100" } ?? "Redistribuído",
                    accent: theme.metricSleep
                )
            }

            inputsDisclosure(
                title: "Entradas usadas",
                items: sleep.inputsBreakdown,
                isExpanded: $showSleepInputs
            )
        }
        .vitalCard()
    }

    // MARK: - 4. Fatigue (ATL)

    private func fatigueCard(_ fatigue: FatigueResult) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack {
                Label("Fatigue (ATL)", vitalSymbol: "flame.fill")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(theme.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                fatigueBadge(fatigue.level)
            }

            LazyVGrid(columns: threeColumns, spacing: Theme.Spacing.xs) {
                statPill(
                    label: "ATL (7d)",
                    value: Self.formatDecimal(fatigue.atl7d, digits: 1),
                    accent: fatigueColor(fatigue.level)
                )
                statPill(
                    label: "Carga Hoje",
                    value: Self.formatDecimal(fatigue.dailyLoad, digits: 1),
                    accent: theme.accent
                )
                statPill(
                    label: "CTL (28d)",
                    value: Self.formatDecimal(fatigue.ctl28d, digits: 1),
                    accent: theme.textSecondary
                )
            }

            inputsDisclosure(
                title: "Entradas usadas",
                items: fatigue.inputsBreakdown,
                isExpanded: $showFatigueInputs
            )
        }
        .vitalCard()
    }

    private func fatigueColor(_ level: FatigueLevel) -> Color {
        switch level {
        case .light: return theme.batteryHigh
        case .moderate: return theme.accent
        case .high: return theme.batteryMedium
        case .overload: return theme.batteryLow
        }
    }

    private func fatigueBadge(_ level: FatigueLevel) -> some View {
        let color = fatigueColor(level)
        return Text(level.label)
            .font(Theme.Typography.captionBold)
            .foregroundStyle(color)
            .padding(.horizontal, Theme.Spacing.xs)
            .padding(.vertical, Theme.Spacing.xxs)
            .background(theme.surfaceElevated)
            .clipShape(Capsule())
    }

    // MARK: - 5. Stress 24h

    private func stressCard(_ stress: StressDayResult) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack {
                Label("Stress 24h", vitalSymbol: "waveform.path.ecg")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(theme.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Text("VFC (SDNN): \(stress.hrvSamplesUsedCount) amostras")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary)
            }

            LazyVGrid(columns: threeColumns, spacing: Theme.Spacing.xs) {
                statPill(
                    label: "Lowest",
                    value: stress.lowest.map(String.init) ?? "--",
                    accent: theme.stressCalm
                )
                statPill(
                    label: "Atual",
                    value: stress.current.map(String.init) ?? "--",
                    accent: theme.stressModerate
                )
                statPill(
                    label: "Highest",
                    value: stress.highest.map(String.init) ?? "--",
                    accent: theme.stressHigh
                )
            }

            LazyVGrid(columns: twoColumns, spacing: Theme.Spacing.xs) {
                statPill(
                    label: "Medidos / Interp.",
                    value: "\(stress.measuredBlockCount) / \(stress.interpolatedBlockCount)",
                    accent: theme.textPrimary
                )
                statPill(
                    label: "Treino / Sem dados",
                    value: "\(stress.workoutBlockCount) / \(stress.noDataBlockCount)",
                    accent: theme.textSecondary
                )
            }

            DisclosureGroup(isExpanded: $showStressBlocks) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    ForEach(stress.blocks) { block in
                        HStack(spacing: Theme.Spacing.xs) {
                            Text(Self.formatTime(block.startDate))
                                .font(Theme.Typography.mono)
                                .foregroundStyle(theme.textSecondary)

                            Text(block.state.label)
                                .font(Theme.Typography.captionBold)
                                .foregroundStyle(stressBlockColor(block))

                            Spacer(minLength: Theme.Spacing.xs)

                            if let val = block.value {
                                Text("\(val)")
                                    .font(Theme.Typography.subheadline)
                                    .foregroundStyle(theme.textPrimary)
                            } else {
                                Text(block.state == .workout ? "Treino" : "Sem dados")
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(theme.textSecondary)
                            }
                        }
                        .padding(.vertical, Theme.Spacing.xxs)
                    }
                }
                .padding(.top, Theme.Spacing.xs)
            } label: {
                Text("Ver blocos de 30 min (\(stress.blocks.count))")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.accent)
            }
            .tint(theme.accent)
        }
        .vitalCard()
    }

    private func stressBlockColor(_ block: StressBlock) -> Color {
        switch block.state {
        case .workout:
            return theme.accent
        case .noData:
            return theme.textSecondary
        case .interpolated:
            return theme.mockBadgeForeground
        case .measured:
            guard let val = block.value else { return theme.textSecondary }
            if val >= 60 { return theme.stressHigh }
            if val >= 35 { return theme.stressModerate }
            return theme.stressCalm
        }
    }

    // MARK: - 6. Baselines de 60 Dias

    private func baselinesCard(_ report: BaselineReport) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack {
                Label("Baselines de 60 Dias", vitalSymbol: "chart.bar.doc.horizontal")
                    .font(Theme.Typography.headline)
                    .foregroundStyle(theme.textPrimary)
                Spacer(minLength: Theme.Spacing.xs)
                Text("\(report.validHistoryDays)d válidos")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textSecondary)
            }

            ForEach(report.vitalBaselines) { baseline in
                baselineRow(baseline, isCalibrating: report.calibrationStatus.isCalibrating)
            }
        }
        .vitalCard()
    }

    private func baselineRow(_ baseline: MetricBaseline, isCalibrating: Bool) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Spacing.xs) {
                    Text(baseline.metricName)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                    Spacer(minLength: Theme.Spacing.xs)
                    baselineStatusBadge(baseline, isCalibrating: isCalibrating)
                }
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(baseline.metricName)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(theme.textPrimary)
                    baselineStatusBadge(baseline, isCalibrating: isCalibrating)
                }
            }

            HStack(spacing: Theme.Spacing.sm) {
                Text("Hoje: \(formatMetricValue(baseline.todayValue, baseline: baseline))")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.textPrimary)

                Spacer(minLength: Theme.Spacing.xs)

                Text("Faixa: \(formatRange(baseline))")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
            }
        }
        .padding(Theme.Spacing.sm)
        .background(theme.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
    }

    private func baselineStatusBadge(_ baseline: MetricBaseline, isCalibrating: Bool) -> some View {
        let text = (isCalibrating && baseline.usedPopulationFallback && baseline.status != .insufficientData)
            ? "\(baseline.status.label) • Calibrando"
            : baseline.status.label

        let fg: Color
        let bg: Color
        switch baseline.status {
        case .optimal:
            fg = theme.liveBadgeForeground
            bg = theme.liveBadgeBackground
        case .normal:
            fg = theme.accent
            bg = theme.accentSoft
        case .low, .high:
            fg = theme.warningForeground
            bg = theme.warningSoft
        case .insufficientData:
            fg = theme.textSecondary
            bg = theme.surface
        }

        return Text(text)
            .font(Theme.Typography.captionBold)
            .foregroundStyle(fg)
            .padding(.horizontal, Theme.Spacing.xs)
            .padding(.vertical, Theme.Spacing.xxs)
            .background(bg)
            .clipShape(Capsule())
    }

    // MARK: - Reusable Subviews & Formatting

    private func statPill(label: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(label)
                .font(Theme.Typography.captionBold)
                .foregroundStyle(theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)

            Text(value)
                .font(Theme.Typography.metricValue)
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)
        }
        .padding(Theme.Spacing.sm)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(theme.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm, style: .continuous))
    }

    private func inputsDisclosure(
        title: String,
        items: [MetricInputItem],
        isExpanded: Binding<Bool>
    ) -> some View {
        DisclosureGroup(isExpanded: isExpanded) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                ForEach(items) { item in
                    HStack(alignment: .top, spacing: Theme.Spacing.xs) {
                        Text(item.label)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(theme.textSecondary)
                        Spacer(minLength: Theme.Spacing.xs)
                        Text(item.value)
                            .font(Theme.Typography.mono)
                            .foregroundStyle(theme.textPrimary)
                            .multilineTextAlignment(.trailing)
                    }
                    .padding(.vertical, Theme.Spacing.xxs)
                }
            }
            .padding(.top, Theme.Spacing.xs)
        } label: {
            Text(title)
                .font(Theme.Typography.captionBold)
                .foregroundStyle(theme.accent)
        }
        .tint(theme.accent)
    }

    private func formatMetricValue(_ value: Double?, baseline: MetricBaseline) -> String {
        guard let value else { return "--" }
        if baseline.id == "sleep" {
            return RawSleepSummary.formatDuration(minutes: Int(value.rounded()))
        }
        if baseline.id == "wrist_temp" {
            return "\(Self.formatDecimal(value, digits: 2)) \(baseline.unit)"
        }
        if baseline.id == "respiratory" || baseline.id == "hrv" {
            return "\(Self.formatDecimal(value, digits: 1)) \(baseline.unit)"
        }
        return "\(Self.formatDecimal(value, digits: 0)) \(baseline.unit)"
    }

    private func formatRange(_ baseline: MetricBaseline) -> String {
        guard let low = baseline.lowerBound, let high = baseline.upperBound else { return "--" }
        if baseline.id == "sleep" {
            return "\(RawSleepSummary.formatDuration(minutes: Int(low.rounded())))–\(RawSleepSummary.formatDuration(minutes: Int(high.rounded())))"
        }
        if baseline.id == "wrist_temp" {
            return "\(Self.formatDecimal(low, digits: 2))–\(Self.formatDecimal(high, digits: 2)) \(baseline.unit)"
        }
        if baseline.id == "respiratory" {
            return "\(Self.formatDecimal(low, digits: 1))–\(Self.formatDecimal(high, digits: 1)) \(baseline.unit)"
        }
        return "\(Self.formatDecimal(low, digits: 0))–\(Self.formatDecimal(high, digits: 0)) \(baseline.unit)"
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
}
