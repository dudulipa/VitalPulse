import Foundation

/// Estado atual de atividade física do usuário (puro `Foundation`, persistido em `UserDefaults`).
/// Alimenta a UI da Home (cápsula superior + sheet modal) e o contexto do Assistente de IA
/// para adaptar recomendações de bem-estar quando o usuário estiver doente, lesionado ou em pausa.
enum ActivityStatus: String, CaseIterable, Identifiable, Codable, Sendable, Equatable {
    case active
    case sick
    case injured
    case onABreak

    var id: String { rawValue }

    var title: String {
        switch self {
        case .active: return "Ativo"
        case .sick: return "Doente"
        case .injured: return "Lesionado"
        case .onABreak: return "Em Pausa"
        }
    }

    var subtitle: String {
        switch self {
        case .active: return "Mantendo-se ativo e saudável"
        case .sick: return "Descansando para se recuperar"
        case .injured: return "Recuperando-se de uma lesão"
        case .onABreak: return "Tirando um tempo dos treinos"
        }
    }

    var symbolName: String {
        switch self {
        case .active: return "figure.run"
        case .sick: return "bed.double.fill"
        case .injured: return "bandage.fill"
        case .onABreak: return "beach.umbrella.fill"
        }
    }

    /// Contexto curto em linguagem estrita de bem-estar para o Assistente de IA.
    var assistantGuidanceContext: String {
        switch self {
        case .active:
            return "Usuário em rotina ativa normal."
        case .sick:
            return "Usuário marcou status 'Doente' (descansando para se recuperar). Priorize repouso, sono, hidratação e NÃO recomende treinos intensos. Lembre que o app é apenas de bem-estar e não substitui avaliação médica."
        case .injured:
            return "Usuário marcou status 'Lesionado' (recuperando-se de uma lesão). Evite sugerir cargas elevadas ou impacto; priorize recuperação, sono e acompanhamento profissional."
        case .onABreak:
            return "Usuário marcou status 'Em Pausa' (tirando um tempo dos treinos). Foque em recuperação, qualidade do sono e hábitos leves sem cobrar metas de treino."
        }
    }
}

enum ActivityStatusDuration: Codable, Sendable, Equatable {
    case untilChanged
    case todayOnly
    case untilDate(Date)

    var displayLabel: String {
        switch self {
        case .untilChanged:
            return "Até alterar"
        case .todayOnly:
            return "Apenas hoje"
        case .untilDate(let date):
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "pt_BR")
            formatter.dateFormat = "d MMM"
            let text = formatter.string(from: date).replacingOccurrences(of: ".", with: "")
            return "Até \(text)"
        }
    }
}

struct ActivityStatusRecord: Codable, Sendable, Equatable {
    static let defaultsKey = "vitalpulse.activityStatus.v1"

    var status: ActivityStatus
    var duration: ActivityStatusDuration
    var updatedAt: Date

    static let `default` = ActivityStatusRecord(
        status: .active,
        duration: .untilChanged,
        updatedAt: Date()
    )

    init(
        status: ActivityStatus = .active,
        duration: ActivityStatusDuration = .untilChanged,
        updatedAt: Date = Date()
    ) {
        self.status = status
        self.duration = duration
        self.updatedAt = updatedAt
    }

    /// Resolve o status efetivo na data informada, revertendo automaticamente para `.active`
    /// caso a duração (`Apenas hoje` ou data específica) já tenha expirado.
    func effectiveStatus(on date: Date = Date(), calendar: Calendar = .current) -> ActivityStatus {
        guard status != .active else { return .active }
        switch duration {
        case .untilChanged:
            return status
        case .todayOnly:
            return calendar.isDate(updatedAt, inSameDayAs: date) ? status : .active
        case .untilDate(let endDate):
            let targetDay = calendar.startOfDay(for: date)
            let limitDay = calendar.startOfDay(for: endDate)
            return targetDay <= limitDay ? status : .active
        }
    }

    static func load(from defaults: UserDefaults = .standard) -> ActivityStatusRecord {
        guard let data = defaults.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode(ActivityStatusRecord.self, from: data) else {
            return .default
        }
        return decoded
    }

    func save(to defaults: UserDefaults = .standard) {
        if let encoded = try? JSONEncoder().encode(self) {
            defaults.set(encoded, forKey: Self.defaultsKey)
        }
    }
}
