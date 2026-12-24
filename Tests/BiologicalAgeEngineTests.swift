import Foundation
import XCTest
@testable import VitalPulse

final class BiologicalAgeEngineTests: XCTestCase {

    private var brCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: -3 * 3600) ?? .current
        return cal
    }

    // MARK: - 1. Caso de referência NTNU/HUNT + FCmáx de Tanaka

    func testNTNUHuntReferenceVectorAndTanakaMaxHR() {
        // FCmáx de Tanaka: 208 - 0,7 × idade
        XCTAssertEqual(BiometricProfile.tanakaMaxHeartRate(ageYears: 40), 180)
        XCTAssertEqual(BiometricProfile.tanakaMaxHeartRate(ageYears: 25), 191)

        // Homem 40 anos, cintura 90 cm, RHR 60 bpm, PA 15 -> VO2pico ≈ 49.31, Idade de Condicionamento ≈ 37.4
        let vo2 = BiologicalAgeEngine.ntnuHuntVO2Peak(
            ageYears: 40,
            biologicalSex: .male,
            waistCircumferenceCm: 90,
            restingHeartRateBpm: 60,
            physicalActivityIndex: 15
        )
        XCTAssertEqual(vo2, 49.31, accuracy: 0.05)

        let fitness = BiologicalAgeEngine.evaluateNTNUFitnessAge(
            ageYears: 40,
            biologicalSex: .male,
            directVO2Max: nil,
            waistCircumferenceCm: 90,
            restingHeartRateBpm: 60,
            physicalActivityIndex: 15
        )
        XCTAssertFalse(fitness.usedDirectVO2Max)
        XCTAssertEqual(fitness.estimatedVO2Peak, 49.31, accuracy: 0.05)
        XCTAssertEqual(fitness.fitnessAgeYears, 37.44, accuracy: 0.15)
    }

    // MARK: - 2. Caso de referência Levine PhenoAge (2018) + Conversão Obrigatória de PCR (sem bug +2,40 anos)

    func testLevinePhenoAgeReferenceVectorAndBrazilianUnitConversions() throws {
        // Referência: 45 anos, Alb 4.5 g/dL (45 g/L), Creat 0.905 mg/dL (80 µmol/L),
        // Glic 90.09 mg/dL (5.0 mmol/L), PCR 1.0 mg/L (0.10 mg/dL), Linf 32%, VCM 89, RDW 12.5%, FA 65, WBC 6000
        let input = PhenoAgeLabInput(
            albuminGdL: 4.5,
            creatinineMgDL: 0.905,
            fastingGlucoseMgDL: 90.09,
            crpMgL: 1.0,
            lymphocytePercent: 32.0,
            mcvFL: 89.0,
            rdwPercent: 12.5,
            alkalinePhosphataseUL: 65.0,
            wbcCellsPerMm3: 6000.0
        )

        // Verifica conversões automáticas de unidades brasileiras
        XCTAssertEqual(input.albuminGL, 45.0, accuracy: 0.01)
        XCTAssertEqual(input.creatinineUmolL, 80.002, accuracy: 0.05)
        XCTAssertEqual(input.glucoseMmolL, 5.0, accuracy: 0.01)
        XCTAssertEqual(input.crpMgDL, 0.10, accuracy: 0.001)
        XCTAssertEqual(input.wbc10e3PerUL, 6.0, accuracy: 0.001)
        XCTAssertFalse(input.isAcuteCRPFlagged)

        let evaluation = BiologicalAgeEngine.evaluateLevinePhenoAge(
            input: input,
            chronologicalAgeYears: 45.0
        )

        XCTAssertTrue(evaluation.isEligibleByAge)
        XCTAssertFalse(evaluation.isAcuteInflammationWarning)
        XCTAssertNil(evaluation.warningMessage)
        XCTAssertEqual(evaluation.convertedCRPmgDL, 0.10, accuracy: 0.001)

        // PhenoAge exata ≈ 36.67 anos (se esquecesse de dividir PCR por 10, daria ~39.07 — erro de +2.40 anos!)
        let phenoAge = try XCTUnwrap(evaluation.phenoAgeYears)
        XCTAssertEqual(phenoAge, 36.67, accuracy: 0.08)
        XCTAssertLessThan(phenoAge, 37.5, "Conversão de PCR mg/L -> mg/dL deve evitar o bug clássico de +2,40 anos (39,07)")
    }

    func testLevinePhenoAgeAcuteCRPGuardrailAndUnder20AgeLock() {
        let acuteInput = PhenoAgeLabInput(
            albuminGdL: 4.4,
            creatinineMgDL: 0.90,
            fastingGlucoseMgDL: 90.0,
            crpMgL: 14.5, // > 10 mg/L -> inflamação/infecção aguda
            lymphocytePercent: 30.0,
            mcvFL: 89.0,
            rdwPercent: 12.8,
            alkalinePhosphataseUL: 70.0,
            wbcCellsPerMm3: 7500.0
        )
        let acuteEval = BiologicalAgeEngine.evaluateLevinePhenoAge(input: acuteInput, chronologicalAgeYears: 38.0)
        XCTAssertTrue(acuteEval.isEligibleByAge)
        XCTAssertTrue(acuteEval.isAcuteInflammationWarning)
        XCTAssertNotNil(acuteEval.warningMessage)

        // Trava etária obrigatória < 20 anos
        let under20Eval = BiologicalAgeEngine.evaluateLevinePhenoAge(input: acuteInput, chronologicalAgeYears: 19.0)
        XCTAssertFalse(under20Eval.isEligibleByAge)
        XCTAssertNil(under20Eval.phenoAgeYears)
        XCTAssertNil(under20Eval.deltaYears)
        XCTAssertNotNil(under20Eval.warningMessage)
    }

    // MARK: - 3. Desconto de Colinearidade, Teto ±10 Anos, Janela Dupla e Display "Abaixo de 18"

    func testCollinearityDiscountCapDualWindowAndUnder18DisplayGuardrail() {
        let cal = brCalendar
        let anchor = cal.date(from: DateComponents(year: 2026, month: 12, day: 8))!

        // Cria 120 dias altamente atléticos para testar desconto de colinearidade e teto ±10 anos
        let athleticHistory: [DailyBaselineSample] = stride(from: 120, through: 1, by: -1).compactMap { offset in
            guard let d = cal.date(byAdding: .day, value: -offset, to: anchor) else { return nil }
            let isRecent30 = offset <= 30
            return DailyBaselineSample(
                dayKey: DayKey.string(for: d, calendar: cal),
                date: d,
                totalSleepMinutes: isRecent30 ? 495 : 465,
                remMinutes: 115,
                deepMinutes: 95,
                restingHeartRateBpm: isRecent30 ? 47.0 : 51.0,
                sleepHeartRateAvgBpm: 46.0,
                hrvSdnAvgMs: isRecent30 ? 92.0 : 78.0,
                respiratoryRateAvg: 13.8,
                wristTemperatureCelsius: 36.2,
                activeEnergyKcal: 920.0,
                dailyTrainingLoad: 55.0,
                steps: isRecent30 ? 13_500 : 10_500,
                workoutMinutes: 60,
                workoutCount: 1,
                oxygenSaturationPercent: 98.0,
                vo2MaxMlKgMin: 60.0,
                leanBodyMassKg: 62.0,
                appleExerciseMinutes: 65,
                strengthWorkoutMinutes: offset % 2 == 0 ? 35 : 0,
                sleepScore: isRecent30 ? 92 : 84
            )
        }

        // Caso A: Adulto de 40 anos com múltiplos sinais cardiorrespiratórios excelentes
        let result40 = BiologicalAgeEngine.compute(
            rawMetrics: nil,
            summary: nil,
            history: athleticHistory,
            localProfile: BiologyLocalProfile(firstName: "", ageYearsOverride: 40, biologicalSexOverride: .male, waistCircumferenceCm: 80),
            phenoAgeInput: nil,
            calendar: cal
        )

        XCTAssertLessThan(result40.cardiorespiratoryDiscountFactor, 1.0, "Cluster cardiorrespiratório com >= 2 sinais deve aplicar desconto de colinearidade")
        XCTAssertGreaterThanOrEqual(result40.deltaYears, -10.0)
        XCTAssertLessThanOrEqual(result40.deltaYears, 10.0)
        XCTAssertLessThan(result40.deltaYears, 0.0, "Hábitos excelentes devem reduzir a Idade Biológica")
        XCTAssertGreaterThanOrEqual(result40.paceOfAging, BiologicalAgeEngine.minPaceOfAging)
        XCTAssertLessThanOrEqual(result40.paceOfAging, BiologicalAgeEngine.maxPaceOfAging)
        XCTAssertLessThan(result40.paceOfAging, 1.0, "Melhora nos últimos 30 dias deve gerar ritmo de envelhecimento < 1.0x")
        XCTAssertFalse(result40.decreasingDrivers.isEmpty)
        XCTAssertEqual(result40.formattedChronologicalAge, "40,0 anos", "Decimal com vírgula, como no resto do app")

        // Caso B: Jovem adulto de 19 anos muito saudável -> biologicalAge < 18 exibe "Abaixo de 18" preservando delta negativo
        let result19 = BiologicalAgeEngine.compute(
            rawMetrics: nil,
            summary: nil,
            history: athleticHistory,
            localProfile: BiologyLocalProfile(firstName: "", ageYearsOverride: 19, biologicalSexOverride: .male, waistCircumferenceCm: 76),
            phenoAgeInput: nil,
            calendar: cal
        )

        XCTAssertLessThan(result19.biologicalAgeYears, 18.0)
        XCTAssertTrue(result19.isUnder18Display)
        XCTAssertEqual(result19.formattedBiologicalAge, "Abaixo de 18")
        XCTAssertLessThan(result19.deltaYears, 0.0, "O delta negativo deve ser preservado mesmo exibindo 'Abaixo de 18'")

        // Caso C: Sedentarismo severo extremo -> teto superior respeita +10 anos
        let sedentaryHistory: [DailyBaselineSample] = stride(from: 90, through: 1, by: -1).compactMap { offset in
            guard let d = cal.date(byAdding: .day, value: -offset, to: anchor) else { return nil }
            return DailyBaselineSample(
                dayKey: DayKey.string(for: d, calendar: cal),
                date: d,
                totalSleepMinutes: 270,
                remMinutes: 40,
                deepMinutes: 30,
                restingHeartRateBpm: 92.0,
                sleepHeartRateAvgBpm: 88.0,
                hrvSdnAvgMs: 18.0,
                respiratoryRateAvg: 18.5,
                wristTemperatureCelsius: 36.8,
                activeEnergyKcal: 120.0,
                dailyTrainingLoad: 0.0,
                steps: 1500,
                workoutMinutes: 0,
                workoutCount: 0,
                vo2MaxMlKgMin: 24.0,
                appleExerciseMinutes: 2,
                strengthWorkoutMinutes: 0,
                sleepScore: 42
            )
        }

        let resultSedentary = BiologicalAgeEngine.compute(
            rawMetrics: nil,
            summary: nil,
            history: sedentaryHistory,
            localProfile: BiologyLocalProfile(firstName: "", ageYearsOverride: 45, biologicalSexOverride: .male, waistCircumferenceCm: 112),
            phenoAgeInput: nil,
            calendar: cal
        )

        XCTAssertGreaterThan(resultSedentary.deltaYears, 0.0)
        XCTAssertLessThanOrEqual(resultSedentary.deltaYears, 10.0, "Teto realista de +10 anos deve ser respeitado")
        XCTAssertFalse(resultSedentary.increasingDrivers.isEmpty)
    }
}
