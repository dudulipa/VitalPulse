import CoreLocation
import Foundation
import HealthKit

final class HealthKitDataSource: HealthDataSource, @unchecked Sendable {
    let isMock: Bool = false

    /// `nil` quando o aparelho não tem o Saúde.
    private let store: HKHealthStore?

    private static let unavailableMessage = "HealthKit indisponível neste dispositivo."
    /// Conta como erro de leitura: um dia lido pela metade nunca é gravado como dia sem dados.
    private static let cancelledMessage = "Busca cancelada"

    init() {
        self.store = HKHealthStore.isHealthDataAvailable() ? HKHealthStore() : nil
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
        guard let store else {
            return HealthAuthResult(
                isHealthDataAvailable: false,
                requestSucceeded: false,
                errorDescription: Self.unavailableMessage,
                timestamp: Date()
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

        guard let store else {
            return StepsReadResult(
                steps: 0,
                startDate: startDate,
                endDate: endDate,
                errorDescription: Self.unavailableMessage,
                sourceLabel: "HealthKit (indisponível)"
            )
        }

        let result = await fetchCumulativeSum(store, .stepCount, .count(), from: startDate, to: endDate)
        let noDataMessage: String? = result.value == nil ? "Sem amostras de passos hoje (ou leitura não permitida)." : nil
        return StepsReadResult(
            steps: Int((result.value ?? 0).rounded()),
            startDate: startDate,
            endDate: endDate,
            errorDescription: result.error ?? noDataMessage,
            sourceLabel: "HealthKit (.cumulativeSum)"
        )
    }

    // MARK: - Dia selecionado

    /// Janelas de um dia, iguais para o dia aberto na tela e para o histórico que serve de baseline.
    private struct DayWindow {
        let start: Date
        let end: Date
        /// A noite pertence ao dia em que a pessoa acorda: começa às 18h da véspera.
        let nightStart: Date
        let nightEnd: Date

        init(dayStart: Date, calendar: Calendar) {
            let previousDay = calendar.addingDays(-1, to: dayStart)
            start = dayStart
            end = calendar.startOfDay(for: calendar.addingDays(1, to: dayStart))
            nightStart = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: previousDay)
                ?? dayStart.addingTimeInterval(-6 * 3600)
            nightEnd = calendar.date(bySettingHour: 14, minute: 0, second: 0, of: dayStart)
                ?? dayStart.addingTimeInterval(14 * 3600)
        }
    }

    func fetchRawMetrics(for date: Date) async -> RawDayMetrics {
        let calendar = Calendar.current
        let window = DayWindow(dayStart: calendar.startOfDay(for: date), calendar: calendar)
        let isToday = calendar.isDateInToday(date)
        let dayEnd = isToday ? Date() : window.end

        guard let store else {
            return RawDayMetrics.unavailable(for: window.start, errorMessage: Self.unavailableMessage)
        }

        let biologyLookbackStart = calendar.addingDays(-180, to: window.start)
        let waistLookbackStart = calendar.addingDays(-365, to: window.start)

        async let stepsTask = fetchCumulativeSum(store, .stepCount, .count(), from: window.start, to: dayEnd)
        async let activeEnergyTask = fetchCumulativeSum(
            store, .activeEnergyBurned, .kilocalorie(), from: window.start, to: dayEnd
        )
        async let basalEnergyTask = fetchCumulativeSum(
            store, .basalEnergyBurned, .kilocalorie(), from: window.start, to: dayEnd
        )
        async let exerciseMinutesTask = fetchCumulativeSum(
            store, .appleExerciseTime, .minute(), from: window.start, to: dayEnd
        )
        async let restingHRTask = fetchLatestQuantity(
            store, .restingHeartRate, Self.bpmUnit, from: window.start, to: dayEnd
        )
        async let heartRateTask = fetchQuantitySamples(
            store, .heartRate, Self.bpmUnit, from: window.nightStart, to: dayEnd
        )
        async let hrvTask = fetchQuantitySamples(
            store, .heartRateVariabilitySDNN, .secondUnit(with: .milli), from: window.nightStart, to: dayEnd
        )
        async let sleepTask = fetchSleepInputs(store, from: window.nightStart, to: window.end)
        async let respiratoryTask = fetchQuantitySamples(
            store, .respiratoryRate, Self.bpmUnit, from: window.nightStart, to: max(dayEnd, window.nightEnd)
        )
        async let spo2Task = fetchQuantitySamples(
            store, .oxygenSaturation, .percent(), from: window.nightStart, to: dayEnd
        )
        async let wristTempTask = fetchLatestQuantity(
            store, .appleSleepingWristTemperature, .degreeCelsius(), from: window.nightStart, to: window.nightEnd
        )
        async let hrRecoveryTask = fetchLatestQuantity(
            store, .heartRateRecoveryOneMinute, Self.bpmUnit, from: window.start, to: dayEnd
        )
        async let vo2MaxTask = fetchLatestQuantity(
            store, .vo2Max, Self.vo2MaxUnit, from: biologyLookbackStart, to: dayEnd
        )
        async let leanBodyMassTask = fetchLatestQuantity(
            store, .leanBodyMass, .gramUnit(with: .kilo), from: biologyLookbackStart, to: dayEnd
        )
        async let waistTask = fetchLatestQuantity(
            store, .waistCircumference, .meterUnit(with: .centi), from: waistLookbackStart, to: dayEnd
        )
        async let fiveMinuteStepsTask = fetchBuckets(
            store, .stepCount, .count(), every: DateComponents(minute: 5), from: window.start, to: dayEnd
        )
        async let workoutsTask = fetchDayWorkouts(store, window: window, calendar: calendar)

        let stepsResult = await stepsTask
        let activeEnergyResult = await activeEnergyTask
        let basalEnergyResult = await basalEnergyTask
        let exerciseMinutesResult = await exerciseMinutesTask
        let restingHRResult = await restingHRTask
        let heartRateResult = await heartRateTask
        let hrvResult = await hrvTask
        let sleepResult = await sleepTask
        let respiratoryResult = await respiratoryTask
        let spo2Result = await spo2Task
        let wristTempResult = await wristTempTask
        let hrRecoveryResult = await hrRecoveryTask
        let vo2MaxResult = await vo2MaxTask
        let leanBodyMassResult = await leanBodyMassTask
        let waistResult = await waistTask
        let fiveMinuteSteps = await fiveMinuteStepsTask
        let workouts = await workoutsTask

        // FC fora de 25–240 bpm e VFC fora de (0, 300] ms são artefatos: saem aqui, antes de sono, resumos e blocos de 5 min.
        let windowHRSamples = heartRateResult.samples.filter(\.isPlausibleHeartRate)
        let windowHRVSamples = hrvResult.samples.filter(\.isPlausibleHRV)
        let restingHeartRate = VitalPlausibility.valid(restingHRResult.value, in: VitalPlausibility.heartRateRange)

        let sleepClassification = SleepEpisodeClassifier.classify(
            samples: sleepResult.inputs,
            dayStart: window.start,
            dayEnd: window.end,
            heartRateSamples: windowHRSamples,
            isMock: false,
            calendar: calendar
        )
        let sleep = sleepClassification.primarySummary

        let dayHRSamplesAsc = windowHRSamples
            .filter { $0.date >= window.start && $0.date <= dayEnd }
            .sorted { $0.date < $1.date }

        // Média por bloco de 5 min das amostras já saneadas (a estatística do HealthKit misturava artefatos).
        var fiveMinHRAccumulator: [Int: (sum: Double, count: Int)] = [:]
        for sample in dayHRSamplesAsc {
            let idx = Self.fiveMinuteIndex(of: sample.date, from: window.start)
            fiveMinHRAccumulator[idx, default: (0.0, 0)].sum += sample.value
            fiveMinHRAccumulator[idx, default: (0.0, 0)].count += 1
        }
        let fiveMinHRMap = fiveMinHRAccumulator.mapValues { $0.sum / Double($0.count) }
        let dayHRValues = dayHRSamplesAsc.map(\.value)
        let hrSummary = HeartRateDaySummary(
            minBpm: dayHRValues.min(),
            maxBpm: dayHRValues.max(),
            avgBpm: Self.average(dayHRValues),
            latestBpm: dayHRValues.last,
            sampleCount: dayHRValues.count
        )

        // FC média e RMSSD só dentro da janela do sono principal detectada
        var sleepHRAvg: Double?
        var nightRMSSD: (lnRMSSD: Double?, rmssdMs: Double?, artifactRatio: Double?, isHighAnomalyFlagged: Bool)
            = (nil, nil, nil, false)
        if let bedStart = sleep.bedtimeStart, let wakeEnd = sleep.wakeTimeEnd {
            let sleepHRValues = windowHRSamples.filter { $0.date >= bedStart && $0.date <= wakeEnd }.map(\.value)
            sleepHRAvg = Self.average(sleepHRValues)
            if sleep.totalAsleepMinutes > 0 {
                nightRMSSD = await fetchNightRMSSDAnalysis(store, sleepStart: bedStart, sleepEnd: wakeEnd)
            }
        }

        let nightSDNN = NightRecoveryMetrics.computeNightSDNN(
            hrvSamples: windowHRVSamples,
            sleepStart: sleep.bedtimeStart,
            sleepEnd: sleep.wakeTimeEnd
        )
        let nightLowest30mHR = NightRecoveryMetrics.computeLowest30MinHR(
            samples: windowHRSamples,
            sleepStart: sleep.bedtimeStart,
            sleepEnd: sleep.wakeTimeEnd,
            fallbackRestingHR: restingHeartRate
        )
        let minSleepHRPoint = NightRecoveryMetrics.computeMinSleepHRPoint(
            samples: windowHRSamples,
            sleepStart: sleep.bedtimeStart,
            sleepEnd: sleep.wakeTimeEnd
        )
        let nightRecovery = NightRecoveryMetrics(
            nightLnSDNN: nightSDNN.lnMedian,
            nightSDNNMedianMs: nightSDNN.medianMs,
            nightLnRMSSD: nightRMSSD.lnRMSSD,
            nightRMSSDMs: nightRMSSD.rmssdMs,
            nightLowest30mHRBpm: nightLowest30mHR,
            hoursSlept: Double(sleep.totalAsleepMinutes) / 60.0,
            sleepEfficiency: NightRecoveryMetrics.computeSleepEfficiency(
                asleepMinutes: sleep.totalAsleepMinutes,
                awakeMinutes: sleep.awakeMinutes
            ),
            minSleepHRTime: minSleepHRPoint?.time,
            minSleepHRBpm: minSleepHRPoint?.bpm,
            rmssdArtifactRatio: nightRMSSD.artifactRatio,
            rmssdHighAnomalyFlagged: nightRMSSD.isHighAnomalyFlagged
        )

        // Blocos de 5 minutos do dia (para Hoje, só até o bloco atual). Dia de troca de horário tem 276 ou 300.
        let stepsByBlock = Dictionary(
            fiveMinuteSteps.buckets.map { (Self.fiveMinuteIndex(of: $0.start, from: window.start), $0.value) },
            uniquingKeysWith: { $0 + $1 }
        )
        let blocksInDay = Int((window.end.timeIntervalSince(window.start) / 300.0).rounded())
        let blockCount = isToday
            ? min(blocksInDay, Self.fiveMinuteIndex(of: dayEnd, from: window.start) + 1)
            : blocksInDay

        var fiveMinuteBlocks: [FiveMinuteActivityBlock] = []
        fiveMinuteBlocks.reserveCapacity(blockCount)
        for idx in 0..<max(1, blockCount) {
            let blockStart = window.start.addingTimeInterval(Double(idx) * 300.0)
            let blockEnd = blockStart.addingTimeInterval(300.0)
            let isNap = sleepClassification.napIntervals.contains { $0.0 < blockEnd && $0.1 > blockStart }
            let isPrimarySleep = !isNap
                && sleepClassification.primaryAsleepIntervals.contains { $0.0 < blockEnd && $0.1 > blockStart }
            let sleepStage: SleepBlockStage?
            if isNap {
                sleepStage = .nap
            } else if isPrimarySleep {
                sleepStage = sleepClassification.primaryStageSegments
                    .first(where: { $0.startDate < blockEnd && $0.endDate > blockStart })?
                    .stage
            } else {
                sleepStage = nil
            }
            fiveMinuteBlocks.append(
                FiveMinuteActivityBlock(
                    index: idx,
                    startDate: blockStart,
                    endDate: blockEnd,
                    avgHeartRateBpm: fiveMinHRMap[idx],
                    steps: Int((stepsByBlock[idx] ?? 0.0).rounded()),
                    isSleep: isPrimarySleep || isNap,
                    isWorkout: workouts.overlappingDay.contains { $0.startDate < blockEnd && $0.endDate > blockStart },
                    sleepStage: sleepStage,
                    isNapCharging: isNap,
                    isNextNightSleep: sleepClassification.nextNightIntervals.contains {
                        $0.0 < blockEnd && $0.1 > blockStart
                    }
                )
            )
        }

        let respiratoryValues = respiratoryResult.samples
            .map(\.value)
            .filter { VitalPlausibility.respiratoryRateRange.contains($0) }
        let respiratorySummary = MetricRangeSummary(
            avg: Self.average(respiratoryValues),
            min: respiratoryValues.min(),
            max: respiratoryValues.max(),
            sampleCount: respiratoryValues.count
        )
        let profile = Self.biometricProfile(
            store: store,
            observedMaxHeartRateBpm: workouts.observedMaxHeartRateBpm,
            on: dayEnd
        )

        var errors = workouts.errors
        let readErrors: [(metric: String, error: String?)] = [
            ("Passos", stepsResult.error ?? fiveMinuteSteps.error),
            ("Calorias Ativas", activeEnergyResult.error),
            ("Calorias em Repouso", basalEnergyResult.error),
            ("FC em Repouso", restingHRResult.error),
            ("Frequência Cardíaca", heartRateResult.error),
            ("VFC (SDNN)", hrvResult.error),
            ("Sono", sleepResult.error),
            ("Frequência Respiratória", respiratoryResult.error),
            ("Oxigenação (SpO2)", spo2Result.error),
            ("Temperatura do Pulso", wristTempResult.error),
            ("Recuperação Cardíaca", hrRecoveryResult.error)
        ]
        for entry in readErrors {
            if let error = entry.error { errors[entry.metric] = error }
        }

        return RawDayMetrics(
            date: window.start,
            steps: stepsResult.value.map { Int($0.rounded()) },
            activeEnergyKcal: activeEnergyResult.value,
            basalEnergyKcal: basalEnergyResult.value,
            restingHeartRateBpm: restingHeartRate,
            heartRateSummary: hrSummary,
            heartRateSamples: dayHRSamplesAsc,
            sleepHeartRateAvgBpm: sleepHRAvg,
            hrvSamples: windowHRVSamples.filter { $0.date >= window.start && $0.date <= dayEnd },
            sleepSummary: sleep,
            respiratoryRateSummary: respiratorySummary,
            wristTemperatureCelsius: wristTempResult.value,
            wristTemperatureDate: wristTempResult.date,
            heartRateRecoveryBpm: hrRecoveryResult.value,
            heartRateRecoveryDate: hrRecoveryResult.date,
            workouts: workouts.day,
            recentWorkouts: workouts.recent,
            metricErrors: errors,
            fetchedAt: Date(),
            fiveMinuteBlocks: fiveMinuteBlocks,
            nightRecovery: nightRecovery,
            biometricProfile: profile,
            naps: sleepClassification.naps,
            oxygenSaturationPercent: VitalPlausibility.averageSpO2Percent(fromHealthKit: spo2Result.samples.map(\.value)),
            vo2MaxMlKgMin: vo2MaxResult.value,
            leanBodyMassKg: leanBodyMassResult.value,
            waistCircumferenceCm: waistResult.value,
            appleExerciseMinutes: exerciseMinutesResult.value
        )
    }

    // MARK: - Histórico que serve de baseline (consultas em lote, sem rotas GPS nem batimento a batimento)

    func fetchBaselineHistory(endingAt date: Date, days: Int) async -> [DailyBaselineSample] {
        guard days > 0, let store else { return [] }

        let calendar = Calendar.current
        let targetDayStart = calendar.startOfDay(for: date)
        let historyStart = calendar.startOfDay(for: calendar.addingDays(-days, to: targetDayStart))
        let firstNightStart = DayWindow(dayStart: historyStart, calendar: calendar).nightStart
        // 30 dias no mínimo: o pico de FC dos treinos do mês entra na FC máxima.
        let monthStart = calendar.addingDays(-30, to: targetDayStart)
        let everyDay = DateComponents(day: 1)

        async let stepsTask = fetchBuckets(
            store, .stepCount, .count(), every: everyDay, from: historyStart, to: targetDayStart
        )
        async let activeEnergyTask = fetchBuckets(
            store, .activeEnergyBurned, .kilocalorie(), every: everyDay, from: historyStart, to: targetDayStart
        )
        async let exerciseMinutesTask = fetchBuckets(
            store, .appleExerciseTime, .minute(), every: everyDay, from: historyStart, to: targetDayStart
        )
        async let restingHRTask = fetchQuantitySamples(
            store, .restingHeartRate, Self.bpmUnit, from: historyStart, to: targetDayStart
        )
        async let hrvTask = fetchQuantitySamples(
            store, .heartRateVariabilitySDNN, .secondUnit(with: .milli), from: firstNightStart, to: targetDayStart
        )
        // Médias de 5 min, como nos blocos do dia: a menor FC de 30 min da noite sai da mesma conta nos dois lados.
        async let heartRateTask = fetchBuckets(
            store, .heartRate, Self.bpmUnit, every: DateComponents(minute: 5), from: firstNightStart, to: targetDayStart
        )
        async let respiratoryTask = fetchQuantitySamples(
            store, .respiratoryRate, Self.bpmUnit, from: firstNightStart, to: targetDayStart
        )
        async let temperatureTask = fetchQuantitySamples(
            store, .appleSleepingWristTemperature, .degreeCelsius(), from: firstNightStart, to: targetDayStart
        )
        async let spo2Task = fetchQuantitySamples(
            store, .oxygenSaturation, .percent(), from: firstNightStart, to: targetDayStart
        )
        async let vo2Task = fetchQuantitySamples(
            store, .vo2Max, Self.vo2MaxUnit, from: historyStart, to: targetDayStart
        )
        async let sleepTask = fetchSleepInputs(store, from: firstNightStart, to: targetDayStart)
        async let workoutsTask = fetchWorkoutHistory(store, from: min(historyStart, monthStart), to: targetDayStart)

        let steps = await stepsTask
        let activeEnergy = await activeEnergyTask
        let exerciseMinutes = await exerciseMinutesTask
        let restingHR = await restingHRTask
        let hrv = await hrvTask
        let heartRate = await heartRateTask
        let respiratorySamples = await respiratoryTask.samples
        let temperatureSamples = await temperatureTask.samples
        let spo2Samples = await spo2Task.samples
        let vo2Samples = await vo2Task.samples
        let sleep = await sleepTask
        let workouts = await workoutsTask

        // iPhone bloqueado, autorização pendente ou busca cancelada: 60 dias zerados envenenariam o cache em disco.
        // Sem amostras, a próxima carga busca de novo. (Tipo negado volta vazio e sem erro: o resto segue valendo.)
        let coreErrors: [String?] = [
            steps.error, activeEnergy.error, restingHR.error, hrv.error, heartRate.error, sleep.error, workouts.error
        ]
        guard coreErrors.allSatisfy({ $0 == nil }) else { return [] }

        func sumsByDay(_ buckets: [TimeBucket]) -> [String: Double] {
            Dictionary(
                buckets.map { (DayKey.string(for: $0.start, calendar: calendar), $0.value) },
                uniquingKeysWith: { first, _ in first }
            )
        }
        func samplesByDay(_ samples: [TimedMetricSample]) -> [String: [TimedMetricSample]] {
            Dictionary(grouping: samples) { DayKey.string(for: $0.date, calendar: calendar) }
        }

        let stepsByDay = sumsByDay(steps.buckets)
        let activeEnergyByDay = sumsByDay(activeEnergy.buckets)
        let exerciseMinutesByDay = sumsByDay(exerciseMinutes.buckets)
        let restingHRByDay = samplesByDay(restingHR.samples.filter(\.isPlausibleHeartRate))
        let hrvSamples = hrv.samples.filter(\.isPlausibleHRV)
        let hrvByDay = samplesByDay(hrvSamples)
        let vo2ByDay = samplesByDay(vo2Samples.filter { VitalPlausibility.vo2MaxRange.contains($0.value) })
        let heartRateBins = heartRate.buckets.map { TimedMetricSample(value: $0.value, date: $0.start, sourceName: "") }
        let workoutsByDay = Dictionary(grouping: workouts.workouts) { DayKey.string(for: $0.startDate, calendar: calendar) }
        let avgActiveEnergy = Self.average(activeEnergyByDay.values.filter { $0 > 0 })
        // Mesma FC máxima e sexo do cálculo completo, para a carga de treino estimada ficar na mesma escala.
        let profile = Self.biometricProfile(
            store: store,
            observedMaxHeartRateBpm: Self.observedMaxHeartRate(in: workouts.workouts.filter { $0.startDate >= monthStart }),
            on: targetDayStart
        )

        var output: [DailyBaselineSample] = []
        output.reserveCapacity(days)

        let atlAlpha = 2.0 / 8.0
        var rollingATL: Double?

        for offset in stride(from: days, through: 1, by: -1) {
            let dayStart = calendar.startOfDay(for: calendar.addingDays(-offset, to: targetDayStart))
            let window = DayWindow(dayStart: dayStart, calendar: calendar)
            let key = DayKey.string(for: window.start, calendar: calendar)
            let sleepSearchEnd = window.end.addingTimeInterval(SleepEpisodeClassifier.nextNightLookaheadSeconds)

            let sleepClassification = SleepEpisodeClassifier.classify(
                samples: sleep.inputs.filter { $0.endDate > window.nightStart && $0.startDate < sleepSearchEnd },
                dayStart: window.start,
                dayEnd: window.end,
                isMock: false,
                calendar: calendar
            )
            let sleepSummary = sleepClassification.primarySummary
            let napMinutes = sleepClassification.naps.reduce(0) { $0 + $1.durationMinutes }

            let restingHeartRate = restingHRByDay[key]?.first?.value
            var nightHeartRate: [TimedMetricSample] = []
            if let bedStart = sleepSummary.bedtimeStart, let wakeEnd = sleepSummary.wakeTimeEnd {
                nightHeartRate = heartRateBins.filter { $0.date >= bedStart && $0.date <= wakeEnd }
            }
            let nightLowest30mHR = NightRecoveryMetrics.computeLowest30MinHR(
                samples: nightHeartRate,
                sleepStart: sleepSummary.bedtimeStart,
                sleepEnd: sleepSummary.wakeTimeEnd,
                fallbackRestingHR: restingHeartRate
            )
            let nightSDNN = NightRecoveryMetrics.computeNightSDNN(
                hrvSamples: hrvSamples,
                sleepStart: sleepSummary.bedtimeStart,
                sleepEnd: sleepSummary.wakeTimeEnd
            )
            let sleepEfficiency: Double? = sleepSummary.totalAsleepMinutes > 0
                ? NightRecoveryMetrics.computeSleepEfficiency(
                    asleepMinutes: sleepSummary.totalAsleepMinutes,
                    awakeMinutes: sleepSummary.awakeMinutes
                )
                : nil

            // Respiração, SpO2 e temperatura do pulso são medidas dormindo: como em `fetchRawMetrics`, a noite pertence
            // ao dia em que a pessoa acorda, e não à data da amostra.
            func valuesFromNightOn(_ samples: [TimedMetricSample]) -> [Double] {
                samples.filter { $0.date >= window.nightStart && $0.date < window.end }.map(\.value)
            }
            let respiratoryRates = valuesFromNightOn(respiratorySamples)
                .filter { VitalPlausibility.respiratoryRateRange.contains($0) }
            let spo2 = VitalPlausibility.averageSpO2Percent(fromHealthKit: valuesFromNightOn(spo2Samples))
            let wristTemperature = temperatureSamples.first(where: {
                $0.date >= window.nightStart && $0.date < window.nightEnd
                    && VitalPlausibility.wristTemperatureCelsiusRange.contains($0.value)
            })?.value

            let dayWorkouts = workoutsByDay[key] ?? []
            let workoutSeconds = dayWorkouts.reduce(0.0) { $0 + $1.durationSeconds }
            let strengthSeconds = dayWorkouts
                .filter { $0.activityTypeCode == 50 || $0.activityTypeCode == 20 || $0.activityTypeCode == 59 }
                .reduce(0.0) { $0 + $1.durationSeconds }
            let strengthMinutes = Int((strengthSeconds / 60.0).rounded())
            let workoutKcalValues = dayWorkouts.compactMap(\.activeEnergyKcal)
            let workoutKcal: Double? = workoutKcalValues.isEmpty && !dayWorkouts.isEmpty
                ? nil
                : workoutKcalValues.reduce(0.0, +)

            let load = FatigueEngine.computeDailyLoad(
                workouts: dayWorkouts,
                activeEnergyKcal: activeEnergyByDay[key],
                restingHeartRateBpm: restingHeartRate,
                baselineActiveEnergyKcal: avgActiveEnergy,
                maxHeartRateBpm: profile.effectiveMaxHeartRate(),
                biologicalSex: profile.biologicalSex
            )
            if let previousATL = rollingATL {
                rollingATL = atlAlpha * load + (1.0 - atlAlpha) * previousATL
            } else {
                rollingATL = load
            }

            // Dias que nunca foram abertos não têm Bateria calculada: ficam sem ela até o motor completo passar por
            // eles, em vez de uma estimativa simplificada ao lado de valores calculados de verdade.
            output.append(
                DailyBaselineSample(
                    dayKey: key,
                    date: window.start,
                    totalSleepMinutes: sleepSummary.totalAsleepMinutes,
                    remMinutes: sleepSummary.remMinutes,
                    deepMinutes: sleepSummary.deepMinutes,
                    restingHeartRateBpm: restingHeartRate,
                    sleepHeartRateAvgBpm: Self.average(nightHeartRate.map(\.value)),
                    hrvSdnAvgMs: Self.average((hrvByDay[key] ?? []).map(\.value)),
                    respiratoryRateAvg: Self.average(respiratoryRates),
                    wristTemperatureCelsius: wristTemperature,
                    activeEnergyKcal: activeEnergyByDay[key],
                    dailyTrainingLoad: load,
                    steps: stepsByDay[key].map { Int($0.rounded()) },
                    workoutMinutes: Int((workoutSeconds / 60.0).rounded()),
                    workoutCount: dayWorkouts.count,
                    workoutActiveCaloriesKcal: workoutKcal,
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
                    sleepEfficiency: sleepEfficiency,
                    batteryEndOfDay: nil,
                    bedtimeOffsetMinutes: sleepSummary.bedtimeStart.map {
                        NightRecoveryMetrics.bedtimeOffsetMinutesFromMidnight($0, calendar: calendar)
                    },
                    wakeHourLocal: sleepSummary.wakeTimeEnd.map {
                        NightRecoveryMetrics.localHourDecimal($0, calendar: calendar)
                    },
                    oxygenSaturationPercent: spo2,
                    vo2MaxMlKgMin: vo2ByDay[key]?.first?.value,
                    leanBodyMassKg: nil,
                    appleExerciseMinutes: exerciseMinutesByDay[key],
                    strengthWorkoutMinutes: strengthMinutes > 0 ? strengthMinutes : nil,
                    napMinutes: napMinutes > 0 ? napMinutes : nil
                )
            )
        }

        return output
    }

    // MARK: - RMSSD da noite (batimento a batimento)

    func fetchNightRMSSD(
        sleepStart: Date,
        sleepEnd: Date
    ) async -> (lnRMSSD: Double?, rmssdMs: Double?) {
        guard let store else { return (nil, nil) }
        let analysis = await fetchNightRMSSDAnalysis(store, sleepStart: sleepStart, sleepEnd: sleepEnd)
        return (analysis.lnRMSSD, analysis.rmssdMs)
    }

    private func fetchNightRMSSDAnalysis(
        _ store: HKHealthStore,
        sleepStart: Date,
        sleepEnd: Date
    ) async -> (lnRMSSD: Double?, rmssdMs: Double?, artifactRatio: Double?, isHighAnomalyFlagged: Bool) {
        guard sleepEnd > sleepStart else { return (nil, nil, nil, false) }

        // Sem limite: com o histórico de fibrilação ligado o Watch grava uma série a cada 15 min, e um teto de 20
        // deixava de fora a segunda metade da noite.
        let series = await fetchSamples(
            store,
            HKHeartbeatSeriesSample.self,
            of: HKSeriesType.heartbeat(),
            matching: HKQuery.predicateForSamples(withStart: sleepStart, end: sleepEnd, options: []),
            ascending: true
        ).samples
        guard !series.isEmpty else { return (nil, nil, nil, false) }

        let analyses: [RMSSDResult] = await withTaskGroup(of: (Int, RMSSDResult).self) { group in
            for (index, sample) in series.enumerated() {
                group.addTask {
                    let beats = await self.fetchBeats(store, of: sample)
                    return (index, RMSSDEngine.analyze(beats: beats))
                }
            }
            var byIndex: [Int: RMSSDResult] = [:]
            for await (index, result) in group {
                byIndex[index] = result
            }
            return series.indices.compactMap { byIndex[$0] }
        }

        let night = RMSSDEngine.aggregateNightResults(analyses)
        return (night.lnMedian, night.medianMs, night.averageArtifactRatio, night.isHighAnomalyFlagged)
    }

    private typealias Beat = (timeSinceStart: TimeInterval, precededByGap: Bool)

    private func fetchBeats(_ store: HKHealthStore, of series: HKHeartbeatSeriesSample) async -> [Beat] {
        let collected = LockedList<Beat>()
        let cancelled: [Beat] = []
        return await Self.run(on: store, cancelled: cancelled) { finish in
            HKHeartbeatSeriesQuery(heartbeatSeries: series) { _, timeSinceStart, precededByGap, done, error in
                if error == nil {
                    collected.append([(timeSinceStart: timeSinceStart, precededByGap: precededByGap)])
                }
                if done || error != nil {
                    finish(collected.values)
                }
            }
        }
    }

    // MARK: - Perfil (sexo, idade e FC máxima)

    private static func biometricProfile(
        store: HKHealthStore,
        observedMaxHeartRateBpm: Double?,
        on referenceDate: Date
    ) -> BiometricProfile {
        // `try?` de propósito: sexo ou nascimento não autorizados são "não informado", e os motores têm padrão para isso.
        let recordedSex = (try? store.biologicalSex())?.biologicalSex
        let biologicalSex: BiologicalSexOption = recordedSex == .male
            ? .male
            : (recordedSex == .female ? .female : .unspecified)

        var ageYears: Int?
        if let birthComponents = try? store.dateOfBirthComponents(),
           let birthDate = Calendar.current.date(from: birthComponents),
           let age = Calendar.current.dateComponents([.year], from: birthDate, to: referenceDate).year,
           age > 0, age < 120 {
            ageYears = age
        }

        return BiometricProfile(
            biologicalSex: biologicalSex,
            ageYears: ageYears,
            maxHeartRateBpm: BiometricProfile.resolveMaxHeartRate(
                observedWorkoutMaxHR30d: observedMaxHeartRateBpm,
                userEditedMaxHeartRateBpm: nil,
                ageYears: ageYears
            ),
            observedWorkoutMaxHR30dBpm: observedMaxHeartRateBpm.map { Int($0.rounded()) }
        )
    }

    private static func observedMaxHeartRate(in workouts: [RawWorkoutSummary]) -> Double? {
        workouts
            .compactMap(\.maxHeartRateBpm)
            .filter { $0 >= Double(BiometricProfile.minMaxHeartRateBpm) }
            .max()
    }

    // MARK: - Treinos

    private struct DayWorkouts {
        let day: [RawWorkoutSummary]
        let recent: [RawWorkoutSummary]
        /// Inclui o treino que começou ontem e atravessou a meia-noite.
        let overlappingDay: [RawWorkoutSummary]
        let observedMaxHeartRateBpm: Double?
        let errors: [String: String]
    }

    /// Uma busca de 30 dias serve à lista do dia, aos últimos 5 treinos (14 dias) e ao pico de FC do mês.
    private func fetchDayWorkouts(
        _ store: HKHealthStore,
        window: DayWindow,
        calendar: Calendar
    ) async -> DayWorkouts {
        let history = await fetchWorkoutHistory(
            store,
            from: calendar.addingDays(-30, to: window.start),
            to: window.end,
            includesRoutes: true
        )
        func overlapsDay(_ workout: RawWorkoutSummary) -> Bool {
            workout.endDate > window.start && workout.startDate < window.end
        }

        let recentStart = calendar.addingDays(-14, to: window.start)
        let recentIDs = Set(history.workouts.filter { $0.startDate >= recentStart }.prefix(5).map(\.id))
        let onScreen = await fillingMissingHeartRate(
            store,
            in: history.workouts.filter { recentIDs.contains($0.id) || overlapsDay($0) }
        )

        var errors: [String: String] = [:]
        if let error = history.error { errors["Treinos"] = error }
        if let error = history.routeError { errors["Rota GPS"] = error }

        return DayWorkouts(
            day: onScreen.filter { $0.startDate >= window.start && $0.startDate < window.end },
            recent: onScreen.filter { recentIDs.contains($0.id) },
            overlappingDay: onScreen.filter { overlapsDay($0) },
            observedMaxHeartRateBpm: Self.observedMaxHeartRate(in: history.workouts),
            errors: errors
        )
    }

    /// Treinos da janela, do mais novo para o mais antigo, sem registros corrompidos nem o mesmo treino de dois apps.
    private func fetchWorkoutHistory(
        _ store: HKHealthStore,
        from startDate: Date?,
        to endDate: Date,
        includesRoutes: Bool = false
    ) async -> (workouts: [RawWorkoutSummary], error: String?, routeError: String?) {
        let options: HKQueryOptions = startDate == nil ? [] : .strictStartDate
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: options)
        let found = await fetchSamples(store, HKWorkout.self, of: HKObjectType.workoutType(), matching: predicate)
        if let error = found.error { return ([], error, nil) }

        // Uma consulta diz quais treinos têm rota (antes: uma por treino, baixando todos os pontos do GPS).
        var routes: [HKWorkoutRoute] = []
        var routeError: String?
        if includesRoutes && !found.samples.isEmpty {
            let fetched = await fetchSamples(
                store, HKWorkoutRoute.self, of: HKSeriesType.workoutRoute(), matching: predicate
            )
            routes = fetched.samples
            routeError = fetched.error
        }

        let summaries = found.samples.map { workout -> RawWorkoutSummary in
            let hasRoute = routes.contains { route in
                route.startDate < workout.endDate && route.endDate > workout.startDate
                    && route.sourceRevision.source == workout.sourceRevision.source
            }
            return Self.summary(of: workout, hasRoute: hasRoute)
        }
        return (ActivityEngine.removingOverlappingDuplicates(summaries), nil, routeError)
    }

    private static func summary(of workout: HKWorkout, hasRoute: Bool) -> RawWorkoutSummary {
        let heartRate = workout.statistics(for: HKQuantityType(.heartRate))
        let activeEnergy = workout.statistics(for: HKQuantityType(.activeEnergyBurned))
        return RawWorkoutSummary(
            id: workout.uuid,
            activityTypeCode: workout.workoutActivityType.rawValue,
            activityName: localizedActivityName(for: workout.workoutActivityType),
            startDate: workout.startDate,
            endDate: workout.endDate,
            durationSeconds: workout.duration,
            activeEnergyKcal: activeEnergy?.sumQuantity()?.doubleValue(for: .kilocalorie()),
            distanceMeters: workout.totalDistance?.doubleValue(for: .meter()),
            avgHeartRateBpm: heartRate?.averageQuantity()?.doubleValue(for: bpmUnit),
            maxHeartRateBpm: heartRate?.maximumQuantity()?.doubleValue(for: bpmUnit),
            hasGPSRoute: hasRoute,
            routePointCount: 0,
            routePoints: [],
            sourceName: workout.sourceRevision.source.name,
            isWatchSource: isWatchSample(workout)
        )
    }

    /// Alguns apps gravam o treino sem as estatísticas de FC: calcula pelas amostras do período.
    private func fillingMissingHeartRate(
        _ store: HKHealthStore,
        in workouts: [RawWorkoutSummary]
    ) async -> [RawWorkoutSummary] {
        await withTaskGroup(of: (Int, RawWorkoutSummary).self) { group in
            for (index, workout) in workouts.enumerated()
            where workout.avgHeartRateBpm == nil || workout.maxHeartRateBpm == nil {
                group.addTask {
                    let heartRate = await self.fetchStatistics(
                        store,
                        .heartRate,
                        options: [.discreteAverage, .discreteMax],
                        from: workout.startDate,
                        to: workout.endDate
                    ).statistics
                    let average = heartRate?.averageQuantity()?.doubleValue(for: Self.bpmUnit)
                    let maximum = heartRate?.maximumQuantity()?.doubleValue(for: Self.bpmUnit)
                    var filled = workout
                    filled.avgHeartRateBpm = workout.avgHeartRateBpm ?? average
                    filled.maxHeartRateBpm = workout.maxHeartRateBpm ?? maximum
                    return (index, filled)
                }
            }
            var result = workouts
            for await (index, filled) in group {
                result[index] = filled
            }
            return result
        }
    }

    func fetchWorkouts(
        for period: ActivityPeriodFilter,
        referenceDate: Date
    ) async -> (workouts: [RawWorkoutSummary], error: String?) {
        guard let store else { return ([], Self.unavailableMessage) }

        let calendar = Calendar.current
        let endDate = calendar.isDateInToday(referenceDate)
            ? Date()
            : calendar.addingDays(1, to: calendar.startOfDay(for: referenceDate))
        let result = await fetchWorkoutHistory(
            store,
            from: period.windowStart(endingOn: referenceDate, calendar: calendar),
            to: endDate,
            includesRoutes: true
        )
        return (result.workouts, result.error)
    }

    func fetchWorkoutDetail(
        for workout: RawWorkoutSummary,
        allLoadedWorkouts: [RawWorkoutSummary],
        maxHeartRateBpm: Int
    ) async -> WorkoutDetailData {
        guard let store else {
            return WorkoutDetailData(
                summary: workout,
                heartRateSamples: [],
                routeCoordinates: [],
                zones: ActivityEngine.computeHeartRateZones(
                    samples: [],
                    workoutStart: workout.startDate,
                    workoutEnd: workout.endDate,
                    maxHeartRateBpm: maxHeartRateBpm
                ),
                sportBaseline: ActivityEngine.computeSportBaseline(for: workout, history: allLoadedWorkouts),
                heartRateRecoveryBpm: nil,
                heartRateRecoverySource: "Sem leitura pós-treino",
                elevationGainMeters: nil,
                detailErrors: [Self.unavailableMessage]
            )
        }

        // shortcut: treinos de meses atrás podem vir com a FC condensada em séries (menos amostras, zonas mais curtas);
        // expandir com HKQuantitySeriesSampleQuery se isso aparecer na tela.
        async let heartRateTask = fetchQuantitySamples(
            store, .heartRate, Self.bpmUnit, from: workout.startDate, to: workout.endDate
        )
        async let routeTask = fetchRoute(store, ofWorkout: workout.id)
        async let nativeRecoveryTask = fetchLatestQuantity(
            store,
            .heartRateRecoveryOneMinute,
            Self.bpmUnit,
            from: workout.endDate.addingTimeInterval(-60),
            to: workout.endDate.addingTimeInterval(15 * 60)
        )
        async let postWorkoutTask = fetchQuantitySamples(
            store,
            .heartRate,
            Self.bpmUnit,
            from: workout.endDate.addingTimeInterval(-15),
            to: workout.endDate.addingTimeInterval(120)
        )
        async let historyTask = fetchWorkoutHistory(
            store,
            from: ActivityEngine.sportBaselineWindowStart(for: workout.startDate),
            to: workout.startDate
        )

        let heartRate = await heartRateTask
        let route = await routeTask
        let nativeRecovery = await nativeRecoveryTask
        let postWorkout = await postWorkoutTask
        let history = await historyTask

        var detailErrors: [String] = []
        if let error = heartRate.error { detailErrors.append("FC do treino: \(error)") }
        if let error = route.error { detailErrors.append("Rota GPS: \(error)") }
        if let error = nativeRecovery.error { detailErrors.append("Recuperação: \(error)") }

        let heartRateAsc = heartRate.samples.filter(\.isPlausibleHeartRate).sorted { $0.date < $1.date }
        let heartRateValues = heartRateAsc.map(\.value)
        let mapCoordinates = ActivityEngine.downsampleCoordinates(route.coordinates)

        var summary = workout
        summary.avgHeartRateBpm = workout.avgHeartRateBpm ?? Self.average(heartRateValues)
        summary.maxHeartRateBpm = workout.maxHeartRateBpm ?? heartRateValues.max()
        summary.hasGPSRoute = workout.hasGPSRoute || !mapCoordinates.isEmpty
        summary.routePointCount = mapCoordinates.count

        let recoveryBpm: Double?
        let recoverySource: String
        if let native = VitalPlausibility.valid(nativeRecovery.value, in: VitalPlausibility.heartRateRecoveryRange) {
            recoveryBpm = native
            recoverySource = "Apple Saúde (1 min)"
        } else if let fallback = ActivityEngine.computeFallbackHeartRateRecovery(
            workoutEnd: workout.endDate,
            postWorkoutSamples: postWorkout.samples
        ) {
            recoveryBpm = fallback
            recoverySource = "Calculado via FC pós-treino"
        } else {
            recoveryBpm = nil
            recoverySource = "Sem leitura pós-treino"
        }

        return WorkoutDetailData(
            summary: summary,
            heartRateSamples: ActivityEngine.downsampleHeartRate(heartRateAsc),
            routeCoordinates: mapCoordinates,
            zones: ActivityEngine.computeHeartRateZones(
                samples: heartRateAsc,
                workoutStart: workout.startDate,
                workoutEnd: workout.endDate,
                maxHeartRateBpm: maxHeartRateBpm
            ),
            sportBaseline: ActivityEngine.computeSportBaseline(
                for: summary,
                history: history.workouts + allLoadedWorkouts
            ),
            heartRateRecoveryBpm: recoveryBpm,
            heartRateRecoverySource: recoverySource,
            // Rota inteira: depois de reduzida para o mapa, subidas curtas somem da conta.
            elevationGainMeters: ActivityEngine.computeElevationGainMeters(from: route.coordinates),
            detailErrors: detailErrors
        )
    }

    private func fetchRoute(
        _ store: HKHealthStore,
        ofWorkout workoutID: UUID
    ) async -> (coordinates: [GeoCoordinate], error: String?) {
        let found = await fetchSamples(
            store,
            HKWorkout.self,
            of: HKObjectType.workoutType(),
            matching: HKQuery.predicateForObject(with: workoutID),
            limit: 1
        )
        guard let workout = found.samples.first else { return ([], found.error) }

        let routes = await fetchSamples(
            store,
            HKWorkoutRoute.self,
            of: HKSeriesType.workoutRoute(),
            matching: HKQuery.predicateForObjects(from: workout),
            ascending: true
        )
        var coordinates: [GeoCoordinate] = []
        var firstError = routes.error
        for route in routes.samples {
            let part = await fetchLocations(store, of: route)
            coordinates.append(contentsOf: part.coordinates)
            firstError = firstError ?? part.error
        }
        return (coordinates, firstError)
    }

    private func fetchLocations(
        _ store: HKHealthStore,
        of route: HKWorkoutRoute
    ) async -> (coordinates: [GeoCoordinate], error: String?) {
        let collected = LockedList<GeoCoordinate>()
        let cancelled: (coordinates: [GeoCoordinate], error: String?) = ([], Self.cancelledMessage)
        return await Self.run(on: store, cancelled: cancelled) { finish in
            HKWorkoutRouteQuery(route: route) { _, locations, done, error in
                collected.append((locations ?? []).compactMap { Self.coordinate(from: $0) })
                if let error {
                    finish((collected.values, Self.formatError(error)))
                } else if done {
                    finish((collected.values, nil))
                }
            }
        }
    }

    /// No CoreLocation, precisão negativa quer dizer "valor inválido".
    private static func coordinate(from location: CLLocation) -> GeoCoordinate? {
        guard location.horizontalAccuracy >= 0 else { return nil }
        return GeoCoordinate(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            altitudeMeters: location.verticalAccuracy >= 0 ? location.altitude : nil,
            timestamp: location.timestamp
        )
    }

    // MARK: - Consultas ao HealthKit

    private func fetchCumulativeSum(
        _ store: HKHealthStore,
        _ identifier: HKQuantityTypeIdentifier,
        _ unit: HKUnit,
        from startDate: Date,
        to endDate: Date
    ) async -> (value: Double?, error: String?) {
        let result = await fetchStatistics(store, identifier, options: .cumulativeSum, from: startDate, to: endDate)
        return (result.statistics?.sumQuantity()?.doubleValue(for: unit), result.error)
    }

    private func fetchStatistics(
        _ store: HKHealthStore,
        _ identifier: HKQuantityTypeIdentifier,
        options: HKStatisticsOptions,
        from startDate: Date,
        to endDate: Date
    ) async -> (statistics: HKStatistics?, error: String?) {
        let predicate = Self.statisticsPredicate(for: identifier, from: startDate, to: endDate)
        let cancelled: (statistics: HKStatistics?, error: String?) = (nil, Self.cancelledMessage)
        return await Self.run(on: store, cancelled: cancelled) { finish in
            HKStatisticsQuery(
                quantityType: HKQuantityType(identifier),
                quantitySamplePredicate: predicate,
                options: options
            ) { _, statistics, error in
                if let error, !Self.isNoDataError(error) {
                    finish((nil, Self.formatError(error)))
                } else {
                    finish((statistics, nil))
                }
            }
        }
    }

    private struct TimeBucket: Sendable {
        let start: Date
        let value: Double
    }

    /// Soma por intervalo (média, no caso da FC), com a deduplicação iPhone + Watch do próprio HealthKit.
    private func fetchBuckets(
        _ store: HKHealthStore,
        _ identifier: HKQuantityTypeIdentifier,
        _ unit: HKUnit,
        every interval: DateComponents,
        from startDate: Date,
        to endDate: Date
    ) async -> (buckets: [TimeBucket], error: String?) {
        guard endDate > startDate else { return ([], nil) }
        let predicate = Self.statisticsPredicate(for: identifier, from: startDate, to: endDate)
        let isAverage = identifier == .heartRate
        let options: HKStatisticsOptions = isAverage ? .discreteAverage : .cumulativeSum
        let cancelled: (buckets: [TimeBucket], error: String?) = ([], Self.cancelledMessage)
        return await Self.run(on: store, cancelled: cancelled) { finish in
            let query = HKStatisticsCollectionQuery(
                quantityType: HKQuantityType(identifier),
                quantitySamplePredicate: predicate,
                options: options,
                anchorDate: startDate,
                intervalComponents: interval
            )
            query.initialResultsHandler = { _, collection, error in
                if let error, !Self.isNoDataError(error) {
                    finish(([], Self.formatError(error)))
                    return
                }
                var buckets: [TimeBucket] = []
                collection?.enumerateStatistics(from: startDate, to: endDate) { statistics, _ in
                    let quantity = isAverage ? statistics.averageQuantity() : statistics.sumQuantity()
                    if let value = quantity?.doubleValue(for: unit), value.isFinite {
                        buckets.append(TimeBucket(start: statistics.startDate, value: value))
                    }
                }
                finish((buckets, nil))
            }
            return query
        }
    }

    private func fetchQuantitySamples(
        _ store: HKHealthStore,
        _ identifier: HKQuantityTypeIdentifier,
        _ unit: HKUnit,
        from startDate: Date,
        to endDate: Date
    ) async -> (samples: [TimedMetricSample], error: String?) {
        let found = await fetchSamples(
            store,
            HKQuantitySample.self,
            of: HKQuantityType(identifier),
            matching: Self.windowPredicate(from: startDate, to: endDate)
        )
        let samples = found.samples.map { sample in
            TimedMetricSample(
                id: sample.uuid,
                value: sample.quantity.doubleValue(for: unit),
                date: sample.startDate,
                sourceName: sample.sourceRevision.source.name
            )
        }
        return (samples, found.error)
    }

    private func fetchLatestQuantity(
        _ store: HKHealthStore,
        _ identifier: HKQuantityTypeIdentifier,
        _ unit: HKUnit,
        from startDate: Date,
        to endDate: Date
    ) async -> (value: Double?, date: Date?, error: String?) {
        let found = await fetchSamples(
            store,
            HKQuantitySample.self,
            of: HKQuantityType(identifier),
            matching: Self.windowPredicate(from: startDate, to: endDate),
            limit: 1
        )
        let latest = found.samples.first
        return (latest?.quantity.doubleValue(for: unit), latest?.endDate, found.error)
    }

    /// Vai além de `endDate` o quanto o classificador precisa para reconhecer o sono da noite seguinte.
    private func fetchSleepInputs(
        _ store: HKHealthStore,
        from startDate: Date,
        to endDate: Date
    ) async -> (inputs: [SleepSampleInput], error: String?) {
        let searchEnd = endDate.addingTimeInterval(SleepEpisodeClassifier.nextNightLookaheadSeconds)
        let found = await fetchSamples(
            store,
            HKCategorySample.self,
            of: HKCategoryType(.sleepAnalysis),
            matching: HKQuery.predicateForSamples(withStart: startDate, end: searchEnd, options: []),
            ascending: true
        )
        let inputs = found.samples.compactMap { sample -> SleepSampleInput? in
            guard let stage = Self.sleepStage(of: sample) else { return nil }
            return SleepSampleInput(
                startDate: sample.startDate,
                endDate: sample.endDate,
                stage: stage,
                isWatchSource: Self.isWatchSample(sample)
            )
        }
        return (inputs, found.error)
    }

    private static func sleepStage(of sample: HKCategorySample) -> RawSleepSampleStage? {
        guard let value = HKCategoryValueSleepAnalysis(rawValue: sample.value) else { return nil }
        switch value {
        case .asleepREM: return .rem
        case .asleepCore: return .core
        case .asleepDeep: return .deep
        case .asleepUnspecified: return .unspecified
        case .awake: return .awake
        case .inBed: return .inBed
        @unknown default: return nil
        }
    }

    /// Amostras da mais nova para a mais antiga (ou o contrário), com "sem dados" separado de erro de leitura.
    private func fetchSamples<Sample: HKSample>(
        _ store: HKHealthStore,
        _ sampleClass: Sample.Type,
        of type: HKSampleType,
        matching predicate: NSPredicate?,
        limit: Int = HKObjectQueryNoLimit,
        ascending: Bool = false
    ) async -> (samples: [Sample], error: String?) {
        let sortByStart = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: ascending)
        let cancelled: (samples: [Sample], error: String?) = ([], Self.cancelledMessage)
        return await Self.run(on: store, cancelled: cancelled) { finish in
            HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: limit,
                sortDescriptors: [sortByStart]
            ) { _, samples, error in
                if let error, !Self.isNoDataError(error) {
                    finish(([], Self.formatError(error)))
                } else {
                    finish(((samples as? [Sample]) ?? [], nil))
                }
            }
        }
    }

    // MARK: - HKQuery → async

    /// Única ponte entre as queries do HealthKit e o `async`: a primeira resposta vale, e cancelar a tarefa para a
    /// query no Saúde. Assim nenhuma leitura termina duas vezes nem fica sem terminar.
    private static func run<Value>(
        on store: HKHealthStore,
        cancelled: Value,
        _ makeQuery: (_ finish: @escaping @Sendable (Value) -> Void) -> HKQuery
    ) async -> Value {
        let ticket = QueryTicket(store: store, cancelledValue: cancelled)
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Value, Never>) in
                let query = makeQuery { ticket.finish($0) }
                ticket.start(query, continuation: continuation)
            }
        } onCancel: {
            ticket.cancel()
        }
    }

    private final class QueryTicket<Value>: @unchecked Sendable {
        private let lock = NSLock()
        private let store: HKHealthStore
        private let cancelledValue: Value
        private var continuation: CheckedContinuation<Value, Never>?
        private var query: HKQuery?
        private var isClosed = false

        init(store: HKHealthStore, cancelledValue: Value) {
            self.store = store
            self.cancelledValue = cancelledValue
        }

        func start(_ query: HKQuery, continuation: CheckedContinuation<Value, Never>) {
            lock.lock()
            guard !isClosed else {
                lock.unlock()
                continuation.resume(returning: cancelledValue)
                return
            }
            self.continuation = continuation
            self.query = query
            // Dentro da trava: cancelar no mesmo instante nunca tenta parar uma query que ainda não começou.
            store.execute(query)
            lock.unlock()
        }

        func finish(_ value: Value) {
            close(returning: value)
        }

        func cancel() {
            if let running = close(returning: cancelledValue) {
                store.stop(running)
            }
        }

        @discardableResult
        private func close(returning value: Value) -> HKQuery? {
            lock.lock()
            let pending = continuation
            let running = query
            continuation = nil
            query = nil
            isClosed = true
            lock.unlock()
            pending?.resume(returning: value)
            return running
        }
    }

    /// Batimentos e pontos de rota chegam em várias respostas da mesma query.
    private final class LockedList<Element>: @unchecked Sendable {
        private let lock = NSLock()
        private var storage: [Element] = []

        func append(_ elements: [Element]) {
            lock.lock()
            defer { lock.unlock() }
            storage.append(contentsOf: elements)
        }

        var values: [Element] {
            lock.lock()
            defer { lock.unlock() }
            return storage
        }
    }

    // MARK: - Helpers

    private static func windowPredicate(from startDate: Date, to endDate: Date) -> NSPredicate {
        HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: .strictStartDate)
    }

    /// Média e máximo de FC vêm prontos do HealthKit: o artefato precisa sair na consulta, não dá para filtrar depois.
    private static func statisticsPredicate(
        for identifier: HKQuantityTypeIdentifier,
        from startDate: Date,
        to endDate: Date
    ) -> NSPredicate {
        let window = windowPredicate(from: startDate, to: endDate)
        guard identifier == .heartRate else { return window }
        let range = VitalPlausibility.heartRateRange
        return NSCompoundPredicate(andPredicateWithSubpredicates: [
            window,
            HKQuery.predicateForQuantitySamples(
                with: .greaterThanOrEqualTo,
                quantity: HKQuantity(unit: bpmUnit, doubleValue: range.lowerBound)
            ),
            HKQuery.predicateForQuantitySamples(
                with: .lessThanOrEqualTo,
                quantity: HKQuantity(unit: bpmUnit, doubleValue: range.upperBound)
            )
        ])
    }

    private static func isWatchSample(_ sample: HKSample) -> Bool {
        sample.sourceRevision.productType?.hasPrefix("Watch") == true
    }

    private static func fiveMinuteIndex(of date: Date, from dayStart: Date) -> Int {
        max(0, Int(date.timeIntervalSince(dayStart) / 300.0))
    }

    private static func average(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0.0, +) / Double(values.count)
    }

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
