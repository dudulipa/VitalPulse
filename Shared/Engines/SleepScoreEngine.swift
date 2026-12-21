import Foundation

/// Motor de Sleep Score (0–100) calibrado com 5 pilares (Motores v3):
/// 1. Duração vs. Meta (`35%`)
/// 2. Eficiência real do Apple Watch (`15%`, estritamente `asleep / (asleep + awake)`, NUNCA `inBed`)
/// 3. Arquitetura de estágios (`15%`, alvo `REM + Profundo` ajustado para `30%–45%`)
/// 4. Índice de Recuperação — `Recovery Index` (`20%`, horas de sono restantes após o mínimo da FC noturna)
/// 5. Regularidade Circadiana (`15%`, desvio do horário de dormir vs. mediana dos últimos 14 dias)
struct SleepScoreEngine: Sendable {
    static let defaultTargetSleepMinutes: Int = 480 // 8h 00m
    static let weightDuration: Double = 0.35
    static let weightEfficiency: Double = 0.15
    static let weightArchitecture: Double = 0.15
    static let weightRecoveryIndex: Double = 0.20
    static let weightRegularity: Double = 0.15
    static let minimumRegularityHistoryNights: Int = 4

    static func compute(
        rawMetrics: RawDayMetrics,
        baselines: BaselineReport,
        targetSleepMinutes: Int = defaultTargetSleepMinutes,
        history: [DailyBaselineSample] = [],
        calendar: Calendar = .current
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
                ],
                regularityScore: nil
            )
        }

        // 1. Duração vs. Meta (35%)
        let durationRatio = Double(sleep.totalAsleepMinutes) / Double(safeTarget)
        let durationRaw: Double
        if durationRatio <= 1.0 {
            durationRaw = clamp(durationRatio * 100.0, min: 0.0, max: 100.0)
        } else if durationRatio <= 1.15 {
            durationRaw = 100.0
        } else {
            durationRaw = clamp(100.0 - (durationRatio - 1.15) * 80.0, min: 70.0, max: 100.0)
        }

        let restorativeMinutes = sleep.remMinutes + sleep.deepMinutes
        let stagedMinutes = restorativeMinutes + sleep.coreMinutes
        let hasStageBreakdown = stagedMinutes > 0 && stagedMinutes * 2 >= sleep.totalAsleepMinutes

        // 2. Eficiência real do Apple Watch (15% — NUNCA usa `inBed`). Quem grava estágios também grava os despertares:
        // zero minuto acordado é uma noite inteira. Sem estágios não há como saber, e o peso vai para os outros pilares.
        let efficiency: Double? = sleep.awakeMinutes > 0 || hasStageBreakdown
            ? Double(sleep.totalAsleepMinutes) / Double(sleep.totalAsleepMinutes + sleep.awakeMinutes)
            : nil
        let efficiencyRaw = efficiency.map { clamp((($0 - 0.65) / 0.27) * 100.0, min: 0.0, max: 100.0) }

        // 3. Arquitetura de estágios (15% — faixa-alvo 30%–45% compensando subestimação de Deep no pulso).
        // Proporção sobre os minutos ESTAGIADOS: trechos "não especificados" (iPhone/relógio sem estágios)
        // não diluem REM + Profundo; com menos da metade da noite estagiada o pilar é redistribuído.
        let architectureRaw: Double?
        let restorativePct: Double?
        if hasStageBreakdown {
            let prop = Double(restorativeMinutes) / Double(stagedMinutes)
            restorativePct = prop * 100.0
            if prop >= 0.30 && prop <= 0.45 {
                architectureRaw = 100.0
            } else if prop < 0.30 {
                architectureRaw = clamp((prop / 0.30) * 100.0, min: 20.0, max: 100.0)
            } else {
                architectureRaw = clamp(100.0 - ((prop - 0.45) / 0.30) * 35.0, min: 65.0, max: 100.0)
            }
        } else {
            architectureRaw = nil
            restorativePct = nil
        }

        // 4. Índice de Recuperação — Recovery Index (20%)
        // Calcula quantas horas de sono restaram após o instante de mínimo da FC noturna.
        let minHRPoint: (time: Date, bpm: Double)? = {
            if let t = rawMetrics.nightRecovery?.minSleepHRTime,
               let bpm = rawMetrics.nightRecovery?.minSleepHRBpm {
                return (t, bpm)
            }
            return NightRecoveryMetrics.computeMinSleepHRPoint(
                samples: rawMetrics.heartRateSamples,
                sleepStart: sleep.bedtimeStart,
                sleepEnd: sleep.wakeTimeEnd
            )
        }()

        let hoursAfterMinHR: Double?
        let recoveryRaw: Double?
        if let minPt = minHRPoint, let wakeEnd = sleep.wakeTimeEnd, wakeEnd >= minPt.time {
            let remainingHours = max(0.0, wakeEnd.timeIntervalSince(minPt.time) / 3600.0)
            hoursAfterMinHR = remainingHours
            if remainingHours >= 6.0 {
                recoveryRaw = 100.0
            } else {
                recoveryRaw = clamp((remainingHours / 6.0) * 100.0, min: 15.0, max: 100.0)
            }
        } else {
            hoursAfterMinHR = nil
            // Fallback transparente quando não há série temporal intra-sono de FC (ex.: dados resumidos)
            var fallbackComponents: [Double] = []
            let sleepHRBaseline = baselines.sleepHeartRateBpm.mean
                ?? baselines.restingHeartRateBpm.mean
                ?? 58.0
            if let sleepHR = rawMetrics.sleepHeartRateAvgBpm ?? rawMetrics.restingHeartRateBpm {
                let delta = sleepHRBaseline - sleepHR
                fallbackComponents.append(clamp(75.0 + delta * 5.0, min: 20.0, max: 100.0))
            }
            let hrvBaseline = baselines.hrvSdnnMs.mean ?? 55.0
            if let hrv = rawMetrics.hrvAverageMs {
                let ratio = hrv / max(15.0, hrvBaseline)
                fallbackComponents.append(clamp(75.0 + (ratio - 1.0) * 60.0, min: 20.0, max: 100.0))
            }
            recoveryRaw = fallbackComponents.isEmpty
                ? nil
                : (fallbackComponents.reduce(0.0, +) / Double(fallbackComponents.count))
        }

        // 5. Regularidade Circadiana (15% — desvio absoluto do horário de dormir vs. mediana dos últimos 14 dias)
        let targetDayStart = calendar.startOfDay(for: rawMetrics.date)
        let windowStart = calendar.addingDays(-14, to: targetDayStart)
        let prior14Bedtimes = history
            .filter { $0.date >= windowStart && $0.date < targetDayStart }
            .compactMap(\.bedtimeOffsetMinutes)
            .filter(\.isFinite)

        let medianBedtime14: Double?
        let validBedtimeCount: Int
        if prior14Bedtimes.count >= minimumRegularityHistoryNights {
            medianBedtime14 = NightRecoveryMetrics.median(prior14Bedtimes)
            validBedtimeCount = prior14Bedtimes.count
        } else if baselines.recoveryBaselines.bedtime14dValidNights >= minimumRegularityHistoryNights,
                  let med = baselines.recoveryBaselines.medianBedtimeOffset14dMinutes {
            medianBedtime14 = med
            validBedtimeCount = baselines.recoveryBaselines.bedtime14dValidNights
        } else {
            medianBedtime14 = nil
            validBedtimeCount = max(prior14Bedtimes.count, baselines.recoveryBaselines.bedtime14dValidNights)
        }

        let bedtimeDeviationMinutes: Double?
        let regularityRaw: Double?
        if let bedStart = sleep.bedtimeStart,
           let medianOffset = medianBedtime14,
           validBedtimeCount >= minimumRegularityHistoryNights {
            let todayOffset = NightRecoveryMetrics.bedtimeOffsetMinutesFromMidnight(bedStart, calendar: calendar)
            let deviation = abs(todayOffset - medianOffset)
            bedtimeDeviationMinutes = deviation
            if deviation <= 30.0 {
                regularityRaw = 100.0
            } else if deviation <= 90.0 {
                regularityRaw = clamp(100.0 - ((deviation - 30.0) / 60.0) * 40.0, min: 60.0, max: 100.0)
            } else {
                regularityRaw = clamp(60.0 - ((deviation - 90.0) / 90.0) * 45.0, min: 15.0, max: 60.0)
            }
        } else {
            bedtimeDeviationMinutes = nil
            regularityRaw = nil
        }

        // Combinação ponderada com redistribuição proporcional automática dos pilares indisponíveis
        var weightedSum = 0.0
        var activeWeight = 0.0

        weightedSum += durationRaw * weightDuration
        activeWeight += weightDuration

        if let eff = efficiencyRaw {
            weightedSum += eff * weightEfficiency
            activeWeight += weightEfficiency
        }

        if let arch = architectureRaw {
            weightedSum += arch * weightArchitecture
            activeWeight += weightArchitecture
        }

        if let rec = recoveryRaw {
            weightedSum += rec * weightRecoveryIndex
            activeWeight += weightRecoveryIndex
        }

        if let reg = regularityRaw {
            weightedSum += reg * weightRegularity
            activeWeight += weightRegularity
        }

        let finalScore = Int(clamp(weightedSum / max(0.001, activeWeight), min: 0.0, max: 100.0).rounded())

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
                label: "Sono total / Meta (35%)",
                value: "\(RawSleepSummary.formatDuration(minutes: sleep.totalAsleepMinutes)) / \(RawSleepSummary.formatDuration(minutes: safeTarget))"
            ),
            MetricInputItem(
                label: "Eficiência Watch (15%)",
                value: efficiency.map {
                    "\(Int(($0 * 100.0).rounded()))% (\(RawSleepSummary.formatDuration(minutes: sleep.awakeMinutes)) acordado)"
                } ?? "Sem registro de despertares (redistribuído)"
            ),
            MetricInputItem(
                label: "REM + Profundo (15%)",
                value: restorativePct.map {
                    "\(RawSleepSummary.formatDuration(minutes: restorativeMinutes)) (\(Int($0.rounded()))% • alvo 30–45%)"
                } ?? "Sem estágios detalhados (redistribuído)"
            )
        ]

        if let minPt = minHRPoint, let remHours = hoursAfterMinHR {
            let remMinutes = Int((remHours * 60.0).rounded())
            inputs.append(
                MetricInputItem(
                    label: "Índice de Recuperação (20%)",
                    value: "Mín. \(Int(minPt.bpm.rounded())) bpm às \(formatClock(minPt.time, calendar: calendar)) • \(DurationFormatter.formatHoursMinutes(totalMinutes: remMinutes)) restantes"
                )
            )
        } else if let rec = recoveryRaw {
            inputs.append(
                MetricInputItem(
                    label: "Recuperação noturna (20%)",
                    value: "\(Int(rec.rounded()))/100 (via FC/VFC resumidas)"
                )
            )
        }

        if let dev = bedtimeDeviationMinutes, let reg = regularityRaw {
            let devMins = Int(dev.rounded())
            inputs.append(
                MetricInputItem(
                    label: "Regularidade Circadiana (15%)",
                    value: "\(Int(reg.rounded()))/100 (desvio \(DurationFormatter.formatHoursMinutes(totalMinutes: devMins)) vs. 14d)"
                )
            )
        } else {
            inputs.append(
                MetricInputItem(
                    label: "Regularidade Circadiana (15%)",
                    value: "Aguardando 4 noites (\(validBedtimeCount)/4 • peso redistribuído)"
                )
            )
        }

        inputs.append(
            MetricInputItem(
                label: "Fonte do sono",
                value: sleep.selectedSourceDescription
            )
        )

        return SleepScoreResult(
            score: finalScore,
            durationScore: Int(durationRaw.rounded()),
            architectureScore: architectureRaw.map { Int($0.rounded()) },
            efficiencyScore: efficiencyRaw.map { Int($0.rounded()) },
            recoveryScore: recoveryRaw.map { Int($0.rounded()) },
            targetSleepMinutes: safeTarget,
            totalAsleepMinutes: sleep.totalAsleepMinutes,
            statusLabel: statusLabel,
            inputsBreakdown: inputs,
            regularityScore: regularityRaw.map { Int($0.rounded()) },
            minSleepHRTime: minHRPoint?.time,
            minSleepHRBpm: minHRPoint?.bpm,
            hoursAfterMinHR: hoursAfterMinHR,
            bedtimeDeviationMinutes: bedtimeDeviationMinutes,
            medianBedtimeOffsetMinutes: medianBedtime14
        )
    }

    private static func formatClock(_ date: Date, calendar: Calendar) -> String {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", comps.hour ?? 0, comps.minute ?? 0)
    }

    private static func clamp(_ value: Double, min minVal: Double, max maxVal: Double) -> Double {
        guard value.isFinite else { return minVal }
        return Swift.min(maxVal, Swift.max(minVal, value))
    }
}
