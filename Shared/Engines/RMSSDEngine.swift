import Foundation

/// Motor puro (apenas Foundation) para cálculo fisiológico de RMSSD a partir de batimentos
/// individuais (`HKHeartbeatSeriesSample` / Fase 3).
enum RMSSDEngine {
    static let minValidRRMs: Double = 300.0
    static let maxValidRRMs: Double = 2000.0
    static let maxRelativeSuccessiveChange: Double = 0.20
    static let minimumValidSuccessiveDifferences: Int = 20

    /// Calcula o RMSSD em milissegundos a partir de uma sequência de batimentos.
    ///
    /// Regras estritas:
    /// - Percorre os batimentos em ordem cronológica; quando `precededByGap == true`, quebra a sequência
    ///   (jamais calcula intervalo RR atravessando lacuna).
    /// - Descarta qualquer intervalo RR fora da faixa fisiológica `300...2000 ms` e quebra a sequência adjacente.
    /// - Entre intervalos RR consecutivos válidos, descarta diferenças sucessivas com variação `> 20%`
    ///   (`abs(rr[i] - rr[i-1]) / rr[i-1] > 0.20`).
    /// - Exige pelo menos `20` diferenças sucessivas válidas; caso contrário retorna `nil`.
    static func computeRMSSD(
        beats: [(timeSinceStart: TimeInterval, precededByGap: Bool)]
    ) -> Double? {
        guard beats.count >= 2 else { return nil }

        let ordered = beats.sorted { lhs, rhs in
            lhs.timeSinceStart < rhs.timeSinceStart
        }

        var previousBeatTime: TimeInterval?
        var previousValidRRMs: Double?
        var squaredDiffSum: Double = 0.0
        var validDiffCount: Int = 0

        for beat in ordered {
            let currentTime = beat.timeSinceStart
            guard currentTime.isFinite else {
                previousBeatTime = nil
                previousValidRRMs = nil
                continue
            }

            if beat.precededByGap {
                // Quebra estrita de sequência: não calcula RR atravessando a lacuna.
                previousBeatTime = currentTime
                previousValidRRMs = nil
                continue
            }

            guard let prevTime = previousBeatTime else {
                previousBeatTime = currentTime
                previousValidRRMs = nil
                continue
            }

            previousBeatTime = currentTime
            let rrMs = (currentTime - prevTime) * 1000.0

            // Faixa fisiológica estrita: 300...2000 ms (quebra sequência adjacente se fora)
            guard rrMs.isFinite, rrMs >= minValidRRMs, rrMs <= maxValidRRMs else {
                previousValidRRMs = nil
                continue
            }

            if let prevRR = previousValidRRMs {
                let diff = rrMs - prevRR
                let relativeChange = abs(diff) / prevRR
                if relativeChange <= maxRelativeSuccessiveChange {
                    squaredDiffSum += diff * diff
                    validDiffCount += 1
                }
            }

            previousValidRRMs = rrMs
        }

        guard validDiffCount >= minimumValidSuccessiveDifferences else {
            return nil
        }

        let meanSquaredDiff = squaredDiffSum / Double(validDiffCount)
        let rmssd = sqrt(meanSquaredDiff)
        guard rmssd.isFinite, rmssd >= 0 else {
            return nil
        }
        return rmssd
    }

    /// Agrega múltiplos valores de RMSSD obtidos durante a janela de sono de uma noite,
    /// retornando a mediana de `ln(RMSSD)` e a mediana em `ms`.
    static func aggregateNightRMSSD(
        seriesValuesMs: [Double]
    ) -> (lnMedian: Double?, medianMs: Double?) {
        let valid = seriesValuesMs.filter { $0.isFinite && $0 > 0 }
        guard !valid.isEmpty else { return (nil, nil) }
        let lnValues = valid.map { log($0) }
        return (NightRecoveryMetrics.median(lnValues), NightRecoveryMetrics.median(valid))
    }
}
