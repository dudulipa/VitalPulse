import Foundation

enum DayKey {
    static func string(for date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let year = comps.year ?? 1970
        let month = comps.month ?? 1
        let day = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    /// Início do dia da chave, ou `nil` se ela não for uma data real.
    static func date(from key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
              string(for: date, calendar: calendar) == key else { return nil }
        return date
    }
}

extension Calendar {
    /// Dias de calendário (na troca de horário um dia tem 23 h ou 25 h), nunca múltiplos de 86.400 s.
    func addingDays(_ days: Int, to date: Date) -> Date {
        self.date(byAdding: .day, value: days, to: date) ?? date.addingTimeInterval(Double(days) * 86_400)
    }
}

struct RoutePoint: Sendable, Codable, Equatable {
    let latitude: Double
    let longitude: Double
    let altitude: Double
    let timestamp: Date
}

struct TimedMetricSample: Sendable, Codable, Identifiable, Equatable {
    let id: UUID
    let value: Double
    let date: Date
    let sourceName: String

    init(id: UUID = UUID(), value: Double, date: Date, sourceName: String) {
        self.id = id
        self.value = value
        self.date = date
        self.sourceName = sourceName
    }

    /// FC < 25 ou > 240 bpm é artefato de sensor (pulseira solta, ruído óptico).
    static let minPlausibleHeartRateBpm = 25.0
    static let maxPlausibleHeartRateBpm = 240.0
    /// SDNN/RMSSD > 300 ms no pulso é artefato (batimentos ectópicos/perda de sinal), não fisiologia.
    static let maxPlausibleHRVMs = 300.0

    var isPlausibleHeartRate: Bool {
        value.isFinite && value >= Self.minPlausibleHeartRateBpm && value <= Self.maxPlausibleHeartRateBpm
    }

    /// VFC (SDNN/RMSSD) só existe positiva e abaixo de 300 ms; fora disso é leitura inválida.
    var isPlausibleHRV: Bool {
        value.isFinite && value > 0 && value <= Self.maxPlausibleHRVMs
    }
}

/// Limites de artefato dos sinais vitais: fora deles a leitura é descartada (nunca "grampeada" para dentro).
enum VitalPlausibility {
    static let heartRateRange = TimedMetricSample.minPlausibleHeartRateBpm...TimedMetricSample.maxPlausibleHeartRateBpm
    static let spo2PercentRange: ClosedRange<Double> = 50...100
    static let respiratoryRateRange: ClosedRange<Double> = 4...60
    static let wristTemperatureCelsiusRange: ClosedRange<Double> = 30...43
    /// Queda da FC em 1 min após o treino: negativa ou acima de 120 bpm é leitura solta.
    static let heartRateRecoveryRange: ClosedRange<Double> = 0...120
    static let vo2MaxRange: ClosedRange<Double> = 10...100
    static let leanBodyMassKgRange: ClosedRange<Double> = 10...200
    static let waistCircumferenceCmRange: ClosedRange<Double> = 30...250

    /// O próprio valor se for finito e estiver na faixa; senão `nil` (métrica ausente, nunca um número inventado).
    static func valid(_ value: Double?, in range: ClosedRange<Double>) -> Double? {
        guard let value, value.isFinite, range.contains(value) else { return nil }
        return value
    }

    /// HealthKit entrega SpO2 como fração (0,97): converte UMA vez para % e rejeita fora de 50–100%.
    static func spo2Percent(fromHealthKit raw: Double) -> Double? {
        valid(raw <= 1.0 ? raw * 100.0 : raw, in: spo2PercentRange)
    }

    /// Média das leituras de SpO2 válidas. A última leitura solta do dia não é comparável com o histórico, que é média.
    static func averageSpO2Percent(fromHealthKit raw: [Double]) -> Double? {
        let valid = raw.compactMap(spo2Percent(fromHealthKit:))
        return valid.isEmpty ? nil : valid.reduce(0.0, +) / Double(valid.count)
    }
}

struct HeartRateDaySummary: Sendable, Codable, Equatable {
    let minBpm: Double?
    let maxBpm: Double?
    let avgBpm: Double?
    let latestBpm: Double?
    let sampleCount: Int

    static let empty = HeartRateDaySummary(
        minBpm: nil,
        maxBpm: nil,
        avgBpm: nil,
        latestBpm: nil,
        sampleCount: 0
    )
}

struct MetricRangeSummary: Sendable, Codable, Equatable {
    let avg: Double?
    let min: Double?
    let max: Double?
    let sampleCount: Int

    static let empty = MetricRangeSummary(
        avg: nil,
        min: nil,
        max: nil,
        sampleCount: 0
    )
}

struct RawSleepSummary: Sendable, Codable, Equatable {
    let totalAsleepMinutes: Int
    let remMinutes: Int
    let coreMinutes: Int
    let deepMinutes: Int
    let unspecifiedMinutes: Int
    let awakeMinutes: Int
    let inBedMinutes: Int
    let bedtimeStart: Date?
    let wakeTimeEnd: Date?
    let selectedSourceDescription: String
    let rawSampleCount: Int

    static let empty = RawSleepSummary(
        totalAsleepMinutes: 0,
        remMinutes: 0,
        coreMinutes: 0,
        deepMinutes: 0,
        unspecifiedMinutes: 0,
        awakeMinutes: 0,
        inBedMinutes: 0,
        bedtimeStart: nil,
        wakeTimeEnd: nil,
        selectedSourceDescription: "Sem registros na janela",
        rawSampleCount: 0
    )

    var formattedTotalAsleep: String {
        Self.formatDuration(minutes: totalAsleepMinutes)
    }

    static func formatDuration(minutes: Int) -> String {
        DurationFormatter.formatHoursMinutes(totalMinutes: minutes)
    }
}

struct RawWorkoutSummary: Sendable, Codable, Identifiable, Equatable {
    let id: UUID
    let activityTypeCode: UInt
    let activityName: String
    let startDate: Date
    let endDate: Date
    let durationSeconds: Double
    let activeEnergyKcal: Double?
    let distanceMeters: Double?
    var avgHeartRateBpm: Double?
    var maxHeartRateBpm: Double?
    var hasGPSRoute: Bool
    var routePointCount: Int
    let routePoints: [RoutePoint]
    let sourceName: String
    let sessionRPE: Int?
    /// Gravado pelo Apple Watch: decide qual registro fica quando dois apps gravam o mesmo treino.
    let isWatchSource: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case activityTypeCode
        case activityName
        case startDate
        case endDate
        case durationSeconds
        case activeEnergyKcal
        case distanceMeters
        case avgHeartRateBpm
        case maxHeartRateBpm
        case hasGPSRoute
        case routePointCount
        case routePoints
        case sourceName
        case sessionRPE
        case isWatchSource
    }

    init(
        id: UUID,
        activityTypeCode: UInt,
        activityName: String,
        startDate: Date,
        endDate: Date,
        durationSeconds: Double,
        activeEnergyKcal: Double?,
        distanceMeters: Double?,
        avgHeartRateBpm: Double?,
        maxHeartRateBpm: Double?,
        hasGPSRoute: Bool,
        routePointCount: Int,
        routePoints: [RoutePoint],
        sourceName: String,
        sessionRPE: Int? = nil,
        isWatchSource: Bool = false
    ) {
        self.id = id
        self.activityTypeCode = activityTypeCode
        self.activityName = activityName
        self.startDate = startDate
        self.endDate = endDate
        self.durationSeconds = durationSeconds
        self.activeEnergyKcal = activeEnergyKcal
        self.distanceMeters = distanceMeters
        self.avgHeartRateBpm = VitalPlausibility.valid(avgHeartRateBpm, in: VitalPlausibility.heartRateRange)
        self.maxHeartRateBpm = VitalPlausibility.valid(maxHeartRateBpm, in: VitalPlausibility.heartRateRange)
        self.hasGPSRoute = hasGPSRoute
        self.routePointCount = routePointCount
        self.routePoints = routePoints
        self.sourceName = sourceName
        self.sessionRPE = sessionRPE.map { min(10, max(1, $0)) }
        self.isWatchSource = isWatchSource
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(UUID.self, forKey: .id)
        self.activityTypeCode = try c.decode(UInt.self, forKey: .activityTypeCode)
        self.activityName = try c.decode(String.self, forKey: .activityName)
        self.startDate = try c.decode(Date.self, forKey: .startDate)
        self.endDate = try c.decode(Date.self, forKey: .endDate)
        self.durationSeconds = try c.decode(Double.self, forKey: .durationSeconds)
        self.activeEnergyKcal = try c.decodeIfPresent(Double.self, forKey: .activeEnergyKcal)
        self.distanceMeters = try c.decodeIfPresent(Double.self, forKey: .distanceMeters)
        self.avgHeartRateBpm = try c.decodeIfPresent(Double.self, forKey: .avgHeartRateBpm)
        self.maxHeartRateBpm = try c.decodeIfPresent(Double.self, forKey: .maxHeartRateBpm)
        self.hasGPSRoute = try c.decodeIfPresent(Bool.self, forKey: .hasGPSRoute) ?? false
        self.routePointCount = try c.decodeIfPresent(Int.self, forKey: .routePointCount) ?? 0
        self.routePoints = try c.decodeIfPresent([RoutePoint].self, forKey: .routePoints) ?? []
        self.sourceName = try c.decodeIfPresent(String.self, forKey: .sourceName) ?? ""
        self.sessionRPE = try c.decodeIfPresent(Int.self, forKey: .sessionRPE).map { min(10, max(1, $0)) }
        self.isWatchSource = try c.decodeIfPresent(Bool.self, forKey: .isWatchSource) ?? false
    }

    var formattedDuration: String {
        RawSleepSummary.formatDuration(minutes: Int((durationSeconds / 60.0).rounded()))
    }

    /// Duração nula ou energia/distância negativa é registro corrompido, não treino.
    var isPlausible: Bool {
        durationSeconds.isFinite && durationSeconds > 0 && endDate > startDate
            && (activeEnergyKcal ?? 0) >= 0 && (distanceMeters ?? 0) >= 0
    }
}

struct DailyBaselineSample: Sendable, Codable, Equatable {
    let dayKey: String
    let date: Date
    let totalSleepMinutes: Int
    let remMinutes: Int
    let deepMinutes: Int
    let restingHeartRateBpm: Double?
    let sleepHeartRateAvgBpm: Double?
    let hrvSdnAvgMs: Double?
    let respiratoryRateAvg: Double?
    let wristTemperatureCelsius: Double?
    let activeEnergyKcal: Double?
    let dailyTrainingLoad: Double

    // Campos estendidos da Fase A7 (histórico universal de 7/30/90 dias)
    let steps: Int?
    let workoutMinutes: Int
    let workoutCount: Int
    let workoutActiveCaloriesKcal: Double?
    var bodyBatteryLeft: Int?
    var bodyBatteryCharged: Int?
    var bodyBatteryDrained: Int?
    let fatigueATL: Double?
    var stressAverage: Double?
    var stressLowest: Double?
    var stressHighest: Double?

    // Campos estendidos da Bateria Corporal v2/v3 (baselines isolados 7d/60d, regularidade e encadeamento)
    let nightLnSDNN: Double?
    var nightLnRMSSD: Double?
    let nightLowest30mHRBpm: Double?
    let sleepEfficiency: Double?
    var batteryEndOfDay: Int?
    /// Minutos de deslocamento do horário de dormir relativos à meia-noite (ex.: 23:30 = -30, 00:15 = +15).
    let bedtimeOffsetMinutes: Double?
    /// Hora local habitual de acordar (ex.: 6.75 = 06:45).
    let wakeHourLocal: Double?

    // Campos estendidos Mobile v4 (Health Monitor SpO2 + Motor Biology / Idade Biológica + Cochilos)
    let oxygenSaturationPercent: Double?
    let vo2MaxMlKgMin: Double?
    var leanBodyMassKg: Double?
    let appleExerciseMinutes: Double?
    let strengthWorkoutMinutes: Int?
    let napMinutes: Int?
    var sleepScore: Int?

    enum CodingKeys: String, CodingKey {
        case dayKey
        case date
        case totalSleepMinutes
        case remMinutes
        case deepMinutes
        case restingHeartRateBpm
        case sleepHeartRateAvgBpm
        case hrvSdnAvgMs
        case respiratoryRateAvg
        case wristTemperatureCelsius
        case activeEnergyKcal
        case dailyTrainingLoad
        case steps
        case workoutMinutes
        case workoutCount
        case workoutActiveCaloriesKcal
        case bodyBatteryLeft
        case bodyBatteryCharged
        case bodyBatteryDrained
        case fatigueATL
        case stressAverage
        case stressLowest
        case stressHighest
        case nightLnSDNN
        case nightLnRMSSD
        case nightLowest30mHRBpm
        case sleepEfficiency
        case batteryEndOfDay
        case bedtimeOffsetMinutes
        case wakeHourLocal
        case oxygenSaturationPercent
        case vo2MaxMlKgMin
        case leanBodyMassKg
        case appleExerciseMinutes
        case strengthWorkoutMinutes
        case napMinutes
        case sleepScore
    }

    init(
        dayKey: String,
        date: Date,
        totalSleepMinutes: Int,
        remMinutes: Int,
        deepMinutes: Int,
        restingHeartRateBpm: Double?,
        sleepHeartRateAvgBpm: Double?,
        hrvSdnAvgMs: Double?,
        respiratoryRateAvg: Double?,
        wristTemperatureCelsius: Double?,
        activeEnergyKcal: Double?,
        dailyTrainingLoad: Double,
        steps: Int? = nil,
        workoutMinutes: Int = 0,
        workoutCount: Int = 0,
        workoutActiveCaloriesKcal: Double? = nil,
        bodyBatteryLeft: Int? = nil,
        bodyBatteryCharged: Int? = nil,
        bodyBatteryDrained: Int? = nil,
        fatigueATL: Double? = nil,
        stressAverage: Double? = nil,
        stressLowest: Double? = nil,
        stressHighest: Double? = nil,
        nightLnSDNN: Double? = nil,
        nightLnRMSSD: Double? = nil,
        nightLowest30mHRBpm: Double? = nil,
        sleepEfficiency: Double? = nil,
        batteryEndOfDay: Int? = nil,
        bedtimeOffsetMinutes: Double? = nil,
        wakeHourLocal: Double? = nil,
        oxygenSaturationPercent: Double? = nil,
        vo2MaxMlKgMin: Double? = nil,
        leanBodyMassKg: Double? = nil,
        appleExerciseMinutes: Double? = nil,
        strengthWorkoutMinutes: Int? = nil,
        napMinutes: Int? = nil,
        sleepScore: Int? = nil
    ) {
        self.dayKey = dayKey
        self.date = date
        self.totalSleepMinutes = totalSleepMinutes
        self.remMinutes = remMinutes
        self.deepMinutes = deepMinutes
        self.restingHeartRateBpm = restingHeartRateBpm
        self.sleepHeartRateAvgBpm = sleepHeartRateAvgBpm
        self.hrvSdnAvgMs = hrvSdnAvgMs
        self.respiratoryRateAvg = respiratoryRateAvg
        self.wristTemperatureCelsius = wristTemperatureCelsius
        self.activeEnergyKcal = activeEnergyKcal
        self.dailyTrainingLoad = dailyTrainingLoad
        self.steps = steps
        self.workoutMinutes = workoutMinutes
        self.workoutCount = workoutCount
        self.workoutActiveCaloriesKcal = workoutActiveCaloriesKcal
        self.bodyBatteryLeft = bodyBatteryLeft
        self.bodyBatteryCharged = bodyBatteryCharged
        self.bodyBatteryDrained = bodyBatteryDrained
        self.fatigueATL = fatigueATL
        self.stressAverage = stressAverage
        self.stressLowest = stressLowest
        self.stressHighest = stressHighest
        self.nightLnSDNN = nightLnSDNN
        self.nightLnRMSSD = nightLnRMSSD
        self.nightLowest30mHRBpm = nightLowest30mHRBpm
        self.sleepEfficiency = sleepEfficiency
        self.batteryEndOfDay = batteryEndOfDay ?? bodyBatteryLeft
        self.bedtimeOffsetMinutes = bedtimeOffsetMinutes
        self.wakeHourLocal = wakeHourLocal
        self.oxygenSaturationPercent = oxygenSaturationPercent
        self.vo2MaxMlKgMin = vo2MaxMlKgMin
        self.leanBodyMassKg = leanBodyMassKg
        self.appleExerciseMinutes = appleExerciseMinutes
        self.strengthWorkoutMinutes = strengthWorkoutMinutes
        self.napMinutes = napMinutes
        self.sleepScore = sleepScore
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.dayKey = try c.decode(String.self, forKey: .dayKey)
        self.date = try c.decode(Date.self, forKey: .date)
        self.totalSleepMinutes = try c.decodeIfPresent(Int.self, forKey: .totalSleepMinutes) ?? 0
        self.remMinutes = try c.decodeIfPresent(Int.self, forKey: .remMinutes) ?? 0
        self.deepMinutes = try c.decodeIfPresent(Int.self, forKey: .deepMinutes) ?? 0
        self.restingHeartRateBpm = try c.decodeIfPresent(Double.self, forKey: .restingHeartRateBpm)
        self.sleepHeartRateAvgBpm = try c.decodeIfPresent(Double.self, forKey: .sleepHeartRateAvgBpm)
        self.hrvSdnAvgMs = try c.decodeIfPresent(Double.self, forKey: .hrvSdnAvgMs)
        self.respiratoryRateAvg = try c.decodeIfPresent(Double.self, forKey: .respiratoryRateAvg)
        self.wristTemperatureCelsius = try c.decodeIfPresent(Double.self, forKey: .wristTemperatureCelsius)
        self.activeEnergyKcal = try c.decodeIfPresent(Double.self, forKey: .activeEnergyKcal)
        self.dailyTrainingLoad = try c.decodeIfPresent(Double.self, forKey: .dailyTrainingLoad) ?? 0.0
        self.steps = try c.decodeIfPresent(Int.self, forKey: .steps)
        self.workoutMinutes = try c.decodeIfPresent(Int.self, forKey: .workoutMinutes) ?? 0
        self.workoutCount = try c.decodeIfPresent(Int.self, forKey: .workoutCount) ?? 0
        self.workoutActiveCaloriesKcal = try c.decodeIfPresent(Double.self, forKey: .workoutActiveCaloriesKcal)
        let leftVal = try c.decodeIfPresent(Int.self, forKey: .bodyBatteryLeft)
        self.bodyBatteryLeft = leftVal
        self.bodyBatteryCharged = try c.decodeIfPresent(Int.self, forKey: .bodyBatteryCharged)
        self.bodyBatteryDrained = try c.decodeIfPresent(Int.self, forKey: .bodyBatteryDrained)
        self.fatigueATL = try c.decodeIfPresent(Double.self, forKey: .fatigueATL)
        self.stressAverage = try c.decodeIfPresent(Double.self, forKey: .stressAverage)
        self.stressLowest = try c.decodeIfPresent(Double.self, forKey: .stressLowest)
        self.stressHighest = try c.decodeIfPresent(Double.self, forKey: .stressHighest)
        self.nightLnSDNN = try c.decodeIfPresent(Double.self, forKey: .nightLnSDNN)
        self.nightLnRMSSD = try c.decodeIfPresent(Double.self, forKey: .nightLnRMSSD)
        self.nightLowest30mHRBpm = try c.decodeIfPresent(Double.self, forKey: .nightLowest30mHRBpm)
        self.sleepEfficiency = try c.decodeIfPresent(Double.self, forKey: .sleepEfficiency)
        self.batteryEndOfDay = try c.decodeIfPresent(Int.self, forKey: .batteryEndOfDay) ?? leftVal
        self.bedtimeOffsetMinutes = try c.decodeIfPresent(Double.self, forKey: .bedtimeOffsetMinutes)
        self.wakeHourLocal = try c.decodeIfPresent(Double.self, forKey: .wakeHourLocal)
        self.oxygenSaturationPercent = try c.decodeIfPresent(Double.self, forKey: .oxygenSaturationPercent)
        self.vo2MaxMlKgMin = try c.decodeIfPresent(Double.self, forKey: .vo2MaxMlKgMin)
        self.leanBodyMassKg = try c.decodeIfPresent(Double.self, forKey: .leanBodyMassKg)
        self.appleExerciseMinutes = try c.decodeIfPresent(Double.self, forKey: .appleExerciseMinutes)
        self.strengthWorkoutMinutes = try c.decodeIfPresent(Int.self, forKey: .strengthWorkoutMinutes)
        self.napMinutes = try c.decodeIfPresent(Int.self, forKey: .napMinutes)
        self.sleepScore = try c.decodeIfPresent(Int.self, forKey: .sleepScore)
    }

    var hasAnyBiometricData: Bool {
        totalSleepMinutes > 0
            || restingHeartRateBpm != nil
            || sleepHeartRateAvgBpm != nil
            || hrvSdnAvgMs != nil
            || nightLnSDNN != nil
            || nightLnRMSSD != nil
            || nightLowest30mHRBpm != nil
            || respiratoryRateAvg != nil
            || wristTemperatureCelsius != nil
            || (activeEnergyKcal ?? 0) > 0
            || (steps ?? 0) > 0
            || dailyTrainingLoad > 0
    }

    /// A busca em lote do histórico não traz o que só o motor completo calcula (RMSSD, Bateria, Stress, nota do sono):
    /// aproveita do cache, senão forçar a atualização apagaria essas colunas de 60 dias.
    func fillingComputedGaps(from cached: DailyBaselineSample?) -> DailyBaselineSample {
        guard let cached else { return self }
        var merged = self
        merged.nightLnRMSSD = nightLnRMSSD ?? cached.nightLnRMSSD
        merged.bodyBatteryLeft = bodyBatteryLeft ?? cached.bodyBatteryLeft
        merged.bodyBatteryCharged = bodyBatteryCharged ?? cached.bodyBatteryCharged
        merged.bodyBatteryDrained = bodyBatteryDrained ?? cached.bodyBatteryDrained
        merged.batteryEndOfDay = batteryEndOfDay ?? cached.batteryEndOfDay
        merged.stressAverage = stressAverage ?? cached.stressAverage
        merged.stressLowest = stressLowest ?? cached.stressLowest
        merged.stressHighest = stressHighest ?? cached.stressHighest
        merged.sleepScore = sleepScore ?? cached.sleepScore
        merged.leanBodyMassKg = leanBodyMassKg ?? cached.leanBodyMassKg
        return merged
    }

    /// Amostra de baseline de um dia já calculado pelo motor completo (bateria real, não a estimativa
    /// grosseira de `fetchBaselineHistory`).
    static func make(
        from raw: RawDayMetrics,
        summary: ComputedDaySummary?,
        calendar: Calendar = .current
    ) -> DailyBaselineSample {
        let dayStart = calendar.startOfDay(for: raw.date)
        let workoutMins = WorkoutTotals(raw.workouts).minutes
        let strengthMins = WorkoutTotals(
            raw.workouts.filter { $0.activityTypeCode == 50 || $0.activityTypeCode == 20 || $0.activityTypeCode == 59 }
        ).minutes
        let napMins = raw.naps.reduce(0) { $0 + $1.durationMinutes }
        let workoutKcalValues = raw.workouts.compactMap(\.activeEnergyKcal)
        let workoutActiveKcal: Double? = workoutKcalValues.isEmpty
            ? (raw.workouts.isEmpty ? 0.0 : nil)
            : workoutKcalValues.reduce(0.0, +)
        // Sem sono nem FC a Bateria é só o nível padrão descendo: não entra no histórico nem vira saldo de ontem.
        let battery = summary.flatMap { $0.hasBatterySignal ? $0.bodyBattery : nil }

        return DailyBaselineSample(
            dayKey: DayKey.string(for: dayStart, calendar: calendar),
            date: dayStart,
            totalSleepMinutes: raw.sleepSummary.totalAsleepMinutes,
            remMinutes: raw.sleepSummary.remMinutes,
            deepMinutes: raw.sleepSummary.deepMinutes,
            restingHeartRateBpm: raw.restingHeartRateBpm,
            sleepHeartRateAvgBpm: raw.sleepHeartRateAvgBpm,
            hrvSdnAvgMs: raw.hrvAverageMs,
            respiratoryRateAvg: raw.respiratoryRateSummary.avg,
            wristTemperatureCelsius: raw.wristTemperatureCelsius,
            activeEnergyKcal: raw.activeEnergyKcal,
            dailyTrainingLoad: summary?.fatigue.dailyLoad ?? 0.0,
            steps: raw.steps,
            workoutMinutes: workoutMins,
            workoutCount: raw.workouts.count,
            workoutActiveCaloriesKcal: workoutActiveKcal,
            bodyBatteryLeft: battery?.left,
            bodyBatteryCharged: battery?.charged,
            bodyBatteryDrained: battery?.drained,
            fatigueATL: summary?.fatigue.atl7d,
            stressAverage: summary?.stress.average.map(Double.init),
            stressLowest: summary?.stress.lowest.map(Double.init),
            stressHighest: summary?.stress.highest.map(Double.init),
            nightLnSDNN: raw.nightRecovery?.nightLnSDNN,
            nightLnRMSSD: raw.nightRecovery?.nightLnRMSSD,
            nightLowest30mHRBpm: raw.nightRecovery?.nightLowest30mHRBpm,
            sleepEfficiency: raw.nightRecovery?.sleepEfficiency,
            batteryEndOfDay: battery?.left,
            bedtimeOffsetMinutes: raw.sleepSummary.bedtimeStart.map {
                NightRecoveryMetrics.bedtimeOffsetMinutesFromMidnight($0, calendar: calendar)
            },
            wakeHourLocal: raw.sleepSummary.wakeTimeEnd.map {
                NightRecoveryMetrics.localHourDecimal($0, calendar: calendar)
            },
            oxygenSaturationPercent: raw.oxygenSaturationPercent,
            vo2MaxMlKgMin: raw.vo2MaxMlKgMin,
            leanBodyMassKg: raw.leanBodyMassKg,
            appleExerciseMinutes: raw.appleExerciseMinutes,
            strengthWorkoutMinutes: strengthMins > 0 ? strengthMins : nil,
            napMinutes: napMins > 0 ? napMins : nil,
            sleepScore: summary?.sleepScore.score
        )
    }
}

struct RawDayMetrics: Sendable, Codable, Equatable {
    let date: Date
    let steps: Int?
    let activeEnergyKcal: Double?
    let basalEnergyKcal: Double?
    let restingHeartRateBpm: Double?
    let heartRateSummary: HeartRateDaySummary
    let heartRateSamples: [TimedMetricSample]
    let sleepHeartRateAvgBpm: Double?
    let hrvSamples: [TimedMetricSample]
    let sleepSummary: RawSleepSummary
    let respiratoryRateSummary: MetricRangeSummary
    let wristTemperatureCelsius: Double?
    let wristTemperatureDate: Date?
    let heartRateRecoveryBpm: Double?
    let heartRateRecoveryDate: Date?
    let workouts: [RawWorkoutSummary]
    let recentWorkouts: [RawWorkoutSummary]
    let metricErrors: [String: String]
    let fetchedAt: Date
    let fiveMinuteBlocks: [FiveMinuteActivityBlock]
    let nightRecovery: NightRecoveryMetrics?
    let biometricProfile: BiometricProfile
    let naps: [NapSession]
    let oxygenSaturationPercent: Double?
    let vo2MaxMlKgMin: Double?
    let leanBodyMassKg: Double?
    let waistCircumferenceCm: Double?
    let appleExerciseMinutes: Double?

    init(
        date: Date,
        steps: Int?,
        activeEnergyKcal: Double?,
        basalEnergyKcal: Double?,
        restingHeartRateBpm: Double?,
        heartRateSummary: HeartRateDaySummary,
        heartRateSamples: [TimedMetricSample],
        sleepHeartRateAvgBpm: Double?,
        hrvSamples: [TimedMetricSample],
        sleepSummary: RawSleepSummary,
        respiratoryRateSummary: MetricRangeSummary,
        wristTemperatureCelsius: Double?,
        wristTemperatureDate: Date?,
        heartRateRecoveryBpm: Double?,
        heartRateRecoveryDate: Date?,
        workouts: [RawWorkoutSummary],
        recentWorkouts: [RawWorkoutSummary],
        metricErrors: [String: String],
        fetchedAt: Date,
        fiveMinuteBlocks: [FiveMinuteActivityBlock] = [],
        nightRecovery: NightRecoveryMetrics? = nil,
        biometricProfile: BiometricProfile = .default,
        naps: [NapSession] = [],
        oxygenSaturationPercent: Double? = nil,
        vo2MaxMlKgMin: Double? = nil,
        leanBodyMassKg: Double? = nil,
        waistCircumferenceCm: Double? = nil,
        appleExerciseMinutes: Double? = nil
    ) {
        self.date = date
        self.steps = steps
        self.activeEnergyKcal = activeEnergyKcal
        self.basalEnergyKcal = basalEnergyKcal
        // Fronteira única de saneamento: nenhum motor recebe leitura fora do possível (ver `VitalPlausibility`).
        self.restingHeartRateBpm = VitalPlausibility.valid(restingHeartRateBpm, in: VitalPlausibility.heartRateRange)
        self.heartRateSummary = heartRateSummary
        self.heartRateSamples = heartRateSamples.filter(\.isPlausibleHeartRate)
        self.sleepHeartRateAvgBpm = VitalPlausibility.valid(sleepHeartRateAvgBpm, in: VitalPlausibility.heartRateRange)
        self.hrvSamples = hrvSamples.filter(\.isPlausibleHRV)
        self.sleepSummary = sleepSummary
        self.respiratoryRateSummary = respiratoryRateSummary
        self.wristTemperatureCelsius = VitalPlausibility.valid(
            wristTemperatureCelsius, in: VitalPlausibility.wristTemperatureCelsiusRange
        )
        self.wristTemperatureDate = wristTemperatureDate
        self.heartRateRecoveryBpm = VitalPlausibility.valid(
            heartRateRecoveryBpm, in: VitalPlausibility.heartRateRecoveryRange
        )
        self.heartRateRecoveryDate = heartRateRecoveryDate
        self.workouts = workouts.filter(\.isPlausible)
        self.recentWorkouts = recentWorkouts.filter(\.isPlausible)
        self.metricErrors = metricErrors
        self.fetchedAt = fetchedAt
        self.fiveMinuteBlocks = fiveMinuteBlocks
        self.nightRecovery = nightRecovery
        self.biometricProfile = biometricProfile
        self.naps = naps
        self.oxygenSaturationPercent = VitalPlausibility.valid(oxygenSaturationPercent, in: VitalPlausibility.spo2PercentRange)
        self.vo2MaxMlKgMin = VitalPlausibility.valid(vo2MaxMlKgMin, in: VitalPlausibility.vo2MaxRange)
        self.leanBodyMassKg = VitalPlausibility.valid(leanBodyMassKg, in: VitalPlausibility.leanBodyMassKgRange)
        self.waistCircumferenceCm = VitalPlausibility.valid(
            waistCircumferenceCm, in: VitalPlausibility.waistCircumferenceCmRange
        )
        self.appleExerciseMinutes = appleExerciseMinutes
    }

    var hrvAverageMs: Double? {
        guard !hrvSamples.isEmpty else { return nil }
        let sum = hrvSamples.reduce(0.0) { $0 + $1.value }
        return sum / Double(hrvSamples.count)
    }

    var hrvLatestMs: Double? {
        hrvSamples.max(by: { $0.date < $1.date })?.value
    }

    /// Métricas que alimentam Bateria/Stress. A fonte já descarta "sem dados", então qualquer erro
    /// nestas chaves é falha de acesso (autorização pendente, iPhone bloqueado, Saúde indisponível).
    static let coreMetricErrorKeys: Set<String> = [
        "HealthKit", "Frequência Cardíaca", "Sono", "VFC (SDNN)", "FC em Repouso", "Passos", "Calorias Ativas", "Treinos"
    ]

    /// Leitura degradada: pode ser exibida, mas nunca persistida em disco nem usada como carry-over.
    var hasCoreDataAccessErrors: Bool {
        metricErrors.keys.contains { Self.coreMetricErrorKeys.contains($0) }
    }

    static func unavailable(for date: Date, errorMessage: String) -> RawDayMetrics {
        RawDayMetrics(
            date: date,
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
            metricErrors: ["HealthKit": errorMessage],
            fetchedAt: Date()
        )
    }
}
