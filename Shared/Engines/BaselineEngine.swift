import Foundation

/// Motor de baselines móveis de 7d/60d, arranque Bayesiano empírico (Coorte Lifelines, Tegegne et al., 2020),
/// SWC individual, CV semanal (`> 8,0%`) e detecção de saturação parassimpática.
///
/// Regras permanentes:
/// - 100% puro (`Foundation` apenas).
/// - Separação inviolável entre séries de `ln(RMSSD)` e `ln(SDNN)`.
struct BaselineEngine: Sendable {
    static let bayesianPseudoNightsK: Double = 4.0
    static let bayesianTransitionNights: Int = 30
    static let bayesianPriorLogStdDev: Double = 0.22
    static let minPosteriorLogStdDev: Double = 0.05
    static let minimumAcuteSevenDaySamples: Int = 4
    static let autonomicInstabilityCVThresholdPercent: Double = 8.0
    static let parasympatheticSaturationMaxRHRBpm: Double = 52.0
    static let neutralFallbackRMSSDPriorMs: Double = 36.0
    static let neutralFallbackSDNNPriorMs: Double = 42.0

    private enum Polarity {
        case higherIsBetter
        case lowerIsBetter
        case neutralRange
    }

    private struct MetricConfig {
        let id: String
        let name: String
        let unit: String
        /// Meia-largura mínima da faixa (erro do sensor + variação biológica dia a dia).
        let minSpread: Double
        let fallbackLower: Double
        let fallbackUpper: Double
        let polarity: Polarity
        /// Faixa de referência absoluta (ignora o histórico) quando a variação pessoal é menor que o erro do sensor.
        var referenceBand: ClosedRange<Double>? = nil
    }

    /// Faixa pessoal = mediana ± 1,5 desvio robusto (1,4826·MAD) ≈ 87% dos dias normais dentro.
    /// A antiga média ± 1 DP marcava ~1 em cada 3 dias normais como "Acima/Abaixo".
    static let personalBandRobustSDs: Double = 1.5

    private static let sleepConfig = MetricConfig(
        id: "sleep",
        name: "Sono Total",
        unit: "min",
        minSpread: 45.0,
        fallbackLower: 420.0,
        fallbackUpper: 540.0,
        polarity: .higherIsBetter
    )

    private static let hrvConfig = MetricConfig(
        id: "hrv",
        name: "VFC (SDNN)",
        unit: "ms",
        minSpread: 6.0,
        fallbackLower: 35.0,
        fallbackUpper: 85.0,
        polarity: .higherIsBetter
    )

    private static let rhrConfig = MetricConfig(
        id: "rhr",
        name: "FC em Repouso",
        unit: "bpm",
        minSpread: 3.0,
        fallbackLower: 48.0,
        fallbackUpper: 68.0,
        polarity: .lowerIsBetter
    )

    private static let sleepHRConfig = MetricConfig(
        id: "sleep_hr",
        name: "FC no Sono",
        unit: "bpm",
        minSpread: 3.0,
        fallbackLower: 45.0,
        fallbackUpper: 65.0,
        polarity: .lowerIsBetter
    )

    private static let respConfig = MetricConfig(
        id: "respiratory",
        name: "Freq. Respiratória",
        unit: "resp/min",
        minSpread: 0.8,
        fallbackLower: 12.0,
        fallbackUpper: 17.0,
        polarity: .neutralRange
    )

    private static let wristTempConfig = MetricConfig(
        id: "wrist_temp",
        name: "Temp. do Pulso",
        unit: "°C",
        minSpread: 0.30,
        fallbackLower: 36.00,
        fallbackUpper: 36.90,
        polarity: .neutralRange
    )

    private static let loadConfig = MetricConfig(
        id: "daily_load",
        name: "Carga Diária",
        unit: "u.a.",
        minSpread: 10.0,
        fallbackLower: 20.0,
        fallbackUpper: 65.0,
        polarity: .neutralRange
    )

    private static let spo2Config = MetricConfig(
        id: "spo2",
        name: "SpO2",
        unit: "%",
        minSpread: 2.0,
        fallbackLower: 95.0,
        fallbackUpper: 100.0,
        polarity: .higherIsBetter,
        // Oxímetro de pulso tem erro de ±2–3%: uma faixa pessoal de ±0,2% marcaria 97% como "Abaixo".
        referenceBand: 95.0...100.0
    )

    // MARK: - Tabela de Priors Demográficos Lifelines (Tegegne et al., 2020)

    /// Lookup interpolado linearmente por idade e sexo para `RMSSD_prior` (ms) da coorte Lifelines.
    /// Fallback neutro: `36.0 ms` quando idade estiver ausente.
    static func lifelinesRMSSDPriorMs(
        ageYears: Int?,
        biologicalSex: BiologicalSexOption
    ) -> Double {
        guard let ageYears, ageYears > 0, ageYears < 120 else {
            return neutralFallbackRMSSDPriorMs
        }

        // Pontos médios das faixas etárias de Tegegne et al. (2020):
        // 20–24 (22), 30–34 (32), 40–44 (42), 50–54 (52), 60–64 (62), 70–74 (72)
        let anchors: [(age: Double, female: Double, male: Double)] = [
            (22.0, 52.1, 47.6),
            (32.0, 42.3, 36.9),
            (42.0, 33.9, 29.0),
            (52.0, 26.6, 23.7),
            (62.0, 20.5, 19.1),
            (72.0, 18.3, 16.0)
        ]

        func valueForSex(_ entry: (age: Double, female: Double, male: Double)) -> Double {
            switch biologicalSex {
            case .female: return entry.female
            case .male: return entry.male
            case .unspecified: return (entry.female + entry.male) / 2.0
            }
        }

        let age = Double(ageYears)
        if age <= anchors[0].age {
            return valueForSex(anchors[0])
        }
        if age >= anchors[anchors.count - 1].age {
            return valueForSex(anchors[anchors.count - 1])
        }

        for i in 0..<(anchors.count - 1) {
            let lo = anchors[i]
            let hi = anchors[i + 1]
            if age >= lo.age && age <= hi.age {
                let frac = (age - lo.age) / (hi.age - lo.age)
                let vLo = valueForSex(lo)
                let vHi = valueForSex(hi)
                return vLo + (vHi - vLo) * frac
            }
        }
        return neutralFallbackRMSSDPriorMs
    }

    /// Prior conservador equivalente para `SDNN` quando a série ativa for `VFC (SDNN)` (nunca misturado com RMSSD).
    static func lifelinesSDNNPriorMs(
        ageYears: Int?,
        biologicalSex: BiologicalSexOption
    ) -> Double {
        guard ageYears != nil else {
            return neutralFallbackSDNNPriorMs
        }
        // Em adultos saudáveis na janela noturna/curta, SDNN situa-se tipicamente ~15% acima do RMSSD.
        return lifelinesRMSSDPriorMs(ageYears: ageYears, biologicalSex: biologicalSex) * 1.15
    }

    /// Contração Empírica de Bayes (Cold-Start, `k = 4` pseudonoites) para `n < 30`,
    /// transitando para a janela móvel pura de 60 dias quando `n >= 30`.
    static func computeEmpiricalBayesLogPosterior(
        observedLnValues: [Double],
        priorMs: Double,
        pseudoNightsK: Double = bayesianPseudoNightsK
    ) -> (meanLn: Double, stdLn: Double, usedShrinkage: Bool, swcLowerMs: Double, swcUpperMs: Double) {
        let valid = observedLnValues.filter(\.isFinite)
        let n = valid.count
        let priorLn = log(max(5.0, priorMs))
        let priorVar = bayesianPriorLogStdDev * bayesianPriorLogStdDev

        let postMean: Double
        let postStd: Double
        let usedShrinkage: Bool

        if n == 0 {
            postMean = priorLn
            postStd = bayesianPriorLogStdDev
            usedShrinkage = true
        } else if n < bayesianTransitionNights {
            let obsMean = valid.reduce(0.0, +) / Double(n)
            let obsVar: Double
            if n >= 2 {
                obsVar = valid.reduce(0.0) { acc, v in
                    let d = v - obsMean
                    return acc + d * d
                } / Double(n)
            } else {
                obsVar = 0.0
            }

            let weightN = Double(n) / (Double(n) + pseudoNightsK)
            postMean = weightN * obsMean + (1.0 - weightN) * priorLn
            let postVar = weightN * obsVar + (1.0 - weightN) * priorVar
            postStd = max(minPosteriorLogStdDev, sqrt(max(0.0, postVar)))
            usedShrinkage = true
        } else {
            let stats = meanAndStdDev(valid)
            postMean = stats.mean ?? priorLn
            postStd = max(minPosteriorLogStdDev, stats.stdDev ?? bayesianPriorLogStdDev)
            usedShrinkage = false
        }

        // SWC individual: mu ± 0.5 * sigma em espaço log, exponenciando apenas para exibição em ms
        let swcLower = exp(postMean - 0.5 * postStd)
        let swcUpper = exp(postMean + 0.5 * postStd)
        return (postMean, postStd, usedShrinkage, swcLower, swcUpper)
    }

    /// Detecta provável Saturação Parassimpática (bradicardia vagal em atletas):
    /// FCR basal <= 52 bpm E `zHRV < -0.5` simultaneamente com `zRHR > +0.5`
    /// (onde `zRHR > 0` indica FC noturna AINDA MAIS BAIXA que a média pessoal).
    static func detectParasympatheticSaturation(
        rhrBaselineBpm: Double?,
        zHRV: Double,
        zRHR: Double
    ) -> Bool {
        guard let rhr = rhrBaselineBpm, rhr.isFinite, rhr <= parasympatheticSaturationMaxRHRBpm else {
            return false
        }
        return zHRV < -0.5 && zRHR > 0.5
    }

    // MARK: - Cálculo Completo de Baselines (7d / 60d + Bayes + Monitoramento)

    static func compute(
        rawMetrics: RawDayMetrics,
        todayDailyLoad: Double,
        history: [DailyBaselineSample],
        calendar: Calendar = .current
    ) -> BaselineReport {
        let targetDayStart = calendar.startOfDay(for: rawMetrics.date)
        let sortedPrior = history
            .filter { calendar.startOfDay(for: $0.date) < targetDayStart }
            .sorted { $0.date < $1.date }

        // Janelas por dias do calendário, não por número de entradas: com dias faltando no histórico,
        // "os últimos 7" podiam ir semanas para trás.
        func withinLast(_ days: Int) -> [DailyBaselineSample] {
            guard let windowStart = calendar.date(byAdding: .day, value: -days, to: targetDayStart) else {
                return Array(sortedPrior.suffix(days))
            }
            return sortedPrior.filter { calendar.startOfDay(for: $0.date) >= windowStart }
        }
        let prior60 = withinLast(60)
        let prior14 = withinLast(14)
        let prior7 = withinLast(7)

        let validDays = prior60.filter(\.hasAnyBiometricData).count
        let calibrationStatus: CalibrationStatus
        if validDays < 7 {
            calibrationStatus = .calibrating(daysCollected: validDays, targetDays: 7)
        } else if validDays < 14 {
            calibrationStatus = .provisional(daysCollected: validDays, targetDays: 14)
        } else {
            calibrationStatus = .calibrated(daysCollected: validDays)
        }

        // Séries de 60 dias para cada biomarcador
        let sleepValues = prior60.compactMap { $0.totalSleepMinutes > 0 ? Double($0.totalSleepMinutes) : nil }
        let hrvValues = prior60.compactMap(\.hrvSdnAvgMs).filter { $0.isFinite && $0 > 0 }
        let rhrValues = prior60.compactMap(\.restingHeartRateBpm).filter(\.isFinite)
        let sleepHRValues = prior60.compactMap(\.sleepHeartRateAvgBpm).filter(\.isFinite)
        let respValues = prior60.compactMap(\.respiratoryRateAvg).filter(\.isFinite)
        let tempValues = prior60.compactMap(\.wristTemperatureCelsius).filter(\.isFinite)
        let loadValues = prior60.compactMap { $0.dailyTrainingLoad > 0 ? $0.dailyTrainingLoad : nil }
        let spo2Values = prior60.compactMap(\.oxygenSaturationPercent).filter { $0.isFinite && $0 >= 70.0 && $0 <= 100.0 }

        let todaySleep: Double? = rawMetrics.sleepSummary.totalAsleepMinutes > 0
            ? Double(rawMetrics.sleepSummary.totalAsleepMinutes)
            : nil

        // Priors demográficos Lifelines (Tegegne et al., 2020)
        let profile = rawMetrics.biometricProfile
        let rmssdPriorMs = lifelinesRMSSDPriorMs(
            ageYears: profile.ageYears,
            biologicalSex: profile.biologicalSex
        )
        let sdnnPriorMs = lifelinesSDNNPriorMs(
            ageYears: profile.ageYears,
            biologicalSex: profile.biologicalSex
        )

        // Baselines estritamente isolados de ln(SDNN) (nunca misturar com RMSSD)
        let sdnn60Values = prior60.compactMap(\.nightLnSDNN).filter(\.isFinite)
        let sdnn7Values = prior7.compactMap(\.nightLnSDNN).filter(\.isFinite)
        let sdnn60Stats = meanAndStdDev(sdnn60Values)
        let sdnn7Valid = sdnn7Values.count >= minimumAcuteSevenDaySamples
        let sdnn7Stats = sdnn7Valid ? meanAndStdDev(sdnn7Values) : (mean: nil, stdDev: nil)
        let sdnnWeeklyCV: Double? = {
            guard sdnn7Valid, let m = sdnn7Stats.mean, let s = sdnn7Stats.stdDev, m > 0 else { return nil }
            return 100.0 * s / m
        }()
        let sdnnBayes = computeEmpiricalBayesLogPosterior(
            observedLnValues: sdnn60Values,
            priorMs: sdnnPriorMs
        )

        // Baselines estritamente isolados de ln(RMSSD) (nunca misturar com SDNN)
        let rmssd60Values = prior60.compactMap(\.nightLnRMSSD).filter(\.isFinite)
        let rmssd7Values = prior7.compactMap(\.nightLnRMSSD).filter(\.isFinite)
        let rmssd60Stats = meanAndStdDev(rmssd60Values)
        let rmssd7Valid = rmssd7Values.count >= minimumAcuteSevenDaySamples
        let rmssd7Stats = rmssd7Valid ? meanAndStdDev(rmssd7Values) : (mean: nil, stdDev: nil)
        let rmssdWeeklyCV: Double? = {
            guard rmssd7Valid, let m = rmssd7Stats.mean, let s = rmssd7Stats.stdDev, m > 0 else { return nil }
            return 100.0 * s / m
        }()
        let rmssdBayes = computeEmpiricalBayesLogPosterior(
            observedLnValues: rmssd60Values,
            priorMs: rmssdPriorMs
        )

        // RHR noturna (menor média de 30 min no sono) + demais baselines de 60 dias
        let rhr60Values = prior60
            .compactMap { $0.nightLowest30mHRBpm ?? $0.sleepHeartRateAvgBpm ?? $0.restingHeartRateBpm }
            .filter(\.isFinite)
        let rhr60Stats = meanAndStdDev(rhr60Values)
        let resp60Stats = meanAndStdDev(respValues)
        let temp60Stats = meanAndStdDev(tempValues)
        let sleep60Stats = meanAndStdDev(sleepValues)

        // Hora habitual de acordar (mediana dos últimos 60d) e mediana de horário de dormir (últimos 14d)
        let wakeHours = prior60.compactMap(\.wakeHourLocal).filter { $0.isFinite && $0 >= 0 && $0 < 24 }
        let habitualWakeHour = NightRecoveryMetrics.median(wakeHours)
        let bedtimeOffsets14 = prior14.compactMap(\.bedtimeOffsetMinutes).filter(\.isFinite)
        let medianBedtime14 = NightRecoveryMetrics.median(bedtimeOffsets14)

        // Instabilidade autonômica semanal (CV > 8,0% na métrica ativa)
        let activeCV: Double? = rmssdWeeklyCV ?? sdnnWeeklyCV
        let isAutonomicInstabilityFlagged = (activeCV ?? 0.0) > autonomicInstabilityCVThresholdPercent

        // Detecção de saturação parassimpática na noite atual (se houver leitura noturna)
        let night = rawMetrics.nightRecovery
        let probableSaturation: Bool = {
            guard let night else { return false }
            let rhrBase = rhr60Stats.mean ?? night.nightLowest30mHRBpm ?? rawMetrics.restingHeartRateBpm
            guard let rhrNight = night.nightLowest30mHRBpm,
                  let rhrMean = rhr60Stats.mean else {
                return false
            }
            let zRHR = clamp((rhrMean - rhrNight) / max(rhr60Stats.stdDev ?? 2.0, 1.5), min: -2.5, max: 2.5)
            let zHRV: Double
            if let lnRMSSD = night.nightLnRMSSD, !night.rmssdHighAnomalyFlagged {
                let mix = rmssd7Valid ? (0.5 * lnRMSSD + 0.5 * (rmssd7Stats.mean ?? lnRMSSD)) : lnRMSSD
                zHRV = clamp((mix - rmssdBayes.meanLn) / max(rmssdBayes.stdLn, minPosteriorLogStdDev), min: -2.5, max: 2.5)
            } else if let lnSDNN = night.nightLnSDNN {
                let mix = sdnn7Valid ? (0.5 * lnSDNN + 0.5 * (sdnn7Stats.mean ?? lnSDNN)) : lnSDNN
                zHRV = clamp((mix - sdnnBayes.meanLn) / max(sdnnBayes.stdLn, minPosteriorLogStdDev), min: -2.5, max: 2.5)
            } else {
                return false
            }
            return detectParasympatheticSaturation(rhrBaselineBpm: rhrBase, zHRV: zHRV, zRHR: zRHR)
        }()

        let recoveryBaselines = RecoveryBaselineStats(
            sdnn60Mean: sdnn60Stats.mean,
            sdnn60StdDev: sdnn60Stats.stdDev,
            sdnn7Mean: sdnn7Stats.mean,
            sdnnValidDays: sdnn60Values.count,
            rmssd60Mean: rmssd60Stats.mean,
            rmssd60StdDev: rmssd60Stats.stdDev,
            rmssd7Mean: rmssd7Stats.mean,
            rmssdValidDays: rmssd60Values.count,
            rhr60Mean: rhr60Stats.mean,
            rhr60StdDev: rhr60Stats.stdDev,
            rhrValidDays: rhr60Values.count,
            sdnnPosteriorMeanLn: sdnnBayes.meanLn,
            sdnnPosteriorStdLn: sdnnBayes.stdLn,
            sdnnUsedBayesianShrinkage: sdnnBayes.usedShrinkage,
            sdnn7ValidCount: sdnn7Values.count,
            sdnn7Valid: sdnn7Valid,
            sdnnWeeklyCVPercent: sdnnWeeklyCV,
            sdnnSWCLowerMs: sdnnBayes.swcLowerMs,
            sdnnSWCUpperMs: sdnnBayes.swcUpperMs,
            rmssdPosteriorMeanLn: rmssdBayes.meanLn,
            rmssdPosteriorStdLn: rmssdBayes.stdLn,
            rmssdUsedBayesianShrinkage: rmssdBayes.usedShrinkage,
            rmssd7ValidCount: rmssd7Values.count,
            rmssd7Valid: rmssd7Valid,
            rmssdWeeklyCVPercent: rmssdWeeklyCV,
            rmssdSWCLowerMs: rmssdBayes.swcLowerMs,
            rmssdSWCUpperMs: rmssdBayes.swcUpperMs,
            isAutonomicInstabilityFlagged: isAutonomicInstabilityFlagged,
            probableParasympatheticSaturation: probableSaturation,
            respiratoryRate60Mean: resp60Stats.mean,
            respiratoryRate60StdDev: resp60Stats.stdDev,
            respiratoryRateValidDays: respValues.count,
            wristTemperature60Mean: temp60Stats.mean,
            wristTemperature60StdDev: temp60Stats.stdDev,
            wristTemperatureValidDays: tempValues.count,
            sleepDuration60Mean: sleep60Stats.mean,
            sleepDuration60StdDev: sleep60Stats.stdDev,
            sleepDurationValidDays: sleepValues.count,
            habitualWakeHourLocal: habitualWakeHour,
            medianBedtimeOffset14dMinutes: medianBedtime14,
            bedtime14dValidNights: bedtimeOffsets14.count
        )

        return BaselineReport(
            calibrationStatus: calibrationStatus,
            validHistoryDays: validDays,
            sleepMinutes: buildBaseline(config: sleepConfig, values: sleepValues, todayValue: todaySleep),
            hrvSdnnMs: buildBaseline(config: hrvConfig, values: hrvValues, todayValue: rawMetrics.hrvAverageMs),
            restingHeartRateBpm: buildBaseline(config: rhrConfig, values: rhrValues, todayValue: rawMetrics.restingHeartRateBpm),
            sleepHeartRateBpm: buildBaseline(config: sleepHRConfig, values: sleepHRValues, todayValue: rawMetrics.sleepHeartRateAvgBpm),
            respiratoryRate: buildBaseline(config: respConfig, values: respValues, todayValue: rawMetrics.respiratoryRateSummary.avg),
            wristTemperatureCelsius: buildBaseline(config: wristTempConfig, values: tempValues, todayValue: rawMetrics.wristTemperatureCelsius),
            dailyTrainingLoad: buildBaseline(config: loadConfig, values: loadValues, todayValue: todayDailyLoad),
            recoveryBaselines: recoveryBaselines,
            oxygenSaturationPercent: buildBaseline(config: spo2Config, values: spo2Values, todayValue: rawMetrics.oxygenSaturationPercent)
        )
    }

    /// VFC do Monitor de Saúde (iPhone e Watch, mesma função): valor, faixa e rótulo da MESMA métrica.
    /// RMSSD batimento-a-batimento só com ≥ 7 noites de RMSSD no baseline; senão SDNN diário do Apple Watch
    /// contra o baseline de SDNN diário. Nunca um valor RMSSD avaliado sobre faixa de SDNN.
    static func monitorHRV(rawMetrics: RawDayMetrics?, baselines: BaselineReport) -> (label: String, baseline: MetricBaseline) {
        let rec = baselines.recoveryBaselines
        if let rmssd = rawMetrics?.nightRecovery?.nightRMSSDMs, rmssd.isFinite,
           rec.rmssdValidDays >= 7,
           let mu = rec.rmssdPosteriorMeanLn, let sigma = rec.rmssdPosteriorStdLn {
            let lower = exp(mu - personalBandRobustSDs * sigma)
            let upper = exp(mu + personalBandRobustSDs * sigma)
            let baseline = MetricBaseline(
                id: "hrv_rmssd",
                metricName: "VFC (RMSSD)",
                unit: "ms",
                mean: exp(mu),
                median: exp(mu),
                standardDeviation: nil,
                lowerBound: lower,
                upperBound: upper,
                sampleDays: rec.rmssdValidDays,
                usedPopulationFallback: false,
                todayValue: rmssd,
                status: classify(value: rmssd, lower: lower, upper: upper, center: exp(mu), polarity: .higherIsBetter)
            )
            return ("VFC (RMSSD)", baseline)
        }
        return ("VFC (SDNN)", baselines.hrvSdnnMs)
    }

    private static func meanValue(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        return values.reduce(0.0, +) / Double(values.count)
    }

    private static func meanAndStdDev(_ values: [Double]) -> (mean: Double?, stdDev: Double?) {
        guard let mean = meanValue(values) else { return (nil, nil) }
        let variance = values.reduce(0.0) { partial, v in
            let diff = v - mean
            return partial + diff * diff
        } / Double(values.count)
        return (mean, sqrt(max(0.0, variance)))
    }

    private static func buildBaseline(
        config: MetricConfig,
        values: [Double],
        todayValue: Double?
    ) -> MetricBaseline {
        let count = values.count
        let meanVal: Double?
        let medianVal: Double?
        let sdVal: Double?

        if count > 0 {
            let sum = values.reduce(0, +)
            let mean = sum / Double(count)
            meanVal = mean

            let sorted = values.sorted()
            if count % 2 == 1 {
                medianVal = sorted[count / 2]
            } else {
                medianVal = (sorted[count / 2 - 1] + sorted[count / 2]) / 2.0
            }

            let variance = values.reduce(0.0) { partial, v in
                let d = v - mean
                return partial + d * d
            } / Double(count)
            sdVal = sqrt(variance)
        } else {
            meanVal = nil
            medianVal = nil
            sdVal = nil
        }

        let lower: Double
        let upper: Double
        let usedFallback: Bool
        if let band = config.referenceBand {
            lower = band.lowerBound
            upper = band.upperBound
            usedFallback = false
        } else if count >= 7, let median = medianVal, let sd = sdVal {
            let mad = NightRecoveryMetrics.median(values.map { abs($0 - median) }) ?? 0.0
            let robustSD = mad > 0 ? 1.4826 * mad : sd
            let spread = max(personalBandRobustSDs * robustSD, config.minSpread)
            lower = median - spread
            upper = median + spread
            usedFallback = false
        } else {
            lower = config.fallbackLower
            upper = config.fallbackUpper
            usedFallback = true
        }

        let referenceCenter = medianVal ?? ((lower + upper) / 2.0)
        let status = classify(
            value: todayValue,
            lower: lower,
            upper: upper,
            center: referenceCenter,
            polarity: config.polarity
        )

        return MetricBaseline(
            id: config.id,
            metricName: config.name,
            unit: config.unit,
            mean: meanVal,
            median: medianVal,
            standardDeviation: sdVal,
            lowerBound: lower,
            upperBound: upper,
            sampleDays: count,
            usedPopulationFallback: usedFallback,
            todayValue: todayValue,
            status: status
        )
    }

    private static func classify(
        value: Double?,
        lower: Double,
        upper: Double,
        center: Double,
        polarity: Polarity
    ) -> MetricStatus {
        guard let value else { return .insufficientData }
        if value < lower {
            return .low
        }
        if value > upper {
            return .high
        }
        switch polarity {
        case .higherIsBetter:
            return value >= center ? .optimal : .normal
        case .lowerIsBetter:
            return value <= center ? .optimal : .normal
        case .neutralRange:
            return .normal
        }
    }

    private static func clamp(_ value: Double, min minVal: Double, max maxVal: Double) -> Double {
        guard value.isFinite else { return minVal }
        return Swift.min(maxVal, Swift.max(minVal, value))
    }
}
