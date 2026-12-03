import Foundation

struct BaselineEngine: Sendable {
    private enum Polarity {
        case higherIsBetter
        case lowerIsBetter
        case neutralRange
    }

    private struct MetricConfig {
        let id: String
        let name: String
        let unit: String
        let minSpread: Double
        let fallbackLower: Double
        let fallbackUpper: Double
        let polarity: Polarity
    }

    private static let sleepConfig = MetricConfig(
        id: "sleep",
        name: "Sono Total",
        unit: "min",
        minSpread: 30.0,
        fallbackLower: 420.0,
        fallbackUpper: 540.0,
        polarity: .higherIsBetter
    )

    private static let hrvConfig = MetricConfig(
        id: "hrv",
        name: "VFC (SDNN)",
        unit: "ms",
        minSpread: 6.0,
        fallbackLower: 35.0,
        fallbackUpper: 85.0,
        polarity: .higherIsBetter
    )

    private static let rhrConfig = MetricConfig(
        id: "rhr",
        name: "FC em Repouso",
        unit: "bpm",
        minSpread: 3.0,
        fallbackLower: 48.0,
        fallbackUpper: 68.0,
        polarity: .lowerIsBetter
    )

    private static let sleepHRConfig = MetricConfig(
        id: "sleep_hr",
        name: "FC no Sono",
        unit: "bpm",
        minSpread: 3.0,
        fallbackLower: 45.0,
        fallbackUpper: 65.0,
        polarity: .lowerIsBetter
    )

    private static let respConfig = MetricConfig(
        id: "respiratory",
        name: "Freq. Respiratória",
        unit: "resp/min",
        minSpread: 0.8,
        fallbackLower: 12.0,
        fallbackUpper: 17.0,
        polarity: .neutralRange
    )

    private static let wristTempConfig = MetricConfig(
        id: "wrist_temp",
        name: "Temp. do Pulso",
        unit: "°C",
        minSpread: 0.20,
        fallbackLower: 36.00,
        fallbackUpper: 36.90,
        polarity: .neutralRange
    )

    private static let loadConfig = MetricConfig(
        id: "daily_load",
        name: "Carga Diária",
        unit: "u.a.",
        minSpread: 10.0,
        fallbackLower: 20.0,
        fallbackUpper: 65.0,
        polarity: .neutralRange
    )

    static func compute(
        rawMetrics: RawDayMetrics,
        todayDailyLoad: Double,
        history: [DailyBaselineSample],
        calendar: Calendar = .current
    ) -> BaselineReport {
        let targetDayStart = calendar.startOfDay(for: rawMetrics.date)
        let sortedPrior = history
            .filter { calendar.startOfDay(for: $0.date) < targetDayStart }
            .sorted { $0.date < $1.date }

        let priorHistory = sortedPrior.suffix(30)
        let prior60 = sortedPrior.suffix(60)
        let prior7 = prior60.suffix(7)

        let validDays = priorHistory.filter(\.hasAnyBiometricData).count
        let calibrationStatus: CalibrationStatus
        if validDays < 7 {
            calibrationStatus = .calibrating(daysCollected: validDays, targetDays: 7)
        } else if validDays < 14 {
            calibrationStatus = .provisional(daysCollected: validDays, targetDays: 14)
        } else {
            calibrationStatus = .calibrated(daysCollected: validDays)
        }

        let sleepValues = priorHistory.compactMap { $0.totalSleepMinutes > 0 ? Double($0.totalSleepMinutes) : nil }
        let hrvValues = priorHistory.compactMap(\.hrvSdnAvgMs)
        let rhrValues = priorHistory.compactMap(\.restingHeartRateBpm)
        let sleepHRValues = priorHistory.compactMap(\.sleepHeartRateAvgBpm)
        let respValues = priorHistory.compactMap(\.respiratoryRateAvg)
        let tempValues = priorHistory.compactMap(\.wristTemperatureCelsius)
        let loadValues = priorHistory.compactMap { $0.dailyTrainingLoad > 0 ? $0.dailyTrainingLoad : nil }

        let todaySleep: Double? = rawMetrics.sleepSummary.totalAsleepMinutes > 0
            ? Double(rawMetrics.sleepSummary.totalAsleepMinutes)
            : nil

        // Baselines estritamente isolados de 7d e 60d para Bateria Corporal v2 (Fases 1-3):
        // NUNCA misturar ln(RMSSD) com ln(SDNN) nem vice-versa.
        let sdnn60Values = prior60.compactMap(\.nightLnSDNN).filter(\.isFinite)
        let sdnn7Values = prior7.compactMap(\.nightLnSDNN).filter(\.isFinite)
        let sdnn60Stats = meanAndStdDev(sdnn60Values)

        let rmssd60Values = prior60.compactMap(\.nightLnRMSSD).filter(\.isFinite)
        let rmssd7Values = prior7.compactMap(\.nightLnRMSSD).filter(\.isFinite)
        let rmssd60Stats = meanAndStdDev(rmssd60Values)

        let rhr60Values = prior60
            .compactMap { $0.nightLowest30mHRBpm ?? $0.restingHeartRateBpm }
            .filter(\.isFinite)
        let rhr60Stats = meanAndStdDev(rhr60Values)

        let recoveryBaselines = RecoveryBaselineStats(
            sdnn60Mean: sdnn60Stats.mean,
            sdnn60StdDev: sdnn60Stats.stdDev,
            sdnn7Mean: meanValue(sdnn7Values),
            sdnnValidDays: sdnn60Values.count,
            rmssd60Mean: rmssd60Stats.mean,
            rmssd60StdDev: rmssd60Stats.stdDev,
            rmssd7Mean: meanValue(rmssd7Values),
            rmssdValidDays: rmssd60Values.count,
            rhr60Mean: rhr60Stats.mean,
            rhr60StdDev: rhr60Stats.stdDev,
            rhrValidDays: rhr60Values.count
        )

        return BaselineReport(
            calibrationStatus: calibrationStatus,
            validHistoryDays: validDays,
            sleepMinutes: buildBaseline(config: sleepConfig, values: sleepValues, todayValue: todaySleep),
            hrvSdnnMs: buildBaseline(config: hrvConfig, values: hrvValues, todayValue: rawMetrics.hrvAverageMs),
            restingHeartRateBpm: buildBaseline(config: rhrConfig, values: rhrValues, todayValue: rawMetrics.restingHeartRateBpm),
            sleepHeartRateBpm: buildBaseline(config: sleepHRConfig, values: sleepHRValues, todayValue: rawMetrics.sleepHeartRateAvgBpm),
            respiratoryRate: buildBaseline(config: respConfig, values: respValues, todayValue: rawMetrics.respiratoryRateSummary.avg),
            wristTemperatureCelsius: buildBaseline(config: wristTempConfig, values: tempValues, todayValue: rawMetrics.wristTemperatureCelsius),
            dailyTrainingLoad: buildBaseline(config: loadConfig, values: loadValues, todayValue: todayDailyLoad),
            recoveryBaselines: recoveryBaselines
        )
    }

    private static func meanValue(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        return values.reduce(0.0, +) / Double(values.count)
    }

    private static func meanAndStdDev(_ values: [Double]) -> (mean: Double?, stdDev: Double?) {
        guard let mean = meanValue(values) else { return (nil, nil) }
        let variance = values.reduce(0.0) { partial, v in
            let diff = v - mean
            return partial + diff * diff
        } / Double(values.count)
        return (mean, sqrt(max(0.0, variance)))
    }

    private static func buildBaseline(
        config: MetricConfig,
        values: [Double],
        todayValue: Double?
    ) -> MetricBaseline {
        let count = values.count
        let meanVal: Double?
        let medianVal: Double?
        let sdVal: Double?

        if count > 0 {
            let sum = values.reduce(0, +)
            let mean = sum / Double(count)
            meanVal = mean

            let sorted = values.sorted()
            if count % 2 == 1 {
                medianVal = sorted[count / 2]
            } else {
                medianVal = (sorted[count / 2 - 1] + sorted[count / 2]) / 2.0
            }

            let variance = values.reduce(0.0) { partial, v in
                let d = v - mean
                return partial + d * d
            } / Double(count)
            sdVal = sqrt(variance)
        } else {
            meanVal = nil
            medianVal = nil
            sdVal = nil
        }

        let lower: Double
        let upper: Double
        let usedFallback: Bool
        if count >= 7, let mean = meanVal, let sd = sdVal {
            let spread = max(sd, config.minSpread)
            lower = mean - spread
            upper = mean + spread
            usedFallback = false
        } else {
            lower = config.fallbackLower
            upper = config.fallbackUpper
            usedFallback = true
        }

        let referenceCenter = medianVal ?? ((lower + upper) / 2.0)
        let status = classify(
            value: todayValue,
            lower: lower,
            upper: upper,
            center: referenceCenter,
            polarity: config.polarity
        )

        return MetricBaseline(
            id: config.id,
            metricName: config.name,
            unit: config.unit,
            mean: meanVal,
            median: medianVal,
            standardDeviation: sdVal,
            lowerBound: lower,
            upperBound: upper,
            sampleDays: count,
            usedPopulationFallback: usedFallback,
            todayValue: todayValue,
            status: status
        )
    }

    private static func classify(
        value: Double?,
        lower: Double,
        upper: Double,
        center: Double,
        polarity: Polarity
    ) -> MetricStatus {
        guard let value else { return .insufficientData }
        if value < lower {
            return .low
        }
        if value > upper {
            return .high
        }
        switch polarity {
        case .higherIsBetter:
            return value >= center ? .optimal : .normal
        case .lowerIsBetter:
            return value <= center ? .optimal : .normal
        case .neutralRange:
            return .normal
        }
    }
}
