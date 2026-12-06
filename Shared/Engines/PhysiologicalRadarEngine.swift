import Foundation

/// Motor de Radar de Sobrecarga Fisiológica Anti-Falso-Alarme (Camada 5 — Bloco 6).
///
/// Monitora 4 biomarcadores noturnos independentes contra seus baselines de 60 dias:
/// 1. FCR noturna (`> +1,0 SD`)
/// 2. VFC noturna (`< -1,0 SD`, neutralizada em caso de saturação parassimpática)
/// 3. Temperatura do Pulso (`> +1,0 SD`)
/// 4. Frequência Respiratória (`> +1,0 SD`)
///
/// Regra anti-falso-alarme (`>= 2 x 2`):
/// Só dispara `.elevatedLoad` quando **pelo menos 2 biomarcadores independentes** estiverem simultaneamente
/// com desvio desfavorável `> 1,0 SD` por **pelo menos 2 noites consecutivas**.
/// Copy estritamente de bem-estar — jamais diagnostica doenças ou infecções.
struct PhysiologicalRadarEngine: Sendable {
    static let deviationThresholdSD: Double = 1.0
    static let minimumIndependentMarkers: Int = 2
    static let minimumConsecutiveNights: Int = 2
    static let minimumBaselineDaysPerMarker: Int = 7

    struct NightMarkerSnapshot: Sendable, Equatable {
        let dayKey: String
        let date: Date
        let nightRHRBpm: Double?
        let nightLnRMSSD: Double?
        let nightLnSDNN: Double?
        let wristTemperatureCelsius: Double?
        let respiratoryRate: Double?
        let isParasympatheticSaturation: Bool
    }

    static func evaluate(
        rawMetrics: RawDayMetrics,
        baselines: BaselineReport,
        history: [DailyBaselineSample],
        calendar: Calendar = .current
    ) -> PhysiologicalRadarResult {
        let targetDayStart = calendar.startOfDay(for: rawMetrics.date)
        let sortedPrior = history
            .filter { calendar.startOfDay(for: $0.date) < targetDayStart }
            .sorted { $0.date < $1.date }
            .suffix(60)

        let night = rawMetrics.nightRecovery
        let todaySnapshot = NightMarkerSnapshot(
            dayKey: DayKey.string(for: targetDayStart, calendar: calendar),
            date: targetDayStart,
            nightRHRBpm: night?.nightLowest30mHRBpm ?? rawMetrics.sleepHeartRateAvgBpm ?? rawMetrics.restingHeartRateBpm,
            nightLnRMSSD: (night?.rmssdHighAnomalyFlagged == true) ? nil : night?.nightLnRMSSD,
            nightLnSDNN: night?.nightLnSDNN ?? rawMetrics.hrvAverageMs.flatMap { $0 > 0 ? log($0) : nil },
            wristTemperatureCelsius: rawMetrics.wristTemperatureCelsius,
            respiratoryRate: rawMetrics.respiratoryRateSummary.avg,
            isParasympatheticSaturation: baselines.recoveryBaselines.probableParasympatheticSaturation
        )

        // Constrói baselines de referência de 60 dias excluindo os últimos 2 dias recentes para evitar
        // que a própria sequência de sobrecarga contamine sua média/SD de referência.
        let baselinePool: [DailyBaselineSample]
        if sortedPrior.count >= minimumBaselineDaysPerMarker + 2 {
            baselinePool = Array(sortedPrior.dropLast(2))
        } else {
            baselinePool = Array(sortedPrior)
        }

        let rhrRef = stats(baselinePool.compactMap { $0.nightLowest30mHRBpm ?? $0.sleepHeartRateAvgBpm ?? $0.restingHeartRateBpm })
        let rmssdRef = stats(baselinePool.compactMap(\.nightLnRMSSD))
        let sdnnRef = stats(baselinePool.compactMap { sample in
            sample.nightLnSDNN ?? sample.hrvSdnAvgMs.flatMap { $0 > 0 ? log($0) : nil }
        })
        let tempRef = stats(baselinePool.compactMap(\.wristTemperatureCelsius))
        let respRef = stats(baselinePool.compactMap(\.respiratoryRateAvg))

        func deviatingMarkers(for snap: NightMarkerSnapshot) -> [String] {
            var markers: [String] = []

            // 1. FCR noturna: desvio desfavorável = acima de mu + 1.0 * sigma
            if let rhr = snap.nightRHRBpm, rhr.isFinite,
               rhrRef.count >= minimumBaselineDaysPerMarker,
               let mean = rhrRef.mean, let sd = rhrRef.stdDev {
                let z = (rhr - mean) / max(sd, 1.5)
                if z > deviationThresholdSD {
                    markers.append("FCR noturna")
                }
            }

            // 2. VFC noturna (estritamente isolada RMSSD vs SDNN): desvio desfavorável = abaixo de mu - 1.0 * sigma
            if !snap.isParasympatheticSaturation {
                if let lnRMSSD = snap.nightLnRMSSD, lnRMSSD.isFinite,
                   rmssdRef.count >= minimumBaselineDaysPerMarker,
                   let mean = rmssdRef.mean, let sd = rmssdRef.stdDev {
                    let zDrop = (mean - lnRMSSD) / max(sd, 0.05)
                    if zDrop > deviationThresholdSD {
                        markers.append("VFC (RMSSD)")
                    }
                } else if let lnSDNN = snap.nightLnSDNN, lnSDNN.isFinite,
                          sdnnRef.count >= minimumBaselineDaysPerMarker,
                          let mean = sdnnRef.mean, let sd = sdnnRef.stdDev {
                    let zDrop = (mean - lnSDNN) / max(sd, 0.05)
                    if zDrop > deviationThresholdSD {
                        markers.append("VFC (SDNN)")
                    }
                }
            }

            // 3. Temperatura do Pulso: desvio desfavorável = acima de mu + 1.0 * sigma
            if let temp = snap.wristTemperatureCelsius, temp.isFinite,
               tempRef.count >= minimumBaselineDaysPerMarker,
               let mean = tempRef.mean, let sd = tempRef.stdDev {
                let z = (temp - mean) / max(sd, 0.15)
                if z > deviationThresholdSD {
                    markers.append("Temperatura do Pulso")
                }
            }

            // 4. Frequência Respiratória: desvio desfavorável = acima de mu + 1.0 * sigma
            if let resp = snap.respiratoryRate, resp.isFinite,
               respRef.count >= minimumBaselineDaysPerMarker,
               let mean = respRef.mean, let sd = respRef.stdDev {
                let z = (resp - mean) / max(sd, 0.5)
                if z > deviationThresholdSD {
                    markers.append("Frequência Respiratória")
                }
            }

            return markers
        }

        // Avalia hoje e caminha retroativamente noite a noite enquanto houver >= 2 biomarcadores independentes alterados
        let todayMarkers = deviatingMarkers(for: todaySnapshot)
        guard todayMarkers.count >= minimumIndependentMarkers else {
            return PhysiologicalRadarResult(
                status: .stable,
                todayDeviatingMarkers: todayMarkers,
                consecutiveElevatedNights: 0,
                headline: nil,
                message: nil
            )
        }

        var consecutiveNights = 1
        var combinedMarkers = todayMarkers
        var expectedDate = targetDayStart

        for prior in sortedPrior.reversed() {
            let priorDay = calendar.startOfDay(for: prior.date)
            guard let prevExpected = calendar.date(byAdding: .day, value: -1, to: expectedDate),
                  priorDay == prevExpected else {
                break
            }

            let priorRHR = prior.nightLowest30mHRBpm ?? prior.sleepHeartRateAvgBpm ?? prior.restingHeartRateBpm
            let priorLnSDNN = prior.nightLnSDNN ?? prior.hrvSdnAvgMs.flatMap { $0 > 0 ? log($0) : nil }
            let priorSnap = NightMarkerSnapshot(
                dayKey: prior.dayKey,
                date: priorDay,
                nightRHRBpm: priorRHR,
                nightLnRMSSD: prior.nightLnRMSSD,
                nightLnSDNN: priorLnSDNN,
                wristTemperatureCelsius: prior.wristTemperatureCelsius,
                respiratoryRate: prior.respiratoryRateAvg,
                isParasympatheticSaturation: false
            )

            let priorMarkers = deviatingMarkers(for: priorSnap)
            guard priorMarkers.count >= minimumIndependentMarkers else {
                break
            }

            consecutiveNights += 1
            for marker in priorMarkers where !combinedMarkers.contains(marker) {
                combinedMarkers.append(marker)
            }
            expectedDate = priorDay
        }

        guard consecutiveNights >= minimumConsecutiveNights else {
            return PhysiologicalRadarResult(
                status: .stable,
                todayDeviatingMarkers: todayMarkers,
                consecutiveElevatedNights: consecutiveNights,
                headline: nil,
                message: nil
            )
        }

        let formattedMarkers = formatMarkersList(combinedMarkers)
        let headline = "Sinais de sobrecarga fisiológica (\(consecutiveNights) noites)"
        let message = "Sinais incomuns de sobrecarga fisiológica nos últimos \(consecutiveNights) dias (\(formattedMarkers) fora da sua faixa). Considere priorizar descanso; em caso de sintomas, procure um profissional de saúde."

        return PhysiologicalRadarResult(
            status: .elevatedLoad(markers: combinedMarkers, consecutiveNights: consecutiveNights),
            todayDeviatingMarkers: todayMarkers,
            consecutiveElevatedNights: consecutiveNights,
            headline: headline,
            message: message
        )
    }

    private static func stats(_ raw: [Double]) -> (mean: Double?, stdDev: Double?, count: Int) {
        let values = raw.filter(\.isFinite)
        guard !values.isEmpty else { return (nil, nil, 0) }
        let mean = values.reduce(0.0, +) / Double(values.count)
        let variance = values.reduce(0.0) { acc, v in
            let d = v - mean
            return acc + d * d
        } / Double(values.count)
        return (mean, sqrt(max(0.0, variance)), values.count)
    }

    private static func formatMarkersList(_ markers: [String]) -> String {
        switch markers.count {
        case 0: return ""
        case 1: return markers[0]
        case 2: return "\(markers[0]) e \(markers[1])"
        default:
            let head = markers.dropLast().joined(separator: ", ")
            return "\(head) e \(markers.last!)"
        }
    }
}
