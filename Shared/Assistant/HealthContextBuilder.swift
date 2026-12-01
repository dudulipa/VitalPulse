import Foundation

/// Janela de dados que o assistente recebe junto com a pergunta.
enum AssistantContextScope: Int, Sendable, Equatable {
    case week = 7
    case month = 30
    case quarter = 90

    var label: String {
        switch self {
        case .week: return "últimos 7 dias"
        case .month: return "últimos 30 dias"
        case .quarter: return "últimos 90 dias"
        }
    }
}

/// Fotografia dos dados do app no momento da pergunta (montada pelo `AppState`).
struct AssistantDataSnapshot {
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
}

/// Converte os resultados dos motores em texto compacto para o modelo local.
///
/// O modelo NÃO faz contas nem chama ferramentas: ele só lê este texto e explica.
/// Isso é bem mais confiável com modelos pequenos (1–4B parâmetros).
enum HealthContextBuilder {

    static let systemInstructions = """
    Você é o assistente de saúde do app VitalPulse. Responda sempre em português do Brasil, \
    de forma curta e direta (no máximo 6 frases ou uma lista curta), com tom amigável.

    Regras:
    - Use APENAS os DADOS abaixo. Cite os números ao explicar.
    - Se a informação não estiver nos dados, diga que o app não tem esse dado. Nunca invente valores.
    - Compare com a faixa pessoal (baseline) quando ela existir.
    - Explique termos técnicos (HRV, ACWR, baseline, carga) em linguagem simples.
    - Você não é médico: não faça diagnósticos e não fale de remédios. Se algo parecer fora do \
    normal por vários dias (ex.: FC de repouso muito acima do normal, temperatura alta, mal-estar), \
    sugira procurar um profissional de saúde.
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

    // MARK: - Montagem do texto

    static func build(
        snapshot: AssistantDataSnapshot,
        scope: AssistantContextScope,
        calendar: Calendar = .current
    ) -> String {
        var lines: [String] = []
        let refKey = DayKey.string(for: snapshot.referenceDate, calendar: calendar)

        lines.append("DATA DE REFERÊNCIA: \(refKey)\(snapshot.isToday ? " (hoje)" : "")")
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
            lines.append("TREINOS (\(scope.label), mais recentes primeiro):")
            lines.append(contentsOf: workouts)
        }

        return lines.joined(separator: "\n")
    }

    // MARK: - Dia de referência

    private static func daySection(snapshot: AssistantDataSnapshot, dayKey: String) -> [String] {
        var lines: [String] = ["== DIA \(dayKey) =="]

        guard let summary = snapshot.todaySummary else {
            lines.append("Sem resumo calculado para este dia (ainda carregando ou sem dados do Apple Watch).")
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
        lines.append("BATERIA CORPORAL: começou \(battery.startLevel), carregou +\(battery.charged), gastou -\(battery.drained), agora \(battery.left)/100")

        let sleep = summary.sleepScore
        var sleepLine = "SONO: \(duration(sleep.totalAsleepMinutes)) (meta \(duration(sleep.targetSleepMinutes)))"
        if let score = sleep.score {
            sleepLine += ", nota \(score)/100 – \(sleep.statusLabel)"
        }
        let parts = [
            sleep.durationScore.map { "duração \($0)" },
            sleep.architectureScore.map { "fases \($0)" },
            sleep.efficiencyScore.map { "eficiência \($0)" },
            sleep.recoveryScore.map { "recuperação \($0)" }
        ].compactMap { $0 }
        if !parts.isEmpty { sleepLine += " [\(parts.joined(separator: ", "))]" }
        lines.append(sleepLine)

        if let raw = snapshot.todayRaw, raw.sleepSummary.totalAsleepMinutes > 0 {
            let s = raw.sleepSummary
            var stages = "  fases: REM \(s.remMinutes)min, profundo \(s.deepMinutes)min, leve \(s.coreMinutes)min, acordado \(s.awakeMinutes)min"
            if let bed = s.bedtimeStart, let wake = s.wakeTimeEnd {
                stages += "; deitou \(clock(bed)), acordou \(clock(wake))"
            }
            lines.append(stages)
        }

        let b = summary.baselines
        lines.append(baselineLine("HRV (SDNN)", b.hrvSdnnMs, decimals: 0))
        lines.append(baselineLine("FC de repouso", b.restingHeartRateBpm, decimals: 0))
        lines.append(baselineLine("FC no sono", b.sleepHeartRateBpm, decimals: 0))
        lines.append(baselineLine("Respiração", b.respiratoryRate, decimals: 1))
        lines.append(baselineLine("Temperatura do pulso", b.wristTemperatureCelsius, decimals: 2))
        lines.append("CALIBRAÇÃO: \(b.calibrationStatus.badgeText) — \(b.calibrationStatus.descriptionText)")

        let f = summary.fatigue
        var fatigueLine = "FADIGA: \(f.level.label); carga do dia \(fmt(f.dailyLoad, 0)), carga aguda 7d (ATL) \(fmt(f.atl7d, 0)), carga crônica 28d (CTL) \(fmt(f.ctl28d, 0))"
        if let acwr = f.acwr { fatigueLine += ", ACWR \(fmt(acwr, 2)) (ideal ~0,8–1,3)" }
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
        lines.append("Legenda: sono | HRV ms | FCr = FC repouso bpm | passos | treino min | bat = bateria final | est = estresse médio")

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
        cols.append("HRV \(d.hrvSdnAvgMs.map { fmt($0, 0) } ?? "-")")
        cols.append("FCr \(d.restingHeartRateBpm.map { fmt($0, 0) } ?? "-")")
        cols.append("passos \(d.steps.map(String.init) ?? "-")")
        cols.append(d.workoutCount > 0 ? "treino \(d.workoutMinutes)min" : "treino 0")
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
            "HRV \(hrv.map { fmt($0, 0) } ?? "-")",
            "FCr \(rhr.map { fmt($0, 0) } ?? "-")",
            "passos/dia \(steps.map { fmt($0, 0) } ?? "-")",
            "treinos \(workouts) (\(workoutMinutes) min)",
            "bat \(battery.map { fmt($0, 0) } ?? "-")",
            "est \(stress.map { fmt($0, 0) } ?? "-")"
        ].joined(separator: ", ")
    }

    // MARK: - Treinos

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
            if let avg = w.avgHeartRateBpm { parts.append("FC média \(fmt(avg, 0))") }
            if let max = w.maxHeartRateBpm { parts.append("FC máx \(fmt(max, 0))") }
            if let kcal = w.activeEnergyKcal { parts.append("\(fmt(kcal, 0)) kcal") }
            return "- " + parts.joined(separator: ", ")
        }
    }

    // MARK: - Helpers

    private static func baselineLine(_ name: String, _ m: MetricBaseline, decimals: Int) -> String {
        var line = "\(name.uppercased()): "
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

    private static func journalText(_ entry: DailyJournalEntry?) -> String? {
        guard let entry else { return nil }
        let catalog = Dictionary(uniqueKeysWithValues: HabitTagDefinition.defaultCatalog.map { ($0.id, $0.title) })
        let tags = entry.selectedTagIDs.compactMap { catalog[$0] }
        let note = entry.note.trimmingCharacters(in: .whitespacesAndNewlines)
        var parts: [String] = []
        if !tags.isEmpty { parts.append("tags: \(tags.joined(separator: ", "))") }
        if !note.isEmpty { parts.append("nota: \"\(note.prefix(200))\"") }
        return parts.isEmpty ? nil : parts.joined(separator: "; ")
    }

    private static func mean(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    static func duration(_ minutes: Int) -> String {
        let h = minutes / 60
        let m = minutes % 60
        return String(format: "%dh%02d", h, m)
    }

    private static func fmt(_ value: Double, _ decimals: Int) -> String {
        String(format: "%.\(decimals)f", value)
    }

    private static func clock(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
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
