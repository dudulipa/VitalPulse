import CoreLocation
import Foundation
import HealthKit

final class HealthKitDataSource: HealthDataSource, @unchecked Sendable {
    let isMock: Bool = false

    private let store: HKHealthStore?

    init() {
        if HKHealthStore.isHealthDataAvailable() {
            self.store = HKHealthStore()
        } else {
            self.store = nil
        }
    }

    private var readTypes: Set<HKObjectType> {
        [
            HKQuantityType(.stepCount),
            HKQuantityType(.activeEnergyBurned),
            HKQuantityType(.basalEnergyBurned),
            HKQuantityType(.heartRate),
            HKQuantityType(.restingHeartRate),
            HKQuantityType(.heartRateVariabilitySDNN),
            HKQuantityType(.respiratoryRate),
            HKQuantityType(.appleSleepingWristTemperature),
            HKQuantityType(.heartRateRecoveryOneMinute),
            HKQuantityType(.oxygenSaturation),
            HKQuantityType(.vo2Max),
            HKQuantityType(.leanBodyMass),
            HKQuantityType(.appleExerciseTime),
            HKQuantityType(.waistCircumference),
            HKCategoryType(.sleepAnalysis),
            HKObjectType.workoutType(),
            HKSeriesType.workoutRoute(),
            HKSeriesType.heartbeat(),
            HKCharacteristicType(.biologicalSex),
            HKCharacteristicType(.dateOfBirth)
        ]
    }

    func requestAuthorization() async -> HealthAuthResult {
        let now = Date()
        guard HKHealthStore.isHealthDataAvailable(), let store else {
            return HealthAuthResult(
                isHealthDataAvailable: false,
                requestSucceeded: false,
                errorDescription: "HealthKit indisponível neste dispositivo.",
                timestamp: now
            )
        }

        let typesToShare: Set<HKSampleType> = []
        let typesToRead = readTypes

        do {
            try await store.requestAuthorization(toShare: typesToShare, read: typesToRead)
            return HealthAuthResult(
                isHealthDataAvailable: true,
                requestSucceeded: true,
                errorDescription: nil,
                timestamp: Date()
            )
        } catch {
            return HealthAuthResult(
                isHealthDataAvailable: true,
                requestSucceeded: false,
                errorDescription: Self.formatError(error),
                timestamp: Date()
            )
        }
    }

    /// Observa FC e VFC enquanto o app está em primeiro plano: `onUpdate` dispara quando o Watch grava
    /// amostras novas. Sem entrega em segundo plano (nem entitlement): o chamador para as queries ao sair
    /// do primeiro plano. Devolve o "parar", ou nil sem Saúde no aparelho.
    func observeHeartSamples(onUpdate: @escaping @Sendable () -> Void) -> (() -> Void)? {
        guard let store else { return nil }
        let queries = [HKQuantityType(.heartRate), HKQuantityType(.heartRateVariabilitySDNN)].map { type in
            HKObserverQuery(sampleType: type, predicate: nil) { _, completionHandler, error in
                // Erro (ex.: autorização negada para o tipo) só significa "sem aviso"; o refresh por TTL continua.
                if error == nil { onUpdate() }
                completionHandler()
            }
        }
        for query in queries {
            store.execute(query)
        }
        return {
            for query in queries {
                store.stop(query)
            }
        }
    }

    func fetchTodaySteps() async -> StepsReadResult {
        let endDate = Date()
        let startDate = Calendar.current.startOfDay(for: endDate)

        guard HKHealthStore.isHealthDataAvailable(), let store else {
            return StepsReadResult(
                steps: 0,
                startDate: startDate,
                endDate: endDate,
                errorDescription: "HealthKit indisponível neste dispositivo.",
                sourceLabel: "HealthKit (indisponível)"
            )
        }

        let result = await fetchCumulativeSum(
            store: store,
            quantityType: HKQuantityType(.stepCount),
            unit: .count(),
            startDate: startDate,
            endDate: endDate,
            reportNoDataAsError: true
        )

        return StepsReadResult(
            steps: Int((result.value ?? 0).rounded()),
            startDate: startDate,
            endDate: endDate,
            errorDescription: result.error,
            sourceLabel: "HealthKit (.cumulativeSum)"
        )
    }

    func fetchRawMetrics(for date: Date) async -> RawDayMetrics {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)
        let nextDayStart = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86_400)
        let dayEnd = calendar.isDateInToday(date) ? Date() : nextDayStart

        let previousDay = calendar.date(byAdding: .day, value: -1, to: dayStart) ?? dayStart.addingTimeInterval(-86_400)
        let sleepStart = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: previousDay)
            ?? dayStart.addingTimeInterval(-6 * 3600)
        let nightSleepEnd = calendar.date(bySettingHour: 14, minute: 0, second: 0, of: dayStart)
            ?? dayStart.addingTimeInterval(14 * 3600)
        // Janela completa de sono cobrindo sono principal noturno + cochilos diurnos/vespertinos do dia todo
        let fullSleepQueryEnd = calendar.isDateInToday(date) ? max(dayEnd, nightSleepEnd) : nextDayStart

        guard HKHealthStore.isHealthDataAvailable(), let store else {
            return RawDayMetrics.unavailable(
                for: dayStart,
                errorMessage: "HealthKit indisponível neste dispositivo."
            )
        }

        let biologyLookbackStart = calendar.date(byAdding: .day, value: -180, to: dayStart)
            ?? dayStart.addingTimeInterval(-180 * 86_400)
        let waistLookbackStart = calendar.date(byAdding: .day, value: -365, to: dayStart)
            ?? dayStart.addingTimeInterval(-365 * 86_400)

        async let stepsTask = fetchCumulativeSum(
            store: store,
            quantityType: HKQuantityType(.stepCount),
            unit: .count(),
            startDate: dayStart,
            endDate: dayEnd,
            reportNoDataAsError: false
        )
        async let activeEnergyTask = fetchCumulativeSum(
            store: store,
            quantityType: HKQuantityType(.activeEnergyBurned),
            unit: .kilocalorie(),
            startDate: dayStart,
            endDate: dayEnd,
            reportNoDataAsError: false
        )
        async let basalEnergyTask = fetchCumulativeSum(
            store: store,
            quantityType: HKQuantityType(.basalEnergyBurned),
            unit: .kilocalorie(),
            startDate: dayStart,
            endDate: dayEnd,
            reportNoDataAsError: false
        )
        async let restingHRTask = fetchLatestQuantitySample(
            store: store,
            quantityType: HKQuantityType(.restingHeartRate),
            unit: Self.bpmUnit,
            startDate: dayStart,
            endDate: dayEnd
        )
        async let heartRateWindowTask = fetchQuantitySamples(
            store: store,
            quantityType: HKQuantityType(.heartRate),
            unit: Self.bpmUnit,
            startDate: min(sleepStart, dayStart),
            endDate: dayEnd
        )
        async let hrvTask = fetchQuantitySamples(
            store: store,
            quantityType: HKQuantityType(.heartRateVariabilitySDNN),
            unit: .secondUnit(with: .milli),
            startDate: min(sleepStart, dayStart),
            endDate: dayEnd
        )
        async let sleepRawTask = fetchSleepSamplesWithError(
            store: store,
            windowStart: sleepStart,
            windowEnd: fullSleepQueryEnd
        )
        async let respiratoryTask = fetchRespiratorySummary(
            store: store,
            dayStart: dayStart,
            dayEnd: dayEnd,
            sleepStart: sleepStart,
            sleepEnd: nightSleepEnd
        )
        async let wristTempTask = fetchLatestQuantitySample(
            store: store,
            quantityType: HKQuantityType(.appleSleepingWristTemperature),
            unit: .degreeCelsius(),
            startDate: sleepStart,
            endDate: nightSleepEnd
        )
        async let hrRecoveryTask = fetchLatestQuantitySample(
            store: store,
            quantityType: HKQuantityType(.heartRateRecoveryOneMinute),
            unit: Self.bpmUnit,
            startDate: dayStart,
            endDate: dayEnd
        )
        async let spo2Task = fetchLatestQuantitySample(
            store: store,
            quantityType: HKQuantityType(.oxygenSaturation),
            unit: .percent(),
            startDate: min(sleepStart, dayStart),
            endDate: dayEnd
        )
        async let vo2MaxTask = fetchLatestQuantitySample(
            store: store,
            quantityType: HKQuantityType(.vo2Max),
            unit: Self.vo2MaxUnit,
            startDate: biologyLookbackStart,
            endDate: dayEnd
        )
        async let leanBodyMassTask = fetchLatestQuantitySample(
            store: store,
            quantityType: HKQuantityType(.leanBodyMass),
            unit: .gramUnit(with: .kilo),
            startDate: biologyLookbackStart,
            endDate: dayEnd
        )
        async let waistTask = fetchLatestQuantitySample(
            store: store,
            quantityType: HKQuantityType(.waistCircumference),
            unit: .meterUnit(with: .centi),
            startDate: waistLookbackStart,
            endDate: dayEnd
        )
        async let exerciseMinutesTask = fetchCumulativeSum(
            store: store,
            quantityType: HKQuantityType(.appleExerciseTime),
            unit: .minute(),
            startDate: dayStart,
            endDate: dayEnd,
            reportNoDataAsError: false
        )
        async let workoutsTask = fetchWorkouts(
            store: store,
            selectedDayStart: dayStart,
            selectedDayEnd: nextDayStart,
            upperBoundDate: dayEnd
        )
        async let fiveMinStepsTask = fetchFiveMinuteStats(
            store: store,
            quantityType: HKQuantityType(.stepCount),
            unit: .count(),
            options: .cumulativeSum,
            dayStart: dayStart,
            dayEnd: dayEnd
        )
        async let biometricProfileTask = fetchBiometricProfile(
            store: store,
            endingAt: dayEnd
        )

        let stepsResult = await stepsTask
        let activeEnergyResult = await activeEnergyTask
        let basalEnergyResult = await basalEnergyTask
        let restingHRResult = await restingHRTask
        let heartRateWindowResult = await heartRateWindowTask
        let hrvResult = await hrvTask
        let sleepRawResult = await sleepRawTask
        let respiratoryResult = await respiratoryTask
        let wristTempResult = await wristTempTask
        let hrRecoveryResult = await hrRecoveryTask
        let spo2Result = await spo2Task
        let vo2MaxResult = await vo2MaxTask
        let leanBodyMassResult = await leanBodyMassTask
        let waistResult = await waistTask
        let exerciseMinutesResult = await exerciseMinutesTask
        let workoutsResult = await workoutsTask
        let fiveMinStepsMap = await fiveMinStepsTask
        let biometricProfile = await biometricProfileTask

        // FC fora de 25–240 bpm e VFC fora de (0, 300] ms são artefatos: saem aqui, antes de sono, resumos e blocos de 5 min.
        let windowHRSamples = heartRateWindowResult.samples.filter(\.isPlausibleHeartRate)
        let windowHRVSamples = hrvResult.samples.filter(\.isPlausibleHRV)

        let sleepInputs = Self.mapSleepInputs(sleepRawResult.samples)
        let sleepClassification = SleepEpisodeClassifier.classify(
            samples: sleepInputs,
            dayStart: dayStart,
            dayEnd: fullSleepQueryEnd,
            heartRateSamples: windowHRSamples,
            isMock: false,
            calendar: calendar
        )
        let primarySleepSummary = sleepClassification.primarySummary
        let spo2Percent: Double? = spo2Result.value.flatMap(VitalPlausibility.spo2Percent(fromHealthKit:))
        let wristTemperatureCelsius: Double? = wristTempResult.value.flatMap {
            VitalPlausibility.wristTemperatureCelsiusRange.contains($0) ? $0 : nil
        }

        // Filtrar amostras de FC do dia selecionado em ordem cronológica ascendente
        let dayHRSamplesDesc = windowHRSamples.filter {
            $0.date >= dayStart && $0.date <= dayEnd
        }
        let dayHRSamplesAsc = dayHRSamplesDesc.sorted { $0.date < $1.date }

        // Média por bloco de 5 min das amostras já saneadas (a estatística do HealthKit misturava artefatos).
        var fiveMinHRAccumulator: [Int: (sum: Double, count: Int)] = [:]
        for sample in dayHRSamplesAsc {
            let idx = Int(floor(sample.date.timeIntervalSince(dayStart) / 300.0))
            guard idx >= 0 && idx < 288 else { continue }
            fiveMinHRAccumulator[idx, default: (0.0, 0)].sum += sample.value
            fiveMinHRAccumulator[idx, default: (0.0, 0)].count += 1
        }
        let fiveMinHRMap = fiveMinHRAccumulator.mapValues { $0.sum / Double($0.count) }
        let hrSummary: HeartRateDaySummary
        if dayHRSamplesAsc.isEmpty {
            hrSummary = .empty
        } else {
            let values = dayHRSamplesAsc.map(\.value)
            hrSummary = HeartRateDaySummary(
                minBpm: values.min(),
                maxBpm: values.max(),
                avgBpm: values.reduce(0, +) / Double(values.count),
                latestBpm: dayHRSamplesAsc.last?.value,
                sampleCount: values.count
            )
        }

        let dayHRVSamples = windowHRVSamples.filter {
            $0.date >= dayStart && $0.date <= dayEnd
        }

        // Calcular FC média durante a janela do sono principal detectada
        let sleepHRAvg: Double?
        if let bedStart = primarySleepSummary.bedtimeStart,
           let wakeEnd = primarySleepSummary.wakeTimeEnd {
            let sleepHRSamples = windowHRSamples.filter {
                $0.date >= bedStart && $0.date <= wakeEnd
            }
            if !sleepHRSamples.isEmpty {
                sleepHRAvg = sleepHRSamples.reduce(0.0) { $0 + $1.value } / Double(sleepHRSamples.count)
            } else {
                sleepHRAvg = nil
            }
        } else {
            sleepHRAvg = nil
        }

        // Recuperação noturna (Fase 1 + Fase 3 RMSSD apenas para a janela de sono principal do dia selecionado)
        let nightSDNN = NightRecoveryMetrics.computeNightSDNN(
            hrvSamples: windowHRVSamples,
            sleepStart: primarySleepSummary.bedtimeStart,
            sleepEnd: primarySleepSummary.wakeTimeEnd
        )
        let nightLowest30mHR = NightRecoveryMetrics.computeLowest30MinHR(
            samples: windowHRSamples,
            sleepStart: primarySleepSummary.bedtimeStart,
            sleepEnd: primarySleepSummary.wakeTimeEnd,
            fallbackRestingHR: restingHRResult.value
        )
        let minSleepHRPt = NightRecoveryMetrics.computeMinSleepHRPoint(
            samples: windowHRSamples,
            sleepStart: primarySleepSummary.bedtimeStart,
            sleepEnd: primarySleepSummary.wakeTimeEnd
        )
        let nightRMSSD: (lnRMSSD: Double?, rmssdMs: Double?, artifactRatio: Double?, isHighAnomalyFlagged: Bool)
        if let bedStart = primarySleepSummary.bedtimeStart,
           let wakeEnd = primarySleepSummary.wakeTimeEnd,
           primarySleepSummary.totalAsleepMinutes > 0 {
            nightRMSSD = await fetchNightRMSSDAnalysis(store: store, sleepStart: bedStart, sleepEnd: wakeEnd)
        } else {
            nightRMSSD = (nil, nil, nil, false)
        }

        let hoursSlept = Double(primarySleepSummary.totalAsleepMinutes) / 60.0
        let sleepEfficiency = NightRecoveryMetrics.computeSleepEfficiency(
            asleepMinutes: primarySleepSummary.totalAsleepMinutes,
            awakeMinutes: primarySleepSummary.awakeMinutes
        )
        let nightRecovery = NightRecoveryMetrics(
            nightLnSDNN: nightSDNN.lnMedian,
            nightSDNNMedianMs: nightSDNN.medianMs,
            nightLnRMSSD: nightRMSSD.lnRMSSD,
            nightRMSSDMs: nightRMSSD.rmssdMs,
            nightLowest30mHRBpm: nightLowest30mHR,
            hoursSlept: hoursSlept,
            sleepEfficiency: sleepEfficiency,
            minSleepHRTime: minSleepHRPt?.time,
            minSleepHRBpm: minSleepHRPt?.bpm,
            rmssdArtifactRatio: nightRMSSD.artifactRatio,
            rmssdHighAnomalyFlagged: nightRMSSD.isHighAnomalyFlagged
        )

        // Blocos de 5 minutos do dia selecionado (para Hoje, somente até o bloco atual)
        let isToday = calendar.isDateInToday(date)
        let blockCount: Int
        if isToday {
            let elapsedBlocks = Int(floor(max(0.0, dayEnd.timeIntervalSince(dayStart)) / 300.0)) + 1
            blockCount = min(288, max(1, elapsedBlocks))
        } else {
            blockCount = 288
        }

        var fiveMinuteBlocks: [FiveMinuteActivityBlock] = []
        fiveMinuteBlocks.reserveCapacity(blockCount)
        for idx in 0..<blockCount {
            let bStart = dayStart.addingTimeInterval(Double(idx) * 300.0)
            let bEnd = bStart.addingTimeInterval(300.0)
            let isNap = sleepClassification.napIntervals.contains { $0.0 < bEnd && $0.1 > bStart }
            let isPrimarySleep = !isNap && sleepClassification.primaryAsleepIntervals.contains { $0.0 < bEnd && $0.1 > bStart }
            let isSleep = isPrimarySleep || isNap
            let sleepStage: SleepBlockStage?
            if isNap {
                sleepStage = .nap
            } else if isPrimarySleep {
                sleepStage = sleepClassification.primaryStageSegments.first(where: { $0.startDate < bEnd && $0.endDate > bStart })?.stage
            } else {
                sleepStage = nil
            }
            let isWorkout = workoutsResult.dayWorkouts.contains { $0.startDate < bEnd && $0.endDate > bStart }
            let avgHR = fiveMinHRMap[idx]
            let blockSteps = Int((fiveMinStepsMap[idx] ?? 0.0).rounded())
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

        var errors: [String: String] = [:]
        if let err = stepsResult.error { errors["Passos"] = err }
        if let err = activeEnergyResult.error { errors["Calorias Ativas"] = err }
        if let err = basalEnergyResult.error { errors["Calorias em Repouso"] = err }
        if let err = restingHRResult.error { errors["FC em Repouso"] = err }
        if let err = heartRateWindowResult.error { errors["Frequência Cardíaca"] = err }
        if let err = hrvResult.error { errors["VFC (SDNN)"] = err }
        if let err = sleepRawResult.error { errors["Sono"] = err }
        if let err = respiratoryResult.error { errors["Frequência Respiratória"] = err }
        if let err = wristTempResult.error { errors["Temperatura do Pulso"] = err }
        if let err = hrRecoveryResult.error { errors["Recuperação Cardíaca"] = err }
        for (k, v) in workoutsResult.errors {
            errors[k] = v
        }

        return RawDayMetrics(
            date: dayStart,
            steps: stepsResult.value.map { Int($0.rounded()) },
            activeEnergyKcal: activeEnergyResult.value,
            basalEnergyKcal: basalEnergyResult.value,
            restingHeartRateBpm: restingHRResult.value,
            heartRateSummary: hrSummary,
            heartRateSamples: dayHRSamplesAsc,
            sleepHeartRateAvgBpm: sleepHRAvg,
            hrvSamples: dayHRVSamples,
            sleepSummary: primarySleepSummary,
            respiratoryRateSummary: respiratoryResult.summary,
            wristTemperatureCelsius: wristTemperatureCelsius,
            wristTemperatureDate: wristTempResult.date,
            heartRateRecoveryBpm: hrRecoveryResult.value,
            heartRateRecoveryDate: hrRecoveryResult.date,
            workouts: workoutsResult.dayWorkouts,
            recentWorkouts: workoutsResult.recentWorkouts,
            metricErrors: errors,
            fetchedAt: Date(),
            fiveMinuteBlocks: fiveMinuteBlocks,
            nightRecovery: nightRecovery,
            biometricProfile: biometricProfile,
            naps: sleepClassification.naps,
            oxygenSaturationPercent: spo2Percent,
            vo2MaxMlKgMin: vo2MaxResult.value,
            leanBodyMassKg: leanBodyMassResult.value,
            waistCircumferenceCm: waistResult.value,
            appleExerciseMinutes: exerciseMinutesResult.value
        )
    }

    // MARK: - Lightweight Baseline History (Batch Queries — Zero GPS Route Queries)

    func fetchBaselineHistory(endingAt date: Date, days: Int) async -> [DailyBaselineSample] {
        guard days > 0, HKHealthStore.isHealthDataAvailable(), let store else {
            return []
        }

        let calendar = Calendar.current
        let targetDayStart = calendar.startOfDay(for: date)
        guard let historyStart = calendar.date(byAdding: .day, value: -days, to: targetDayStart) else {
            return []
        }
        let sleepBatchStart = historyStart.addingTimeInterval(-6 * 3600)

        async let stepsMapTask = fetchDailyCumulativeSums(
            store: store,
            quantityType: HKQuantityType(.stepCount),
            unit: .count(),
            startDate: historyStart,
            endDate: targetDayStart
        )
        async let activeEnergyMapTask = fetchDailyCumulativeSums(
            store: store,
            quantityType: HKQuantityType(.activeEnergyBurned),
            unit: .kilocalorie(),
            startDate: historyStart,
            endDate: targetDayStart
        )
        async let basalEnergyMapTask = fetchDailyCumulativeSums(
            store: store,
            quantityType: HKQuantityType(.basalEnergyBurned),
            unit: .kilocalorie(),
            startDate: historyStart,
            endDate: targetDayStart
        )
        async let rhrSamplesTask = fetchQuantitySamples(
            store: store,
            quantityType: HKQuantityType(.restingHeartRate),
            unit: Self.bpmUnit,
            startDate: historyStart,
            endDate: targetDayStart
        )
        async let hrvSamplesTask = fetchQuantitySamples(
            store: store,
            quantityType: HKQuantityType(.heartRateVariabilitySDNN),
            unit: .secondUnit(with: .milli),
            startDate: sleepBatchStart,
            endDate: targetDayStart.addingTimeInterval(14 * 3600)
        )
        async let hr30mStatsTask = fetch30MinHeartRateAverages(
            store: store,
            startDate: sleepBatchStart,
            endDate: targetDayStart.addingTimeInterval(14 * 3600)
        )
        async let respSamplesTask = fetchQuantitySamples(
            store: store,
            quantityType: HKQuantityType(.respiratoryRate),
            unit: Self.bpmUnit,
            startDate: sleepBatchStart,
            endDate: targetDayStart
        )
        async let tempSamplesTask = fetchQuantitySamples(
            store: store,
            quantityType: HKQuantityType(.appleSleepingWristTemperature),
            unit: .degreeCelsius(),
            startDate: sleepBatchStart,
            endDate: targetDayStart
        )
        async let sleepRawTask = fetchSleepSamplesWithError(
            store: store,
            windowStart: sleepBatchStart,
            windowEnd: targetDayStart.addingTimeInterval(24 * 3600)
        )
        async let workoutsRawTask = fetchLightweightWorkouts(
            store: store,
            startDate: historyStart,
            endDate: targetDayStart
        )
        async let spo2SamplesTask = fetchQuantitySamples(
            store: store,
            quantityType: HKQuantityType(.oxygenSaturation),
            unit: .percent(),
            startDate: historyStart,
            endDate: targetDayStart
        )
        async let vo2SamplesTask = fetchQuantitySamples(
            store: store,
            quantityType: HKQuantityType(.vo2Max),
            unit: Self.vo2MaxUnit,
            startDate: historyStart,
            endDate: targetDayStart
        )
        async let exerciseMapTask = fetchDailyCumulativeSums(
            store: store,
            quantityType: HKQuantityType(.appleExerciseTime),
            unit: .minute(),
            startDate: historyStart,
            endDate: targetDayStart
        )
        // Mesma FC máxima e sexo do cálculo completo, para a carga de treino estimada ficar na mesma escala.
        async let historyProfileTask = fetchBiometricProfile(
            store: store,
            endingAt: targetDayStart
        )

        let stepsByDay = await stepsMapTask
        let activeEnergyByDay = await activeEnergyMapTask
        _ = await basalEnergyMapTask
        let rhrResult = await rhrSamplesTask
        let hrvResult = await hrvSamplesTask
        let hr30mBins = await hr30mStatsTask
        let respSamples = await respSamplesTask.samples
        let tempSamples = await tempSamplesTask.samples
        let sleepResult = await sleepRawTask
        let lightweightWorkouts = await workoutsRawTask
        let spo2Samples = await spo2SamplesTask.samples
        let vo2Samples = await vo2SamplesTask.samples
        let exerciseMinutesByDay = await exerciseMapTask
        let historyProfile = await historyProfileTask

        // Autorização pendente / iPhone bloqueado ("sem dados" já vem sem erro): devolver 60 dias
        // zerados envenenaria o cache em disco para sempre. Sem amostras, a próxima carga busca de novo.
        if rhrResult.error != nil || hrvResult.error != nil || sleepResult.error != nil {
            return []
        }
        let rhrSamples = rhrResult.samples
        let hrvSamples = hrvResult.samples.filter(\.isPlausibleHRV)
        let allSleepSamples = sleepResult.samples

        let rhrByDay = Dictionary(grouping: rhrSamples) { DayKey.string(for: $0.date, calendar: calendar) }
        let hrvByDay = Dictionary(grouping: hrvSamples) { DayKey.string(for: $0.date, calendar: calendar) }
        let hr30mByDay = Dictionary(grouping: hr30mBins) { DayKey.string(for: $0.startDate, calendar: calendar) }
        // Respiração e temperatura do pulso são medidas durante o sono: como em `fetchRawMetrics`, a noite
        // pertence ao dia em que a pessoa acorda (janela 18h da véspera → fim do dia / 14h), e não à data da
        // amostra (antes, quem dormia às 23h tinha os valores daquela noite registrados no dia anterior).
        let respSorted = respSamples.sorted { $0.date < $1.date }
        let tempSorted = tempSamples.sorted { $0.date < $1.date }
        let workoutsByDay = Dictionary(grouping: lightweightWorkouts) { DayKey.string(for: $0.startDate, calendar: calendar) }
        let spo2ByDay = Dictionary(grouping: spo2Samples) { DayKey.string(for: $0.date, calendar: calendar) }
        let vo2ByDay = Dictionary(grouping: vo2Samples) { DayKey.string(for: $0.date, calendar: calendar) }

        let activeValues = activeEnergyByDay.values.filter { $0 > 0 }
        let avgActiveEnergy: Double? = activeValues.isEmpty
            ? nil
            : activeValues.reduce(0, +) / Double(activeValues.count)

        var output: [DailyBaselineSample] = []
        output.reserveCapacity(days)

        let atlAlpha = 2.0 / 8.0
        var rollingATL: Double?

        for offset in stride(from: days, through: 1, by: -1) {
            guard let dayDate = calendar.date(byAdding: .day, value: -offset, to: targetDayStart) else {
                continue
            }
            let dayStart = calendar.startOfDay(for: dayDate)
            let key = DayKey.string(for: dayStart, calendar: calendar)

            let prevDay = calendar.date(byAdding: .day, value: -1, to: dayStart) ?? dayStart.addingTimeInterval(-86_400)
            let prevKey = DayKey.string(for: prevDay, calendar: calendar)
            let wStart = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: prevDay)
                ?? dayStart.addingTimeInterval(-6 * 3600)
            let dayEndLimit = calendar.date(byAdding: .day, value: 1, to: dayStart)
                ?? dayStart.addingTimeInterval(24 * 3600)

            let daySleepSamples = allSleepSamples.filter { $0.endDate > wStart && $0.startDate < dayEndLimit }
            let daySleepClassification = SleepEpisodeClassifier.classify(
                samples: Self.mapSleepInputs(daySleepSamples),
                dayStart: dayStart,
                dayEnd: dayEndLimit,
                isMock: false,
                calendar: calendar
            )
            let sleepSummary = daySleepClassification.primarySummary
            let dayNapMinutes = daySleepClassification.naps.reduce(0) { $0 + $1.durationMinutes }

            let rhr = rhrByDay[key]?.first?.value
            let hrvAvg: Double? = {
                guard let arr = hrvByDay[key], !arr.isEmpty else { return nil }
                return arr.reduce(0.0) { $0 + $1.value } / Double(arr.count)
            }()
            let candidateNightHRV = (hrvByDay[prevKey] ?? []) + (hrvByDay[key] ?? [])
            let nightSDNN = NightRecoveryMetrics.computeNightSDNN(
                hrvSamples: candidateNightHRV,
                sleepStart: sleepSummary.bedtimeStart,
                sleepEnd: sleepSummary.wakeTimeEnd
            )
            let candidateNightHR30 = (hr30mByDay[prevKey] ?? []) + (hr30mByDay[key] ?? [])
            let nightLowest30mHR: Double? = {
                guard let bedStart = sleepSummary.bedtimeStart, let wakeEnd = sleepSummary.wakeTimeEnd else {
                    return rhr
                }
                let inSleepBins = candidateNightHR30
                    .filter { $0.startDate >= bedStart && $0.startDate <= wakeEnd }
                    .map(\.avgBpm)
                    .filter { $0.isFinite && $0 >= 25.0 && $0 <= 220.0 }
                return inSleepBins.min() ?? rhr
            }()
            let sleepHRMean: Double? = {
                guard let bedStart = sleepSummary.bedtimeStart, let wakeEnd = sleepSummary.wakeTimeEnd else {
                    return nil
                }
                let inSleepBins = candidateNightHR30
                    .filter { $0.startDate >= bedStart && $0.startDate <= wakeEnd }
                    .map(\.avgBpm)
                    .filter { $0.isFinite && $0 >= 25.0 && $0 <= 220.0 }
                guard !inSleepBins.isEmpty else { return nil }
                return inSleepBins.reduce(0.0, +) / Double(inSleepBins.count)
            }()
            let sleepEff: Double? = sleepSummary.totalAsleepMinutes > 0
                ? NightRecoveryMetrics.computeSleepEfficiency(
                    asleepMinutes: sleepSummary.totalAsleepMinutes,
                    awakeMinutes: sleepSummary.awakeMinutes
                )
                : nil

            let respAvg: Double? = {
                let arr = respSorted
                    .filter { $0.date >= wStart && $0.date < dayEndLimit }
                    .map(\.value)
                    .filter { VitalPlausibility.respiratoryRateRange.contains($0) }
                guard !arr.isEmpty else { return nil }
                return arr.reduce(0.0, +) / Double(arr.count)
            }()
            let nightTempEnd = dayStart.addingTimeInterval(14 * 3600)
            let wristTemp = tempSorted
                .last { $0.date >= wStart && $0.date < nightTempEnd && VitalPlausibility.wristTemperatureCelsiusRange.contains($0.value) }?
                .value
            let activeKcal = activeEnergyByDay[key]
            let stepsCount = stepsByDay[key].map { Int($0.rounded()) }
            let dayWorkouts = workoutsByDay[key] ?? []
            let workoutMins = Int((dayWorkouts.reduce(0.0) { $0 + $1.durationSeconds } / 60.0).rounded())
            let strengthMins = Int((dayWorkouts.filter { $0.activityTypeCode == 50 || $0.activityTypeCode == 20 || $0.activityTypeCode == 59 }.reduce(0.0) { $0 + $1.durationSeconds } / 60.0).rounded())
            let spo2Avg: Double? = {
                let arr = (spo2ByDay[key] ?? []).compactMap { VitalPlausibility.spo2Percent(fromHealthKit: $0.value) }
                guard !arr.isEmpty else { return nil }
                return arr.reduce(0.0, +) / Double(arr.count)
            }()
            let vo2Val = vo2ByDay[key]?.first?.value
            let exerciseMins = exerciseMinutesByDay[key]
            let workoutKcalValues = dayWorkouts.compactMap(\.activeEnergyKcal)
            let workoutActiveKcal: Double? = workoutKcalValues.isEmpty
                ? (dayWorkouts.isEmpty ? 0.0 : nil)
                : workoutKcalValues.reduce(0.0, +)

            let load = FatigueEngine.computeDailyLoad(
                workouts: dayWorkouts,
                activeEnergyKcal: activeKcal,
                restingHeartRateBpm: rhr,
                baselineActiveEnergyKcal: avgActiveEnergy,
                maxHeartRateBpm: historyProfile.effectiveMaxHeartRate(),
                biologicalSex: historyProfile.biologicalSex
            )

            if let prevATL = rollingATL {
                rollingATL = atlAlpha * load + (1.0 - atlAlpha) * prevATL
            } else {
                rollingATL = load
            }

            // Dias que nunca foram abertos não têm Bateria calculada: antes, uma conta simplificada (partindo de
            // 50 e somando sono menos carga) aparecia nos gráficos ao lado dos dias calculados de verdade, com
            // saltos entre eles. Agora esses dias ficam sem Bateria até serem calculados pelo motor completo.
            output.append(
                DailyBaselineSample(
                    dayKey: key,
                    date: dayStart,
                    totalSleepMinutes: sleepSummary.totalAsleepMinutes,
                    remMinutes: sleepSummary.remMinutes,
                    deepMinutes: sleepSummary.deepMinutes,
                    restingHeartRateBpm: rhr,
                    sleepHeartRateAvgBpm: sleepHRMean,
                    hrvSdnAvgMs: hrvAvg,
                    respiratoryRateAvg: respAvg,
                    wristTemperatureCelsius: wristTemp,
                    activeEnergyKcal: activeKcal,
                    dailyTrainingLoad: load,
                    steps: stepsCount,
                    workoutMinutes: workoutMins,
                    workoutCount: dayWorkouts.count,
                    workoutActiveCaloriesKcal: workoutActiveKcal,
                    bodyBatteryLeft: nil,
                    bodyBatteryCharged: nil,
                    bodyBatteryDrained: nil,
                    fatigueATL: rollingATL,
                    stressAverage: nil,
                    stressLowest: nil,
                    stressHighest: nil,
                    nightLnSDNN: nightSDNN.lnMedian,
                    nightLnRMSSD: nil,
                    nightLowest30mHRBpm: nightLowest30mHR,
                    sleepEfficiency: sleepEff,
                    batteryEndOfDay: nil,
                    bedtimeOffsetMinutes: sleepSummary.bedtimeStart.map {
                        NightRecoveryMetrics.bedtimeOffsetMinutesFromMidnight($0, calendar: calendar)
                    },
                    wakeHourLocal: sleepSummary.wakeTimeEnd.map {
                        NightRecoveryMetrics.localHourDecimal($0, calendar: calendar)
                    },
                    oxygenSaturationPercent: spo2Avg,
                    vo2MaxMlKgMin: vo2Val,
                    leanBodyMassKg: nil,
                    appleExerciseMinutes: exerciseMins,
                    strengthWorkoutMinutes: strengthMins > 0 ? strengthMins : nil,
                    napMinutes: dayNapMinutes > 0 ? dayNapMinutes : nil
                )
            )
        }

        return output
    }

    // MARK: - Body Battery v2 Queries (5-min blocks, 30-min HR history, BiometricProfile & Phase 3 RMSSD)

    func fetchNightRMSSD(
        sleepStart: Date,
        sleepEnd: Date
    ) async -> (lnRMSSD: Double?, rmssdMs: Double?) {
        let analysis = await fetchNightRMSSDAnalysis(sleepStart: sleepStart, sleepEnd: sleepEnd)
        return (analysis.lnRMSSD, analysis.rmssdMs)
    }

    func fetchNightRMSSDAnalysis(
        sleepStart: Date,
        sleepEnd: Date
    ) async -> (lnRMSSD: Double?, rmssdMs: Double?, artifactRatio: Double?, isHighAnomalyFlagged: Bool) {
        guard HKHealthStore.isHealthDataAvailable(), let store else {
            return (nil, nil, nil, false)
        }
        return await fetchNightRMSSDAnalysis(store: store, sleepStart: sleepStart, sleepEnd: sleepEnd)
    }

    private final class HeartbeatAccumulator: @unchecked Sendable {
        private let lock = NSLock()
        private var beats: [(timeSinceStart: TimeInterval, precededByGap: Bool)] = []
        private var hasResumed: Bool = false

        func append(timeSinceStart: TimeInterval, precededByGap: Bool) {
            lock.lock()
            beats.append((timeSinceStart: timeSinceStart, precededByGap: precededByGap))
            lock.unlock()
        }

        func finishOnce(
            continuation: CheckedContinuation<[(timeSinceStart: TimeInterval, precededByGap: Bool)], Never>
        ) {
            lock.lock()
            guard !hasResumed else {
                lock.unlock()
                return
            }
            hasResumed = true
            let snapshot = beats
            lock.unlock()
            continuation.resume(returning: snapshot)
        }
    }

    private func fetchNightRMSSDAnalysis(
        store: HKHealthStore,
        sleepStart: Date,
        sleepEnd: Date
    ) async -> (lnRMSSD: Double?, rmssdMs: Double?, artifactRatio: Double?, isHighAnomalyFlagged: Bool) {
        guard sleepEnd > sleepStart else { return (nil, nil, nil, false) }

        let predicate = HKQuery.predicateForSamples(
            withStart: sleepStart,
            end: sleepEnd,
            options: []
        )
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)

        let seriesSamples: [HKHeartbeatSeriesSample] = await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: HKSeriesType.heartbeat(),
                predicate: predicate,
                limit: 20,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, _ in
                continuation.resume(returning: (samples as? [HKHeartbeatSeriesSample]) ?? [])
            }
            store.execute(query)
        }

        guard !seriesSamples.isEmpty else {
            return (nil, nil, nil, false)
        }

        var results: [RMSSDResult] = []
        results.reserveCapacity(seriesSamples.count)

        for sample in seriesSamples {
            let beats: [(timeSinceStart: TimeInterval, precededByGap: Bool)] = await withCheckedContinuation { continuation in
                let accumulator = HeartbeatAccumulator()
                let seriesQuery = HKHeartbeatSeriesQuery(heartbeatSeries: sample) { _, timeSinceSeriesStart, precededByGap, done, errorOrNil in
                    if errorOrNil != nil {
                        accumulator.finishOnce(continuation: continuation)
                        return
                    }
                    accumulator.append(timeSinceStart: timeSinceSeriesStart, precededByGap: precededByGap)
                    if done {
                        accumulator.finishOnce(continuation: continuation)
                    }
                }
                store.execute(seriesQuery)
            }

            results.append(RMSSDEngine.analyze(beats: beats))
        }

        let aggregated = RMSSDEngine.aggregateNightResults(results)
        return (
            aggregated.lnMedian,
            aggregated.medianMs,
            aggregated.averageArtifactRatio,
            aggregated.isHighAnomalyFlagged
        )
    }

    private func fetchFiveMinuteStats(
        store: HKHealthStore,
        quantityType: HKQuantityType,
        unit: HKUnit,
        options: HKStatisticsOptions,
        dayStart: Date,
        dayEnd: Date
    ) async -> [Int: Double] {
        guard dayEnd > dayStart else { return [:] }
        let interval = DateComponents(minute: 5)
        let predicate = HKQuery.predicateForSamples(
            withStart: dayStart,
            end: dayEnd,
            options: .strictStartDate
        )

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: quantityType,
                quantitySamplePredicate: predicate,
                options: options,
                anchorDate: dayStart,
                intervalComponents: interval
            )
            query.initialResultsHandler = { _, collection, _ in
                guard let collection else {
                    continuation.resume(returning: [:])
                    return
                }
                var map: [Int: Double] = [:]
                collection.enumerateStatistics(from: dayStart, to: dayEnd) { stats, _ in
                    let idx = Int(floor(stats.startDate.timeIntervalSince(dayStart) / 300.0))
                    guard idx >= 0 && idx < 288 else { return }
                    let value: Double?
                    if options.contains(.cumulativeSum) {
                        value = stats.sumQuantity()?.doubleValue(for: unit)
                    } else {
                        value = stats.averageQuantity()?.doubleValue(for: unit)
                    }
                    if let value, value.isFinite {
                        map[idx] = value
                    }
                }
                continuation.resume(returning: map)
            }
            store.execute(query)
        }
    }

    private struct HeartRate30MinBin: Sendable {
        let startDate: Date
        let avgBpm: Double
    }

    private func fetch30MinHeartRateAverages(
        store: HKHealthStore,
        startDate: Date,
        endDate: Date
    ) async -> [HeartRate30MinBin] {
        guard endDate > startDate else { return [] }
        let anchorDate = Calendar.current.startOfDay(for: startDate)
        let interval = DateComponents(minute: 30)
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: endDate,
            options: .strictStartDate
        )

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: HKQuantityType(.heartRate),
                quantitySamplePredicate: predicate,
                options: .discreteAverage,
                anchorDate: anchorDate,
                intervalComponents: interval
            )
            query.initialResultsHandler = { _, collection, _ in
                guard let collection else {
                    continuation.resume(returning: [])
                    return
                }
                var bins: [HeartRate30MinBin] = []
                collection.enumerateStatistics(from: startDate, to: endDate) { stats, _ in
                    if let avg = stats.averageQuantity()?.doubleValue(for: Self.bpmUnit), avg.isFinite {
                        bins.append(HeartRate30MinBin(startDate: stats.startDate, avgBpm: avg))
                    }
                }
                continuation.resume(returning: bins)
            }
            store.execute(query)
        }
    }

    private func fetchBiometricProfile(
        store: HKHealthStore,
        endingAt referenceDate: Date
    ) async -> BiometricProfile {
        let biologicalSex: BiologicalSexOption = {
            guard let sexObj = try? store.biologicalSex() else { return .unspecified }
            switch sexObj.biologicalSex {
            case .male: return .male
            case .female: return .female
            default: return .unspecified
            }
        }()

        let ageYears: Int? = {
            guard let dobComps = try? store.dateOfBirthComponents(),
                  let dobDate = Calendar.current.date(from: dobComps) else {
                return nil
            }
            let age = Calendar.current.dateComponents([.year], from: dobDate, to: referenceDate).year
            guard let age, age > 0, age < 120 else { return nil }
            return age
        }()

        let thirtyDaysAgo = Calendar.current.date(byAdding: .day, value: -30, to: referenceDate)
            ?? referenceDate.addingTimeInterval(-30 * 86_400)
        let recent30dWorkouts = await fetchLightweightWorkouts(
            store: store,
            startDate: thirtyDaysAgo,
            endDate: referenceDate
        )
        let observedMaxHR = recent30dWorkouts
            .compactMap(\.maxHeartRateBpm)
            .filter { $0.isFinite && $0 >= Double(BiometricProfile.minMaxHeartRateBpm) }
            .max()

        let resolvedMaxHR = BiometricProfile.resolveMaxHeartRate(
            observedWorkoutMaxHR30d: observedMaxHR,
            userEditedMaxHeartRateBpm: nil,
            ageYears: ageYears
        )

        return BiometricProfile(
            biologicalSex: biologicalSex,
            ageYears: ageYears,
            maxHeartRateBpm: resolvedMaxHR,
            observedWorkoutMaxHR30dBpm: observedMaxHR.map { Int($0.rounded()) }
        )
    }

    private func fetchDailyCumulativeSums(
        store: HKHealthStore,
        quantityType: HKQuantityType,
        unit: HKUnit,
        startDate: Date,
        endDate: Date
    ) async -> [String: Double] {
        let calendar = Calendar.current
        let anchorDate = calendar.startOfDay(for: startDate)
        let interval = DateComponents(day: 1)
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: .strictStartDate)

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: quantityType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum,
                anchorDate: anchorDate,
                intervalComponents: interval
            )
            query.initialResultsHandler = { _, collection, _ in
                guard let collection else {
                    continuation.resume(returning: [:])
                    return
                }
                var map: [String: Double] = [:]
                collection.enumerateStatistics(from: startDate, to: endDate) { stats, _ in
                    if let val = stats.sumQuantity()?.doubleValue(for: unit) {
                        let key = DayKey.string(for: stats.startDate, calendar: calendar)
                        map[key] = val
                    }
                }
                continuation.resume(returning: map)
            }
            store.execute(query)
        }
    }

    private func fetchLightweightWorkouts(
        store: HKHealthStore,
        startDate: Date,
        endDate: Date
    ) async -> [RawWorkoutSummary] {
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: .strictStartDate)
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: HKObjectType.workoutType(),
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, _ in
                let workouts = (samples as? [HKWorkout]) ?? []
                let mapped = workouts.map { workout in
                    let energy = workout
                        .statistics(for: HKQuantityType(.activeEnergyBurned))?
                        .sumQuantity()?
                        .doubleValue(for: .kilocalorie())
                    let avgHR = workout
                        .statistics(for: HKQuantityType(.heartRate))?
                        .averageQuantity()?
                        .doubleValue(for: Self.bpmUnit)
                    let maxHR = workout
                        .statistics(for: HKQuantityType(.heartRate))?
                        .maximumQuantity()?
                        .doubleValue(for: Self.bpmUnit)
                    return RawWorkoutSummary(
                        id: workout.uuid,
                        activityTypeCode: workout.workoutActivityType.rawValue,
                        activityName: Self.localizedActivityName(for: workout.workoutActivityType),
                        startDate: workout.startDate,
                        endDate: workout.endDate,
                        durationSeconds: workout.duration,
                        activeEnergyKcal: energy,
                        distanceMeters: workout.totalDistance?.doubleValue(for: .meter()),
                        avgHeartRateBpm: avgHR,
                        maxHeartRateBpm: maxHR,
                        hasGPSRoute: false,
                        routePointCount: 0,
                        routePoints: [],
                        sourceName: workout.sourceRevision.source.name
                    )
                }
                continuation.resume(returning: mapped)
            }
            store.execute(query)
        }
    }

    // MARK: - Cumulative Sum Queries

    private func fetchCumulativeSum(
        store: HKHealthStore,
        quantityType: HKQuantityType,
        unit: HKUnit,
        startDate: Date,
        endDate: Date,
        reportNoDataAsError: Bool
    ) async -> (value: Double?, error: String?) {
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: endDate,
            options: .strictStartDate
        )

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: quantityType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, statistics, error in
                if let error {
                    if !reportNoDataAsError && Self.isNoDataError(error) {
                        continuation.resume(returning: (nil, nil))
                    } else {
                        continuation.resume(returning: (nil, Self.formatError(error)))
                    }
                    return
                }
                let sum = statistics?.sumQuantity()?.doubleValue(for: unit)
                continuation.resume(returning: (sum, nil))
            }
            store.execute(query)
        }
    }

    // MARK: - Quantity Sample Queries

    private func fetchQuantitySamples(
        store: HKHealthStore,
        quantityType: HKQuantityType,
        unit: HKUnit,
        startDate: Date,
        endDate: Date
    ) async -> (samples: [TimedMetricSample], error: String?) {
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: endDate,
            options: .strictStartDate
        )
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: quantityType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, error in
                if let error {
                    if Self.isNoDataError(error) {
                        continuation.resume(returning: ([], nil))
                    } else {
                        continuation.resume(returning: ([], Self.formatError(error)))
                    }
                    return
                }

                let quantitySamples = (samples as? [HKQuantitySample]) ?? []
                let mapped = quantitySamples.map { sample in
                    TimedMetricSample(
                        id: sample.uuid,
                        value: sample.quantity.doubleValue(for: unit),
                        date: sample.startDate,
                        sourceName: sample.sourceRevision.source.name
                    )
                }
                continuation.resume(returning: (mapped, nil))
            }
            store.execute(query)
        }
    }

    private func fetchLatestQuantitySample(
        store: HKHealthStore,
        quantityType: HKQuantityType,
        unit: HKUnit,
        startDate: Date,
        endDate: Date
    ) async -> (value: Double?, date: Date?, error: String?) {
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: endDate,
            options: .strictStartDate
        )
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: quantityType,
                predicate: predicate,
                limit: 1,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, error in
                if let error {
                    if Self.isNoDataError(error) {
                        continuation.resume(returning: (nil, nil, nil))
                    } else {
                        continuation.resume(returning: (nil, nil, Self.formatError(error)))
                    }
                    return
                }

                guard let sample = (samples as? [HKQuantitySample])?.first else {
                    continuation.resume(returning: (nil, nil, nil))
                    return
                }
                continuation.resume(
                    returning: (sample.quantity.doubleValue(for: unit), sample.endDate, nil)
                )
            }
            store.execute(query)
        }
    }

    private func fetchRespiratorySummary(
        store: HKHealthStore,
        dayStart: Date,
        dayEnd: Date,
        sleepStart: Date,
        sleepEnd: Date
    ) async -> (summary: MetricRangeSummary, error: String?) {
        let windowStart = min(dayStart, sleepStart)
        let windowEnd = max(dayEnd, sleepEnd)

        let result = await fetchQuantitySamples(
            store: store,
            quantityType: HKQuantityType(.respiratoryRate),
            unit: Self.bpmUnit,
            startDate: windowStart,
            endDate: windowEnd
        )

        if let error = result.error {
            return (.empty, error)
        }

        let values = result.samples.map(\.value).filter { VitalPlausibility.respiratoryRateRange.contains($0) }
        guard !values.isEmpty else {
            return (.empty, nil)
        }

        let summary = MetricRangeSummary(
            avg: values.reduce(0, +) / Double(values.count),
            min: values.min(),
            max: values.max(),
            sampleCount: values.count
        )
        return (summary, nil)
    }

    // MARK: - Sleep Analysis (Watch Priority + Primary vs Nap Separation)

    private func fetchSleepSamplesWithError(
        store: HKHealthStore,
        windowStart: Date,
        windowEnd: Date
    ) async -> (samples: [HKCategorySample], error: String?) {
        let sleepType = HKCategoryType(.sleepAnalysis)
        let predicate = HKQuery.predicateForSamples(
            withStart: windowStart,
            end: windowEnd,
            options: []
        )
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: sleepType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, error in
                if let error {
                    if Self.isNoDataError(error) {
                        continuation.resume(returning: ([], nil))
                    } else {
                        continuation.resume(returning: ([], Self.formatError(error)))
                    }
                    return
                }
                let allSamples = (samples as? [HKCategorySample]) ?? []
                continuation.resume(returning: (allSamples, nil))
            }
            store.execute(query)
        }
    }

    private static func mapSleepInputs(_ samples: [HKCategorySample]) -> [SleepSampleInput] {
        samples.compactMap { sample in
            guard let stage = HKCategoryValueSleepAnalysis(rawValue: sample.value) else {
                return nil
            }
            let mappedStage: RawSleepSampleStage
            switch stage {
            case .asleepREM: mappedStage = .rem
            case .asleepCore: mappedStage = .core
            case .asleepDeep: mappedStage = .deep
            case .asleepUnspecified: mappedStage = .unspecified
            case .awake: mappedStage = .awake
            case .inBed: mappedStage = .inBed
            @unknown default: return nil
            }
            let isWatch = sample.sourceRevision.productType?.hasPrefix("Watch") == true
            return SleepSampleInput(
                startDate: sample.startDate,
                endDate: sample.endDate,
                stage: mappedStage,
                isWatchSource: isWatch
            )
        }
    }

    // MARK: - Workouts & GPS Routes

    private func fetchWorkouts(
        store: HKHealthStore,
        selectedDayStart: Date,
        selectedDayEnd: Date,
        upperBoundDate: Date
    ) async -> (dayWorkouts: [RawWorkoutSummary], recentWorkouts: [RawWorkoutSummary], errors: [String: String]) {
        let calendar = Calendar.current
        let fourteenDaysAgo = calendar.date(byAdding: .day, value: -14, to: selectedDayStart)
            ?? selectedDayStart.addingTimeInterval(-14 * 86_400)
        let queryEnd = max(selectedDayEnd, upperBoundDate)

        let predicate = HKQuery.predicateForSamples(
            withStart: fourteenDaysAgo,
            end: queryEnd,
            options: .strictStartDate
        )
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        let rawFetch: (workouts: [HKWorkout], error: String?) = await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: HKObjectType.workoutType(),
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, error in
                if let error {
                    if Self.isNoDataError(error) {
                        continuation.resume(returning: ([], nil))
                    } else {
                        continuation.resume(returning: ([], Self.formatError(error)))
                    }
                    return
                }
                let workouts = (samples as? [HKWorkout]) ?? []
                continuation.resume(returning: (workouts, nil))
            }
            store.execute(query)
        }

        var errors: [String: String] = [:]
        if let err = rawFetch.error {
            errors["Treinos"] = err
            return ([], [], errors)
        }

        let dayHKWorkouts = rawFetch.workouts.filter { workout in
            workout.startDate >= selectedDayStart && workout.startDate < selectedDayEnd
        }
        let recentHKWorkouts = Array(rawFetch.workouts.prefix(5))

        var uniqueByID: [UUID: HKWorkout] = [:]
        for w in dayHKWorkouts + recentHKWorkouts {
            uniqueByID[w.uuid] = w
        }

        var summariesByID: [UUID: RawWorkoutSummary] = [:]
        for (id, workout) in uniqueByID {
            let built = await buildWorkoutSummary(store: store, workout: workout)
            summariesByID[id] = built.summary
            if let routeErr = built.routeError {
                errors["Rota GPS (\(built.summary.activityName))"] = routeErr
            }
        }

        let daySummaries = dayHKWorkouts.compactMap { summariesByID[$0.uuid] }
        let recentSummaries = recentHKWorkouts.compactMap { summariesByID[$0.uuid] }
        return (daySummaries, recentSummaries, errors)
    }

    private func buildWorkoutSummary(
        store: HKHealthStore,
        workout: HKWorkout
    ) async -> (summary: RawWorkoutSummary, routeError: String?) {
        let activeEnergy = workout
            .statistics(for: HKQuantityType(.activeEnergyBurned))?
            .sumQuantity()?
            .doubleValue(for: .kilocalorie())
        let distanceMeters = workout.totalDistance?.doubleValue(for: .meter())

        var avgHR = workout
            .statistics(for: HKQuantityType(.heartRate))?
            .averageQuantity()?
            .doubleValue(for: Self.bpmUnit)
        var maxHR = workout
            .statistics(for: HKQuantityType(.heartRate))?
            .maximumQuantity()?
            .doubleValue(for: Self.bpmUnit)

        if avgHR == nil || maxHR == nil {
            let hrStats = await fetchWorkoutHeartRateFallback(
                store: store,
                startDate: workout.startDate,
                endDate: workout.endDate
            )
            if avgHR == nil { avgHR = hrStats.avg }
            if maxHR == nil { maxHR = hrStats.max }
        }

        let routeResult = await fetchWorkoutRoutePoints(store: store, workout: workout)

        let summary = RawWorkoutSummary(
            id: workout.uuid,
            activityTypeCode: workout.workoutActivityType.rawValue,
            activityName: Self.localizedActivityName(for: workout.workoutActivityType),
            startDate: workout.startDate,
            endDate: workout.endDate,
            durationSeconds: workout.duration,
            activeEnergyKcal: activeEnergy,
            distanceMeters: distanceMeters,
            avgHeartRateBpm: avgHR,
            maxHeartRateBpm: maxHR,
            hasGPSRoute: routeResult.hasRoute,
            routePointCount: routeResult.points.count,
            routePoints: routeResult.points,
            sourceName: workout.sourceRevision.source.name
        )
        return (summary, routeResult.error)
    }

    private func fetchWorkoutHeartRateFallback(
        store: HKHealthStore,
        startDate: Date,
        endDate: Date
    ) async -> (avg: Double?, max: Double?) {
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: endDate,
            options: .strictStartDate
        )

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: HKQuantityType(.heartRate),
                quantitySamplePredicate: predicate,
                options: [.discreteAverage, .discreteMax]
            ) { _, statistics, _ in
                let avg = statistics?.averageQuantity()?.doubleValue(for: Self.bpmUnit)
                let maxVal = statistics?.maximumQuantity()?.doubleValue(for: Self.bpmUnit)
                continuation.resume(returning: (avg, maxVal))
            }
            store.execute(query)
        }
    }

    private final class RouteAccumulator: @unchecked Sendable {
        private let lock = NSLock()
        private var points: [RoutePoint] = []
        private var hasResumed: Bool = false

        func append(_ locations: [CLLocation]) {
            let converted = locations.map { loc in
                RoutePoint(
                    latitude: loc.coordinate.latitude,
                    longitude: loc.coordinate.longitude,
                    altitude: loc.altitude,
                    timestamp: loc.timestamp
                )
            }
            lock.lock()
            points.append(contentsOf: converted)
            lock.unlock()
        }

        func finishOnce(
            error: String?,
            continuation: CheckedContinuation<(points: [RoutePoint], error: String?), Never>
        ) {
            lock.lock()
            guard !hasResumed else {
                lock.unlock()
                return
            }
            hasResumed = true
            let snapshot = points
            lock.unlock()
            continuation.resume(returning: (snapshot, error))
        }
    }

    private func fetchWorkoutRoutePoints(
        store: HKHealthStore,
        workout: HKWorkout
    ) async -> (hasRoute: Bool, points: [RoutePoint], error: String?) {
        let routePredicate = HKQuery.predicateForObjects(from: workout)

        let routesFetch: (routes: [HKWorkoutRoute], error: String?) = await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: HKSeriesType.workoutRoute(),
                predicate: routePredicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, error in
                if let error {
                    if Self.isNoDataError(error) {
                        continuation.resume(returning: ([], nil))
                    } else {
                        continuation.resume(returning: ([], Self.formatError(error)))
                    }
                    return
                }
                let routes = (samples as? [HKWorkoutRoute]) ?? []
                continuation.resume(returning: (routes, nil))
            }
            store.execute(query)
        }

        if let error = routesFetch.error {
            return (false, [], error)
        }

        guard !routesFetch.routes.isEmpty else {
            return (false, [], nil)
        }

        var allPoints: [RoutePoint] = []
        for route in routesFetch.routes {
            let singleRouteResult: (points: [RoutePoint], error: String?) = await withCheckedContinuation { continuation in
                let accumulator = RouteAccumulator()
                let routeQuery = HKWorkoutRouteQuery(route: route) { _, locationsOrNil, done, errorOrNil in
                    if let errorOrNil {
                        accumulator.finishOnce(
                            error: Self.formatError(errorOrNil),
                            continuation: continuation
                        )
                        return
                    }

                    if let locationsOrNil {
                        accumulator.append(locationsOrNil)
                    }

                    if done {
                        accumulator.finishOnce(error: nil, continuation: continuation)
                    }
                }
                store.execute(routeQuery)
            }

            if let routeError = singleRouteResult.error {
                return (true, allPoints, routeError)
            }
            allPoints.append(contentsOf: singleRouteResult.points)
        }

        return (true, allPoints, nil)
    }

    // MARK: - On-Demand Activity Tab Queries (Fase A6)

    func fetchWorkouts(for period: ActivityPeriodFilter, referenceDate: Date) async -> [RawWorkoutSummary] {
        guard HKHealthStore.isHealthDataAvailable(), let store else {
            return []
        }

        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: referenceDate)
        let endDate = calendar.isDateInToday(referenceDate)
            ? Date()
            : (calendar.date(byAdding: .day, value: 1, to: dayStart) ?? referenceDate)

        let predicate: NSPredicate?
        if let startDate = period.windowStart(endingOn: referenceDate, calendar: calendar) {
            predicate = HKQuery.predicateForSamples(
                withStart: startDate,
                end: endDate,
                options: .strictStartDate
            )
        } else {
            predicate = HKQuery.predicateForSamples(
                withStart: nil,
                end: endDate,
                options: []
            )
        }

        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        let hkWorkouts: [HKWorkout] = await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: HKObjectType.workoutType(),
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, _ in
                continuation.resume(returning: (samples as? [HKWorkout]) ?? [])
            }
            store.execute(query)
        }

        var summaries: [RawWorkoutSummary] = []
        summaries.reserveCapacity(hkWorkouts.count)

        for (index, workout) in hkWorkouts.enumerated() {
            let energy = workout
                .statistics(for: HKQuantityType(.activeEnergyBurned))?
                .sumQuantity()?
                .doubleValue(for: .kilocalorie())
            let distanceMeters = workout.totalDistance?.doubleValue(for: .meter())
            let avgHR = workout
                .statistics(for: HKQuantityType(.heartRate))?
                .averageQuantity()?
                .doubleValue(for: Self.bpmUnit)
            let maxHR = workout
                .statistics(for: HKQuantityType(.heartRate))?
                .maximumQuantity()?
                .doubleValue(for: Self.bpmUnit)

            let isIndoor = (workout.metadata?[HKMetadataKeyIndoorWorkout] as? Bool) ?? false
            let hasGPSRoute: Bool
            if isIndoor {
                hasGPSRoute = false
            } else if index < 30 {
                hasGPSRoute = await hasWorkoutRouteObject(store: store, workout: workout)
            } else {
                hasGPSRoute = (distanceMeters ?? 0) > 0
            }

            summaries.append(
                RawWorkoutSummary(
                    id: workout.uuid,
                    activityTypeCode: workout.workoutActivityType.rawValue,
                    activityName: Self.localizedActivityName(for: workout.workoutActivityType),
                    startDate: workout.startDate,
                    endDate: workout.endDate,
                    durationSeconds: workout.duration,
                    activeEnergyKcal: energy,
                    distanceMeters: distanceMeters,
                    avgHeartRateBpm: avgHR,
                    maxHeartRateBpm: maxHR,
                    hasGPSRoute: hasGPSRoute,
                    routePointCount: 0,
                    routePoints: [],
                    sourceName: workout.sourceRevision.source.name
                )
            )
        }

        return summaries
    }

    func fetchWorkoutDetail(
        for workout: RawWorkoutSummary,
        allLoadedWorkouts: [RawWorkoutSummary],
        maxHeartRateBpm: Int
    ) async -> WorkoutDetailData {
        guard HKHealthStore.isHealthDataAvailable(), let store else {
            let emptyZones = ActivityEngine.computeHeartRateZones(
                samples: [],
                workoutStart: workout.startDate,
                workoutEnd: workout.endDate,
                maxHeartRateBpm: maxHeartRateBpm
            )
            let baseline = ActivityEngine.computeSportBaseline(for: workout, history: allLoadedWorkouts)
            return WorkoutDetailData(
                summary: workout,
                heartRateSamples: [],
                routeCoordinates: [],
                zones: emptyZones,
                sportBaseline: baseline,
                heartRateRecoveryBpm: nil,
                heartRateRecoverySource: "Sem leitura pós-treino",
                detailErrors: ["HealthKit indisponível neste dispositivo."]
            )
        }

        let baselineWindowStart = workout.startDate.addingTimeInterval(
            -Double(ActivityEngine.sportBaselineWindowDays) * 86_400.0
        )

        async let hrSamplesTask = fetchQuantitySamples(
            store: store,
            quantityType: HKQuantityType(.heartRate),
            unit: Self.bpmUnit,
            startDate: workout.startDate,
            endDate: workout.endDate
        )
        async let routeTask = fetchWorkoutRouteCoordinates(store: store, workoutID: workout.id)
        async let nativeRecoveryTask = fetchLatestQuantitySample(
            store: store,
            quantityType: HKQuantityType(.heartRateRecoveryOneMinute),
            unit: Self.bpmUnit,
            startDate: workout.endDate.addingTimeInterval(-60),
            endDate: workout.endDate.addingTimeInterval(15 * 60)
        )
        async let postWorkoutHRTask = fetchQuantitySamples(
            store: store,
            quantityType: HKQuantityType(.heartRate),
            unit: Self.bpmUnit,
            startDate: workout.endDate.addingTimeInterval(-15),
            endDate: workout.endDate.addingTimeInterval(120)
        )
        async let history90dTask = fetchLightweightWorkouts(
            store: store,
            startDate: baselineWindowStart,
            endDate: workout.startDate
        )

        let hrResult = await hrSamplesTask
        let routeResult = await routeTask
        let nativeRecoveryResult = await nativeRecoveryTask
        let postWorkoutHRResult = await postWorkoutHRTask
        let history90d = await history90dTask

        var detailErrors: [String] = []
        if let err = hrResult.error { detailErrors.append("FC do treino: \(err)") }
        if let err = routeResult.error { detailErrors.append("Rota GPS: \(err)") }
        if let err = nativeRecoveryResult.error { detailErrors.append("Recuperação: \(err)") }

        let hrSamplesAsc = hrResult.samples.sorted { $0.date < $1.date }
        let downsampledCoords = ActivityEngine.downsampleCoordinates(
            routeResult.coordinates,
            maxCount: ActivityEngine.maxMapRoutePoints
        )

        let hrValues = hrSamplesAsc.map(\.value)
        let computedAvgHR: Double? = workout.avgHeartRateBpm
            ?? (hrValues.isEmpty ? nil : hrValues.reduce(0, +) / Double(hrValues.count))
        let computedMaxHR: Double? = workout.maxHeartRateBpm ?? hrValues.max()

        let enrichedSummary = RawWorkoutSummary(
            id: workout.id,
            activityTypeCode: workout.activityTypeCode,
            activityName: workout.activityName,
            startDate: workout.startDate,
            endDate: workout.endDate,
            durationSeconds: workout.durationSeconds,
            activeEnergyKcal: workout.activeEnergyKcal,
            distanceMeters: workout.distanceMeters,
            avgHeartRateBpm: computedAvgHR,
            maxHeartRateBpm: computedMaxHR,
            hasGPSRoute: !downsampledCoords.isEmpty || workout.hasGPSRoute,
            routePointCount: downsampledCoords.count,
            routePoints: [],
            sourceName: workout.sourceName
        )

        let zones = ActivityEngine.computeHeartRateZones(
            samples: hrSamplesAsc,
            workoutStart: workout.startDate,
            workoutEnd: workout.endDate,
            maxHeartRateBpm: maxHeartRateBpm
        )

        let combinedHistory = history90d + allLoadedWorkouts
        let sportBaseline = ActivityEngine.computeSportBaseline(
            for: enrichedSummary,
            history: combinedHistory
        )

        let recoveryBpm: Double?
        let recoverySource: String
        if let nativeVal = nativeRecoveryResult.value {
            recoveryBpm = nativeVal
            recoverySource = "Apple Saúde (1 min)"
        } else if let fallbackVal = ActivityEngine.computeFallbackHeartRateRecovery(
            workoutEnd: workout.endDate,
            postWorkoutSamples: postWorkoutHRResult.samples
        ) {
            recoveryBpm = fallbackVal
            recoverySource = "Calculado via FC pós-treino"
        } else {
            recoveryBpm = nil
            recoverySource = "Sem leitura pós-treino"
        }

        return WorkoutDetailData(
            summary: enrichedSummary,
            heartRateSamples: hrSamplesAsc,
            routeCoordinates: downsampledCoords,
            zones: zones,
            sportBaseline: sportBaseline,
            heartRateRecoveryBpm: recoveryBpm,
            heartRateRecoverySource: recoverySource,
            detailErrors: detailErrors
        )
    }

    private func hasWorkoutRouteObject(store: HKHealthStore, workout: HKWorkout) async -> Bool {
        let routePredicate = HKQuery.predicateForObjects(from: workout)
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: HKSeriesType.workoutRoute(),
                predicate: routePredicate,
                limit: 1,
                sortDescriptors: nil
            ) { _, samples, _ in
                continuation.resume(returning: !(samples?.isEmpty ?? true))
            }
            store.execute(query)
        }
    }

    private func fetchWorkoutRouteCoordinates(
        store: HKHealthStore,
        workoutID: UUID
    ) async -> (coordinates: [GeoCoordinate], error: String?) {
        let predicate = HKQuery.predicateForObject(with: workoutID)
        let workoutFetch: (workout: HKWorkout?, error: String?) = await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: HKObjectType.workoutType(),
                predicate: predicate,
                limit: 1,
                sortDescriptors: nil
            ) { _, samples, error in
                if let error {
                    if Self.isNoDataError(error) {
                        continuation.resume(returning: (nil, nil))
                    } else {
                        continuation.resume(returning: (nil, Self.formatError(error)))
                    }
                    return
                }
                continuation.resume(returning: ((samples as? [HKWorkout])?.first, nil))
            }
            store.execute(query)
        }

        if let err = workoutFetch.error {
            return ([], err)
        }
        guard let hkWorkout = workoutFetch.workout else {
            return ([], nil)
        }

        let routeResult = await fetchWorkoutRoutePoints(store: store, workout: hkWorkout)
        let coords = routeResult.points.map { pt in
            GeoCoordinate(
                latitude: pt.latitude,
                longitude: pt.longitude,
                altitudeMeters: pt.altitude,
                timestamp: pt.timestamp
            )
        }
        return (coords, routeResult.error)
    }

    // MARK: - Helpers

    private static var bpmUnit: HKUnit {
        HKUnit.count().unitDivided(by: .minute())
    }

    private static var vo2MaxUnit: HKUnit {
        HKUnit.literUnit(with: .milli)
            .unitDivided(by: HKUnit.gramUnit(with: .kilo).unitMultiplied(by: .minute()))
    }

    private static func isNoDataError(_ error: Error) -> Bool {
        let nsError = error as NSError
        return nsError.domain == HKError.errorDomain && nsError.code == HKError.errorNoData.rawValue
    }

    private static func formatError(_ error: Error) -> String {
        let nsError = error as NSError
        return "\(nsError.domain) (\(nsError.code)): \(nsError.localizedDescription)"
    }

    private static func localizedActivityName(for type: HKWorkoutActivityType) -> String {
        switch type {
        case .running: return "Corrida"
        case .walking: return "Caminhada"
        case .cycling: return "Ciclismo"
        case .traditionalStrengthTraining: return "Musculação"
        case .functionalStrengthTraining: return "Treino Funcional"
        case .swimming: return "Natação"
        case .highIntensityIntervalTraining: return "HIIT"
        case .yoga: return "Yoga"
        case .elliptical: return "Elíptico"
        case .rowing: return "Remo"
        case .hiking: return "Trilha"
        case .coreTraining: return "Core"
        case .pilates: return "Pilates"
        case .soccer: return "Futebol"
        case .tennis: return "Tênis"
        case .stairClimbing: return "Escada"
        case .mixedCardio: return "Cardio Misto"
        case .cooldown: return "Desaquecimento"
        case .other: return "Outro Treino"
        default: return "Treino (\(type.rawValue))"
        }
    }
}
