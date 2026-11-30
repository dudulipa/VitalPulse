import SwiftUI

struct VitalsView: View {
    let appState: AppState

    @State private var selectedCardDetail: VitalCardItem?

    private struct VitalCardItem: Identifiable {
        let id: String
        let title: String
        let icon: String
        let primaryValue: String
        let unit: String
        let subtitle: String
        let baselineRange: String
        let statusText: String
        let statusStyle: BadgeStyle
        let accent: Color
        let inputs: [MetricInputItem]
    }

    private enum BadgeStyle {
        case optimal
        case normal
        case warning
        case alert
        case neutral
    }

    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: Theme.Sizes.minGridColumnWidth), spacing: Theme.Spacing.sm)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            sectionTopBar

            if let summary = appState.computedSummary, let raw = appState.rawMetrics {
                let items = buildCards(summary: summary, raw: raw)

                if appState.vitalsLayoutMode == .grid {
                    LazyVGrid(columns: gridColumns, spacing: Theme.Spacing.sm) {
                        ForEach(items) { item in
                            Button {
                                selectedCardDetail = item
                            } label: {
                                gridCard(item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else {
                    VStack(spacing: Theme.Spacing.sm) {
                        ForEach(items) { item in
                            Button {
                                selectedCardDetail = item
                            } label: {
                                compactRow(item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            } else {
                loadingCard
            }
        }
        .sheet(item: $selectedCardDetail) { item in
            VitalMetricDetailSheet(
                title: item.title,
                primaryValue: item.unit.isEmpty ? item.primaryValue : "\(item.primaryValue) \(item.unit)",
                subtitle: item.subtitle,
                baselineRange: item.baselineRange,
                statusText: item.statusText,
                inputs: item.inputs
            )
        }
    }

    // MARK: - Top Bar

    private var sectionTopBar: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.sm) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                HStack(spacing: Theme.Spacing.xs) {
                    Text("Vitals")
                        .font(Theme.Typography.largeTitle)
                        .foregroundStyle(Theme.Colors.textPrimary)

                    if appState.isLoadingRawMetrics {
                        ProgressView()
                            .tint(Theme.Colors.accent)
                            .accessibilityLabel("Atualizando métricas")
                    }
                }

                calibrationSubtitle
            }

            Spacer(minLength: Theme.Spacing.xs)

            Button {
                appState.toggleVitalsLayoutMode()
            } label: {
                Image(systemName: appState.vitalsLayoutMode.toggleIconName)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .frame(
                        width: Theme.Sizes.iconButtonDiameter,
                        height: Theme.Sizes.iconButtonDiameter
                    )
                    .background(Theme.Colors.surface)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(Theme.Colors.border, lineWidth: Theme.Sizes.borderWidth)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(appState.vitalsLayoutMode.toggleAccessibilityLabel)
        }
    }

    @ViewBuilder
    private var calibrationSubtitle: some View {
        if let status = appState.computedSummary?.baselines.calibrationStatus {
            switch status {
            case .calibrating(let days, let target):
                Text("Calibrando \(days)/\(target)d • Faixas iniciais")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.warningForeground)
                    .padding(.horizontal, Theme.Spacing.xs)
                    .padding(.vertical, Theme.Spacing.xxs)
                    .background(Theme.Colors.warningSoft)
                    .clipShape(Capsule())
            case .provisional(let days, let target):
                Text("Baseline provisório (\(days)/\(target)d)")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.accent)
                    .padding(.horizontal, Theme.Spacing.xs)
                    .padding(.vertical, Theme.Spacing.xxs)
                    .background(Theme.Colors.accentSoft)
                    .clipShape(Capsule())
            case .calibrated:
                Text("Baselines de 30 dias • \(appState.formattedSelectedDate)")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
        } else {
            Text("Baselines de 30 dias • \(appState.formattedSelectedDate)")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
    }

    private var loadingCard: some View {
        HStack(spacing: Theme.Spacing.sm) {
            ProgressView()
                .tint(Theme.Colors.accent)
            Text("Carregando sinais vitais de \(appState.formattedSelectedDate)...")
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .vitalCard()
    }

    // MARK: - Grid & Compact Cards

    private func gridCard(_ item: VitalCardItem) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(spacing: Theme.Spacing.xxs) {
                Image(systemName: item.icon)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(item.accent)
                Text(item.title)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                Spacer(minLength: 0)
            }

            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xxs) {
                Text(item.primaryValue)
                    .font(Theme.Typography.metricValue)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                if !item.unit.isEmpty {
                    Text(item.unit)
                        .font(Theme.Typography.metricUnit)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(1)
                }
            }

            statusBadge(item.statusText, style: item.statusStyle)

            Spacer(minLength: Theme.Spacing.xxs)

            Text(item.subtitle)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(2)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)

            Text(item.baselineRange)
                .font(Theme.Typography.captionBold)
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)
        }
        .frame(minHeight: Theme.Sizes.vitalCardMinHeight, maxHeight: .infinity, alignment: .topLeading)
        .vitalCard(padding: Theme.Spacing.sm)
    }

    private func compactRow(_ item: VitalCardItem) -> some View {
        HStack(alignment: .center, spacing: Theme.Spacing.sm) {
            Image(systemName: item.icon)
                .font(Theme.Typography.headline)
                .foregroundStyle(item.accent)
                .frame(
                    width: Theme.Sizes.iconButtonDiameter,
                    height: Theme.Sizes.iconButtonDiameter
                )
                .background(Theme.Colors.surfaceElevated)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                HStack(spacing: Theme.Spacing.xs) {
                    Text(item.title)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    statusBadge(item.statusText, style: item.statusStyle)
                }

                Text("\(item.subtitle) • \(item.baselineRange)")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: Theme.Spacing.xs)

            VStack(alignment: .trailing, spacing: 0) {
                Text(item.primaryValue)
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                if !item.unit.isEmpty {
                    Text(item.unit)
                        .font(Theme.Typography.metricUnit)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }
        }
        .vitalCard(padding: Theme.Spacing.sm)
    }

    private func statusBadge(_ text: String, style: BadgeStyle) -> some View {
        let fg: Color
        let bg: Color
        switch style {
        case .optimal:
            fg = Theme.Colors.liveBadgeForeground
            bg = Theme.Colors.liveBadgeBackground
        case .normal:
            fg = Theme.Colors.accent
            bg = Theme.Colors.accentSoft
        case .warning:
            fg = Theme.Colors.warningForeground
            bg = Theme.Colors.warningSoft
        case .alert:
            fg = Theme.Colors.errorForeground
            bg = Theme.Colors.errorSoft
        case .neutral:
            fg = Theme.Colors.textSecondary
            bg = Theme.Colors.surfaceElevated
        }

        return Text(text)
            .font(Theme.Typography.captionBold)
            .foregroundStyle(fg)
            .padding(.horizontal, Theme.Spacing.xs)
            .padding(.vertical, Theme.Spacing.xxs)
            .background(bg)
            .clipShape(Capsule())
            .lineLimit(1)
            .minimumScaleFactor(Theme.Sizes.minScaleFactor)
    }

    // MARK: - Build 6 Vitals Cards

    private func buildCards(summary: ComputedDaySummary, raw: RawDayMetrics) -> [VitalCardItem] {
        let isCalibrating = summary.baselines.calibrationStatus.isCalibrating

        // 1. Sleep
        let sleepBaseline = summary.baselines.sleepMinutes
        let hasSleep = raw.sleepSummary.totalAsleepMinutes > 0
        let sleepScoreText = summary.sleepScore.score.map { "Sleep Score \($0)/100" } ?? "Sem dados de sono"
        let sleepBadge = badgeForMetric(sleepBaseline, isCalibrating: isCalibrating)
        let sleepCard = VitalCardItem(
            id: "sleep",
            title: "Sleep",
            icon: "bed.double.fill",
            primaryValue: hasSleep ? raw.sleepSummary.formattedTotalAsleep : "Sem dados",
            unit: "",
            subtitle: sleepScoreText,
            baselineRange: "30d: \(formatSleepRange(sleepBaseline))",
            statusText: sleepBadge.text,
            statusStyle: sleepBadge.style,
            accent: Theme.Colors.accent,
            inputs: summary.sleepScore.inputsBreakdown
        )

        // 2. Fatigue (ATL)
        let fatigue = summary.fatigue
        let fatigueStyle: BadgeStyle
        switch fatigue.level {
        case .light: fatigueStyle = .optimal
        case .moderate: fatigueStyle = .normal
        case .high: fatigueStyle = .warning
        case .overload: fatigueStyle = .alert
        }
        let fatigueCard = VitalCardItem(
            id: "fatigue",
            title: "Fatigue (ATL)",
            icon: "flame.fill",
            primaryValue: Self.formatDecimal(fatigue.atl7d, digits: 1),
            unit: "ATL",
            subtitle: "Hoje: \(Self.formatDecimal(fatigue.dailyLoad, digits: 1)) u.a.",
            baselineRange: "CTL 28d: \(Self.formatDecimal(fatigue.ctl28d, digits: 1))",
            statusText: fatigue.level.label,
            statusStyle: fatigueStyle,
            accent: Theme.Colors.batteryMedium,
            inputs: fatigue.inputsBreakdown
        )

        // 3. Sleep HRV — sempre rotulado como "VFC (SDNN)"
        let hrvBaseline = summary.baselines.hrvSdnnMs
        let hrvBadge = badgeForMetric(hrvBaseline, isCalibrating: isCalibrating)
        let hrvInputs: [MetricInputItem] = [
            MetricInputItem(label: "Média do dia", value: raw.hrvAverageMs.map { "\(Self.formatDecimal($0, digits: 1)) ms" } ?? "Sem dados"),
            MetricInputItem(label: "Última amostra", value: raw.hrvLatestMs.map { "\(Self.formatDecimal($0, digits: 1)) ms" } ?? "Sem dados"),
            MetricInputItem(label: "Amostras hoje", value: "\(raw.hrvSamples.count)"),
            MetricInputItem(label: "Faixa 30d", value: formatDecimalRange(hrvBaseline, digits: 0)),
            MetricInputItem(label: "Dias no baseline", value: "\(hrvBaseline.sampleDays)d")
        ]
        let hrvCard = VitalCardItem(
            id: "hrv",
            title: "VFC (SDNN)",
            icon: "waveform.path.ecg",
            primaryValue: raw.hrvAverageMs.map { Self.formatDecimal($0, digits: 0) } ?? "Sem dados",
            unit: raw.hrvAverageMs != nil ? "ms" : "",
            subtitle: "\(raw.hrvSamples.count) amostras no dia",
            baselineRange: "30d: \(formatDecimalRange(hrvBaseline, digits: 0))",
            statusText: hrvBadge.text,
            statusStyle: hrvBadge.style,
            accent: Theme.Colors.batteryHigh,
            inputs: hrvInputs
        )

        // 4. Sleep HR (FC média no sono ou FCR como fallback)
        let usingSleepHR = raw.sleepHeartRateAvgBpm != nil
        let effectiveHR = raw.sleepHeartRateAvgBpm ?? raw.restingHeartRateBpm
        let hrBaseline = usingSleepHR ? summary.baselines.sleepHeartRateBpm : summary.baselines.restingHeartRateBpm
        let hrBadge = badgeForMetric(hrBaseline, isCalibrating: isCalibrating)
        let hrInputs: [MetricInputItem] = [
            MetricInputItem(label: "FC média no sono", value: raw.sleepHeartRateAvgBpm.map { "\(Self.formatDecimal($0, digits: 0)) bpm" } ?? "Sem janela"),
            MetricInputItem(label: "FC em repouso (FCR)", value: raw.restingHeartRateBpm.map { "\(Self.formatDecimal($0, digits: 0)) bpm" } ?? "Sem dados"),
            MetricInputItem(label: "Faixa 30d", value: formatDecimalRange(hrBaseline, digits: 0)),
            MetricInputItem(label: "Dias no baseline", value: "\(hrBaseline.sampleDays)d")
        ]
        let sleepHRCard = VitalCardItem(
            id: "sleep_hr",
            title: "Sleep HR",
            icon: "heart.fill",
            primaryValue: effectiveHR.map { Self.formatDecimal($0, digits: 0) } ?? "Sem dados",
            unit: effectiveHR != nil ? "bpm" : "",
            subtitle: usingSleepHR ? "Média durante o sono" : "Fallback: FC repouso",
            baselineRange: "30d: \(formatDecimalRange(hrBaseline, digits: 0))",
            statusText: hrBadge.text,
            statusStyle: hrBadge.style,
            accent: Theme.Colors.batteryLow,
            inputs: hrInputs
        )

        // 5. Resp Rate
        let respBaseline = summary.baselines.respiratoryRate
        let respBadge = badgeForMetric(respBaseline, isCalibrating: isCalibrating)
        let respInputs: [MetricInputItem] = [
            MetricInputItem(label: "Média", value: raw.respiratoryRateSummary.avg.map { "\(Self.formatDecimal($0, digits: 1)) resp/min" } ?? "Sem dados"),
            MetricInputItem(label: "Mín / Máx", value: formatMinMax(raw.respiratoryRateSummary.min, raw.respiratoryRateSummary.max, unit: "resp/min")),
            MetricInputItem(label: "Amostras", value: "\(raw.respiratoryRateSummary.sampleCount)"),
            MetricInputItem(label: "Faixa 30d", value: formatDecimalRange(respBaseline, digits: 1))
        ]
        let respCard = VitalCardItem(
            id: "resp_rate",
            title: "Resp Rate",
            icon: "wind",
            primaryValue: raw.respiratoryRateSummary.avg.map { Self.formatDecimal($0, digits: 1) } ?? "Sem dados",
            unit: raw.respiratoryRateSummary.avg != nil ? "resp/min" : "",
            subtitle: "\(raw.respiratoryRateSummary.sampleCount) amostras noturnas",
            baselineRange: "30d: \(formatDecimalRange(respBaseline, digits: 1))",
            statusText: respBadge.text,
            statusStyle: respBadge.style,
            accent: Theme.Colors.stressCalm,
            inputs: respInputs
        )

        // 6. Wrist Temp
        let tempBaseline = summary.baselines.wristTemperatureCelsius
        let tempBadge = badgeForMetric(tempBaseline, isCalibrating: isCalibrating)
        let tempSubtitle: String
        if let todayTemp = raw.wristTemperatureCelsius, let baseMean = tempBaseline.mean {
            let delta = todayTemp - baseMean
            let sign = delta >= 0 ? "+" : ""
            tempSubtitle = "Desvio: \(sign)\(Self.formatDecimal(delta, digits: 2)) °C"
        } else if raw.wristTemperatureCelsius != nil {
            tempSubtitle = "Leitura noturna do pulso"
        } else {
            tempSubtitle = "Requer Foco Sono no Watch"
        }
        let tempInputs: [MetricInputItem] = [
            MetricInputItem(label: "Temperatura hoje", value: raw.wristTemperatureCelsius.map { "\(Self.formatDecimal($0, digits: 2)) °C" } ?? "Sem dados"),
            MetricInputItem(label: "Média 30d", value: tempBaseline.mean.map { "\(Self.formatDecimal($0, digits: 2)) °C" } ?? "Calibrando"),
            MetricInputItem(label: "Faixa 30d", value: formatDecimalRange(tempBaseline, digits: 2)),
            MetricInputItem(label: "Dias no baseline", value: "\(tempBaseline.sampleDays)d")
        ]
        let tempCard = VitalCardItem(
            id: "wrist_temp",
            title: "Wrist Temp",
            icon: "thermometer.medium",
            primaryValue: raw.wristTemperatureCelsius.map { Self.formatDecimal($0, digits: 2) } ?? "Sem dados",
            unit: raw.wristTemperatureCelsius != nil ? "°C" : "",
            subtitle: tempSubtitle,
            baselineRange: "30d: \(formatDecimalRange(tempBaseline, digits: 2))",
            statusText: tempBadge.text,
            statusStyle: tempBadge.style,
            accent: Theme.Colors.stressModerate,
            inputs: tempInputs
        )

        return [sleepCard, fatigueCard, hrvCard, sleepHRCard, respCard, tempCard]
    }

    private func badgeForMetric(_ baseline: MetricBaseline, isCalibrating: Bool) -> (text: String, style: BadgeStyle) {
        if baseline.status == .insufficientData {
            return ("Sem dados", .neutral)
        }
        if isCalibrating && baseline.usedPopulationFallback {
            return ("Calibrando", .warning)
        }
        switch baseline.status {
        case .optimal: return ("Ótimo", .optimal)
        case .normal: return ("Normal", .normal)
        case .low: return ("Baixo", .warning)
        case .high: return ("Alto", .warning)
        case .insufficientData: return ("Sem dados", .neutral)
        }
    }

    private func formatSleepRange(_ baseline: MetricBaseline) -> String {
        guard let low = baseline.lowerBound, let high = baseline.upperBound else { return "--" }
        return "\(RawSleepSummary.formatDuration(minutes: Int(low.rounded())))–\(RawSleepSummary.formatDuration(minutes: Int(high.rounded())))"
    }

    private func formatDecimalRange(_ baseline: MetricBaseline, digits: Int) -> String {
        guard let low = baseline.lowerBound, let high = baseline.upperBound else { return "--" }
        return "\(Self.formatDecimal(low, digits: digits))–\(Self.formatDecimal(high, digits: digits)) \(baseline.unit)"
    }

    private func formatMinMax(_ minVal: Double?, _ maxVal: Double?, unit: String) -> String {
        guard let minVal, let maxVal else { return "Sem dados" }
        return "\(Self.formatDecimal(minVal, digits: 1)) / \(Self.formatDecimal(maxVal, digits: 1)) \(unit)"
    }

    private static func formatDecimal(_ value: Double, digits: Int) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = digits
        formatter.maximumFractionDigits = digits
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.\(digits)f", value)
    }
}

private struct VitalMetricDetailSheet: View {
    @Environment(\.dismiss) private var dismiss

    let title: String
    let primaryValue: String
    let subtitle: String
    let baselineRange: String
    let statusText: String
    let inputs: [MetricInputItem]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        HStack {
                            Text(primaryValue)
                                .font(Theme.Typography.metricHero)
                                .foregroundStyle(Theme.Colors.textPrimary)
                            Spacer(minLength: Theme.Spacing.xs)
                            Text(statusText)
                                .font(Theme.Typography.captionBold)
                                .foregroundStyle(Theme.Colors.accent)
                                .padding(.horizontal, Theme.Spacing.xs)
                                .padding(.vertical, Theme.Spacing.xxs)
                                .background(Theme.Colors.accentSoft)
                                .clipShape(Capsule())
                        }
                        Text(subtitle)
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(Theme.Colors.textSecondary)
                        Text(baselineRange)
                            .font(Theme.Typography.captionBold)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                    .vitalCard()

                    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                        Text("Entradas usadas")
                            .font(Theme.Typography.headline)
                            .foregroundStyle(Theme.Colors.textPrimary)

                        ForEach(inputs) { item in
                            HStack(alignment: .top, spacing: Theme.Spacing.xs) {
                                Text(item.label)
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(Theme.Colors.textSecondary)
                                Spacer(minLength: Theme.Spacing.xs)
                                Text(item.value)
                                    .font(Theme.Typography.mono)
                                    .foregroundStyle(Theme.Colors.textPrimary)
                                    .multilineTextAlignment(.trailing)
                            }
                            .padding(.vertical, Theme.Spacing.xxs)
                        }
                    }
                    .vitalCard()

                    Text("Histórico detalhado de 7 / 30 / 90 dias será ativado na Fase A7.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .padding(Theme.Spacing.md)
            }
            .background(Theme.Colors.background)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fechar") {
                        dismiss()
                    }
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(Theme.Colors.accent)
                }
            }
        }
    }
}
