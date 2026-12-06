import Foundation

/// Resultado estruturado do filtro de artefatos de Lipponen & Tarvainen (2019) e cálculo de RMSSD.
struct RMSSDResult: Sendable, Codable, Equatable {
    let rmssdMs: Double?
    let lnRMSSD: Double?
    let validIntervalCount: Int
    let artifactRatio: Double
    let isHighAnomalyFlagged: Bool
    let ectopicCount: Int
    let missedBeatCount: Int
    let extraBeatCount: Int
    let longShortArtifactCount: Int

    init(
        rmssdMs: Double?,
        lnRMSSD: Double?,
        validIntervalCount: Int,
        artifactRatio: Double,
        isHighAnomalyFlagged: Bool,
        ectopicCount: Int = 0,
        missedBeatCount: Int = 0,
        extraBeatCount: Int = 0,
        longShortArtifactCount: Int = 0
    ) {
        self.rmssdMs = rmssdMs
        self.lnRMSSD = lnRMSSD
        self.validIntervalCount = validIntervalCount
        self.artifactRatio = artifactRatio
        self.isHighAnomalyFlagged = isHighAnomalyFlagged
        self.ectopicCount = ectopicCount
        self.missedBeatCount = missedBeatCount
        self.extraBeatCount = extraBeatCount
        self.longShortArtifactCount = longShortArtifactCount
    }
}

/// Motor puro (apenas Foundation) para filtragem e correção de artefatos em séries R-R pelo algoritmo
/// de **Lipponen & Tarvainen (2019)** (padrão Kubios) e cálculo de `VFC (RMSSD)`.
///
/// Regras permanentes:
/// - Separação inviolável entre `VFC (RMSSD)` e `VFC (SDNN)` em todo o pipeline.
/// - Suspensão automática sem diagnóstico médico quando `artifactRatio > 0.25` ou `< 20` diferenças válidas.
enum RMSSDEngine {
    static let minValidRRMs: Double = 300.0
    static let maxValidRRMs: Double = 2000.0
    static let minimumValidSuccessiveDifferences: Int = 20
    static let maxAcceptableArtifactRatio: Double = 0.25

    // Parâmetros de Lipponen & Tarvainen (2019)
    static let localMedianHalfWindow: Int = 5       // janela móvel de 11 batimentos [j-5...j+5]
    static let quartileHalfWindow: Int = 45         // janela móvel de 91 batimentos [j-45...j+45]
    static let alphaThresholdFactor: Double = 5.2
    static let subspaceC1: Double = 0.13
    static let subspaceC2: Double = 0.17
    static let minTh1FloorMs: Double = 30.0
    static let minTh2FloorMs: Double = 45.0

    private enum BeatArtifactClass {
        case normal
        case ectopic
        case missed
        case extra
        case extraMerged
        case longOrShort
    }

    /// Analisa uma série cronológica de batimentos (`HKHeartbeatSeriesSample`) aplicando
    /// Lipponen & Tarvainen (2019) e retorna `RMSSDResult` completo.
    static func analyze(
        beats: [(timeSinceStart: TimeInterval, precededByGap: Bool)]
    ) -> RMSSDResult {
        guard beats.count >= 2 else {
            return RMSSDResult(
                rmssdMs: nil,
                lnRMSSD: nil,
                validIntervalCount: 0,
                artifactRatio: 0.0,
                isHighAnomalyFlagged: false
            )
        }

        let ordered = beats
            .filter { $0.timeSinceStart.isFinite }
            .sorted { $0.timeSinceStart < $1.timeSinceStart }

        guard ordered.count >= 2 else {
            return RMSSDResult(
                rmssdMs: nil,
                lnRMSSD: nil,
                validIntervalCount: 0,
                artifactRatio: 0.0,
                isHighAnomalyFlagged: false
            )
        }

        // 1. Quebrar segmentos em `precededByGap == true` e filtrar limites fisiológicos grosseiros (300...2000 ms)
        var rawSegments: [[Double]] = []
        var currentSegment: [Double] = []
        var previousTime: TimeInterval?
        var totalRawIntervals: Int = 0
        var grossArtifactCount: Int = 0

        for beat in ordered {
            if beat.precededByGap {
                if !currentSegment.isEmpty {
                    rawSegments.append(currentSegment)
                    currentSegment = []
                }
                previousTime = beat.timeSinceStart
                continue
            }

            guard let prev = previousTime else {
                previousTime = beat.timeSinceStart
                continue
            }

            previousTime = beat.timeSinceStart
            let rrMs = (beat.timeSinceStart - prev) * 1000.0
            totalRawIntervals += 1

            guard rrMs.isFinite, rrMs >= minValidRRMs, rrMs <= maxValidRRMs else {
                grossArtifactCount += 1
                if !currentSegment.isEmpty {
                    rawSegments.append(currentSegment)
                    currentSegment = []
                }
                continue
            }

            currentSegment.append(rrMs)
        }

        if !currentSegment.isEmpty {
            rawSegments.append(currentSegment)
        }

        guard totalRawIntervals > 0 else {
            return RMSSDResult(
                rmssdMs: nil,
                lnRMSSD: nil,
                validIntervalCount: 0,
                artifactRatio: 0.0,
                isHighAnomalyFlagged: false
            )
        }

        // 2. Classificar e corrigir artefatos em cada segmento contínuo (Lipponen & Tarvainen 2019)
        var correctedSegments: [[Double]] = []
        correctedSegments.reserveCapacity(rawSegments.count)

        var totalFlaggedIntervals: Int = grossArtifactCount
        var ectopicEvents: Int = 0
        var missedEvents: Int = 0
        var extraEvents: Int = 0
        var longShortEvents: Int = 0

        for segment in rawSegments {
            let processed = processContinuousSegment(segment)
            correctedSegments.append(processed.correctedRR)
            totalFlaggedIntervals += processed.flaggedIntervalCount
            ectopicEvents += processed.ectopicCount
            missedEvents += processed.missedCount
            extraEvents += processed.extraCount
            longShortEvents += processed.longShortCount
        }

        let artifactRatio = min(1.0, max(0.0, Double(totalFlaggedIntervals) / Double(totalRawIntervals)))

        // 3. Calcular RMSSD apenas dentro de segmentos contínuos corrigidos (nunca cruzar lacunas)
        var squaredDiffSum: Double = 0.0
        var validDiffCount: Int = 0

        for seg in correctedSegments where seg.count >= 2 {
            for idx in 1..<seg.count {
                let prevRR = seg[idx - 1]
                let curRR = seg[idx]
                guard prevRR.isFinite, curRR.isFinite,
                      prevRR >= minValidRRMs, prevRR <= maxValidRRMs,
                      curRR >= minValidRRMs, curRR <= maxValidRRMs else {
                    continue
                }
                let diff = curRR - prevRR
                squaredDiffSum += diff * diff
                validDiffCount += 1
            }
        }

        // 4. Regra de qualidade/arritmia: suspender uso se artifactRatio > 0.25 ou < 20 diferenças válidas
        if artifactRatio > maxAcceptableArtifactRatio {
            return RMSSDResult(
                rmssdMs: nil,
                lnRMSSD: nil,
                validIntervalCount: validDiffCount,
                artifactRatio: artifactRatio,
                isHighAnomalyFlagged: true,
                ectopicCount: ectopicEvents,
                missedBeatCount: missedEvents,
                extraBeatCount: extraEvents,
                longShortArtifactCount: longShortEvents
            )
        }

        guard validDiffCount >= minimumValidSuccessiveDifferences else {
            return RMSSDResult(
                rmssdMs: nil,
                lnRMSSD: nil,
                validIntervalCount: validDiffCount,
                artifactRatio: artifactRatio,
                isHighAnomalyFlagged: false,
                ectopicCount: ectopicEvents,
                missedBeatCount: missedEvents,
                extraBeatCount: extraEvents,
                longShortArtifactCount: longShortEvents
            )
        }

        let rmssd = sqrt(squaredDiffSum / Double(validDiffCount))
        guard rmssd.isFinite, rmssd >= 0 else {
            return RMSSDResult(
                rmssdMs: nil,
                lnRMSSD: nil,
                validIntervalCount: validDiffCount,
                artifactRatio: artifactRatio,
                isHighAnomalyFlagged: false,
                ectopicCount: ectopicEvents,
                missedBeatCount: missedEvents,
                extraBeatCount: extraEvents,
                longShortArtifactCount: longShortEvents
            )
        }

        let lnVal: Double? = rmssd > 0 ? log(rmssd) : nil
        return RMSSDResult(
            rmssdMs: rmssd,
            lnRMSSD: lnVal,
            validIntervalCount: validDiffCount,
            artifactRatio: artifactRatio,
            isHighAnomalyFlagged: false,
            ectopicCount: ectopicEvents,
            missedBeatCount: missedEvents,
            extraBeatCount: extraEvents,
            longShortArtifactCount: longShortEvents
        )
    }

    /// Compatibilidade direta: retorna apenas o RMSSD em ms (ou `nil` se bloqueado/insuficiente).
    static func computeRMSSD(
        beats: [(timeSinceStart: TimeInterval, precededByGap: Bool)]
    ) -> Double? {
        analyze(beats: beats).rmssdMs
    }

    /// Agrega múltiplos resultados de séries da noite, preservando a mediana de `ln(RMSSD)`,
    /// a mediana em `ms`, a taxa média de artefatos e eventual sinalização de alta anomalia.
    static func aggregateNightResults(
        _ results: [RMSSDResult]
    ) -> (lnMedian: Double?, medianMs: Double?, averageArtifactRatio: Double?, isHighAnomalyFlagged: Bool) {
        guard !results.isEmpty else {
            return (nil, nil, nil, false)
        }
        let validMs = results.compactMap(\.rmssdMs).filter { $0.isFinite && $0 > 0 }
        let avgArtifact = results.map(\.artifactRatio).reduce(0.0, +) / Double(results.count)
        let anyHighAnomaly = results.contains(where: \.isHighAnomalyFlagged)
        let aggregated = aggregateNightRMSSD(seriesValuesMs: validMs)
        let flagged = anyHighAnomaly && validMs.isEmpty
        return (aggregated.lnMedian, aggregated.medianMs, avgArtifact, flagged)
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

    // MARK: - Núcleo Lipponen & Tarvainen (2019) por Segmento Contínuo

    private struct SegmentResult {
        let correctedRR: [Double]
        let flaggedIntervalCount: Int
        let ectopicCount: Int
        let missedCount: Int
        let extraCount: Int
        let longShortCount: Int
    }

    private static func processContinuousSegment(_ rr: [Double]) -> SegmentResult {
        let n = rr.count
        guard n >= 3 else {
            return SegmentResult(
                correctedRR: rr,
                flaggedIntervalCount: 0,
                ectopicCount: 0,
                missedCount: 0,
                extraCount: 0,
                longShortCount: 0
            )
        }

        // Passo 1: dRR_s(j), medRR(j) em [j-5...j+5], e mRR_s(j) assimétrico
        var dRRs = Array(repeating: 0.0, count: n)
        for j in 1..<n {
            dRRs[j] = rr[j] - rr[j - 1]
        }

        var medRR = Array(repeating: 0.0, count: n)
        var mRRs = Array(repeating: 0.0, count: n)
        var absDRRs = Array(repeating: 0.0, count: n)
        var absMRRs = Array(repeating: 0.0, count: n)

        for j in 0..<n {
            let lo = max(0, j - localMedianHalfWindow)
            let hi = min(n - 1, j + localMedianHalfWindow)
            let m = median(Array(rr[lo...hi]))
            medRR[j] = m
            let diff = rr[j] - m
            mRRs[j] = rr[j] < m ? (2.0 * diff) : diff
            absDRRs[j] = abs(dRRs[j])
            absMRRs[j] = abs(mRRs[j])
        }

        // Passo 2: Limiares adaptativos Th1(j) e Th2(j) via desvio quartílico local QD em janela de 91 batimentos (alpha = 5.2)
        // Com piso seguro para séries sintéticas muito estáveis e teto fisiológico para evitar mascaramento em >25% de contaminação.
        var th1 = Array(repeating: minTh1FloorMs, count: n)
        var th2 = Array(repeating: minTh2FloorMs, count: n)
        var dRR = Array(repeating: 0.0, count: n)
        var mRR = Array(repeating: 0.0, count: n)

        for j in 0..<n {
            let lo = max(0, j - quartileHalfWindow)
            let hi = min(n - 1, j + quartileHalfWindow)
            let dWindow = Array(absDRRs[lo...hi])
            let mWindow = Array(absMRRs[lo...hi])

            let qd1 = quartileDeviation(dWindow)
            let qd2 = quartileDeviation(mWindow)
            let medAbsD = median(dWindow)
            let medAbsM = median(mWindow)

            let physiologicalCap = max(120.0, 0.25 * medRR[j])
            let floorCap = max(80.0, 0.20 * medRR[j])
            let safeFloor1 = min(max(minTh1FloorMs, 1.5 * medAbsD), floorCap)
            let safeFloor2 = min(max(minTh2FloorMs, 1.5 * medAbsM), floorCap)

            th1[j] = min(max(alphaThresholdFactor * qd1, safeFloor1), physiologicalCap)
            th2[j] = min(max(alphaThresholdFactor * qd2, safeFloor2), physiologicalCap)

            dRR[j] = dRRs[j] / th1[j]
            mRR[j] = mRRs[j] / th2[j]
        }

        // Passo 3: Classificação nos subespaços S1 (ectópicos) e S2 (longos/curtos: omitidos e extras)
        var labels = Array(repeating: BeatArtifactClass.normal, count: n)
        var ectopicCount = 0
        var missedCount = 0
        var extraCount = 0
        var longShortCount = 0

        // 3A. Subespaço S1 — Batimentos ectópicos (classificados primeiro para evitar confusão com S2)
        for j in 1..<n {
            let s11 = dRR[j]
            guard abs(s11) > 1.0 else { continue }

            let prevD = dRR[j - 1]
            let nextD = (j + 1 < n) ? dRR[j + 1] : 0.0
            let s12 = s11 > 0 ? max(prevD, nextD) : min(prevD, nextD)

            let isPositiveEctopic = (s11 > 1.0) && (s12 < -subspaceC1 * s11 - subspaceC2)
            let isNegativeEctopic = (s11 < -1.0) && (s12 > -subspaceC1 * s11 + subspaceC2)

            if isPositiveEctopic || isNegativeEctopic {
                if labels[j] == .normal {
                    ectopicCount += 1
                }
                labels[j] = .ectopic
                labels[j - 1] = .ectopic
            }
        }

        // 3B. Subespaço S2 — Batimentos omitidos (longos), extras (curtos) e outros desvios longos/curtos
        var j = 0
        while j < n {
            guard labels[j] == .normal else {
                j += 1
                continue
            }

            let s21 = dRR[j]
            let next1 = (j + 1 < n) ? dRR[j + 1] : 0.0
            let next2 = (j + 2 < n) ? dRR[j + 2] : 0.0
            let s22 = s21 > 0 ? min(next1, next2) : max(next1, next2)

            let isLongCandidate = (s21 > 1.0 && s22 < -subspaceC1 * s21 - subspaceC2) || (mRR[j] > 1.0 && abs(s21) > 1.0)
            let isShortCandidate = (s21 < -1.0 && s22 > -subspaceC1 * s21 + subspaceC2) || (mRR[j] < -1.0 && abs(s21) > 1.0)

            if isLongCandidate {
                if abs((rr[j] / 2.0) - medRR[j]) < th2[j] {
                    labels[j] = .missed
                    missedCount += 1
                } else {
                    labels[j] = .longOrShort
                    longShortCount += 1
                }
                j += 1
            } else if isShortCandidate {
                if j + 1 < n,
                   labels[j + 1] == .normal,
                   abs((rr[j] + rr[j + 1]) - medRR[j]) < th2[j] {
                    labels[j] = .extra
                    labels[j + 1] = .extraMerged
                    extraCount += 1
                    j += 2
                } else {
                    labels[j] = .longOrShort
                    longShortCount += 1
                    j += 1
                }
            } else {
                j += 1
            }
        }

        // Passo 4: Correção estrutural conforme classificação (L&T 2019)
        // - Ectópicos e longos/curtos genéricos: interpolação linear entre vizinhos normais adjacentes
        // - Batimentos omitidos (.missed): dividir RR(j) em 2 metades iguais
        // - Batimentos extras (.extra + .extraMerged): fundir RR(j) + RR(j+1)
        var interpolatedRR = rr
        var idx = 0
        while idx < n {
            if labels[idx] == .ectopic || labels[idx] == .longOrShort {
                let runStart = idx
                while idx < n && (labels[idx] == .ectopic || labels[idx] == .longOrShort) {
                    idx += 1
                }
                let runEnd = idx - 1
                let leftVal = runStart > 0 && labels[runStart - 1] == .normal ? rr[runStart - 1] : nil
                let rightVal = (runEnd + 1 < n) && labels[runEnd + 1] == .normal ? rr[runEnd + 1] : nil
                let runCount = runEnd - runStart + 1

                for offset in 0..<runCount {
                    let targetIdx = runStart + offset
                    if let l = leftVal, let r = rightVal {
                        let frac = Double(offset + 1) / Double(runCount + 1)
                        interpolatedRR[targetIdx] = l + (r - l) * frac
                    } else if let l = leftVal {
                        interpolatedRR[targetIdx] = l
                    } else if let r = rightVal {
                        interpolatedRR[targetIdx] = r
                    } else {
                        interpolatedRR[targetIdx] = medRR[targetIdx]
                    }
                }
            } else {
                idx += 1
            }
        }

        var corrected: [Double] = []
        corrected.reserveCapacity(n)
        var flaggedIntervalCount = 0

        var k = 0
        while k < n {
            switch labels[k] {
            case .normal:
                corrected.append(interpolatedRR[k])
                k += 1
            case .ectopic, .longOrShort:
                flaggedIntervalCount += 1
                corrected.append(interpolatedRR[k])
                k += 1
            case .missed:
                flaggedIntervalCount += 1
                let half = rr[k] / 2.0
                corrected.append(half)
                corrected.append(half)
                k += 1
            case .extra:
                flaggedIntervalCount += 1
                if k + 1 < n && labels[k + 1] == .extraMerged {
                    corrected.append(rr[k] + rr[k + 1])
                    k += 2
                } else {
                    corrected.append(medRR[k])
                    k += 1
                }
            case .extraMerged:
                k += 1
            }
        }

        return SegmentResult(
            correctedRR: corrected,
            flaggedIntervalCount: flaggedIntervalCount,
            ectopicCount: ectopicCount,
            missedCount: missedCount,
            extraCount: extraCount,
            longShortCount: longShortCount
        )
    }

    // MARK: - Estatística Robusta Pura

    private static func median(_ values: [Double]) -> Double {
        let sorted = values.filter(\.isFinite).sorted()
        guard !sorted.isEmpty else { return 0.0 }
        let mid = sorted.count / 2
        if sorted.count % 2 == 1 {
            return sorted[mid]
        }
        return (sorted[mid - 1] + sorted[mid]) / 2.0
    }

    /// Desvio quartílico `QD = (Q3 - Q1) / 2` usando quantis lineares (tipo R-7).
    private static func quartileDeviation(_ values: [Double]) -> Double {
        let sorted = values.filter(\.isFinite).sorted()
        guard sorted.count >= 2 else { return 0.0 }
        let q1 = quantile(sorted: sorted, p: 0.25)
        let q3 = quantile(sorted: sorted, p: 0.75)
        return max(0.0, (q3 - q1) / 2.0)
    }

    private static func quantile(sorted: [Double], p: Double) -> Double {
        guard !sorted.isEmpty else { return 0.0 }
        if sorted.count == 1 { return sorted[0] }
        let idx = p * Double(sorted.count - 1)
        let lo = Int(floor(idx))
        let hi = min(sorted.count - 1, lo + 1)
        let frac = idx - Double(lo)
        return sorted[lo] * (1.0 - frac) + sorted[hi] * frac
    }
}
