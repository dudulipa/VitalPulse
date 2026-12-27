import Foundation

enum DurationFormatter {
    /// Formata qualquer duração em minutos no padrão obrigatório `"Xh YYm"` (ex.: `0h 00m`, `0h 45m`, `7h 08m`).
    static func formatHoursMinutes(totalMinutes: Int) -> String {
        let clamped = max(0, totalMinutes)
        let hours = clamped / 60
        let mins = clamped % 60
        return String(format: "%dh %02dm", hours, mins)
    }

    static func formatHoursMinutes(totalSeconds: Double) -> String {
        guard totalSeconds.isFinite else { return "0h 00m" }
        return formatHoursMinutes(totalMinutes: Int((max(0.0, totalSeconds) / 60.0).rounded()))
    }
}

/// Datas e horários em pt-BR com um formatador por padrão, criado uma vez só.
/// "HH:mm" é fixo: o estilo do sistema vira "4:00 PM" em aparelhos com região de 12 h.
enum DateFormat: String, CaseIterable, Sendable {
    case time = "HH:mm"
    case timeWithSeconds = "HH:mm:ss"
    case dayMonth = "d MMM"
    case dayMonthYear = "dd MMM yyyy"
    case dayMonthTime = "d MMM • HH:mm"
    case numericDayMonth = "dd/MM"
    case longDate = "d 'de' MMMM 'de' yyyy"
    case weekday = "EEEE"

    private static let formatters: [DateFormat: DateFormatter] = Dictionary(
        uniqueKeysWithValues: allCases.map { format in
            let f = DateFormatter()
            f.locale = Locale(identifier: "pt_BR")
            f.timeZone = .autoupdatingCurrent
            f.dateFormat = format.rawValue
            return (format, f)
        }
    )

    func string(from date: Date) -> String {
        // pt-BR abrevia o mês com ponto ("21 de dez."), que sobra no meio das legendas curtas.
        (Self.formatters[self]?.string(from: date) ?? "").replacingOccurrences(of: ".", with: "")
    }
}

/// Números pt-BR ("1,5", "12.345") com formatadores criados uma vez só: antes cada chamada
/// (por ponto de gráfico e a cada `body`) instanciava um `NumberFormatter`.
enum DecimalFormat {
    /// Para `String(format:locale:)`, que sem ela escreve o decimal com ponto.
    static let locale = Locale(identifier: "pt_BR")

    private static let formatters: [NumberFormatter] = (0...3).map { digits in
        let f = NumberFormatter()
        f.locale = locale
        f.numberStyle = .decimal
        f.minimumFractionDigits = digits
        f.maximumFractionDigits = digits
        return f
    }

    static func string(_ value: Double, digits: Int) -> String {
        guard formatters.indices.contains(digits) else { return String(format: "%.\(digits)f", value) }
        return formatters[digits].string(from: NSNumber(value: value)) ?? String(format: "%.\(digits)f", value)
    }

    static func string(_ value: Int) -> String {
        string(Double(value), digits: 0)
    }

    /// Com sinal ("+0,2", "-0,2", "0,0").
    static func signed(_ value: Double, digits: Int) -> String {
        let text = string(value, digits: digits)
        let isZero = !text.contains { ("1"..."9").contains($0) }
        if isZero { return string(0, digits: digits) }
        return value > 0 ? "+\(text)" : text
    }
}

enum HistoryEngine {
    static func buildSeries(
        metric: HistoryMetricKind,
        range: HistoryRange,
        referenceDate: Date,
        baselineHistory: [DailyBaselineSample],
        dailySummaries: [String: ComputedDaySummary],
        journalEntries: [String: DailyJournalEntry],
        goals: UserGoals,
        baselines: BaselineReport?,
        calendar: Calendar = .current
    ) -> MetricHistorySeries {
        let endDayStart = calendar.startOfDay(for: referenceDate)
        let totalDays = range.rawValue

        var baselineByKey: [String: DailyBaselineSample] = [:]
        baselineByKey.reserveCapacity(baselineHistory.count)
        for sample in baselineHistory {
            baselineByKey[sample.dayKey] = sample
        }

        // Pré-calcula série EMA 7d de Fatigue (ATL) sobre baselineHistory ordenado,
        // caso algum dia ainda não tenha fatigueATL gravado diretamente.
        let computedATLByKey = computeRollingATLMap(from: baselineHistory, calendar: calendar)

        var points: [HistoryDataPoint] = []
        points.reserveCapacity(totalDays)

        for offset in stride(from: totalDays - 1, through: 0, by: -1) {
            let dayStart = calendar.startOfDay(for: calendar.addingDays(-offset, to: endDayStart))
            let key = DayKey.string(for: dayStart, calendar: calendar)
            let sample = baselineByKey[key]
            let summary = dailySummaries[key]
            let journalEntry = journalEntries[key]

            let extracted = extractValue(
                for: metric,
                sample: sample,
                summary: summary,
                journalEntry: journalEntry,
                fallbackATL: computedATLByKey[key]
            )

            let formatted: String
            if let val = extracted.value {
                formatted = formatValue(val, for: metric)
            } else {
                formatted = "Sem dados"
            }

            points.append(
                HistoryDataPoint(
                    dayKey: key,
                    date: dayStart,
                    value: extracted.value,
                    secondaryValue: extracted.secondary,
                    formattedValue: formatted
                )
            )
        }

        let stats = computeStats(
            metric: metric,
            points: points,
            goals: goals,
            baselines: baselines
        )

        return MetricHistorySeries(
            metric: metric,
            range: range,
            chartStyle: metric.chartStyle,
            unitLabel: metric.unitLabel,
            subtitle: metric.subtitle,
            points: points,
            stats: stats
        )
    }

    /// Divide pontos de gráfico de linha em segmentos contíguos sem cruzar dias `nil` ("Sem dados").
    static func lineSegments(from points: [HistoryDataPoint]) -> [[HistoryDataPoint]] {
        var segments: [[HistoryDataPoint]] = []
        var current: [HistoryDataPoint] = []

        for point in points {
            if point.value != nil {
                current.append(point)
            } else if !current.isEmpty {
                segments.append(current)
                current = []
            }
        }
        if !current.isEmpty {
            segments.append(current)
        }
        return segments
    }

    // MARK: - Value Extraction

    private static func extractValue(
        for metric: HistoryMetricKind,
        sample: DailyBaselineSample?,
        summary: ComputedDaySummary?,
        journalEntry: DailyJournalEntry?,
        fallbackATL: Double?
    ) -> (value: Double?, secondary: Double?) {
        // Dia sem relógio não tem Bateria para mostrar: o resumo dele é só o nível padrão descendo.
        let battery = summary.flatMap { $0.hasBatterySignal ? $0.bodyBattery : nil }

        switch metric {
        case .bodyBatteryLeft:
            return ((battery?.left ?? sample?.bodyBatteryLeft).map(Double.init), nil)

        case .bodyBatteryCharged:
            return ((battery?.charged ?? sample?.bodyBatteryCharged).map(Double.init), nil)

        case .bodyBatteryDrained:
            return ((battery?.drained ?? sample?.bodyBatteryDrained).map(Double.init), nil)

        case .sleepDuration:
            let minutes = summary?.sleepScore.totalAsleepMinutes ?? sample?.totalSleepMinutes ?? 0
            // Dias sem registro de sono permanecem `nil` para não distorcer a média com 0h 00m.
            guard minutes > 0 else { return (nil, nil) }
            let score = summary?.sleepScore.score.map(Double.init)
            return (Double(minutes), score)

        case .fatigueATL:
            if let atl = summary?.fatigue.atl7d {
                return (atl, summary?.fatigue.dailyLoad)
            }
            if let storedATL = sample?.fatigueATL {
                return (storedATL, sample?.dailyTrainingLoad)
            }
            if sample != nil, let fallbackATL {
                return (fallbackATL, sample?.dailyTrainingLoad)
            }
            return (nil, nil)

        case .hrvSdnn:
            let val = summary?.baselines.hrvSdnnMs.todayValue ?? sample?.hrvSdnAvgMs
            return (sanitizedPositive(val), nil)

        case .sleepHeartRate:
            let val = summary?.baselines.sleepHeartRateBpm.todayValue
                ?? sample?.sleepHeartRateAvgBpm
                ?? summary?.baselines.restingHeartRateBpm.todayValue
                ?? sample?.restingHeartRateBpm
            return (sanitizedPositive(val), nil)

        case .respiratoryRate:
            let val = summary?.baselines.respiratoryRate.todayValue ?? sample?.respiratoryRateAvg
            return (sanitizedPositive(val), nil)

        case .wristTemperature:
            let val = summary?.baselines.wristTemperatureCelsius.todayValue ?? sample?.wristTemperatureCelsius
            return (sanitizedPositive(val), nil)

        case .oxygenSaturation:
            let val = summary?.baselines.oxygenSaturationPercent?.todayValue ?? sample?.oxygenSaturationPercent
            return (sanitizedPositive(val), nil)

        case .steps:
            guard let steps = sample?.steps else { return (nil, nil) }
            return (Double(max(0, steps)), nil)

        case .activeEnergy:
            guard let kcal = sample?.activeEnergyKcal, kcal.isFinite else { return (nil, nil) }
            return (max(0.0, kcal), nil)

        case .workoutDuration:
            guard let sample else { return (nil, nil) }
            return (Double(max(0, sample.workoutMinutes)), Double(sample.workoutCount))

        case .habitTag(let id, _):
            let marked = journalEntry?.selectedTagIDs.contains(id) == true
            return (marked ? 1.0 : 0.0, nil)

        case .stressDailyAverage:
            if let avg = summary?.stress.average {
                return (Double(avg), nil)
            }
            return (sample?.stressAverage, nil)

        case .stressDailyPeak:
            if let highest = summary?.stress.highest {
                return (Double(highest), nil)
            }
            return (sample?.stressHighest, nil)

        case .stressDailyLowest:
            if let lowest = summary?.stress.lowest {
                return (Double(lowest), nil)
            }
            return (sample?.stressLowest, nil)

        case .workoutCount:
            guard let sample else { return (nil, nil) }
            return (Double(max(0, sample.workoutCount)), Double(sample.workoutMinutes))

        case .workoutActiveCalories:
            guard let sample else { return (nil, nil) }
            let kcal = sample.workoutActiveCaloriesKcal ?? 0.0
            return (max(0.0, kcal), Double(sample.workoutCount))
        }
    }

    private static func sanitizedPositive(_ value: Double?) -> Double? {
        guard let value, value.isFinite, value > 0 else { return nil }
        return value
    }

    private static func computeRollingATLMap(from history: [DailyBaselineSample], calendar: Calendar) -> [String: Double] {
        let sorted = history.sorted { $0.date < $1.date }
        guard let first = sorted.first else { return [:] }
        let keep = 1.0 - FatigueEngine.alphaATL
        var atl = first.dailyTrainingLoad
        var previousDay = first.date
        var map: [String: Double] = [:]
        map.reserveCapacity(sorted.count)
        for sample in sorted {
            // Dia sem registro conta como descanso, igual ao FatigueEngine.
            let daysApart = calendar.dateComponents([.day], from: previousDay, to: sample.date).day ?? 1
            atl *= pow(keep, Double(max(0, daysApart - 1)))
            atl = FatigueEngine.alphaATL * sample.dailyTrainingLoad + keep * atl
            map[sample.dayKey] = atl
            previousDay = sample.date
        }
        return map
    }

    // MARK: - Summary Stats & Trend

    private static func computeStats(
        metric: HistoryMetricKind,
        points: [HistoryDataPoint],
        goals: UserGoals,
        baselines: BaselineReport?
    ) -> HistorySummaryStats {
        let totalDays = points.count
        let refBand = referenceBand(for: metric, baselines: baselines)
        let goalValue = goalLineValue(for: metric, goals: goals)

        if metric.isBinaryHabit {
            let markedDays = points.filter { ($0.value ?? 0) >= 0.5 }.count
            let ratioPct = totalDays > 0 ? (Double(markedDays) / Double(totalDays)) * 100.0 : 0.0
            let latestVal = points.last?.value ?? 0.0
            let trend = computeHabitTrend(points: points)

            return HistorySummaryStats(
                average: ratioPct,
                min: 0.0,
                max: Double(markedDays),
                latest: latestVal,
                formattedAverage: "\(markedDays)d (\(Int(ratioPct.rounded()))%)",
                formattedMin: "0",
                formattedMax: "\(markedDays)/\(totalDays)d",
                formattedLatest: latestVal >= 0.5 ? "Marcada" : "Não",
                validDaysCount: markedDays,
                totalDaysCount: totalDays,
                trendDeltaText: trend,
                referenceBand: nil,
                goalLineValue: nil
            )
        }

        let validValues = points.compactMap(\.value).filter(\.isFinite)
        guard let minVal = validValues.min(), let maxVal = validValues.max() else {
            return HistorySummaryStats(
                average: nil,
                min: nil,
                max: nil,
                latest: nil,
                formattedAverage: "--",
                formattedMin: "--",
                formattedMax: "--",
                formattedLatest: "--",
                validDaysCount: 0,
                totalDaysCount: totalDays,
                trendDeltaText: nil,
                referenceBand: refBand,
                goalLineValue: goalValue
            )
        }

        let avg = validValues.reduce(0.0, +) / Double(validValues.count)
        let latestVal = points.last(where: { $0.value != nil })?.value
        let trend = computeNumericTrend(metric: metric, points: points)

        return HistorySummaryStats(
            average: avg,
            min: minVal,
            max: maxVal,
            latest: latestVal,
            formattedAverage: formatValue(avg, for: metric),
            formattedMin: formatValue(minVal, for: metric),
            formattedMax: formatValue(maxVal, for: metric),
            formattedLatest: latestVal.map { formatValue($0, for: metric) } ?? "--",
            validDaysCount: validValues.count,
            totalDaysCount: totalDays,
            trendDeltaText: trend,
            referenceBand: refBand,
            goalLineValue: goalValue
        )
    }

    private static func computeNumericTrend(
        metric: HistoryMetricKind,
        points: [HistoryDataPoint]
    ) -> String? {
        guard points.count >= 4 else { return nil }
        let midpoint = points.count / 2
        let olderValues = points[..<midpoint].compactMap(\.value).filter(\.isFinite)
        let recentValues = points[midpoint...].compactMap(\.value).filter(\.isFinite)

        guard !olderValues.isEmpty, !recentValues.isEmpty else { return nil }

        let olderAvg = olderValues.reduce(0.0, +) / Double(olderValues.count)
        let recentAvg = recentValues.reduce(0.0, +) / Double(recentValues.count)

        if metric == .wristTemperature {
            let diff = recentAvg - olderAvg
            guard diff.isFinite else { return nil }
            let sign = diff >= 0 ? "+" : ""
            return "\(sign)\(formatDecimal(diff, digits: 2)) °C"
        }

        guard abs(olderAvg) > 0.0001 else { return nil }
        let pct = ((recentAvg - olderAvg) / abs(olderAvg)) * 100.0
        guard pct.isFinite else { return nil }
        let rounded = Int(pct.rounded())
        let sign = rounded >= 0 ? "+" : ""
        return "\(sign)\(rounded)% vs. início"
    }

    private static func computeHabitTrend(points: [HistoryDataPoint]) -> String? {
        guard points.count >= 4 else { return nil }
        let midpoint = points.count / 2
        let olderCount = points[..<midpoint].filter { ($0.value ?? 0) >= 0.5 }.count
        let recentCount = points[midpoint...].filter { ($0.value ?? 0) >= 0.5 }.count
        let diff = recentCount - olderCount
        if diff == 0 { return "Estável" }
        let sign = diff > 0 ? "+" : ""
        return "\(sign)\(diff) dia(s) vs. início"
    }

    private static func referenceBand(
        for metric: HistoryMetricKind,
        baselines: BaselineReport?
    ) -> ClosedRange<Double>? {
        guard let baselines else { return nil }
        let candidate: MetricBaseline?
        switch metric {
        case .sleepDuration:
            candidate = baselines.sleepMinutes
        case .hrvSdnn:
            candidate = baselines.hrvSdnnMs
        case .sleepHeartRate:
            candidate = baselines.sleepHeartRateBpm.lowerBound != nil
                ? baselines.sleepHeartRateBpm
                : baselines.restingHeartRateBpm
        case .respiratoryRate:
            candidate = baselines.respiratoryRate
        case .wristTemperature:
            candidate = baselines.wristTemperatureCelsius
        case .oxygenSaturation:
            candidate = baselines.oxygenSaturationPercent
        default:
            candidate = nil
        }

        guard let low = candidate?.lowerBound,
              let high = candidate?.upperBound,
              low.isFinite, high.isFinite, low < high else {
            return nil
        }
        return low...high
    }

    private static func goalLineValue(
        for metric: HistoryMetricKind,
        goals: UserGoals
    ) -> Double? {
        switch metric {
        case .sleepDuration:
            return Double(goals.sleepTargetMinutes)
        case .steps:
            return Double(goals.stepsTarget)
        case .activeEnergy:
            return Double(goals.activeEnergyTargetKcal)
        default:
            return nil
        }
    }

    // MARK: - Formatting

    static func formatValue(_ value: Double, for metric: HistoryMetricKind) -> String {
        guard value.isFinite else { return "--" }

        switch metric {
        case .sleepDuration, .workoutDuration:
            return DurationFormatter.formatHoursMinutes(totalMinutes: Int(value.rounded()))
        case .bodyBatteryLeft:
            return "\(Int(value.rounded()))"
        case .bodyBatteryCharged:
            return "+\(Int(value.rounded()))"
        case .bodyBatteryDrained:
            return "-\(Int(value.rounded()))"
        case .fatigueATL:
            return formatDecimal(value, digits: 1)
        case .hrvSdnn:
            return "\(Int(value.rounded())) ms"
        case .sleepHeartRate:
            return "\(Int(value.rounded())) bpm"
        case .respiratoryRate:
            return "\(formatDecimal(value, digits: 1)) resp/min"
        case .wristTemperature:
            return "\(formatDecimal(value, digits: 2)) °C"
        case .oxygenSaturation:
            return "\(Int(value.rounded()))%"
        case .steps:
            return formatInteger(Int(value.rounded()))
        case .activeEnergy, .workoutActiveCalories:
            return "\(formatInteger(Int(value.rounded()))) kcal"
        case .habitTag:
            return value >= 0.5 ? "Marcada" : "Não"
        case .stressDailyAverage, .stressDailyPeak, .stressDailyLowest:
            return "\(Int(value.rounded()))"
        case .workoutCount:
            if abs(value - value.rounded()) < 0.05 {
                return "\(Int(value.rounded()))"
            }
            return formatDecimal(value, digits: 1)
        }
    }

    private static func formatDecimal(_ value: Double, digits: Int) -> String {
        DecimalFormat.string(value, digits: digits)
    }

    private static func formatInteger(_ value: Int) -> String {
        DecimalFormat.string(value)
    }
}
