import Foundation

/// Motor de Fadiga e Carga de Treino (Camada 4 — Motores v3):
/// - Integração bloco a bloco / amostra a amostra do **TRIMP exponencial de Banister** (evita subestimação
///   de ~13–15% causada por usar uma única FC média em treinos intervalados).
/// - **Modulador Neuromuscular** para Musculação, Treino Funcional, HIIT e Core (com suporte opcional a `sRPE`).
/// - **ATL (EWMA 7 dias)** e **CTL (EWMA 28 dias)** com relação ATL/CTL estritamente como contexto de progressão
///   de carga (nunca como previsão de lesão).
struct FatigueEngine: Sendable {
    static let alphaATL: Double = 2.0 / (7.0 + 1.0)    // 0.25
    static let alphaCTL: Double = 2.0 / (28.0 + 1.0)   // ~0.0689655

    /// Modalidades com carga neuromuscular relevante subestimada apenas pela FC:
    /// `50` Musculação, `20` Treino Funcional, `63` HIIT, `59` Core.
    static func neuromuscularRatePerMinute(for activityTypeCode: UInt) -> Double {
        switch activityTypeCode {
        case 50: return 0.55 // traditionalStrengthTraining (Musculação)
        case 20: return 0.45 // functionalStrengthTraining (Treino Funcional)
        case 63: return 0.40 // highIntensityIntervalTraining (HIIT)
        case 59: return 0.35 // coreTraining (Core)
        default: return 0.0
        }
    }

    /// Calcula o TRIMP de Banister integrado amostra a amostra / bloco a bloco para um treino,
    /// somando o componente neuromuscular em treinos de força/anaeróbicos.
    static func computeWorkoutTRIMP(
        workout: RawWorkoutSummary,
        heartRateSamples: [TimedMetricSample] = [],
        fiveMinuteBlocks: [FiveMinuteActivityBlock] = [],
        restingHeartRateBpm: Double,
        maxHeartRateBpm: Int,
        biologicalSex: BiologicalSexOption,
        sessionRPE: Int? = nil
    ) -> (cardioTRIMP: Double, neuromuscularLoad: Double, totalLoad: Double) {
        let durationMin = max(0.0, workout.durationSeconds / 60.0)
        guard durationMin > 0 else {
            return (0.0, 0.0, 0.0)
        }

        // 1. Integração cardiovascular exponencial (Banister TRIMP) amostra a amostra / bloco a bloco
        let workoutSamples = heartRateSamples
            .filter { $0.date >= workout.startDate && $0.date <= workout.endDate && $0.value.isFinite && $0.value > 0 }
            .sorted { $0.date < $1.date }

        let cardioTRIMP: Double
        if workoutSamples.count >= 2 {
            var trimpSum = 0.0
            var coveredSeconds = 0.0

            // Lead-in da abertura do treino até a primeira amostra (limitado a 5 min)
            let leadIn = min(300.0, max(0.0, workoutSamples[0].date.timeIntervalSince(workout.startDate)))
            if leadIn > 0 {
                trimpSum += BodyBatteryEngine.banisterTRIMP(
                    heartRateBpm: workoutSamples[0].value,
                    restingHeartRateBpm: restingHeartRateBpm,
                    maxHeartRateBpm: maxHeartRateBpm,
                    biologicalSex: biologicalSex,
                    minutes: leadIn / 60.0
                )
                coveredSeconds += leadIn
            }

            // Integração segmento a segmento entre amostras consecutivas
            for idx in 0..<(workoutSamples.count - 1) {
                let current = workoutSamples[idx]
                let next = workoutSamples[idx + 1]
                let dtSec = min(300.0, max(0.0, next.date.timeIntervalSince(current.date)))
                guard dtSec > 0 else { continue }
                let segmentHR = (current.value + next.value) / 2.0
                trimpSum += BodyBatteryEngine.banisterTRIMP(
                    heartRateBpm: segmentHR,
                    restingHeartRateBpm: restingHeartRateBpm,
                    maxHeartRateBpm: maxHeartRateBpm,
                    biologicalSex: biologicalSex,
                    minutes: dtSec / 60.0
                )
                coveredSeconds += dtSec
            }

            // Tail da última amostra até o encerramento do treino (limitado a 5 min)
            if let lastSample = workoutSamples.last {
                let tail = min(300.0, max(0.0, workout.endDate.timeIntervalSince(lastSample.date)))
                if tail > 0 {
                    trimpSum += BodyBatteryEngine.banisterTRIMP(
                        heartRateBpm: lastSample.value,
                        restingHeartRateBpm: restingHeartRateBpm,
                        maxHeartRateBpm: maxHeartRateBpm,
                        biologicalSex: biologicalSex,
                        minutes: tail / 60.0
                    )
                    coveredSeconds += tail
                }
            }

            // Se amostras cobrem apenas fração da sessão, normaliza proporcionalmente sem exceder a duração total
            if coveredSeconds > 0 && coveredSeconds < workout.durationSeconds * 0.90 {
                cardioTRIMP = trimpSum * (workout.durationSeconds / coveredSeconds)
            } else {
                cardioTRIMP = trimpSum
            }
        } else {
            // Tenta blocos de 5 minutos dentro do treino
            let overlappingBlocks = fiveMinuteBlocks.filter { block in
                block.startDate < workout.endDate && block.endDate > workout.startDate
                    && (block.avgHeartRateBpm?.isFinite == true)
                    && (block.avgHeartRateBpm ?? 0) > 0
            }

            if !overlappingBlocks.isEmpty {
                var trimpSum = 0.0
                var coveredMin = 0.0
                for block in overlappingBlocks {
                    guard let hr = block.avgHeartRateBpm else { continue }
                    let overlapStart = max(block.startDate, workout.startDate)
                    let overlapEnd = min(block.endDate, workout.endDate)
                    let overlapMin = max(0.0, overlapEnd.timeIntervalSince(overlapStart) / 60.0)
                    guard overlapMin > 0 else { continue }
                    trimpSum += BodyBatteryEngine.banisterTRIMP(
                        heartRateBpm: hr,
                        restingHeartRateBpm: restingHeartRateBpm,
                        maxHeartRateBpm: maxHeartRateBpm,
                        biologicalSex: biologicalSex,
                        minutes: overlapMin
                    )
                    coveredMin += overlapMin
                }
                if coveredMin > 0 && coveredMin < durationMin * 0.90 {
                    cardioTRIMP = trimpSum * (durationMin / coveredMin)
                } else {
                    cardioTRIMP = trimpSum
                }
            } else if let avgHR = workout.avgHeartRateBpm, avgHR.isFinite, avgHR > 0 {
                cardioTRIMP = BodyBatteryEngine.banisterTRIMP(
                    heartRateBpm: avgHR,
                    restingHeartRateBpm: restingHeartRateBpm,
                    maxHeartRateBpm: maxHeartRateBpm,
                    biologicalSex: biologicalSex,
                    minutes: durationMin
                )
            } else if let kcal = workout.activeEnergyKcal, kcal.isFinite, kcal > 0 {
                cardioTRIMP = kcal / 8.0
            } else {
                cardioTRIMP = durationMin * 0.65
            }
        }

        // 2. Componente neuromuscular para treinos de força / HIIT / Core (modulado por sRPE se fornecido)
        let baseNeuroRate = neuromuscularRatePerMinute(for: workout.activityTypeCode)
        let effectiveRPE = sessionRPE ?? workout.sessionRPE
        let neuromuscularLoad: Double
        if baseNeuroRate > 0 {
            let rpeScale: Double = effectiveRPE.map { clamp(Double($0) / 6.0, min: 0.5, max: 1.65) } ?? 1.0
            neuromuscularLoad = durationMin * baseNeuroRate * rpeScale
        } else if let rpe = effectiveRPE, rpe >= 7 {
            // Treinos não categorizados como força com sRPE alto ganham pequeno ajuste de percepção de esforço
            neuromuscularLoad = durationMin * 0.12 * Double(rpe - 6)
        } else {
            neuromuscularLoad = 0.0
        }

        let safeCardio = cardioTRIMP.isFinite ? max(0.0, cardioTRIMP) : 0.0
        let safeNeuro = neuromuscularLoad.isFinite ? max(0.0, neuromuscularLoad) : 0.0
        return (safeCardio, safeNeuro, safeCardio + safeNeuro)
    }

    static func computeDailyLoad(
        workouts: [RawWorkoutSummary],
        activeEnergyKcal: Double?,
        restingHeartRateBpm: Double?,
        baselineActiveEnergyKcal: Double?,
        heartRateSamples: [TimedMetricSample] = [],
        fiveMinuteBlocks: [FiveMinuteActivityBlock] = [],
        maxHeartRateBpm: Int = BiometricProfile.defaultMaxHeartRateBpm,
        biologicalSex: BiologicalSexOption = .unspecified,
        sessionRPEByWorkoutID: [UUID: Int] = [:]
    ) -> Double {
        let detailed = computeDailyLoadBreakdown(
            workouts: workouts,
            activeEnergyKcal: activeEnergyKcal,
            restingHeartRateBpm: restingHeartRateBpm,
            baselineActiveEnergyKcal: baselineActiveEnergyKcal,
            heartRateSamples: heartRateSamples,
            fiveMinuteBlocks: fiveMinuteBlocks,
            maxHeartRateBpm: maxHeartRateBpm,
            biologicalSex: biologicalSex,
            sessionRPEByWorkoutID: sessionRPEByWorkoutID
        )
        return detailed.dailyLoad
    }

    static func computeDailyLoadBreakdown(
        workouts: [RawWorkoutSummary],
        activeEnergyKcal: Double?,
        restingHeartRateBpm: Double?,
        baselineActiveEnergyKcal: Double?,
        heartRateSamples: [TimedMetricSample] = [],
        fiveMinuteBlocks: [FiveMinuteActivityBlock] = [],
        maxHeartRateBpm: Int = BiometricProfile.defaultMaxHeartRateBpm,
        biologicalSex: BiologicalSexOption = .unspecified,
        sessionRPEByWorkoutID: [UUID: Int] = [:]
    ) -> (dailyLoad: Double, cardioTRIMP: Double, neuromuscularLoad: Double) {
        let rhr = restingHeartRateBpm ?? 60.0

        var cardioTotal = 0.0
        var neuroTotal = 0.0
        var workoutKcalTotal = 0.0

        for workout in workouts {
            if let kcal = workout.activeEnergyKcal {
                workoutKcalTotal += kcal
            }
            let breakdown = computeWorkoutTRIMP(
                workout: workout,
                heartRateSamples: heartRateSamples,
                fiveMinuteBlocks: fiveMinuteBlocks,
                restingHeartRateBpm: rhr,
                maxHeartRateBpm: maxHeartRateBpm,
                biologicalSex: biologicalSex,
                sessionRPE: sessionRPEByWorkoutID[workout.id]
            )
            cardioTotal += breakdown.cardioTRIMP
            neuroTotal += breakdown.neuromuscularLoad
        }

        let baselineKcal = max(200.0, baselineActiveEnergyKcal ?? 450.0)
        let totalActiveKcal = max(0.0, activeEnergyKcal ?? 0.0)

        let nonWorkoutLoad: Double
        if workouts.isEmpty {
            // Piso absoluto (~1 u.a. TRIMP a cada 15 kcal de NEAT de baixa FC): sem ele, quem tem média alta
            // de kcal (dias de treino inflam a média) via um dia comum de 6–7 mil passos cair abaixo de 10%.
            nonWorkoutLoad = min(25.0, max(totalActiveKcal / 15.0, (totalActiveKcal / baselineKcal) * 20.0))
        } else {
            let residualKcal = max(0.0, totalActiveKcal - workoutKcalTotal)
            nonWorkoutLoad = min(15.0, residualKcal / 30.0)
        }

        let totalDaily = clamp(cardioTotal + neuroTotal + nonWorkoutLoad, min: 0.0, max: 200.0)
        return (totalDaily, cardioTotal, neuroTotal)
    }

    static func compute(
        rawMetrics: RawDayMetrics,
        history: [DailyBaselineSample],
        userGoalsMaxHeartRateBpm: Int? = nil,
        calendar: Calendar = .current
    ) -> FatigueResult {
        let targetDayStart = calendar.startOfDay(for: rawMetrics.date)
        // Últimos 28 dias do calendário (não as últimas 28 entradas, que pulavam semanas quando faltavam dias).
        let windowStart = calendar.date(byAdding: .day, value: -28, to: targetDayStart)
            ?? targetDayStart.addingTimeInterval(-28 * 86_400)
        let priorHistory = history
            .filter {
                let day = calendar.startOfDay(for: $0.date)
                return day < targetDayStart && day >= windowStart
            }
            .sorted { $0.date < $1.date }

        let baselineActiveKcalValues = priorHistory.compactMap(\.activeEnergyKcal).filter { $0 > 0 }
        let baselineActiveKcal: Double? = baselineActiveKcalValues.isEmpty
            ? nil
            : baselineActiveKcalValues.reduce(0, +) / Double(baselineActiveKcalValues.count)

        let rhrRef = rawMetrics.nightRecovery?.nightLowest30mHRBpm
            ?? rawMetrics.restingHeartRateBpm
            ?? priorHistory.compactMap(\.restingHeartRateBpm).last
            ?? 60.0

        let hrMax = rawMetrics.biometricProfile.effectiveMaxHeartRate(
            userGoalsMaxHeartRateBpm: userGoalsMaxHeartRateBpm
        )

        let loadBreakdown = computeDailyLoadBreakdown(
            workouts: rawMetrics.workouts,
            activeEnergyKcal: rawMetrics.activeEnergyKcal,
            restingHeartRateBpm: rhrRef,
            baselineActiveEnergyKcal: baselineActiveKcal,
            heartRateSamples: rawMetrics.heartRateSamples,
            fiveMinuteBlocks: rawMetrics.fiveMinuteBlocks,
            maxHeartRateBpm: hrMax,
            biologicalSex: rawMetrics.biometricProfile.biologicalSex
        )
        let todayLoad = loadBreakdown.dailyLoad

        // Um valor por dia do calendário: dia sem registro entre o primeiro dia do histórico e hoje conta como
        // carga 0 (descanso), em vez de colar dias separados por semanas na média móvel.
        var loadByDay: [Date: Double] = [:]
        for sample in priorHistory {
            loadByDay[calendar.startOfDay(for: sample.date)] = sample.dailyTrainingLoad
        }
        var series: [Double] = []
        if let firstDay = loadByDay.keys.min() {
            var day = firstDay
            while day < targetDayStart {
                series.append(loadByDay[day] ?? 0)
                guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                day = next
            }
        }
        series.append(todayLoad)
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
            MetricInputItem(label: "Carga de hoje (TRIMP)", value: String(format: "%.1f u.a.", todayLoad)),
            MetricInputItem(label: "TRIMP cardio (bloco a bloco)", value: String(format: "%.1f", loadBreakdown.cardioTRIMP)),
            MetricInputItem(label: "ATL (EWMA 7d, α=0,25)", value: String(format: "%.1f", atl)),
            MetricInputItem(label: "CTL (EWMA 28d)", value: String(format: "%.1f", ctl)),
            MetricInputItem(
                label: "Treinos hoje",
                value: "\(rawMetrics.workouts.count) (\(RawSleepSummary.formatDuration(minutes: workoutMinutesTotal)))"
            ),
            MetricInputItem(label: "Dias no histórico EWMA", value: "\(series.count) dias")
        ]
        if loadBreakdown.neuromuscularLoad > 0.1 {
            inputs.append(
                MetricInputItem(
                    label: "Componente neuromuscular",
                    value: String(format: "+%.1f u.a. (força/anaeróbico)", loadBreakdown.neuromuscularLoad)
                )
            )
        }
        if let acwr {
            inputs.append(
                MetricInputItem(
                    label: "Progressão ATL / CTL",
                    value: String(format: "%.2f (contexto de carga)", acwr)
                )
            )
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
            inputsBreakdown: inputs,
            totalTRIMP: loadBreakdown.cardioTRIMP + loadBreakdown.neuromuscularLoad,
            neuromuscularLoad: loadBreakdown.neuromuscularLoad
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
        guard value.isFinite else { return minVal }
        return Swift.min(maxVal, Swift.max(minVal, value))
    }
}
