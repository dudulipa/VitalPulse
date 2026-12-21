import Foundation

// MARK: - Nap Session & Pure Sleep Episode Classifier (Foundation-only)

/// Sessão de cochilo diurno/vespertino separada explicitamente do Sono Principal noturno.
struct NapSession: Sendable, Codable, Identifiable, Equatable {
    let id: UUID
    let startDate: Date
    let endDate: Date
    let durationMinutes: Int
    let batteryGain: Int
    let averageHR: Double?
    let isMock: Bool

    init(
        id: UUID? = nil,
        startDate: Date,
        endDate: Date,
        durationMinutes: Int,
        batteryGain: Int = 0,
        averageHR: Double? = nil,
        isMock: Bool = false
    ) {
        self.id = id ?? Self.stableID(startDate: startDate)
        self.startDate = startDate
        self.endDate = endDate
        self.durationMinutes = max(0, durationMinutes)
        self.batteryGain = max(0, batteryGain)
        self.averageHR = averageHR
        self.isMock = isMock
    }

    /// O mesmo cochilo tem o mesmo id a cada recarga: com um UUID novo, tela e snapshot viam "mudança" toda vez.
    private static func stableID(startDate: Date) -> UUID {
        let seconds = UInt64(max(0.0, startDate.timeIntervalSince1970)) & 0xFFFF_FFFF_FFFF
        return UUID(uuidString: String(format: "00000000-0000-4000-8000-%012llx", seconds)) ?? UUID()
    }

    var formattedDuration: String {
        DurationFormatter.formatHoursMinutes(totalMinutes: durationMinutes)
    }

    func withBatteryGain(_ gain: Int) -> NapSession {
        NapSession(
            id: id,
            startDate: startDate,
            endDate: endDate,
            durationMinutes: durationMinutes,
            batteryGain: max(0, gain),
            averageHR: averageHR,
            isMock: isMock
        )
    }
}

/// Estágio bruto de uma amostra de sono independente de HealthKit (permite testes 100% puros em `Shared/`).
enum RawSleepSampleStage: String, Sendable, Codable, Equatable {
    case rem
    case core
    case deep
    case unspecified
    case awake
    case inBed

    var isAsleep: Bool {
        switch self {
        case .rem, .core, .deep, .unspecified:
            return true
        case .awake, .inBed:
            return false
        }
    }

    var blockStage: SleepBlockStage? {
        switch self {
        case .rem: return .rem
        case .core: return .core
        case .deep: return .deep
        case .unspecified: return .unspecified
        case .awake, .inBed: return nil
        }
    }
}

/// Amostra bruta de sono normalizada para classificação pura entre Sono Principal e Cochilos.
struct SleepSampleInput: Sendable, Equatable {
    let startDate: Date
    let endDate: Date
    let stage: RawSleepSampleStage
    let isWatchSource: Bool

    init(
        startDate: Date,
        endDate: Date,
        stage: RawSleepSampleStage,
        isWatchSource: Bool = true
    ) {
        self.startDate = startDate
        self.endDate = endDate
        self.stage = stage
        self.isWatchSource = isWatchSource
    }
}

struct SleepStageSegment: Sendable, Equatable {
    let startDate: Date
    let endDate: Date
    let stage: SleepBlockStage
}

struct SleepEpisodeClassification: Sendable, Equatable {
    let primarySummary: RawSleepSummary
    let primaryAsleepIntervals: [(Date, Date)]
    let primaryStageSegments: [SleepStageSegment]
    let naps: [NapSession]
    let napIntervals: [(Date, Date)]
    /// Sono que começa hoje e pertence a amanhã.
    var nextNightIntervals: [(Date, Date)] = []

    static func == (lhs: SleepEpisodeClassification, rhs: SleepEpisodeClassification) -> Bool {
        lhs.primarySummary == rhs.primarySummary
            && lhs.naps == rhs.naps
            && lhs.primaryStageSegments == rhs.primaryStageSegments
            && lhs.primaryAsleepIntervals.count == rhs.primaryAsleepIntervals.count
            && lhs.napIntervals.count == rhs.napIntervals.count
    }

    static let empty = SleepEpisodeClassification(
        primarySummary: .empty,
        primaryAsleepIntervals: [],
        primaryStageSegments: [],
        naps: [],
        napIntervals: []
    )
}

/// Classificador puro (`Foundation` apenas) que separa explicitamente:
/// - **Sono Principal** (maior episódio noturno/matutino na janela do dia), e
/// - **Cochilos (`[NapSession]`)**: qualquer episódio de sono com duração `>= 15 min` separado do sono
///   principal por `>= 60 min`, unindo micro-interrupções `< 15 min` dentro do mesmo episódio,
///   aceitando tanto estágios detalhados (`core`/`rem`/`deep`) quanto `asleepUnspecified`,
///   e ignorando `inBed` puro sem sono.
enum SleepEpisodeClassifier {
    static let microInterruptionMaxSeconds: TimeInterval = 15.0 * 60.0      // < 15 min une ao mesmo episódio
    static let napMinimumDurationMinutes: Int = 15                           // >= 15 min
    static let napMinimumSeparationSeconds: TimeInterval = 60.0 * 60.0       // >= 60 min do sono principal
    static let napMaximumDurationMinutes: Int = 240                          // até 4h para evitar confundir sono da noite seguinte
    /// Quanto depois da meia-noite olhar para reconhecer o sono da noite seguinte. Quem busca as amostras usa o mesmo valor.
    static let nextNightLookaheadSeconds: TimeInterval = 90.0 * 60.0

    private struct EpisodeCluster {
        var asleepIntervals: [(Date, Date)]
        var startDate: Date { asleepIntervals.first?.0 ?? .distantPast }
        var endDate: Date { asleepIntervals.last?.1 ?? .distantPast }
        var asleepMinutes: Int { SleepEpisodeClassifier.durationMinutes(of: asleepIntervals) }
    }

    static func classify(
        samples: [SleepSampleInput],
        dayStart: Date,
        dayEnd: Date,
        heartRateSamples: [TimedMetricSample] = [],
        isMock: Bool = false,
        calendar: Calendar = .current
    ) -> SleepEpisodeClassification {
        guard !samples.isEmpty else { return .empty }

        let previousDay = calendar.date(byAdding: .day, value: -1, to: dayStart)
            ?? dayStart.addingTimeInterval(-86_400)
        let queryStart = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: previousDay)
            ?? dayStart.addingTimeInterval(-6 * 3600)
        let nextDayStart = calendar.date(byAdding: .day, value: 1, to: dayStart)
            ?? dayStart.addingTimeInterval(86_400)
        // Passa um pouco da meia-noite para enxergar se o fim da noite de hoje já é o sono de amanhã.
        let queryEnd = max(dayEnd, nextDayStart).addingTimeInterval(nextNightLookaheadSeconds)

        let (selectedSamples, sourceDescription) = prioritizedSamples(samples)

        // Clampeia amostras à janela útil
        var rawByStage: [RawSleepSampleStage: [(Date, Date)]] = [:]
        for sample in selectedSamples {
            let clampedStart = max(sample.startDate, queryStart)
            let clampedEnd = min(sample.endDate, queryEnd)
            guard clampedEnd > clampedStart else { continue }
            rawByStage[sample.stage, default: []].append((clampedStart, clampedEnd))
        }
        let awakeIntervals = mergedIntervals(rawByStage[.awake] ?? [])
        let inBedIntervals = rawByStage[.inBed] ?? []

        // Cada minuto conta em um lugar só: acordado sai do sono, e o sono sem estágio cede ao detalhado.
        var claimed = awakeIntervals
        func claim(_ stage: RawSleepSampleStage) -> [(Date, Date)] {
            let free = subtracting(claimed, from: mergedIntervals(rawByStage[stage] ?? []))
            claimed = mergedIntervals(claimed + free)
            return free
        }
        let deepIntervals = claim(.deep)
        let remIntervals = claim(.rem)
        let coreIntervals = claim(.core)
        let unspecifiedIntervals = claim(.unspecified)

        let stageSegments: [(SleepBlockStage, [(Date, Date)])] = [
            (.deep, deepIntervals), (.rem, remIntervals), (.core, coreIntervals), (.unspecified, unspecifiedIntervals)
        ]
        let allStageSegments: [SleepStageSegment] = stageSegments
            .flatMap { stage, intervals in
                intervals.map { SleepStageSegment(startDate: $0.0, endDate: $0.1, stage: stage) }
            }
            .sorted { $0.startDate < $1.startDate }

        let mergedAsleep = mergedIntervals(deepIntervals + remIntervals + coreIntervals + unspecifiedIntervals)

        // Ignora `inBed` puro sem sono: se não há intervalos dormindo, não cria cochilo nem sono válido
        guard !mergedAsleep.isEmpty else {
            let overnightEnd = calendar.date(bySettingHour: 14, minute: 0, second: 0, of: dayStart)
                ?? dayStart.addingTimeInterval(14 * 3600)
            let overnightInBed = clipIntervals(inBedIntervals, start: queryStart, end: overnightEnd)
            let inBedMins = mergedDurationMinutes(overnightInBed)
            let summary = RawSleepSummary(
                totalAsleepMinutes: 0,
                remMinutes: 0,
                coreMinutes: 0,
                deepMinutes: 0,
                unspecifiedMinutes: 0,
                awakeMinutes: mergedDurationMinutes(clipIntervals(awakeIntervals, start: queryStart, end: overnightEnd)),
                inBedMinutes: inBedMins,
                bedtimeStart: overnightInBed.map(\.0).min(),
                wakeTimeEnd: overnightInBed.map(\.1).max(),
                selectedSourceDescription: sourceDescription,
                rawSampleCount: selectedSamples.count
            )
            return SleepEpisodeClassification(
                primarySummary: summary,
                primaryAsleepIntervals: [],
                primaryStageSegments: [],
                naps: [],
                napIntervals: []
            )
        }

        // Sono que já vinha de antes das 18:00 da véspera (turno da noite) foi contado no dia anterior.
        let startedBeforeWindow = selectedSamples.contains {
            $0.stage.isAsleep && $0.startDate < queryStart && $0.endDate > queryStart
        }
        let clusters = episodes(from: mergedAsleep).filter { !startedBeforeWindow || $0.startDate > queryStart }

        // Identifica janela do Sono Principal (noturno/matutino)
        let primaryCutoff = calendar.date(bySettingHour: 14, minute: 0, second: 0, of: dayStart)
            ?? dayStart.addingTimeInterval(14 * 3600)
        // 18:00 é onde começa a janela de sono do dia seguinte: o mesmo corte dos dois lados evita contar um sono duas vezes.
        let lateEveningCutoff = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: dayStart)
            ?? dayStart.addingTimeInterval(18 * 3600)
        let nearMidnightCutoff = calendar.date(bySettingHour: 23, minute: 30, second: 0, of: dayStart)
            ?? dayStart.addingTimeInterval(23.5 * 3600)

        // O sono pertence ao dia em que a pessoa acorda. Saem daqui o episódio que começa à noite e passa de 23:30 e os
        // que vêm logo antes dele (< 60 min): amanhã eles entram no mesmo sono principal.
        var nextNightIndices: Set<Int> = []
        for idx in clusters.indices.reversed() where clusters[idx].startDate >= lateEveningCutoff {
            let leadsIntoNextNight = nextNightIndices.contains(idx + 1)
                && clusters[idx + 1].startDate.timeIntervalSince(clusters[idx].endDate) < napMinimumSeparationSeconds
            if clusters[idx].endDate >= nearMidnightCutoff || leadsIntoNextNight {
                nextNightIndices.insert(idx)
            }
        }

        // Candidatos ao sono principal: episódios cuja maior parte ocorre na janela noturna/matutina
        // (começam antes das 11:00 OU terminam antes das 14:00 OU duram > 4h).
        let morningStartLimit = calendar.date(bySettingHour: 11, minute: 0, second: 0, of: dayStart)
            ?? dayStart.addingTimeInterval(11 * 3600)
        // Um cochilo no começo da noite de ontem não vira o "sono principal" de hoje quando a noite não foi registrada.
        let previousNearMidnight = calendar.date(bySettingHour: 23, minute: 30, second: 0, of: previousDay)
            ?? dayStart.addingTimeInterval(-30 * 60)
        let overnightCandidateIndices = clusters.indices.filter { idx in
            let c = clusters[idx]
            guard !nextNightIndices.contains(idx), c.endDate >= previousNearMidnight else { return false }
            return c.startDate < morningStartLimit
                || c.endDate <= primaryCutoff
                || c.asleepMinutes > napMaximumDurationMinutes
        }

        var primaryClusterIndices: Set<Int> = []
        if let anchorIdx = overnightCandidateIndices.max(by: { lhs, rhs in
            if clusters[lhs].asleepMinutes != clusters[rhs].asleepMinutes {
                return clusters[lhs].asleepMinutes < clusters[rhs].asleepMinutes
            }
            return clusters[lhs].startDate > clusters[rhs].startDate
        }) {
            primaryClusterIndices.insert(anchorIdx)
            // Une episódios adjacentes separados por < 60 min do sono principal (ex.: despertar no meio da noite)
            var changed = true
            while changed {
                changed = false
                let curStart = primaryClusterIndices.map { clusters[$0].startDate }.min() ?? clusters[anchorIdx].startDate
                let curEnd = primaryClusterIndices.map { clusters[$0].endDate }.max() ?? clusters[anchorIdx].endDate
                for idx in clusters.indices where !primaryClusterIndices.contains(idx) && !nextNightIndices.contains(idx) {
                    let c = clusters[idx]
                    let distBefore = curStart.timeIntervalSince(c.endDate)
                    let distAfter = c.startDate.timeIntervalSince(curEnd)
                    let separation = max(distBefore, distAfter)
                    if separation < napMinimumSeparationSeconds {
                        primaryClusterIndices.insert(idx)
                        changed = true
                    }
                }
            }
        }

        let primaryIntervals: [(Date, Date)] = mergedIntervals(
            primaryClusterIndices.sorted().flatMap { clusters[$0].asleepIntervals }
        )
        let primaryStart = primaryIntervals.map(\.0).min()
        let primaryEnd = primaryIntervals.map(\.1).max()

        // Qualquer episódio restante >= 15 min, separado >= 60 min do sono principal e dentro do dia -> NapSession
        var naps: [NapSession] = []
        var napAsleepIntervals: [(Date, Date)] = []

        for idx in clusters.indices where !primaryClusterIndices.contains(idx) && !nextNightIndices.contains(idx) {
            let cluster = clusters[idx]
            let mins = cluster.asleepMinutes
            guard mins >= napMinimumDurationMinutes else { continue }
            guard cluster.endDate > dayStart else { continue }

            // Garante separação >= 60 min em relação ao sono principal (quando existir)
            if let pStart = primaryStart, let pEnd = primaryEnd {
                let separation: TimeInterval
                if cluster.startDate >= pEnd {
                    separation = cluster.startDate.timeIntervalSince(pEnd)
                } else if pStart >= cluster.endDate {
                    separation = pStart.timeIntervalSince(cluster.endDate)
                } else {
                    separation = 0.0
                }
                guard separation >= napMinimumSeparationSeconds else { continue }
            }

            let napHRValues = heartRateSamples
                .filter { $0.isPlausibleHeartRate && $0.date >= cluster.startDate && $0.date <= cluster.endDate }
                .map(\.value)
            let avgHR: Double? = napHRValues.isEmpty
                ? nil
                : (napHRValues.reduce(0.0, +) / Double(napHRValues.count))

            naps.append(
                NapSession(
                    startDate: cluster.startDate,
                    endDate: cluster.endDate,
                    durationMinutes: mins,
                    batteryGain: 0,
                    averageHR: avgHR,
                    isMock: isMock
                )
            )
            napAsleepIntervals.append(contentsOf: cluster.asleepIntervals)
        }

        naps.sort { $0.startDate < $1.startDate }
        let mergedNapIntervals = mergedIntervals(napAsleepIntervals)

        // Recorta estágios e `awake`/`inBed` exclusivamente para a janela do Sono Principal
        let primarySummary: RawSleepSummary
        let primaryStageSegments: [SleepStageSegment]

        if let pStart = primaryStart, let pEnd = primaryEnd {
            let boundStart = pStart.addingTimeInterval(-30 * 60)
            let boundEnd = pEnd.addingTimeInterval(30 * 60)

            let pRem = clipIntervals(remIntervals, start: pStart, end: pEnd)
            let pCore = clipIntervals(coreIntervals, start: pStart, end: pEnd)
            let pDeep = clipIntervals(deepIntervals, start: pStart, end: pEnd)
            let pUnspec = clipIntervals(unspecifiedIntervals, start: pStart, end: pEnd)
            let pAwake = clipIntervals(awakeIntervals, start: pStart, end: pEnd)
            let pInBed = clipIntervals(inBedIntervals, start: boundStart, end: boundEnd)

            primaryStageSegments = allStageSegments.compactMap { seg in
                let s = max(seg.startDate, pStart)
                let e = min(seg.endDate, pEnd)
                guard e > s else { return nil }
                return SleepStageSegment(startDate: s, endDate: e, stage: seg.stage)
            }

            primarySummary = RawSleepSummary(
                totalAsleepMinutes: durationMinutes(of: primaryIntervals),
                remMinutes: mergedDurationMinutes(pRem),
                coreMinutes: mergedDurationMinutes(pCore),
                deepMinutes: mergedDurationMinutes(pDeep),
                unspecifiedMinutes: mergedDurationMinutes(pUnspec),
                awakeMinutes: mergedDurationMinutes(pAwake),
                inBedMinutes: mergedDurationMinutes(pInBed),
                bedtimeStart: pStart,
                wakeTimeEnd: pEnd,
                selectedSourceDescription: sourceDescription,
                rawSampleCount: selectedSamples.count
            )
        } else {
            primaryStageSegments = []
            primarySummary = RawSleepSummary(
                totalAsleepMinutes: 0,
                remMinutes: 0,
                coreMinutes: 0,
                deepMinutes: 0,
                unspecifiedMinutes: 0,
                awakeMinutes: 0,
                inBedMinutes: 0,
                bedtimeStart: nil,
                wakeTimeEnd: nil,
                selectedSourceDescription: sourceDescription,
                rawSampleCount: selectedSamples.count
            )
        }

        return SleepEpisodeClassification(
            primarySummary: primarySummary,
            primaryAsleepIntervals: primaryIntervals,
            primaryStageSegments: primaryStageSegments,
            naps: naps,
            napIntervals: mergedNapIntervals,
            nextNightIntervals: nextNightIndices.sorted().flatMap { clusters[$0].asleepIntervals }
        )
    }

    // MARK: - Fontes e episódios

    /// O Watch (com estágios) vale onde gravou sono. Outra fonte só completa episódio que ele não viu ou viu menos da
    /// metade (sem bateria, fora do pulso), e só nos minutos descobertos: nunca dois registros do mesmo minuto.
    private static func prioritizedSamples(
        _ samples: [SleepSampleInput]
    ) -> (samples: [SleepSampleInput], sourceDescription: String) {
        func asleep(_ list: [SleepSampleInput]) -> [(Date, Date)] {
            mergedIntervals(list.filter(\.stage.isAsleep).map { ($0.startDate, $0.endDate) })
        }
        let watchSamples = samples.filter(\.isWatchSource)
        let watchEpisodes = episodes(from: asleep(watchSamples)).map { ($0.startDate, $0.endDate) }
        guard !watchEpisodes.isEmpty else { return (samples, "Todas as fontes (fallback)") }

        let otherAsleep = samples.filter { !$0.isWatchSource && $0.stage.isAsleep }
        let missedEpisodes = episodes(from: asleep(otherAsleep)).filter { episode in
            let uncovered = subtracting(watchEpisodes, from: [(episode.startDate, episode.endDate)])
            return seconds(of: uncovered) > 0.5 * episode.endDate.timeIntervalSince(episode.startDate)
        }
        guard !missedEpisodes.isEmpty else { return (watchSamples, "Apple Watch (prioritário)") }

        let filler = otherAsleep
            .filter { sample in missedEpisodes.contains { sample.startDate < $0.endDate && sample.endDate > $0.startDate } }
            .flatMap { sample in
                subtracting(watchEpisodes, from: [(sample.startDate, sample.endDate)]).map {
                    SleepSampleInput(startDate: $0.0, endDate: $0.1, stage: sample.stage, isWatchSource: false)
                }
            }
        return (watchSamples + filler, "Apple Watch + outras fontes")
    }

    /// Agrupa intervalos dormindo em episódios, unindo micro-interrupções < 15 min.
    private static func episodes(from mergedAsleep: [(Date, Date)]) -> [EpisodeCluster] {
        var clusters: [EpisodeCluster] = []
        for interval in mergedAsleep {
            if let lastIdx = clusters.indices.last,
               interval.0.timeIntervalSince(clusters[lastIdx].endDate) < microInterruptionMaxSeconds {
                clusters[lastIdx].asleepIntervals.append(interval)
            } else {
                clusters.append(EpisodeCluster(asleepIntervals: [interval]))
            }
        }
        return clusters
    }

    // MARK: - Interval Helpers

    /// Partes de `intervals` fora de `cuts` (os dois já mesclados e em ordem).
    static func subtracting(_ cuts: [(Date, Date)], from intervals: [(Date, Date)]) -> [(Date, Date)] {
        var pieces: [(Date, Date)] = []
        for interval in intervals {
            var cursor = interval.0
            for cut in cuts where cut.1 > cursor && cut.0 < interval.1 {
                if cut.0 > cursor { pieces.append((cursor, cut.0)) }
                cursor = cut.1
            }
            if cursor < interval.1 { pieces.append((cursor, interval.1)) }
        }
        return pieces
    }

    static func mergedIntervals(_ intervals: [(Date, Date)]) -> [(Date, Date)] {
        guard !intervals.isEmpty else { return [] }
        let sorted = intervals.sorted { $0.0 < $1.0 }
        var merged: [(Date, Date)] = []
        for interval in sorted {
            if let last = merged.last, interval.0 <= last.1 {
                merged[merged.count - 1] = (last.0, max(last.1, interval.1))
            } else {
                merged.append(interval)
            }
        }
        return merged
    }

    private static func seconds(of merged: [(Date, Date)]) -> TimeInterval {
        merged.reduce(0.0) { partial, interval in
            partial + max(0.0, interval.1.timeIntervalSince(interval.0))
        }
    }

    static func durationMinutes(of merged: [(Date, Date)]) -> Int {
        Int((seconds(of: merged) / 60.0).rounded())
    }

    static func mergedDurationMinutes(_ intervals: [(Date, Date)]) -> Int {
        durationMinutes(of: mergedIntervals(intervals))
    }

    private static func clipIntervals(_ intervals: [(Date, Date)], start: Date, end: Date) -> [(Date, Date)] {
        intervals.compactMap { pair in
            let s = max(pair.0, start)
            let e = min(pair.1, end)
            return e > s ? (s, e) : nil
        }
    }
}

// MARK: - Unified Daily Timeline Events

enum DailyTimelineEventKind: String, Sendable, Codable, Equatable {
    case primarySleep
    case workout
    case nap
}

/// Evento fisiológico unificado do dia (Sono Principal, Treinos e Cochilos) para alimentar
/// tanto o gráfico Nível de Energia / Bateria Corporal quanto o card de Timeline de impactos.
struct DailyTimelineEvent: Sendable, Codable, Identifiable, Equatable {
    let id: String
    let kind: DailyTimelineEventKind
    let title: String
    let startDate: Date
    let endDate: Date
    let displayTimeDate: Date
    let durationMinutes: Int
    let scoreOrStrainPercent: Int?
    let activeCaloriesKcal: Int?
    let batteryDelta: Int
    let symbolName: String
    let workoutID: UUID?
    let detailSubtitle: String?

    init(
        id: String,
        kind: DailyTimelineEventKind,
        title: String,
        startDate: Date,
        endDate: Date,
        displayTimeDate: Date? = nil,
        durationMinutes: Int,
        scoreOrStrainPercent: Int? = nil,
        activeCaloriesKcal: Int? = nil,
        batteryDelta: Int,
        symbolName: String,
        workoutID: UUID? = nil,
        detailSubtitle: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.displayTimeDate = displayTimeDate ?? startDate
        self.durationMinutes = max(0, durationMinutes)
        self.scoreOrStrainPercent = scoreOrStrainPercent
        self.activeCaloriesKcal = activeCaloriesKcal
        self.batteryDelta = batteryDelta
        self.symbolName = symbolName
        self.workoutID = workoutID
        self.detailSubtitle = detailSubtitle
    }

    var formattedDuration: String {
        DurationFormatter.formatHoursMinutes(totalMinutes: durationMinutes)
    }
}
