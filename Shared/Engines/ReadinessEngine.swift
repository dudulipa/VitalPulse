import Foundation

enum ReadinessEngine {
    static func status(for score: Int?) -> ReadinessStatus {
        guard let score else { return .recover }
        if score >= 80 { return .ready }
        if score >= 55 { return .moderate }
        return .recover
    }

    static func buildBreakdown(
        summary: ComputedDaySummary?,
        rawMetrics: RawDayMetrics?,
        hasBiometricData: Bool
    ) -> ReadinessBreakdown {
        guard let summary, let raw = rawMetrics, hasBiometricData else {
            return ReadinessBreakdown(
                score: nil,
                status: .recover,
                summaryHeadline: "Sem leituras suficientes hoje para calcular a prontidão.",
                components: [],
                batteryCharged: 0,
                batteryDrained: 0,
                batteryLeft: 0
            )
        }

        let score = min(100, max(0, summary.bodyBattery.left))
        let readinessStatus = status(for: score)

        var components: [ReadinessComponentItem] = []

        // 1. Sono
        let sleepMinutes = raw.sleepSummary.totalAsleepMinutes
        let sleepScore = summary.sleepScore.score
        let sleepPoints: Int
        if let s = sleepScore {
            sleepPoints = Int(((Double(s) - 65.0) * 0.45).rounded())
        } else {
            sleepPoints = 0
        }
        let sleepDurationText = sleepMinutes > 0
            ? DurationFormatter.formatHoursMinutes(totalMinutes: sleepMinutes)
            : "Sem dados"
        let sleepDetail: String
        if let s = sleepScore {
            sleepDetail = "Nota do sono \(s)/100 • Meta \(DurationFormatter.formatHoursMinutes(totalMinutes: summary.sleepScore.targetSleepMinutes))"
        } else {
            sleepDetail = "Nenhum sono registrado na janela noturna"
        }
        components.append(
            ReadinessComponentItem(
                id: "readiness_sleep",
                title: "Sono",
                valueText: sleepDurationText,
                detailText: sleepDetail,
                pointsDelta: sleepPoints,
                status: summary.baselines.sleepMinutes.status,
                symbolName: "bed.double.fill"
            )
        )

        // 2. VFC (SDNN)
        let hrvBase = summary.baselines.hrvSdnnMs
        let hrvPoints: Int
        if let todayHRV = raw.hrvAverageMs, let mean = hrvBase.mean, mean > 0 {
            let ratio = (todayHRV - mean) / max(15.0, mean)
            hrvPoints = Int(min(12.0, max(-12.0, ratio * 18.0)).rounded())
        } else {
            hrvPoints = 0
        }
        let hrvValueText = raw.hrvAverageMs.map { "\(Int($0.rounded())) ms" } ?? "Sem dados"
        let hrvDetail: String
        if let low = hrvBase.lowerBound, let high = hrvBase.upperBound {
            hrvDetail = "Baseline 60d: \(Int(low.rounded()))–\(Int(high.rounded())) ms"
        } else {
            hrvDetail = "Baseline em calibração"
        }
        components.append(
            ReadinessComponentItem(
                id: "readiness_hrv",
                title: "VFC (SDNN)",
                valueText: hrvValueText,
                detailText: hrvDetail,
                pointsDelta: hrvPoints,
                status: hrvBase.status,
                symbolName: "waveform.path.ecg"
            )
        )

        // 3. FC no Sono / Repouso
        let usingSleepHR = raw.sleepHeartRateAvgBpm != nil
        let effectiveHR = raw.sleepHeartRateAvgBpm ?? raw.restingHeartRateBpm
        let hrBase = usingSleepHR ? summary.baselines.sleepHeartRateBpm : summary.baselines.restingHeartRateBpm
        let hrPoints: Int
        if let todayHR = effectiveHR, let mean = hrBase.mean {
            let diff = mean - todayHR // FC mais baixa que baseline favorece prontidão
            hrPoints = Int(min(8.0, max(-8.0, diff * 1.4)).rounded())
        } else {
            hrPoints = 0
        }
        let hrValueText = effectiveHR.map { "\(Int($0.rounded())) bpm" } ?? "Sem dados"
        let hrDetail: String
        if let low = hrBase.lowerBound, let high = hrBase.upperBound {
            let kind = usingSleepHR ? "FC no sono" : "FC em repouso"
            hrDetail = "\(kind) • Faixa 60d: \(Int(low.rounded()))–\(Int(high.rounded())) bpm"
        } else {
            hrDetail = "Baseline de FC em calibração"
        }
        components.append(
            ReadinessComponentItem(
                id: "readiness_hr",
                title: "FC no Sono / Repouso",
                valueText: hrValueText,
                detailText: hrDetail,
                pointsDelta: hrPoints,
                status: hrBase.status,
                symbolName: "heart.fill"
            )
        )

        // 4. Fadiga (ATL / CTL)
        let fatigue = summary.fatigue
        let fatigueStatus: MetricStatus
        let fatiguePoints: Int
        switch fatigue.level {
        case .light:
            fatigueStatus = .optimal
            fatiguePoints = 6
        case .moderate:
            fatigueStatus = .normal
            fatiguePoints = 0
        case .high:
            fatigueStatus = .high
            fatiguePoints = -6
        case .overload:
            fatigueStatus = .high
            fatiguePoints = -12
        }
        let acwrSuffix = fatigue.acwr.map { String(format: " • ACWR %.2f", $0) } ?? ""
        components.append(
            ReadinessComponentItem(
                id: "readiness_fatigue",
                title: "Fadiga (ATL / CTL)",
                valueText: String(format: "%.1f ATL", fatigue.atl7d),
                detailText: String(format: "CTL 28d: %.1f • %@%@", fatigue.ctl28d, fatigue.level.label, acwrSuffix),
                pointsDelta: fatiguePoints,
                status: fatigueStatus,
                symbolName: "flame.fill"
            )
        )

        return ReadinessBreakdown(
            score: score,
            status: readinessStatus,
            summaryHeadline: readinessStatus.headline,
            components: components,
            batteryCharged: summary.bodyBattery.charged,
            batteryDrained: summary.bodyBattery.drained,
            batteryLeft: summary.bodyBattery.left
        )
    }
}
