import Foundation

enum MockDataScenario: String, Sendable {
    case normal
    case empty
    case calibrating

    static func parse(from arguments: [String]) -> MockDataScenario {
        guard let flagIndex = arguments.firstIndex(of: "-mockScenario") else {
            return .normal
        }
        let valueIndex = arguments.index(after: flagIndex)
        guard valueIndex < arguments.endIndex else { return .normal }
        let raw = arguments[valueIndex].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return MockDataScenario(rawValue: raw) ?? .normal
    }
}

struct MockDataSource: HealthDataSource {
    let isMock: Bool = true
    let scenario: MockDataScenario
    let simulateFullDay: Bool

    init(
        scenario: MockDataScenario = .normal,
        simulateFullDay: Bool = ProcessInfo.processInfo.arguments.contains("-screenshotFullDay")
    ) {
        self.scenario = scenario
        self.simulateFullDay = simulateFullDay
    }

    func requestAuthorization() async -> HealthAuthResult {
        HealthAuthResult(
            isHealthDataAvailable: true,
            requestSucceeded: true,
            errorDescription: nil,
            timestamp: Date()
        )
    }

    func fetchTodaySteps() async -> StepsReadResult {
        let endDate = Date()
        let startDate = Calendar.current.startOfDay(for: endDate)

        if scenario == .empty {
            return StepsReadResult(
                steps: 0,
                startDate: startDate,
                endDate: endDate,
                errorDescription: nil,
                sourceLabel: "Mock (vazio)"
            )
        }

        return StepsReadResult(
            steps: 6420,
            startDate: startDate,
            endDate: endDate,
            errorDescription: nil,
            sourceLabel: "Mock (dados sintéticos)"
        )
    }

    func fetchRawMetrics(for date: Date) async -> RawDayMetrics {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)

        if scenario == .empty {
            return RawDayMetrics(
                date: dayStart,
                steps: nil,
                activeEnergyKcal: nil,
                basalEnergyKcal: nil,
                restingHeartRateBpm: nil,
                heartRateSummary: .empty,
                heartRateSamples: [],
                sleepHeartRateAvgBpm: nil,
                hrvSamples: [],
                sleepSummary: .empty,
                respiratoryRateSummary: .empty,
                wristTemperatureCelsius: nil,
                wristTemperatureDate: nil,
                heartRateRecoveryBpm: nil,
                heartRateRecoveryDate: nil,
                workouts: [],
                recentWorkouts: [],
                metricErrors: [:],
                fetchedAt: Date()
            )
        }

        let todayStart = calendar.startOfDay(for: Date())
        let offset = max(0, calendar.dateComponents([.day], from: dayStart, to: todayStart).day ?? 0)
        let seed = offset % 7

        let stepsTable = [6420, 9180, 5310, 7840, 11250, 4890, 8450]
        let activeKcalTable = [485.0, 640.0, 390.0, 560.0, 790.0, 320.0, 615.0]
        let basalKcalTable = [1680.0, 1715.0, 1690.0, 1705.0, 1730.0, 1675.0, 1710.0]
        let rhrTable = [54.0, 52.0, 57.0, 55.0, 51.0, 58.0, 53.0]
        let sleepHRTable = [51.0, 49.0, 54.0, 52.0, 48.0, 55.0, 50.0]
        let hrvBaseTable = [64.0, 71.0, 53.0, 61.0, 76.0, 49.0, 67.0]
        let remTable = [96, 108, 82, 91, 114, 76, 102]
        let coreTable = [278, 294, 245, 268, 302, 238, 286]
        let deepTable = [74, 86, 58, 70, 92, 54, 79]
        let awakeTable = [18, 12, 27, 21, 10, 32, 16]
        let respTable = [14.2, 13.8, 15.1, 14.4, 13.6, 15.4, 14.0]
        let tempTable = [36.42, 36.38, 36.61, 36.45, 36.34, 36.68, 36.40]
        let recoveryTable = [31.0, 36.0, 25.0, 29.0, 38.0, 22.0, 33.0]

        let rhr = rhrTable[seed]
        let baseHRV = hrvBaseTable[seed]
        let hrvHours = [2, 5, 8, 13, 18]
        let hrvOffsets = [6.0, 11.0, -3.0, -7.0, -2.0]
        let hrvSamples: [TimedMetricSample] = zip(hrvHours, hrvOffsets).map { hour, delta in
            let sampleDate = calendar.date(bySettingHour: hour, minute: 15, second: 0, of: dayStart) ?? dayStart
            return TimedMetricSample(
                value: max(18.0, (baseHRV + delta).rounded()),
                date: sampleDate,
                sourceName: "Apple Watch (Mock)"
            )
        }.reversed()

        let rem = remTable[seed]
        let core = coreTable[seed]
        let deep = deepTable[seed]
        let awake = awakeTable[seed]
        let totalAsleep = rem + core + deep
        let inBed = totalAsleep + awake + 14

        let previousDay = calendar.date(byAdding: .day, value: -1, to: dayStart) ?? dayStart.addingTimeInterval(-86_400)
        let bedtime = calendar.date(bySettingHour: 23, minute: 12, second: 0, of: previousDay)
        let wakeTime = calendar.date(bySettingHour: 6, minute: 54, second: 0, of: dayStart)

        let sleepSummary = RawSleepSummary(
            totalAsleepMinutes: totalAsleep,
            remMinutes: rem,
            coreMinutes: core,
            deepMinutes: deep,
            unspecifiedMinutes: 0,
            awakeMinutes: awake,
            inBedMinutes: inBed,
            bedtimeStart: bedtime,
            wakeTimeEnd: wakeTime,
            selectedSourceDescription: "Apple Watch (prioritário)",
            rawSampleCount: 24 + seed
        )

        // Gerar amostras intra-dia de FC (blocos de 30 min):
        // - Bloco 23 (11:30–12:00): lacuna isolada de 30 min -> .interpolated
        // - Blocos 28, 29, 30 (14:00–15:30): lacuna de 90 min simulando relógio carregando -> .noData ("Sem dados")
        var hrSamples: [TimedMetricSample] = []
        let isToday = calendar.isDateInToday(date)
        let now: Date = {
            if isToday && simulateFullDay {
                return calendar.date(bySettingHour: 19, minute: 30, second: 0, of: dayStart) ?? Date()
            }
            return Date()
        }()
        for blockIdx in 0..<48 {
            if blockIdx == 23 { continue }
            if blockIdx >= 28 && blockIdx <= 30 { continue }

            let blockStart = dayStart.addingTimeInterval(Double(blockIdx) * 1800.0)
            if isToday && blockStart > now { break }

            let baseBPM: Double
            switch blockIdx {
            case 0..<14: // Sono (00:00–07:00)
                baseBPM = sleepHRTable[seed] + Double(blockIdx % 3)
            case 15..<17: // Corrida matinal (07:30–08:30)
                baseBPM = 152.0 + Double(seed)
            case 17..<27: // Manhã de trabalho
                baseBPM = rhr + 14.0 + Double((blockIdx + seed) % 10)
            case 31..<36: // Tarde moderada/alta
                baseBPM = rhr + 21.0 + Double((blockIdx + seed) % 12)
            case 36..<38: // Musculação (18:00–19:00)
                baseBPM = 122.0 + Double(seed)
            default: // Noite calma
                baseBPM = rhr + 7.0 + Double(blockIdx % 5)
            }

            for minuteOffset in [5.0, 15.0, 25.0] {
                let sampleDate = blockStart.addingTimeInterval(minuteOffset * 60.0)
                if isToday && sampleDate > now { break }
                let jitter = (minuteOffset - 15.0) * 0.15
                hrSamples.append(
                    TimedMetricSample(
                        value: (baseBPM + jitter).rounded(),
                        date: sampleDate,
                        sourceName: "Apple Watch (Mock)"
                    )
                )
            }
        }

        let hrValues = hrSamples.map(\.value)
        let hrSummary: HeartRateDaySummary
        if hrValues.isEmpty {
            hrSummary = .empty
        } else {
            hrSummary = HeartRateDaySummary(
                minBpm: hrValues.min(),
                maxBpm: hrValues.max(),
                avgBpm: hrValues.reduce(0, +) / Double(hrValues.count),
                latestBpm: hrSamples.last?.value,
                sampleCount: hrValues.count
            )
        }

        let respAvg = respTable[seed]
        let respSummary = MetricRangeSummary(
            avg: respAvg,
            min: respAvg - 1.4,
            max: respAvg + 1.8,
            sampleCount: 38 + seed * 3
        )

        let runStart = calendar.date(bySettingHour: 7, minute: 30, second: 0, of: dayStart) ?? dayStart
        let runDuration: Double = Double(38 + seed * 3) * 60.0
        let runEnd = runStart.addingTimeInterval(runDuration)
        let runRoutePoints: [RoutePoint] = (0..<342).map { idx in
            let step = Double(idx) * 0.0001
            return RoutePoint(
                latitude: -23.5874 + step,
                longitude: -46.6576 + step * 0.6,
                altitude: 760.0 + Double(idx % 12),
                timestamp: runStart.addingTimeInterval(Double(idx) * 6.0)
            )
        }
        let outdoorRun = RawWorkoutSummary(
            id: UUID(),
            activityTypeCode: 37,
            activityName: "Corrida",
            startDate: runStart,
            endDate: runEnd,
            durationSeconds: runDuration,
            activeEnergyKcal: 410.0 + Double(seed * 18),
            distanceMeters: 6200.0 + Double(seed * 350),
            avgHeartRateBpm: 149.0 + Double(seed),
            maxHeartRateBpm: 171.0 + Double(seed),
            hasGPSRoute: true,
            routePointCount: runRoutePoints.count,
            routePoints: runRoutePoints,
            sourceName: "Apple Watch (Mock)"
        )

        let strengthStart = calendar.date(bySettingHour: 18, minute: 10, second: 0, of: dayStart) ?? dayStart
        let strengthDuration: Double = 50.0 * 60.0
        let strengthEnd = strengthStart.addingTimeInterval(strengthDuration)
        let indoorStrength = RawWorkoutSummary(
            id: UUID(),
            activityTypeCode: 50,
            activityName: "Musculação",
            startDate: strengthStart,
            endDate: strengthEnd,
            durationSeconds: strengthDuration,
            activeEnergyKcal: 295.0 + Double(seed * 12),
            distanceMeters: nil,
            avgHeartRateBpm: 118.0 + Double(seed),
            maxHeartRateBpm: 146.0 + Double(seed),
            hasGPSRoute: false,
            routePointCount: 0,
            routePoints: [],
            sourceName: "Apple Watch (Mock)"
        )

        let dayWorkouts = [outdoorRun, indoorStrength]

        let twoDaysAgo = calendar.date(byAdding: .day, value: -2, to: dayStart) ?? dayStart
        let walkStart = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: twoDaysAgo) ?? twoDaysAgo
        let recentWalk = RawWorkoutSummary(
            id: UUID(),
            activityTypeCode: 52,
            activityName: "Caminhada",
            startDate: walkStart,
            endDate: walkStart.addingTimeInterval(35 * 60),
            durationSeconds: 35 * 60,
            activeEnergyKcal: 165.0,
            distanceMeters: 3100.0,
            avgHeartRateBpm: 104.0,
            maxHeartRateBpm: 119.0,
            hasGPSRoute: true,
            routePointCount: 186,
            routePoints: [],
            sourceName: "Apple Watch (Mock)"
        )

        let fourDaysAgo = calendar.date(byAdding: .day, value: -4, to: dayStart) ?? dayStart
        let cycleStart = calendar.date(bySettingHour: 6, minute: 45, second: 0, of: fourDaysAgo) ?? fourDaysAgo
        let recentCycle = RawWorkoutSummary(
            id: UUID(),
            activityTypeCode: 13,
            activityName: "Ciclismo",
            startDate: cycleStart,
            endDate: cycleStart.addingTimeInterval(55 * 60),
            durationSeconds: 55 * 60,
            activeEnergyKcal: 520.0,
            distanceMeters: 21400.0,
            avgHeartRateBpm: 138.0,
            maxHeartRateBpm: 164.0,
            hasGPSRoute: true,
            routePointCount: 512,
            routePoints: [],
            sourceName: "Apple Watch (Mock)"
        )

        let recentWorkouts = [outdoorRun, indoorStrength, recentWalk, recentCycle]

        // Recuperação noturna coerente (Motores v3: Lipponen-Tarvainen, mínimo de FC para Recovery Index)
        let nightSDNN = NightRecoveryMetrics.computeNightSDNN(
            hrvSamples: hrvSamples,
            sleepStart: bedtime,
            sleepEnd: wakeTime
        )
        let nightRMSSDMs = max(24.0, (baseHRV * 0.92 + 5.0).rounded())
        let nightLowest30mHR = max(42.0, sleepHRTable[seed] - 2.0)
        let sleepEfficiency = NightRecoveryMetrics.computeSleepEfficiency(
            asleepMinutes: totalAsleep,
            awakeMinutes: awake
        )
        let minSleepHRTime = calendar.date(bySettingHour: 1, minute: 10 + seed * 6, second: 0, of: dayStart)
        let nightRecovery = NightRecoveryMetrics(
            nightLnSDNN: nightSDNN.lnMedian ?? log(max(20.0, baseHRV + 6.0)),
            nightSDNNMedianMs: nightSDNN.medianMs ?? max(20.0, baseHRV + 6.0),
            nightLnRMSSD: log(nightRMSSDMs),
            nightRMSSDMs: nightRMSSDMs,
            nightLowest30mHRBpm: nightLowest30mHR,
            hoursSlept: Double(totalAsleep) / 60.0,
            sleepEfficiency: sleepEfficiency,
            minSleepHRTime: minSleepHRTime,
            minSleepHRBpm: nightLowest30mHR,
            rmssdArtifactRatio: 0.03,
            rmssdHighAnomalyFlagged: false
        )

        let biometricProfile = BiometricProfile(
            biologicalSex: .male,
            ageYears: 32,
            maxHeartRateBpm: BiometricProfile.nesHuntMaxHeartRate(ageYears: 32),
            observedWorkoutMaxHR30dBpm: 180
        )

        // Cochilo vespertino sintético (16:00–16:45, 0h 45m) para demonstrar recarga positiva + ⚡ na Timeline
        let napStart = calendar.date(bySettingHour: 16, minute: 0, second: 0, of: dayStart) ?? dayStart.addingTimeInterval(16 * 3600)
        let napEnd = napStart.addingTimeInterval(45 * 60)
        let includeNap = !isToday || now >= napEnd
        let mockNaps: [NapSession] = includeNap
            ? [
                NapSession(
                    id: UUID(uuidString: "00000000-0000-0000-0000-000000000901")!,
                    startDate: napStart,
                    endDate: napEnd,
                    durationMinutes: 45,
                    batteryGain: 0,
                    averageHR: rhr + 1.0,
                    isMock: true
                )
            ]
            : []

        // Blocos de 5 minutos realistas (sono noturno, treino com FC alta, período parado estressado,
        // lacuna de 90 min sem leitura de FC e cochilo vespertino de 45 min recarregando bateria)
        let blockCount: Int
        if isToday {
            let elapsedBlocks = Int(floor(max(0.0, now.timeIntervalSince(dayStart)) / 300.0)) + 1
            blockCount = min(288, max(1, elapsedBlocks))
        } else {
            blockCount = 288
        }

        var fiveMinuteBlocks: [FiveMinuteActivityBlock] = []
        fiveMinuteBlocks.reserveCapacity(blockCount)
        for idx in 0..<blockCount {
            let bStart = dayStart.addingTimeInterval(Double(idx) * 300.0)
            let bEnd = bStart.addingTimeInterval(300.0)
            let isPrimarySleep: Bool = {
                guard let bed = bedtime, let wake = wakeTime else { return idx < 84 }
                return bStart < wake && bEnd > bed
            }()
            let isNap = includeNap && (bStart < napEnd && bEnd > napStart)
            let isSleep = isPrimarySleep || isNap
            let isWorkout = dayWorkouts.contains { $0.startDate < bEnd && $0.endDate > bStart }

            let avgHR: Double?
            let blockSteps: Int
            let sleepStage: SleepBlockStage?

            if isNap {
                // 16:00–16:45 (9 blocos = 45 min): cochilo vespertino recarregando a Bateria Corporal
                avgHR = rhr + 1.0 + Double(idx % 2)
                blockSteps = 0
                sleepStage = .nap
            } else if isPrimarySleep {
                avgHR = sleepHRTable[seed] + Double(idx % 3) - 1.0
                blockSteps = 0
                if idx < 36 {
                    sleepStage = .deep
                } else if idx < 66 {
                    sleepStage = .core
                } else {
                    sleepStage = .rem
                }
            } else if isWorkout {
                let inRun = outdoorRun.startDate < bEnd && outdoorRun.endDate > bStart
                avgHR = inRun ? (152.0 + Double(seed)) : (120.0 + Double(seed))
                blockSteps = inRun ? 620 : 110
                sleepStage = nil
            } else if idx >= 138 && idx < 141 {
                // 11:30–11:45: lacuna curta de 15 min (3 blocos de 5 min) -> .interpolated
                avgHR = nil
                blockSteps = 10
                sleepStage = nil
            } else if idx >= 168 && idx < 186 {
                // 14:00–15:30: lacuna longa de 90 min (relógio carregando fora do pulso) -> .noData
                avgHR = nil
                blockSteps = 0
                sleepStage = nil
            } else if idx >= 156 && idx < 168 {
                // 13:00–14:00: período parado com estresse fisiológico (FC > rhr + 20, passos < 50)
                avgHR = rhr + 26.0 + Double(idx % 5)
                blockSteps = 12
                sleepStage = nil
            } else {
                // Rotina acordada normal
                avgHR = rhr + 12.0 + Double((idx + seed) % 7)
                blockSteps = (idx % 4 == 0) ? 145 : 38
                sleepStage = nil
            }

            fiveMinuteBlocks.append(
                FiveMinuteActivityBlock(
                    index: idx,
                    startDate: bStart,
                    endDate: bEnd,
                    avgHeartRateBpm: avgHR,
                    steps: blockSteps,
                    isSleep: isSleep,
                    isWorkout: isWorkout,
                    sleepStage: sleepStage,
                    isNapCharging: isNap
                )
            )
        }

        let spo2Table = [96.8, 97.4, 96.1, 97.1, 98.0, 95.9, 97.2]
        return RawDayMetrics(
            date: dayStart,
            steps: stepsTable[seed],
            activeEnergyKcal: activeKcalTable[seed],
            basalEnergyKcal: basalKcalTable[seed],
            restingHeartRateBpm: rhr,
            heartRateSummary: hrSummary,
            heartRateSamples: hrSamples,
            sleepHeartRateAvgBpm: sleepHRTable[seed],
            hrvSamples: hrvSamples,
            sleepSummary: sleepSummary,
            respiratoryRateSummary: respSummary,
            wristTemperatureCelsius: tempTable[seed],
            wristTemperatureDate: wakeTime,
            heartRateRecoveryBpm: recoveryTable[seed],
            heartRateRecoveryDate: runEnd.addingTimeInterval(60),
            workouts: dayWorkouts,
            recentWorkouts: recentWorkouts,
            metricErrors: [:],
            fetchedAt: now,
            fiveMinuteBlocks: fiveMinuteBlocks,
            nightRecovery: nightRecovery,
            biometricProfile: biometricProfile,
            naps: mockNaps,
            oxygenSaturationPercent: spo2Table[seed],
            vo2MaxMlKgMin: 49.4 + Double(seed % 3) * 0.4,
            leanBodyMassKg: 62.5,
            waistCircumferenceCm: 81.0,
            appleExerciseMinutes: 54.0 + Double(seed * 4)
        )
    }

    func fetchBaselineHistory(endingAt date: Date, days: Int) async -> [DailyBaselineSample] {
        guard days > 0 else { return [] }
        if scenario == .empty {
            return []
        }

        let effectiveDays = scenario == .calibrating ? min(days, 4) : days
        let calendar = Calendar.current
        let targetDayStart = calendar.startOfDay(for: date)

        // 3 dias intencionalmente sem leitura fisiológica (relógio fora do pulso) para validar lacunas "Sem dados"
        let intentionalGapOffsets: Set<Int> = scenario == .calibrating ? [] : [4, 19, 52]

        let sleepPattern = [458, 486, 418, 472, 498, 434, 466]
        let remPattern = [94, 108, 82, 95, 112, 86, 100]
        let deepPattern = [72, 84, 60, 74, 90, 64, 78]
        let rhrPattern = [54.0, 53.0, 56.0, 55.0, 52.0, 57.0, 54.0]
        let sleepHRPattern = [51.0, 50.0, 53.0, 52.0, 49.0, 54.0, 51.0]
        let hrvPattern = [62.0, 68.0, 54.0, 60.0, 73.0, 52.0, 66.0]
        let respPattern = [14.2, 13.9, 14.8, 14.3, 13.7, 15.0, 14.1]
        let tempPattern = [36.42, 36.38, 36.52, 36.44, 36.36, 36.55, 36.41]
        let kcalPattern = [490.0, 635.0, 360.0, 545.0, 740.0, 315.0, 590.0]
        let stepsPattern = [7650, 10_240, 5420, 8610, 11_850, 4980, 9120]
        let loadPattern = [48.0, 64.0, 22.0, 52.0, 76.0, 18.0, 58.0]
        let workoutMinPattern = [42, 55, 0, 48, 65, 0, 50]
        let workoutCountPattern = [1, 1, 0, 1, 2, 0, 1]
        let workoutKcalPattern = [415.0, 490.0, 0.0, 380.0, 610.0, 0.0, 445.0]
        let stressAvgPattern = [31.0, 27.0, 44.0, 34.0, 24.0, 48.0, 29.0]

        var samples: [DailyBaselineSample] = []
        samples.reserveCapacity(effectiveDays)

        let atlAlpha = 2.0 / 8.0
        var rollingATL = 44.0
        var rollingBattery = 64

        for offset in stride(from: effectiveDays, through: 1, by: -1) {
            guard let dayDate = calendar.date(byAdding: .day, value: -offset, to: targetDayStart) else {
                continue
            }
            let dayStart = calendar.startOfDay(for: dayDate)
            let idx = offset % 7
            // Leve progressão realista ao longo dos 90 dias (melhora gradual de condicionamento)
            let longWave = sin(Double(offset) * 0.22)
            let recentBoost = Double(max(0, 90 - offset)) / 90.0

            if intentionalGapOffsets.contains(offset) {
                let restLoad = 12.0
                rollingATL = atlAlpha * restLoad + (1.0 - atlAlpha) * rollingATL
                samples.append(
                    DailyBaselineSample(
                        dayKey: DayKey.string(for: dayStart, calendar: calendar),
                        date: dayStart,
                        totalSleepMinutes: 0,
                        remMinutes: 0,
                        deepMinutes: 0,
                        restingHeartRateBpm: nil,
                        sleepHeartRateAvgBpm: nil,
                        hrvSdnAvgMs: nil,
                        respiratoryRateAvg: nil,
                        wristTemperatureCelsius: nil,
                        activeEnergyKcal: 265.0,
                        dailyTrainingLoad: restLoad,
                        steps: 4210,
                        workoutMinutes: 0,
                        workoutCount: 0,
                        workoutActiveCaloriesKcal: 0.0,
                        bodyBatteryLeft: nil,
                        bodyBatteryCharged: nil,
                        bodyBatteryDrained: nil,
                        fatigueATL: rollingATL,
                        stressAverage: nil,
                        stressLowest: nil,
                        stressHighest: nil
                    )
                )
                continue
            }

            let sleepMin = max(340, min(570, sleepPattern[idx] + Int((longWave * 18.0 + recentBoost * 10.0).rounded())))
            let remMin = max(55, remPattern[idx] + Int((longWave * 6.0).rounded()))
            let deepMin = max(45, deepPattern[idx] + Int((longWave * 5.0).rounded()))
            let hrv = max(32.0, (hrvPattern[idx] + longWave * 5.0 + recentBoost * 4.5).rounded())
            let rhr = max(45.0, (rhrPattern[idx] - recentBoost * 1.5 + longWave * 1.2).rounded())
            let sleepHR = max(42.0, (sleepHRPattern[idx] - recentBoost * 1.2 + longWave * 1.1).rounded())
            let resp = ((respPattern[idx] + longWave * 0.35) * 10.0).rounded() / 10.0
            let temp = ((tempPattern[idx] + longWave * 0.08) * 100.0).rounded() / 100.0
            let kcal = max(220.0, (kcalPattern[idx] + longWave * 45.0).rounded())
            let steps = max(2500, stepsPattern[idx] + Int((longWave * 750.0).rounded()))
            let load = max(10.0, loadPattern[idx] + longWave * 8.0)

            rollingATL = atlAlpha * load + (1.0 - atlAlpha) * rollingATL

            let stressAvg = min(78.0, max(14.0, (stressAvgPattern[idx] - recentBoost * 3.0 + longWave * 5.0).rounded()))
            let stressLow = max(6.0, (stressAvg - 15.0).rounded())
            let stressHigh = min(96.0, (stressAvg + 28.0).rounded())

            let charged = min(68, max(24, Int((Double(sleepMin) / 480.0 * 52.0 + (hrv - 55.0) * 0.35).rounded())))
            let drained = min(64, max(16, Int((load * 0.42 + stressAvg * 0.55).rounded())))
            let left = min(98, max(18, rollingBattery + charged - drained))
            rollingBattery = left

            let nightSDNNMs = max(28.0, (hrv + 4.0).rounded())
            let nightRMSSDMs = max(24.0, (hrv * 0.92 + 5.0).rounded())
            let nightLowest30mHR = max(40.0, sleepHR - 2.0)
            let awakeEst = max(8, 22 - Int((recentBoost * 6.0).rounded()))
            let sleepEff = NightRecoveryMetrics.computeSleepEfficiency(
                asleepMinutes: sleepMin,
                awakeMinutes: awakeEst
            )

            samples.append(
                DailyBaselineSample(
                    dayKey: DayKey.string(for: dayStart, calendar: calendar),
                    date: dayStart,
                    totalSleepMinutes: sleepMin,
                    remMinutes: remMin,
                    deepMinutes: deepMin,
                    restingHeartRateBpm: rhr,
                    sleepHeartRateAvgBpm: sleepHR,
                    hrvSdnAvgMs: hrv,
                    respiratoryRateAvg: resp,
                    wristTemperatureCelsius: temp,
                    activeEnergyKcal: kcal,
                    dailyTrainingLoad: load,
                    steps: steps,
                    workoutMinutes: workoutMinPattern[idx],
                    workoutCount: workoutCountPattern[idx],
                    workoutActiveCaloriesKcal: workoutKcalPattern[idx],
                    bodyBatteryLeft: left,
                    bodyBatteryCharged: charged,
                    bodyBatteryDrained: drained,
                    fatigueATL: rollingATL,
                    stressAverage: stressAvg,
                    stressLowest: stressLow,
                    stressHighest: stressHigh,
                    nightLnSDNN: log(nightSDNNMs),
                    nightLnRMSSD: log(nightRMSSDMs),
                    nightLowest30mHRBpm: nightLowest30mHR,
                    sleepEfficiency: sleepEff,
                    batteryEndOfDay: left,
                    bedtimeOffsetMinutes: -50.0 + Double((offset % 5) - 2) * 8.0,
                    wakeHourLocal: 6.8 + Double((offset % 3) - 1) * 0.25,
                    oxygenSaturationPercent: ((96.9 + longWave * 0.5) * 10.0).rounded() / 10.0,
                    vo2MaxMlKgMin: ((48.8 + recentBoost * 1.1 + longWave * 0.4) * 10.0).rounded() / 10.0,
                    leanBodyMassKg: 62.4,
                    appleExerciseMinutes: Double(max(18, workoutMinPattern[idx] + 12)),
                    strengthWorkoutMinutes: (idx == 1 || idx == 4) ? 45 : 0,
                    napMinutes: (idx == 0) ? 35 : nil,
                    sleepScore: min(94, max(62, Int((Double(sleepMin) / 480.0 * 80.0 + longWave * 6.0).rounded())))
                )
            )
        }
        return samples
    }

    // MARK: - Activity Tab Synthetic Catalog (7 workouts across 90 days — zero personal data)

    func fetchWorkouts(for period: ActivityPeriodFilter, referenceDate: Date) async -> [RawWorkoutSummary] {
        if scenario == .empty {
            return []
        }
        let catalog = Self.buildSyntheticCatalog(referenceDate: referenceDate)
        guard let days = period.dayWindow else {
            return catalog
        }
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: referenceDate)
        let cutoff = calendar.date(byAdding: .day, value: -days, to: dayStart)
            ?? dayStart.addingTimeInterval(-Double(days) * 86_400)
        return catalog.filter { $0.startDate >= cutoff }
    }

    func fetchWorkoutDetail(
        for workout: RawWorkoutSummary,
        allLoadedWorkouts: [RawWorkoutSummary],
        maxHeartRateBpm: Int
    ) async -> WorkoutDetailData {
        let catalog = Self.buildSyntheticCatalog(referenceDate: Date())
        let hrSamples = Self.buildSyntheticHeartRateSamples(for: workout)
        let routeCoords = workout.hasGPSRoute ? Self.buildSyntheticGPSLoop(for: workout) : []

        let zones = ActivityEngine.computeHeartRateZones(
            samples: hrSamples,
            workoutStart: workout.startDate,
            workoutEnd: workout.endDate,
            maxHeartRateBpm: maxHeartRateBpm
        )

        let baseline = ActivityEngine.computeSportBaseline(
            for: workout,
            history: catalog + allLoadedWorkouts
        )

        let recoveryBpm: Double?
        let recoverySource: String
        if workout.activityTypeCode == 37 {
            recoveryBpm = 29.0
            recoverySource = "Apple Saúde (1 min)"
        } else if workout.activityTypeCode == 50 {
            let postSamples = [
                TimedMetricSample(value: 138.0, date: workout.endDate.addingTimeInterval(4), sourceName: "Apple Watch (Mock)"),
                TimedMetricSample(value: 119.0, date: workout.endDate.addingTimeInterval(62), sourceName: "Apple Watch (Mock)")
            ]
            recoveryBpm = ActivityEngine.computeFallbackHeartRateRecovery(
                workoutEnd: workout.endDate,
                postWorkoutSamples: postSamples
            )
            recoverySource = recoveryBpm != nil ? "Calculado via FC pós-treino" : "Sem leitura pós-treino"
        } else {
            recoveryBpm = 24.0
            recoverySource = "Apple Saúde (1 min)"
        }

        let enrichedSummary = RawWorkoutSummary(
            id: workout.id,
            activityTypeCode: workout.activityTypeCode,
            activityName: workout.activityName,
            startDate: workout.startDate,
            endDate: workout.endDate,
            durationSeconds: workout.durationSeconds,
            activeEnergyKcal: workout.activeEnergyKcal,
            distanceMeters: workout.distanceMeters,
            avgHeartRateBpm: workout.avgHeartRateBpm,
            maxHeartRateBpm: workout.maxHeartRateBpm,
            hasGPSRoute: !routeCoords.isEmpty,
            routePointCount: routeCoords.count,
            routePoints: [],
            sourceName: workout.sourceName
        )

        return WorkoutDetailData(
            summary: enrichedSummary,
            heartRateSamples: hrSamples,
            routeCoordinates: routeCoords,
            zones: zones,
            sportBaseline: baseline,
            heartRateRecoveryBpm: recoveryBpm,
            heartRateRecoverySource: recoverySource,
            detailErrors: []
        )
    }

    private static func buildSyntheticCatalog(referenceDate: Date) -> [RawWorkoutSummary] {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: referenceDate)

        func makeDate(daysAgo: Int, hour: Int, minute: Int) -> Date {
            let base = calendar.date(byAdding: .day, value: -daysAgo, to: todayStart) ?? todayStart
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: base) ?? base
        }

        // 7 treinos sintéticos ao longo de 90 dias:
        // - 4 Corridas ao ar livre (GPS + 3 anteriores -> COM baseline de esporte)
        // - 2 Musculações indoor (sem GPS + apenas 1 anterior -> "Sem baseline")
        // - 1 Ciclismo ao ar livre (GPS + 0 anteriores -> "Sem baseline")
        let run1Start = makeDate(daysAgo: 0, hour: 7, minute: 30)
        let run1 = RawWorkoutSummary(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!,
            activityTypeCode: 37,
            activityName: "Corrida",
            startDate: run1Start,
            endDate: run1Start.addingTimeInterval(42 * 60),
            durationSeconds: 42 * 60,
            activeEnergyKcal: 438.0,
            distanceMeters: 6850.0,
            avgHeartRateBpm: 154.0,
            maxHeartRateBpm: 179.0,
            hasGPSRoute: true,
            routePointCount: 120,
            routePoints: [],
            sourceName: "Apple Watch (Mock)"
        )

        let strength1Start = makeDate(daysAgo: 1, hour: 18, minute: 10)
        let strength1 = RawWorkoutSummary(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000102")!,
            activityTypeCode: 50,
            activityName: "Musculação",
            startDate: strength1Start,
            endDate: strength1Start.addingTimeInterval(52 * 60),
            durationSeconds: 52 * 60,
            activeEnergyKcal: 312.0,
            distanceMeters: nil,
            avgHeartRateBpm: 121.0,
            maxHeartRateBpm: 149.0,
            hasGPSRoute: false,
            routePointCount: 0,
            routePoints: [],
            sourceName: "Apple Watch (Mock)"
        )

        let cycleStart = makeDate(daysAgo: 5, hour: 6, minute: 45)
        let cycle1 = RawWorkoutSummary(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000103")!,
            activityTypeCode: 13,
            activityName: "Ciclismo",
            startDate: cycleStart,
            endDate: cycleStart.addingTimeInterval(64 * 60),
            durationSeconds: 64 * 60,
            activeEnergyKcal: 565.0,
            distanceMeters: 24_200.0,
            avgHeartRateBpm: 141.0,
            maxHeartRateBpm: 167.0,
            hasGPSRoute: true,
            routePointCount: 140,
            routePoints: [],
            sourceName: "Apple Watch (Mock)"
        )

        let run2Start = makeDate(daysAgo: 11, hour: 7, minute: 15)
        let run2 = RawWorkoutSummary(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000104")!,
            activityTypeCode: 37,
            activityName: "Corrida",
            startDate: run2Start,
            endDate: run2Start.addingTimeInterval(38 * 60),
            durationSeconds: 38 * 60,
            activeEnergyKcal: 395.0,
            distanceMeters: 6100.0,
            avgHeartRateBpm: 150.0,
            maxHeartRateBpm: 173.0,
            hasGPSRoute: true,
            routePointCount: 110,
            routePoints: [],
            sourceName: "Apple Watch (Mock)"
        )

        let strength2Start = makeDate(daysAgo: 18, hour: 18, minute: 25)
        let strength2 = RawWorkoutSummary(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000105")!,
            activityTypeCode: 50,
            activityName: "Musculação",
            startDate: strength2Start,
            endDate: strength2Start.addingTimeInterval(48 * 60),
            durationSeconds: 48 * 60,
            activeEnergyKcal: 285.0,
            distanceMeters: nil,
            avgHeartRateBpm: 116.0,
            maxHeartRateBpm: 142.0,
            hasGPSRoute: false,
            routePointCount: 0,
            routePoints: [],
            sourceName: "Apple Watch (Mock)"
        )

        let run3Start = makeDate(daysAgo: 36, hour: 7, minute: 20)
        let run3 = RawWorkoutSummary(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000106")!,
            activityTypeCode: 37,
            activityName: "Corrida",
            startDate: run3Start,
            endDate: run3Start.addingTimeInterval(46 * 60),
            durationSeconds: 46 * 60,
            activeEnergyKcal: 470.0,
            distanceMeters: 7400.0,
            avgHeartRateBpm: 156.0,
            maxHeartRateBpm: 180.0,
            hasGPSRoute: true,
            routePointCount: 130,
            routePoints: [],
            sourceName: "Apple Watch (Mock)"
        )

        let run4Start = makeDate(daysAgo: 62, hour: 7, minute: 10)
        let run4 = RawWorkoutSummary(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000107")!,
            activityTypeCode: 37,
            activityName: "Corrida",
            startDate: run4Start,
            endDate: run4Start.addingTimeInterval(35 * 60),
            durationSeconds: 35 * 60,
            activeEnergyKcal: 360.0,
            distanceMeters: 5600.0,
            avgHeartRateBpm: 147.0,
            maxHeartRateBpm: 169.0,
            hasGPSRoute: true,
            routePointCount: 105,
            routePoints: [],
            sourceName: "Apple Watch (Mock)"
        )

        return [run1, strength1, cycle1, run2, strength2, run3, run4]
    }

    private static func buildSyntheticHeartRateSamples(for workout: RawWorkoutSummary) -> [TimedMetricSample] {
        let stepSeconds: Double = 30.0
        let count = max(12, Int(workout.durationSeconds / stepSeconds))
        let isIndoorStrength = workout.activityTypeCode == 50

        var samples: [TimedMetricSample] = []
        samples.reserveCapacity(count)

        for i in 0..<count {
            let progress = Double(i) / Double(max(1, count - 1))
            let sampleDate = workout.startDate.addingTimeInterval(Double(i) * stepSeconds)

            let bpm: Double
            if isIndoorStrength {
                // Musculação: séries alternadas entre Z1, Z2, Z3 e picos breves em Z4
                let wave = sin(progress * .pi * 10.0)
                bpm = 118.0 + wave * 20.0 + (progress < 0.12 ? -14.0 : 0.0)
            } else {
                // Corrida / Ciclismo: aquecimento Z1 -> Z2 -> tempo Z3 -> limiar Z4 -> sprint Z5 -> desaquecimento Z2
                switch progress {
                case 0.0..<0.10:
                    bpm = 104.0 + progress * 120.0
                case 0.10..<0.30:
                    bpm = 122.0 + (progress - 0.10) * 60.0
                case 0.30..<0.60:
                    bpm = 142.0 + sin(progress * 20.0) * 5.0
                case 0.60..<0.82:
                    bpm = 161.0 + sin(progress * 24.0) * 6.0
                case 0.82..<0.93:
                    bpm = 175.0 + sin(progress * 18.0) * 4.0
                default:
                    bpm = 145.0 - (progress - 0.93) * 320.0
                }
            }

            samples.append(
                TimedMetricSample(
                    value: max(88.0, min(188.0, bpm.rounded())),
                    date: sampleDate,
                    sourceName: "Apple Watch (Mock)"
                )
            )
        }
        return samples
    }

    private static func buildSyntheticGPSLoop(for workout: RawWorkoutSummary) -> [GeoCoordinate] {
        // Circuito fechado sintético em área pública (zero dados pessoais)
        let centerLat = -23.5874
        let centerLon = -46.6576
        let radiusLat = workout.activityTypeCode == 13 ? 0.011 : 0.0045
        let radiusLon = workout.activityTypeCode == 13 ? 0.014 : 0.0058
        let pointCount = 120
        let stepSeconds = workout.durationSeconds / Double(pointCount)

        return (0...pointCount).map { idx in
            let theta = (Double(idx) / Double(pointCount)) * 2.0 * .pi
            // Leve ondulação para lembrar pista real de parque
            let wobble = 1.0 + 0.14 * sin(3.0 * theta) + 0.08 * cos(2.0 * theta)
            let lat = centerLat + radiusLat * wobble * sin(theta)
            let lon = centerLon + radiusLon * wobble * cos(theta)
            return GeoCoordinate(
                latitude: lat,
                longitude: lon,
                altitudeMeters: 760.0 + 8.0 * sin(2.0 * theta),
                timestamp: workout.startDate.addingTimeInterval(Double(idx) * stepSeconds)
            )
        }
    }
}
