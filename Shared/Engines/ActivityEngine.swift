import Foundation

enum ActivityEngine {
    static let maxIntervalCapSeconds: Double = 60.0
    static let sportBaselineWindowDays: Int = 90
    static let sportBaselineMinimumWorkouts: Int = 3
    static let maxMapRoutePoints: Int = 1000
    static let elevationNoiseThresholdMeters: Double = 1.5

    static let recoveryWindowToleranceSeconds: Double = 15.0
    static let recoveryOneMinuteOffsetSeconds: Double = 60.0

    // MARK: - 1. Zonas Cardíacas (Z1 a Z5)

    static func computeHeartRateZones(
        samples: [TimedMetricSample],
        workoutStart: Date,
        workoutEnd: Date,
        maxHeartRateBpm: Int
    ) -> [HeartRateZoneSlice] {
        let effectiveMaxHR = min(
            UserGoals.maxHeartRateMaxBpm,
            max(UserGoals.maxHeartRateMinBpm, maxHeartRateBpm)
        )
        let maxHRDouble = Double(effectiveMaxHR)

        var secondsByZone: [HeartRateZoneLevel: Double] = [:]
        for zone in HeartRateZoneLevel.allCases {
            secondsByZone[zone] = 0.0
        }

        // Só FC plausível (25–240 bpm) dentro do treino; Δt entre amostras limitado a 60 s (sem inventar tempo em lacunas).
        let validSamples = samples
            .filter { $0.isPlausibleHeartRate && $0.date >= workoutStart && $0.date <= workoutEnd }
            .sorted { $0.date < $1.date }

        if !validSamples.isEmpty {
            for index in 0..<validSamples.count {
                let current = validSamples[index]
                let nextDate: Date
                if index + 1 < validSamples.count {
                    nextDate = validSamples[index + 1].date
                } else {
                    nextDate = workoutEnd
                }

                let rawDelta = nextDate.timeIntervalSince(current.date)
                let cappedDelta = min(maxIntervalCapSeconds, max(0.0, rawDelta))
                let zone = classifyZone(bpm: current.value, maxHeartRateBpm: maxHRDouble)
                secondsByZone[zone, default: 0.0] += cappedDelta
            }

            let accumulated = secondsByZone.values.reduce(0.0, +)
            if accumulated == 0.0, validSamples.count == 1 {
                let fallbackDuration = min(
                    maxIntervalCapSeconds,
                    max(0.0, workoutEnd.timeIntervalSince(workoutStart))
                )
                if fallbackDuration > 0.0 {
                    let zone = classifyZone(bpm: validSamples[0].value, maxHeartRateBpm: maxHRDouble)
                    secondsByZone[zone] = fallbackDuration
                }
            }
        }

        let totalSeconds = secondsByZone.values.reduce(0.0, +)

        return HeartRateZoneLevel.allCases.map { zone in
            let minBpm = Int((maxHRDouble * zone.lowerPercent).rounded())
            let maxBpm = Int((maxHRDouble * zone.upperPercent).rounded())
            let dur = secondsByZone[zone] ?? 0.0
            let pct: Double
            if totalSeconds > 0.0 {
                pct = (dur / totalSeconds) * 100.0
            } else {
                pct = 0.0
            }

            return HeartRateZoneSlice(
                zone: zone,
                minBpm: minBpm,
                maxBpm: maxBpm,
                durationSeconds: dur,
                percentage: pct.isFinite ? pct : 0.0
            )
        }
    }

    static func classifyZone(bpm: Double, maxHeartRateBpm: Double) -> HeartRateZoneLevel {
        guard maxHeartRateBpm > 0 else { return .z1 }
        let ratio = bpm / maxHeartRateBpm
        if ratio < 0.60 { return .z1 }
        if ratio < 0.70 { return .z2 }
        if ratio < 0.80 { return .z3 }
        if ratio < 0.90 { return .z4 }
        return .z5
    }

    // MARK: - 2. Baseline por Esporte (90 dias, mínimo 3 treinos anteriores)

    static func computeSportBaseline(
        for target: RawWorkoutSummary,
        history: [RawWorkoutSummary]
    ) -> SportBaselineComparison {
        let windowStart = target.startDate.addingTimeInterval(
            -Double(sportBaselineWindowDays) * 86_400.0
        )

        var seenIDs: Set<UUID> = [target.id]
        let compatible = history.filter { candidate in
            guard !seenIDs.contains(candidate.id) else { return false }
            guard candidate.activityTypeCode == target.activityTypeCode else { return false }
            guard candidate.startDate < target.startDate && candidate.startDate >= windowStart else {
                return false
            }
            seenIDs.insert(candidate.id)
            return true
        }

        guard compatible.count >= sportBaselineMinimumWorkouts else {
            return SportBaselineComparison.empty(
                sampleWorkoutCount: compatible.count,
                minimumRequiredCount: sportBaselineMinimumWorkouts
            )
        }

        let avgDuration = compatible.reduce(0.0) { $0 + $1.durationSeconds } / Double(compatible.count)
        let durationDeltaPct: Double? = avgDuration > 0
            ? ((target.durationSeconds - avgDuration) / avgDuration) * 100.0
            : nil

        let energies = compatible.compactMap(\.activeEnergyKcal).filter { $0 > 0 }
        let avgEnergy: Double? = energies.isEmpty
            ? nil
            : energies.reduce(0.0, +) / Double(energies.count)
        let energyDeltaPct: Double?
        if let avgE = avgEnergy, avgE > 0, let targetE = target.activeEnergyKcal {
            energyDeltaPct = ((targetE - avgE) / avgE) * 100.0
        } else {
            energyDeltaPct = nil
        }

        let heartRates = compatible.compactMap(\.avgHeartRateBpm).filter { $0 > 0 }
        let avgHR: Double? = heartRates.isEmpty
            ? nil
            : heartRates.reduce(0.0, +) / Double(heartRates.count)
        let hrDeltaBpm: Double?
        if let avgH = avgHR, let targetH = target.avgHeartRateBpm {
            hrDeltaBpm = targetH - avgH
        } else {
            hrDeltaBpm = nil
        }

        let distances = compatible.compactMap(\.distanceMeters).filter { $0 > 0 }
        let avgDistance: Double? = distances.isEmpty
            ? nil
            : distances.reduce(0.0, +) / Double(distances.count)
        let distanceDeltaPct: Double?
        if let avgD = avgDistance, avgD > 0, let targetD = target.distanceMeters, targetD > 0 {
            distanceDeltaPct = ((targetD - avgD) / avgD) * 100.0
        } else {
            distanceDeltaPct = nil
        }

        return SportBaselineComparison(
            hasBaseline: true,
            sampleWorkoutCount: compatible.count,
            minimumRequiredCount: sportBaselineMinimumWorkouts,
            avgDurationSeconds: avgDuration,
            durationDeltaPercent: durationDeltaPct,
            avgActiveEnergyKcal: avgEnergy,
            energyDeltaPercent: energyDeltaPct,
            avgHeartRateBpm: avgHR,
            heartRateDeltaBpm: hrDeltaBpm,
            avgDistanceMeters: avgDistance,
            distanceDeltaPercent: distanceDeltaPct
        )
    }

    // MARK: - 3. Fallback de Recuperação Cardíaca Pós-Treino (1 min)

    static func computeFallbackHeartRateRecovery(
        workoutEnd: Date,
        postWorkoutSamples: [TimedMetricSample]
    ) -> Double? {
        let valid = postWorkoutSamples.filter { $0.value.isFinite && $0.value > 0 }
        guard !valid.isEmpty else { return nil }

        let endSamples = valid.filter { sample in
            abs(sample.date.timeIntervalSince(workoutEnd)) <= recoveryWindowToleranceSeconds
        }
        let targetOneMin = workoutEnd.addingTimeInterval(recoveryOneMinuteOffsetSeconds)
        let oneMinSamples = valid.filter { sample in
            abs(sample.date.timeIntervalSince(targetOneMin)) <= recoveryWindowToleranceSeconds
        }

        guard !endSamples.isEmpty, !oneMinSamples.isEmpty else {
            return nil
        }

        let endAvg = endSamples.reduce(0.0) { $0 + $1.value } / Double(endSamples.count)
        let oneMinAvg = oneMinSamples.reduce(0.0) { $0 + $1.value } / Double(oneMinSamples.count)
        return max(0.0, endAvg - oneMinAvg)
    }

    // MARK: - 4. Downsampling seguro para mapas GPS

    static func downsampleCoordinates(
        _ coordinates: [GeoCoordinate],
        maxCount: Int = maxMapRoutePoints
    ) -> [GeoCoordinate] {
        guard maxCount >= 2, coordinates.count > maxCount else {
            return coordinates
        }

        var result: [GeoCoordinate] = []
        result.reserveCapacity(maxCount)

        let lastIndex = coordinates.count - 1
        let step = Double(lastIndex) / Double(maxCount - 1)
        for i in 0..<maxCount {
            let sourceIdx = min(lastIndex, Int((Double(i) * step).rounded()))
            result.append(coordinates[sourceIdx])
        }
        return result
    }

    // MARK: - 5. Ganho Positivo de Elevação a partir de Rota GPS

    /// Calcula o ganho positivo acumulado de elevação (em metros) usando histerese simples
    /// para descartar ruído barométrico/GPS abaixo de `elevationNoiseThresholdMeters`.
    static func computeElevationGainMeters(from coordinates: [GeoCoordinate]) -> Double? {
        let validAltitudes = coordinates.compactMap { coord -> Double? in
            guard let alt = coord.altitudeMeters, alt.isFinite else { return nil }
            return alt
        }
        guard validAltitudes.count >= 2 else { return nil }

        var totalGain = 0.0
        var anchorAltitude = validAltitudes[0]

        for altitude in validAltitudes.dropFirst() {
            let delta = altitude - anchorAltitude
            if delta >= elevationNoiseThresholdMeters {
                totalGain += delta
                anchorAltitude = altitude
            } else if delta <= -elevationNoiseThresholdMeters {
                anchorAltitude = altitude
            }
        }

        return totalGain.isFinite ? totalGain : nil
    }
}
