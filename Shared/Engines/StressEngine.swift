import Foundation

struct StressEngine: Sendable {
    static let blocksPerDay: Int = 48
    static let blockSeconds: TimeInterval = 30 * 60
    static let hrvMatchWindowSeconds: TimeInterval = 60 * 60

    static func compute(
        rawMetrics: RawDayMetrics,
        baselines: BaselineReport,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> StressDayResult {
        let dayStart = calendar.startOfDay(for: rawMetrics.date)
        let isToday = calendar.isDate(dayStart, inSameDayAs: now)

        let totalBlocks: Int
        if isToday {
            let elapsedSeconds = max(0, now.timeIntervalSince(dayStart))
            let currentIdx = Int(elapsedSeconds / blockSeconds)
            totalBlocks = min(blocksPerDay, currentIdx + 1)
        } else {
            totalBlocks = blocksPerDay
        }

        let rhrRef = rawMetrics.restingHeartRateBpm
            ?? baselines.restingHeartRateBpm.mean
            ?? 60.0
        let hrvBaseline = baselines.hrvSdnnMs.mean ?? 55.0

        var blocks: [StressBlock] = []
        blocks.reserveCapacity(totalBlocks)
        var usedHRVSampleIDs: Set<UUID> = []

        for idx in 0..<totalBlocks {
            let blockStart = dayStart.addingTimeInterval(Double(idx) * blockSeconds)
            let blockEnd = blockStart.addingTimeInterval(blockSeconds)
            let blockCenter = blockStart.addingTimeInterval(blockSeconds / 2.0)

            let overlapsWorkout = rawMetrics.workouts.contains { workout in
                workout.startDate < blockEnd && workout.endDate > blockStart
            }
            if overlapsWorkout {
                blocks.append(
                    StressBlock(
                        id: idx,
                        startDate: blockStart,
                        endDate: blockEnd,
                        value: nil,
                        state: .workout,
                        avgHeartRateBpm: nil,
                        hrvModulationDelta: nil
                    )
                )
                continue
            }

            let blockHR = rawMetrics.heartRateSamples.filter { sample in
                sample.date >= blockStart && sample.date < blockEnd
            }

            guard !blockHR.isEmpty else {
                blocks.append(
                    StressBlock(
                        id: idx,
                        startDate: blockStart,
                        endDate: blockEnd,
                        value: nil,
                        state: .noData,
                        avgHeartRateBpm: nil,
                        hrvModulationDelta: nil
                    )
                )
                continue
            }

            let avgHR = blockHR.reduce(0.0) { $0 + $1.value } / Double(blockHR.count)
            let elevation = avgHR - rhrRef
            let baseStress = clamp((elevation / 45.0) * 100.0, min: 5.0, max: 100.0)

            let nearestHRV = rawMetrics.hrvSamples
                .map { sample in (sample, abs(sample.date.timeIntervalSince(blockCenter))) }
                .filter { $0.1 <= hrvMatchWindowSeconds }
                .min(by: { $0.1 < $1.1 })?.0

            let hrvDelta: Double?
            if let hrvSample = nearestHRV {
                usedHRVSampleIDs.insert(hrvSample.id)
                let relativeDiff = (hrvSample.value - hrvBaseline) / max(15.0, hrvBaseline)
                hrvDelta = clamp(-relativeDiff * 25.0, min: -20.0, max: 20.0)
            } else {
                hrvDelta = nil
            }

            let combined = clamp(baseStress + (hrvDelta ?? 0.0), min: 0.0, max: 100.0)
            blocks.append(
                StressBlock(
                    id: idx,
                    startDate: blockStart,
                    endDate: blockEnd,
                    value: Int(combined.rounded()),
                    state: .measured,
                    avgHeartRateBpm: avgHR,
                    hrvModulationDelta: hrvDelta
                )
            )
        }

        // Interpolação SOMENTE de lacunas isoladas de 1 bloco (30 min) cercadas por dois blocos .measured.
        // Lacunas >= 2 blocos consecutivos (>= 60 min) permanecem .noData ("Sem dados").
        var idx = 0
        while idx < blocks.count {
            if blocks[idx].state == .noData {
                let gapStart = idx
                while idx < blocks.count && blocks[idx].state == .noData {
                    idx += 1
                }
                let gapEnd = idx - 1
                let gapLength = gapEnd - gapStart + 1

                if gapLength == 1,
                   gapStart > 0,
                   gapEnd + 1 < blocks.count,
                   blocks[gapStart - 1].state == .measured,
                   blocks[gapEnd + 1].state == .measured,
                   let prevVal = blocks[gapStart - 1].value,
                   let nextVal = blocks[gapEnd + 1].value {
                    let interpolated = Int((Double(prevVal + nextVal) / 2.0).rounded())
                    let original = blocks[gapStart]
                    blocks[gapStart] = StressBlock(
                        id: original.id,
                        startDate: original.startDate,
                        endDate: original.endDate,
                        value: interpolated,
                        state: .interpolated,
                        avgHeartRateBpm: nil,
                        hrvModulationDelta: nil
                    )
                }
            } else {
                idx += 1
            }
        }

        let validValues = blocks.compactMap(\.value)
        let lowest = validValues.min()
        let highest = validValues.max()
        let current = blocks.last(where: { $0.value != nil })?.value
        let average: Int? = validValues.isEmpty
            ? nil
            : Int((Double(validValues.reduce(0, +)) / Double(validValues.count)).rounded())

        let measuredCount = blocks.filter { $0.state == .measured }.count
        let interpolatedCount = blocks.filter { $0.state == .interpolated }.count
        let workoutCount = blocks.filter { $0.state == .workout }.count
        let noDataCount = blocks.filter { $0.state == .noData }.count

        let inputs: [MetricInputItem] = [
            MetricInputItem(label: "FCR de referência", value: String(format: "%.0f bpm", rhrRef)),
            MetricInputItem(label: "Baseline VFC (SDNN)", value: String(format: "%.1f ms", hrvBaseline)),
            MetricInputItem(label: "Amostras FC no dia", value: "\(rawMetrics.heartRateSamples.count)"),
            MetricInputItem(label: "Amostras VFC (SDNN) usadas", value: "\(usedHRVSampleIDs.count) de \(rawMetrics.hrvSamples.count)"),
            MetricInputItem(
                label: "Blocos (30 min)",
                value: "\(measuredCount) medidos • \(interpolatedCount) interp. • \(workoutCount) treino • \(noDataCount) sem dados"
            )
        ]

        return StressDayResult(
            blocks: blocks,
            lowest: lowest,
            current: current,
            highest: highest,
            average: average,
            measuredBlockCount: measuredCount,
            interpolatedBlockCount: interpolatedCount,
            workoutBlockCount: workoutCount,
            noDataBlockCount: noDataCount,
            hrvSamplesUsedCount: usedHRVSampleIDs.count,
            inputsBreakdown: inputs
        )
    }

    private static func clamp(_ value: Double, min minVal: Double, max maxVal: Double) -> Double {
        Swift.min(maxVal, Swift.max(minVal, value))
    }
}
