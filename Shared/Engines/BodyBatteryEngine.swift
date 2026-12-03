import Foundation

/// Motor fisiológico unificado da Bateria Corporal v2 (Fases 1, 2 e 3).
/// Escala estrita `5...100` (piso `5`, teto `100`), 100% puro (`Foundation` apenas) e determinístico.
struct BodyBatteryEngine: Sendable {
    static let minLevel: Double = 5.0
    static let maxLevel: Double = 100.0
    static let defaultStartLevel: Int = 50
    static let calibrationRequiredNights: Int = 14

    static let basalAwakeDrainPer5Min: Double = -0.20
    static let deepRestReducedDrainPer5Min: Double = -0.05
    static let deepRestMicroRechargePer5Min: Double = 0.10
    static let deepRestConsecutiveBlocksRequired: Int = 4
    static let maxDaytimeRestChargePerBlock: Double = 0.10

    /// Função pura de TRIMP de Banister para um bloco de `minutes` minutos (padrão 5.0 min).
    static func banisterTRIMP(
        heartRateBpm: Double,
        restingHeartRateBpm: Double,
        maxHeartRateBpm: Int,
        biologicalSex: BiologicalSexOption,
        minutes: Double = 5.0
    ) -> Double {
        guard heartRateBpm.isFinite, restingHeartRateBpm.isFinite, minutes > 0 else {
            return 0.0
        }
        let denominator = max(Double(maxHeartRateBpm) - restingHeartRateBpm, 20.0)
        let hrr = clamp((heartRateBpm - restingHeartRateBpm) / denominator, min: 0.0, max: 1.0)
        guard hrr > 0 else { return 0.0 }

        let trimp: Double
        switch biologicalSex {
        case .female:
            trimp = minutes * hrr * 0.86 * exp(1.67 * hrr)
        case .male, .unspecified:
            trimp = minutes * hrr * 0.64 * exp(1.92 * hrr)
        }
        return trimp.isFinite ? max(0.0, trimp) : 0.0
    }

    static func compute(
        rawMetrics: RawDayMetrics,
        baselines: BaselineReport,
        sleepScore: SleepScoreResult,
        fatigue: FatigueResult,
        stress: StressDayResult,
        previousDayEndingLevel: Int?,
        allowAwakeMicroRecharge: Bool = false,
        userGoalsMaxHeartRateBpm: Int? = nil,
        calendar: Calendar = .current
    ) -> BodyBatteryResult {
        let bateriaAoDormir = clamp(Double(previousDayEndingLevel ?? defaultStartLevel), min: minLevel, max: maxLevel)
        let night = resolveNightRecovery(from: rawMetrics)
        let rec = baselines.recoveryBaselines

        // MARK: - FASE 1: Recuperação Noturna (Fator Q e Taxa de Carga)

        // Escolha estritamente isolada da fonte de VFC:
        // RMSSD só compara contra baseline de RMSSD; SDNN só compara contra baseline de SDNN.
        let zHRV: Double
        let hrvSourceUsed: String?
        let isCalibrating: Bool
        let calibrationValidNights: Int

        if let nightLnRMSSD = night.nightLnRMSSD,
           nightLnRMSSD.isFinite,
           rec.rmssdValidDays >= calibrationRequiredNights,
           let mean60 = rec.rmssd60Mean,
           let std60 = rec.rmssd60StdDev {
            let hrv7 = rec.rmssd7Mean ?? nightLnRMSSD
            let hrvMix = 0.5 * nightLnRMSSD + 0.5 * hrv7
            zHRV = clamp((hrvMix - mean60) / max(std60, 0.01), min: -2.0, max: 2.0)
            hrvSourceUsed = "VFC (RMSSD)"
            isCalibrating = false
            calibrationValidNights = rec.rmssdValidDays
        } else if let nightLnSDNN = night.nightLnSDNN,
                  nightLnSDNN.isFinite,
                  rec.sdnnValidDays >= calibrationRequiredNights,
                  let mean60 = rec.sdnn60Mean,
                  let std60 = rec.sdnn60StdDev {
            let hrv7 = rec.sdnn7Mean ?? nightLnSDNN
            let hrvMix = 0.5 * nightLnSDNN + 0.5 * hrv7
            zHRV = clamp((hrvMix - mean60) / max(std60, 0.01), min: -2.0, max: 2.0)
            hrvSourceUsed = "VFC (SDNN)"
            isCalibrating = false
            calibrationValidNights = rec.sdnnValidDays
        } else {
            zHRV = 0.0
            let bestValid = max(rec.rmssdValidDays, rec.sdnnValidDays)
            calibrationValidNights = bestValid
            isCalibrating = bestValid < calibrationRequiredNights
            if night.nightLnRMSSD != nil {
                hrvSourceUsed = "VFC (RMSSD)"
            } else if night.nightLnSDNN != nil {
                hrvSourceUsed = "VFC (SDNN)"
            } else {
                hrvSourceUsed = nil
            }
        }

        let zRHR: Double
        if let rhrNight = night.nightLowest30mHRBpm,
           rhrNight.isFinite,
           rec.rhrValidDays >= calibrationRequiredNights,
           let meanRHR60 = rec.rhr60Mean,
           let stdRHR60 = rec.rhr60StdDev {
            zRHR = clamp((meanRHR60 - rhrNight) / max(stdRHR60, 0.5), min: -2.0, max: 2.0)
        } else {
            zRHR = 0.0
        }

        func mapZ(_ z: Double) -> Double {
            clamp((z + 2.0) / 4.0, min: 0.0, max: 1.0)
        }

        let sleepTargetHours = max(Double(sleepScore.targetSleepMinutes) / 60.0, 6.0)
        let hoursSlept = max(0.0, night.hoursSlept)
        let clampedEfficiency = clamp(night.sleepEfficiency, min: 0.0, max: 1.0)
        let sleepComponentS = 0.7 * min(hoursSlept / sleepTargetHours, 1.0) + 0.3 * clampedEfficiency
        let recoveryFactorQ = 0.45 * mapZ(zHRV) + 0.25 * mapZ(zRHR) + 0.30 * sleepComponentS
        let chargeRatePerHour = 4.0 + 10.0 * recoveryFactorQ
        let totalNightCharge = hoursSlept > 0 ? (hoursSlept * chargeRatePerHour) : 0.0

        // MARK: - Blocos de 5 minutos (reais do HealthKit/Mock ou sintetizados em fallback)

        let orderedBlocks: [FiveMinuteActivityBlock]
        if !rawMetrics.fiveMinuteBlocks.isEmpty {
            orderedBlocks = rawMetrics.fiveMinuteBlocks.sorted { lhs, rhs in
                if lhs.index != rhs.index { return lhs.index < rhs.index }
                return lhs.startDate < rhs.startDate
            }
        } else {
            orderedBlocks = synthesizeFallbackBlocks(
                rawMetrics: rawMetrics,
                stress: stress,
                calendar: calendar
            )
        }

        let daySleepBlocksCount = orderedBlocks.filter(\.isSleep).count
        let daySleepHours = Double(daySleepBlocksCount) * (5.0 / 60.0)

        let preMidnightCharge: Double
        let inDaySleepCharge: Double
        if totalNightCharge > 0 {
            if daySleepBlocksCount == 0 {
                preMidnightCharge = totalNightCharge
                inDaySleepCharge = 0.0
            } else if hoursSlept > daySleepHours + 0.001 {
                let inDayFraction = clamp(daySleepHours / hoursSlept, min: 0.0, max: 1.0)
                inDaySleepCharge = totalNightCharge * inDayFraction
                preMidnightCharge = totalNightCharge * (1.0 - inDayFraction)
            } else {
                preMidnightCharge = 0.0
                inDaySleepCharge = totalNightCharge
            }
        } else {
            preMidnightCharge = 0.0
            inDaySleepCharge = 0.0
        }

        let chargePerDaySleepBlock = daySleepBlocksCount > 0
            ? (inDaySleepCharge / Double(daySleepBlocksCount))
            : 0.0

        // Aplica porção de sono pré-00h no nível de início do dia até o teto 100 (sem salto no meio do dia)
        let levelAtMidnight = clamp(bateriaAoDormir + preMidnightCharge, min: minLevel, max: maxLevel)
        let appliedPreMidnightCharge = max(0.0, levelAtMidnight - bateriaAoDormir)
        let startLevel = clampInt(Int(levelAtMidnight.rounded()), min: Int(minLevel), max: Int(maxLevel))

        // MARK: - FASE 2: Simulação Sequencial Bloco a Bloco (5 minutos + TRIMP de Banister)

        let rhrBase = rec.rhr60Mean
            ?? night.nightLowest30mHRBpm
            ?? rawMetrics.restingHeartRateBpm
            ?? 60.0
        let hrMax = rawMetrics.biometricProfile.effectiveMaxHeartRate(
            userGoalsMaxHeartRateBpm: userGoalsMaxHeartRateBpm
        )
        let biologicalSex = rawMetrics.biometricProfile.biologicalSex

        var runningLevel = levelAtMidnight
        var effectiveChargedTotal = appliedPreMidnightCharge
        var effectiveDrainedTotal = 0.0
        var consecutiveRestBlocks = 0
        var totalDailyTRIMP = 0.0
        var stressBlocksCount = 0

        var timeline: [BatteryPoint] = []
        timeline.reserveCapacity(orderedBlocks.count)

        for block in orderedBlocks {
            let delta: Double

            if block.isSleep {
                consecutiveRestBlocks = 0
                delta = chargePerDaySleepBlock
            } else if block.isWorkout || block.steps > 300 {
                // 1. Atividade (treino ou caminhada intensa > 300 passos/5m)
                consecutiveRestBlocks = 0
                if let hr = block.avgHeartRateBpm, hr.isFinite, hr > 0 {
                    let trimpBlock = banisterTRIMP(
                        heartRateBpm: hr,
                        restingHeartRateBpm: rhrBase,
                        maxHeartRateBpm: hrMax,
                        biologicalSex: biologicalSex,
                        minutes: 5.0
                    )
                    totalDailyTRIMP += trimpBlock
                    // Garante que caminhada/treino nunca drene menos que o basal -0.20
                    delta = min(basalAwakeDrainPer5Min, -0.22 * trimpBlock)
                } else {
                    // Fallback seguro sem amostra de FC (jamais zera drenagem)
                    delta = -min(1.5, 0.35 + Double(block.steps) * 0.0012)
                }
            } else if let hr = block.avgHeartRateBpm,
                      hr.isFinite,
                      hr > rhrBase + 20.0,
                      block.steps < 50 {
                // 2. Estresse fisiológico parado: somado AO basal (-0.20)
                consecutiveRestBlocks = 0
                stressBlocksCount += 1
                delta = basalAwakeDrainPer5Min - 0.05 * (hr - rhrBase - 20.0)
            } else if let hr = block.avgHeartRateBpm,
                      hr.isFinite,
                      hr <= rhrBase + 8.0,
                      block.steps < 20 {
                // 3. Repouso profundo sustentado (>= 4 blocos = 20 minutos consecutivos)
                consecutiveRestBlocks += 1
                if consecutiveRestBlocks >= deepRestConsecutiveBlocksRequired {
                    delta = allowAwakeMicroRecharge
                        ? deepRestMicroRechargePer5Min
                        : deepRestReducedDrainPer5Min
                } else {
                    delta = basalAwakeDrainPer5Min
                }
            } else {
                // 4. Custo basal acordado OU ausência de FC (relógio fora do pulso)
                consecutiveRestBlocks = 0
                delta = basalAwakeDrainPer5Min
            }

            let previousLevel = runningLevel
            let nextLevel = clamp(previousLevel + delta, min: minLevel, max: maxLevel)
            let appliedDelta = nextLevel - previousLevel

            if appliedDelta > 0 {
                effectiveChargedTotal += appliedDelta
            } else if appliedDelta < 0 {
                effectiveDrainedTotal += -appliedDelta
            }

            runningLevel = nextLevel

            timeline.append(
                BatteryPoint(
                    id: block.index,
                    timestamp: block.startDate,
                    level: clampInt(Int(runningLevel.rounded()), min: Int(minLevel), max: Int(maxLevel)),
                    delta: appliedDelta
                )
            )
        }

        // Fonte única de verdade: `left` é EXATAMENTE o nível do último bloco da timeline (5...100)
        let finalLeft = timeline.last?.level
            ?? clampInt(Int(runningLevel.rounded()), min: Int(minLevel), max: Int(maxLevel))
        let totalCharged = Int(effectiveChargedTotal.rounded())
        let totalDrained = Int(effectiveDrainedTotal.rounded())
        let stressMinutes = stressBlocksCount * 5

        let startSource = previousDayEndingLevel != nil ? "cache de ontem" : "padrão inicial"
        let hrvLabel = hrvSourceUsed ?? "Sem VFC no sono"
        let hrvValueText: String = {
            if isCalibrating {
                return String(format: "%+.2f (Calibrando %d/%d noites • %@)", zHRV, calibrationValidNights, calibrationRequiredNights, hrvLabel)
            }
            if hrvSourceUsed == nil {
                return "0,00 (Sem leitura no sono)"
            }
            return String(format: "%+.2f (%@)", zHRV, hrvLabel)
        }()

        let rhrValueText: String = {
            if let rhrNight = night.nightLowest30mHRBpm {
                if let rhr60 = rec.rhr60Mean {
                    return String(format: "%+.2f (%.0f vs %.0f bpm 60d)", zRHR, rhrNight, rhr60)
                }
                return String(format: "%+.2f (%.0f bpm)", zRHR, rhrNight)
            }
            return "0,00 (Sem leitura)"
        }()

        let sleepMinutesTotal = Int((hoursSlept * 60.0).rounded())
        let sleepText = "\(DurationFormatter.formatHoursMinutes(totalMinutes: sleepMinutesTotal)) • efic. \(Int((clampedEfficiency * 100.0).rounded()))%"
        let calibrationText = isCalibrating
            ? "Calibrando (\(calibrationValidNights)/\(calibrationRequiredNights) noites)"
            : "Calibrado (\(calibrationValidNights) noites)"

        let inputs: [MetricInputItem] = [
            MetricInputItem(label: "Bateria ao dormir", value: "\(Int(bateriaAoDormir.rounded()))% (\(startSource))"),
            MetricInputItem(label: "Fator Q (recuperação)", value: "\(Int((recoveryFactorQ * 100.0).rounded()))%"),
            MetricInputItem(label: "zHRV (7d/60d)", value: hrvValueText),
            MetricInputItem(label: "zRHR (sono 30m vs 60d)", value: rhrValueText),
            MetricInputItem(label: "Sono (S)", value: sleepText),
            MetricInputItem(label: "Taxa de carga noturna", value: String(format: "+%.1f pts/h", chargeRatePerHour)),
            MetricInputItem(label: "TRIMP diário (Banister)", value: String(format: "%.1f (FC máx %d)", totalDailyTRIMP, hrMax)),
            MetricInputItem(label: "Tempo em estresse parado", value: DurationFormatter.formatHoursMinutes(totalMinutes: stressMinutes)),
            MetricInputItem(label: "Calibração da Bateria", value: calibrationText),
            MetricInputItem(label: "Repouso acordado", value: allowAwakeMicroRecharge ? "Micro-recarga (+1,2 pt/h)" : "Apenas desacelera queda"),
            MetricInputItem(label: "Saldo final (5–100)", value: "\(finalLeft)%")
        ]

        return BodyBatteryResult(
            startLevel: startLevel,
            charged: totalCharged,
            drained: totalDrained,
            left: finalLeft,
            timeline: timeline,
            inputsBreakdown: inputs,
            recoveryFactorQ: recoveryFactorQ,
            zHRV: zHRV,
            zRHR: zRHR,
            hrvSourceUsed: hrvSourceUsed,
            chargeRatePerHour: chargeRatePerHour,
            dailyTRIMP: totalDailyTRIMP,
            stressMinutes: stressMinutes,
            calibrationValidNights: calibrationValidNights,
            calibrationTargetNights: calibrationRequiredNights,
            isCalibrating: isCalibrating,
            allowAwakeMicroRecharge: allowAwakeMicroRecharge
        )
    }

    // MARK: - Helpers

    private static func resolveNightRecovery(from rawMetrics: RawDayMetrics) -> NightRecoveryMetrics {
        if let explicit = rawMetrics.nightRecovery {
            return explicit
        }

        let sleep = rawMetrics.sleepSummary
        let hoursSlept = Double(sleep.totalAsleepMinutes) / 60.0
        let efficiency = NightRecoveryMetrics.computeSleepEfficiency(
            asleepMinutes: sleep.totalAsleepMinutes,
            awakeMinutes: sleep.awakeMinutes
        )
        let sdnn = NightRecoveryMetrics.computeNightSDNN(
            hrvSamples: rawMetrics.hrvSamples,
            sleepStart: sleep.bedtimeStart,
            sleepEnd: sleep.wakeTimeEnd
        )
        let lowest30mHR = NightRecoveryMetrics.computeLowest30MinHR(
            samples: rawMetrics.heartRateSamples,
            sleepStart: sleep.bedtimeStart,
            sleepEnd: sleep.wakeTimeEnd,
            fallbackRestingHR: rawMetrics.sleepHeartRateAvgBpm ?? rawMetrics.restingHeartRateBpm
        )

        return NightRecoveryMetrics(
            nightLnSDNN: sdnn.lnMedian,
            nightSDNNMedianMs: sdnn.medianMs,
            nightLnRMSSD: nil,
            nightRMSSDMs: nil,
            nightLowest30mHRBpm: lowest30mHR,
            hoursSlept: hoursSlept,
            sleepEfficiency: efficiency
        )
    }

    /// Fallback determinístico quando um fixture ou dia legado não forneceu `fiveMinuteBlocks`.
    private static func synthesizeFallbackBlocks(
        rawMetrics: RawDayMetrics,
        stress: StressDayResult,
        calendar: Calendar
    ) -> [FiveMinuteActivityBlock] {
        let hasAnyActivityOrSleep = rawMetrics.sleepSummary.totalAsleepMinutes > 0
            || !rawMetrics.heartRateSamples.isEmpty
            || !rawMetrics.workouts.isEmpty
            || (rawMetrics.steps ?? 0) > 0
            || !stress.blocks.isEmpty

        guard hasAnyActivityOrSleep else {
            return []
        }

        let dayStart = calendar.startOfDay(for: rawMetrics.date)
        let blockCount: Int
        if let lastStressEnd = stress.blocks.map(\.endDate).max() {
            let minutes = max(5.0, lastStressEnd.timeIntervalSince(dayStart) / 60.0)
            blockCount = min(288, max(1, Int((minutes / 5.0).rounded())))
        } else {
            blockCount = 288
        }

        let sleepStart = rawMetrics.sleepSummary.bedtimeStart
        let sleepEnd = rawMetrics.sleepSummary.wakeTimeEnd

        var hrSumByBlock: [Int: Double] = [:]
        var hrCountByBlock: [Int: Int] = [:]
        for sample in rawMetrics.heartRateSamples where sample.value.isFinite {
            let idx = Int(floor(sample.date.timeIntervalSince(dayStart) / 300.0))
            guard idx >= 0 && idx < blockCount else { continue }
            hrSumByBlock[idx, default: 0.0] += sample.value
            hrCountByBlock[idx, default: 0] += 1
        }

        var blocks: [FiveMinuteActivityBlock] = []
        blocks.reserveCapacity(blockCount)

        for idx in 0..<blockCount {
            let bStart = dayStart.addingTimeInterval(Double(idx) * 300.0)
            let bEnd = bStart.addingTimeInterval(300.0)

            let isSleep: Bool = {
                guard let s = sleepStart, let e = sleepEnd, rawMetrics.sleepSummary.totalAsleepMinutes > 0 else {
                    return false
                }
                return bStart < e && bEnd > s
            }()

            let matchingWorkout = rawMetrics.workouts.first { $0.startDate < bEnd && $0.endDate > bStart }
            let isWorkout = matchingWorkout != nil

            let avgHR: Double? = {
                if let count = hrCountByBlock[idx], count > 0, let sum = hrSumByBlock[idx] {
                    return sum / Double(count)
                }
                if let workoutHR = matchingWorkout?.avgHeartRateBpm {
                    return workoutHR
                }
                return nil
            }()

            blocks.append(
                FiveMinuteActivityBlock(
                    index: idx,
                    startDate: bStart,
                    endDate: bEnd,
                    avgHeartRateBpm: avgHR,
                    steps: 0,
                    isSleep: isSleep,
                    isWorkout: isWorkout
                )
            )
        }

        return blocks
    }

    private static func clamp(_ value: Double, min minVal: Double, max maxVal: Double) -> Double {
        guard value.isFinite else { return minVal }
        return Swift.min(maxVal, Swift.max(minVal, value))
    }

    private static func clampInt(_ value: Int, min minVal: Int, max maxVal: Int) -> Int {
        Swift.min(maxVal, Swift.max(minVal, value))
    }
}
