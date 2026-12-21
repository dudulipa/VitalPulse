import Foundation
import XCTest
@testable import VitalPulse

/// Suíte rigorosa de validação fisiológica e numérica dos Motores v3 (Camadas 1–5):
/// 1. Lipponen & Tarvainen (2019) no RMSSDEngine (ectópico, omitido, extra, anomalia > 25%, isolamento RMSSD vs SDNN)
/// 2. Cold-Start Bayesiano Lifelines (homem 32 anos, prior 36.9 ms -> Dia 7 ~51 ms, Dia 14 ~55 ms, Dia 30+ 60d puro)
/// 3. Saturação Parassimpática (atleta FCR 46 bpm com queda simultânea de HRV e FCR não penaliza M_ANS)
/// 4. 3 Cenários Canônicos de 24h do Stock-and-Flow (Dia saudável, Stress+Álcool noturno, Dia moderado + Sesta 30 min)
/// 5. TRIMP bloco a bloco vs. média constante (~13–17% maior) + componente neuromuscular de Musculação
/// 6. Stress aHR + decaimento EPOC pós-treino (sem falso pico máximo) + caminhada vs. parado
/// 7. Sleep Score 5 pilares: Recovery Index (mínimo FC 1h vs. 6h antes de acordar), eficiência sem inBed e regularidade
/// 8. Radar de Sobrecarga 2x2: 1 métrica x 3 noites NÃO dispara; 2 métricas x 1 noite NÃO dispara; 2+ x 2+ DISPARA (não diagnóstico)
/// 9. Retrocompatibilidade JSON com HooperCheckIn e contexto IA explicável
final class BiometricEnginesV3Tests: XCTestCase {
    private var calendar: Calendar!
    private var fixedDay: Date!

    override func setUp() {
        super.setUp()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        self.calendar = cal
        self.fixedDay = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 0, minute: 0, second: 0))!
    }

    // MARK: - Helpers

    private func beatsFromRRMs(_ rrIntervalsMs: [Double]) -> [(timeSinceStart: TimeInterval, precededByGap: Bool)] {
        var t: TimeInterval = 0.0
        var beats: [(timeSinceStart: TimeInterval, precededByGap: Bool)] = [(0.0, false)]
        for rr in rrIntervalsMs {
            t += rr / 1000.0
            beats.append((t, false))
        }
        return beats
    }

    private func makeHistory(
        days: Int,
        sdnnMs: Double? = 60.0,
        sdnnSpread: Double = 4.0,
        rmssdMs: Double? = nil,
        rmssdSpread: Double = 3.0,
        rhrNight: Double = 55.0,
        rhrSpread: Double = 2.0,
        resp: Double = 14.0,
        respSpread: Double = 0.4,
        temp: Double = 36.40,
        tempSpread: Double = 0.08,
        dailyLoad: Double = 40.0,
        bedtimeOffsetMinutes: Double? = -45.0,
        wakeHourLocal: Double? = 7.0
    ) -> [DailyBaselineSample] {
        stride(from: days, through: 1, by: -1).map { offset in
            let d = calendar.date(byAdding: .day, value: -offset, to: fixedDay)!
            let wave = Double((offset % 3) - 1) // -1, 0, +1
            let daySDNN = sdnnMs.map { max(12.0, $0 + wave * sdnnSpread) }
            let dayRMSSD = rmssdMs.map { max(12.0, $0 + wave * rmssdSpread) }
            let dayRHR = max(38.0, rhrNight + wave * rhrSpread)
            let dayResp = max(8.0, resp + wave * respSpread)
            let dayTemp = temp + wave * tempSpread

            return DailyBaselineSample(
                dayKey: DayKey.string(for: d, calendar: calendar),
                date: d,
                totalSleepMinutes: 480,
                remMinutes: 100,
                deepMinutes: 80,
                restingHeartRateBpm: dayRHR + 2.0,
                sleepHeartRateAvgBpm: dayRHR + 1.0,
                hrvSdnAvgMs: daySDNN,
                respiratoryRateAvg: dayResp,
                wristTemperatureCelsius: dayTemp,
                activeEnergyKcal: 480.0,
                dailyTrainingLoad: dailyLoad,
                bodyBatteryLeft: 40,
                nightLnSDNN: daySDNN.map { log($0) },
                nightLnRMSSD: dayRMSSD.map { log($0) },
                nightLowest30mHRBpm: dayRHR,
                sleepEfficiency: 0.94,
                batteryEndOfDay: 40,
                bedtimeOffsetMinutes: bedtimeOffsetMinutes,
                wakeHourLocal: wakeHourLocal
            )
        }
    }

    private func makeDayBlocks(
        builder: (Int, Date, Date) -> (hr: Double?, steps: Int, isSleep: Bool, isWorkout: Bool, stage: SleepBlockStage?)
    ) -> [FiveMinuteActivityBlock] {
        (0..<288).map { idx in
            let start = fixedDay.addingTimeInterval(Double(idx) * 300.0)
            let end = start.addingTimeInterval(300.0)
            let spec = builder(idx, start, end)
            return FiveMinuteActivityBlock(
                index: idx,
                startDate: start,
                endDate: end,
                avgHeartRateBpm: spec.hr,
                steps: spec.steps,
                isSleep: spec.isSleep,
                isWorkout: spec.isWorkout,
                sleepStage: spec.stage
            )
        }
    }

    // MARK: - 1. Lipponen & Tarvainen (2019) no RMSSDEngine

    func test1LipponenTarvainenDetectsAndCorrectsEctopicMissedExtraAndHighAnomaly() throws {
        // Série sinusal limpa (80 batimentos com oscilação respiratória suave em torno de 800 ms)
        var cleanRR: [Double] = []
        for i in 0..<80 {
            let rr = 800.0 + 18.0 * sin(Double(i) * 0.7)
            cleanRR.append(rr)
        }
        let cleanResult = RMSSDEngine.analyze(beats: beatsFromRRMs(cleanRR))
        let cleanRMSSD = try XCTUnwrap(cleanResult.rmssdMs)
        XCTAssertFalse(cleanResult.isHighAnomalyFlagged)
        XCTAssertEqual(cleanResult.artifactRatio, 0.0, accuracy: 0.01)
        XCTAssertEqual(cleanResult.lnRMSSD ?? -1, log(cleanRMSSD), accuracy: 0.0001)

        // 1A. Batimento ectópico (curto-longo: 560 ms seguido de pausa compensatória 1040 ms)
        var ectopicRR = cleanRR
        ectopicRR[40] = 560.0
        ectopicRR[41] = 1040.0
        let ectopicResult = RMSSDEngine.analyze(beats: beatsFromRRMs(ectopicRR))
        let ectopicRMSSD = try XCTUnwrap(ectopicResult.rmssdMs)
        XCTAssertGreaterThanOrEqual(ectopicResult.ectopicCount, 1, "Subespaço S1 deve detectar o batimento ectópico")
        XCTAssertLessThan(abs(ectopicRMSSD - cleanRMSSD), 5.0, "Correção por interpolação deve manter RMSSD próximo à série limpa (limpo=\(cleanRMSSD), corrigido=\(ectopicRMSSD))")

        // 1B. Batimento omitido (missed beat: intervalo dobrado 1600 ms -> dividido em 2 metades de 800 ms)
        var missedRR = cleanRR
        missedRR[35] = 1600.0
        let missedResult = RMSSDEngine.analyze(beats: beatsFromRRMs(missedRR))
        let missedRMSSD = try XCTUnwrap(missedResult.rmssdMs)
        XCTAssertGreaterThanOrEqual(missedResult.missedBeatCount, 1, "Subespaço S2 deve detectar batimento omitido")
        XCTAssertGreaterThan(missedResult.validIntervalCount, cleanResult.validIntervalCount, "Divisão do batimento omitido deve restaurar o intervalo faltante")
        XCTAssertLessThan(abs(missedRMSSD - cleanRMSSD), 5.0)

        // 1C. Batimento extra (dois intervalos curtos somando ~800 ms: 380 ms + 420 ms -> fundidos em 800 ms)
        var extraRR = cleanRR
        extraRR[30] = 380.0
        extraRR.insert(420.0, at: 31)
        let extraResult = RMSSDEngine.analyze(beats: beatsFromRRMs(extraRR))
        let extraRMSSD = try XCTUnwrap(extraResult.rmssdMs)
        XCTAssertGreaterThanOrEqual(extraResult.extraBeatCount, 1, "Subespaço S2 deve detectar batimento extra")
        XCTAssertEqual(extraResult.validIntervalCount, cleanResult.validIntervalCount, "Fusão RR(j)+RR(j+1) deve restaurar a contagem original")
        XCTAssertLessThan(abs(extraRMSSD - cleanRMSSD), 5.0)

        // 1D. Regra de qualidade/arritmia: artifactRatio > 0.25 bloqueia uso e sinaliza isHighAnomalyFlagged
        var chaoticRR: [Double] = []
        for i in 0..<80 {
            if i % 3 == 0 {
                chaoticRR.append(480.0)
            } else if i % 3 == 1 {
                chaoticRR.append(1220.0)
            } else {
                chaoticRR.append(800.0)
            }
        }
        let chaoticResult = RMSSDEngine.analyze(beats: beatsFromRRMs(chaoticRR))
        XCTAssertGreaterThan(chaoticResult.artifactRatio, 0.25)
        XCTAssertNil(chaoticResult.rmssdMs, "artifactRatio > 0.25 deve retornar rmssdMs == nil")
        XCTAssertNil(chaoticResult.lnRMSSD)
        XCTAssertTrue(chaoticResult.isHighAnomalyFlagged, "artifactRatio > 0.25 deve sinalizar isHighAnomalyFlagged = true")
    }

    // MARK: - 2. Cold-Start Bayesiano Lifelines (Homem 32 anos, prior 36.9 ms, real 62.0 ms)

    func test2BayesianColdStartLifelinesConvergesAtDay7Day14AndPure60dAtDay30() throws {
        // Prior demográfico Lifelines exato para homem de 32 anos: 36.9 ms
        let prior32M = BaselineEngine.lifelinesRMSSDPriorMs(ageYears: 32, biologicalSex: .male)
        XCTAssertEqual(prior32M, 36.9, accuracy: 0.01)

        // Lookup feminino 20-24 e fallback neutro sem idade
        XCTAssertEqual(BaselineEngine.lifelinesRMSSDPriorMs(ageYears: 22, biologicalSex: .female), 52.1, accuracy: 0.01)
        XCTAssertEqual(BaselineEngine.lifelinesRMSSDPriorMs(ageYears: nil, biologicalSex: .unspecified), 36.0, accuracy: 0.01)

        let profile32M = BiometricProfile(biologicalSex: .male, ageYears: 32, maxHeartRateBpm: 188)

        func runBaseline(validDays: Int) -> RecoveryBaselineStats {
            let history = makeHistory(days: validDays, sdnnMs: 45.0, sdnnSpread: 0.0, rmssdMs: 62.0, rmssdSpread: 0.0, rhrNight: 55.0)
            let raw = RawDayMetrics(
                date: fixedDay,
                steps: 7000,
                activeEnergyKcal: 450,
                basalEnergyKcal: 1700,
                restingHeartRateBpm: 55,
                heartRateSummary: .empty,
                heartRateSamples: [],
                sleepHeartRateAvgBpm: 53,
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
                fetchedAt: fixedDay,
                biometricProfile: profile32M
            )
            return BaselineEngine.compute(rawMetrics: raw, todayDailyLoad: 30, history: history, calendar: calendar).recoveryBaselines
        }

        // Dia 7 (n = 7, k = 4 -> w = 7/11 ≈ 63.6%): exp(mu_post) ≈ 51.3 ms
        let day7 = runBaseline(validDays: 7)
        let day7Ms = exp(try XCTUnwrap(day7.rmssdPosteriorMeanLn))
        XCTAssertTrue(day7.rmssdUsedBayesianShrinkage)
        XCTAssertTrue(day7.rmssd7Valid)
        XCTAssertEqual(day7Ms, 51.3, accuracy: 1.0, "Dia 7 deve convergir próximo a ~51 ms (obtido: \(day7Ms))")

        // Dia 14 (n = 14, k = 4 -> w = 14/18 ≈ 77.8%): exp(mu_post) ≈ 55.2 ms
        let day14 = runBaseline(validDays: 14)
        let day14Ms = exp(try XCTUnwrap(day14.rmssdPosteriorMeanLn))
        XCTAssertTrue(day14.rmssdUsedBayesianShrinkage)
        XCTAssertEqual(day14Ms, 55.2, accuracy: 1.0, "Dia 14 deve convergir próximo a ~55 ms (obtido: \(day14Ms))")

        // Dia 30+ (n = 30): janela móvel pura de 60 dias -> 62.0 ms exato
        let day30 = runBaseline(validDays: 30)
        let day30Ms = exp(try XCTUnwrap(day30.rmssdPosteriorMeanLn))
        XCTAssertFalse(day30.rmssdUsedBayesianShrinkage, "A partir de 30 noites deve transitar para janela móvel pura de 60d")
        XCTAssertEqual(day30Ms, 62.0, accuracy: 0.2)

        // Isolamento estrito SDNN vs RMSSD: média SDNN (~45 ms) não contamina RMSSD (~62 ms)
        let sdnn30Ms = exp(try XCTUnwrap(day30.sdnnPosteriorMeanLn))
        XCTAssertEqual(sdnn30Ms, 45.0, accuracy: 0.2)
    }

    // MARK: - 3. Saturação Parassimpática (Atleta FCR 46 bpm)

    func test3ParasympatheticSaturationNeutralizesNegativeHRVPenaltyInMANS() {
        // Atleta com FCR basal 46 bpm (<= 52): na noite atual VFC cai (zHRV = -1.2) JUNTO com FCR ainda mais baixa (zRHR = +1.0)
        let history = makeHistory(days: 35, sdnnMs: 80.0, sdnnSpread: 5.0, rmssdMs: 85.0, rmssdSpread: 5.0, rhrNight: 46.0, rhrSpread: 1.5)
        let night = NightRecoveryMetrics(
            nightLnSDNN: log(68.0),
            nightSDNNMedianMs: 68.0,
            nightLnRMSSD: log(65.0),     // Queda clara de RMSSD (zHRV < -0.5)
            nightRMSSDMs: 65.0,
            nightLowest30mHRBpm: 43.0,   // FCR caiu ainda mais abaixo de 46 bpm (zRHR > +0.5)
            hoursSlept: 8.0,
            sleepEfficiency: 0.95
        )
        let blocks = makeDayBlocks { idx, _, _ in
            if idx < 96 { return (44.0, 0, true, false, idx < 48 ? .deep : .rem) }
            return (56.0, 35, false, false, nil)
        }
        let raw = RawDayMetrics(
            date: fixedDay,
            steps: 6500,
            activeEnergyKcal: 400,
            basalEnergyKcal: 1700,
            restingHeartRateBpm: 46.0,
            heartRateSummary: .empty,
            heartRateSamples: [],
            sleepHeartRateAvgBpm: 44.0,
            hrvSamples: [],
            sleepSummary: RawSleepSummary(
                totalAsleepMinutes: 480, remMinutes: 110, coreMinutes: 270, deepMinutes: 100,
                unspecifiedMinutes: 0, awakeMinutes: 10, inBedMinutes: 490,
                bedtimeStart: fixedDay, wakeTimeEnd: fixedDay.addingTimeInterval(8 * 3600),
                selectedSourceDescription: "Apple Watch (prioritário)", rawSampleCount: 24
            ),
            respiratoryRateSummary: .empty,
            wristTemperatureCelsius: 36.4,
            wristTemperatureDate: nil,
            heartRateRecoveryBpm: nil,
            heartRateRecoveryDate: nil,
            workouts: [],
            recentWorkouts: [],
            metricErrors: [:],
            fetchedAt: fixedDay.addingTimeInterval(24 * 3600),
            fiveMinuteBlocks: blocks,
            nightRecovery: night,
            biometricProfile: BiometricProfile(biologicalSex: .male, ageYears: 28, maxHeartRateBpm: 192)
        )

        let summary = BiometricPipeline.compute(
            rawMetrics: raw,
            history: history,
            previousDayEndingBattery: 30,
            isMock: false,
            now: fixedDay.addingTimeInterval(24 * 3600),
            calendar: calendar
        )

        XCTAssertTrue(summary.bodyBattery.probableParasympatheticSaturation, "Deve detectar saturação parassimpática em atleta com FCR <= 52 bpm")
        XCTAssertLessThan(summary.bodyBattery.zHRV ?? 0, -0.5)
        XCTAssertGreaterThan(summary.bodyBattery.zRHR ?? 0, 0.5)
        // Sem penalização negativa de zHRV, M_ANS = 1.0 + 0 + 0.18 * zRHR > 1.0!
        XCTAssertGreaterThan(summary.bodyBattery.autonomicMultiplierMANS, 1.0, "Saturação parassimpática deve anular a penalização negativa de zHRV em M_ANS")

        // Verifica também o sinal direto da função pura: FC menor (zRHR > 0) aumenta M_ANS, FC maior (zRHR < 0) reduz M_ANS
        let mLowHR = BodyBatteryEngine.autonomicMultiplier(zHRV: 0.0, zRHR: 1.0, probableParasympatheticSaturation: false)
        let mHighHR = BodyBatteryEngine.autonomicMultiplier(zHRV: 0.0, zRHR: -1.0, probableParasympatheticSaturation: false)
        XCTAssertGreaterThan(mLowHR, 1.0)
        XCTAssertLessThan(mHighHR, 1.0)
    }

    // MARK: - 4. 3 Cenários Canônicos de 24h do Stock-and-Flow (BodyBatteryEngine)

    func test4Canonical24hStockAndFlowScenariosHealthyAlcoholAndNap() throws {
        let history = makeHistory(days: 40, sdnnMs: 60.0, sdnnSpread: 5.0, rmssdMs: 60.0, rmssdSpread: 5.0, rhrNight: 55.0, rhrSpread: 2.0, dailyLoad: 40.0)
        let profile = BiometricProfile(biologicalSex: .male, ageYears: 32, maxHeartRateBpm: 190)
        let endOfDay = fixedDay.addingTimeInterval(24 * 3600)

        // --- Cenário 4A: Dia Saudável ---
        // Parte 1 (Vigília 16h iniciando em 85 + corrida 45 min ~85 TRIMP): termina a noite baixo (~25–38)
        let runStart = fixedDay.addingTimeInterval(10 * 3600)
        let runEnd = runStart.addingTimeInterval(45 * 60)
        let runWorkout = RawWorkoutSummary(
            id: UUID(), activityTypeCode: 37, activityName: "Corrida",
            startDate: runStart, endDate: runEnd, durationSeconds: 45 * 60,
            activeEnergyKcal: 520, distanceMeters: 8200, avgHeartRateBpm: 155, maxHeartRateBpm: 174,
            hasGPSRoute: true, routePointCount: 100, routePoints: [], sourceName: "Watch"
        )
        // 16h acordado (blocos 84..<276 = 07:00 às 23:00), corrida 10:00–10:45 (blocos 120..<129 a 155 bpm -> ~85 TRIMP)
        let awakeOnlyBlocks: [FiveMinuteActivityBlock] = (84..<276).map { idx in
            let start = fixedDay.addingTimeInterval(Double(idx) * 300.0)
            let end = start.addingTimeInterval(300.0)
            if idx >= 120 && idx < 129 {
                return FiveMinuteActivityBlock(index: idx, startDate: start, endDate: end, avgHeartRateBpm: 155.0, steps: 720, isSleep: false, isWorkout: true)
            }
            return FiveMinuteActivityBlock(index: idx, startDate: start, endDate: end, avgHeartRateBpm: 72.0, steps: 50, isSleep: false, isWorkout: false)
        }
        let awakeRaw = RawDayMetrics(
            date: fixedDay, steps: 9500, activeEnergyKcal: 680, basalEnergyKcal: 1700,
            restingHeartRateBpm: 55, heartRateSummary: .empty, heartRateSamples: [],
            sleepHeartRateAvgBpm: 53, hrvSamples: [], sleepSummary: .empty,
            respiratoryRateSummary: .empty, wristTemperatureCelsius: 36.4, wristTemperatureDate: nil,
            heartRateRecoveryBpm: nil, heartRateRecoveryDate: nil,
            workouts: [runWorkout], recentWorkouts: [runWorkout], metricErrors: [:],
            fetchedAt: endOfDay, fiveMinuteBlocks: awakeOnlyBlocks,
            nightRecovery: NightRecoveryMetrics(nightLnSDNN: log(60), nightSDNNMedianMs: 60, nightLnRMSSD: log(60), nightRMSSDMs: 60, nightLowest30mHRBpm: 55, hoursSlept: 0, sleepEfficiency: 0),
            biometricProfile: profile
        )
        let awakeSummary = BiometricPipeline.compute(rawMetrics: awakeRaw, history: history, previousDayEndingBattery: 85, isMock: false, now: endOfDay, calendar: calendar)
        XCTAssertGreaterThanOrEqual(awakeSummary.bodyBattery.left, 22, "Dia saudável partindo de 85 com corrida 45 min deve terminar a noite em ~25–38 (obtido: \(awakeSummary.bodyBattery.left))")
        XCTAssertLessThanOrEqual(awakeSummary.bodyBattery.left, 40)

        // Parte 2 (8h de sono bom partindo de ~29 pts): recarrega forte (+55 a +70 pts, perto de 90–98)
        let sleepBlocks = (0..<96).map { idx -> FiveMinuteActivityBlock in
            let start = fixedDay.addingTimeInterval(Double(idx) * 300.0)
            let end = start.addingTimeInterval(300.0)
            return FiveMinuteActivityBlock(
                index: idx, startDate: start, endDate: end,
                avgHeartRateBpm: 51.0, steps: 0, isSleep: true, isWorkout: false,
                sleepStage: idx < 48 ? .deep : .rem
            )
        }
        let goodSleepNight = NightRecoveryMetrics(
            nightLnSDNN: log(64.0), nightSDNNMedianMs: 64.0,
            nightLnRMSSD: log(64.0), nightRMSSDMs: 64.0,
            nightLowest30mHRBpm: 53.0, hoursSlept: 8.0, sleepEfficiency: 0.95
        )
        let sleepRaw = RawDayMetrics(
            date: fixedDay, steps: 0, activeEnergyKcal: 50, basalEnergyKcal: 600,
            restingHeartRateBpm: 53, heartRateSummary: .empty, heartRateSamples: [],
            sleepHeartRateAvgBpm: 51, hrvSamples: [],
            sleepSummary: RawSleepSummary(
                totalAsleepMinutes: 480, remMinutes: 110, coreMinutes: 270, deepMinutes: 100,
                unspecifiedMinutes: 0, awakeMinutes: 10, inBedMinutes: 490,
                bedtimeStart: fixedDay, wakeTimeEnd: fixedDay.addingTimeInterval(8 * 3600),
                selectedSourceDescription: "Apple Watch (prioritário)", rawSampleCount: 24
            ),
            respiratoryRateSummary: .empty, wristTemperatureCelsius: 36.4, wristTemperatureDate: nil,
            heartRateRecoveryBpm: nil, heartRateRecoveryDate: nil,
            workouts: [], recentWorkouts: [], metricErrors: [:],
            fetchedAt: fixedDay.addingTimeInterval(8 * 3600), fiveMinuteBlocks: sleepBlocks,
            nightRecovery: goodSleepNight, biometricProfile: profile
        )
        let goodSleepSummary = BiometricPipeline.compute(rawMetrics: sleepRaw, history: history, previousDayEndingBattery: 29, isMock: false, now: endOfDay, calendar: calendar)
        XCTAssertGreaterThanOrEqual(goodSleepSummary.bodyBattery.sleepGain, 55, "8h de sono bom partindo de 29 deve recarregar +55 a +70 pts (obtido: +\(goodSleepSummary.bodyBattery.sleepGain))")
        XCTAssertLessThanOrEqual(goodSleepSummary.bodyBattery.sleepGain, 71)
        XCTAssertGreaterThanOrEqual(goodSleepSummary.bodyBattery.left, 88)
        XCTAssertLessThanOrEqual(goodSleepSummary.bodyBattery.left, 100)

        // --- Cenário 4B: Stress elevado + Álcool (sono 8h sob S >= 35 por 5 horas seguidas) ---
        let alcoholSleepBlocks = (0..<96).map { idx -> FiveMinuteActivityBlock in
            let start = fixedDay.addingTimeInterval(Double(idx) * 300.0)
            let end = start.addingTimeInterval(300.0)
            // Primeiras 5h (60 blocos): FC noturna elevada 76 bpm (+21 acima de RHR 55 -> S > 50 >= 35 -> recarga paralisada!)
            // Últimas 3h (36 blocos): FC ainda elevada 66 bpm (S ~ 31)
            let hr = idx < 60 ? 76.0 : 66.0
            return FiveMinuteActivityBlock(index: idx, startDate: start, endDate: end, avgHeartRateBpm: hr, steps: 0, isSleep: true, isWorkout: false)
        }
        let alcoholNight = NightRecoveryMetrics(
            nightLnSDNN: log(38.0), nightSDNNMedianMs: 38.0,
            nightLnRMSSD: log(36.0), nightRMSSDMs: 36.0,
            nightLowest30mHRBpm: 65.0, hoursSlept: 8.0, sleepEfficiency: 0.86
        )
        let alcoholRaw = RawDayMetrics(
            date: fixedDay, steps: 0, activeEnergyKcal: 50, basalEnergyKcal: 600,
            restingHeartRateBpm: 65, heartRateSummary: .empty, heartRateSamples: [],
            sleepHeartRateAvgBpm: 72, hrvSamples: [], sleepSummary: sleepRaw.sleepSummary,
            respiratoryRateSummary: .empty, wristTemperatureCelsius: 36.6, wristTemperatureDate: nil,
            heartRateRecoveryBpm: nil, heartRateRecoveryDate: nil,
            workouts: [], recentWorkouts: [], metricErrors: [:],
            fetchedAt: fixedDay.addingTimeInterval(8 * 3600), fiveMinuteBlocks: alcoholSleepBlocks,
            nightRecovery: alcoholNight, biometricProfile: profile
        )
        let alcoholSummary = BiometricPipeline.compute(rawMetrics: alcoholRaw, history: history, previousDayEndingBattery: 29, isMock: false, now: endOfDay, calendar: calendar)
        XCTAssertLessThan(alcoholSummary.bodyBattery.sleepGain, 20, "Sono sob álcool/stress elevado (S >= 35) deve comprimir severamente a recarga noturna (obtido: +\(alcoholSummary.bodyBattery.sleepGain))")
        XCTAssertLessThan(alcoholSummary.bodyBattery.sleepGain, goodSleepSummary.bodyBattery.sleepGain - 40)

        // --- Cenário 4C: Dia moderado + Sesta de 30 minutos (14:00–14:30) ---
        let napDayBlocks = makeDayBlocks { idx, _, _ in
            if idx < 84 { // Sono principal 00:00–07:00 (7h)
                return (52.0, 0, true, false, idx < 42 ? .deep : .core)
            }
            if idx >= 168 && idx < 174 { // Sesta diurna 14:00–14:30 (6 blocos = 30 min)
                return (54.0, 0, true, false, .nap)
            }
            return (68.0, 40, false, false, nil)
        }
        let napRaw = RawDayMetrics(
            date: fixedDay, steps: 6200, activeEnergyKcal: 380, basalEnergyKcal: 1700,
            restingHeartRateBpm: 54, heartRateSummary: .empty, heartRateSamples: [],
            sleepHeartRateAvgBpm: 52, hrvSamples: [],
            sleepSummary: RawSleepSummary(
                totalAsleepMinutes: 420, remMinutes: 90, coreMinutes: 250, deepMinutes: 80,
                unspecifiedMinutes: 0, awakeMinutes: 14, inBedMinutes: 434,
                bedtimeStart: fixedDay, wakeTimeEnd: fixedDay.addingTimeInterval(7 * 3600),
                selectedSourceDescription: "Apple Watch (prioritário)", rawSampleCount: 20
            ),
            respiratoryRateSummary: .empty, wristTemperatureCelsius: 36.4, wristTemperatureDate: nil,
            heartRateRecoveryBpm: nil, heartRateRecoveryDate: nil,
            workouts: [], recentWorkouts: [], metricErrors: [:],
            fetchedAt: endOfDay, fiveMinuteBlocks: napDayBlocks,
            nightRecovery: NightRecoveryMetrics(nightLnSDNN: log(60), nightSDNNMedianMs: 60, nightLnRMSSD: log(60), nightRMSSDMs: 60, nightLowest30mHRBpm: 54, hoursSlept: 7.0, sleepEfficiency: 0.94),
            biometricProfile: profile
        )
        let napSummary = BiometricPipeline.compute(rawMetrics: napRaw, history: history, previousDayEndingBattery: 25, isMock: false, allowAwakeMicroRecharge: false, now: endOfDay, calendar: calendar)
        XCTAssertGreaterThan(napSummary.bodyBattery.napGain, 0, "Sesta de 30 min deve produzir recarga suave (m_nap = 0.65)")
        XCTAssertLessThanOrEqual(napSummary.bodyBattery.napGain, 8, "Sesta de 30 min deve ter ganho moderado realista")
        // Nenhum bloco acordado (fora de sono/sesta) pode aumentar a bateria no modo padrão
        let awakePoints = napSummary.bodyBattery.timeline.filter { ($0.id >= 84 && $0.id < 168) || $0.id >= 174 }
        XCTAssertTrue(awakePoints.allSatisfy { $0.delta <= 0.0 }, "No modo padrão, nenhum bloco acordado pode recarregar sem sono/sesta")
    }

    // MARK: - 5. TRIMP Bloco a Bloco vs. Média + Modulador Neuromuscular de Musculação

    func test5BlockByBlockTRIMPBeatsAverageBy13To18PercentAndStrengthAddsNeuromuscularLoad() {
        let start = fixedDay.addingTimeInterval(8 * 3600)
        let end = start.addingTimeInterval(20 * 60)
        let workout = RawWorkoutSummary(
            id: UUID(), activityTypeCode: 37, activityName: "Corrida Intervalada",
            startDate: start, endDate: end, durationSeconds: 20 * 60,
            activeEnergyKcal: 260, distanceMeters: 4000, avgHeartRateBpm: 150.0, maxHeartRateBpm: 175.0,
            hasGPSRoute: true, routePointCount: 50, routePoints: [], sourceName: "Watch"
        )

        // 10 min a 175 bpm + 10 min a 125 bpm (média aritmética exata = 150 bpm)
        let intervalBlocks: [FiveMinuteActivityBlock] = [
            FiveMinuteActivityBlock(index: 0, startDate: start, endDate: start.addingTimeInterval(300), avgHeartRateBpm: 175, steps: 800, isSleep: false, isWorkout: true),
            FiveMinuteActivityBlock(index: 1, startDate: start.addingTimeInterval(300), endDate: start.addingTimeInterval(600), avgHeartRateBpm: 175, steps: 800, isSleep: false, isWorkout: true),
            FiveMinuteActivityBlock(index: 2, startDate: start.addingTimeInterval(600), endDate: start.addingTimeInterval(900), avgHeartRateBpm: 125, steps: 500, isSleep: false, isWorkout: true),
            FiveMinuteActivityBlock(index: 3, startDate: start.addingTimeInterval(900), endDate: start.addingTimeInterval(1200), avgHeartRateBpm: 125, steps: 500, isSleep: false, isWorkout: true)
        ]
        // 20 min constantes a 150 bpm
        let constantBlocks: [FiveMinuteActivityBlock] = (0..<4).map { idx in
            FiveMinuteActivityBlock(
                index: idx,
                startDate: start.addingTimeInterval(Double(idx) * 300),
                endDate: start.addingTimeInterval(Double(idx + 1) * 300),
                avgHeartRateBpm: 150, steps: 650, isSleep: false, isWorkout: true
            )
        }

        let intervalResult = FatigueEngine.computeWorkoutTRIMP(
            workout: workout, fiveMinuteBlocks: intervalBlocks,
            restingHeartRateBpm: 55.0, maxHeartRateBpm: 195, biologicalSex: .male
        )
        let constantResult = FatigueEngine.computeWorkoutTRIMP(
            workout: workout, fiveMinuteBlocks: constantBlocks,
            restingHeartRateBpm: 55.0, maxHeartRateBpm: 195, biologicalSex: .male
        )

        let ratioGainPercent = ((intervalResult.cardioTRIMP - constantResult.cardioTRIMP) / constantResult.cardioTRIMP) * 100.0
        XCTAssertGreaterThanOrEqual(ratioGainPercent, 12.0, "TRIMP intervalado bloco a bloco deve superar média constante em ~13–15% (obtido: +\(ratioGainPercent)%)")
        XCTAssertLessThanOrEqual(ratioGainPercent, 18.0)

        // Musculação (activityTypeCode 50) aplica componente neuromuscular adicional
        let strengthWorkout = RawWorkoutSummary(
            id: UUID(), activityTypeCode: 50, activityName: "Musculação",
            startDate: start, endDate: start.addingTimeInterval(50 * 60), durationSeconds: 50 * 60,
            activeEnergyKcal: 290, distanceMeters: nil, avgHeartRateBpm: 118.0, maxHeartRateBpm: 145.0,
            hasGPSRoute: false, routePointCount: 0, routePoints: [], sourceName: "Watch",
            sessionRPE: 8
        )
        let strengthTRIMP = FatigueEngine.computeWorkoutTRIMP(
            workout: strengthWorkout,
            restingHeartRateBpm: 55.0, maxHeartRateBpm: 190, biologicalSex: .male
        )
        XCTAssertGreaterThan(strengthTRIMP.neuromuscularLoad, 20.0, "Musculação de 50 min com sRPE 8 deve somar carga neuromuscular relevante")
        XCTAssertEqual(strengthTRIMP.totalLoad, strengthTRIMP.cardioTRIMP + strengthTRIMP.neuromuscularLoad, accuracy: 0.001)
    }

    // MARK: - 6. Stress aHR + EPOC Pós-Treino

    func test6StressEPOCPreventsPostWorkoutFalsePeakAndStepsLowerAerobicStress() throws {
        let history = makeHistory(days: 30, sdnnMs: 60.0, rhrNight: 55.0)
        let runStart = fixedDay.addingTimeInterval(8 * 3600)
        let runEnd = fixedDay.addingTimeInterval(9 * 3600)
        let intenseRun = RawWorkoutSummary(
            id: UUID(), activityTypeCode: 37, activityName: "Corrida",
            startDate: runStart, endDate: runEnd, durationSeconds: 3600,
            activeEnergyKcal: 650, distanceMeters: 10500, avgHeartRateBpm: 165.0, maxHeartRateBpm: 184.0,
            hasGPSRoute: true, routePointCount: 100, routePoints: [], sourceName: "Watch"
        )

        // Blocos 96..<108 (08:00–09:00): treino intenso
        // Blocos 108, 109, 110 (09:00–09:15): 15 min pós-treino com FC caindo (82 -> 76 -> 70 bpm)
        // Bloco 130 (10:50): caminhada com 500 passos a 92 bpm
        // Bloco 140 (11:40): parado (5 passos) com EXATAMENTE a mesma FC 92 bpm
        let blocks = makeDayBlocks { idx, _, _ in
            if idx >= 96 && idx < 108 {
                return (165.0, 750, false, true, nil)
            }
            if idx == 108 { return (82.0, 20, false, false, nil) } // +2.5 min pós-treino
            if idx == 109 { return (76.0, 15, false, false, nil) } // +7.5 min pós-treino
            if idx == 110 { return (70.0, 10, false, false, nil) } // +12.5 min pós-treino
            if idx == 130 { return (92.0, 500, false, false, nil) } // Caminhada 92 bpm
            if idx == 140 { return (92.0, 5, false, false, nil) }   // Parado 92 bpm
            return (62.0, 20, false, false, nil)
        }

        let raw = RawDayMetrics(
            date: fixedDay, steps: 9000, activeEnergyKcal: 700, basalEnergyKcal: 1700,
            restingHeartRateBpm: 55.0, heartRateSummary: .empty, heartRateSamples: [],
            sleepHeartRateAvgBpm: 53.0, hrvSamples: [], sleepSummary: .empty,
            respiratoryRateSummary: .empty, wristTemperatureCelsius: nil, wristTemperatureDate: nil,
            heartRateRecoveryBpm: nil, heartRateRecoveryDate: nil,
            workouts: [intenseRun], recentWorkouts: [intenseRun], metricErrors: [:],
            fetchedAt: fixedDay.addingTimeInterval(24 * 3600), fiveMinuteBlocks: blocks,
            nightRecovery: nil,
            biometricProfile: BiometricProfile(biologicalSex: .male, ageYears: 30, maxHeartRateBpm: 190)
        )

        let baselines = BaselineEngine.compute(rawMetrics: raw, todayDailyLoad: 90, history: history, calendar: calendar)
        let stress = StressEngine.compute(rawMetrics: raw, baselines: baselines, now: fixedDay.addingTimeInterval(24 * 3600), calendar: calendar)

        // Pós-treino 0–15 min tem EPOC ativo e NÃO gera falso pico de stress máximo (> 60)
        let post1 = try XCTUnwrap(stress.fiveMinuteBlocks.first(where: { $0.id == 108 }))
        let post2 = try XCTUnwrap(stress.fiveMinuteBlocks.first(where: { $0.id == 109 }))
        let post3 = try XCTUnwrap(stress.fiveMinuteBlocks.first(where: { $0.id == 110 }))
        XCTAssertGreaterThan(post1.epocBufferBpm, 10.0)
        XCTAssertLessThan(try XCTUnwrap(post1.value), 55.0, "EPOC pós-treino deve impedir falso pico de stress máximo")
        XCTAssertLessThan(try XCTUnwrap(post3.value), 40.0)
        XCTAssertGreaterThan(post1.epocBufferBpm, post2.epocBufferBpm)
        XCTAssertGreaterThan(post2.epocBufferBpm, post3.epocBufferBpm)

        // Caminhada com 500 passos a 92 bpm gera MUITO menos stress que 92 bpm parado (5 passos)
        let walkBlock = try XCTUnwrap(stress.fiveMinuteBlocks.first(where: { $0.id == 130 }))
        let seatedBlock = try XCTUnwrap(stress.fiveMinuteBlocks.first(where: { $0.id == 140 }))
        XCTAssertLessThan(try XCTUnwrap(walkBlock.value) + 30.0, try XCTUnwrap(seatedBlock.value), "Caminhada com passos deve descontar HR metabólica via aHR")
    }

    // MARK: - 7. Sleep Score 5 Pilares (Recovery Index, Eficiência sem inBed e Regularidade)

    func test7SleepScoreRecoveryIndexEarlyVsLateMinHRAndInBedIsolation() throws {
        let history = makeHistory(days: 14, bedtimeOffsetMinutes: 0.0) // Mediana 00:00
        let sleepStart = fixedDay!
        let sleepEnd = fixedDay.addingTimeInterval(8 * 3600) // 00:00 -> 08:00 (8h)

        func makeSleepRaw(minHRHourOffset: Double, inBedMinutes: Int) -> RawDayMetrics {
            // Amostras de FC a cada 15 min durante as 8h de sono, com vale claro no horário escolhido
            let samples: [TimedMetricSample] = stride(from: 0.25, through: 7.75, by: 0.25).map { h in
                let dist = abs(h - minHRHourOffset)
                let bpm = dist < 0.3 ? 46.0 : (54.0 + min(6.0, dist * 0.5))
                return TimedMetricSample(value: bpm, date: sleepStart.addingTimeInterval(h * 3600), sourceName: "Watch")
            }
            let sleepSummary = RawSleepSummary(
                totalAsleepMinutes: 460, remMinutes: 100, coreMinutes: 280, deepMinutes: 80,
                unspecifiedMinutes: 0, awakeMinutes: 20, inBedMinutes: inBedMinutes,
                bedtimeStart: sleepStart, wakeTimeEnd: sleepEnd,
                selectedSourceDescription: "Apple Watch (prioritário)", rawSampleCount: 24
            )
            return RawDayMetrics(
                date: fixedDay, steps: 6000, activeEnergyKcal: 400, basalEnergyKcal: 1700,
                restingHeartRateBpm: 52, heartRateSummary: .empty, heartRateSamples: samples,
                sleepHeartRateAvgBpm: 52, hrvSamples: [], sleepSummary: sleepSummary,
                respiratoryRateSummary: .empty, wristTemperatureCelsius: 36.4, wristTemperatureDate: nil,
                heartRateRecoveryBpm: nil, heartRateRecoveryDate: nil,
                workouts: [], recentWorkouts: [], metricErrors: [:], fetchedAt: sleepEnd
            )
        }

        // Mínimo da FC às 01:45 (restam ~6h15m dormindo) vs às 07:00 (resta apenas ~1h dormindo)
        let earlyMinRaw = makeSleepRaw(minHRHourOffset: 1.75, inBedMinutes: 480)
        let lateMinRaw = makeSleepRaw(minHRHourOffset: 7.0, inBedMinutes: 480)
        // Mesmo sono com inBed severamente inflado pelo iPhone (+180 min mexendo no celular)
        let inflatedInBedRaw = makeSleepRaw(minHRHourOffset: 1.75, inBedMinutes: 660)

        let baselines = BaselineEngine.compute(rawMetrics: earlyMinRaw, todayDailyLoad: 30, history: history, calendar: calendar)
        let earlyScore = SleepScoreEngine.compute(rawMetrics: earlyMinRaw, baselines: baselines, targetSleepMinutes: 480, history: history, calendar: calendar)
        let lateScore = SleepScoreEngine.compute(rawMetrics: lateMinRaw, baselines: baselines, targetSleepMinutes: 480, history: history, calendar: calendar)
        let inflatedScore = SleepScoreEngine.compute(rawMetrics: inflatedInBedRaw, baselines: baselines, targetSleepMinutes: 480, history: history, calendar: calendar)

        XCTAssertGreaterThanOrEqual(try XCTUnwrap(earlyScore.recoveryScore), 95, "Mínimo da FC >= 6h antes de acordar deve obter nota máxima no Recovery Index")
        XCTAssertLessThanOrEqual(try XCTUnwrap(lateScore.recoveryScore), 30, "Mínimo da FC 1h antes de acordar deve reduzir fortemente o Recovery Index")
        XCTAssertGreaterThan(try XCTUnwrap(earlyScore.score), try XCTUnwrap(lateScore.score) + 12, "Sleep Score total deve ser significativamente menor quando mínimo de FC ocorre 1h antes de acordar")

        // inBed inflado NÃO pode alterar eficiência nem Sleep Score!
        XCTAssertEqual(earlyScore.efficiencyScore, inflatedScore.efficiencyScore)
        XCTAssertEqual(earlyScore.score, inflatedScore.score)
        XCTAssertEqual(earlyScore.regularityScore, 100, "Deitar exatamente na mediana de 14 dias deve gerar Regularidade 100")
    }

    // MARK: - 8. Radar de Sobrecarga Fisiológica Anti-Falso-Alarme (>= 2 marcadores x >= 2 noites)

    func test8PhysiologicalRadarAntiFalseAlarmTwoByTwoRuleAndNonDiagnosticCopy() {
        // Base estável de 30 dias: RHR=54±1.5, HRV=65±3, Temp=36.40±0.08, Resp=14.0±0.4
        let stableHistory = makeHistory(
            days: 30, sdnnMs: 65.0, sdnnSpread: 3.0, rmssdMs: 65.0, rmssdSpread: 3.0,
            rhrNight: 54.0, rhrSpread: 1.5, resp: 14.0, respSpread: 0.4, temp: 36.40, tempSpread: 0.08
        )

        func makeNightRaw(rhr: Double, hrv: Double, temp: Double, resp: Double) -> RawDayMetrics {
            RawDayMetrics(
                date: fixedDay, steps: 5000, activeEnergyKcal: 350, basalEnergyKcal: 1700,
                restingHeartRateBpm: rhr, heartRateSummary: .empty, heartRateSamples: [],
                sleepHeartRateAvgBpm: rhr,
                hrvSamples: [TimedMetricSample(value: hrv, date: fixedDay.addingTimeInterval(4 * 3600), sourceName: "Watch")],
                sleepSummary: .empty,
                respiratoryRateSummary: MetricRangeSummary(avg: resp, min: resp - 0.5, max: resp + 0.5, sampleCount: 20),
                wristTemperatureCelsius: temp, wristTemperatureDate: fixedDay,
                heartRateRecoveryBpm: nil, heartRateRecoveryDate: nil,
                workouts: [], recentWorkouts: [], metricErrors: [:], fetchedAt: fixedDay,
                nightRecovery: NightRecoveryMetrics(
                    nightLnSDNN: log(hrv), nightSDNNMedianMs: hrv,
                    nightLnRMSSD: log(hrv), nightRMSSDMs: hrv,
                    nightLowest30mHRBpm: rhr, hoursSlept: 7.5, sleepEfficiency: 0.90
                )
            )
        }

        // Caso 8A: 1 única métrica alterada (apenas FCR alta) por 3 noites seguidas -> NÃO dispara!
        var oneMetric3NightsHistory = stableHistory
        for i in (oneMetric3NightsHistory.count - 2)..<oneMetric3NightsHistory.count {
            let old = oneMetric3NightsHistory[i]
            oneMetric3NightsHistory[i] = DailyBaselineSample(
                dayKey: old.dayKey, date: old.date, totalSleepMinutes: old.totalSleepMinutes,
                remMinutes: old.remMinutes, deepMinutes: old.deepMinutes,
                restingHeartRateBpm: 63.0, sleepHeartRateAvgBpm: 63.0,
                hrvSdnAvgMs: 65.0, respiratoryRateAvg: 14.0, wristTemperatureCelsius: 36.40,
                activeEnergyKcal: old.activeEnergyKcal, dailyTrainingLoad: old.dailyTrainingLoad,
                nightLnSDNN: log(65.0), nightLnRMSSD: log(65.0), nightLowest30mHRBpm: 63.0
            )
        }
        let oneMetricToday = makeNightRaw(rhr: 63.0, hrv: 65.0, temp: 36.40, resp: 14.0)
        let baseA = BaselineEngine.compute(rawMetrics: oneMetricToday, todayDailyLoad: 30, history: oneMetric3NightsHistory, calendar: calendar)
        let radarA = PhysiologicalRadarEngine.evaluate(rawMetrics: oneMetricToday, baselines: baseA, history: oneMetric3NightsHistory, calendar: calendar)
        XCTAssertEqual(radarA.status, .stable, "1 métrica alterada por 3 noites NÃO pode disparar o Radar 2x2")

        // Caso 8B: 2 métricas alteradas (FCR + Temp) por APENAS 1 noite (hoje) -> NÃO dispara!
        let twoMetrics1NightToday = makeNightRaw(rhr: 63.0, hrv: 65.0, temp: 37.05, resp: 14.0)
        let baseB = BaselineEngine.compute(rawMetrics: twoMetrics1NightToday, todayDailyLoad: 30, history: stableHistory, calendar: calendar)
        let radarB = PhysiologicalRadarEngine.evaluate(rawMetrics: twoMetrics1NightToday, baselines: baseB, history: stableHistory, calendar: calendar)
        XCTAssertEqual(radarB.status, .stable, "2 métricas alteradas por apenas 1 noite NÃO pode disparar o Radar 2x2")

        // Caso 8C: 2+ métricas alteradas (FCR + Temp + VFC) por 2+ noites consecutivas -> DISPARA!
        var twoMetrics2NightsHistory = stableHistory
        let lastIdx = twoMetrics2NightsHistory.count - 1
        let prev = twoMetrics2NightsHistory[lastIdx]
        twoMetrics2NightsHistory[lastIdx] = DailyBaselineSample(
            dayKey: prev.dayKey, date: prev.date, totalSleepMinutes: prev.totalSleepMinutes,
            remMinutes: prev.remMinutes, deepMinutes: prev.deepMinutes,
            restingHeartRateBpm: 64.0, sleepHeartRateAvgBpm: 64.0,
            hrvSdnAvgMs: 42.0, respiratoryRateAvg: 14.0, wristTemperatureCelsius: 37.05,
            activeEnergyKcal: prev.activeEnergyKcal, dailyTrainingLoad: prev.dailyTrainingLoad,
            nightLnSDNN: log(42.0), nightLnRMSSD: log(42.0), nightLowest30mHRBpm: 64.0
        )
        let twoMetricsToday = makeNightRaw(rhr: 64.0, hrv: 42.0, temp: 37.10, resp: 14.0)
        let baseC = BaselineEngine.compute(rawMetrics: twoMetricsToday, todayDailyLoad: 30, history: twoMetrics2NightsHistory, calendar: calendar)
        let radarC = PhysiologicalRadarEngine.evaluate(rawMetrics: twoMetricsToday, baselines: baseC, history: twoMetrics2NightsHistory, calendar: calendar)

        guard case .elevatedLoad(let markers, let consecutiveNights) = radarC.status else {
            XCTFail("2+ marcadores por 2+ noites consecutivas DEVEM disparar .elevatedLoad")
            return
        }
        XCTAssertGreaterThanOrEqual(markers.count, 2)
        XCTAssertGreaterThanOrEqual(consecutiveNights, 2)
        let msg = radarC.message ?? ""
        XCTAssertFalse(msg.isEmpty)
        XCTAssertFalse(msg.lowercased().contains("doente"), "Copy jamais pode diagnosticar doença")
        XCTAssertFalse(msg.lowercased().contains("infecção"), "Copy jamais pode diagnosticar infecção")
    }

    // MARK: - 9. HooperCheckIn Retrocompatível & Contexto IA v3

    func test9HooperCheckInBackwardCompatibilityAndAIContextV3() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VitalPulseHooperV3-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = JournalStore(baseURL: tempDir)
        let dayKey = DayKey.string(for: fixedDay, calendar: calendar)
        store.updateHooperCheckIn(HooperCheckIn(fatigue: 3, stress: 4, soreness: 2, sleepQuality: 3), for: dayKey)

        let exported = try store.exportJSONData()
        let store2 = JournalStore(baseURL: tempDir.appendingPathComponent("reimport", isDirectory: true))
        _ = try store2.importJSONData(exported, strategy: .replace)

        let entry = store2.entry(for: dayKey)
        XCTAssertEqual(entry.hooperCheckIn?.totalScore, 12)
        XCTAssertEqual(DailySummaryCache.currentSchemaVersion, 8)

        let history = makeHistory(days: 35, sdnnMs: 60, rmssdMs: 65, rhrNight: 55)
        let blocks = makeDayBlocks { idx, _, _ in
            if idx < 96 { return (52.0, 0, true, false, idx < 48 ? .deep : .rem) }
            return (68.0, 40, false, false, nil)
        }
        let raw = RawDayMetrics(
            date: fixedDay, steps: 7500, activeEnergyKcal: 450, basalEnergyKcal: 1700,
            restingHeartRateBpm: 54, heartRateSummary: .empty, heartRateSamples: [],
            sleepHeartRateAvgBpm: 52, hrvSamples: [],
            sleepSummary: RawSleepSummary(
                totalAsleepMinutes: 480, remMinutes: 100, coreMinutes: 280, deepMinutes: 100,
                unspecifiedMinutes: 0, awakeMinutes: 12, inBedMinutes: 492,
                bedtimeStart: fixedDay, wakeTimeEnd: fixedDay.addingTimeInterval(8 * 3600),
                selectedSourceDescription: "Apple Watch (prioritário)", rawSampleCount: 24
            ),
            respiratoryRateSummary: MetricRangeSummary(avg: 14.0, min: 13.0, max: 15.0, sampleCount: 20),
            wristTemperatureCelsius: 36.4, wristTemperatureDate: fixedDay,
            heartRateRecoveryBpm: nil, heartRateRecoveryDate: nil,
            workouts: [], recentWorkouts: [], metricErrors: [:],
            fetchedAt: fixedDay.addingTimeInterval(24 * 3600), fiveMinuteBlocks: blocks,
            nightRecovery: NightRecoveryMetrics(
                nightLnSDNN: log(60), nightSDNNMedianMs: 60,
                nightLnRMSSD: log(65), nightRMSSDMs: 65,
                nightLowest30mHRBpm: 52, hoursSlept: 8.0, sleepEfficiency: 0.96,
                minSleepHRTime: fixedDay.addingTimeInterval(2 * 3600), minSleepHRBpm: 49.0
            ),
            biometricProfile: BiometricProfile(biologicalSex: .male, ageYears: 32, maxHeartRateBpm: 188)
        )
        let summary = BiometricPipeline.compute(rawMetrics: raw, history: history, previousDayEndingBattery: 30, isMock: false, now: fixedDay.addingTimeInterval(24 * 3600), calendar: calendar)
        let context = HealthContextBuilder.build(
            summary: summary, last7Days: Array(history.suffix(7)),
            goals: .default, journalEntry: entry,
            referenceDate: fixedDay, calendar: calendar
        )

        XCTAssertTrue(context.contains("Índice de Hooper 12/28"))
        XCTAssertTrue(context.contains("Recovery Index"))
        XCTAssertTrue(context.contains("RADAR FISIOLÓGICO"))
        XCTAssertTrue(context.contains("principais fatores:"))
        XCTAssertTrue(context.contains("confiança do sinal:"))
    }
}

// MARK: - Revisão do Stress (16/12)

extension BiometricEnginesV3Tests {

    private func makeStressReviewRaw(
        blocks: [FiveMinuteActivityBlock],
        workouts: [RawWorkoutSummary] = [],
        restingHR: Double = 57.0
    ) -> RawDayMetrics {
        RawDayMetrics(
            date: fixedDay, steps: 8000, activeEnergyKcal: 500, basalEnergyKcal: 1700,
            restingHeartRateBpm: restingHR, heartRateSummary: .empty, heartRateSamples: [],
            sleepHeartRateAvgBpm: 53.0, hrvSamples: [], sleepSummary: .empty,
            respiratoryRateSummary: .empty, wristTemperatureCelsius: nil, wristTemperatureDate: nil,
            heartRateRecoveryBpm: nil, heartRateRecoveryDate: nil,
            workouts: workouts, recentWorkouts: workouts, metricErrors: [:],
            fetchedAt: fixedDay.addingTimeInterval(24 * 3600), fiveMinuteBlocks: blocks,
            nightRecovery: nil,
            biometricProfile: BiometricProfile(biologicalSex: .male, ageYears: 30, maxHeartRateBpm: 190)
        )
    }

    private func stressBlock(_ id: Int, in stress: StressDayResult) throws -> FiveMinuteStressBlock {
        try XCTUnwrap(stress.fiveMinuteBlocks.first(where: { $0.id == id }))
    }

    /// Depois de um treino a FC fica acima do repouso por mais de 30 min. O desconto (EPOC) agora dura 2 h:
    /// 45 min depois ainda desconta, e com 2h05 já acabou.
    func testStressReviewEPOCStillDiscountsFortyFiveMinutesAfterWorkout() throws {
        let history = makeHistory(days: 30, sdnnMs: 60.0, rhrNight: 55.0)
        let run = RawWorkoutSummary(
            id: UUID(), activityTypeCode: 37, activityName: "Corrida",
            startDate: fixedDay.addingTimeInterval(8 * 3600), endDate: fixedDay.addingTimeInterval(9 * 3600),
            durationSeconds: 3600, activeEnergyKcal: 650, distanceMeters: 10500,
            avgHeartRateBpm: 165.0, maxHeartRateBpm: 184.0,
            hasGPSRoute: false, routePointCount: 0, routePoints: [], sourceName: "Watch"
        )
        // 117 = 09:45 (45 min após o treino), 133 = 11:05 (2h05 após), 200 = 16:40 (longe do treino)
        let blocks = makeDayBlocks { idx, _, _ in
            if idx >= 96 && idx < 108 { return (165.0, 750, false, true, nil) }
            if idx == 117 || idx == 133 || idx == 200 { return (85.0, 10, false, false, nil) }
            return (62.0, 10, false, false, nil)
        }
        let raw = makeStressReviewRaw(blocks: blocks, workouts: [run])
        let baselines = BaselineEngine.compute(rawMetrics: raw, todayDailyLoad: 90, history: history, calendar: calendar)
        let stress = StressEngine.compute(rawMetrics: raw, baselines: baselines, now: fixedDay.addingTimeInterval(24 * 3600), calendar: calendar)

        let after45 = try stressBlock(117, in: stress)
        let after125 = try stressBlock(133, in: stress)
        let farAway = try stressBlock(200, in: stress)
        XCTAssertGreaterThan(after45.epocBufferBpm, 3.0, "45 min após o treino o EPOC ainda deve descontar")
        XCTAssertEqual(after125.epocBufferBpm, 0.0, accuracy: 0.0001, "Depois de 2 h o EPOC acaba")
        XCTAssertLessThan(try XCTUnwrap(after45.value), try XCTUnwrap(farAway.value))
        XCTAssertEqual(try XCTUnwrap(after125.value), try XCTUnwrap(farAway.value), accuracy: 0.0001)
    }

    /// Logo depois de andar (ex.: escada), a FC ainda está alta num bloco com 0 passos.
    func testStressReviewStepsFromPreviousTenMinutesStillCount() throws {
        XCTAssertEqual(StressEngine.effectiveStepsWithCarryOver(current: 0, previous: 600, twoBack: nil), 300)
        XCTAssertEqual(StressEngine.effectiveStepsWithCarryOver(current: 0, previous: nil, twoBack: 600), 150)
        XCTAssertEqual(StressEngine.effectiveStepsWithCarryOver(current: 500, previous: 100, twoBack: 100), 500)
        XCTAssertEqual(StressEngine.effectiveStepsWithCarryOver(current: 7, previous: nil, twoBack: nil), 7)

        let history = makeHistory(days: 30, sdnnMs: 60.0, rhrNight: 55.0)
        // 150 = caminhada (600 passos); 151 = parado logo depois com FC ainda em 95
        // 220 = parado com a mesma FC 95, sem caminhada antes
        let blocks = makeDayBlocks { idx, _, _ in
            if idx == 150 { return (100.0, 600, false, false, nil) }
            if idx == 151 || idx == 220 { return (95.0, 0, false, false, nil) }
            return (62.0, 0, false, false, nil)
        }
        let raw = makeStressReviewRaw(blocks: blocks)
        let baselines = BaselineEngine.compute(rawMetrics: raw, todayDailyLoad: 40, history: history, calendar: calendar)
        let stress = StressEngine.compute(rawMetrics: raw, baselines: baselines, now: fixedDay.addingTimeInterval(24 * 3600), calendar: calendar)

        let rightAfterWalk = try XCTUnwrap(try stressBlock(151, in: stress).value)
        let noWalkBefore = try XCTUnwrap(try stressBlock(220, in: stress).value)
        XCTAssertLessThan(rightAfterWalk + 20.0, noWalkBefore, "Os passos dos 10 min anteriores devem descontar a FC")
    }

    /// Uma única medida de VFC agora mexe no máximo 10 pontos, e o efeito some aos 90 min.
    func testStressReviewHRVModulationIsCappedAndFades() {
        // VFC muito abaixo do normal (20 vs 60 ms) somaria ~17 pontos: agora para em 10
        XCTAssertEqual(StressEngine.hrvModulationDelta(sampleSdnnMs: 20, baselineSdnnMs: 60, secondsFromSample: 0), 10.0, accuracy: 0.0001)
        XCTAssertEqual(StressEngine.hrvModulationDelta(sampleSdnnMs: 140, baselineSdnnMs: 60, secondsFromSample: 0), -10.0, accuracy: 0.0001)
        // Metade da janela (45 min) = metade do efeito; 90 min = nada
        XCTAssertEqual(StressEngine.hrvModulationDelta(sampleSdnnMs: 20, baselineSdnnMs: 60, secondsFromSample: 45 * 60), 5.0, accuracy: 0.0001)
        XCTAssertEqual(StressEngine.hrvModulationDelta(sampleSdnnMs: 20, baselineSdnnMs: 60, secondsFromSample: 90 * 60), 0.0, accuracy: 0.0001)
        // VFC normal não mexe
        XCTAssertEqual(StressEngine.hrvModulationDelta(sampleSdnnMs: 60, baselineSdnnMs: 60, secondsFromSample: 0), 0.0, accuracy: 0.0001)
    }

    /// Sentado na aula, acordado, com a FC ~16 bpm acima do repouso noturno: deve dar Normal, não Atenção.
    func testStressReviewSeatedAwakeBlockUsesAwakeRestAndStaysNormal() throws {
        let history = makeHistory(days: 30, sdnnMs: 60.0, rhrNight: 55.0)
        // 120 = 10:00, sentado (10 passos) com FC 71 = repouso noturno 55 + 16
        let blocks = makeDayBlocks { idx, _, _ in
            if idx == 120 { return (71.0, 10, false, false, nil) }
            return (62.0, 10, false, false, nil)
        }
        let raw = makeStressReviewRaw(blocks: blocks)
        let baselines = BaselineEngine.compute(rawMetrics: raw, todayDailyLoad: 40, history: history, calendar: calendar)
        let stress = StressEngine.compute(rawMetrics: raw, baselines: baselines, now: fixedDay.addingTimeInterval(24 * 3600), calendar: calendar)

        let seated = try XCTUnwrap(try stressBlock(120, in: stress).value)
        XCTAssertLessThanOrEqual(seated, 50.0)
        XCTAssertNotEqual(StressAnalyticsEngine.matrixLevel(for: Int(seated.rounded())), .high)
        XCTAssertNotEqual(StressAnalyticsEngine.moodLevel(for: Int(seated.rounded())), .payAttention)
    }

    /// Escolher 190 no Perfil agora vale (antes era confundido com "não escolhido" e virava a estimativa por idade).
    func testStressReviewCustomMaxHeartRateOf190IsHonored() throws {
        let teen = BiometricProfile(biologicalSex: .male, ageYears: 16, observedWorkoutMaxHR30dBpm: 172)
        XCTAssertEqual(teen.effectiveMaxHeartRate(userGoalsMaxHeartRateBpm: 190), 190)
        XCTAssertEqual(teen.effectiveMaxHeartRate(userGoalsMaxHeartRateBpm: nil), 197)

        XCTAssertFalse(UserGoals.default.maxHeartRateIsCustom)
        XCTAssertNil(UserGoals.default.customMaxHeartRateBpm)

        var picked = UserGoals.default
        picked.maxHeartRateBpm = 190
        picked.maxHeartRateIsCustom = true
        XCTAssertEqual(picked.customMaxHeartRateBpm, 190)
        XCTAssertEqual(picked.clamped().customMaxHeartRateBpm, 190)

        let roundTrip = try JSONDecoder().decode(UserGoals.self, from: JSONEncoder().encode(picked))
        XCTAssertEqual(roundTrip, picked)
        XCTAssertEqual(roundTrip.customMaxHeartRateBpm, 190)

        // Metas salvas antes do campo novo: 190 = não escolhido; outro valor = escolhido
        let old190 = #"{"sleepTargetMinutes":480,"stepsTarget":8000,"activeEnergyTargetKcal":500,"maxHeartRateBpm":190}"#
        let old185 = #"{"sleepTargetMinutes":480,"stepsTarget":8000,"activeEnergyTargetKcal":500,"maxHeartRateBpm":185}"#
        XCTAssertNil(try JSONDecoder().decode(UserGoals.self, from: Data(old190.utf8)).customMaxHeartRateBpm)
        XCTAssertEqual(try JSONDecoder().decode(UserGoals.self, from: Data(old185.utf8)).customMaxHeartRateBpm, 185)
    }
}
