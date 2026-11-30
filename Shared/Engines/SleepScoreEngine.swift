import Foundation

struct SleepScoreEngine: Sendable {
    static let defaultTargetSleepMinutes: Int = 480 // 8h 00m

    static func compute(
        rawMetrics: RawDayMetrics,
        baselines: BaselineReport,
        targetSleepMinutes: Int = defaultTargetSleepMinutes
    ) -> SleepScoreResult {
        let sleep = rawMetrics.sleepSummary
        let safeTarget = max(60, targetSleepMinutes)

        guard sleep.totalAsleepMinutes > 0 else {
            return SleepScoreResult(
                score: nil,
                durationScore: nil,
                architectureScore: nil,
                efficiencyScore: nil,
                recoveryScore: nil,
                targetSleepMinutes: safeTarget,
                totalAsleepMinutes: 0,
                statusLabel: "Sem dados de sono",
                inputsBreakdown: [
                    MetricInputItem(label: "Sono registrado", value: "0h 00m (sem registros na janela)"),
                    MetricInputItem(label: "Meta configurada", value: RawSleepSummary.formatDuration(minutes: safeTarget))
                ]
            )
        }

        // 1. Duração total (peso 45%)
        let durationRatio = Double(sleep.totalAsleepMinutes) / Double(safeTarget)
        let durationRaw: Double
        if durationRatio <= 1.0 {
            durationRaw = clamp(durationRatio * 100.0, min: 0, max: 100)
        } else if durationRatio <= 1.15 {
            durationRaw = 100.0
        } else {
            durationRaw = clamp(100.0 - (durationRatio - 1.15) * 80.0, min: 70, max: 100)
        }

        // 2. Arquitetura de estágios REM + Profundo (peso 25%, redistribuído se só Unspecified)
        let restorativeMinutes = sleep.remMinutes + sleep.deepMinutes
        let hasStageBreakdown = restorativeMinutes > 0 || sleep.coreMinutes > 0
        let architectureRaw: Double?
        let restorativePct: Double?
        if hasStageBreakdown {
            let prop = Double(restorativeMinutes) / Double(sleep.totalAsleepMinutes)
            restorativePct = prop * 100.0
            if prop >= 0.35 && prop <= 0.45 {
                architectureRaw = 100.0
            } else if prop < 0.35 {
                architectureRaw = clamp((prop / 0.35) * 100.0, min: 20, max: 100)
            } else {
                architectureRaw = clamp(100.0 - ((prop - 0.45) / 0.30) * 35.0, min: 65, max: 100)
            }
        } else {
            architectureRaw = nil
            restorativePct = nil
        }

        // 3. Eficiência / fragmentação (peso 15%)
        let windowTotal = max(1, sleep.totalAsleepMinutes + sleep.awakeMinutes)
        let efficiency = Double(sleep.totalAsleepMinutes) / Double(windowTotal)
        let efficiencyRaw: Double
        if efficiency >= 0.92 {
            efficiencyRaw = 100.0
        } else {
            efficiencyRaw = clamp(((efficiency - 0.65) / 0.27) * 100.0, min: 0, max: 100)
        }

        // 4. Recuperação fisiológica noturna (peso 15%, redistribuído se faltarem sinais)
        var recoveryComponents: [Double] = []
        let sleepHRBaseline = baselines.sleepHeartRateBpm.mean
            ?? baselines.restingHeartRateBpm.mean
            ?? 58.0
        if let sleepHR = rawMetrics.sleepHeartRateAvgBpm ?? rawMetrics.restingHeartRateBpm {
            let delta = sleepHRBaseline - sleepHR
            let hrRec = clamp(75.0 + delta * 5.0, min: 20, max: 100)
            recoveryComponents.append(hrRec)
        }

        let hrvBaseline = baselines.hrvSdnnMs.mean ?? 55.0
        if let hrv = rawMetrics.hrvAverageMs {
            let ratio = hrv / max(15.0, hrvBaseline)
            let hrvRec = clamp(75.0 + (ratio - 1.0) * 60.0, min: 20, max: 100)
            recoveryComponents.append(hrvRec)
        }

        let recoveryRaw: Double? = recoveryComponents.isEmpty
            ? nil
            : recoveryComponents.reduce(0, +) / Double(recoveryComponents.count)

        // Combinação ponderada com redistribuição proporcional dos pesos ausentes
        var weightedSum = 0.0
        var activeWeight = 0.0

        weightedSum += durationRaw * 0.45
        activeWeight += 0.45

        if let arch = architectureRaw {
            weightedSum += arch * 0.25
            activeWeight += 0.25
        }

        weightedSum += efficiencyRaw * 0.15
        activeWeight += 0.15

        if let rec = recoveryRaw {
            weightedSum += rec * 0.15
            activeWeight += 0.15
        }

        let finalScore = Int(clamp(weightedSum / max(0.001, activeWeight), min: 0, max: 100).rounded())

        let statusLabel: String
        if finalScore >= 85 {
            statusLabel = "Excelente"
        } else if finalScore >= 70 {
            statusLabel = "Bom"
        } else if finalScore >= 50 {
            statusLabel = "Regular"
        } else {
            statusLabel = "Baixo"
        }

        var inputs: [MetricInputItem] = [
            MetricInputItem(
                label: "Sono total / Meta",
                value: "\(RawSleepSummary.formatDuration(minutes: sleep.totalAsleepMinutes)) / \(RawSleepSummary.formatDuration(minutes: safeTarget))"
            ),
            MetricInputItem(
                label: "REM + Profundo",
                value: restorativePct.map {
                    "\(RawSleepSummary.formatDuration(minutes: restorativeMinutes)) (\(Int($0.rounded()))%)"
                } ?? "Sem estágios detalhados"
            ),
            MetricInputItem(
                label: "Eficiência (acordado)",
                value: "\(Int((efficiency * 100.0).rounded()))% (\(RawSleepSummary.formatDuration(minutes: sleep.awakeMinutes)) acordado)"
            ),
            MetricInputItem(
                label: "Fonte do sono",
                value: sleep.selectedSourceDescription
            )
        ]

        if let sleepHR = rawMetrics.sleepHeartRateAvgBpm ?? rawMetrics.restingHeartRateBpm {
            inputs.append(
                MetricInputItem(
                    label: "FC noturna / baseline",
                    value: String(format: "%.0f / %.0f bpm", sleepHR, sleepHRBaseline)
                )
            )
        }
        if let hrv = rawMetrics.hrvAverageMs {
            inputs.append(
                MetricInputItem(
                    label: "VFC (SDNN) / baseline",
                    value: String(format: "%.1f / %.1f ms", hrv, hrvBaseline)
                )
            )
        }

        return SleepScoreResult(
            score: finalScore,
            durationScore: Int(durationRaw.rounded()),
            architectureScore: architectureRaw.map { Int($0.rounded()) },
            efficiencyScore: Int(efficiencyRaw.rounded()),
            recoveryScore: recoveryRaw.map { Int($0.rounded()) },
            targetSleepMinutes: safeTarget,
            totalAsleepMinutes: sleep.totalAsleepMinutes,
            statusLabel: statusLabel,
            inputsBreakdown: inputs
        )
    }

    private static func clamp(_ value: Double, min minVal: Double, max maxVal: Double) -> Double {
        Swift.min(maxVal, Swift.max(minVal, value))
    }
}
