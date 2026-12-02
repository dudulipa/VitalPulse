import Foundation
import XCTest
@testable import VitalPulse

final class ActivityEngineTests: XCTestCase {
    private var calendar: Calendar!
    private var baseDate: Date!

    override func setUp() {
        super.setUp()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        self.calendar = cal
        self.baseDate = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 7, minute: 30))!
    }

    // MARK: - 1. Zonas Cardíacas (Z1-Z5), cap de 60s e lista vazia sem NaN

    func testHeartRateZonesDistributionCapAndEmpty() {
        let maxHR = 200
        let workoutStart = baseDate!
        let workoutEnd = workoutStart.addingTimeInterval(300) // 5 min

        // Uma amostra de 60s em cada zona Z1..Z5 (limites em 200 bpm: Z1 <120, Z2 120-139, Z3 140-159, Z4 160-179, Z5 >=180)
        let balancedSamples = [
            TimedMetricSample(value: 110, date: workoutStart.addingTimeInterval(0), sourceName: "Watch"),
            TimedMetricSample(value: 130, date: workoutStart.addingTimeInterval(60), sourceName: "Watch"),
            TimedMetricSample(value: 150, date: workoutStart.addingTimeInterval(120), sourceName: "Watch"),
            TimedMetricSample(value: 170, date: workoutStart.addingTimeInterval(180), sourceName: "Watch"),
            TimedMetricSample(value: 190, date: workoutStart.addingTimeInterval(240), sourceName: "Watch")
        ]

        let slices = ActivityEngine.computeHeartRateZones(
            samples: balancedSamples,
            workoutStart: workoutStart,
            workoutEnd: workoutEnd,
            maxHeartRateBpm: maxHR
        )

        XCTAssertEqual(slices.count, 5)
        let totalPercent = slices.reduce(0.0) { $0 + $1.percentage }
        XCTAssertEqual(totalPercent, 100.0, accuracy: 0.01)

        for slice in slices {
            XCTAssertEqual(slice.durationSeconds, 60.0, accuracy: 0.01)
            XCTAssertEqual(slice.percentage, 20.0, accuracy: 0.01)
            XCTAssertFalse(slice.percentage.isNaN)
        }

        // Teste do cap de 60s em lacuna longa de sinal (300s entre amostras -> deve contar no máximo 60s)
        let gapSamples = [
            TimedMetricSample(value: 130, date: workoutStart.addingTimeInterval(0), sourceName: "Watch"),   // Z2 -> gap 300s (cap 60s)
            TimedMetricSample(value: 150, date: workoutStart.addingTimeInterval(300), sourceName: "Watch"), // Z3 -> 30s até 330
            TimedMetricSample(value: 170, date: workoutStart.addingTimeInterval(330), sourceName: "Watch")  // Z4 -> 30s até 360
        ]
        let gapSlices = ActivityEngine.computeHeartRateZones(
            samples: gapSamples,
            workoutStart: workoutStart,
            workoutEnd: workoutStart.addingTimeInterval(360),
            maxHeartRateBpm: maxHR
        )
        let z2 = gapSlices.first(where: { $0.zone == .z2 })!
        let z3 = gapSlices.first(where: { $0.zone == .z3 })!
        let z4 = gapSlices.first(where: { $0.zone == .z4 })!
        XCTAssertEqual(z2.durationSeconds, 60.0, accuracy: 0.01)
        XCTAssertEqual(z3.durationSeconds, 30.0, accuracy: 0.01)
        XCTAssertEqual(z4.durationSeconds, 30.0, accuracy: 0.01)
        XCTAssertEqual(gapSlices.reduce(0.0) { $0 + $1.percentage }, 100.0, accuracy: 0.01)

        // Lista vazia: 5 zonas zeradas, sem NaN
        let emptySlices = ActivityEngine.computeHeartRateZones(
            samples: [],
            workoutStart: workoutStart,
            workoutEnd: workoutEnd,
            maxHeartRateBpm: maxHR
        )
        XCTAssertEqual(emptySlices.count, 5)
        for slice in emptySlices {
            XCTAssertEqual(slice.durationSeconds, 0.0)
            XCTAssertEqual(slice.percentage, 0.0)
            XCTAssertFalse(slice.percentage.isNaN)
            XCTAssertFalse(slice.durationSeconds.isNaN)
        }
    }

    // MARK: - 2. Baseline por Esporte com < 3 treinos -> Sem baseline

    func testSportBaselineInsufficientWorkoutsReturnsSemBaseline() {
        let target = makeWorkout(
            daysAgo: 0,
            activityTypeCode: 50,
            name: "Musculação",
            durationMin: 50,
            kcal: 300,
            distanceMeters: nil,
            avgHR: 120
        )

        // Apenas 2 treinos anteriores de Musculação + 4 de Corrida (outro esporte)
        let history = [
            makeWorkout(daysAgo: 5, activityTypeCode: 50, name: "Musculação", durationMin: 45, kcal: 280, distanceMeters: nil, avgHR: 118),
            makeWorkout(daysAgo: 12, activityTypeCode: 50, name: "Musculação", durationMin: 48, kcal: 290, distanceMeters: nil, avgHR: 119),
            makeWorkout(daysAgo: 2, activityTypeCode: 37, name: "Corrida", durationMin: 40, kcal: 420, distanceMeters: 6000, avgHR: 152),
            makeWorkout(daysAgo: 4, activityTypeCode: 37, name: "Corrida", durationMin: 40, kcal: 420, distanceMeters: 6000, avgHR: 152),
            makeWorkout(daysAgo: 6, activityTypeCode: 37, name: "Corrida", durationMin: 40, kcal: 420, distanceMeters: 6000, avgHR: 152),
            makeWorkout(daysAgo: 8, activityTypeCode: 37, name: "Corrida", durationMin: 40, kcal: 420, distanceMeters: 6000, avgHR: 152)
        ]

        let comparison = ActivityEngine.computeSportBaseline(for: target, history: history)

        XCTAssertFalse(comparison.hasBaseline)
        XCTAssertEqual(comparison.sampleWorkoutCount, 2)
        XCTAssertEqual(comparison.minimumRequiredCount, 3)
        XCTAssertNil(comparison.avgDurationSeconds)
        XCTAssertNil(comparison.durationDeltaPercent)
    }

    // MARK: - 3. Baseline por Esporte com >= 3 treinos (filtrando esporte, janela e próprio treino)

    func testSportBaselineWithThreeOrMorePriorWorkouts() {
        let target = makeWorkout(
            daysAgo: 0,
            activityTypeCode: 37,
            name: "Corrida",
            durationMin: 44,      // +10% sobre média de 40 min
            kcal: 440,            // +10% sobre média de 400 kcal
            distanceMeters: 6600, // +10% sobre média de 6000 m
            avgHR: 155            // +5 bpm sobre média de 150 bpm
        )

        let prior1 = makeWorkout(daysAgo: 7, activityTypeCode: 37, name: "Corrida", durationMin: 35, kcal: 350, distanceMeters: 5500, avgHR: 145)
        let prior2 = makeWorkout(daysAgo: 20, activityTypeCode: 37, name: "Corrida", durationMin: 40, kcal: 400, distanceMeters: 6000, avgHR: 150)
        let prior3 = makeWorkout(daysAgo: 45, activityTypeCode: 37, name: "Corrida", durationMin: 45, kcal: 450, distanceMeters: 6500, avgHR: 155)
        let tooOld = makeWorkout(daysAgo: 120, activityTypeCode: 37, name: "Corrida", durationMin: 90, kcal: 900, distanceMeters: 15_000, avgHR: 170)
        let otherSport = makeWorkout(daysAgo: 3, activityTypeCode: 13, name: "Ciclismo", durationMin: 90, kcal: 800, distanceMeters: 30_000, avgHR: 135)

        // Inclui target duplicado no histórico para garantir que é ignorado
        let history = [target, prior1, prior2, prior3, tooOld, otherSport]

        let comparison = ActivityEngine.computeSportBaseline(for: target, history: history)

        XCTAssertTrue(comparison.hasBaseline)
        XCTAssertEqual(comparison.sampleWorkoutCount, 3)
        XCTAssertEqual(comparison.avgDurationSeconds ?? 0, 40 * 60, accuracy: 0.01)
        XCTAssertEqual(comparison.durationDeltaPercent ?? 0, 10.0, accuracy: 0.01)
        XCTAssertEqual(comparison.avgActiveEnergyKcal ?? 0, 400.0, accuracy: 0.01)
        XCTAssertEqual(comparison.energyDeltaPercent ?? 0, 10.0, accuracy: 0.01)
        XCTAssertEqual(comparison.avgHeartRateBpm ?? 0, 150.0, accuracy: 0.01)
        XCTAssertEqual(comparison.heartRateDeltaBpm ?? 0, 5.0, accuracy: 0.01)
        XCTAssertEqual(comparison.avgDistanceMeters ?? 0, 6000.0, accuracy: 0.01)
        XCTAssertEqual(comparison.distanceDeltaPercent ?? 0, 10.0, accuracy: 0.01)
    }

    // MARK: - 4. Fallback de Recuperação Cardíaca (1 min pós-treino)

    func testFallbackHeartRateRecovery() {
        let workoutEnd = baseDate.addingTimeInterval(40 * 60)

        let postSamples = [
            TimedMetricSample(value: 164, date: workoutEnd.addingTimeInterval(-5), sourceName: "Watch"),
            TimedMetricSample(value: 160, date: workoutEnd.addingTimeInterval(5), sourceName: "Watch"),  // média fim = 162
            TimedMetricSample(value: 136, date: workoutEnd.addingTimeInterval(55), sourceName: "Watch"),
            TimedMetricSample(value: 132, date: workoutEnd.addingTimeInterval(65), sourceName: "Watch")  // média +1m = 134
        ]

        let drop = ActivityEngine.computeFallbackHeartRateRecovery(
            workoutEnd: workoutEnd,
            postWorkoutSamples: postSamples
        )
        XCTAssertNotNil(drop)
        XCTAssertEqual(drop ?? 0, 28.0, accuracy: 0.01)

        // Sem amostras em +60s -> nil
        let incompleteSamples = [
            TimedMetricSample(value: 162, date: workoutEnd.addingTimeInterval(2), sourceName: "Watch")
        ]
        XCTAssertNil(
            ActivityEngine.computeFallbackHeartRateRecovery(
                workoutEnd: workoutEnd,
                postWorkoutSamples: incompleteSamples
            )
        )

        // Lista vazia -> nil
        XCTAssertNil(
            ActivityEngine.computeFallbackHeartRateRecovery(
                workoutEnd: workoutEnd,
                postWorkoutSamples: []
            )
        )
    }

    // MARK: - 5. Compatibilidade retroativa de UserGoals sem maxHeartRateBpm (JSON da Fase A4)

    func testUserGoalsBackwardCompatibilityWithoutMaxHeartRateBpm() throws {
        let legacyGoalsJSON = """
        {
          "sleepTargetMinutes": 465,
          "stepsTarget": 9500,
          "activeEnergyTargetKcal": 600,
          "restingHRAlertThresholdBpm": 62
        }
        """

        let decodedGoals = try JSONDecoder().decode(UserGoals.self, from: Data(legacyGoalsJSON.utf8))
        XCTAssertEqual(decodedGoals.sleepTargetMinutes, 465)
        XCTAssertEqual(decodedGoals.stepsTarget, 9500)
        XCTAssertEqual(decodedGoals.activeEnergyTargetKcal, 600)
        XCTAssertEqual(decodedGoals.restingHRAlertThresholdBpm, 62)
        XCTAssertEqual(decodedGoals.maxHeartRateBpm, 190)

        // Também valida backup completo da Fase A4 no JournalStore
        let legacyBackupJSON = """
        {
          "schemaVersion": 1,
          "exportedAt": "2026-06-15T12:00:00Z",
          "appName": "VitalPulse",
          "goals": {
            "sleepTargetMinutes": 480,
            "stepsTarget": 8000,
            "activeEnergyTargetKcal": 500
          },
          "entries": {}
        }
        """
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VitalPulseLegacyGoalsTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = JournalStore(baseURL: tempDir)
        let report = try store.importJSONData(Data(legacyBackupJSON.utf8), strategy: .replace)
        XCTAssertTrue(report.goalsUpdated)
        XCTAssertEqual(store.goals.maxHeartRateBpm, 190)
    }

    // MARK: - 6. Ganho de Elevação GPS (proteção contra nil, ruído mínimo e acumulação positiva)

    func testElevationGainFiltersNoiseHandlesNilAndComputesPositiveClimb() {
        // 1. Sem coordenadas ou sem altitudes válidas -> nil
        XCTAssertNil(ActivityEngine.computeElevationGainMeters(from: []))
        let nilAltCoords = [
            GeoCoordinate(latitude: -23.58, longitude: -46.65, altitudeMeters: nil, timestamp: baseDate),
            GeoCoordinate(latitude: -23.59, longitude: -46.66, altitudeMeters: nil, timestamp: baseDate)
        ]
        XCTAssertNil(ActivityEngine.computeElevationGainMeters(from: nilAltCoords))

        let singleValidAlt = [
            GeoCoordinate(latitude: -23.58, longitude: -46.65, altitudeMeters: 760.0, timestamp: baseDate),
            GeoCoordinate(latitude: -23.59, longitude: -46.66, altitudeMeters: nil, timestamp: baseDate)
        ]
        XCTAssertNil(ActivityEngine.computeElevationGainMeters(from: singleValidAlt))

        // 2. Ruído barométrico pequeno (< 1.5 m) deve resultar em 0 m (sem inflar ganho artificial)
        let noisyFlatAltitudes: [Double] = [760.0, 760.6, 759.8, 760.4, 760.1, 760.9, 759.9]
        let noisyFlatCoords = noisyFlatAltitudes.enumerated().map { idx, alt in
            GeoCoordinate(
                latitude: -23.58 + Double(idx) * 0.0001,
                longitude: -46.65,
                altitudeMeters: alt,
                timestamp: baseDate.addingTimeInterval(Double(idx) * 10)
            )
        }
        let flatGain = ActivityEngine.computeElevationGainMeters(from: noisyFlatCoords)
        XCTAssertNotNil(flatGain)
        XCTAssertEqual(flatGain ?? -1, 0.0, accuracy: 0.001)

        // 3. Subida (+12 m), micro-ruído (+0.4 m), descida (-7 m) e nova subida (+20 m) -> total 32 m
        // Inclui pontos com altitude nil e NaN no meio para garantir sanitização segura
        let climbAltitudes: [Double?] = [100.0, nil, 112.0, 112.4, .nan, 105.0, 125.0]
        let climbCoords = climbAltitudes.enumerated().map { idx, alt in
            GeoCoordinate(
                latitude: -23.58 + Double(idx) * 0.0002,
                longitude: -46.65,
                altitudeMeters: alt,
                timestamp: baseDate.addingTimeInterval(Double(idx) * 15)
            )
        }
        let climbGain = ActivityEngine.computeElevationGainMeters(from: climbCoords)
        XCTAssertNotNil(climbGain)
        XCTAssertEqual(climbGain ?? 0, 32.0, accuracy: 0.01)
    }

    // MARK: - Helpers

    private func makeWorkout(
        daysAgo: Int,
        activityTypeCode: UInt,
        name: String,
        durationMin: Double,
        kcal: Double?,
        distanceMeters: Double?,
        avgHR: Double?
    ) -> RawWorkoutSummary {
        let start = baseDate.addingTimeInterval(-Double(daysAgo) * 86_400.0)
        let durSec = durationMin * 60.0
        return RawWorkoutSummary(
            id: UUID(),
            activityTypeCode: activityTypeCode,
            activityName: name,
            startDate: start,
            endDate: start.addingTimeInterval(durSec),
            durationSeconds: durSec,
            activeEnergyKcal: kcal,
            distanceMeters: distanceMeters,
            avgHeartRateBpm: avgHR,
            maxHeartRateBpm: avgHR.map { $0 + 20 },
            hasGPSRoute: distanceMeters != nil,
            routePointCount: 0,
            routePoints: [],
            sourceName: "Apple Watch"
        )
    }
}
