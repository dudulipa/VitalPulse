import Foundation

struct BodyBatteryEngine: Sendable {
    static let defaultStartLevel: Int = 50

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

        // 1. Recarga noturna pelo Sleep Score + ajuste fisiológico
        let sleepCharge: Double
        if let score = sleepScore.score {
            sleepCharge = Double(score) * 0.55
        } else {
            sleepCharge = 0.0
        }

        let hrvBaseline = baselines.hrvSdnnMs.mean ?? 55.0
        let hrvBonus: Double
        if let hrv = rawMetrics.hrvAverageMs {
            hrvBonus = clamp(((hrv - hrvBaseline) / max(15.0, hrvBaseline)) * 12.0, min: -6.0, max: 6.0)
        } else {
            hrvBonus = 0.0
        }

        let rhrBaseline = baselines.restingHeartRateBpm.mean ?? 58.0
        let rhrBonus: Double
        if let rhr = rawMetrics.restingHeartRateBpm {
            rhrBonus = clamp(((rhrBaseline - rhr) / 10.0) * 6.0, min: -4.0, max: 4.0)
        } else {
            rhrBonus = 0.0
        }

        let physioBonus = sleepScore.score != nil ? (hrvBonus + rhrBonus) : 0.0

        // Janela de sono para distinguir blocos noturnos de blocos diurnos
        let sleepStart = rawMetrics.sleepSummary.bedtimeStart
        let sleepEnd = rawMetrics.sleepSummary.wakeTimeEnd

        func isDuringSleep(_ block: StressBlock) -> Bool {
            if let s = sleepStart, let e = sleepEnd {
                return block.startDate < e && block.endDate > s
            }
            return block.id < 14 // 00:00–07:00 fallback quando sem limites
        }

        // 2. Micro-recargas em repouso diurno (stress < 25) + drenagem de stress diurno
        var rawRestMicroCharge = 0.0
        var stressDrain = 0.0
        var perBlockStressDelta: [Int: Double] = [:]

        for block in stress.blocks {
            if isDuringSleep(block) { continue }
            guard let val = block.value else { continue }

            if val < 25 {
                let remaining = max(0.0, 10.0 - rawRestMicroCharge)
                let gain = min(0.8, remaining)
                rawRestMicroCharge += gain
                perBlockStressDelta[block.id] = gain
            } else if val >= 60 {
                stressDrain += 1.60
                perBlockStressDelta[block.id] = -1.60
            } else if val >= 35 {
                stressDrain += 0.85
                perBlockStressDelta[block.id] = -0.85
            } else {
                stressDrain += 0.25
                perBlockStressDelta[block.id] = -0.25
            }
        }

        let overnightChargeTotal = max(0.0, sleepCharge + physioBonus)
        let totalCharged = Int(max(0.0, overnightChargeTotal + rawRestMicroCharge).rounded())

        // 3. Drenagem de treinos + stress
        let workoutDrain = min(45.0, fatigue.dailyLoad * 0.35)
        let totalDrained = Int(max(0.0, workoutDrain + stressDrain).rounded())

        let finalLeft = clampInt(startLevel + totalCharged - totalDrained, min: 0, max: 100)

        // 4. Construir curva 24h (timeline de 30 em 30 min)
        let sleepBlocks = stress.blocks.filter { isDuringSleep($0) }
        let workoutBlocks = stress.blocks.filter { $0.state == .workout }

        let chargePerSleepBlock = sleepBlocks.isEmpty ? 0.0 : (overnightChargeTotal / Double(sleepBlocks.count))
        let drainPerWorkoutBlock = workoutBlocks.isEmpty ? 0.0 : (workoutDrain / Double(workoutBlocks.count))

        var runningLevel = Double(startLevel)
        var timeline: [BatteryPoint] = []
        timeline.reserveCapacity(stress.blocks.count)

        let workoutBlockIDs = Set(workoutBlocks.map(\.id))
        let sleepBlockIDs = Set(sleepBlocks.map(\.id))

        for block in stress.blocks {
            var delta = 0.0
            if sleepBlockIDs.contains(block.id) {
                delta += chargePerSleepBlock
            } else if workoutBlockIDs.contains(block.id) {
                delta -= drainPerWorkoutBlock
            } else if let sDelta = perBlockStressDelta[block.id] {
                delta += sDelta
            }

            runningLevel = clamp(runningLevel + delta, min: 0.0, max: 100.0)
            timeline.append(
                BatteryPoint(
                    id: block.id,
                    timestamp: block.startDate,
                    level: clampInt(Int(runningLevel.rounded()), min: 0, max: 100),
                    delta: delta
                )
            )
        }

        if let lastIndex = timeline.indices.last {
            let last = timeline[lastIndex]
            timeline[lastIndex] = BatteryPoint(
                id: last.id,
                timestamp: last.timestamp,
                level: finalLeft,
                delta: last.delta
            )
        }

        let startSource = previousDayEndingLevel != nil ? "Saldo final de ontem (cache)" : "Fallback inicial (1º dia)"
        let inputs: [MetricInputItem] = [
            MetricInputItem(label: "Saldo inicial", value: "\(startLevel)% (\(startSource))"),
            MetricInputItem(label: "Recarga do sono", value: String(format: "+%.1f pts (Sleep Score: %@)", sleepCharge, sleepScore.score.map(String.init) ?? "--")),
            MetricInputItem(label: "Ajuste VFC (SDNN) + FCR", value: String(format: "%+.1f pts", physioBonus)),
            MetricInputItem(label: "Micro-recargas de descanso", value: String(format: "+%.1f pts", rawRestMicroCharge)),
            MetricInputItem(label: "Drenagem de treinos", value: String(format: "-%.1f pts (Carga %.1f)", workoutDrain, fatigue.dailyLoad)),
            MetricInputItem(label: "Drenagem de stress", value: String(format: "-%.1f pts", stressDrain)),
            MetricInputItem(label: "Saldo final (clamped 0–100)", value: "\(finalLeft)%")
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
