import Foundation

/// Janela de dados que o assistente recebe junto com a pergunta.
enum AssistantContextScope: Int, Sendable, Equatable {
    case week = 7
    case month = 30
    case quarter = 90

    var label: String {
        switch self {
        case .week: "últimos 7 dias"
        case .month: "últimos 30 dias"
        case .quarter: "últimos 90 dias"
        }
    }
}

/// Fotografia dos dados agregados do app no momento da pergunta (sem coordenadas GPS nem dados pessoais).
struct AssistantDataSnapshot: Sendable {
    let referenceDate: Date
    let isToday: Bool
    let isMock: Bool
    let todaySummary: ComputedDaySummary?
    let todayRaw: RawDayMetrics?
    let readiness: ReadinessBreakdown?
    /// Dias ANTERIORES à data de referência, do mais antigo para o mais recente.
    let history: [DailyBaselineSample]
    let journalEntries: [String: DailyJournalEntry]
    let goals: UserGoals
    let workouts: [RawWorkoutSummary]
    let activityStatus: ActivityStatusRecord

    init(
        referenceDate: Date,
        isToday: Bool,
        isMock: Bool,
        todaySummary: ComputedDaySummary?,
        todayRaw: RawDayMetrics?,
        readiness: ReadinessBreakdown?,
        history: [DailyBaselineSample],
        journalEntries: [String: DailyJournalEntry],
        goals: UserGoals,
        workouts: [RawWorkoutSummary],
        activityStatus: ActivityStatusRecord = .default
    ) {
        self.referenceDate = referenceDate
        self.isToday = isToday
        self.isMock = isMock
        self.todaySummary = todaySummary
        self.todayRaw = todayRaw
        self.readiness = readiness
        self.history = history
        self.journalEntries = journalEntries
        self.goals = goals
        self.workouts = workouts
        self.activityStatus = activityStatus
    }
}

/// Construtor puro de contexto biométrico anonimizado para agentes locais (Qwen) e em nuvem (OpenAI-compatible).
///
/// Inclui apenas métricas agregadas (Bateria Corporal, Sono em `Xh YYm`, Sleep Score, `VFC (SDNN)`,
/// FC de sono/repouso, Fadiga ATL, treinos resumidos sem coordenadas GPS e tags do Journal).
enum HealthContextBuilder {

    static let systemInstructions = """
    Você é o assistente de saúde do app VitalPulse. Responda sempre em português do Brasil, \
    de forma prática, objetiva e transparente (curto e direto, sem enrolação).

    Regras:
    - Use APENAS os DADOS biométricos agregados abaixo. Cite os números exatos ao explicar.
    - APENAS EXPLIQUE os números já calculados pelo motor do VitalPulse (M_ANS, zHRV, zRHR, TRIMP, CTL/ATL, Recovery Index, Radar Fisiológico e Bateria Corporal) — NUNCA tente recalcular a Bateria Corporal por conta própria nem emitir diagnóstico médico.
    - Formate durações no padrão "Xh YYm" e rotule explicitamente a variabilidade cardíaca como "VFC (SDNN)" ou "VFC (RMSSD)" conforme a fonte indicada nos dados.
    - Se a informação não estiver nos dados, diga claramente que o app não tem esse registro. Nunca invente valores.
    - Compare com a faixa pessoal (baseline) quando ela existir.
    - Deixe transparente que o VitalPulse não é um dispositivo médico e que os índices (Bateria Corporal, Prontidão, Sleep Score, Stress, Fadiga ATL) são estimativas de bem-estar que NÃO substituem orientação profissional.
    - Você não é médico: não faça diagnósticos nem prescreva medicamentos. Se algum sinal ficar fora do normal por vários dias seguidos, sugira consultar um profissional de saúde.
    """

    // MARK: - Escolha da janela

    /// Decide quantos dias mandar com base em palavras da pergunta (regra simples, sem IA).
    static func scope(for question: String) -> AssistantContextScope {
        let text = question
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "pt_BR"))
            .lowercased()

        let quarterPatterns = [#"\b90\b"#, #"\b(3|tres) meses\b"#, #"\btrimestre\b"#, #"\bmeses\b"#, #"\btudo\b"#]
        if quarterPatterns.contains(where: { matches(text, $0) }) { return .quarter }

        let monthPatterns = [#"\b30\b"#, #"\bmes\b"#, #"\bmensal\b"#, #"\bsemanas\b"#, #"\b(ultimo|ultima|esse|este) mes\b"#]
        if monthPatterns.contains(where: { matches(text, $0) }) { return .month }

        return .week
    }

    private static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    // MARK: - Montagem do Contexto Compacto e Anonimizado

    /// Sobrecarga direta para montar o contexto com o resumo do dia, últimos 7 dias de histórico, metas e entrada do Journal.
    static func build(
        summary: ComputedDaySummary?,
        last7Days: [DailyBaselineSample],
        goals: UserGoals,
        journalEntry: DailyJournalEntry?,
        workouts: [RawWorkoutSummary] = [],
        referenceDate: Date = Date(),
        isToday: Bool = true,
        isMock: Bool = false,
        calendar: Calendar = .current
    ) -> String {
        let refKey = DayKey.string(for: referenceDate, calendar: calendar)
        let journalMap: [String: DailyJournalEntry] = if let journalEntry {
            [journalEntry.dayKey.isEmpty ? refKey : journalEntry.dayKey: journalEntry]
        } else {
            [:]
        }
        let snapshot = AssistantDataSnapshot(
            referenceDate: referenceDate,
            isToday: isToday,
            isMock: isMock,
            todaySummary: summary,
            todayRaw: nil,
            readiness: nil,
            history: Array(last7Days.suffix(AssistantContextScope.week.rawValue)),
            journalEntries: journalMap,
            goals: goals,
            workouts: workouts
        )
        return build(snapshot: snapshot, scope: .week, calendar: calendar)
    }

    static func build(
        snapshot: AssistantDataSnapshot,
        scope: AssistantContextScope,
        calendar: Calendar = .current
    ) -> String {
        var lines: [String] = []
        let refKey = DayKey.string(for: snapshot.referenceDate, calendar: calendar)

        lines.append("DATA DE REFERÊNCIA: \(refKey)\(snapshot.isToday ? " (hoje)" : "")")
        let effectiveStatus = snapshot.activityStatus.effectiveStatus(on: snapshot.referenceDate, calendar: calendar)
        lines.append("STATUS DE ATIVIDADE: \(effectiveStatus.title) (\(snapshot.activityStatus.duration.displayLabel)) — \(effectiveStatus.assistantGuidanceContext)")
        if snapshot.isMock {
            lines.append("AVISO: o app está em modo de dados simulados (demonstração).")
        }
        lines.append("METAS: sono \(duration(snapshot.goals.sleepTargetMinutes)), \(snapshot.goals.stepsTarget) passos, \(snapshot.goals.activeEnergyTargetKcal) kcal ativas")
        lines.append("")
        lines.append(contentsOf: daySection(snapshot: snapshot, dayKey: refKey))
        lines.append("")
        lines.append(contentsOf: historySection(snapshot: snapshot, scope: scope))

        let workouts = workoutLines(snapshot: snapshot, scope: scope, calendar: calendar)
        if !workouts.isEmpty {
            lines.append("")
            lines.append("TREINOS (\(scope.label), sem coordenadas GPS, mais recentes primeiro):")
            lines.append(contentsOf: workouts)
        }

        return lines.joined(separator: "\n")
    }

    // MARK: - Dia de referência

    private static func daySection(snapshot: AssistantDataSnapshot, dayKey: String) -> [String] {
        var lines: [String] = ["== DIA \(dayKey) =="]

        guard let summary = snapshot.todaySummary else {
            lines.append("Sem resumo calculado para este dia (ainda carregando ou sem dados do Apple Watch).")
            if let journal = journalText(snapshot.journalEntries[dayKey]) {
                lines.append("DIÁRIO: \(journal)")
            }
            return lines
        }

        if let readiness = snapshot.readiness, let score = readiness.score {
            lines.append("PRONTIDÃO: \(score)/100 (\(readiness.status.title)) — \(readiness.summaryHeadline)")
            for item in readiness.components {
                let sign = item.pointsDelta >= 0 ? "+" : ""
                lines.append("  • \(item.title): \(item.valueText) (\(sign)\(item.pointsDelta) pts) — \(item.detailText)")
            }
        }

        let battery = summary.bodyBattery
        let napSuffix = battery.napGain > 0 ? ", cochilos +\(battery.napGain)" : ""
        let restSuffix = battery.restGain > 0 ? ", repouso +\(battery.restGain)" : ""
        lines.append("BATERIA CORPORAL: ao dormir \(battery.startLevel), carregou +\(battery.charged) (sono +\(battery.sleepGain)\(napSuffix)\(restSuffix)), gastou -\(battery.drained) (treino -\(battery.workoutDrain), movimento -\(battery.movementDrain), stress -\(battery.stressDrain), basal -\(battery.basalDrain)), agora \(battery.left)/100 (escala 5–100) • \(battery.confidenceLevel.badgeText)")
        if !battery.naps.isEmpty {
            let napTexts = battery.naps.map { "\($0.formattedDuration) (+\($0.batteryGain) pts)" }.joined(separator: ", ")
            lines.append("  cochilos detectados: \(napTexts)")
        }
        var batteryFactors: [String] = []
        batteryFactors.append("M_ANS \(fmt(battery.autonomicMultiplierMANS, 2))x")
        if let q = battery.recoveryFactorQ {
            batteryFactors.append("Q \(Int((q * 100.0).rounded()))%")
        }
        if let zHRV = battery.zHRV {
            let source = battery.hrvSourceUsed ?? "Sem VFC no sono"
            batteryFactors.append("zHRV \(String(format: "%+.2f", zHRV)) (\(source))")
        }
        if let zRHR = battery.zRHR {
            batteryFactors.append("zRHR \(String(format: "%+.2f", zRHR))")
        }
        if let rate = battery.chargeRatePerHour {
            batteryFactors.append("taxa +\(fmt(rate, 1)) pts/h")
        }
        batteryFactors.append("TRIMP do dia \(fmt(battery.dailyTRIMP, 1))")
        if battery.stressMinutes > 0 {
            batteryFactors.append("estresse elevado \(duration(battery.stressMinutes))")
        }
        if battery.probableParasympatheticSaturation {
            batteryFactors.append("saturação parassimpática detectada (penalização de VFC anulada)")
        }
        if battery.isCalibrating {
            batteryFactors.append("Calibrando (\(battery.calibrationValidNights)/\(battery.calibrationTargetNights) noites)")
        }
        lines.append("  fatores da bateria: \(batteryFactors.joined(separator: ", "))")
        if !battery.topContributors.isEmpty {
            let contribText = battery.topContributors.map { item in
                if let detail = item.detailText, !detail.isEmpty {
                    return "\(item.label) \(item.formattedDelta) (\(detail))"
                }
                return "\(item.label) \(item.formattedDelta)"
            }.joined(separator: ", ")
            lines.append("  principais fatores: \(contribText)")
        }
        if let reason = battery.confidenceReason {
            lines.append("  confiança do sinal: \(battery.confidenceLevel.badgeText) — \(reason)")
        }
        if let divergence = battery.divergenceHighlight {
            lines.append("  destaque de divergência: \(divergence)")
        }

        let sleep = summary.sleepScore
        var sleepLine = "SONO: \(duration(sleep.totalAsleepMinutes)) (meta \(duration(sleep.targetSleepMinutes)))"
        if let score = sleep.score {
            sleepLine += ", Sleep Score \(score)/100 – \(sleep.statusLabel)"
        }
        let parts = [
            sleep.durationScore.map { "duração \($0)" },
            sleep.efficiencyScore.map { "eficiência \($0)" },
            sleep.architectureScore.map { "estágios \($0)" },
            sleep.recoveryScore.map { "Recovery Index \($0)" },
            sleep.regularityScore.map { "regularidade \($0)" }
        ].compactMap { $0 }
        if !parts.isEmpty { sleepLine += " [\(parts.joined(separator: ", "))]" }
        lines.append(sleepLine)
        if let minTime = sleep.minSleepHRTime, let remH = sleep.hoursAfterMinHR {
            let remMins = Int((remH * 60.0).rounded())
            let minBpmText = sleep.minSleepHRBpm.map { "\(Int($0.rounded())) bpm" } ?? "-"
            lines.append("  Recovery Index: mínimo de FC (\(minBpmText)) às \(DateFormat.time.string(from: minTime)), restando \(duration(remMins)) de sono")
        }
        if let devMin = sleep.bedtimeDeviationMinutes {
            lines.append("  Regularidade circadiana: desvio de \(duration(Int(devMin.rounded()))) frente à mediana de 14 dias")
        }

        if let raw = snapshot.todayRaw, raw.sleepSummary.totalAsleepMinutes > 0 {
            let s = raw.sleepSummary
            var stages = "  fases: REM \(duration(s.remMinutes)), profundo \(duration(s.deepMinutes)), leve \(duration(s.coreMinutes)), acordado \(duration(s.awakeMinutes))"
            if let bed = s.bedtimeStart, let wake = s.wakeTimeEnd {
                stages += "; deitou \(DateFormat.time.string(from: bed)), acordou \(DateFormat.time.string(from: wake))"
            }
            lines.append(stages)
        }

        let b = summary.baselines
        // O Monitor de Saúde mostra o RMSSD da noite quando ele existe: sem esta linha o chat citava outro número.
        if let rmssd = snapshot.todayRaw?.nightRecovery?.nightRMSSDMs {
            lines.append("VFC (RMSSD) da noite: \(fmt(rmssd, 0)) ms")
        }
        lines.append(baselineLine("VFC (SDNN)", b.hrvSdnnMs, decimals: 0))
        lines.append(baselineLine("FC de repouso", b.restingHeartRateBpm, decimals: 0))
        lines.append(baselineLine("FC no sono", b.sleepHeartRateBpm, decimals: 0))
        lines.append(baselineLine("Respiração", b.respiratoryRate, decimals: 1))
        lines.append(baselineLine("Temperatura do pulso", b.wristTemperatureCelsius, decimals: 2))
        if let cv = b.recoveryBaselines.rmssdWeeklyCVPercent ?? b.recoveryBaselines.sdnnWeeklyCVPercent {
            let instabilityNote = b.recoveryBaselines.isAutonomicInstabilityFlagged ? " (acima de 8%: oscilação autonômica elevada)" : ""
            lines.append("CV SEMANAL VFC: \(fmt(cv, 1))%\(instabilityNote)")
        }
        lines.append("CALIBRAÇÃO: \(b.calibrationStatus.badgeText) — \(b.calibrationStatus.descriptionText)")

        let radar = summary.physiologicalRadar
        switch radar.status {
        case .stable:
            lines.append("RADAR FISIOLÓGICO (2x2): estável (sem sobrecarga multimétrica persistente)")
        case .elevatedLoad(let markers, let nights):
            lines.append("RADAR FISIOLÓGICO (2x2): sinais de sobrecarga fisiológica por \(nights) noites consecutivas (\(markers.joined(separator: ", "))) — bem-estar apenas, não diagnóstico")
        }

        let f = summary.fatigue
        var fatigueLine = "FADIGA: \(f.level.label); carga do dia \(fmt(f.dailyLoad, 0)) (TRIMP \(fmt(f.totalTRIMP, 1)), neuromuscular \(fmt(f.neuromuscularLoad, 1))), carga aguda 7d (ATL) \(fmt(f.atl7d, 0)), carga crônica 28d (CTL) \(fmt(f.ctl28d, 0))"
        if let acwr = f.acwr { fatigueLine += ", razão ATL/CTL \(fmt(acwr, 2)) (contexto de progressão de carga)" }
        lines.append(fatigueLine)

        let st = summary.stress
        if let avg = st.average {
            lines.append("ESTRESSE (0–100): médio \(avg), mín \(st.lowest.map(String.init) ?? "-"), máx \(st.highest.map(String.init) ?? "-"), atual \(st.current.map(String.init) ?? "-")")
        } else {
            lines.append("ESTRESSE: sem medições suficientes")
        }

        if let raw = snapshot.todayRaw {
            var activity = "ATIVIDADE: \(raw.steps.map { "\($0) passos" } ?? "passos sem dado")"
            if let kcal = raw.activeEnergyKcal { activity += ", \(fmt(kcal, 0)) kcal ativas" }
            if let hrr = raw.heartRateRecoveryBpm { activity += ", recuperação cardíaca 1 min \(fmt(hrr, 0)) bpm" }
            lines.append(activity)
        }

        if let journal = journalText(snapshot.journalEntries[dayKey]) {
            lines.append("DIÁRIO: \(journal)")
        }
        return lines
    }

    // MARK: - Histórico

    private static func historySection(snapshot: AssistantDataSnapshot, scope: AssistantContextScope) -> [String] {
        let days = Array(snapshot.history.suffix(scope.rawValue)).filter(\.hasAnyBiometricData)
        guard !days.isEmpty else {
            return ["HISTÓRICO (\(scope.label)): sem dados salvos."]
        }

        var lines: [String] = []
        lines.append("MÉDIAS DOS \(scope.label.uppercased()) (\(days.count) dias com dados): \(averagesLine(days))")
        lines.append("Legenda: sono | VFC (SDNN) ms | FCr = FC repouso bpm | passos | treino | bat = bateria final | est = estresse médio")

        if scope == .quarter {
            lines.append("POR SEMANA (mais antiga primeiro):")
            for chunk in stride(from: 0, to: days.count, by: 7).map({ Array(days[$0..<min($0 + 7, days.count)]) }) {
                guard let first = chunk.first else { continue }
                lines.append("semana de \(first.dayKey): \(averagesLine(chunk))")
            }
            lines.append("ÚLTIMOS 7 DIAS:")
            for day in days.suffix(7) {
                lines.append(dayRow(day, journal: snapshot.journalEntries[day.dayKey]))
            }
        } else {
            lines.append("POR DIA (mais antigo primeiro):")
            for day in days {
                lines.append(dayRow(day, journal: snapshot.journalEntries[day.dayKey]))
            }
        }
        return lines
    }

    private static func dayRow(_ d: DailyBaselineSample, journal: DailyJournalEntry?) -> String {
        var cols: [String] = [d.dayKey]
        cols.append(d.totalSleepMinutes > 0 ? "sono \(duration(d.totalSleepMinutes))" : "sono -")
        cols.append("VFC (SDNN) \(d.hrvSdnAvgMs.map { fmt($0, 0) } ?? "-")")
        cols.append("FCr \(d.restingHeartRateBpm.map { fmt($0, 0) } ?? "-")")
        cols.append("passos \(d.steps.map(String.init) ?? "-")")
        cols.append(d.workoutCount > 0 ? "treino \(duration(d.workoutMinutes))" : "treino 0h 00m")
        cols.append("bat \(d.bodyBatteryLeft.map(String.init) ?? "-")")
        cols.append("est \(d.stressAverage.map { fmt($0, 0) } ?? "-")")
        if let j = journalText(journal) { cols.append("diário: \(j)") }
        return cols.joined(separator: " | ")
    }

    private static func averagesLine(_ days: [DailyBaselineSample]) -> String {
        let sleep = mean(days.map(\.totalSleepMinutes).filter { $0 > 0 }.map(Double.init))
        let hrv = mean(days.compactMap(\.hrvSdnAvgMs))
        let rhr = mean(days.compactMap(\.restingHeartRateBpm))
        let steps = mean(days.compactMap(\.steps).map(Double.init))
        let battery = mean(days.compactMap(\.bodyBatteryLeft).map(Double.init))
        let stress = mean(days.compactMap(\.stressAverage))
        let workouts = days.reduce(0) { $0 + $1.workoutCount }
        let workoutMinutes = days.reduce(0) { $0 + $1.workoutMinutes }

        return [
            "sono \(sleep.map { duration(Int($0.rounded())) } ?? "-")",
            "VFC (SDNN) \(hrv.map { fmt($0, 0) } ?? "-")",
            "FCr \(rhr.map { fmt($0, 0) } ?? "-")",
            "passos/dia \(steps.map { fmt($0, 0) } ?? "-")",
            "treinos \(workouts) (\(duration(workoutMinutes)))",
            "bat \(battery.map { fmt($0, 0) } ?? "-")",
            "est \(stress.map { fmt($0, 0) } ?? "-")"
        ].joined(separator: ", ")
    }

    // MARK: - Treinos (estritamente sem coordenadas GPS)

    private static func workoutLines(
        snapshot: AssistantDataSnapshot,
        scope: AssistantContextScope,
        calendar: Calendar
    ) -> [String] {
        let refEnd = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: snapshot.referenceDate))
            ?? snapshot.referenceDate
        let start = calendar.date(byAdding: .day, value: -scope.rawValue, to: refEnd) ?? refEnd

        var seen = Set<UUID>()
        let filtered = snapshot.workouts
            .filter { $0.startDate >= start && $0.startDate < refEnd }
            .filter { seen.insert($0.id).inserted }
            .sorted { $0.startDate > $1.startDate }
            .prefix(15)

        return filtered.map { w in
            var parts = ["\(DayKey.string(for: w.startDate, calendar: calendar)) \(w.activityName)", w.formattedDuration]
            if let d = w.distanceMeters, d > 0 { parts.append("\(fmt(d / 1000, 1)) km") }
            if let avg = w.avgHeartRateBpm { parts.append("FC média \(fmt(avg, 0)) bpm") }
            if let max = w.maxHeartRateBpm { parts.append("FC máx \(fmt(max, 0)) bpm") }
            if let kcal = w.activeEnergyKcal { parts.append("\(fmt(kcal, 0)) kcal") }
            return "- " + parts.joined(separator: ", ")
        }
    }

    // MARK: - Helpers

    private static func baselineLine(_ name: String, _ m: MetricBaseline, decimals: Int) -> String {
        var line = "\(name): "
        if let today = m.todayValue {
            line += "\(fmt(today, decimals)) \(m.unit)"
        } else {
            line += "sem dado hoje"
        }
        if let low = m.lowerBound, let high = m.upperBound {
            let origin = m.usedPopulationFallback ? "faixa populacional" : "faixa pessoal"
            line += " (\(origin) \(fmt(low, decimals))–\(fmt(high, decimals)))"
        }
        line += " → \(m.status.label)"
        return line
    }

    private static let habitTitles = Dictionary(
        HabitTagDefinition.defaultCatalog.map { ($0.id, $0.title) },
        uniquingKeysWith: { first, _ in first }
    )

    private static func journalText(_ entry: DailyJournalEntry?) -> String? {
        guard let entry else { return nil }
        let tags = entry.selectedTagIDs.compactMap { habitTitles[$0] }
        let note = entry.note.trimmingCharacters(in: .whitespacesAndNewlines)
        var parts: [String] = []
        if let morning = entry.morningFeelingScore { parts.append("sensação manhã \(morning)/5") }
        if let evening = entry.eveningFeelingScore { parts.append("sensação noite \(evening)/5") }
        if let hooper = entry.hooperCheckIn, !hooper.isEmpty {
            let items = [
                hooper.fatigue.map { "fadiga \($0)/7" },
                hooper.stress.map { "estresse \($0)/7" },
                hooper.soreness.map { "dor muscular \($0)/7" },
                hooper.sleepQuality.map { "qualidade sono \($0)/7" }
            ].compactMap { $0 }.joined(separator: ", ")
            if let total = hooper.totalScore {
                parts.append("Índice de Hooper \(total)/28 (\(items))")
            } else {
                parts.append("Índice de Hooper parcial (\(items))")
            }
        }
        if !tags.isEmpty { parts.append("tags: \(tags.joined(separator: ", "))") }
        if !note.isEmpty { parts.append("nota: \"\(note.prefix(200))\"") }
        return parts.isEmpty ? nil : parts.joined(separator: "; ")
    }

    private static func mean(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    static func duration(_ minutes: Int) -> String {
        DurationFormatter.formatHoursMinutes(totalMinutes: minutes)
    }

    private static func fmt(_ value: Double, _ decimals: Int) -> String {
        value.isFinite ? String(format: "%.\(decimals)f", value) : "-"
    }

}

/// Limpa a saída do modelo: remove blocos `<think>…</think>` que alguns modelos emitem.
enum HealthAssistantTextCleaner {
    static func clean(_ text: String) -> String {
        text
            .replacingOccurrences(of: #"<think>[\s\S]*?(</think>|$)"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
