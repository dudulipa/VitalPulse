import Foundation

struct FatigueEngine: Sendable {
    static let alphaATL: Double = 2.0 / (7.0 + 1.0)    // 0.25
    static let alphaCTL: Double = 2.0 / (28.0 + 1.0)   // ~0.0689655

    static func computeDailyLoad(
        workouts: [RawWorkoutSummary],
        activeEnergyKcal: Double?,
        restingHeartRateBpm: Double?,
        baselineActiveEnergyKcal: Double?
    ) -> Double {
        let rhr = restingHeartRateBpm ?? 60.0
        let maxHR = 190.0
        let hrReserve = max(40.0, maxHR - rhr)

        var workoutLoadTotal = 0.0
        var workoutKcalTotal = 0.0

        for workout in workouts {
            let durationMin = max(0.0, workout.durationSeconds / 60.0)
            if let kcal = workout.activeEnergyKcal {
                workoutKcalTotal += kcal
            }

            if let avgHR = workout.avgHeartRateBpm, durationMin > 0 {
                let fraction = clamp((avgHR - rhr) / hrReserve, min: 0.15, max: 1.0)
                workoutLoadTotal += durationMin * (0.4 + 1.6 * fraction)
            } else if let kcal = workout.activeEnergyKcal, kcal > 0 {
                workoutLoadTotal += kcal / 8.0
            } else {
                workoutLoadTotal += durationMin * 0.75
            }
        }

        let baselineKcal = max(200.0, baselineActiveEnergyKcal ?? 450.0)
        let totalActiveKcal = max(0.0, activeEnergyKcal ?? 0.0)

        let nonWorkoutLoad: Double
        if workouts.isEmpty {
            nonWorkoutLoad = min(25.0, (totalActiveKcal / baselineKcal) * 20.0)
        } else {
            let residualKcal = max(0.0, totalActiveKcal - workoutKcalTotal)
            nonWorkoutLoad = min(15.0, residualKcal / 30.0)
        }

        return clamp(workoutLoadTotal + nonWorkoutLoad, min: 0.0, max: 150.0)
    }

    static func compute(
        rawMetrics: RawDayMetrics,
        history: [DailyBaselineSample],
        calendar: Calendar = .current
    ) -> FatigueResult {
        let targetDayStart = calendar.startOfDay(for: rawMetrics.date)
        let priorHistory = history
            .filter { calendar.startOfDay(for: $0.date) < targetDayStart }
            .sorted { $0.date < $1.date }
            .suffix(28)

        let baselineActiveKcalValues = priorHistory.compactMap(\.activeEnergyKcal).filter { $0 > 0 }
        let baselineActiveKcal: Double? = baselineActiveKcalValues.isEmpty
            ? nil
            : baselineActiveKcalValues.reduce(0, +) / Double(baselineActiveKcalValues.count)

        let rhrRef = rawMetrics.restingHeartRateBpm
            ?? priorHistory.compactMap(\.restingHeartRateBpm).last
            ?? 60.0

        let todayLoad = computeDailyLoad(
            workouts: rawMetrics.workouts,
            activeEnergyKcal: rawMetrics.activeEnergyKcal,
            restingHeartRateBpm: rhrRef,
            baselineActiveEnergyKcal: baselineActiveKcal
        )

        let series = priorHistory.map(\.dailyTrainingLoad) + [todayLoad]
        let (atl, ctl) = computeEMA(loads: series)
        let acwr: Double? = ctl >= 5.0 ? (atl / ctl) : nil

        let level: FatigueLevel
        if atl >= 85.0 || (ctl >= 15.0 && (acwr ?? 0) > 1.35) {
            level = .overload
        } else if atl >= 55.0 {
            level = .high
        } else if atl >= 25.0 {
            level = .moderate
        } else {
            level = .light
        }

        let workoutMinutesTotal = Int((rawMetrics.workouts.reduce(0.0) { $0 + $1.durationSeconds } / 60.0).rounded())
        var inputs: [MetricInputItem] = [
            MetricInputItem(label: "Carga de hoje", value: String(format: "%.1f u.a.", todayLoad)),
            MetricInputItem(label: "ATL (EMA 7d, α=0,25)", value: String(format: "%.1f", atl)),
            MetricInputItem(label: "CTL (EMA 28d)", value: String(format: "%.1f", ctl)),
            MetricInputItem(
                label: "Treinos hoje",
                value: "\(rawMetrics.workouts.count) (\(RawSleepSummary.formatDuration(minutes: workoutMinutesTotal)))"
            ),
            MetricInputItem(label: "Dias no histórico EMA", value: "\(series.count) dias")
        ]
        if let acwr {
            inputs.append(MetricInputItem(label: "Razão ATL / CTL", value: String(format: "%.2f", acwr)))
        }
        if let kcal = rawMetrics.activeEnergyKcal {
            inputs.append(MetricInputItem(label: "Calorias ativas", value: "\(Int(kcal.rounded())) kcal"))
        }

        return FatigueResult(
            dailyLoad: todayLoad,
            atl7d: atl,
            ctl28d: ctl,
            acwr: acwr,
            level: level,
            inputsBreakdown: inputs
        )
    }

    static func computeEMA(loads: [Double]) -> (atl: Double, ctl: Double) {
        guard let first = loads.first else {
            return (0.0, 0.0)
        }
        var atl = first
        var ctl = first
        for load in loads.dropFirst() {
            atl = alphaATL * load + (1.0 - alphaATL) * atl
            ctl = alphaCTL * load + (1.0 - alphaCTL) * ctl
        }
        return (atl, ctl)
    }

    private static func clamp(_ value: Double, min minVal: Double, max maxVal: Double) -> Double {
        Swift.min(maxVal, Swift.max(minVal, value))
    }
}
