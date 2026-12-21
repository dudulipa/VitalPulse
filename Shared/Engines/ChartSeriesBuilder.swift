import Foundation

// MARK: - Timeline 24h Models

enum TimelinePointPhase: String, Sendable, Equatable {
    case sleepCharge
    case napCharge
    case awake
    case workout
    case restCharge

    var label: String {
        switch self {
        case .sleepCharge: return "Sono"
        case .napCharge: return "Cochilo"
        case .awake: return "Acordado"
        case .workout: return "Treino"
        case .restCharge: return "Repouso"
        }
    }
}

struct WorkoutChartBand: Sendable, Identifiable, Equatable {
    let id: String
    let startHour: Double
    let endHour: Double
    let label: String
    let symbolName: String

    init(
        id: String,
        startHour: Double,
        endHour: Double,
        label: String,
        symbolName: String = "figure.run"
    ) {
        self.id = id
        self.startHour = startHour
        self.endHour = endHour
        self.label = label
        self.symbolName = symbolName
    }
}

struct ChartTimeBand: Sendable, Identifiable, Equatable {
    let id: String
    let startHour: Double
    let endHour: Double
    let durationMinutes: Int
}

struct TimelineChartPoint: Sendable, Identifiable, Equatable {
    let id: Int
    let hourOfDay: Double
    let date: Date
    let batteryValue: Int
    let deltaFromStart: Int
    let phase: TimelinePointPhase
    let isCharging: Bool
    let isGap: Bool

    init(
        id: Int,
        hourOfDay: Double,
        date: Date,
        batteryValue: Int,
        deltaFromStart: Int,
        phase: TimelinePointPhase,
        isCharging: Bool = false,
        isGap: Bool = false
    ) {
        self.id = id
        self.hourOfDay = hourOfDay
        self.date = date
        self.batteryValue = batteryValue
        self.deltaFromStart = deltaFromStart
        self.phase = phase
        self.isCharging = isCharging
        self.isGap = isGap
    }
}

/// Trecho contínuo da curva da Bateria: medido, ou estimado (`isGap`, desenhado tracejado).
struct TimelineCurveSegment: Sendable, Identifiable, Equatable {
    let id: Int
    let isGap: Bool
    let points: [TimelineChartPoint]
    let minLevel: Int

    /// O ponto de fronteira entra nos dois trechos, para a linha não abrir uma fenda.
    static func split(_ points: [TimelineChartPoint]) -> [TimelineCurveSegment] {
        var runs: [[TimelineChartPoint]] = []
        for point in points {
            if let last = runs.last?.last, last.isGap == point.isGap {
                runs[runs.count - 1].append(point)
            } else {
                if !runs.isEmpty { runs[runs.count - 1].append(point) }
                runs.append([point])
            }
        }
        return runs.enumerated().compactMap { index, run in
            guard let first = run.first, let minLevel = run.map(\.batteryValue).min() else { return nil }
            return TimelineCurveSegment(id: index, isGap: first.isGap, points: run, minLevel: minLevel)
        }
    }
}

struct TimelineSeriesData: Sendable, Equatable {
    let points: [TimelineChartPoint]
    let curveSegments: [TimelineCurveSegment]
    let sleepWindowHours: ClosedRange<Double>?
    let napIntervals: [ChartTimeBand]
    let workoutIntervals: [WorkoutChartBand]
    let chargingIntervals: [ChartTimeBand]
    let gapIntervals: [ChartTimeBand]
    let peakValue: Int?
    let peakTime: Date?
    let troughValue: Int?
    let troughTime: Date?

    init(
        points: [TimelineChartPoint],
        sleepWindowHours: ClosedRange<Double>?,
        napIntervals: [ChartTimeBand] = [],
        workoutIntervals: [WorkoutChartBand],
        chargingIntervals: [ChartTimeBand] = [],
        gapIntervals: [ChartTimeBand] = [],
        peakValue: Int?,
        peakTime: Date?,
        troughValue: Int?,
        troughTime: Date?
    ) {
        self.points = points
        self.curveSegments = TimelineCurveSegment.split(points)
        self.sleepWindowHours = sleepWindowHours
        self.napIntervals = napIntervals
        self.workoutIntervals = workoutIntervals
        self.chargingIntervals = chargingIntervals
        self.gapIntervals = gapIntervals
        self.peakValue = peakValue
        self.peakTime = peakTime
        self.troughValue = troughValue
        self.troughTime = troughTime
    }

    func nearestPoint(toHour hour: Double) -> TimelineChartPoint? {
        points.min { abs($0.hourOfDay - hour) < abs($1.hourOfDay - hour) }
    }
}

// MARK: - Stress 24h Models

struct StressChartPoint: Sendable, Identifiable, Equatable {
    let id: Int
    let hourOfDay: Double
    let date: Date
    let value: Double
    let heartRateBpm: Double?
    let hrvSdnnMs: Double?
    let isInterpolated: Bool
}

struct StressChartSegment: Sendable, Identifiable, Equatable {
    let segmentID: Int
    let isInterpolated: Bool
    let points: [StressChartPoint]

    var id: Int { segmentID }
}

struct StressInspectionSlot: Sendable, Identifiable, Equatable {
    let id: Int
    let startHour: Double
    let endHour: Double
    let startDate: Date
    let endDate: Date
    let state: StressBlockState
    let value: Int?
    let heartRateBpm: Double?
    let hrvSdnnMs: Double?
    let workoutLabel: String?
}

struct StressSeriesData: Sendable, Equatable {
    let segments: [StressChartSegment]
    let noDataBands: [ChartTimeBand]
    let workoutBands: [WorkoutChartBand]
    let allBlocksByHour: [StressInspectionSlot]
    let lowestTime: Date?
    let highestTime: Date?
    let calmMinutes: Int
    let moderateMinutes: Int
    let highMinutes: Int
    let workoutMinutes: Int
    let noDataMinutes: Int

    func slot(forHour hour: Double) -> StressInspectionSlot? {
        guard !allBlocksByHour.isEmpty else { return nil }
        let clampedHour = min(max(hour, 0.0), 23.999)
        let targetIndex = Int(floor(clampedHour * 2.0))
        if let exact = allBlocksByHour.first(where: { $0.id == targetIndex }) {
            return exact
        }
        return allBlocksByHour.min {
            abs(($0.startHour + $0.endHour) / 2.0 - clampedHour)
                < abs(($1.startHour + $1.endHour) / 2.0 - clampedHour)
        }
    }
}

// MARK: - Pure Builders

enum ChartSeriesBuilder {
    static func buildTimeline(
        summary: ComputedDaySummary,
        rawMetrics: RawDayMetrics,
        calendar: Calendar = .current
    ) -> TimelineSeriesData {
        let dayStart = calendar.startOfDay(for: rawMetrics.date)
        let dayEnd = calendar.addingDays(1, to: dayStart)
        let battery = summary.bodyBattery
        let stressByID = Dictionary(summary.stress.blocks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let fiveMinByID = Dictionary(rawMetrics.fiveMinuteBlocks.map { ($0.index, $0) }, uniquingKeysWith: { first, _ in first })

        let sleepStart = rawMetrics.sleepSummary.bedtimeStart
        let sleepEnd = rawMetrics.sleepSummary.wakeTimeEnd
        let sleepWindowHours: ClosedRange<Double>? = {
            guard let s = sleepStart, let e = sleepEnd else { return nil }
            let clampedStart = max(s, dayStart)
            let clampedEnd = min(e, dayEnd)
            guard clampedEnd > clampedStart else { return nil }
            let startH = clampedHours(clampedStart.timeIntervalSince(dayStart) / 3600.0)
            let endH = clampedHours(clampedEnd.timeIntervalSince(dayStart) / 3600.0)
            guard endH > startH else { return nil }
            return startH...endH
        }()

        let workoutIntervals: [WorkoutChartBand] = rawMetrics.workouts.compactMap { workout in
            let clampedStart = max(workout.startDate, dayStart)
            let clampedEnd = min(workout.endDate, dayEnd)
            guard clampedEnd > clampedStart else { return nil }
            let startH = clampedHours(clampedStart.timeIntervalSince(dayStart) / 3600.0)
            let endH = clampedHours(clampedEnd.timeIntervalSince(dayStart) / 3600.0)
            guard endH > startH else { return nil }
            return WorkoutChartBand(
                id: workout.id.uuidString,
                startHour: startH,
                endHour: endH,
                label: workout.activityName,
                symbolName: workout.sportSymbolName
            )
        }.sorted { $0.startHour < $1.startHour }

        let allNaps = battery.naps.isEmpty ? rawMetrics.naps : battery.naps
        let napIntervals: [ChartTimeBand] = allNaps.compactMap { nap in
            let clampedStart = max(nap.startDate, dayStart)
            let clampedEnd = min(nap.endDate, dayEnd)
            guard clampedEnd > clampedStart else { return nil }
            let startH = clampedHours(clampedStart.timeIntervalSince(dayStart) / 3600.0)
            let endH = clampedHours(clampedEnd.timeIntervalSince(dayStart) / 3600.0)
            guard endH > startH else { return nil }
            return ChartTimeBand(
                id: "nap-\(nap.id.uuidString)",
                startHour: startH,
                endHour: endH,
                durationMinutes: nap.durationMinutes
            )
        }.sorted { $0.startHour < $1.startHour }

        let points: [TimelineChartPoint] = battery.timeline
            .sorted { $0.timestamp < $1.timestamp }
            .map { pt in
                let hour = clampedHours(pt.timestamp.timeIntervalSince(dayStart) / 3600.0)
                let phase: TimelinePointPhase
                if pt.isNapCharging || allNaps.contains(where: { pt.timestamp >= $0.startDate && pt.timestamp < $0.endDate }) {
                    phase = .napCharge
                } else if let block5 = fiveMinByID[pt.id], abs(block5.startDate.timeIntervalSince(pt.timestamp)) < 60 {
                    if block5.isWorkout {
                        phase = .workout
                    } else if block5.isNapCharging || block5.sleepStage == .nap {
                        phase = .napCharge
                    } else if block5.isSleep {
                        phase = .sleepCharge
                    } else if pt.delta > 0 {
                        phase = .restCharge
                    } else {
                        phase = .awake
                    }
                } else if rawMetrics.workouts.contains(where: { pt.timestamp >= $0.startDate && pt.timestamp < $0.endDate }) {
                    phase = .workout
                } else if let stressBlock = stressByID[Int(floor(hour * 2.0))], stressBlock.state == .workout {
                    phase = .workout
                } else if let s = sleepStart, let e = sleepEnd,
                          pt.timestamp >= s && pt.timestamp < e {
                    phase = .sleepCharge
                } else if pt.delta > 0 {
                    phase = .restCharge
                } else {
                    phase = .awake
                }

                return TimelineChartPoint(
                    id: pt.id,
                    hourOfDay: hour,
                    date: pt.timestamp,
                    batteryValue: min(100, max(0, pt.level)),
                    deltaFromStart: pt.level - battery.startLevel,
                    phase: phase,
                    isCharging: pt.isCharging || pt.delta > 0.01 || phase == .napCharge,
                    isGap: pt.isGap
                )
            }

        // Agrupa faixas contínuas de recarga (barra inferior com ícone ⚡) e lacunas sem leitura
        func collectBands(prefix: String, matching predicate: (TimelineChartPoint) -> Bool) -> [ChartTimeBand] {
            var result: [ChartTimeBand] = []
            var runStart: TimelineChartPoint?
            var runEnd: TimelineChartPoint?
            var count = 0

            func flush() {
                guard let s = runStart, let e = runEnd else { return }
                let endH = min(24.0, e.hourOfDay + (5.0 / 60.0))
                if endH > s.hourOfDay {
                    result.append(
                        ChartTimeBand(
                            id: "\(prefix)-\(s.id)-\(e.id)",
                            startHour: s.hourOfDay,
                            endHour: endH,
                            durationMinutes: max(5, count * 5)
                        )
                    )
                }
                runStart = nil
                runEnd = nil
                count = 0
            }

            for pt in points {
                if predicate(pt) {
                    if runStart == nil {
                        runStart = pt
                    }
                    runEnd = pt
                    count += 1
                } else {
                    flush()
                }
            }
            flush()
            return result
        }

        let chargingIntervals = collectBands(prefix: "charge") { $0.isCharging || $0.phase == .sleepCharge || $0.phase == .napCharge }
        let gapIntervals = collectBands(prefix: "gap") { $0.isGap }

        let peak = points.max { a, b in
            if a.batteryValue != b.batteryValue { return a.batteryValue < b.batteryValue }
            return a.hourOfDay > b.hourOfDay
        }
        let trough = points.min { a, b in
            if a.batteryValue != b.batteryValue { return a.batteryValue < b.batteryValue }
            return a.hourOfDay < b.hourOfDay
        }

        return TimelineSeriesData(
            points: points,
            sleepWindowHours: sleepWindowHours,
            napIntervals: napIntervals,
            workoutIntervals: workoutIntervals,
            chargingIntervals: chargingIntervals,
            gapIntervals: gapIntervals,
            peakValue: peak?.batteryValue,
            peakTime: peak?.date,
            troughValue: trough?.batteryValue,
            troughTime: trough?.date
        )
    }

    static func buildStress(
        stress: StressDayResult,
        rawMetrics: RawDayMetrics,
        calendar: Calendar = .current
    ) -> StressSeriesData {
        let dayStart = calendar.startOfDay(for: rawMetrics.date)
        let sortedBlocks = stress.blocks.sorted { $0.id < $1.id }

        // 1. Construir índice completo de inspeção para todos os blocos
        var slots: [StressInspectionSlot] = []
        slots.reserveCapacity(sortedBlocks.count)

        var lowestVal = Int.max
        var lowestTime: Date?
        var highestVal = Int.min
        var highestTime: Date?

        var calmBlocks = 0
        var moderateBlocks = 0
        var highBlocks = 0
        var workoutBlocksCount = 0
        var noDataBlocksCount = 0

        for block in sortedBlocks {
            let startHour = clampedHours(block.startDate.timeIntervalSince(dayStart) / 3600.0)
            let endHour = clampedHours(block.endDate.timeIntervalSince(dayStart) / 3600.0)
            let center = block.startDate.addingTimeInterval(block.endDate.timeIntervalSince(block.startDate) / 2.0)

            let nearestHRV = rawMetrics.hrvSamples
                .map { ($0, abs($0.date.timeIntervalSince(center))) }
                .filter { $0.1 <= StressEngine.hrvMatchWindowSeconds }
                .min { $0.1 < $1.1 }?.0.value

            let matchedWorkoutLabel: String? = block.state == .workout
                ? rawMetrics.workouts.first(where: { $0.startDate < block.endDate && $0.endDate > block.startDate })?.activityName
                : nil

            slots.append(
                StressInspectionSlot(
                    id: block.id,
                    startHour: startHour,
                    endHour: endHour,
                    startDate: block.startDate,
                    endDate: block.endDate,
                    state: block.state,
                    value: block.value,
                    heartRateBpm: block.avgHeartRateBpm,
                    hrvSdnnMs: nearestHRV,
                    workoutLabel: matchedWorkoutLabel
                )
            )

            switch block.state {
            case .measured, .interpolated:
                if let v = block.value {
                    if v < lowestVal {
                        lowestVal = v
                        lowestTime = block.startDate
                    }
                    if v > highestVal {
                        highestVal = v
                        highestTime = block.startDate
                    }
                    // Mesmas faixas das carinhas e do Watch (0–25 / 26–50 / 51–100)
                    switch StressAnalyticsEngine.matrixLevel(for: v) {
                    case .low: calmBlocks += 1
                    case .normal: moderateBlocks += 1
                    case .high: highBlocks += 1
                    }
                }
            case .workout:
                workoutBlocksCount += 1
            case .noData:
                noDataBlocksCount += 1
            }
        }

        // 2. Segmentação estrita: quebra segmento em qualquer .noData ou .workout.
        // Blocos .interpolated ganham segmento tracejado próprio (isInterpolated = true)
        // conectando-se visualmente aos pontos .measured adjacentes sem jamais cruzar lacunas.
        var segments: [StressChartSegment] = []
        var nextSegmentID = 0
        var currentMeasuredPoints: [StressChartPoint] = []

        func makePoint(from slot: StressInspectionSlot) -> StressChartPoint? {
            guard let v = slot.value else { return nil }
            let centerHour = clampedHours((slot.startHour + slot.endHour) / 2.0)
            return StressChartPoint(
                id: slot.id,
                hourOfDay: centerHour,
                date: slot.startDate,
                value: Double(min(100, max(0, v))),
                heartRateBpm: slot.heartRateBpm,
                hrvSdnnMs: slot.hrvSdnnMs,
                isInterpolated: slot.state == .interpolated
            )
        }

        func flushMeasuredSegment() {
            guard !currentMeasuredPoints.isEmpty else { return }
            segments.append(
                StressChartSegment(
                    segmentID: nextSegmentID,
                    isInterpolated: false,
                    points: currentMeasuredPoints
                )
            )
            nextSegmentID += 1
            currentMeasuredPoints = []
        }

        for index in slots.indices {
            let slot = slots[index]
            switch slot.state {
            case .noData, .workout:
                flushMeasuredSegment()

            case .measured:
                if let pt = makePoint(from: slot) {
                    currentMeasuredPoints.append(pt)
                }

            case .interpolated:
                let prevPoint = currentMeasuredPoints.last
                flushMeasuredSegment()

                if let interpPt = makePoint(from: slot) {
                    var bridgePoints: [StressChartPoint] = []
                    if let prevPoint {
                        bridgePoints.append(prevPoint)
                    }
                    bridgePoints.append(interpPt)
                    if index + 1 < slots.count,
                       slots[index + 1].state == .measured,
                       let nextPt = makePoint(from: slots[index + 1]) {
                        bridgePoints.append(nextPt)
                    }

                    segments.append(
                        StressChartSegment(
                            segmentID: nextSegmentID,
                            isInterpolated: true,
                            points: bridgePoints
                        )
                    )
                    nextSegmentID += 1
                }
            }
        }
        flushMeasuredSegment()

        // 3. Agrupar faixas contíguas de .noData e .workout
        var noDataBands: [ChartTimeBand] = []
        var workoutBands: [WorkoutChartBand] = []

        var i = 0
        while i < slots.count {
            let state = slots[i].state
            if state == .noData {
                let startSlot = slots[i]
                var endSlot = startSlot
                var count = 1
                i += 1
                while i < slots.count && slots[i].state == .noData && slots[i].id == endSlot.id + 1 {
                    endSlot = slots[i]
                    count += 1
                    i += 1
                }
                noDataBands.append(
                    ChartTimeBand(
                        id: "nodata-\(startSlot.id)-\(endSlot.id)",
                        startHour: startSlot.startHour,
                        endHour: endSlot.endHour,
                        durationMinutes: count * 30
                    )
                )
            } else if state == .workout {
                let startSlot = slots[i]
                var endSlot = startSlot
                let label = startSlot.workoutLabel ?? "Treino"
                i += 1
                while i < slots.count && slots[i].state == .workout && slots[i].id == endSlot.id + 1 {
                    endSlot = slots[i]
                    i += 1
                }
                workoutBands.append(
                    WorkoutChartBand(
                        id: "workout-\(startSlot.id)-\(endSlot.id)",
                        startHour: startSlot.startHour,
                        endHour: endSlot.endHour,
                        label: label
                    )
                )
            } else {
                i += 1
            }
        }

        return StressSeriesData(
            segments: segments,
            noDataBands: noDataBands,
            workoutBands: workoutBands,
            allBlocksByHour: slots,
            lowestTime: lowestTime,
            highestTime: highestTime,
            calmMinutes: calmBlocks * 30,
            moderateMinutes: moderateBlocks * 30,
            highMinutes: highBlocks * 30,
            workoutMinutes: workoutBlocksCount * 30,
            noDataMinutes: noDataBlocksCount * 30
        )
    }

    private static func clampedHours(_ hours: Double) -> Double {
        guard hours.isFinite else { return 0.0 }
        return min(24.0, max(0.0, hours))
    }
}
