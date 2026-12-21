import Foundation

/// Motor de Stress Fisiológico em blocos nativos de 5 minutos (Camada 4A) com:
/// - Desacoplamento de atividade física por Frequência Cardíaca Adicional (`aHR`) via passos (`hrMetExpected`).
/// - Passos dos 10 minutos anteriores também descontam (o coração demora a desacelerar depois de andar).
/// - Buffer de decaimento exponencial EPOC nas 2 horas pós-treino (`~18 bpm -> 0`, meia-vida ~28 min).
/// - Modulação por `VFC (SDNN)` dentro de ±90 minutos, até ±10 pontos e mais fraca longe da medida.
/// - Interpolação estrita apenas para lacunas curtas de até 15 minutos (`<= 3` blocos de 5 min);
///   lacunas maiores permanecem `.noData` ("Sem dados").
/// - Agregação em blocos de 30 minutos (48 num dia de 24 h) na aba `Stress` 24h.
struct StressEngine: Sendable {
    static let blockSeconds: TimeInterval = 30 * 60
    static let fiveMinSeconds: TimeInterval = 5 * 60
    static let fiveMinBlocksPerHalfHour: Int = 6
    static let hrvMatchWindowSeconds: TimeInterval = 90 * 60
    static let maxInterpolatedFiveMinGapBlocks: Int = 3 // 15 min
    /// Depois de musculação, karatê ou corrida a FC fica acima do repouso por 1–2 h (EPOC). Com só 30 min de
    /// desconto (τ = 15 min) o pós-treino marcava ~60 ("Atenção") por cerca de uma hora.
    static let epocWindowMinutes: Double = 120.0
    static let epocBasePeakBpm: Double = 18.0
    static let epocDecayTauMinutes: Double = 40.0
    /// Fração dos passos do bloco anterior (e do retrasado) que ainda conta: logo depois de subir uma escada
    /// a FC continua alta com 0 passos no bloco novo, e isso virava pico de 80+ sem motivo emocional.
    static let previousBlockStepsCarryOver: Double = 0.5
    static let twoBlocksBackStepsCarryOver: Double = 0.25
    /// Teto do ajuste por VFC. Uma única medida de SDNN de ~1 min oscila muito; antes valia ±20 pontos
    /// por até 3 horas (36 blocos).
    static let maxHRVModulationPoints: Double = 10.0
    static let maxMetabolicHRFromStepsBpm: Double = 45.0
    static let stepsToMetabolicHRSlope: Double = 0.065

    /// Calcula a FC metabólica esperada a partir dos passos do bloco de 5 min.
    static func expectedMetabolicHR(rhrBase: Double, steps: Int) -> Double {
        let stepBoost = min(maxMetabolicHRFromStepsBpm, Double(max(0, steps)) * stepsToMetabolicHRSlope)
        return rhrBase + stepBoost
    }

    /// Calcula o buffer de decaimento exponencial EPOC (bpm) nas 2 horas após o término de um treino.
    static func epocBufferBpm(
        minutesSinceWorkoutEnd: Double,
        workoutIntensityFactor: Double = 1.0
    ) -> Double {
        guard minutesSinceWorkoutEnd >= 0.0, minutesSinceWorkoutEnd <= epocWindowMinutes else {
            return 0.0
        }
        let peak = epocBasePeakBpm * clamp(workoutIntensityFactor, min: 0.85, max: 1.25)
        let decayed = peak * exp(-minutesSinceWorkoutEnd / epocDecayTauMinutes)
        return max(0.0, decayed)
    }

    /// Calcula o índice de Stress `S(t)` em `[0, 100]` para um único bloco de 5 minutos.
    static func computeBlockStress(
        avgHeartRateBpm: Double,
        rhrBase: Double,
        hrMax: Double,
        steps: Int,
        epocBufferBpm: Double,
        hrvModulationDelta: Double?
    ) -> (stress: Double, expectedMetabolicHR: Double, additionalHR: Double) {
        let hrMet = expectedMetabolicHR(rhrBase: rhrBase, steps: steps)
        let aHR = max(0.0, avgHeartRateBpm - (hrMet + max(0.0, epocBufferBpm)))
        let hrReserve = max(40.0, hrMax - rhrBase)
        let effectiveScale = max(40.0, 0.32 * hrReserve)
        let baseStress = clamp(8.0 + (aHR / effectiveScale) * 92.0, min: 5.0, max: 100.0)
        let combined = clamp(baseStress + (hrvModulationDelta ?? 0.0), min: 0.0, max: 100.0)
        return (combined, hrMet, aHR)
    }

    /// Passos que contam para a FC metabólica do bloco: os do próprio bloco ou parte dos 10 min anteriores
    /// (o que for maior). Blocos de treino não passam passos adiante (o EPOC já cobre o pós-treino).
    static func effectiveStepsWithCarryOver(
        current: Int,
        previous: Int?,
        twoBack: Int?
    ) -> Int {
        let fromPrevious = Double(max(0, previous ?? 0)) * previousBlockStepsCarryOver
        let fromTwoBack = Double(max(0, twoBack ?? 0)) * twoBlocksBackStepsCarryOver
        return max(max(0, current), Int(max(fromPrevious, fromTwoBack).rounded()))
    }

    /// Ajuste do Stress por uma medida de VFC (SDNN): VFC abaixo do normal soma, acima tira, até ±10 pontos,
    /// e o efeito diminui em linha reta até sumir a 90 min da medida.
    static func hrvModulationDelta(
        sampleSdnnMs: Double,
        baselineSdnnMs: Double,
        secondsFromSample: TimeInterval
    ) -> Double {
        let relativeDiff = (sampleSdnnMs - baselineSdnnMs) / max(15.0, baselineSdnnMs)
        let raw = clamp(-relativeDiff * 25.0, min: -maxHRVModulationPoints, max: maxHRVModulationPoints)
        let weight = clamp(1.0 - abs(secondsFromSample) / hrvMatchWindowSeconds, min: 0.0, max: 1.0)
        return raw * weight
    }

    /// Diferença típica entre o menor batimento do sono e o repouso acordado quando o Saúde não tem FC de repouso.
    static let fallbackAwakeOverSleepRestBpm: Double = 6.0
    /// Teto da diferença sono → repouso acordado (evita que um repouso alto por doença zere o Stress).
    static let maxAwakeOverSleepRestBpm: Double = 15.0

    /// Ponto zero do Stress acordado. O menor batimento de 30 min do sono é o "piso" da noite; acordado e
    /// parado o coração fica alguns batimentos acima disso. Usar o piso da noite como zero fazia ficar sentado
    /// na aula marcar 50–60 ("Atenção"). Usa a FC de repouso do Saúde (média de 60 dias), que é medida acordado.
    static func awakeRestingBaseline(
        sleepRestBase: Double,
        baselines: BaselineReport,
        rawMetrics: RawDayMetrics
    ) -> Double {
        let appleResting = baselines.restingHeartRateBpm.mean ?? rawMetrics.restingHeartRateBpm
        let candidate = appleResting.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
            ?? (sleepRestBase + fallbackAwakeOverSleepRestBpm)
        return min(sleepRestBase + maxAwakeOverSleepRestBpm, max(sleepRestBase, candidate))
    }

    static func compute(
        rawMetrics: RawDayMetrics,
        baselines: BaselineReport,
        userGoalsMaxHeartRateBpm: Int? = nil,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> StressDayResult {
        let dayStart = calendar.startOfDay(for: rawMetrics.date)
        // Duração real do dia: 23 ou 25 h na virada do horário de verão.
        let daySeconds = calendar.addingDays(1, to: dayStart).timeIntervalSince(dayStart)
        let elapsedSeconds = calendar.isDate(dayStart, inSameDayAs: now)
            ? max(0.0, now.timeIntervalSince(dayStart))
            : daySeconds
        let total30mBlocks = min(Int(daySeconds / blockSeconds), Int(elapsedSeconds / blockSeconds) + 1)
        let total5mBlocks = min(Int(daySeconds / fiveMinSeconds), Int(elapsedSeconds / fiveMinSeconds) + 1)

        let rec = baselines.recoveryBaselines
        let rhrBase = rec.rhr60Mean
            ?? rawMetrics.nightRecovery?.nightLowest30mHRBpm
            ?? rawMetrics.restingHeartRateBpm
            ?? baselines.restingHeartRateBpm.mean
            ?? 60.0
        let hrMax = Double(
            rawMetrics.biometricProfile.effectiveMaxHeartRate(
                userGoalsMaxHeartRateBpm: userGoalsMaxHeartRateBpm
            )
        )
        let hrReserve = max(40.0, hrMax - rhrBase)
        let awakeRestBase = awakeRestingBaseline(
            sleepRestBase: rhrBase,
            baselines: baselines,
            rawMetrics: rawMetrics
        )

        // Baseline estritamente de SDNN para modular as amostras `hrvSamples` (HKQuantityType .heartRateVariabilitySDNN)
        let hrvSdnnBaseline: Double = {
            if let mean = baselines.hrvSdnnMs.mean, mean > 0 {
                return mean
            }
            if let lnMean = rec.sdnnPosteriorMeanLn, lnMean.isFinite {
                return exp(lnMean)
            }
            return 55.0
        }()

        // 1. Resolver série de blocos de 5 minutos (nativa ou sintetizada a partir das amostras de FC/sono/treinos)
        let activity5mBlocks = resolveFiveMinuteBlocks(
            rawMetrics: rawMetrics,
            dayStart: dayStart,
            total5mBlocks: total5mBlocks
        )

        // Mapear janelas de término de treino (tanto de `rawMetrics.workouts` quanto de blocos `isWorkout`) para decaimento EPOC
        let workoutEnds = extractWorkoutEndEvents(
            workouts: rawMetrics.workouts,
            blocks: activity5mBlocks,
            rhrBase: rhrBase,
            hrReserve: hrReserve
        )

        var usedHRVSampleIDs: Set<UUID> = []
        var fiveMinStress: [FiveMinuteStressBlock] = []
        fiveMinStress.reserveCapacity(activity5mBlocks.count)
        var epocActiveBlocksCount = 0

        for (position, block) in activity5mBlocks.enumerated() {
            let blockCenter = block.startDate.addingTimeInterval(fiveMinSeconds / 2.0)

            let overlapsWorkout = block.isWorkout || rawMetrics.workouts.contains { workout in
                workout.startDate < block.endDate && workout.endDate > block.startDate
            }

            if overlapsWorkout {
                fiveMinStress.append(
                    FiveMinuteStressBlock(
                        id: block.index,
                        startDate: block.startDate,
                        endDate: block.endDate,
                        value: nil,
                        state: .workout,
                        isSleep: block.isSleep,
                        avgHeartRateBpm: block.avgHeartRateBpm,
                        steps: block.steps,
                        expectedMetabolicHRBpm: nil,
                        epocBufferBpm: 0.0,
                        additionalHeartRateBpm: nil,
                        hrvModulationDelta: nil
                    )
                )
                continue
            }

            guard let avgHR = block.avgHeartRateBpm, avgHR.isFinite, avgHR > 0 else {
                fiveMinStress.append(
                    FiveMinuteStressBlock(
                        id: block.index,
                        startDate: block.startDate,
                        endDate: block.endDate,
                        value: nil,
                        state: .noData,
                        isSleep: block.isSleep,
                        avgHeartRateBpm: nil,
                        steps: block.steps,
                        expectedMetabolicHRBpm: nil,
                        epocBufferBpm: 0.0,
                        additionalHeartRateBpm: nil,
                        hrvModulationDelta: nil
                    )
                )
                continue
            }

            // Decaimento EPOC nas 2 horas após o término de qualquer treino anterior a este bloco
            var activeEpocBpm = 0.0
            for event in workoutEnds where event.endDate <= block.startDate {
                let minsSinceEnd = blockCenter.timeIntervalSince(event.endDate) / 60.0
                if minsSinceEnd >= 0.0 && minsSinceEnd <= epocWindowMinutes {
                    let candidate = epocBufferBpm(
                        minutesSinceWorkoutEnd: minsSinceEnd,
                        workoutIntensityFactor: event.intensityFactor
                    )
                    activeEpocBpm = max(activeEpocBpm, candidate)
                }
            }
            if activeEpocBpm > 0.25 {
                epocActiveBlocksCount += 1
            }

            // Modulação por VFC (SDNN) dentro de ±90 minutos
            let nearestHRV = rawMetrics.hrvSamples
                .map { sample in (sample, abs(sample.date.timeIntervalSince(blockCenter))) }
                .filter { $0.1 <= hrvMatchWindowSeconds && $0.0.isPlausibleHRV }
                .min(by: { $0.1 < $1.1 })

            let hrvDelta: Double?
            if let match = nearestHRV {
                usedHRVSampleIDs.insert(match.0.id)
                hrvDelta = hrvModulationDelta(
                    sampleSdnnMs: match.0.value,
                    baselineSdnnMs: hrvSdnnBaseline,
                    secondsFromSample: match.1
                )
            } else {
                hrvDelta = nil
            }

            // Passos dos 10 min anteriores (só blocos vizinhos de verdade e fora de treino)
            func carriedSteps(back: Int) -> Int? {
                let pos = position - back
                guard pos >= 0 else { return nil }
                let prior = activity5mBlocks[pos]
                guard prior.index == block.index - back, !prior.isWorkout else { return nil }
                return prior.steps
            }
            let effectiveSteps = effectiveStepsWithCarryOver(
                current: block.steps,
                previous: carriedSteps(back: 1),
                twoBack: carriedSteps(back: 2)
            )

            let computed = computeBlockStress(
                avgHeartRateBpm: avgHR,
                rhrBase: block.isSleep ? rhrBase : awakeRestBase,
                hrMax: hrMax,
                steps: effectiveSteps,
                epocBufferBpm: activeEpocBpm,
                hrvModulationDelta: hrvDelta
            )

            fiveMinStress.append(
                FiveMinuteStressBlock(
                    id: block.index,
                    startDate: block.startDate,
                    endDate: block.endDate,
                    value: computed.stress,
                    state: .measured,
                    isSleep: block.isSleep,
                    avgHeartRateBpm: avgHR,
                    steps: block.steps,
                    expectedMetabolicHRBpm: computed.expectedMetabolicHR,
                    epocBufferBpm: activeEpocBpm,
                    additionalHeartRateBpm: computed.additionalHR,
                    hrvModulationDelta: hrvDelta
                )
            )
        }

        // 2. Interpolar SOMENTE lacunas curtas de até 15 minutos (<= 3 blocos de 5 min) cercadas por .measured.
        // Lacunas >= 20 minutos (>= 4 blocos) permanecem .noData ("Sem dados") sem pontes falsas.
        var idx5 = 0
        while idx5 < fiveMinStress.count {
            if fiveMinStress[idx5].state == .noData {
                let gapStart = idx5
                while idx5 < fiveMinStress.count && fiveMinStress[idx5].state == .noData {
                    idx5 += 1
                }
                let gapEnd = idx5 - 1
                let gapLength = gapEnd - gapStart + 1

                if gapLength <= maxInterpolatedFiveMinGapBlocks,
                   gapStart > 0,
                   gapEnd + 1 < fiveMinStress.count,
                   fiveMinStress[gapStart - 1].state == .measured,
                   fiveMinStress[gapEnd + 1].state == .measured,
                   let prevVal = fiveMinStress[gapStart - 1].value,
                   let nextVal = fiveMinStress[gapEnd + 1].value {
                    for offset in 0..<gapLength {
                        let targetIdx = gapStart + offset
                        let frac = Double(offset + 1) / Double(gapLength + 1)
                        let interpVal = clamp(prevVal + (nextVal - prevVal) * frac, min: 0.0, max: 100.0)
                        let orig = fiveMinStress[targetIdx]
                        fiveMinStress[targetIdx] = FiveMinuteStressBlock(
                            id: orig.id,
                            startDate: orig.startDate,
                            endDate: orig.endDate,
                            value: interpVal,
                            state: .interpolated,
                            isSleep: orig.isSleep,
                            avgHeartRateBpm: nil,
                            steps: orig.steps,
                            expectedMetabolicHRBpm: nil,
                            epocBufferBpm: 0.0,
                            additionalHeartRateBpm: nil,
                            hrvModulationDelta: nil
                        )
                    }
                }
            } else {
                idx5 += 1
            }
        }

        // 3. Stress noturno médio nos blocos de sono (alimenta o freio de dominância simpática na Bateria)
        let nightStressValues = fiveMinStress
            .filter { $0.isSleep && ($0.state == .measured || $0.state == .interpolated) }
            .compactMap(\.value)
        let nightStressAverage: Double? = nightStressValues.isEmpty
            ? nil
            : (nightStressValues.reduce(0.0, +) / Double(nightStressValues.count))

        // 4. Agregação nos blocos de 30 minutos exibidos na aba Stress 24h
        var blocks30m: [StressBlock] = []
        blocks30m.reserveCapacity(total30mBlocks)
        let subBlocksByHalfHour = Dictionary(grouping: fiveMinStress, by: { $0.id / fiveMinBlocksPerHalfHour })

        for idx30 in 0..<total30mBlocks {
            let bStart = dayStart.addingTimeInterval(Double(idx30) * blockSeconds)
            let bEnd = bStart.addingTimeInterval(blockSeconds)
            let subBlocks = subBlocksByHalfHour[idx30] ?? []
            let measuredSubs = subBlocks.filter { $0.state == .measured && $0.value != nil }

            // O treino toma a meia hora quando ocupa pelo menos metade dela ou não sobra leitura fora dele. Antes,
            // uma caminhada de 10 min na virada da meia hora apagava uma hora inteira de Stress já medido.
            let workoutSubCount = subBlocks.filter { $0.state == .workout }.count
            if workoutSubCount > 0, workoutSubCount * 2 >= fiveMinBlocksPerHalfHour || measuredSubs.isEmpty {
                blocks30m.append(
                    StressBlock(
                        id: idx30,
                        startDate: bStart,
                        endDate: bEnd,
                        value: nil,
                        state: .workout,
                        avgHeartRateBpm: nil,
                        hrvModulationDelta: nil
                    )
                )
                continue
            }

            if !measuredSubs.isEmpty {
                let vals = measuredSubs.compactMap(\.value)
                let avgVal = vals.reduce(0.0, +) / Double(vals.count)
                let hrs = measuredSubs.compactMap(\.avgHeartRateBpm)
                let avgHR: Double? = hrs.isEmpty ? nil : (hrs.reduce(0.0, +) / Double(hrs.count))
                let deltas = measuredSubs.compactMap(\.hrvModulationDelta)
                let avgDelta: Double? = deltas.isEmpty ? nil : (deltas.reduce(0.0, +) / Double(deltas.count))

                blocks30m.append(
                    StressBlock(
                        id: idx30,
                        startDate: bStart,
                        endDate: bEnd,
                        value: Int(clamp(avgVal, min: 0.0, max: 100.0).rounded()),
                        state: .measured,
                        avgHeartRateBpm: avgHR,
                        hrvModulationDelta: avgDelta
                    )
                )
                continue
            }

            let interpSubs = subBlocks.filter { $0.state == .interpolated && $0.value != nil }
            if !interpSubs.isEmpty {
                let vals = interpSubs.compactMap(\.value)
                let avgVal = vals.reduce(0.0, +) / Double(vals.count)
                blocks30m.append(
                    StressBlock(
                        id: idx30,
                        startDate: bStart,
                        endDate: bEnd,
                        value: Int(clamp(avgVal, min: 0.0, max: 100.0).rounded()),
                        state: .interpolated,
                        avgHeartRateBpm: nil,
                        hrvModulationDelta: nil
                    )
                )
                continue
            }

            blocks30m.append(
                StressBlock(
                    id: idx30,
                    startDate: bStart,
                    endDate: bEnd,
                    value: nil,
                    state: .noData,
                    avgHeartRateBpm: nil,
                    hrvModulationDelta: nil
                )
            )
        }

        let validValues = blocks30m.compactMap(\.value)
        let lowest = validValues.min()
        let highest = validValues.max()
        let current = blocks30m.last(where: { $0.value != nil })?.value
        let average: Int? = validValues.isEmpty
            ? nil
            : Int((Double(validValues.reduce(0, +)) / Double(validValues.count)).rounded())

        let measuredCount = blocks30m.filter { $0.state == .measured }.count
        let interpolatedCount = blocks30m.filter { $0.state == .interpolated }.count
        let workoutCount = blocks30m.filter { $0.state == .workout }.count
        let noDataCount = blocks30m.filter { $0.state == .noData }.count

        var inputs: [MetricInputItem] = [
            MetricInputItem(label: "FCR de referência", value: String(format: "%.0f bpm (FC máx %.0f)", rhrBase, hrMax)),
            MetricInputItem(label: "Baseline VFC (SDNN)", value: String(format: "%.1f ms", hrvSdnnBaseline)),
            MetricInputItem(label: "Desacoplamento aHR", value: "Passos (+10 min) + EPOC pós-treino (2 h)"),
            MetricInputItem(label: "Amostras VFC (SDNN) ±90m", value: "\(usedHRVSampleIDs.count) de \(rawMetrics.hrvSamples.count)"),
            MetricInputItem(
                label: "Blocos 30 min (5m nativo)",
                value: "\(measuredCount) medidos • \(interpolatedCount) interp. • \(workoutCount) treino • \(noDataCount) sem dados"
            )
        ]
        if epocActiveBlocksCount > 0 {
            inputs.append(
                MetricInputItem(
                    label: "Recuperação EPOC ativa",
                    value: DurationFormatter.formatHoursMinutes(totalMinutes: epocActiveBlocksCount * 5)
                )
            )
        }
        if let nightAvg = nightStressAverage {
            inputs.append(
                MetricInputItem(
                    label: "Stress médio no sono",
                    value: "\(Int(nightAvg.rounded()))/100"
                )
            )
        }

        return StressDayResult(
            blocks: blocks30m,
            lowest: lowest,
            current: current,
            highest: highest,
            average: average,
            measuredBlockCount: measuredCount,
            interpolatedBlockCount: interpolatedCount,
            workoutBlockCount: workoutCount,
            noDataBlockCount: noDataCount,
            hrvSamplesUsedCount: usedHRVSampleIDs.count,
            inputsBreakdown: inputs,
            fiveMinuteBlocks: fiveMinStress,
            nightStressAverage: nightStressAverage,
            epocActiveBlocksCount: epocActiveBlocksCount
        )
    }

    // MARK: - Helpers

    private struct WorkoutEndEvent {
        let endDate: Date
        let intensityFactor: Double
    }

    private static func extractWorkoutEndEvents(
        workouts: [RawWorkoutSummary],
        blocks: [FiveMinuteActivityBlock],
        rhrBase: Double,
        hrReserve: Double
    ) -> [WorkoutEndEvent] {
        var events: [WorkoutEndEvent] = workouts.map { workout in
            let factor: Double
            if let avgHR = workout.avgHeartRateBpm, avgHR.isFinite {
                let hrr = clamp((avgHR - rhrBase) / max(40.0, hrReserve), min: 0.0, max: 1.0)
                factor = 0.85 + 0.40 * hrr
            } else {
                factor = 1.0
            }
            return WorkoutEndEvent(endDate: workout.endDate, intensityFactor: factor)
        }

        // Também detecta finais de blocos `isWorkout == true` caso fixtures/blocos não tenham `RawWorkoutSummary` explícito
        var i = 0
        while i < blocks.count {
            if blocks[i].isWorkout {
                var maxHR: Double = 0.0
                var lastEnd = blocks[i].endDate
                while i < blocks.count && blocks[i].isWorkout {
                    lastEnd = blocks[i].endDate
                    if let hr = blocks[i].avgHeartRateBpm, hr.isFinite {
                        maxHR = max(maxHR, hr)
                    }
                    i += 1
                }
                let alreadyTracked = events.contains { abs($0.endDate.timeIntervalSince(lastEnd)) < 360 }
                if !alreadyTracked {
                    let hrr = maxHR > 0 ? clamp((maxHR - rhrBase) / max(40.0, hrReserve), min: 0.0, max: 1.0) : 0.65
                    events.append(WorkoutEndEvent(endDate: lastEnd, intensityFactor: 0.85 + 0.40 * hrr))
                }
            } else {
                i += 1
            }
        }

        return events
    }

    private static func resolveFiveMinuteBlocks(
        rawMetrics: RawDayMetrics,
        dayStart: Date,
        total5mBlocks: Int
    ) -> [FiveMinuteActivityBlock] {
        if !rawMetrics.fiveMinuteBlocks.isEmpty {
            let sorted = rawMetrics.fiveMinuteBlocks.sorted { lhs, rhs in
                if lhs.index != rhs.index { return lhs.index < rhs.index }
                return lhs.startDate < rhs.startDate
            }
            return Array(sorted.prefix(total5mBlocks))
        }

        var hrSumByBlock: [Int: Double] = [:]
        var hrCountByBlock: [Int: Int] = [:]
        for sample in rawMetrics.heartRateSamples where sample.isPlausibleHeartRate {
            let idx = Int(floor(sample.date.timeIntervalSince(dayStart) / fiveMinSeconds))
            guard idx >= 0 && idx < total5mBlocks else { continue }
            hrSumByBlock[idx, default: 0.0] += sample.value
            hrCountByBlock[idx, default: 0] += 1
        }

        let sleepStart = rawMetrics.sleepSummary.bedtimeStart
        let sleepEnd = rawMetrics.sleepSummary.wakeTimeEnd
        let hasSleep = rawMetrics.sleepSummary.totalAsleepMinutes > 0

        var blocks: [FiveMinuteActivityBlock] = []
        blocks.reserveCapacity(total5mBlocks)

        for idx in 0..<total5mBlocks {
            let bStart = dayStart.addingTimeInterval(Double(idx) * fiveMinSeconds)
            let bEnd = bStart.addingTimeInterval(fiveMinSeconds)
            let isSleep: Bool = {
                guard hasSleep, let s = sleepStart, let e = sleepEnd else { return false }
                return bStart < e && bEnd > s
            }()
            let isWorkout = rawMetrics.workouts.contains { $0.startDate < bEnd && $0.endDate > bStart }
            let avgHR: Double? = {
                if let count = hrCountByBlock[idx], count > 0, let sum = hrSumByBlock[idx] {
                    return sum / Double(count)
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
}
