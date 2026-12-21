import Foundation

/// Bateria com que o dia anterior terminou ("carry-over"), sempre pelo motor completo.
///
/// Causa raiz da "Bateria 99% no boot": no 1º acesso do dia o resumo de ontem nunca estava no cache
/// (só dias fechados são salvos) e a bateria inicial caía na estimativa grosseira de
/// `fetchBaselineHistory`, que satura perto de 100. Aqui ontem (mais um dia de aquecimento) é
/// recalculado de forma determinística antes de hoje, sem depender de o usuário abrir "Ontem".
struct BatteryCarryOverResolver: Sendable {
    /// Ontem + 1 dia de aquecimento; o mais antigo parte do nível padrão quando nada está no cache.
    static let warmUpDays = 2
    private static let historyDays = 60

    struct Resolution: Sendable {
        let endingLevel: Int?
        /// Baselines refeitas pelo motor completo (substituem a estimativa grosseira no histórico).
        let recomputedSamples: [DailyBaselineSample]
        /// `false` = o dia anterior não pôde ser lido (diferente de "não tem saldo"): o que for calculado com isso
        /// não pode ir para o cache.
        let isReliable: Bool
    }

    let source: any HealthDataSource
    /// `nil` quando o disco está desligado (cenários mock especiais): recalcula a cada carga.
    let cache: DailySummaryCache?
    let isMock: Bool
    let targetSleepMinutes: Int
    let allowAwakeMicroRecharge: Bool
    let userGoalsMaxHeartRateBpm: Int?
    let now: Date
    let calendar: Calendar
    /// `false` = o histórico não pôde ser lido: os dias refeitos sairiam sem baseline, então nada vai para o cache.
    var historyIsComplete = true

    func resolve(before dayStart: Date, history: [String: DailyBaselineSample]) async -> Resolution {
        var pendingDays: [Date] = []
        var level: Int?
        var cursor = calendar.startOfDay(for: dayStart)
        for _ in 0..<Self.warmUpDays {
            let previous = calendar.addingDays(-1, to: cursor)
            if let cached = cache?.loadComputedSummary(for: previous, isMock: isMock, referenceNow: now, calendar: calendar) {
                level = Self.endingLevel(of: cached)
                break
            }
            pendingDays.insert(previous, at: 0)
            cursor = previous
        }

        var knownHistory = history
        var recomputed: [DailyBaselineSample] = []
        for day in pendingDays {
            let raw = await source.fetchRawMetrics(for: day)
            // Cancelado ou Saúde inacessível: sem carry-over confiável (e nada vai para o disco).
            guard !Task.isCancelled, !raw.hasCoreDataAccessErrors else {
                return Resolution(endingLevel: nil, recomputedSamples: recomputed, isReliable: false)
            }
            let dayHistory = Self.history(before: day, from: knownHistory, calendar: calendar)
            let summary = BiometricPipeline.compute(
                rawMetrics: raw,
                history: dayHistory,
                previousDayEndingBattery: level,
                isMock: isMock,
                targetSleepMinutes: targetSleepMinutes,
                allowAwakeMicroRecharge: allowAwakeMicroRecharge,
                userGoalsMaxHeartRateBpm: userGoalsMaxHeartRateBpm,
                cachedHistoryDaysCount: dayHistory.count,
                now: now,
                calendar: calendar
            )
            let sample = DailyBaselineSample.make(from: raw, summary: summary, calendar: calendar)
            // Cancelado durante a conta: as metas podem ter mudado e o cache, sido limpo.
            if historyIsComplete, !Task.isCancelled {
                cache?.saveComputedSummary(summary, referenceNow: now, calendar: calendar)
                cache?.saveBaselineSamples([sample], isMock: isMock, referenceNow: now, calendar: calendar)
            }
            knownHistory[sample.dayKey] = sample
            recomputed.append(sample)
            level = Self.endingLevel(of: summary)
        }
        return Resolution(endingLevel: level, recomputedSamples: recomputed, isReliable: historyIsComplete)
    }

    /// Dia sem sono nem FC (relógio na gaveta) não vira saldo: hoje parte da estimativa pela nota do sono.
    private static func endingLevel(of summary: ComputedDaySummary) -> Int? {
        summary.hasBatterySignal ? summary.bodyBattery.left : nil
    }

    /// Mesma janela que o AppState usa para o dia-alvo: 60 dias anteriores, do mais antigo ao mais recente.
    private static func history(
        before day: Date,
        from samples: [String: DailyBaselineSample],
        calendar: Calendar
    ) -> [DailyBaselineSample] {
        stride(from: historyDays, through: 1, by: -1).compactMap { offset in
            samples[DayKey.string(for: calendar.addingDays(-offset, to: day), calendar: calendar)]
        }
    }
}
