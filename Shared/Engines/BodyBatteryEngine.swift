import Foundation

/// Motor fisiológico híbrido Stock-and-Flow da Bateria Corporal v3 (Camada 4B + Saída Explicável).
///
/// Integração sequencial em blocos de 5 minutos (`dt = 1/12 h`) na escala estrita `[5, 100]`,
/// 100% puro (`Foundation` apenas), determinístico e somente leitura do HealthKit.
struct BodyBatteryEngine: Sendable {
    static let minLevel: Double = 5.0
    static let maxLevel: Double = 100.0
    static let defaultStartLevel: Int = 50
    /// 7 noites de VFC no sono bastam para o baseline individual (Bayes com prior Lifelines).
    static let calibrationRequiredNights: Int = 7
    static let dtHours: Double = 1.0 / 12.0 // 5 minutos = 1/12 hora

    // Confiança do sinal: cobertura horária de FC no tempo DECORRIDO do dia (Apple Watch real:
    // FC de fundo a cada ~3–10 min, 4–15 VFC/dia e pausa de 45–90 min para carregar).
    static let highConfidenceHourlyCoverage: Double = 0.75
    static let lowConfidenceHourlyCoverage: Double = 0.40

    // Constantes calibradas do modelo Stock-and-Flow
    static let kBasal: Double = 1.6      // pts/h (custo basal acordado)
    static let kStress: Double = 7.5     // pts/h (penalização convexa de stress)
    static let kExercise: Double = 0.28  // pts/u.a. (fallback por passos e componente neuromuscular)
    /// Custo cardiovascular do exercício na Bateria = 0,42 pt/min × %FCR (linear, escalado por CTL 28d).
    /// O TRIMP de Banister (exponencial) segue medindo CARGA (ATL/CTL/Esforço), mas como gasto de energia
    /// cobrava −49 em 60 min de Z4–Z5; linear em %FCR dá ~−24 nesse treino e ~−5 em 30 min de caminhada Z1.
    static let kExerciseHRRPerMinute: Double = 0.42
    static let kSleep: Double = 12.5     // pts/h (taxa base de recarga no sono)
    static let kRest: Double = 3.5       // pts/h (micro-recarga opcional em repouso profundo acordado)

    static let deepRestConsecutiveBlocksRequired: Int = 4 // >= 20 min consecutivos
    static let deepRestStressCeiling: Double = 25.0
    static let sleepSympatheticStressThreshold: Double = 35.0
    static let napMultiplier: Double = 0.65
    static let napMinBlocks: Int = 3     // 15 min
    static let napMaxBlocks: Int = 36    // 3 h
    static let daytimeShortGapMaxBlocks: Int = 24 // 2 h

    /// Função pura de TRIMP exponencial de Banister para um bloco de `minutes` minutos (padrão `5.0 min`).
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

    /// Fator de condicionamento aeróbio escalando `k_ex` inversamente pela carga crônica `CTL 28d`.
    static func fitnessScale(forCTL28 ctl28: Double) -> Double {
        guard ctl28.isFinite else { return 1.0 }
        return clamp(1.0 - (ctl28 - 40.0) * 0.004, min: 0.78, max: 1.18)
    }

    /// Multiplicador autonômico `M_ANS` em `[0.25, 1.35]`.
    ///
    /// **Convenção de sinal explícita:**
    /// - `zHRV > 0`: VFC acima da média pessoal (favorece recuperação).
    /// - `zRHR > 0`: FC noturna *abaixo* da média pessoal (`(mu_RHR - rhrNoite) / sigma_RHR`, favorece recuperação).
    ///   (Equivalente a `-0.18 * zRHR_elevacao` onde `zRHR_elevacao = (rhrNoite - mu_RHR) / sigma_RHR`.)
    /// - Se `probableParasympatheticSaturation == true`, a penalização negativa de `zHRV` é anulada (`effectiveZHRV = max(0, zHRV)`).
    static func autonomicMultiplier(
        zHRV: Double,
        zRHR: Double,
        probableParasympatheticSaturation: Bool
    ) -> Double {
        let effectiveZHRV = probableParasympatheticSaturation ? max(0.0, zHRV) : zHRV
        return clamp(1.0 + 0.22 * effectiveZHRV + 0.18 * zRHR, min: 0.25, max: 1.35)
    }

    /// Saturação suave na recarga (`B_tilde = (B - 5) / 95`), abrandando suavemente acima de ~85 pts.
    static func saturationCharge(forLevel level: Double) -> Double {
        let bTilde = clamp((level - minLevel) / (maxLevel - minLevel), min: 0.0, max: 1.0)
        let inner = max(0.0, 1.0 - pow(bTilde, 2.2))
        return clamp(1.15 * pow(inner, 0.55), min: 0.0, max: 1.0)
    }

    /// Saturação suave na descarga, evitando colisões bruscas no piso `5`.
    static func saturationDrain(forLevel level: Double) -> Double {
        let bTilde = clamp((level - minLevel) / (maxLevel - minLevel), min: 0.0, max: 1.0)
        return bTilde < 0.15 ? pow(max(0.0, bTilde) / 0.15, 0.5) : 1.0
    }

    /// Modulação circadiana `C(t) = 1.0 + 0.15 * sin(2π * (hoursSinceWake - 2) / 24)` ancorada ao horário habitual de acordar.
    static func circadianFactor(
        at date: Date,
        habitualWakeHourLocal: Double,
        calendar: Calendar = .current
    ) -> Double {
        let hour = NightRecoveryMetrics.localHourDecimal(date, calendar: calendar)
        var hoursSinceWake = (hour - habitualWakeHourLocal).truncatingRemainder(dividingBy: 24.0)
        if hoursSinceWake < 0 {
            hoursSinceWake += 24.0
        }
        return 1.0 + 0.15 * sin(2.0 * .pi * (hoursSinceWake - 2.0) / 24.0)
    }

    /// Sem o saldo de ontem não dá para saber quanto faltava recarregar: a noite leva a bateria no máximo a 55–85%,
    /// conforme a nota do sono, em vez de completar até 100.
    static func firstDaySleepCeiling(sleepScore: Int?) -> Double {
        55.0 + 0.30 * clamp(Double(sleepScore ?? 0), min: 0.0, max: 100.0)
    }

    /// Arredonda as parcelas para inteiros que somam exatamente `total` (método do maior resto): o que a tela mostra fecha.
    static func apportion(_ parts: [Double], total: Int) -> [Int] {
        var rounded = parts.map { Int($0.rounded(.down)) }
        var missing = total - rounded.reduce(0, +)
        let byRemainder = parts.indices.sorted { lhs, rhs in
            let left = parts[lhs] - parts[lhs].rounded(.down)
            let right = parts[rhs] - parts[rhs].rounded(.down)
            return left != right ? left > right : parts[lhs] > parts[rhs]
        }
        for index in byRemainder where missing > 0 {
            rounded[index] += 1
            missing -= 1
        }
        return rounded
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
        calendar: Calendar = .current,
        now: Date = Date()
    ) -> BodyBatteryResult {
        let bateriaAoDormir = clamp(Double(previousDayEndingLevel ?? defaultStartLevel), min: minLevel, max: maxLevel)
        let mainSleepCeiling = previousDayEndingLevel == nil
            ? firstDaySleepCeiling(sleepScore: sleepScore.score)
            : maxLevel
        let night = resolveNightRecovery(from: rawMetrics)
        let rec = baselines.recoveryBaselines
        let dayStart = calendar.startOfDay(for: rawMetrics.date)

        // MARK: - 1. Multiplicador Autonômico (M_ANS) com Isolamento RMSSD vs SDNN e Bayes Lifelines

        let zHRV: Double
        let hrvSourceUsed: String?
        let calibrationValidNights: Int
        let isCalibrating: Bool

        let canUseRMSSD = night.nightLnRMSSD != nil
            && !night.rmssdHighAnomalyFlagged
            && (rec.rmssdValidDays >= 7 || rec.sdnnValidDays < calibrationRequiredNights || night.nightLnSDNN == nil)

        if canUseRMSSD,
           let nightLnRMSSD = night.nightLnRMSSD,
           nightLnRMSSD.isFinite {
            let muPost = rec.rmssdPosteriorMeanLn ?? log(
                BaselineEngine.lifelinesRMSSDPriorMs(
                    ageYears: rawMetrics.biometricProfile.ageYears,
                    biologicalSex: rawMetrics.biometricProfile.biologicalSex
                )
            )
            let sigmaPost = max(rec.rmssdPosteriorStdLn ?? BaselineEngine.bayesianPriorLogStdDev, BaselineEngine.minPosteriorLogStdDev)
            let weekMean = rec.rmssd7Valid ? rec.rmssd7Mean : nil
            let hrvMix = weekMean.map { 0.5 * (nightLnRMSSD + $0) } ?? nightLnRMSSD
            zHRV = clamp((hrvMix - muPost) / sigmaPost, min: -2.5, max: 2.5)
            hrvSourceUsed = "VFC (RMSSD)"
            calibrationValidNights = rec.rmssdValidDays
            isCalibrating = rec.rmssdValidDays < calibrationRequiredNights
        } else if let nightLnSDNN = night.nightLnSDNN, nightLnSDNN.isFinite {
            let muPost = rec.sdnnPosteriorMeanLn ?? log(
                BaselineEngine.lifelinesSDNNPriorMs(
                    ageYears: rawMetrics.biometricProfile.ageYears,
                    biologicalSex: rawMetrics.biometricProfile.biologicalSex
                )
            )
            let sigmaPost = max(rec.sdnnPosteriorStdLn ?? BaselineEngine.bayesianPriorLogStdDev, BaselineEngine.minPosteriorLogStdDev)
            let weekMean = rec.sdnn7Valid ? rec.sdnn7Mean : nil
            let hrvMix = weekMean.map { 0.5 * (nightLnSDNN + $0) } ?? nightLnSDNN
            zHRV = clamp((hrvMix - muPost) / sigmaPost, min: -2.5, max: 2.5)
            hrvSourceUsed = "VFC (SDNN)"
            calibrationValidNights = rec.sdnnValidDays
            isCalibrating = rec.sdnnValidDays < calibrationRequiredNights
        } else {
            zHRV = 0.0
            hrvSourceUsed = nil
            calibrationValidNights = max(rec.rmssdValidDays, rec.sdnnValidDays)
            isCalibrating = calibrationValidNights < calibrationRequiredNights
        }

        // zRHR positivo = FC noturna abaixo da média pessoal (favorece recuperação)
        let zRHR: Double
        if let rhrNight = night.nightLowest30mHRBpm, rhrNight.isFinite, rec.rhrValidDays > 0, let meanRHR = rec.rhr60Mean {
            if rec.rhrValidDays >= 4 {
                let sd = max(rec.rhr60StdDev ?? 2.0, 1.5)
                zRHR = clamp((meanRHR - rhrNight) / sd, min: -2.5, max: 2.5)
            } else {
                let w = Double(rec.rhrValidDays) / (Double(rec.rhrValidDays) + BaselineEngine.bayesianPseudoNightsK)
                let postMean = w * meanRHR + (1.0 - w) * 60.0
                let obsVar = pow(rec.rhr60StdDev ?? 0.0, 2.0)
                let postSD = max(1.5, sqrt(w * obsVar + (1.0 - w) * 16.0))
                zRHR = clamp((postMean - rhrNight) / postSD, min: -2.5, max: 2.5)
            }
        } else {
            zRHR = 0.0
        }

        let rhrBase = rec.rhr60Mean
            ?? night.nightLowest30mHRBpm
            ?? rawMetrics.restingHeartRateBpm
            ?? baselines.restingHeartRateBpm.mean
            ?? 60.0

        let awakeRestBase = StressEngine.awakeRestingBaseline(
            sleepRestBase: rhrBase,
            baselines: baselines,
            rawMetrics: rawMetrics
        )

        let probableSaturation = BaselineEngine.detectParasympatheticSaturation(
            rhrBaselineBpm: rhrBase,
            zHRV: zHRV,
            zRHR: zRHR
        )

        let mANS = autonomicMultiplier(
            zHRV: zHRV,
            zRHR: zRHR,
            probableParasympatheticSaturation: probableSaturation
        )

        // MARK: - 2. Preparar Blocos de 5 Minutos, Stress 5m, Sono vs. Sesta e Cobertura de Pulso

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

        let stress5mByID = Dictionary(stress.fiveMinuteBlocks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        let hrMax = rawMetrics.biometricProfile.effectiveMaxHeartRate(
            userGoalsMaxHeartRateBpm: userGoalsMaxHeartRateBpm
        )
        let biologicalSex = rawMetrics.biometricProfile.biologicalSex
        let fitScale = fitnessScale(forCTL28: fatigue.ctl28d)

        let habitualWakeHour: Double = rec.habitualWakeHourLocal
            ?? rawMetrics.sleepSummary.wakeTimeEnd.map { NightRecoveryMetrics.localHourDecimal($0, calendar: calendar) }
            ?? 7.0

        // Classificação dos blocos de sono: sono principal vs. cochilo diurno/vespertino (naps explícitos + blocos)
        let sleepClassification = classifySleepBlocks(
            orderedBlocks,
            explicitNaps: rawMetrics.naps,
            isMock: rawMetrics.naps.first?.isMock ?? false
        )
        let mainSleepIndices = sleepClassification.mainSleepIndices
        let napIndices = sleepClassification.napIndices
        let mainSleepOrderMap = sleepClassification.mainSleepOrderMap
        let napSessionsBase = sleepClassification.napSessions
        let totalMainSleepInDayCount = mainSleepIndices.count

        // Avaliar cobertura noturna (regra 6: lacunas noturnas > 25% sem FC/sono sinalizam confiança baixa)
        let nightExpectedBlocks = orderedBlocks.filter { $0.isSleep || $0.index < 84 }
        let nightMissingHRCount = nightExpectedBlocks.filter { $0.avgHeartRateBpm == nil }.count
        let nightMissingHRFraction = nightExpectedBlocks.isEmpty
            ? 0.0
            : (Double(nightMissingHRCount) / Double(nightExpectedBlocks.count))
        let hasNightSensorSummary = rawMetrics.sleepHeartRateAvgBpm != nil || night.nightLowest30mHRBpm != nil
        let nightWatchOffMajorGap = (nightMissingHRFraction > 0.25 && !hasNightSensorSummary)
        let nightCoverageScale: Double = nightWatchOffMajorGap ? 0.65 : 1.0
        // Sono curto rende menos por hora (pressão de sono residual e sem os ciclos finais, quando a VFC noturna
        // atinge o pico): fator = sono principal / meta, piso 0,5 — 4h30m de 8h recarregam ~+25, não +47.
        let sleepSufficiency = clamp(night.hoursSlept * 60.0 / Double(max(60, sleepScore.targetSleepMinutes)), min: 0.5, max: 1.0)

        // Identificar runs de lacunas diurnas sem FC para regra 6 (< 2h vs >= 2h)
        let awakeNoDataRunLengths = computeAwakeNoDataRunLengths(
            blocks: orderedBlocks,
            stress5mByID: stress5mByID
        )

        // MARK: - 3. Porção de Sono Pré-Meia-Noite (quando bedtimeStart < 00:00 do dia selecionado)

        var runningLevel = bateriaAoDormir
        var effectiveChargedTotal = 0.0
        var effectiveDrainedTotal = 0.0
        var sleepGainAccum = 0.0
        var napGainAccum = 0.0
        var workoutDrainAccum = 0.0
        var movementDrainAccum = 0.0
        var stressDrainAccum = 0.0
        var basalDrainAccum = 0.0
        var restGainAccum = 0.0

        let mainSleepInDayHours = Double(totalMainSleepInDayCount) * dtHours
        let hoursSlept = max(0.0, night.hoursSlept)
        let hasPreMidnightBedtime = (rawMetrics.sleepSummary.bedtimeStart ?? dayStart) < dayStart
        let preMidnightHours: Double = {
            guard hoursSlept > 0 else { return 0.0 }
            if totalMainSleepInDayCount == 0 {
                return hoursSlept
            }
            if hasPreMidnightBedtime && hoursSlept > mainSleepInDayHours + dtHours {
                return max(0.0, hoursSlept - mainSleepInDayHours)
            }
            return 0.0
        }()

        let preMidnightBlockCount = Int((preMidnightHours / dtHours).rounded())
        let preMidnightStress = clamp(stress.nightStressAverage ?? 10.0, min: 0.0, max: 100.0)
        if preMidnightBlockCount > 0 {
            for _ in 0..<preMidnightBlockCount {
                let dB: Double
                if preMidnightStress < sleepSympatheticStressThreshold {
                    let satC = saturationCharge(forLevel: runningLevel)
                    dB = kSleep * 1.25 * mANS * satC * (1.0 - preMidnightStress / 70.0) * dtHours * nightCoverageScale * sleepSufficiency
                } else {
                    let satD = saturationDrain(forLevel: runningLevel)
                    dB = -2.0 * ((preMidnightStress - sleepSympatheticStressThreshold) / 65.0) * satD * dtHours
                }
                let prev = runningLevel
                let next = clamp(prev + dB, min: minLevel, max: max(prev, mainSleepCeiling))
                let applied = next - prev
                if applied > 0 {
                    effectiveChargedTotal += applied
                    sleepGainAccum += applied
                } else if applied < 0 {
                    effectiveDrainedTotal += -applied
                    stressDrainAccum += -applied
                }
                runningLevel = next
            }
        }

        // Saldo ao dormir: a recarga antes da meia-noite já está em `charged`, então início + ganho − gasto = saldo final.
        let startLevel = Int(bateriaAoDormir.rounded())

        // MARK: - 4. Integração Sequencial Stock-and-Flow Bloco a Bloco (5 minutos)

        var consecutiveRestBlocks = 0
        var totalDailyTRIMP = 0.0
        var workoutTRIMP = 0.0
        var stressBlocksCount = 0
        var sleepRechargeHourRates: [Double] = []

        var timeline: [BatteryPoint] = []
        timeline.reserveCapacity(orderedBlocks.count)
        var napGainBySessionID: [UUID: Double] = [:]
        var workoutDrainByID: [UUID: Double] = [:]

        for (arrayPos, block) in orderedBlocks.enumerated() {
            let stressBlock = stress5mByID[block.index]
            let isNapBlock = napIndices.contains(block.index) || block.isNapCharging
            let isPrimarySleepBlock = !isNapBlock && (block.isSleep || mainSleepIndices.contains(block.index))
            let blockStressValue: Double? = {
                if let sb = stressBlock, let v = sb.value {
                    return v
                }
                if let hr = block.avgHeartRateBpm, hr.isFinite, hr > 0, !block.isWorkout {
                    return StressEngine.computeBlockStress(
                        avgHeartRateBpm: hr,
                        rhrBase: isPrimarySleepBlock || isNapBlock ? rhrBase : awakeRestBase,
                        hrMax: Double(hrMax),
                        steps: block.steps,
                        epocBufferBpm: 0.0,
                        hrvModulationDelta: nil
                    ).stress
                }
                return nil
            }()

            let satC = saturationCharge(forLevel: runningLevel)
            let satD = saturationDrain(forLevel: runningLevel)
            let circadian = circadianFactor(
                at: block.startDate,
                habitualWakeHourLocal: habitualWakeHour,
                calendar: calendar
            )

            var delta: Double = 0.0
            var bucket: FlowAttributionBucket = .basal
            var matchedWorkoutID: UUID?
            var isGapBlock = false

            if block.isNextNightSleep {
                // A recarga deste sono entra em amanhã: aqui o nível só espera a meia-noite.
                consecutiveRestBlocks = 0
            } else if isNapBlock {
                // Recarga positiva real de cochilo diurno/vespertino (respeitando saturação suave até 100
                // e sem sobrescrever o sono principal noturno nem herdar penalidades de lacuna noturna).
                consecutiveRestBlocks = 0
                let sVal = blockStressValue ?? 10.0
                let napSession = napSessionsBase.first { $0.startDate < block.endDate && $0.endDate > block.startDate }
                let hrForNap = block.avgHeartRateBpm ?? napSession?.averageHR
                let hrQualityFactor: Double = {
                    guard let hr = hrForNap, VitalPlausibility.heartRateRange.contains(hr) else { return 0.92 }
                    let excess = max(0.0, hr - rhrBase)
                    return clamp(1.10 - (excess / 28.0) * 0.45, min: 0.55, max: 1.12)
                }()

                if sVal < 55.0 {
                    let stressAttenuation = max(0.35, 1.0 - min(45.0, sVal) / 70.0)
                    let hourlyRate = kSleep * napMultiplier * mANS * satC * stressAttenuation * hrQualityFactor
                    delta = hourlyRate * dtHours
                    bucket = .nap
                } else {
                    delta = -1.5 * ((sVal - 55.0) / 45.0) * satD * dtHours
                    bucket = .stress
                }
            } else if isPrimarySleepBlock {
                consecutiveRestBlocks = 0
                let sVal = blockStressValue ?? (hasNightSensorSummary ? 10.0 : 12.0)

                if sVal < sleepSympatheticStressThreshold {
                    // Lei 1: Sono Principal com Baixo Stress (S < 35)
                    let mStage: Double
                    if let stage = block.sleepStage {
                        switch stage {
                        case .deep: mStage = 1.25
                        case .rem, .core: mStage = 0.95
                        case .nap: mStage = napMultiplier
                        case .unspecified:
                            let order = mainSleepOrderMap[block.index] ?? 0
                            mStage = (order < max(1, totalMainSleepInDayCount / 2)) ? 1.25 : 0.95
                        }
                    } else {
                        let order = mainSleepOrderMap[block.index] ?? 0
                        mStage = (order < max(1, totalMainSleepInDayCount / 2)) ? 1.25 : 0.95
                    }

                    let hourlyRate = kSleep * mStage * mANS * satC * (1.0 - sVal / 70.0) * nightCoverageScale * sleepSufficiency
                    sleepRechargeHourRates.append(hourlyRate)
                    delta = hourlyRate * dtHours
                    bucket = .sleep
                } else {
                    // Lei 2: Sono sob Dominância Simpática (S >= 35 — álcool, febre, stress agudo noturno)
                    delta = -2.0 * ((sVal - sleepSympatheticStressThreshold) / 65.0) * satD * dtHours
                    bucket = .stress
                }
            } else {
                if block.isWorkout || block.steps > 300 {
                    // Lei 3: Exercício Físico (TRIMP de Banister + componente neuromuscular para força/HIIT/Core)
                    consecutiveRestBlocks = 0
                    var trimpBlock: Double
                    var exerciseCost: Double
                    if let hr = block.avgHeartRateBpm, hr.isFinite, hr > 0 {
                        trimpBlock = banisterTRIMP(
                            heartRateBpm: hr,
                            restingHeartRateBpm: rhrBase,
                            maxHeartRateBpm: hrMax,
                            biologicalSex: biologicalSex,
                            minutes: 5.0
                        )
                        let hrr = clamp((hr - rhrBase) / max(Double(hrMax) - rhrBase, 20.0), min: 0.0, max: 1.0)
                        exerciseCost = kExerciseHRRPerMinute * hrr * 5.0
                    } else {
                        // Fallback seguro via passos sem leitura de FC
                        trimpBlock = min(6.5, 1.2 + Double(block.steps) * 0.005)
                        exerciseCost = kExercise * trimpBlock
                    }

                    // Soma componente neuromuscular quando o bloco pertence a treino de força/funcional/HIIT/Core
                    if block.isWorkout,
                       let workout = rawMetrics.workouts.first(where: { $0.startDate < block.endDate && $0.endDate > block.startDate }) {
                        matchedWorkoutID = workout.id
                        let neuroRate = FatigueEngine.neuromuscularRatePerMinute(for: workout.activityTypeCode)
                        if neuroRate > 0 {
                            let rpeScale = workout.sessionRPE.map { clamp(Double($0) / 6.0, min: 0.5, max: 1.65) } ?? 1.0
                            let neuroLoad = neuroRate * 5.0 * rpeScale
                            trimpBlock += neuroLoad
                            exerciseCost += kExercise * neuroLoad
                        }
                    }

                    totalDailyTRIMP += trimpBlock
                    if block.isWorkout { workoutTRIMP += trimpBlock }
                    delta = -(kBasal * dtHours + fitScale * exerciseCost) * satD
                    // Andar bastante fora de um treino gasta igual, mas não é "Treino" para quem não treinou.
                    bucket = block.isWorkout ? .workout : .movement
                } else if let sVal = blockStressValue {
                    if sVal <= deepRestStressCeiling && block.steps < 20 {
                        // Lei 4: Vigília em Repouso Profundo Sustentado (S <= 25 e passos < 20 por >= 4 blocos = 20 min)
                        consecutiveRestBlocks += 1
                        if consecutiveRestBlocks >= deepRestConsecutiveBlocksRequired {
                            if allowAwakeMicroRecharge {
                                delta = kRest * ((deepRestStressCeiling - sVal) / deepRestStressCeiling) * mANS * satC * dtHours
                                bucket = .restCharge
                            } else {
                                delta = -(0.35 * kBasal) * satD * dtHours
                                bucket = .basal
                            }
                        } else {
                            // Antes de 20 min seguidos: vigília normal
                            delta = -(kBasal * circadian) * satD * dtHours
                            bucket = .basal
                        }
                    } else {
                        // Lei 5: Vigília Normal / Stress com penalização convexa
                        consecutiveRestBlocks = 0
                        let stressNorm = max(0.0, (sVal - deepRestStressCeiling) / 75.0)
                        let basalPart = kBasal * circadian * dtHours
                        let stressPart = kStress * pow(stressNorm, 1.35) * dtHours
                        delta = -(basalPart + stressPart) * satD

                        if sVal >= 45.0 {
                            stressBlocksCount += 1
                        }
                        bucket = (stressPart > 0.0001) ? .mixedBasalAndStress(basalShare: basalPart / (basalPart + stressPart)) : .basal
                    }
                } else {
                    // Lei 6: Relógio fora do pulso acordado (.noData)
                    consecutiveRestBlocks = 0
                    isGapBlock = true
                    let isShortGap = awakeNoDataRunLengths[arrayPos] < daytimeShortGapMaxBlocks
                    let stepsFactor = isShortGap ? min(3.5, Double(block.steps) * 0.012) : 0.0
                    delta = -(kBasal * circadian + stepsFactor) * satD * dtHours
                    bucket = .basal
                }
            }

            let previousLevel = runningLevel
            let ceiling = isPrimarySleepBlock ? max(previousLevel, mainSleepCeiling) : maxLevel
            let nextLevel = clamp(previousLevel + delta, min: minLevel, max: ceiling)
            let appliedDelta = nextLevel - previousLevel

            if appliedDelta > 0 {
                effectiveChargedTotal += appliedDelta
                switch bucket {
                case .sleep:
                    sleepGainAccum += appliedDelta
                case .nap:
                    napGainAccum += appliedDelta
                    if let napSession = napSessionsBase.first(where: { $0.startDate < block.endDate && $0.endDate > block.startDate }) {
                        napGainBySessionID[napSession.id, default: 0.0] += appliedDelta
                    }
                case .restCharge:
                    restGainAccum += appliedDelta
                default:
                    sleepGainAccum += appliedDelta
                }
            } else if appliedDelta < 0 {
                let loss = -appliedDelta
                effectiveDrainedTotal += loss
                switch bucket {
                case .workout:
                    workoutDrainAccum += loss
                    if let workoutID = matchedWorkoutID {
                        workoutDrainByID[workoutID, default: 0.0] += loss
                    }
                case .movement:
                    movementDrainAccum += loss
                case .stress:
                    stressDrainAccum += loss
                case .mixedBasalAndStress(let basalShare):
                    let clampedShare = clamp(basalShare, min: 0.0, max: 1.0)
                    basalDrainAccum += loss * clampedShare
                    stressDrainAccum += loss * (1.0 - clampedShare)
                default:
                    basalDrainAccum += loss
                }
            }

            runningLevel = nextLevel

            timeline.append(
                BatteryPoint(
                    id: block.index,
                    timestamp: block.startDate,
                    level: clampInt(Int(runningLevel.rounded()), min: Int(minLevel), max: Int(maxLevel)),
                    delta: appliedDelta,
                    isCharging: appliedDelta > 0.01,
                    isNapCharging: isNapBlock && appliedDelta > 0.0,
                    isGap: isGapBlock
                )
            )
        }

        // Fonte única de verdade: `left` é EXATAMENTE o último ponto da timeline (5...100) e, em inteiros,
        // início + ganho − gasto = saldo, com as parcelas somando cada total.
        let finalLeft = timeline.last?.level
            ?? clampInt(Int(runningLevel.rounded()), min: Int(minLevel), max: Int(maxLevel))
        let totalCharged = Int(effectiveChargedTotal.rounded())
        let totalDrained = max(0, startLevel + totalCharged - finalLeft)
        let gains = apportion([sleepGainAccum, napGainAccum, restGainAccum], total: totalCharged)
        let (sleepGain, napGain, restGain) = (gains[0], gains[1], gains[2])
        let drains = apportion(
            [workoutDrainAccum, movementDrainAccum, stressDrainAccum, basalDrainAccum],
            total: totalDrained
        )
        let (workoutDrain, movementDrain, stressDrain, basalDrain) = (drains[0], drains[1], drains[2], drains[3])
        let stressMinutes = stressBlocksCount * 5

        let napGains = apportion(napSessionsBase.map { napGainBySessionID[$0.id] ?? 0.0 }, total: napGain)
        let enrichedNaps = zip(napSessionsBase, napGains).map { nap, gain in nap.withBatteryGain(gain) }

        // O treino de ontem que passou da meia-noite gasta hoje, mas não está na lista de hoje: fica só no total.
        let workoutIDs = workoutDrainByID.keys.sorted { $0.uuidString < $1.uuidString }
        let drainPerWorkout = workoutIDs.map { workoutDrainByID[$0] ?? 0.0 }
        let unlistedDrain = max(0.0, workoutDrainAccum - drainPerWorkout.reduce(0.0, +))
        let roundedWorkoutDrains = Dictionary(
            zip(workoutIDs, apportion(drainPerWorkout + [unlistedDrain], total: workoutDrain)),
            uniquingKeysWith: +
        )

        // Taxa média efetiva de carga horária no sono e Fator Q normalizado para compatibilidade de telemetria
        let avgSleepChargeRate: Double = {
            if !sleepRechargeHourRates.isEmpty {
                return sleepRechargeHourRates.reduce(0.0, +) / Double(sleepRechargeHourRates.count)
            }
            return kSleep * mANS * (1.0 - min(34.0, stress.nightStressAverage ?? 10.0) / 70.0)
        }()
        let recoveryFactorQ = clamp((mANS - 0.25) / (1.35 - 0.25), min: 0.0, max: 1.0)

        // MARK: - 5. Confiança do Sinal, Fatores do Dia e Destaque de Divergência

        // Janela honesta: [00:00, min(24:00, agora)] — nunca o dia inteiro quando ainda é manhã.
        let dayEnd = calendar.addingDays(1, to: dayStart)
        let elapsedEnd = min(dayEnd, max(dayStart, now))
        let hrCoverage = hourlyHeartRateCoverage(
            heartRateSamples: rawMetrics.heartRateSamples,
            blocks: orderedBlocks,
            from: dayStart,
            to: elapsedEnd
        )
        let sleep = rawMetrics.sleepSummary
        let nightHRContinuity: Double? = {
            guard let bed = sleep.bedtimeStart, let wake = sleep.wakeTimeEnd else { return nil }
            // As amostras de FC do dia começam à meia-noite: as horas antes disso pareciam "sem FC"
            // e derrubavam a confiança de quem dorme antes da meia-noite. Mede só a parte da noite que temos.
            let nightCov = hourlyHeartRateCoverage(
                heartRateSamples: rawMetrics.heartRateSamples,
                blocks: orderedBlocks,
                from: max(bed, dayStart),
                to: wake
            )
            return nightCov.expected > 0 ? Double(nightCov.covered) / Double(nightCov.expected) : nil
        }()
        let hrvWindowStart = elapsedEnd.addingTimeInterval(-86_400)
        let hrvReadings24h = rawMetrics.hrvSamples.filter { $0.date > hrvWindowStart && $0.date <= elapsedEnd }.count
            + (hrvSourceUsed == "VFC (RMSSD)" ? 1 : 0)
        // Sono principal só é "esperado" depois do despertar habitual + 1h30 (o Watch grava o sono ao acordar).
        let sleepExpected = elapsedEnd >= dayStart.addingTimeInterval((habitualWakeHour + 1.5) * 3600.0)
        let (confidenceLevel, confidenceReason) = computeConfidence(
            hrCoverage: hrCoverage,
            hasMainSleep: hoursSlept > 0 || totalMainSleepInDayCount > 0,
            sleepExpected: sleepExpected,
            hasCarryOver: previousDayEndingLevel != nil,
            baselineNights: calibrationValidNights,
            hrvReadings24h: hrvReadings24h,
            nightHRContinuity: nightHRContinuity,
            hrvSourceUsed: hrvSourceUsed,
            rmssdArtifactRatio: night.rmssdArtifactRatio
        )

        let totalNapMinutes = enrichedNaps.reduce(0) { $0 + $1.durationMinutes }
        let topContributors = buildTopContributors(
            sleepGain: sleepGain,
            napGain: napGain,
            napDurationMinutes: totalNapMinutes,
            restGain: restGain,
            workoutDrain: workoutDrain,
            movementDrain: movementDrain,
            stressDrain: stressDrain,
            basalDrain: basalDrain,
            hoursSlept: hoursSlept,
            workoutTRIMP: workoutTRIMP,
            stressMinutes: stressMinutes
        )

        let divergenceHighlight = buildDivergenceHighlight(
            hoursSlept: hoursSlept,
            zHRV: zHRV,
            hrvSourceUsed: hrvSourceUsed,
            nightStressAverage: stress.nightStressAverage,
            probableSaturation: probableSaturation,
            rmssdHighAnomalyFlagged: night.rmssdHighAnomalyFlagged,
            weeklyCV: rec.rmssdWeeklyCVPercent ?? rec.sdnnWeeklyCVPercent,
            isAutonomicInstabilityFlagged: rec.isAutonomicInstabilityFlagged
        )

        // MARK: - 6. Detalhamento Transparente de Entradas ("Entradas usadas")

        let startSource = previousDayEndingLevel != nil ? "cache de ontem" : "padrão inicial"
        let hrvLabel = hrvSourceUsed ?? "Sem VFC no sono"
        let hrvValueText: String = {
            if night.rmssdHighAnomalyFlagged && hrvSourceUsed == nil {
                return "Suspensa (artefatos > 25%)"
            }
            if hrvSourceUsed == nil {
                return "0,00 (Sem leitura no sono)"
            }
            let suffix = probableSaturation ? " • saturação parassimpática" : ""
            if isCalibrating {
                return String(format: "%+.2f (%@ • Bayes %d/%dd)%@", zHRV, hrvLabel, calibrationValidNights, calibrationRequiredNights, suffix)
            }
            return String(format: "%+.2f (%@)%@", zHRV, hrvLabel, suffix)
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
        let sleepText = "\(DurationFormatter.formatHoursMinutes(totalMinutes: sleepMinutesTotal)) • +\(sleepGain) pts"

        var inputs: [MetricInputItem] = [
            MetricInputItem(label: "Confiança do sinal", value: confidenceLevel.badgeText),
            MetricInputItem(label: "Motivo da confiança", value: confidenceReason),
            MetricInputItem(label: "Bateria ao dormir", value: "\(Int(bateriaAoDormir.rounded()))% (\(startSource))"),
            MetricInputItem(label: "Multiplicador M_ANS", value: String(format: "%.2fx (0,25–1,35)", mANS)),
            MetricInputItem(label: "zHRV (7d/60d + Bayes)", value: hrvValueText),
            MetricInputItem(label: "zRHR (sono 30m vs 60d)", value: rhrValueText),
            MetricInputItem(label: "Ganho no sono (ΔB)", value: sleepText),
            MetricInputItem(label: "TRIMP diário (Banister)", value: String(format: "%.1f (CTL %.0f • escala %.2fx)", totalDailyTRIMP, fatigue.ctl28d, fitScale)),
            MetricInputItem(
                label: "Gasto: Treino / Movimento / Stress / Basal",
                value: "-\(workoutDrain) / -\(movementDrain) / -\(stressDrain) / -\(basalDrain)"
            ),
            MetricInputItem(label: "Repouso acordado", value: allowAwakeMicroRecharge ? "Micro-recarga ativa" : "Apenas desacelera queda"),
            MetricInputItem(
                label: "Fechamento (5–100)",
                value: "\(startLevel) + \(totalCharged) − \(totalDrained) = \(finalLeft)%"
            )
        ]
        if napGain > 0 {
            let napDetail = totalNapMinutes > 0
                ? "\(DurationFormatter.formatHoursMinutes(totalMinutes: totalNapMinutes)) • +\(napGain) pts"
                : "+\(napGain) pts"
            inputs.append(MetricInputItem(label: "Ganho em cochilo", value: napDetail))
        }
        if let cv = rec.rmssdWeeklyCVPercent ?? rec.sdnnWeeklyCVPercent {
            inputs.append(MetricInputItem(label: "CV semanal da VFC", value: String(format: "%.1f%%%@", cv, cv > BaselineEngine.autonomicInstabilityCVThresholdPercent ? " (instabilidade)" : "")))
        }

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
            chargeRatePerHour: avgSleepChargeRate,
            dailyTRIMP: totalDailyTRIMP,
            stressMinutes: stressMinutes,
            calibrationValidNights: calibrationValidNights,
            calibrationTargetNights: calibrationRequiredNights,
            isCalibrating: isCalibrating,
            allowAwakeMicroRecharge: allowAwakeMicroRecharge,
            sleepGain: sleepGain,
            napGain: napGain,
            restGain: restGain,
            workoutDrain: workoutDrain,
            movementDrain: movementDrain,
            stressDrain: stressDrain,
            basalDrain: basalDrain,
            autonomicMultiplierMANS: mANS,
            probableParasympatheticSaturation: probableSaturation,
            confidenceLevel: confidenceLevel,
            confidenceReason: confidenceReason,
            topContributors: topContributors,
            divergenceHighlight: divergenceHighlight,
            naps: enrichedNaps,
            workoutDrainsByID: roundedWorkoutDrains
        )
    }

    // MARK: - Private Helpers

    private enum FlowAttributionBucket {
        case sleep
        case nap
        case restCharge
        case workout
        case movement
        case stress
        case basal
        case mixedBasalAndStress(basalShare: Double)
    }

    private struct SleepBlockClassification {
        let mainSleepIndices: Set<Int>
        let napIndices: Set<Int>
        let mainSleepOrderMap: [Int: Int]
        let napSessions: [NapSession]
    }

    /// Separa blocos de sono principal noturno de cochilos diurnos/vespertinos (`>= 15 min`),
    /// respeitando `explicitNaps` (classificados pelo `SleepEpisodeClassifier` via HealthKit)
    /// e também detectando cochilos presentes diretamente nos blocos de 5 minutos.
    private static func classifySleepBlocks(
        _ blocks: [FiveMinuteActivityBlock],
        explicitNaps: [NapSession] = [],
        isMock: Bool = false
    ) -> SleepBlockClassification {
        var napIndices: Set<Int> = []
        var napSessions: [NapSession] = explicitNaps

        // 1. Blocos de um `NapSession` explícito. Bloco `isNapCharging` sem sessão ganha a sua no passo 2.
        for block in blocks
        where explicitNaps.contains(where: { $0.startDate < block.endDate && $0.endDate > block.startDate }) {
            napIndices.insert(block.index)
        }

        // 2. Agrupa runs de `isSleep == true` ainda não atribuídos a `explicitNaps`
        //    unindo micro-interrupções < 15 min (< 3 blocos de 5 min) dentro do mesmo episódio.
        var runs: [[FiveMinuteActivityBlock]] = []
        var current: [FiveMinuteActivityBlock] = []
        var gapCount = 0

        for block in blocks {
            if napIndices.contains(block.index) {
                if !current.isEmpty {
                    runs.append(current)
                    current = []
                    gapCount = 0
                }
                continue
            }
            if block.isSleep || block.isNapCharging {
                current.append(block)
                gapCount = 0
            } else if !current.isEmpty {
                gapCount += 1
                if gapCount >= 3 {
                    runs.append(current)
                    current = []
                    gapCount = 0
                }
            }
        }
        if !current.isEmpty {
            runs.append(current)
        }

        var mainIndices: Set<Int> = []
        let longestRunIdx = runs.enumerated().max(by: { $0.element.count < $1.element.count })?.offset

        for (runIdx, run) in runs.enumerated() {
            let explicitlyNap = run.allSatisfy { $0.sleepStage == .nap || $0.isNapCharging }
            let startsDaytime = (run.first?.index ?? 0) >= 120 && (run.last?.index ?? 0) <= 264 // 10:00–22:00
            let isNapDuration = run.count >= napMinBlocks && run.count <= napMaxBlocks

            let isNap: Bool
            if explicitlyNap {
                isNap = true
            } else if runIdx != longestRunIdx && isNapDuration {
                isNap = true
            } else if runs.count == 1 && startsDaytime && isNapDuration {
                isNap = true
            } else {
                isNap = false
            }

            if isNap {
                for b in run { napIndices.insert(b.index) }
                if let first = run.first, let last = run.last {
                    let alreadyCovered = napSessions.contains { $0.startDate < last.endDate && $0.endDate > first.startDate }
                    if !alreadyCovered {
                        let hrs = run.compactMap(\.avgHeartRateBpm).filter { VitalPlausibility.heartRateRange.contains($0) }
                        let avgHR: Double? = hrs.isEmpty ? nil : (hrs.reduce(0.0, +) / Double(hrs.count))
                        napSessions.append(
                            NapSession(
                                startDate: first.startDate,
                                endDate: last.endDate,
                                durationMinutes: run.count * 5,
                                batteryGain: 0,
                                averageHR: avgHR,
                                isMock: isMock
                            )
                        )
                    }
                }
            } else {
                for b in run { mainIndices.insert(b.index) }
            }
        }

        napSessions.sort { $0.startDate < $1.startDate }

        let orderedMain = blocks.filter { mainIndices.contains($0.index) }
        var orderMap: [Int: Int] = [:]
        orderMap.reserveCapacity(orderedMain.count)
        for (order, b) in orderedMain.enumerated() {
            orderMap[b.index] = order
        }

        return SleepBlockClassification(
            mainSleepIndices: mainIndices,
            napIndices: napIndices,
            mainSleepOrderMap: orderMap,
            napSessions: napSessions
        )
    }

    private static func computeAwakeNoDataRunLengths(
        blocks: [FiveMinuteActivityBlock],
        stress5mByID: [Int: FiveMinuteStressBlock]
    ) -> [Int] {
        var lengths = Array(repeating: 0, count: blocks.count)
        var i = 0
        while i < blocks.count {
            let b = blocks[i]
            let hasStressVal = stress5mByID[b.index]?.value != nil
            let isMissingAwake = !b.isSleep && !b.isWorkout && b.steps <= 300 && b.avgHeartRateBpm == nil && !hasStressVal
            if isMissingAwake {
                let start = i
                while i < blocks.count {
                    let cur = blocks[i]
                    let curHasStress = stress5mByID[cur.index]?.value != nil
                    let curMissing = !cur.isSleep && !cur.isWorkout && cur.steps <= 300 && cur.avgHeartRateBpm == nil && !curHasStress
                    if !curMissing { break }
                    i += 1
                }
                let runLen = i - start
                for pos in start..<i {
                    lengths[pos] = runLen
                }
            } else {
                i += 1
            }
        }
        return lengths
    }

    /// Cobertura horária de FC em `[start, end)`: hora coberta = ≥ 1 leitura plausível (amostra bruta
    /// ou bloco de 5 min com FC). A hora — e não o bloco de 5 min — é a granularidade honesta para a
    /// FC de fundo do Apple Watch. A hora corrente (incompleta) só entra no denominador se já tiver leitura.
    static func hourlyHeartRateCoverage(
        heartRateSamples: [TimedMetricSample],
        blocks: [FiveMinuteActivityBlock],
        from start: Date,
        to end: Date
    ) -> (covered: Int, expected: Int) {
        guard end > start else { return (0, 0) }
        var coveredHours = Set<Int>()
        func mark(_ date: Date) {
            guard date >= start, date < end else { return }
            coveredHours.insert(Int(date.timeIntervalSince(start) / 3600.0))
        }
        for sample in heartRateSamples where sample.isPlausibleHeartRate { mark(sample.date) }
        for block in blocks where block.avgHeartRateBpm != nil { mark(block.startDate) }
        let completeHours = Int(end.timeIntervalSince(start) / 3600.0)
        let currentHourCovered = coveredHours.contains(completeHours) ? 1 : 0
        let covered = coveredHours.filter { $0 < completeHours }.count + currentHourCovered
        return (covered, completeHours + currentHourCovered)
    }

    /// Confiança calibrada à cadência real do Apple Watch, sempre com o motivo verdadeiro (nunca forçada para Alta).
    /// - Alta: sono principal (ou fora da janela de sono) + FC em ≥ 75% das horas decorridas (tolera 1 hora de
    ///   carregamento a partir de 6 h) + baseline ≥ 7 noites + ≥ 2 VFC em 24 h (ou 1 VFC com FC noturna contínua).
    /// - Média: cobertura 40–75%, sem VFC, sem sono, sem saldo de ontem ou baseline < 7 noites.
    /// - Baixa: cobertura < 40%, nenhum dado do relógio, ou sem sono E sem saldo de ontem.
    static func computeConfidence(
        hrCoverage: (covered: Int, expected: Int),
        hasMainSleep: Bool,
        sleepExpected: Bool,
        hasCarryOver: Bool,
        baselineNights: Int,
        hrvReadings24h: Int,
        nightHRContinuity: Double?,
        hrvSourceUsed: String?,
        rmssdArtifactRatio: Double?
    ) -> (SignalConfidenceLevel, String) {
        let (covered, expected) = hrCoverage
        let chargingTolerance = (expected >= 6 && covered < expected) ? 1 : 0
        let coverage: Double? = expected > 0
            ? min(1.0, Double(covered + chargingTolerance) / Double(expected))
            : nil

        if covered == 0 && !hasMainSleep && (expected >= 1 || sleepExpected) {
            return (.low, "Nenhuma leitura de FC ou sono hoje — relógio sem uso ou acesso ao Saúde negado.")
        }
        if let coverage, expected >= 3, coverage < lowConfidenceHourlyCoverage {
            return (.low, "FC registrada em só \(covered) de \(expected) h decorridas — relógio fora do pulso na maior parte do dia.")
        }
        if !hasMainSleep && sleepExpected && !hasCarryOver {
            return (.low, "Sem leitura de sono detectada e sem saldo de ontem — nível estimado.")
        }

        var reasons: [String] = []
        if let coverage, expected >= 2, coverage < highConfidenceHourlyCoverage {
            reasons.append("Cobertura de FC parcial hoje (\(covered) de \(expected) h)")
        }
        if !hasMainSleep && sleepExpected {
            reasons.append("Sem leitura de sono detectada")
        }
        if !hasCarryOver {
            reasons.append("Sem saldo de ontem — início estimado")
        }
        if baselineNights < calibrationRequiredNights {
            reasons.append("Baseline em calibração (\(baselineNights)/\(calibrationRequiredNights) dias)")
        }
        let hrvSufficient = hrvReadings24h >= 2 || (hrvReadings24h == 1 && (nightHRContinuity ?? 0.0) >= highConfidenceHourlyCoverage)
        if !hrvSufficient {
            reasons.append(hrvReadings24h == 0 ? "Sem leitura de VFC nas últimas 24 h" : "Só 1 leitura de VFC nas últimas 24 h")
        }
        if hrvSourceUsed == "VFC (RMSSD)", let artifacts = rmssdArtifactRatio, artifacts > 0.12 {
            reasons.append("Artefatos R-R em \(Int((artifacts * 100.0).rounded()))% da noite")
        }
        if !reasons.isEmpty {
            return (.medium, reasons.prefix(2).joined(separator: " • "))
        }
        let hoursText = expected > 0 ? "FC em \(covered) de \(expected) h" : "FC contínua"
        return (.high, "Sono, \(hoursText) e \(hrvSourceUsed ?? "VFC") com baseline de \(baselineNights) noites.")
    }

    private static func buildTopContributors(
        sleepGain: Int,
        napGain: Int,
        napDurationMinutes: Int = 0,
        restGain: Int,
        workoutDrain: Int,
        movementDrain: Int,
        stressDrain: Int,
        basalDrain: Int,
        hoursSlept: Double,
        workoutTRIMP: Double,
        stressMinutes: Int
    ) -> [BatteryContributor] {
        var candidates: [BatteryContributor] = []

        if sleepGain > 0 {
            let mins = Int((hoursSlept * 60.0).rounded())
            candidates.append(
                BatteryContributor(
                    id: "sleep",
                    label: "Sono",
                    symbolName: "bed.double.fill",
                    pointsDelta: sleepGain,
                    detailText: DurationFormatter.formatHoursMinutes(totalMinutes: mins)
                )
            )
        }
        if napGain > 0 {
            candidates.append(
                BatteryContributor(
                    id: "nap",
                    label: "Cochilo",
                    symbolName: "moon.fill",
                    pointsDelta: napGain,
                    detailText: napDurationMinutes > 0
                        ? DurationFormatter.formatHoursMinutes(totalMinutes: napDurationMinutes)
                        : "Recarga diurna"
                )
            )
        }
        if restGain > 0 {
            candidates.append(
                BatteryContributor(
                    id: "rest",
                    label: "Repouso",
                    symbolName: "heart.fill",
                    pointsDelta: restGain,
                    detailText: "Repouso sustentado"
                )
            )
        }
        if workoutDrain > 0 {
            candidates.append(
                BatteryContributor(
                    id: "workout",
                    label: "Treino",
                    symbolName: "figure.run",
                    pointsDelta: -workoutDrain,
                    detailText: String(format: "TRIMP %.0f", workoutTRIMP)
                )
            )
        }
        if movementDrain > 0 {
            candidates.append(
                BatteryContributor(
                    id: "movement",
                    label: "Movimento",
                    symbolName: "figure.walk",
                    pointsDelta: -movementDrain,
                    detailText: "Passos fora de treino"
                )
            )
        }
        if stressDrain > 0 {
            candidates.append(
                BatteryContributor(
                    id: "stress",
                    label: "Stress",
                    symbolName: "waveform.path.ecg",
                    pointsDelta: -stressDrain,
                    detailText: stressMinutes > 0
                        ? "\(DurationFormatter.formatHoursMinutes(totalMinutes: stressMinutes)) elevado"
                        : "Carga autonômica"
                )
            )
        }
        if basalDrain > 0 {
            candidates.append(
                BatteryContributor(
                    id: "basal",
                    label: "Rotina Basal",
                    symbolName: "clock.fill",
                    pointsDelta: -basalDrain,
                    detailText: "Vigília diária"
                )
            )
        }

        // Todas as parcelas: a lista do iPhone soma exatamente o fechamento do dia (o Watch corta nas 3 maiores).
        return candidates.sorted { lhs, rhs in
            if abs(lhs.pointsDelta) != abs(rhs.pointsDelta) {
                return abs(lhs.pointsDelta) > abs(rhs.pointsDelta)
            }
            return lhs.id < rhs.id
        }
    }

    private static func buildDivergenceHighlight(
        hoursSlept: Double,
        zHRV: Double,
        hrvSourceUsed: String?,
        nightStressAverage: Double?,
        probableSaturation: Bool,
        rmssdHighAnomalyFlagged: Bool,
        weeklyCV: Double?,
        isAutonomicInstabilityFlagged: Bool
    ) -> String? {
        if rmssdHighAnomalyFlagged {
            return "Fração elevada de intervalos R-R irregulares nas leituras de batimento desta noite — VFC (RMSSD) suspensa temporariamente."
        }
        if probableSaturation {
            return "FCR basal baixa acompanhada de queda simultânea da VFC (possível saturação parassimpática) — penalização de VFC neutralizada."
        }
        if let nightS = nightStressAverage, nightS >= sleepSympatheticStressThreshold, hoursSlept >= 5.0 {
            let dur = DurationFormatter.formatHoursMinutes(totalMinutes: Int((hoursSlept * 60.0).rounded()))
            return "Sono de \(dur) com stress noturno elevado (média \(Int(nightS.rounded()))/100) — recarga noturna reduzida."
        }
        if hoursSlept >= 7.5, zHRV < -0.75, let hrvLabel = hrvSourceUsed {
            let dur = DurationFormatter.formatHoursMinutes(totalMinutes: Int((hoursSlept * 60.0).rounded()))
            return "Sono longo (\(dur)), mas \(hrvLabel) abaixo da sua faixa — recarga parcial."
        }
        if hoursSlept > 0 && hoursSlept < 6.0, zHRV > 0.75, let hrvLabel = hrvSourceUsed {
            let dur = DurationFormatter.formatHoursMinutes(totalMinutes: Int((hoursSlept * 60.0).rounded()))
            return "Sono curto (\(dur)), mas \(hrvLabel) acima da sua faixa ajudou a sustentar a recuperação."
        }
        if isAutonomicInstabilityFlagged, let cv = weeklyCV {
            return String(format: "Oscilação semanal da VFC acima do usual (CV %.1f%% > 8%%) — sinal discreto de instabilidade autonômica.", cv)
        }
        return nil
    }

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
        let minHRPt = NightRecoveryMetrics.computeMinSleepHRPoint(
            samples: rawMetrics.heartRateSamples,
            sleepStart: sleep.bedtimeStart,
            sleepEnd: sleep.wakeTimeEnd
        )

        return NightRecoveryMetrics(
            nightLnSDNN: sdnn.lnMedian,
            nightSDNNMedianMs: sdnn.medianMs,
            nightLnRMSSD: nil,
            nightRMSSDMs: nil,
            nightLowest30mHRBpm: lowest30mHR,
            hoursSlept: hoursSlept,
            sleepEfficiency: efficiency,
            minSleepHRTime: minHRPt?.time,
            minSleepHRBpm: minHRPt?.bpm
        )
    }

    /// Fallback determinístico quando um fixture ou dia legado não forneceu `fiveMinuteBlocks`.
    private static func synthesizeFallbackBlocks(
        rawMetrics: RawDayMetrics,
        stress: StressDayResult,
        calendar: Calendar
    ) -> [FiveMinuteActivityBlock] {
        let hasAnyActivityOrSleep = rawMetrics.sleepSummary.totalAsleepMinutes > 0
            || !rawMetrics.naps.isEmpty
            || !rawMetrics.heartRateSamples.isEmpty
            || !rawMetrics.workouts.isEmpty
            || (rawMetrics.steps ?? 0) > 0
            || !stress.blocks.isEmpty

        guard hasAnyActivityOrSleep else {
            return []
        }

        let dayStart = calendar.startOfDay(for: rawMetrics.date)
        let blocksInDay = Int(calendar.addingDays(1, to: dayStart).timeIntervalSince(dayStart) / 300.0)
        let blockCount = stress.blocks.map(\.endDate).max().map { lastStressEnd in
            min(blocksInDay, max(1, Int((lastStressEnd.timeIntervalSince(dayStart) / 300.0).rounded())))
        } ?? blocksInDay

        let sleepStart = rawMetrics.sleepSummary.bedtimeStart
        let sleepEnd = rawMetrics.sleepSummary.wakeTimeEnd

        var hrSumByBlock: [Int: Double] = [:]
        var hrCountByBlock: [Int: Int] = [:]
        for sample in rawMetrics.heartRateSamples where sample.isPlausibleHeartRate {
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

            let isPrimarySleep: Bool = {
                guard let s = sleepStart, let e = sleepEnd, rawMetrics.sleepSummary.totalAsleepMinutes > 0 else {
                    return false
                }
                return bStart < e && bEnd > s
            }()
            let matchingNap = rawMetrics.naps.first { $0.startDate < bEnd && $0.endDate > bStart }
            let isNap = matchingNap != nil
            let isSleep = isPrimarySleep || isNap

            let matchingWorkout = rawMetrics.workouts.first { $0.startDate < bEnd && $0.endDate > bStart }
            let isWorkout = matchingWorkout != nil

            let avgHR: Double? = {
                if let count = hrCountByBlock[idx], count > 0, let sum = hrSumByBlock[idx] {
                    return sum / Double(count)
                }
                if let workoutHR = matchingWorkout?.avgHeartRateBpm {
                    return workoutHR
                }
                if let napHR = matchingNap?.averageHR {
                    return napHR
                }
                if isPrimarySleep, let sleepHR = rawMetrics.sleepHeartRateAvgBpm {
                    return sleepHR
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
                    isWorkout: isWorkout,
                    sleepStage: isNap ? .nap : nil,
                    isNapCharging: isNap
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
