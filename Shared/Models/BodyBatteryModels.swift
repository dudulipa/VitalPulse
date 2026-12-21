import Foundation

enum BiologicalSexOption: String, Sendable, Codable, Equatable {
    case male
    case female
    case unspecified

    var label: String {
        switch self {
        case .male: return "Masculino"
        case .female: return "Feminino"
        case .unspecified: return "Não informado"
        }
    }
}

struct BiometricProfile: Sendable, Codable, Equatable {
    static let defaultMaxHeartRateBpm: Int = 190
    static let minMaxHeartRateBpm: Int = 120
    static let maxMaxHeartRateBpm: Int = 230

    let biologicalSex: BiologicalSexOption
    let ageYears: Int?
    let maxHeartRateBpm: Int
    let observedWorkoutMaxHR30dBpm: Int?

    static let `default` = BiometricProfile(
        biologicalSex: .unspecified,
        ageYears: nil,
        maxHeartRateBpm: defaultMaxHeartRateBpm,
        observedWorkoutMaxHR30dBpm: nil
    )

    init(
        biologicalSex: BiologicalSexOption = .unspecified,
        ageYears: Int? = nil,
        maxHeartRateBpm: Int = BiometricProfile.defaultMaxHeartRateBpm,
        observedWorkoutMaxHR30dBpm: Int? = nil
    ) {
        self.biologicalSex = biologicalSex
        self.ageYears = ageYears
        self.maxHeartRateBpm = Self.clampMaxHR(maxHeartRateBpm)
        self.observedWorkoutMaxHR30dBpm = observedWorkoutMaxHR30dBpm.map(Self.clampMaxHR)
    }

    enum CodingKeys: String, CodingKey {
        case biologicalSex
        case ageYears
        case maxHeartRateBpm
        case observedWorkoutMaxHR30dBpm
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.biologicalSex = try container.decodeIfPresent(BiologicalSexOption.self, forKey: .biologicalSex) ?? .unspecified
        self.ageYears = try container.decodeIfPresent(Int.self, forKey: .ageYears)
        let rawMax = try container.decodeIfPresent(Int.self, forKey: .maxHeartRateBpm) ?? Self.defaultMaxHeartRateBpm
        self.maxHeartRateBpm = Self.clampMaxHR(rawMax)
        self.observedWorkoutMaxHR30dBpm = try container.decodeIfPresent(Int.self, forKey: .observedWorkoutMaxHR30dBpm).map(Self.clampMaxHR)
    }

    /// Equação de Tanaka (2001), `208 − 0,7 × idade`: única fonte da FC máxima estimada (nunca `220 − idade`).
    static func tanakaMaxHeartRate(ageYears: Int) -> Int {
        clampMaxHR(Int((208.0 - 0.7 * Double(ageYears)).rounded()))
    }

    /// Quanto o pico de um treino pode passar da estimativa por idade e ainda ser levado a sério.
    /// Acima disso é quase sempre leitura falsa do sensor (o desvio da fórmula de Tanaka é ~10 bpm).
    static let maxPlausibleObservedExcessBpm: Int = 25

    /// Prioridade: valor que o usuário editou -> estimativa (Tanaka `208 − 0,7 × idade`, ou 190 sem idade).
    /// O pico visto em treinos nos últimos 30 dias só SOBE a estimativa (quem bateu 205 tem máxima >= 205),
    /// nunca baixa: um treino de musculação ou karatê raramente chega à máxima real, e usar o pico do mês
    /// como máxima deixava todo esforço "pesado demais" (Stress, gasto da Bateria e carga de treino).
    /// Picos muito acima da estimativa (> estimativa + 25 bpm) são tratados como erro do sensor.
    static func resolveMaxHeartRate(
        observedWorkoutMaxHR30d: Double?,
        userEditedMaxHeartRateBpm: Int?,
        ageYears: Int?
    ) -> Int {
        if let edited = userEditedMaxHeartRateBpm {
            return clampMaxHR(edited)
        }
        return raisedByObservedPeak(estimate: estimatedMaxHeartRate(ageYears: ageYears), observed: observedWorkoutMaxHR30d)
    }

    private static func estimatedMaxHeartRate(ageYears: Int?) -> Int {
        guard let age = ageYears, age > 0, age < 120 else { return defaultMaxHeartRateBpm }
        return tanakaMaxHeartRate(ageYears: age)
    }

    private static func raisedByObservedPeak(estimate: Int, observed: Double?) -> Int {
        guard let observed, observed.isFinite else { return clampMaxHR(estimate) }
        let peak = Int(observed.rounded())
        guard peak > estimate, peak <= estimate + maxPlausibleObservedExcessBpm else {
            return clampMaxHR(estimate)
        }
        return clampMaxHR(peak)
    }

    /// `userGoalsMaxHeartRateBpm` é a FC máx que a pessoa escolheu no Perfil (`UserGoals.customMaxHeartRateBpm`),
    /// ou `nil` quando ela não escolheu. Qualquer valor escolhido vale, inclusive 190.
    func effectiveMaxHeartRate(userGoalsMaxHeartRateBpm: Int? = nil) -> Int {
        if let goalsHR = userGoalsMaxHeartRateBpm {
            return Self.clampMaxHR(goalsHR)
        }
        // `maxHeartRateBpm` já vem resolvido pela fonte de dados (mesma regra de `resolveMaxHeartRate`).
        let estimate = maxHeartRateBpm != Self.defaultMaxHeartRateBpm
            ? maxHeartRateBpm
            : Self.estimatedMaxHeartRate(ageYears: ageYears)
        return Self.raisedByObservedPeak(
            estimate: estimate,
            observed: observedWorkoutMaxHR30dBpm.map(Double.init)
        )
    }

    private static func clampMaxHR(_ value: Int) -> Int {
        min(maxMaxHeartRateBpm, max(minMaxHeartRateBpm, value))
    }
}

/// Faixa única do nível da Bateria: cor, rótulo e tom iguais no iPhone, no Watch e no snapshot.
enum BatteryLevelBand: Sendable, Equatable {
    case high
    case medium
    case low

    init(level: Int) {
        switch level {
        case 70...: self = .high
        case 40..<70: self = .medium
        default: self = .low
        }
    }

    var label: String {
        switch self {
        case .high: return "Pronto"
        case .medium: return "Estável"
        case .low: return "Recarregar"
        }
    }
}

enum SleepBlockStage: String, Sendable, Codable, Equatable {
    case deep
    case core
    case rem
    case unspecified
    case nap
}

struct FiveMinuteActivityBlock: Sendable, Codable, Equatable, Identifiable {
    let index: Int
    let startDate: Date
    let endDate: Date
    let avgHeartRateBpm: Double?
    let steps: Int
    let isSleep: Bool
    let isWorkout: Bool
    let sleepStage: SleepBlockStage?
    let isNapCharging: Bool
    /// Já é o sono que conta para amanhã (deitou antes da meia-noite): hoje a Bateria não gasta nem recarrega nele.
    let isNextNightSleep: Bool

    var id: Int { index }

    enum CodingKeys: String, CodingKey {
        case index
        case startDate
        case endDate
        case avgHeartRateBpm
        case steps
        case isSleep
        case isWorkout
        case sleepStage
        case isNapCharging
        case isNextNightSleep
    }

    init(
        index: Int,
        startDate: Date,
        endDate: Date,
        avgHeartRateBpm: Double?,
        steps: Int,
        isSleep: Bool,
        isWorkout: Bool,
        sleepStage: SleepBlockStage? = nil,
        isNapCharging: Bool = false,
        isNextNightSleep: Bool = false
    ) {
        self.index = index
        self.startDate = startDate
        self.endDate = endDate
        self.avgHeartRateBpm = avgHeartRateBpm
        self.steps = max(0, steps)
        self.isSleep = isSleep
        self.isWorkout = isWorkout
        self.sleepStage = sleepStage
        self.isNapCharging = isNapCharging || (isSleep && sleepStage == .nap)
        self.isNextNightSleep = isNextNightSleep
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.index = try c.decode(Int.self, forKey: .index)
        self.startDate = try c.decode(Date.self, forKey: .startDate)
        self.endDate = try c.decode(Date.self, forKey: .endDate)
        self.avgHeartRateBpm = try c.decodeIfPresent(Double.self, forKey: .avgHeartRateBpm)
        self.steps = max(0, try c.decodeIfPresent(Int.self, forKey: .steps) ?? 0)
        self.isSleep = try c.decodeIfPresent(Bool.self, forKey: .isSleep) ?? false
        self.isWorkout = try c.decodeIfPresent(Bool.self, forKey: .isWorkout) ?? false
        self.sleepStage = try c.decodeIfPresent(SleepBlockStage.self, forKey: .sleepStage)
        let decodedNap = try c.decodeIfPresent(Bool.self, forKey: .isNapCharging) ?? false
        self.isNapCharging = decodedNap || (self.isSleep && self.sleepStage == .nap)
        self.isNextNightSleep = try c.decodeIfPresent(Bool.self, forKey: .isNextNightSleep) ?? false
    }
}

struct NightRecoveryMetrics: Sendable, Codable, Equatable {
    static let fallbackSleepEfficiencyWithoutAwakeRecord: Double = 0.85

    let nightLnSDNN: Double?
    let nightSDNNMedianMs: Double?
    let nightLnRMSSD: Double?
    let nightRMSSDMs: Double?
    let nightLowest30mHRBpm: Double?
    let hoursSlept: Double
    let sleepEfficiency: Double
    let minSleepHRTime: Date?
    let minSleepHRBpm: Double?
    let rmssdArtifactRatio: Double?
    let rmssdHighAnomalyFlagged: Bool

    enum CodingKeys: String, CodingKey {
        case nightLnSDNN
        case nightSDNNMedianMs
        case nightLnRMSSD
        case nightRMSSDMs
        case nightLowest30mHRBpm
        case hoursSlept
        case sleepEfficiency
        case minSleepHRTime
        case minSleepHRBpm
        case rmssdArtifactRatio
        case rmssdHighAnomalyFlagged
    }

    init(
        nightLnSDNN: Double?,
        nightSDNNMedianMs: Double?,
        nightLnRMSSD: Double?,
        nightRMSSDMs: Double?,
        nightLowest30mHRBpm: Double?,
        hoursSlept: Double,
        sleepEfficiency: Double,
        minSleepHRTime: Date? = nil,
        minSleepHRBpm: Double? = nil,
        rmssdArtifactRatio: Double? = nil,
        rmssdHighAnomalyFlagged: Bool = false
    ) {
        self.nightLnSDNN = nightLnSDNN
        self.nightSDNNMedianMs = nightSDNNMedianMs
        self.nightLnRMSSD = nightLnRMSSD
        self.nightRMSSDMs = nightRMSSDMs
        self.nightLowest30mHRBpm = nightLowest30mHRBpm
        self.hoursSlept = hoursSlept
        self.sleepEfficiency = sleepEfficiency
        self.minSleepHRTime = minSleepHRTime
        self.minSleepHRBpm = minSleepHRBpm
        self.rmssdArtifactRatio = rmssdArtifactRatio
        self.rmssdHighAnomalyFlagged = rmssdHighAnomalyFlagged
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.nightLnSDNN = try c.decodeIfPresent(Double.self, forKey: .nightLnSDNN)
        self.nightSDNNMedianMs = try c.decodeIfPresent(Double.self, forKey: .nightSDNNMedianMs)
        self.nightLnRMSSD = try c.decodeIfPresent(Double.self, forKey: .nightLnRMSSD)
        self.nightRMSSDMs = try c.decodeIfPresent(Double.self, forKey: .nightRMSSDMs)
        self.nightLowest30mHRBpm = try c.decodeIfPresent(Double.self, forKey: .nightLowest30mHRBpm)
        self.hoursSlept = try c.decodeIfPresent(Double.self, forKey: .hoursSlept) ?? 0.0
        self.sleepEfficiency = try c.decodeIfPresent(Double.self, forKey: .sleepEfficiency) ?? 0.0
        self.minSleepHRTime = try c.decodeIfPresent(Date.self, forKey: .minSleepHRTime)
        self.minSleepHRBpm = try c.decodeIfPresent(Double.self, forKey: .minSleepHRBpm)
        self.rmssdArtifactRatio = try c.decodeIfPresent(Double.self, forKey: .rmssdArtifactRatio)
        self.rmssdHighAnomalyFlagged = try c.decodeIfPresent(Bool.self, forKey: .rmssdHighAnomalyFlagged) ?? false
    }

    static let empty = NightRecoveryMetrics(
        nightLnSDNN: nil,
        nightSDNNMedianMs: nil,
        nightLnRMSSD: nil,
        nightRMSSDMs: nil,
        nightLowest30mHRBpm: nil,
        hoursSlept: 0.0,
        sleepEfficiency: 0.0
    )

    /// Eficiência calculada estritamente sobre estágios do Apple Watch (asleep / (asleep + awake)),
    /// ignorando `inBed` (inflado pelo iPhone). Fallback `0.85` quando há sono mas nenhum registro de vigília.
    static func computeSleepEfficiency(asleepMinutes: Int, awakeMinutes: Int) -> Double {
        guard asleepMinutes > 0 else { return 0.0 }
        guard awakeMinutes > 0 else {
            return fallbackSleepEfficiencyWithoutAwakeRecord
        }
        let total = Double(asleepMinutes + awakeMinutes)
        guard total > 0 else { return fallbackSleepEfficiencyWithoutAwakeRecord }
        return min(1.0, max(0.0, Double(asleepMinutes) / total))
    }

    /// Calcula a mediana de `ln(SDNN)` estritamente das amostras DENTRO da janela de sono.
    /// Nunca fabrica valor quando não houver leitura intra-sono.
    static func computeNightSDNN(
        hrvSamples: [TimedMetricSample],
        sleepStart: Date?,
        sleepEnd: Date?
    ) -> (lnMedian: Double?, medianMs: Double?) {
        guard let sleepStart, let sleepEnd, sleepEnd > sleepStart else {
            return (nil, nil)
        }
        let inSleepValues = hrvSamples
            .filter { $0.isPlausibleHRV && $0.date >= sleepStart && $0.date <= sleepEnd }
            .map(\.value)

        guard !inSleepValues.isEmpty else {
            return (nil, nil)
        }

        let lnValues = inSleepValues.map { log($0) }
        return (median(lnValues), median(inSleepValues))
    }

    /// Calcula a média dos 30 minutos com menor FC durante a janela de sono,
    /// agrupando amostras intra-sono em blocos de 5 minutos com janela deslizante de 30 minutos.
    /// Faz fallback para `fallbackRestingHR` se não houver leituras de FC dentro do sono.
    static func computeLowest30MinHR(
        samples: [TimedMetricSample],
        sleepStart: Date?,
        sleepEnd: Date?,
        fallbackRestingHR: Double?
    ) -> Double? {
        guard let sleepStart, let sleepEnd, sleepEnd > sleepStart else {
            return fallbackRestingHR
        }
        let inSleep = samples.filter { $0.date >= sleepStart && $0.date <= sleepEnd && $0.isPlausibleHeartRate }

        guard !inSleep.isEmpty else {
            return fallbackRestingHR
        }

        let bucketDuration: TimeInterval = 300.0 // 5 min
        let totalDuration = sleepEnd.timeIntervalSince(sleepStart)
        let bucketCount = max(1, Int(ceil(totalDuration / bucketDuration)))

        var bucketSums = Array(repeating: 0.0, count: bucketCount)
        var bucketCounts = Array(repeating: 0, count: bucketCount)

        for sample in inSleep {
            let idx = min(bucketCount - 1, max(0, Int(floor(sample.date.timeIntervalSince(sleepStart) / bucketDuration))))
            bucketSums[idx] += sample.value
            bucketCounts[idx] += 1
        }

        let bucketAverages: [Double?] = (0..<bucketCount).map { idx in
            bucketCounts[idx] > 0 ? (bucketSums[idx] / Double(bucketCounts[idx])) : nil
        }

        let windowSize = 6 // 6 * 5 min = 30 min
        if bucketCount >= windowSize {
            var lowestWindowAvg: Double?
            for startIdx in 0...(bucketCount - windowSize) {
                let slice = bucketAverages[startIdx..<(startIdx + windowSize)].compactMap { $0 }
                guard slice.count >= 2 else { continue }
                let avg = slice.reduce(0.0, +) / Double(slice.count)
                if let currentMin = lowestWindowAvg {
                    lowestWindowAvg = min(currentMin, avg)
                } else {
                    lowestWindowAvg = avg
                }
            }
            if let lowestWindowAvg {
                return lowestWindowAvg
            }
        }

        // Fallback quando a janela de sono é curta ou esparsa: média das amostras intra-sono válidas
        let populated = bucketAverages.compactMap { $0 }
        guard !populated.isEmpty else { return fallbackRestingHR }
        return populated.reduce(0.0, +) / Double(populated.count)
    }

    /// Localiza o instante em que a frequência cardíaca atingiu seu mínimo suavizado durante a janela de sono
    /// (base para o Recovery Index no SleepScoreEngine).
    static func computeMinSleepHRPoint(
        samples: [TimedMetricSample],
        sleepStart: Date?,
        sleepEnd: Date?
    ) -> (time: Date, bpm: Double)? {
        guard let sleepStart, let sleepEnd, sleepEnd > sleepStart else {
            return nil
        }
        let inSleep = samples.filter { $0.date >= sleepStart && $0.date <= sleepEnd && $0.isPlausibleHeartRate }

        guard !inSleep.isEmpty else { return nil }

        // Agrupa em janelas de 15 minutos para evitar ruído óptico isolado de 1 amostra
        let bucketDuration: TimeInterval = 900.0
        let totalDuration = sleepEnd.timeIntervalSince(sleepStart)
        let bucketCount = max(1, Int(ceil(totalDuration / bucketDuration)))

        var bucketSums = Array(repeating: 0.0, count: bucketCount)
        var bucketCounts = Array(repeating: 0, count: bucketCount)

        for sample in inSleep {
            let idx = min(bucketCount - 1, max(0, Int(floor(sample.date.timeIntervalSince(sleepStart) / bucketDuration))))
            bucketSums[idx] += sample.value
            bucketCounts[idx] += 1
        }

        var bestBucketIdx: Int?
        var bestAvg: Double = .infinity
        for idx in 0..<bucketCount where bucketCounts[idx] > 0 {
            let avg = bucketSums[idx] / Double(bucketCounts[idx])
            if avg < bestAvg {
                bestAvg = avg
                bestBucketIdx = idx
            }
        }

        if let bestIdx = bestBucketIdx, bestAvg.isFinite {
            let centerTime = min(sleepEnd, sleepStart.addingTimeInterval((Double(bestIdx) + 0.5) * bucketDuration))
            return (time: centerTime, bpm: bestAvg)
        }

        if let lowestSample = inSleep.min(by: { $0.value < $1.value }) {
            return (time: lowestSample.date, bpm: lowestSample.value)
        }
        return nil
    }

    /// Converte o horário de dormir para minutos relativos à meia-noite (ex.: 23:30 = -30, 00:15 = +15),
    /// evitando descontinuidade circular ao cruzar 00:00.
    static func bedtimeOffsetMinutesFromMidnight(_ date: Date, calendar: Calendar = .current) -> Double {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        let totalMins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
        return totalMins >= 720 ? Double(totalMins - 1440) : Double(totalMins)
    }

    /// Converte a hora de acordar para hora local decimal (ex.: 06:45 = 6.75).
    static func localHourDecimal(_ date: Date, calendar: Calendar = .current) -> Double {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        return Double(comps.hour ?? 7) + Double(comps.minute ?? 0) / 60.0
    }

    static func median(_ values: [Double]) -> Double? {
        let valid = values.filter(\.isFinite).sorted()
        guard !valid.isEmpty else { return nil }
        let count = valid.count
        if count % 2 == 1 {
            return valid[count / 2]
        }
        return (valid[count / 2 - 1] + valid[count / 2]) / 2.0
    }
}

/// Baselines de 7 e 60 dias + contração Bayesiana (Lifelines) estritamente isolados por fonte de VFC
/// (`ln(SDNN)` vs `ln(RMSSD)`), além de RHR noturna, respiração, temperatura, sono e regularidade.
struct RecoveryBaselineStats: Sendable, Codable, Equatable {
    // Baselines isolados de ln(SDNN)
    let sdnn60Mean: Double?
    let sdnn60StdDev: Double?
    let sdnn7Mean: Double?
    let sdnnValidDays: Int

    // Baselines isolados de ln(RMSSD) — NUNCA misturados com SDNN
    let rmssd60Mean: Double?
    let rmssd60StdDev: Double?
    let rmssd7Mean: Double?
    let rmssdValidDays: Int

    // Baseline de 60 dias de RHR noturna (menor média de 30 min no sono)
    let rhr60Mean: Double?
    let rhr60StdDev: Double?
    let rhrValidDays: Int

    // Contração Bayesiana (Cold-Start, k=4) + SWC + CV semanal (Motores v3)
    let sdnnPosteriorMeanLn: Double?
    let sdnnPosteriorStdLn: Double?
    let sdnnUsedBayesianShrinkage: Bool
    let sdnn7ValidCount: Int
    let sdnn7Valid: Bool
    let sdnnWeeklyCVPercent: Double?
    let sdnnSWCLowerMs: Double?
    let sdnnSWCUpperMs: Double?

    let rmssdPosteriorMeanLn: Double?
    let rmssdPosteriorStdLn: Double?
    let rmssdUsedBayesianShrinkage: Bool
    let rmssd7ValidCount: Int
    let rmssd7Valid: Bool
    let rmssdWeeklyCVPercent: Double?
    let rmssdSWCLowerMs: Double?
    let rmssdSWCUpperMs: Double?

    let isAutonomicInstabilityFlagged: Bool
    let probableParasympatheticSaturation: Bool

    // Baselines móveis de 60 dias adicionais (Radar 2x2 e Modulação Circadiana)
    let respiratoryRate60Mean: Double?
    let respiratoryRate60StdDev: Double?
    let respiratoryRateValidDays: Int
    let wristTemperature60Mean: Double?
    let wristTemperature60StdDev: Double?
    let wristTemperatureValidDays: Int
    let sleepDuration60Mean: Double?
    let sleepDuration60StdDev: Double?
    let sleepDurationValidDays: Int
    let habitualWakeHourLocal: Double?
    let medianBedtimeOffset14dMinutes: Double?
    let bedtime14dValidNights: Int

    init(
        sdnn60Mean: Double?,
        sdnn60StdDev: Double?,
        sdnn7Mean: Double?,
        sdnnValidDays: Int,
        rmssd60Mean: Double?,
        rmssd60StdDev: Double?,
        rmssd7Mean: Double?,
        rmssdValidDays: Int,
        rhr60Mean: Double?,
        rhr60StdDev: Double?,
        rhrValidDays: Int,
        sdnnPosteriorMeanLn: Double? = nil,
        sdnnPosteriorStdLn: Double? = nil,
        sdnnUsedBayesianShrinkage: Bool = false,
        sdnn7ValidCount: Int = 0,
        sdnn7Valid: Bool = false,
        sdnnWeeklyCVPercent: Double? = nil,
        sdnnSWCLowerMs: Double? = nil,
        sdnnSWCUpperMs: Double? = nil,
        rmssdPosteriorMeanLn: Double? = nil,
        rmssdPosteriorStdLn: Double? = nil,
        rmssdUsedBayesianShrinkage: Bool = false,
        rmssd7ValidCount: Int = 0,
        rmssd7Valid: Bool = false,
        rmssdWeeklyCVPercent: Double? = nil,
        rmssdSWCLowerMs: Double? = nil,
        rmssdSWCUpperMs: Double? = nil,
        isAutonomicInstabilityFlagged: Bool = false,
        probableParasympatheticSaturation: Bool = false,
        respiratoryRate60Mean: Double? = nil,
        respiratoryRate60StdDev: Double? = nil,
        respiratoryRateValidDays: Int = 0,
        wristTemperature60Mean: Double? = nil,
        wristTemperature60StdDev: Double? = nil,
        wristTemperatureValidDays: Int = 0,
        sleepDuration60Mean: Double? = nil,
        sleepDuration60StdDev: Double? = nil,
        sleepDurationValidDays: Int = 0,
        habitualWakeHourLocal: Double? = nil,
        medianBedtimeOffset14dMinutes: Double? = nil,
        bedtime14dValidNights: Int = 0
    ) {
        self.sdnn60Mean = sdnn60Mean
        self.sdnn60StdDev = sdnn60StdDev
        self.sdnn7Mean = sdnn7Mean
        self.sdnnValidDays = sdnnValidDays
        self.rmssd60Mean = rmssd60Mean
        self.rmssd60StdDev = rmssd60StdDev
        self.rmssd7Mean = rmssd7Mean
        self.rmssdValidDays = rmssdValidDays
        self.rhr60Mean = rhr60Mean
        self.rhr60StdDev = rhr60StdDev
        self.rhrValidDays = rhrValidDays
        self.sdnnPosteriorMeanLn = sdnnPosteriorMeanLn ?? sdnn60Mean
        self.sdnnPosteriorStdLn = sdnnPosteriorStdLn ?? sdnn60StdDev
        self.sdnnUsedBayesianShrinkage = sdnnUsedBayesianShrinkage
        self.sdnn7ValidCount = sdnn7ValidCount
        self.sdnn7Valid = sdnn7Valid
        self.sdnnWeeklyCVPercent = sdnnWeeklyCVPercent
        self.sdnnSWCLowerMs = sdnnSWCLowerMs
        self.sdnnSWCUpperMs = sdnnSWCUpperMs
        self.rmssdPosteriorMeanLn = rmssdPosteriorMeanLn ?? rmssd60Mean
        self.rmssdPosteriorStdLn = rmssdPosteriorStdLn ?? rmssd60StdDev
        self.rmssdUsedBayesianShrinkage = rmssdUsedBayesianShrinkage
        self.rmssd7ValidCount = rmssd7ValidCount
        self.rmssd7Valid = rmssd7Valid
        self.rmssdWeeklyCVPercent = rmssdWeeklyCVPercent
        self.rmssdSWCLowerMs = rmssdSWCLowerMs
        self.rmssdSWCUpperMs = rmssdSWCUpperMs
        self.isAutonomicInstabilityFlagged = isAutonomicInstabilityFlagged
        self.probableParasympatheticSaturation = probableParasympatheticSaturation
        self.respiratoryRate60Mean = respiratoryRate60Mean
        self.respiratoryRate60StdDev = respiratoryRate60StdDev
        self.respiratoryRateValidDays = respiratoryRateValidDays
        self.wristTemperature60Mean = wristTemperature60Mean
        self.wristTemperature60StdDev = wristTemperature60StdDev
        self.wristTemperatureValidDays = wristTemperatureValidDays
        self.sleepDuration60Mean = sleepDuration60Mean
        self.sleepDuration60StdDev = sleepDuration60StdDev
        self.sleepDurationValidDays = sleepDurationValidDays
        self.habitualWakeHourLocal = habitualWakeHourLocal
        self.medianBedtimeOffset14dMinutes = medianBedtimeOffset14dMinutes
        self.bedtime14dValidNights = bedtime14dValidNights
    }

    static let empty = RecoveryBaselineStats(
        sdnn60Mean: nil,
        sdnn60StdDev: nil,
        sdnn7Mean: nil,
        sdnnValidDays: 0,
        rmssd60Mean: nil,
        rmssd60StdDev: nil,
        rmssd7Mean: nil,
        rmssdValidDays: 0,
        rhr60Mean: nil,
        rhr60StdDev: nil,
        rhrValidDays: 0
    )
}
