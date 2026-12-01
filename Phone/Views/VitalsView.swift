import SwiftUI

struct VitalsView: View {
    let appState: AppState
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private struct VitalCardItem: Identifiable {
        let id: String
        let title: String
        let icon: String
        let badgeColor: Color
        let primaryValue: String
        let unit: String
        let subtitle: String
        let baselineRange: String
        let statusText: String
        let statusStyle: BadgeStyle
        let baselineProgress: Double? // 0...1 posição da leitura de hoje na faixa de 30d
        let historyMetric: HistoryMetricKind
        let inputs: [MetricInputItem]
    }

    private enum BadgeStyle {
        case optimal
        case normal
        case warning
        case alert
        case neutral

        var symbolName: String {
            switch self {
            case .optimal, .normal: return "checkmark.circle.fill"
            case .warning: return "exclamationmark.circle.fill"
            case .alert: return "exclamationmark.triangle.fill"
            case .neutral: return "minus.circle.fill"
            }
        }

        var color: Color {
            switch self {
            case .optimal, .normal: return VitalTheme.Palette.readinessReady
            case .warning: return VitalTheme.Palette.readinessModerate
            case .alert: return VitalTheme.Palette.readinessRecover
            case .neutral: return Theme.Colors.textSecondary
            }
        }
    }

    private var gridColumns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible(), spacing: Theme.Spacing.sm)]
        }
        return [GridItem(.adaptive(minimum: Theme.Sizes.minGridColumnWidth), spacing: Theme.Spacing.sm)]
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
                    if summary.baselines.calibrationStatus != .calibrated(daysCollected: summary.baselines.validHistoryDays) {
                        CalibrationBannerView(status: summary.baselines.calibrationStatus)
                    }

                    let items = buildCards(summary: summary, raw: raw)

                    // Container concêntrico externo (raio 28pt, padding 12pt) com cards internos de 20pt
                    Group {
                        if appState.vitalsLayoutMode == .grid {
                            LazyVGrid(columns: gridColumns, spacing: Theme.Spacing.sm) {
                                ForEach(items) { item in
                                    Button {
                                        appState.openHistory(for: item.historyMetric, inputs: item.inputs)
                                    } label: {
                                        gridCard(item)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityElement(children: .combine)
                                    .accessibilityLabel(item.title)
                                    .accessibilityValue("\(item.primaryValue)\(item.unit.isEmpty ? "" : " \(item.unit)"), \(item.statusText). \(item.subtitle)")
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
                                    .accessibilityValue("\(item.primaryValue)\(item.unit.isEmpty ? "" : " \(item.unit)"), \(item.statusText). \(item.subtitle)")
                                    .accessibilityHint("Toque para abrir o histórico de 7, 30 e 90 dias")
                                }
                            }
                        }
                    }
                    .vitalOuterSection()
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
                        width: VitalTheme.Layout.glassControlSize,
                        height: VitalTheme.Layout.glassControlSize
                    )
                    .vitalLiquidGlass(in: Circle(), interactive: true)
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
                    .monospacedDigit()
            case .provisional(let days, let target):
                Text("Baseline provisório (\(days)/\(target)d)")
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.accent)
                    .monospacedDigit()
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

    // MARK: - Grid & Compact Squircle Cards (20pt radius, 28x28 circular badge, status icon, range capsule)

    private func gridCard(_ item: VitalCardItem) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            // Topo: badge circular 28x28 + título + chevron discreto
            HStack(spacing: Theme.Spacing.xs) {
                Image(systemName: item.icon)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(VitalTheme.Palette.badgeForeground)
                    .frame(
                        width: VitalTheme.Layout.vitalBadgeSize,
                        height: VitalTheme.Layout.vitalBadgeSize
                    )
                    .background(item.badgeColor)
                    .clipShape(Circle())

                Text(item.title)
                    .font(Theme.Typography.captionBold)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(Theme.Sizes.minScaleFactor)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            // Valor principal arredondado + ícone circular compacto de status
            HStack(alignment: .center, spacing: Theme.Spacing.xs) {
                HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xxs) {
                    Text(item.primaryValue)
                        .font(Theme.Typography.metricValue)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.Sizes.minScaleFactor)

                    if !item.unit.isEmpty {
                        Text(item.unit)
                            .font(Theme.Typography.metricUnit)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: item.statusStyle.symbolName)
                    .font(Theme.Typography.subheadline)
                    .foregroundStyle(item.statusStyle.color)
                    .accessibilityLabel(item.statusText)
            }

            Text(item.subtitle)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)

            Spacer(minLength: Theme.Spacing.xxs)

            // Barra de faixa em cápsula com marcador circular + texto baseline
            baselineRangeCapsule(progress: item.baselineProgress, tint: item.badgeColor)

            Text(item.baselineRange)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(Theme.Sizes.minScaleFactor)
        }
        .frame(minHeight: Theme.Sizes.vitalCardMinHeight, maxHeight: .infinity, alignment: .topLeading)
        .vitalInnerCard(padding: VitalTheme.Layout.innerCardPadding)
    }

    private func compactRow(_ item: VitalCardItem) -> some View {
        HStack(alignment: .center, spacing: Theme.Spacing.sm) {
            Image(systemName: item.icon)
                .font(Theme.Typography.captionBold)
                .foregroundStyle(VitalTheme.Palette.badgeForeground)
                .frame(
                    width: VitalTheme.Layout.vitalBadgeSize,
                    height: VitalTheme.Layout.vitalBadgeSize
                )
                .background(item.badgeColor)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                HStack(spacing: Theme.Spacing.xs) {
                    Text(item.title)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Image(systemName: item.statusStyle.symbolName)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(item.statusStyle.color)
                }

                Text("\(item.subtitle) • \(item.baselineRange)")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .monospacedDigit()
                    .lineLimit(2)
            }

            Spacer(minLength: Theme.Spacing.xs)

            VStack(alignment: .trailing, spacing: 0) {
                Text(item.primaryValue)
                    .font(Theme.Typography.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .monospacedDigit()
                if !item.unit.isEmpty {
                    Text(item.unit)
                        .font(Theme.Typography.metricUnit)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }

            Image(systemName: "chevron.right")
                .font(Theme.Typography.captionBold)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .vitalInnerCard(padding: Theme.Spacing.sm)
    }

    private func baselineRangeCapsule(progress: Double?, tint: Color) -> some View {
        GeometryReader { geo in
            let w = geo.size.width
            let dotSize = VitalTheme.Layout.rangeDotSize
            ZStack(alignment: .leading) {
                // Trilha de fundo completa
                Capsule()
                    .fill(Theme.Colors.ringTrack)
                    .frame(height: VitalTheme.Layout.rangeBarHeight)

                // Faixa central de baseline (25% a 75% da barra representa [lowerBound, upperBound])
                Capsule()
                    .fill(tint.opacity(0.32))
                    .frame(width: w * 0.50, height: VitalTheme.Layout.rangeBarHeight)
                    .offset(x: w * 0.25)

                // Marcador circular da leitura de hoje
                if let p = progress {
                    let clamped = min(max(p, 0.04), 0.96)
                    let xOffset = max(0, min(w - dotSize, w * clamped - dotSize / 2.0))
                    Circle()
                        .fill(tint)
                        .frame(width: dotSize, height: dotSize)
                        .overlay(
                            Circle()
                                .strokeBorder(VitalTheme.Palette.badgeForeground, lineWidth: 1.5)
                        )
                        .offset(x: xOffset)
                }
            }
            .frame(height: dotSize)
        }
        .frame(height: VitalTheme.Layout.rangeDotSize)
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
            badgeColor: VitalTheme.Palette.badgeSleep,
            primaryValue: hasSleep ? raw.sleepSummary.formattedTotalAsleep : "Sem dados",
            unit: "",
            subtitle: sleepScoreText,
            baselineRange: "30d: \(formatSleepRange(sleepBaseline))",
            statusText: sleepBadge.text,
            statusStyle: sleepBadge.style,
            baselineProgress: normalizedPosition(
                value: hasSleep ? Double(raw.sleepSummary.totalAsleepMinutes) : nil,
                baseline: sleepBaseline
            ),
            historyMetric: .sleepDuration,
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
            badgeColor: VitalTheme.Palette.badgeFatigue,
            primaryValue: Self.formatDecimal(fatigue.atl7d, digits: 1),
            unit: "ATL",
            subtitle: "Hoje: \(Self.formatDecimal(fatigue.dailyLoad, digits: 1)) u.a.",
            baselineRange: "CTL 28d: \(Self.formatDecimal(fatigue.ctl28d, digits: 1))",
            statusText: fatigue.level.label,
            statusStyle: fatigueStyle,
            baselineProgress: min(max(fatigue.atl7d / 100.0, 0.05), 0.95),
            historyMetric: .fatigueATL,
            inputs: fatigue.inputsBreakdown
        )

        // 3. VFC (SDNN)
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
            badgeColor: VitalTheme.Palette.badgeHRV,
            primaryValue: raw.hrvAverageMs.map { Self.formatDecimal($0, digits: 0) } ?? "Sem dados",
            unit: raw.hrvAverageMs != nil ? "ms" : "",
            subtitle: "\(raw.hrvSamples.count) amostras no dia",
            baselineRange: "30d: \(formatDecimalRange(hrvBaseline, digits: 0))",
            statusText: hrvBadge.text,
            statusStyle: hrvBadge.style,
            baselineProgress: normalizedPosition(value: raw.hrvAverageMs, baseline: hrvBaseline),
            historyMetric: .hrvSdnn,
            inputs: hrvInputs
        )

        // 4. Sleep HR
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
            badgeColor: VitalTheme.Palette.badgeSleepHR,
            primaryValue: effectiveHR.map { Self.formatDecimal($0, digits: 0) } ?? "Sem dados",
            unit: effectiveHR != nil ? "bpm" : "",
            subtitle: usingSleepHR ? "Média durante o sono" : "Fallback: FC repouso",
            baselineRange: "30d: \(formatDecimalRange(hrBaseline, digits: 0))",
            statusText: hrBadge.text,
            statusStyle: hrBadge.style,
            baselineProgress: normalizedPosition(value: effectiveHR, baseline: hrBaseline),
            historyMetric: .sleepHeartRate,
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
            badgeColor: VitalTheme.Palette.badgeRespRate,
            primaryValue: raw.respiratoryRateSummary.avg.map { Self.formatDecimal($0, digits: 1) } ?? "Sem dados",
            unit: raw.respiratoryRateSummary.avg != nil ? "resp/min" : "",
            subtitle: "\(raw.respiratoryRateSummary.sampleCount) amostras noturnas",
            baselineRange: "30d: \(formatDecimalRange(respBaseline, digits: 1))",
            statusText: respBadge.text,
            statusStyle: respBadge.style,
            baselineProgress: normalizedPosition(value: raw.respiratoryRateSummary.avg, baseline: respBaseline),
            historyMetric: .respiratoryRate,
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
            tempSubtitle = "Requer Foco Sono"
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
            badgeColor: VitalTheme.Palette.badgeWristTemp,
            primaryValue: raw.wristTemperatureCelsius.map { Self.formatDecimal($0, digits: 2) } ?? "Sem dados",
            unit: raw.wristTemperatureCelsius != nil ? "°C" : "",
            subtitle: tempSubtitle,
            baselineRange: "30d: \(formatDecimalRange(tempBaseline, digits: 2))",
            statusText: tempBadge.text,
            statusStyle: tempBadge.style,
            baselineProgress: normalizedPosition(value: raw.wristTemperatureCelsius, baseline: tempBaseline),
            historyMetric: .wristTemperature,
            inputs: tempInputs
        )

        return [sleepCard, fatigueCard, hrvCard, sleepHRCard, respCard, tempCard]
    }

    /// Mapeia o valor atual para [0...1] onde [0.25...0.75] corresponde à faixa [lowerBound...upperBound] do baseline 30d.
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
        return min(max(pos, 0.04), 0.96)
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
        return "\(DurationFormatter.formatHoursMinutes(totalMinutes: Int(low.rounded())))–\(DurationFormatter.formatHoursMinutes(totalMinutes: Int(high.rounded())))"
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
