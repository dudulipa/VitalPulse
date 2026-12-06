import SwiftUI

struct VitalsView: View {
    let appState: AppState
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.vitalTheme) private var theme
    @State private var isRadarBannerExpanded: Bool = false

    private struct VitalCardItem: Identifiable {
        let id: String
        let title: String
        let icon: String
        let iconColor: Color
        let primaryValue: String
        let unit: String
        let statusText: String
        let statusStyle: StatusStyle
        let baselineProgress: Double?
        let historyMetric: HistoryMetricKind
        let inputs: [MetricInputItem]
    }

    private enum StatusStyle {
        case optimal
        case normal
        case low
        case high
        case calibrating
        case neutral

        var symbolName: String {
            switch self {
            case .optimal, .normal: return "checkmark.circle.fill"
            case .low: return "arrow.down.circle.fill"
            case .high: return "arrow.up.circle.fill"
            case .calibrating: return "clock.fill"
            case .neutral: return "minus.circle.fill"
            }
        }

        func color(in theme: ThemePalette) -> Color {
            switch self {
            case .optimal, .normal: return theme.statusGood
            case .low: return theme.statusLow
            case .high: return theme.statusHigh
            case .calibrating: return theme.statusHigh
            case .neutral: return theme.statusNeutral
            }
        }
    }

    private var gridColumns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible(), spacing: Theme.Spacing.sm)]
        }
        return [
            GridItem(.flexible(), spacing: Theme.Spacing.sm),
            GridItem(.flexible(), spacing: Theme.Spacing.sm)
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            sectionTopBar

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
                    if case .elevatedLoad(let markers, let consecutiveNights) = summary.physiologicalRadar.status {
                        physiologicalRadarBanner(
                            markers: markers,
                            consecutiveNights: consecutiveNights,
                            message: summary.physiologicalRadar.message
                        )
                    }

                    if summary.baselines.calibrationStatus != .calibrated(daysCollected: summary.baselines.validHistoryDays) {
                        CalibrationBannerView(status: summary.baselines.calibrationStatus)
                    }

                    let items = buildCards(summary: summary, raw: raw)

                    if appState.vitalsLayoutMode == .grid {
                        LazyVGrid(columns: gridColumns, spacing: Theme.Spacing.sm) {
                            ForEach(items) { item in
                                Button {
                                    appState.openHistory(for: item.historyMetric, inputs: item.inputs)
                                } label: {
                                    minimalGridCard(item)
                                }
                                .buttonStyle(.plain)
                                .accessibilityElement(children: .combine)
                                .accessibilityLabel(item.title)
                                .accessibilityValue("\(item.primaryValue)\(item.unit.isEmpty ? "" : " \(item.unit)"), \(item.statusText)")
                                .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
                            }
                        }
                    } else {
                        VStack(spacing: Theme.Spacing.sm) {
                            ForEach(items) { item in
                                Button {
                                    appState.openHistory(for: item.historyMetric, inputs: item.inputs)
                                } label: {
                                    compactRow(item)
                                }
                                .buttonStyle(.plain)
                                .accessibilityElement(children: .combine)
                                .accessibilityLabel(item.title)
                                .accessibilityValue("\(item.primaryValue)\(item.unit.isEmpty ? "" : " \(item.unit)"), \(item.statusText)")
                                .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
                            }
                        }
                    }
                }
            } else {
                LoadingStateView(
                    message: "Carregando sinais vitais de \(appState.formattedSelectedDate)...",
                    cardCount: 3
                )
            }
        }
        .sensoryFeedback(.selection, trigger: appState.vitalsLayoutMode)
    }

    // MARK: - Top Bar

    private var sectionTopBar: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.sm) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                HStack(spacing: Theme.Spacing.xs) {
                    Text("Vitals")
                        .font(Theme.Typography.largeTitle)
                        .foregroundStyle(theme.textPrimary)

                    if appState.isLoadingRawMetrics {
                        ProgressView()
                            .tint(theme.accent)
                            .accessibilityLabel("Atualizando métricas")
                    }
                }

                calibrationSubtitle
            }

            Spacer(minLength: Theme.Spacing.xs)

            Button {
                appState.toggleVitalsLayoutMode()
            } label: {
                VitalSymbol(appState.vitalsLayoutMode.toggleIconName)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textPrimary)
                    .frame(
                        width: VitalTheme.Layout.glassControlSize,
                        height: VitalTheme.Layout.glassControlSize
                    )
                    .vitalGlassCircle(interactive: true)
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
                    .foregroundStyle(theme.warningForeground)
                    .monospacedDigit()
            case .provisional(let days, let target):
                Text("Baseline provisório (\(days)/\(target)d)")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(theme.accent)
                    .monospacedDigit()
            case .calibrated:
                Text("Baselines de 60 dias • \(appState.formattedSelectedDate)")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
            }
        } else {
            Text("Baselines de 60 dias • \(appState.formattedSelectedDate)")
                .font(Theme.Typography.caption)
                .foregroundStyle(theme.textSecondary)
        }
    }

    // MARK: - Radar de Sobrecarga Fisiológica (Sutil e Recolhível — Bem-estar apenas)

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
                    .fixedSize(horizontal: false, vertical: true)
                Text("O VitalPulse não é um dispositivo médico e não substitui orientação profissional.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, Theme.Spacing.xs)
        } label: {
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                VitalSymbol("info.circle.fill")
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.warningForeground)

                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Sinais de sobrecarga fisiológica")
                        .font(Theme.Typography.subheadline)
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

    // MARK: - Compact Minimalist Vitals Card with Vertical Baseline Capsule Gauge

    private func minimalGridCard(_ item: VitalCardItem) -> some View {
        let statusColor = item.statusStyle.color(in: theme)

        return HStack(alignment: .center, spacing: Theme.Spacing.xs) {
            VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                HStack(spacing: Theme.Spacing.xxs) {
                    VitalSymbol(item.icon)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(item.iconColor)

                    Text(item.title)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(theme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }

                HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xxs) {
                    Text(item.primaryValue)
                        .font(Theme.Typography.metricValue)
                        .foregroundStyle(theme.textPrimary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)

                    if !item.unit.isEmpty {
                        Text(item.unit)
                            .font(Theme.Typography.metricUnit)
                            .foregroundStyle(theme.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                    }
                }

                HStack(spacing: Theme.Spacing.xxs) {
                    VitalSymbol(item.statusStyle.symbolName)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(statusColor)

                    Text(item.statusText)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(statusColor)
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VerticalBaselineGaugeView(
                normalizedPosition: item.baselineProgress,
                tint: statusColor
            )
        }
        .vitalTintedCardStyle(
            tint: item.iconColor,
            horizontalPadding: Theme.Spacing.cardHorizontal,
            verticalPadding: Theme.Spacing.cardVertical,
            cornerRadius: Theme.Radius.card
        )
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
    }

    private func compactRow(_ item: VitalCardItem) -> some View {
        let statusColor = item.statusStyle.color(in: theme)

        return HStack(alignment: .center, spacing: Theme.Spacing.sm) {
            VitalSymbol(item.icon)
                .font(Theme.Typography.subheadline)
                .foregroundStyle(item.iconColor)
                .frame(width: VitalTheme.Layout.vitalBadgeSize, height: VitalTheme.Layout.vitalBadgeSize)
                .background(item.iconColor.opacity(Theme.Sizes.sportBadgeBackgroundOpacity))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(item.title)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(theme.textPrimary)

                HStack(spacing: Theme.Spacing.xxs) {
                    VitalSymbol(item.statusStyle.symbolName)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(statusColor)

                    Text(item.statusText)
                        .font(Theme.Typography.captionBold)
                        .foregroundStyle(statusColor)
                }
            }

            Spacer(minLength: Theme.Spacing.xs)

            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xxs) {
                Text(item.primaryValue)
                    .font(Theme.Typography.headline)
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()
                if !item.unit.isEmpty {
                    Text(item.unit)
                        .font(Theme.Typography.metricUnit)
                        .foregroundStyle(theme.textSecondary)
                }
            }
        }
        .vitalTintedCardStyle(tint: item.iconColor, padding: Theme.Spacing.sm, cornerRadius: Theme.Radius.card)
    }

    // MARK: - Build 6 Vitals Cards

    private func buildCards(summary: ComputedDaySummary, raw: RawDayMetrics) -> [VitalCardItem] {
        let isCalibrating = summary.baselines.calibrationStatus.isCalibrating

        let sleepBaseline = summary.baselines.sleepMinutes
        let hasSleep = raw.sleepSummary.totalAsleepMinutes > 0
        let sleepBadge = statusForMetric(sleepBaseline, isCalibrating: isCalibrating)
        let sleepCard = VitalCardItem(
            id: "sleep",
            title: "Sono",
            icon: "bed.double.fill",
            iconColor: theme.metricSleep,
            primaryValue: hasSleep ? raw.sleepSummary.formattedTotalAsleep : "--",
            unit: "",
            statusText: sleepBadge.text,
            statusStyle: sleepBadge.style,
            baselineProgress: hasSleep
                ? normalizedPosition(value: Double(raw.sleepSummary.totalAsleepMinutes), baseline: sleepBaseline)
                : nil,
            historyMetric: .sleepDuration,
            inputs: summary.sleepScore.inputsBreakdown
        )

        let fatigue = summary.fatigue
        let fatigueStatus: (text: String, style: StatusStyle)
        switch fatigue.level {
        case .light: fatigueStatus = ("Ótimo", .optimal)
        case .moderate: fatigueStatus = ("Normal", .normal)
        case .high: fatigueStatus = ("Alto", .high)
        case .overload: fatigueStatus = ("Alto", .high)
        }
        let fatigueCard = VitalCardItem(
            id: "fatigue",
            title: "Fadiga",
            icon: "flame.fill",
            iconColor: theme.metricFatigue,
            primaryValue: Self.formatDecimal(fatigue.atl7d, digits: 1),
            unit: "ATL",
            statusText: fatigueStatus.text,
            statusStyle: fatigueStatus.style,
            baselineProgress: min(max(fatigue.atl7d / 100.0, 0.08), 0.92),
            historyMetric: .fatigueATL,
            inputs: fatigue.inputsBreakdown
        )

        let hrvBaseline = summary.baselines.hrvSdnnMs
        let hrvBadge = statusForMetric(hrvBaseline, isCalibrating: isCalibrating)
        let rec = summary.baselines.recoveryBaselines
        var hrvInputs: [MetricInputItem] = [
            MetricInputItem(label: "Média do dia", value: raw.hrvAverageMs.map { "\(Self.formatDecimal($0, digits: 1)) ms" } ?? "Sem dados"),
            MetricInputItem(label: "Última amostra", value: raw.hrvLatestMs.map { "\(Self.formatDecimal($0, digits: 1)) ms" } ?? "Sem dados"),
            MetricInputItem(label: "Amostras hoje", value: "\(raw.hrvSamples.count)"),
            MetricInputItem(label: "Faixa 60d", value: formatDecimalRange(hrvBaseline, digits: 0)),
            MetricInputItem(label: "Dias no baseline", value: "\(hrvBaseline.sampleDays)d")
        ]
        if let swcLow = rec.sdnnSWCLowerMs, let swcHigh = rec.sdnnSWCUpperMs {
            hrvInputs.append(
                MetricInputItem(
                    label: "Faixa SWC VFC (SDNN)",
                    value: "\(Self.formatDecimal(swcLow, digits: 0))–\(Self.formatDecimal(swcHigh, digits: 0)) ms"
                )
            )
        }
        if let rmssdMs = raw.nightRecovery?.nightRMSSDMs {
            hrvInputs.append(
                MetricInputItem(
                    label: "Noite VFC (RMSSD)",
                    value: "\(Self.formatDecimal(rmssdMs, digits: 1)) ms"
                )
            )
        }
        if let cv = rec.rmssdWeeklyCVPercent ?? rec.sdnnWeeklyCVPercent {
            hrvInputs.append(
                MetricInputItem(
                    label: "CV semanal VFC",
                    value: "\(Self.formatDecimal(cv, digits: 1))%\(cv > BaselineEngine.autonomicInstabilityCVThresholdPercent ? " (oscilação alta)" : "")"
                )
            )
        }
        let hrvCard = VitalCardItem(
            id: "hrv",
            title: "VFC (SDNN)",
            icon: "waveform.path.ecg",
            iconColor: theme.metricHRV,
            primaryValue: raw.hrvAverageMs.map { Self.formatDecimal($0, digits: 1) } ?? "--",
            unit: raw.hrvAverageMs != nil ? "ms" : "",
            statusText: hrvBadge.text,
            statusStyle: hrvBadge.style,
            baselineProgress: normalizedPosition(value: raw.hrvAverageMs, baseline: hrvBaseline),
            historyMetric: .hrvSdnn,
            inputs: hrvInputs
        )

        let usingSleepHR = raw.sleepHeartRateAvgBpm != nil
        let effectiveHR = raw.sleepHeartRateAvgBpm ?? raw.restingHeartRateBpm
        let hrBaseline = usingSleepHR ? summary.baselines.sleepHeartRateBpm : summary.baselines.restingHeartRateBpm
        let hrBadge = statusForMetric(hrBaseline, isCalibrating: isCalibrating)
        let hrInputs: [MetricInputItem] = [
            MetricInputItem(label: "FC média no sono", value: raw.sleepHeartRateAvgBpm.map { "\(Self.formatDecimal($0, digits: 1)) bpm" } ?? "Sem janela"),
            MetricInputItem(label: "FC em repouso (FCR)", value: raw.restingHeartRateBpm.map { "\(Self.formatDecimal($0, digits: 1)) bpm" } ?? "Sem dados"),
            MetricInputItem(label: "Faixa 30d", value: formatDecimalRange(hrBaseline, digits: 0)),
            MetricInputItem(label: "Dias no baseline", value: "\(hrBaseline.sampleDays)d")
        ]
        let sleepHRCard = VitalCardItem(
            id: "sleep_hr",
            title: "FC Sono",
            icon: "heart.fill",
            iconColor: theme.metricHeartRate,
            primaryValue: effectiveHR.map { Self.formatDecimal($0, digits: 1) } ?? "--",
            unit: effectiveHR != nil ? "bpm" : "",
            statusText: hrBadge.text,
            statusStyle: hrBadge.style,
            baselineProgress: normalizedPosition(value: effectiveHR, baseline: hrBaseline),
            historyMetric: .sleepHeartRate,
            inputs: hrInputs
        )

        let respBaseline = summary.baselines.respiratoryRate
        let respBadge = statusForMetric(respBaseline, isCalibrating: isCalibrating)
        let respInputs: [MetricInputItem] = [
            MetricInputItem(label: "Média", value: raw.respiratoryRateSummary.avg.map { "\(Self.formatDecimal($0, digits: 1)) rpm" } ?? "Sem dados"),
            MetricInputItem(label: "Mín / Máx", value: formatMinMax(raw.respiratoryRateSummary.min, raw.respiratoryRateSummary.max, unit: "rpm")),
            MetricInputItem(label: "Amostras", value: "\(raw.respiratoryRateSummary.sampleCount)"),
            MetricInputItem(label: "Faixa 30d", value: formatDecimalRange(respBaseline, digits: 1))
        ]
        let respCard = VitalCardItem(
            id: "resp_rate",
            title: "Resp.",
            icon: "wind",
            iconColor: theme.metricResp,
            primaryValue: raw.respiratoryRateSummary.avg.map { Self.formatDecimal($0, digits: 1) } ?? "--",
            unit: raw.respiratoryRateSummary.avg != nil ? "rpm" : "",
            statusText: respBadge.text,
            statusStyle: respBadge.style,
            baselineProgress: normalizedPosition(value: raw.respiratoryRateSummary.avg, baseline: respBaseline),
            historyMetric: .respiratoryRate,
            inputs: respInputs
        )

        let tempBaseline = summary.baselines.wristTemperatureCelsius
        let tempBadge = statusForMetric(tempBaseline, isCalibrating: isCalibrating)
        let tempInputs: [MetricInputItem] = [
            MetricInputItem(label: "Temperatura hoje", value: raw.wristTemperatureCelsius.map { "\(Self.formatDecimal($0, digits: 2)) °C" } ?? "Sem dados"),
            MetricInputItem(label: "Média 30d", value: tempBaseline.mean.map { "\(Self.formatDecimal($0, digits: 2)) °C" } ?? "Calibrando"),
            MetricInputItem(label: "Faixa 30d", value: formatDecimalRange(tempBaseline, digits: 2)),
            MetricInputItem(label: "Dias no baseline", value: "\(tempBaseline.sampleDays)d")
        ]
        let tempCard = VitalCardItem(
            id: "wrist_temp",
            title: "Temp.",
            icon: "thermometer.medium",
            iconColor: theme.metricTemp,
            primaryValue: raw.wristTemperatureCelsius.map { Self.formatDecimal($0, digits: 1) } ?? "--",
            unit: raw.wristTemperatureCelsius != nil ? "°C" : "",
            statusText: tempBadge.text,
            statusStyle: tempBadge.style,
            baselineProgress: normalizedPosition(value: raw.wristTemperatureCelsius, baseline: tempBaseline),
            historyMetric: .wristTemperature,
            inputs: tempInputs
        )

        return [sleepCard, fatigueCard, hrvCard, sleepHRCard, respCard, tempCard]
    }

    private func normalizedPosition(value: Double?, baseline: MetricBaseline) -> Double? {
        guard let value,
              let low = baseline.lowerBound,
              let high = baseline.upperBound,
              high > low else {
            return nil
        }
        let span = high - low
        let expandedLow = low - span * 0.5
        let expandedHigh = high + span * 0.5
        let pos = (value - expandedLow) / max(0.0001, expandedHigh - expandedLow)
        return min(max(pos, 0.08), 0.92)
    }

    private func statusForMetric(_ baseline: MetricBaseline, isCalibrating: Bool) -> (text: String, style: StatusStyle) {
        if baseline.status == .insufficientData {
            return ("Sem dados", .neutral)
        }
        if isCalibrating && baseline.usedPopulationFallback {
            return ("Calibrando", .calibrating)
        }
        switch baseline.status {
        case .optimal: return ("Ótimo", .optimal)
        case .normal: return ("Normal", .normal)
        case .low: return ("Baixo", .low)
        case .high: return ("Alto", .high)
        case .insufficientData: return ("Sem dados", .neutral)
        }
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
