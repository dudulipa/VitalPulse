import Foundation

enum ActivityEngine {
    static let maxIntervalCapSeconds: Double = 60.0
    static let sportBaselineWindowDays: Int = 90
    static let sportBaselineMinimumWorkouts: Int = 3
    static let maxMapRoutePoints: Int = 1000
    static let elevationNoiseThresholdMeters: Double = 3.0
    static let elevationSmoothingSeconds: Double = 10.0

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

    // MARK: - Treinos duplicados

    /// Descarta registros corrompidos e conta uma vez só o treino gravado por dois apps (Exercício no Watch + Strava,
    /// por exemplo): sobreposição de metade do mais curto é a mesma sessão. Fica o registro do Watch; no empate, o que
    /// tem FC, distância e mais duração. A ordem de entrada é mantida.
    static func removingOverlappingDuplicates(_ workouts: [RawWorkoutSummary]) -> [RawWorkoutSummary] {
        func rank(_ w: RawWorkoutSummary) -> (Int, Int, Int, Double) {
            (w.isWatchSource ? 1 : 0, w.avgHeartRateBpm == nil ? 0 : 1, (w.distanceMeters ?? 0) > 0 ? 1 : 0, w.durationSeconds)
        }
        func isSameSession(_ a: RawWorkoutSummary, _ b: RawWorkoutSummary) -> Bool {
            let overlap = min(a.endDate, b.endDate).timeIntervalSince(max(a.startDate, b.startDate))
            let shorter = min(a.endDate.timeIntervalSince(a.startDate), b.endDate.timeIntervalSince(b.startDate))
            return overlap >= 0.5 * shorter
        }
        func isBetter(_ a: RawWorkoutSummary, than b: RawWorkoutSummary) -> Bool {
            // Um fragmento de 5 min do relógio não substitui a corrida de 1 h gravada pelo iPhone.
            if min(a.durationSeconds, b.durationSeconds) < 0.5 * max(a.durationSeconds, b.durationSeconds) {
                return a.durationSeconds > b.durationSeconds
            }
            return rank(a) > rank(b)
        }
        var kept: [RawWorkoutSummary] = []
        for workout in workouts where workout.isPlausible {
            let rivals = kept.filter { isSameSession($0, workout) }
            guard rivals.allSatisfy({ isBetter(workout, than: $0) }) else { continue }
            let replacedIDs = Set(rivals.map(\.id))
            kept.removeAll { replacedIDs.contains($0.id) }
            kept.append(workout)
        }
        let keptIDs = Set(kept.map(\.id))
        return workouts.filter { keptIDs.contains($0.id) }
    }

    // MARK: - 2. Baseline por Esporte (90 dias, mínimo 3 treinos anteriores)

    static func sportBaselineWindowStart(for workoutStart: Date, calendar: Calendar = .current) -> Date {
        calendar.addingDays(-sportBaselineWindowDays, to: workoutStart)
    }

    static func computeSportBaseline(
        for target: RawWorkoutSummary,
        history: [RawWorkoutSummary]
    ) -> SportBaselineComparison {
        let windowStart = sportBaselineWindowStart(for: target.startDate)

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
        let valid = postWorkoutSamples.filter(\.isPlausibleHeartRate)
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

    // MARK: - 4. Redução de séries densas (mapa GPS e curva de FC)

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

    /// Reduz a curva de FC para o gráfico guardando o menor e o maior valor de cada trecho:
    /// pular amostras em passo fixo apagaria justamente os picos.
    static func downsampleHeartRate(
        _ samples: [TimedMetricSample],
        maxCount: Int = 240
    ) -> [TimedMetricSample] {
        guard maxCount >= 2, samples.count > maxCount else { return samples }
        let buckets = maxCount / 2
        return (0..<buckets).flatMap { index -> [TimedMetricSample] in
            let slice = samples[(index * samples.count / buckets)..<((index + 1) * samples.count / buckets)]
            guard let low = slice.min(by: { $0.value < $1.value }),
                  let high = slice.max(by: { $0.value < $1.value }) else { return [] }
            if low.id == high.id { return [low] }
            return low.date < high.date ? [low, high] : [high, low]
        }
    }

    // MARK: - 5. Ganho Positivo de Elevação a partir de Rota GPS

    /// Ganho positivo acumulado de elevação (m): média móvel de ±10 s tira o serrilhado do GPS/barômetro e a histerese
    /// de 3 m ignora a oscilação que sobra (numa pista plana de 10 km o ruído somava dezenas de metros).
    static func computeElevationGainMeters(from coordinates: [GeoCoordinate]) -> Double? {
        let altitudes = smoothedAltitudes(coordinates)
        guard altitudes.count >= 2, let first = altitudes.first else { return nil }

        var totalGain = 0.0
        var anchorAltitude = first

        for altitude in altitudes.dropFirst() {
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

    /// Janela deslizante com dois ponteiros (O(n)). Pontos sem horário ficam como vieram.
    private static func smoothedAltitudes(_ coordinates: [GeoCoordinate]) -> [Double] {
        let valid: [(altitude: Double, time: Double?)] = coordinates.compactMap { point in
            guard let altitude = point.altitudeMeters, altitude.isFinite else { return nil }
            return (altitude, point.timestamp?.timeIntervalSinceReferenceDate)
        }
        let times = valid.compactMap(\.time)
        guard times.count == valid.count else { return valid.map(\.altitude) }

        var output: [Double] = []
        output.reserveCapacity(valid.count)
        var lower = 0
        var upper = 0
        var sum = 0.0
        for index in valid.indices {
            while upper < valid.count, times[upper] <= times[index] + elevationSmoothingSeconds {
                sum += valid[upper].altitude
                upper += 1
            }
            while lower < index, times[lower] < times[index] - elevationSmoothingSeconds {
                sum -= valid[lower].altitude
                lower += 1
            }
            output.append(sum / Double(max(1, upper - lower)))
        }
        return output
    }
}
