import Foundation

struct BodyBatteryEngine: Sendable {
    static let defaultStartLevel: Int = 50
    /// Teto de recarga em um único bloco de 30 min em repouso fora da janela principal de sono.
    static let maxDaytimeRestChargePerBlock: Double = 3.0
    static let maxDaytimeRestMicroChargeTotal: Double = 10.0

    static func compute(
        rawMetrics: RawDayMetrics,
        baselines: BaselineReport,
        sleepScore: SleepScoreResult,
        fatigue: FatigueResult,
        stress: StressDayResult,
        previousDayEndingLevel: Int?,
        calendar: Calendar = .current
    ) -> BodyBatteryResult {
        let startLevel = clampInt(previousDayEndingLevel ?? defaultStartLevel, min: 5, max: 95)

        // 1. Recarga noturna potencial pelo Sleep Score + ajuste fisiológico
        let sleepCharge: Double = if let score = sleepScore.score {
            Double(score) * 0.55
        } else {
            0.0
        }

        let hrvBaseline = baselines.hrvSdnnMs.mean ?? 55.0
        let hrvBonus: Double = if let hrv = rawMetrics.hrvAverageMs {
            clamp(((hrv - hrvBaseline) / max(15.0, hrvBaseline)) * 12.0, min: -6.0, max: 6.0)
        } else {
            0.0
        }

        let rhrBaseline = baselines.restingHeartRateBpm.mean ?? 58.0
        let rhrBonus: Double = if let rhr = rawMetrics.restingHeartRateBpm {
            clamp(((rhrBaseline - rhr) / 10.0) * 6.0, min: -4.0, max: 4.0)
        } else {
            0.0
        }

        let physioBonus = sleepScore.score != nil ? (hrvBonus + rhrBonus) : 0.0
        let overnightChargePotential = max(0.0, sleepCharge + physioBonus)

        // Janela de sono para distinguir blocos noturnos de blocos diurnos
        let sleepStart = rawMetrics.sleepSummary.bedtimeStart
        let sleepEnd = rawMetrics.sleepSummary.wakeTimeEnd

        func isDuringSleep(_ block: StressBlock) -> Bool {
            if let s = sleepStart, let e = sleepEnd {
                return block.startDate < e && block.endDate > s
            }
            return block.id < 14 // 00:00–07:00 fallback quando sem limites explícitos
        }

        let orderedBlocks = stress.blocks.sorted { lhs, rhs in
            if lhs.startDate != rhs.startDate {
                return lhs.startDate < rhs.startDate
            }
            return lhs.id < rhs.id
        }

        // 2. Classificação dos blocos (sono, treino, stress/repouso diurno)
        let sleepBlocks = orderedBlocks.filter { isDuringSleep($0) }
        let workoutBlocks = orderedBlocks.filter { $0.state == .workout && !isDuringSleep($0) }
        let sleepBlockIDs = Set(sleepBlocks.map(\.id))
        let workoutBlockIDs = Set(workoutBlocks.map(\.id))

        let chargePerSleepBlock = sleepBlocks.isEmpty
            ? 0.0
            : (overnightChargePotential / Double(sleepBlocks.count))

        // Drenagem de treinos aplicada exclusivamente nos blocos de treino do dia
        let workoutDrainPotential = workoutBlocks.isEmpty ? 0.0 : min(45.0, fatigue.dailyLoad * 0.35)
        let drainPerWorkoutBlock = workoutBlocks.isEmpty
            ? 0.0
            : (workoutDrainPotential / Double(workoutBlocks.count))

        // 3. Simulação sequencial bloco a bloco (fonte única de verdade, teto 100 e piso 0 em CADA passo)
        var runningLevel = Double(startLevel)
        var cumulativeDaytimeRestCharge = 0.0
        var effectiveChargedTotal = 0.0
        var effectiveDrainedTotal = 0.0
        var effectiveWorkoutDrain = 0.0
        var effectiveStressDrain = 0.0
        var effectiveRestCharge = 0.0

        var timeline: [BatteryPoint] = []
        timeline.reserveCapacity(orderedBlocks.count)

        for block in orderedBlocks {
            var blockCharge = 0.0
            var blockDrain = 0.0
            var isWorkoutStep = false
            var isDaytimeRestStep = false

            if sleepBlockIDs.contains(block.id) {
                blockCharge = chargePerSleepBlock
            } else if workoutBlockIDs.contains(block.id) {
                blockDrain = drainPerWorkoutBlock
                isWorkoutStep = true
            } else if let val = block.value {
                if val < 25 {
                    let remainingRestBudget = max(0.0, Self.maxDaytimeRestMicroChargeTotal - cumulativeDaytimeRestCharge)
                    let rawGain = min(0.8, remainingRestBudget)
                    blockCharge = min(Self.maxDaytimeRestChargePerBlock, rawGain)
                    isDaytimeRestStep = true
                } else if val >= 60 {
                    blockDrain = 1.60
                } else if val >= 35 {
                    blockDrain = 0.85
                } else {
                    blockDrain = 0.25
                }
            }

            let previousLevel = runningLevel
            let nextLevel = clamp(previousLevel + blockCharge - blockDrain, min: 0.0, max: 100.0)
            let appliedDelta = nextLevel - previousLevel

            if appliedDelta > 0 {
                effectiveChargedTotal += appliedDelta
                if isDaytimeRestStep {
                    cumulativeDaytimeRestCharge += appliedDelta
                    effectiveRestCharge += appliedDelta
                }
            } else if appliedDelta < 0 {
                let loss = -appliedDelta
                effectiveDrainedTotal += loss
                if isWorkoutStep {
                    effectiveWorkoutDrain += loss
                } else {
                    effectiveStressDrain += loss
                }
            }

            runningLevel = nextLevel

            timeline.append(
                BatteryPoint(
                    id: block.id,
                    timestamp: block.startDate,
                    level: clampInt(Int(runningLevel.rounded()), min: 0, max: 100),
                    delta: appliedDelta
                )
            )
        }

        // Fonte única de verdade: `left` é EXATAMENTE o nível do último bloco da timeline
        let finalLeft = timeline.last?.level ?? startLevel
        let totalCharged = Int(effectiveChargedTotal.rounded())
        let totalDrained = Int(effectiveDrainedTotal.rounded())

        let startSource = previousDayEndingLevel != nil ? "Saldo final de ontem (cache)" : "Fallback inicial (1º dia)"
        let inputs: [MetricInputItem] = [
            MetricInputItem(label: "Saldo inicial", value: "\(startLevel)% (\(startSource))"),
            MetricInputItem(
                label: "Recarga potencial do sono",
                value: String(format: "+%.1f pts (Sleep Score: %@)", sleepCharge, sleepScore.score.map(String.init) ?? "--")
            ),
            MetricInputItem(label: "Ajuste VFC (SDNN) + FCR", value: String(format: "%+.1f pts", physioBonus)),
            MetricInputItem(label: "Micro-recargas de descanso", value: String(format: "+%.1f pts", effectiveRestCharge)),
            MetricInputItem(label: "Recarga efetiva (teto 100%)", value: "+\(totalCharged) pts"),
            MetricInputItem(label: "Drenagem de treinos", value: String(format: "-%.1f pts (Carga %.1f)", effectiveWorkoutDrain, fatigue.dailyLoad)),
            MetricInputItem(label: "Drenagem de stress", value: String(format: "-%.1f pts", effectiveStressDrain)),
            MetricInputItem(label: "Saldo final (último bloco)", value: "\(finalLeft)%")
        ]

        return BodyBatteryResult(
            startLevel: startLevel,
            charged: totalCharged,
            drained: totalDrained,
            left: finalLeft,
            timeline: timeline,
            inputsBreakdown: inputs
        )
    }

    private static func clamp(_ value: Double, min minVal: Double, max maxVal: Double) -> Double {
        Swift.min(maxVal, Swift.max(minVal, value))
    }

    private static func clampInt(_ value: Int, min minVal: Int, max maxVal: Int) -> Int {
        Swift.min(maxVal, Swift.max(minVal, value))
    }
}
