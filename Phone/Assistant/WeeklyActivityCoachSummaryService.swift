import Foundation
import Observation

// MARK: - Resumo determinístico dos últimos 7 dias

/// Números reais da semana usados pelo Coach (balão da aba Activity) e pelo contexto do chat.
struct WeeklyActivityDigest: Equatable, Sendable {
    struct SportCount: Equatable, Sendable {
        let name: String
        let count: Int
    }

    let dayKey: String
    let workoutCount: Int
    let totalMinutes: Int
    let totalActiveKcal: Int
    let sportCounts: [SportCount]
    let averageHeartRateBpm: Int?
    let longestStreakDays: Int
    let status: ActivityStatus

    var formattedDuration: String {
        DurationFormatter.formatHoursMinutes(totalMinutes: totalMinutes)
    }

    static let windowDays = 7

    /// Filtra os treinos dos últimos 7 dias corridos (hoje incluído) e consolida os números.
    static func build(
        workouts: [RawWorkoutSummary],
        referenceDate: Date,
        status: ActivityStatus,
        calendar: Calendar = .current
    ) -> WeeklyActivityDigest {
        let todayStart = calendar.startOfDay(for: referenceDate)
        // Mesma janela dos cards "7 dias" da Atividade: os números do Coach e da tela batem.
        let windowStart = ActivityPeriodFilter.days7.windowStart(endingOn: referenceDate, calendar: calendar) ?? todayStart
        let windowEnd = calendar.date(byAdding: .day, value: 1, to: todayStart) ?? referenceDate

        var seen = Set<UUID>()
        let recent = workouts.filter { workout in
            guard workout.startDate >= windowStart, workout.startDate < windowEnd else { return false }
            return seen.insert(workout.id).inserted
        }

        let totalSeconds = recent.reduce(0.0) { $0 + max(0, $1.durationSeconds) }
        let totalKcal = recent.compactMap(\.activeEnergyKcal).reduce(0.0, +)

        var counts: [String: Int] = [:]
        var firstSeen: [String: Date] = [:]
        for workout in recent {
            counts[workout.activityName, default: 0] += 1
            if let current = firstSeen[workout.activityName] {
                firstSeen[workout.activityName] = min(current, workout.startDate)
            } else {
                firstSeen[workout.activityName] = workout.startDate
            }
        }
        let sportCounts = counts
            .map { SportCount(name: $0.key, count: $0.value) }
            .sorted { lhs, rhs in
                if lhs.count != rhs.count { return lhs.count > rhs.count }
                return lhs.name < rhs.name
            }

        let heartRates = recent.compactMap(\.avgHeartRateBpm).filter { $0 > 0 }
        let avgHR = heartRates.isEmpty ? nil : Int((heartRates.reduce(0, +) / Double(heartRates.count)).rounded())

        let activeDays = Set(recent.map { calendar.startOfDay(for: $0.startDate) })
        var longest = 0
        var current = 0
        for offset in 0..<windowDays {
            guard let day = calendar.date(byAdding: .day, value: offset, to: windowStart) else { continue }
            if activeDays.contains(day) {
                current += 1
                longest = max(longest, current)
            } else {
                current = 0
            }
        }

        return WeeklyActivityDigest(
            dayKey: Self.dayKey(for: referenceDate, calendar: calendar),
            workoutCount: recent.count,
            totalMinutes: Int((totalSeconds / 60.0).rounded()),
            totalActiveKcal: Int(totalKcal.rounded()),
            sportCounts: sportCounts,
            averageHeartRateBpm: avgHR,
            longestStreakDays: longest,
            status: status
        )
    }

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    // MARK: Chave de cache determinística

    /// `dayKey + contagem 7d + minutos 7d + ActivityStatus`, com hash FNV-1a estável entre execuções.
    var cacheKey: String {
        let raw = "\(dayKey)|\(workoutCount)|\(totalMinutes)|\(status.rawValue)"
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in raw.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return String(format: "coach-%016llx", hash)
    }

    // MARK: Texto determinístico (fallback instantâneo)

    static let maxSummaryLength = 220

    var deterministicSummary: String {
        let treinos = workoutCount == 1 ? "1 treino" : "\(workoutCount) treinos"
        let text: String
        switch status {
        case .sick:
            text = "Semana de recuperação: \(treinos) e \(formattedDuration) nos últimos 7 dias. Priorize descanso, sono e hidratação; o treino espera você voltar bem."
        case .injured:
            text = "Fase de recuperação: \(treinos) e \(formattedDuration) nos últimos 7 dias. Pegue leve, respeite a lesão e foque em mobilidade e sono."
        case .onABreak:
            text = "Pausa merecida: \(treinos) e \(formattedDuration) nos últimos 7 dias. Aproveite para recarregar e volte quando sentir energia."
        case .active:
            if workoutCount == 0 {
                text = "Nenhum treino nos últimos 7 dias. Que tal começar leve hoje? 20 minutos de caminhada já reativam o ritmo."
            } else {
                let rating: String
                switch workoutCount {
                case 5...: rating = "consistência forte!"
                case 3...4: rating = "bom ritmo!"
                default: rating = "bom começo!"
                }
                let tip: String
                if longestStreakDays >= 3 {
                    tip = "Foram \(longestStreakDays) dias seguidos; capriche no descanso."
                } else if workoutCount >= 4 {
                    tip = "Mantenha o ritmo e capriche no descanso."
                } else {
                    tip = "Mais um treino leve fecha bem a semana."
                }
                text = "\(sportPhrase(treinos: treinos)) e \(formattedDuration) nesta semana: \(rating) \(tip)"
            }
        }
        return Self.clamp(text)
    }

    private func sportPhrase(treinos: String) -> String {
        guard let top = sportCounts.first else { return treinos }
        if sportCounts.count == 1 {
            return "\(treinos) de \(top.name.lowercased())"
        }
        let second = sportCounts[1]
        return "\(treinos) (\(top.name.lowercased()) e \(second.name.lowercased()))"
    }

    /// Corta em até 220 caracteres, preferindo terminar numa frase completa.
    static func clamp(_ raw: String, limit: Int = maxSummaryLength) -> String {
        let text = raw
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"“”")))
        guard text.count > limit else { return text }
        let prefix = String(text.prefix(limit))
        if let end = prefix.lastIndex(where: { ".!?".contains($0) }), prefix.distance(from: prefix.startIndex, to: end) > limit / 2 {
            return String(prefix[...end])
        }
        let cut = prefix.lastIndex(of: " ").map { String(prefix[..<$0]) } ?? String(prefix.dropLast())
        return cut + "…"
    }

    // MARK: Contexto para a IA e para o chat

    var detailLines: [String] {
        var lines = [
            "Treinos (7 dias): \(workoutCount)",
            "Duração total: \(formattedDuration)",
            "Calorias ativas: \(totalActiveKcal) kcal"
        ]
        if !sportCounts.isEmpty {
            lines.append("Modalidades: " + sportCounts.map { "\($0.count)x \($0.name)" }.joined(separator: ", "))
        }
        if let averageHeartRateBpm {
            lines.append("FC média nos treinos: \(averageHeartRateBpm) bpm")
        }
        lines.append("Maior sequência: \(longestStreakDays) dia(s) seguidos")
        lines.append("Status atual: \(status.title)")
        return lines
    }

    var aiPrompt: String {
        """
        Você é o Coach do app VitalPulse, um treinador parceiro e objetivo. Escreva em português do Brasil um resumo da semana de treinos do usuário com no máximo 220 caracteres (2 ou 3 frases curtas), citando dados concretos abaixo. Durações sempre no formato "Xh YYm". Linguagem de bem-estar e treino, sem diagnóstico nem prescrição médica. \(status.assistantGuidanceContext) Responda só com o texto do balão, sem aspas, emojis ou markdown.

        DADOS DA SEMANA:
        \(detailLines.joined(separator: "\n"))
        """
    }
}

// MARK: - Semente do chat (toque no balão)

struct CoachChatSeed: Equatable, Sendable {
    let summary: String
    let detailLines: [String]
    let suggestedQuestion: String

    var openingMessage: String {
        "Resumo da sua semana, direto do Coach:\n\n\(summary)\n\n" + detailLines.map { "• \($0)" }.joined(separator: "\n")
    }
}

// MARK: - Serviço observável

@Observable
@MainActor
final class WeeklyActivityCoachSummaryService {
    enum Source: Equatable {
        case placeholder
        case deterministic
        case cache
        case ai
    }

    private static let cacheDefaultsKey = "vitalpulse.activityCoach.summary.v1"

    private(set) var text: String = "Analisando sua semana..."
    private(set) var source: Source = .placeholder
    private(set) var isGenerating = false
    private(set) var digest: WeeklyActivityDigest?

    private let defaults: UserDefaults
    private var generationTask: Task<Void, Never>?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var chatSeed: CoachChatSeed? {
        guard let digest else { return nil }
        let question: String
        switch digest.status {
        case .active:
            question = "Como posso evoluir meus treinos na próxima semana?"
        case .sick, .injured, .onABreak:
            question = "Como posso manter o corpo ativo com segurança enquanto me recupero?"
        }
        return CoachChatSeed(summary: text, detailLines: digest.detailLines, suggestedQuestion: question)
    }

    /// Mostra o texto em cache (ou o determinístico na hora) e, se houver IA configurada, gera a fala nova em segundo plano.
    func update(
        digest newDigest: WeeklyActivityDigest,
        isMock: Bool,
        assistant: HealthAssistant,
        force: Bool = false,
        canReleaseLocalModel: @escaping @MainActor () -> Bool
    ) {
        let keyChanged = digest?.cacheKey != newDigest.cacheKey
        digest = newDigest
        guard keyChanged || force else { return }

        generationTask?.cancel()
        generationTask = nil
        isGenerating = false

        // Screenshots / CI: resposta determinística instantânea, sem rede e sem cache.
        if isMock {
            text = newDigest.deterministicSummary
            source = .deterministic
            return
        }

        if !force, let cached = cachedText(for: newDigest.cacheKey) {
            text = cached
            source = .cache
            return
        }

        text = newDigest.deterministicSummary
        source = .deterministic

        guard assistant.canGenerateOneShot(allowLoadingLocalModel: true) else { return }

        isGenerating = true
        let key = newDigest.cacheKey
        let prompt = newDigest.aiPrompt
        generationTask = Task { [weak self] in
            let reply = try? await assistant.generateOneShot(
                prompt: prompt,
                allowLoadingLocalModel: true,
                releaseLocalModelAfter: canReleaseLocalModel
            )
            guard let self, !Task.isCancelled, self.digest?.cacheKey == key else { return }
            self.isGenerating = false
            let cleaned = WeeklyActivityDigest.clamp(reply ?? "")
            guard cleaned.count >= 20 else { return }
            self.text = cleaned
            self.source = .ai
            self.storeCache(cleaned, for: key)
        }
    }

    // MARK: Cache (UserDefaults, uma entrada por chave)

    private func cachedText(for key: String) -> String? {
        guard let stored = defaults.dictionary(forKey: Self.cacheDefaultsKey) as? [String: String] else { return nil }
        return stored[key]
    }

    private func storeCache(_ text: String, for key: String) {
        defaults.set([key: text], forKey: Self.cacheDefaultsKey)
    }
}
