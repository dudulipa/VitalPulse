import Foundation

// MARK: - Models for Biological Age & Levine PhenoAge (Pure Foundation)

/// Exames laboratoriais de rotina em unidades brasileiras padrão para calibração opcional via Levine PhenoAge (2018).
struct PhenoAgeLabInput: Sendable, Codable, Equatable {
    static let defaultsKey = "vitalpulse.biology.phenoAgeLabInput.v1"
    static let minimumAgeYears: Double = 20.0
    static let acuteCRPWarningThresholdMgL: Double = 10.0

    /// Albumina sérica em `g/dL` (convertida automaticamente × 10 → `g/L`).
    var albuminGdL: Double
    /// Creatinina sérica em `mg/dL` (convertida automaticamente × 88.4 → `µmol/L`).
    var creatinineMgDL: Double
    /// Glicose em jejum em `mg/dL` (convertida automaticamente ÷ 18.018 → `mmol/L`).
    var fastingGlucoseMgDL: Double
    /// Proteína C-Reativa ultrassensível (PCR-us) em `mg/L` (convertida automaticamente ÷ 10 → `mg/dL`).
    var crpMgL: Double
    /// Linfócitos em `%`.
    var lymphocytePercent: Double
    /// Volume Corpuscular Médio (VCM) em `fL`.
    var mcvFL: Double
    /// Amplitude de Distribuição Eritrocitária (RDW-CV) em `%`.
    var rdwPercent: Double
    /// Fosfatase Alcalina em `U/L`.
    var alkalinePhosphataseUL: Double
    /// Leucócitos totais em `células/mm³` (convertidos automaticamente ÷ 1000 → `10³/µL`).
    var wbcCellsPerMm3: Double
    /// Data de coleta do exame.
    var examDate: Date

    init(
        albuminGdL: Double,
        creatinineMgDL: Double,
        fastingGlucoseMgDL: Double,
        crpMgL: Double,
        lymphocytePercent: Double,
        mcvFL: Double,
        rdwPercent: Double,
        alkalinePhosphataseUL: Double,
        wbcCellsPerMm3: Double,
        examDate: Date = Date()
    ) {
        self.albuminGdL = albuminGdL
        self.creatinineMgDL = creatinineMgDL
        self.fastingGlucoseMgDL = fastingGlucoseMgDL
        self.crpMgL = crpMgL
        self.lymphocytePercent = lymphocytePercent
        self.mcvFL = mcvFL
        self.rdwPercent = rdwPercent
        self.alkalinePhosphataseUL = alkalinePhosphataseUL
        self.wbcCellsPerMm3 = wbcCellsPerMm3
        self.examDate = examDate
    }

    var albuminGL: Double { albuminGdL * 10.0 }
    var creatinineUmolL: Double { creatinineMgDL * 88.4 }
    var glucoseMmolL: Double { fastingGlucoseMgDL / 18.018 }
    var crpMgDL: Double { crpMgL / 10.0 }
    var wbc10e3PerUL: Double { wbcCellsPerMm3 / 1000.0 }

    var isAcuteCRPFlagged: Bool { crpMgL > Self.acuteCRPWarningThresholdMgL }

    static func load(from defaults: UserDefaults = .standard) -> PhenoAgeLabInput? {
        guard let data = defaults.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode(PhenoAgeLabInput.self, from: data) else {
            return nil
        }
        return decoded
    }

    func save(to defaults: UserDefaults = .standard) {
        if let encoded = try? JSONEncoder().encode(self) {
            defaults.set(encoded, forKey: Self.defaultsKey)
        }
    }

    static func clear(from defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: defaultsKey)
    }
}

struct PhenoAgeEvaluation: Sendable, Codable, Equatable {
    let isEligibleByAge: Bool
    let phenoAgeYears: Double?
    let deltaYears: Double?
    let mortalityScore10Year: Double?
    let linearPredictorXB: Double?
    let isAcuteInflammationWarning: Bool
    let warningMessage: String?
    let convertedCRPmgDL: Double
}

struct NTNUFitnessAgeResult: Sendable, Codable, Equatable {
    let estimatedVO2Peak: Double
    let fitnessAgeYears: Double
    let ageNormVO2Peak: Double
    let usedDirectVO2Max: Bool
}

enum BiologicalAgeDriverCategory: String, Sendable, Codable, Equatable {
    case sleep
    case exercise
    case steps
    case strength
    case hrv
    case restingHR
    case vo2Max
    case leanMass
    case phenoAge
}

struct BiologicalAgeDriver: Sendable, Codable, Identifiable, Equatable {
    let id: String
    let category: BiologicalAgeDriverCategory
    let title: String
    let symbolName: String
    /// Impacto líquido em anos após desconto de colinearidade (negativo = mais jovem, positivo = mais velho).
    let impactYears: Double
    /// Impacto bruto antes do desconto do cluster cardiorrespiratório.
    let rawImpactYears: Double
    let isInCardiorespiratoryCluster: Bool
    let observedAverageText: String
    let targetText: String
    let explanation: String

    var formattedImpact: String {
        let rounded = (impactYears * 10.0).rounded() / 10.0
        let absVal = abs(rounded)
        let unit = abs(absVal - 1.0) < 0.05 ? "ano" : "anos"
        if rounded > 0.04 {
            return String(format: "+%.1f %@", locale: DecimalFormat.locale, rounded, unit)
        } else if rounded < -0.04 {
            return String(format: "-%.1f %@", locale: DecimalFormat.locale, absVal, unit)
        }
        return "0,0 anos"
    }

    var isIncreasingAge: Bool { impactYears > 0.04 }
    var isDecreasingAge: Bool { impactYears < -0.04 }
}

enum BiologyMetricRating: String, Sendable, Codable, Equatable {
    case excellent
    case good
    case fair
    case attention
    case unavailable

    var label: String {
        switch self {
        case .excellent: return "Excelente"
        case .good: return "Bom"
        case .fair: return "Regular"
        case .attention: return "Atenção"
        case .unavailable: return "Sem dados"
        }
    }
}

/// Ponto mensal do gráfico longitudinal; `monthsAgo == 0` é o dia avaliado.
struct BiologyTrendPoint: Sendable, Equatable, Identifiable {
    let monthsAgo: Int
    let biologicalAgeYears: Double

    var id: Int { monthsAgo }
    var label: String { monthsAgo == 0 ? "Hoje" : "-\(monthsAgo)m" }
}

struct BiologyOverviewCard: Sendable, Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let valueText: String
    let subtitle: String
    let rating: BiologyMetricRating
    let symbolName: String
}

struct BiologicalAgeResult: Sendable, Codable, Equatable {
    let chronologicalAgeYears: Double
    let biologicalAgeYears: Double
    /// Delta total com teto realista de ±10.0 anos (negativo = mais jovem que a idade cronológica).
    let deltaYears: Double
    /// Meia-largura dinâmica da faixa de incerteza (± anos).
    let uncertaintyYears: Double
    /// Ritmo de envelhecimento (janela recente 30d vs. baseline de longo prazo), escala `0.7x` a `1.3x`.
    let paceOfAging: Double
    let paceLabel: String
    /// Só pela idade (Tanaka); treinos usam a máxima efetiva do perfil, que também considera o pico observado.
    let estimatedMaxHeartRateBpm: Int
    let fitnessAge: NTNUFitnessAgeResult
    let cardiorespiratoryDiscountFactor: Double
    let evaluatedHistoryDays: Int
    let activeSignalsCount: Int
    let totalPossibleSignalsCount: Int
    let drivers: [BiologicalAgeDriver]
    let overviewCards: [BiologyOverviewCard]
    let phenoAgeCalibration: PhenoAgeEvaluation?
    let headline: String
    let narrative: String
    let wellnessDisclaimer: String
    /// Sem data de nascimento no Saúde e sem idade em Perfil, a conta usa `defaultFallbackAgeYears`.
    var ageIsAssumed: Bool = false

    var isUnder18Display: Bool { biologicalAgeYears < 18.0 }

    var formattedBiologicalAge: String {
        if isUnder18Display {
            return "Abaixo de 18"
        }
        return String(format: "%.1f anos", locale: DecimalFormat.locale, biologicalAgeYears)
    }

    var formattedChronologicalAge: String {
        String(format: "%.1f anos", locale: DecimalFormat.locale, chronologicalAgeYears)
    }

    var formattedSignedDelta: String {
        let rounded = (deltaYears * 10.0).rounded() / 10.0
        if rounded > 0.04 {
            return String(format: "+%.1f", locale: DecimalFormat.locale, rounded)
        } else if rounded < -0.04 {
            return String(format: "-%.1f", locale: DecimalFormat.locale, abs(rounded))
        }
        return "0,0"
    }

    var deltaSubtitleUppercase: String {
        let rounded = (deltaYears * 10.0).rounded() / 10.0
        if rounded < -0.04 {
            return abs(abs(rounded) - 1.0) < 0.05 ? "ANO MAIS JOVEM" : "ANOS MAIS JOVEM"
        } else if rounded > 0.04 {
            return abs(rounded - 1.0) < 0.05 ? "ANO MAIS VELHO" : "ANOS MAIS VELHO"
        }
        return "IDADE ALINHADA"
    }

    var capsuleDeltaText: String {
        let rounded = (deltaYears * 10.0).rounded() / 10.0
        let unit = abs(abs(rounded) - 1.0) < 0.05 ? "Ano" : "Anos"
        if rounded < -0.04 {
            return String(format: "-%.1f %@", locale: DecimalFormat.locale, abs(rounded), unit)
        } else if rounded > 0.04 {
            return String(format: "+%.1f %@", locale: DecimalFormat.locale, rounded, unit)
        }
        return "Alinhada"
    }

    var increasingDrivers: [BiologicalAgeDriver] {
        drivers
            .filter(\.isIncreasingAge)
            .sorted { $0.impactYears > $1.impactYears }
    }

    var decreasingDrivers: [BiologicalAgeDriver] {
        drivers
            .filter(\.isDecreasingAge)
            .sorted { $0.impactYears < $1.impactYears }
    }

    var excellentOverviewCount: Int {
        overviewCards.filter { $0.rating == .excellent }.count
    }

    var overviewCapsuleSummary: String {
        let count = excellentOverviewCount
        if count > 0 {
            return "\(count) \(count == 1 ? "Excelente" : "Excelentes")"
        }
        let goodCount = overviewCards.filter { $0.rating == .good }.count
        if goodCount > 0 {
            return "\(goodCount) \(goodCount == 1 ? "Bom" : "Bons")"
        }
        return "Em calibração"
    }
}

/// Perfil local editável opcional (fallback quando HealthKit não tem data de nascimento, sexo ou cintura).
struct BiologyLocalProfile: Sendable, Codable, Equatable {
    static let defaultsKey = "vitalpulse.biology.localProfile.v1"

    var firstName: String
    var ageYearsOverride: Int?
    var biologicalSexOverride: BiologicalSexOption?
    var waistCircumferenceCm: Double?

    static let `default` = BiologyLocalProfile(
        firstName: "",
        ageYearsOverride: nil,
        biologicalSexOverride: nil,
        waistCircumferenceCm: nil
    )

    var trimmedFirstName: String {
        firstName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var initials: String? {
        let parts = trimmedFirstName.split(separator: " ").filter { !$0.isEmpty }
        guard !parts.isEmpty else { return nil }
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
        }
        return String(parts[0].prefix(2)).uppercased()
    }

    static func load(from defaults: UserDefaults = .standard) -> BiologyLocalProfile {
        guard let data = defaults.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode(BiologyLocalProfile.self, from: data) else {
            return .default
        }
        return decoded
    }

    func save(to defaults: UserDefaults = .standard) {
        if let encoded = try? JSONEncoder().encode(self) {
            defaults.set(encoded, forKey: Self.defaultsKey)
        }
    }

    /// Completa idade, sexo e cintura que faltam com os do Saúde (os do perfil local continuam valendo).
    /// Usado nos pontos antigos do gráfico de tendência, que rodam sem `RawDayMetrics`: sem isso eles
    /// seriam calculados com 32 anos e sexo "não informado", e o ponto "Hoje" com o perfil real.
    func fillingMissing(from raw: RawDayMetrics?) -> BiologyLocalProfile {
        var resolved = self
        resolved.ageYearsOverride = ageYearsOverride ?? raw?.biometricProfile.ageYears
        if biologicalSexOverride == nil, let sex = raw?.biometricProfile.biologicalSex, sex != .unspecified {
            resolved.biologicalSexOverride = sex
        }
        resolved.waistCircumferenceCm = waistCircumferenceCm ?? raw?.waistCircumferenceCm
        return resolved
    }
}

// MARK: - Scientific Biological Age Engine (Gompertz + NTNU/HUNT + Levine PhenoAge 2018)

/// Motor científico 100% on-device e puro (`Foundation` apenas) para estimativa de bem-estar da
/// Idade Biológica, calibrado em risco relativo de mortalidade via transformação de Gompertz
/// (`Δt = ln(HR) / ln(1.09)`), jamais por regressão de idade cronológica.
enum BiologicalAgeEngine {
    /// Taxa anual de duplicação de risco de mortalidade de Gompertz (~9% ao ano → `ln(1.09)`).
    static let gompertzRate: Double = log(1.09)
    static let maxAbsDeltaYears: Double = 10.0
    /// Ritmo de envelhecimento fisiológico plausível (DunedinPACE ≈ 0,6–1,4 ano/ano): nunca negativo nem 3x.
    static let minPaceOfAging: Double = 0.7
    static let maxPaceOfAging: Double = 1.3
    static let defaultFallbackAgeYears: Double = 32.0
    /// Sinais que só existem em parte dos dias (Sleep Score calculado pelo app, RMSSD batimento-a-batimento)
    /// só entram na média da janela quando cobrem pelo menos 80% das noites. Com menos que isso, poucas noites
    /// recentes (ou uma noite só) valeriam pela janela inteira de 90–180 dias.
    static let minSparseSignalCoverage: Double = 0.8

    static let wellnessDisclaimer =
        "Estimativa educacional de bem-estar baseada em modelos populacionais (Gompertz, NTNU/HUNT e Levine PhenoAge). " +
        "O VitalPulse não é um dispositivo médico (ANVISA RDC 657/2022 / FDA General Wellness) e não realiza diagnóstico ou triagem clínica."

    // MARK: - Metas por idade (adolescentes x adultos)

    /// Metas de sono, exercício e FC de repouso. As metas de adulto (7–9h, 150 min/sem, FC < 60) não
    /// servem para menores de 18: a AASM recomenda 8–10h de sono para 13–18 anos, a OMS 60 min/dia de
    /// atividade (420 min/sem) para 5–17 anos, e a FC de repouso normal de adolescentes é mais alta.
    struct AgeTargets: Sendable, Equatable {
        let sleepMinHours: Double
        let sleepMaxHours: Double
        let sleepIdealHours: Double
        let weeklyExerciseAnchorMinutes: Double
        let restingHRTargetMaleBpm: Double
        let restingHRTargetFemaleBpm: Double

        var sleepRangeText: String {
            "\(Int(sleepMinHours))h 00m–\(Int(sleepMaxHours))h 00m"
        }
        var weeklyExerciseText: String {
            DurationFormatter.formatHoursMinutes(totalMinutes: Int(weeklyExerciseAnchorMinutes))
        }
    }

    static let adultTargets = AgeTargets(
        sleepMinHours: 7.0,
        sleepMaxHours: 9.0,
        sleepIdealHours: 7.8,
        weeklyExerciseAnchorMinutes: 150.0,
        restingHRTargetMaleBpm: 60.0,
        restingHRTargetFemaleBpm: 64.0
    )

    static let teenTargets = AgeTargets(
        sleepMinHours: 8.0,
        sleepMaxHours: 10.0,
        sleepIdealHours: 9.0,
        weeklyExerciseAnchorMinutes: 420.0,
        restingHRTargetMaleBpm: 66.0,
        restingHRTargetFemaleBpm: 70.0
    )

    static func targets(forAgeYears age: Double) -> AgeTargets {
        age < 18.0 ? teenTargets : adultTargets
    }

    // MARK: - 1. Janelas

    static let longWindowDays = 180
    static let recentWindowDays = 30
    /// Com menos dias que isso na janela recente não há tendência para comparar com o longo prazo.
    static let minRecentDaysForPace = 7

    // MARK: - 2. Transformação de Gompertz: Δt = ln(HR) / ln(1.09)

    static func gompertzDeltaYears(hazardRatio: Double) -> Double {
        guard hazardRatio.isFinite, hazardRatio > 0 else { return 0.0 }
        let safeHR = clamp(hazardRatio, min: 0.35, max: 3.0)
        return log(safeHR) / gompertzRate
    }

    // MARK: - 3. Camada 1 — Equação NTNU/HUNT (VO2pico e Idade de Condicionamento)

    /// Estima o VO2pico (mL/kg/min) pela equação não-exercício do estudo HUNT (Nes et al., 2011/2014):
    /// - Homens: `100.27 - 0.296*Idade - 0.369*WC - 0.155*RHR + 0.226*PA`
    /// - Mulheres: `74.736 - 0.247*Idade - 0.259*WC - 0.114*RHR + 0.198*PA`
    static func ntnuHuntVO2Peak(
        ageYears: Double,
        biologicalSex: BiologicalSexOption,
        waistCircumferenceCm: Double,
        restingHeartRateBpm: Double,
        physicalActivityIndex: Double
    ) -> Double {
        let age = clamp(ageYears, min: 15.0, max: 100.0)
        let wc = clamp(waistCircumferenceCm, min: 55.0, max: 160.0)
        let rhr = clamp(restingHeartRateBpm, min: 35.0, max: 120.0)
        let pa = clamp(physicalActivityIndex, min: 0.0, max: 45.0)

        let male = 100.27 - 0.296 * age - 0.369 * wc - 0.155 * rhr + 0.226 * pa
        let female = 74.736 - 0.247 * age - 0.259 * wc - 0.114 * rhr + 0.198 * pa

        let raw: Double
        switch biologicalSex {
        case .male: raw = male
        case .female: raw = female
        case .unspecified: raw = (male + female) / 2.0
        }
        return clamp(raw, min: 15.0, max: 85.0)
    }

    /// Referência populacional saudável do HUNT3 (Loe et al., 2013 / Nes et al., 2014) para VO2pico por idade e sexo.
    static func huntAgeNormVO2Peak(ageYears: Double, biologicalSex: BiologicalSexOption) -> Double {
        let age = clamp(ageYears, min: 18.0, max: 95.0)
        let male = 63.8 - 0.387 * age
        let female = 51.0 - 0.320 * age
        switch biologicalSex {
        case .male: return male
        case .female: return female
        case .unspecified: return (male + female) / 2.0
        }
    }

    /// Converte VO2pico (direto do HealthKit ou estimado via NTNU/HUNT) em Idade de Condicionamento (Fitness Age).
    static func evaluateNTNUFitnessAge(
        ageYears: Double,
        biologicalSex: BiologicalSexOption,
        directVO2Max: Double?,
        waistCircumferenceCm: Double?,
        restingHeartRateBpm: Double,
        physicalActivityIndex: Double
    ) -> NTNUFitnessAgeResult {
        let defaultWaist: Double = switch biologicalSex {
        case .male: 88.0
        case .female: 78.0
        case .unspecified: 83.0
        }
        let measuredVO2 = directVO2Max.flatMap { $0.isFinite && $0 >= 15.0 ? min($0, 85.0) : nil }
        let vo2 = measuredVO2
            ?? ntnuHuntVO2Peak(
                ageYears: ageYears,
                biologicalSex: biologicalSex,
                waistCircumferenceCm: waistCircumferenceCm ?? defaultWaist,
                restingHeartRateBpm: restingHeartRateBpm,
                physicalActivityIndex: physicalActivityIndex
            )

        let norm = huntAgeNormVO2Peak(ageYears: ageYears, biologicalSex: biologicalSex)
        let rawFitnessAge: Double
        switch biologicalSex {
        case .male:
            rawFitnessAge = (63.8 - vo2) / 0.387
        case .female:
            rawFitnessAge = (51.0 - vo2) / 0.320
        case .unspecified:
            rawFitnessAge = (57.4 - vo2) / 0.3535
        }
        return NTNUFitnessAgeResult(
            estimatedVO2Peak: vo2,
            fitnessAgeYears: clamp(rawFitnessAge, min: 18.0, max: 95.0),
            ageNormVO2Peak: norm,
            usedDirectVO2Max: measuredVO2 != nil
        )
    }

    // MARK: - 4. Camada Opcional — Levine PhenoAge (2018) com Conversão de Unidades Brasileiras

    /// Calcula a PhenoAge de Levine et al. (2018) com divisor exato `0.09165`,
    /// conversão obrigatória das unidades laboratoriais brasileiras (incluindo PCR-us `mg/L ÷ 10 → mg/dL`),
    /// trava etária `>= 20 anos` e alerta de infecção/inflamação aguda (`PCR > 10 mg/L`).
    static func evaluateLevinePhenoAge(
        input: PhenoAgeLabInput,
        chronologicalAgeYears: Double
    ) -> PhenoAgeEvaluation {
        let crpMgDL = max(0.001, input.crpMgDL)
        guard chronologicalAgeYears >= PhenoAgeLabInput.minimumAgeYears else {
            return PhenoAgeEvaluation(
                isEligibleByAge: false,
                phenoAgeYears: nil,
                deltaYears: nil,
                mortalityScore10Year: nil,
                linearPredictorXB: nil,
                isAcuteInflammationWarning: input.isAcuteCRPFlagged,
                warningMessage: "A calibração clínica Levine PhenoAge é validada apenas para adultos com 20 anos ou mais.",
                convertedCRPmgDL: crpMgDL
            )
        }

        let albGL = clamp(input.albuminGL, min: 15.0, max: 65.0)
        let creatUmolL = clamp(input.creatinineUmolL, min: 20.0, max: 800.0)
        let glucMmolL = clamp(input.glucoseMmolL, min: 2.0, max: 35.0)
        let lymph = clamp(input.lymphocytePercent, min: 1.0, max: 85.0)
        let mcv = clamp(input.mcvFL, min: 55.0, max: 135.0)
        let rdw = clamp(input.rdwPercent, min: 9.0, max: 30.0)
        let alp = clamp(input.alkalinePhosphataseUL, min: 15.0, max: 600.0)
        let wbc = clamp(input.wbc10e3PerUL, min: 1.0, max: 40.0)

        // Fórmula exata de Levine et al. (2018)
        let xb = -19.9067
            - 0.0336 * albGL
            + 0.0095 * creatUmolL
            + 0.1953 * glucMmolL
            + 0.0954 * log(crpMgDL)
            - 0.0120 * lymph
            + 0.0268 * mcv
            + 0.3306 * rdw
            + 0.0019 * alp
            + 0.0554 * wbc
            + 0.0804 * chronologicalAgeYears

        let gamma = 0.0076927
        let cumulativeHazardScale = (exp(120.0 * gamma) - 1.0) / gamma
        let negLnOneMinusM = exp(xb) * cumulativeHazardScale
        let mortalityM = clamp(1.0 - exp(-negLnOneMinusM), min: 0.0, max: 0.999999999)

        // PhenoAge = 141.50225 + ln(-0.00553 * ln(1 - M)) / 0.09165
        // Usando -ln(1 - M) = negLnOneMinusM diretamente evita perda de precisão para M muito pequeno.
        let phenoAge = 141.50225 + log(max(1e-15, 0.00553 * negLnOneMinusM)) / 0.09165
        let safePhenoAge = clamp(phenoAge, min: 10.0, max: 115.0)
        let delta = safePhenoAge - chronologicalAgeYears

        let isAcute = input.isAcuteCRPFlagged
        let warning: String? = isAcute
            ? String(
                format: "PCR-us elevada (%.1f mg/L > 10 mg/L) sugere inflamação ou infecção recente. " +
                    "A calibração PhenoAge foi sinalizada e não deve ser interpretada como envelhecimento basal até nova coleta em repouso.",
                locale: DecimalFormat.locale,
                input.crpMgL
            )
            : nil

        return PhenoAgeEvaluation(
            isEligibleByAge: true,
            phenoAgeYears: safePhenoAge,
            deltaYears: delta,
            mortalityScore10Year: mortalityM,
            linearPredictorXB: xb,
            isAcuteInflammationWarning: isAcute,
            warningMessage: warning,
            convertedCRPmgDL: crpMgDL
        )
    }

    // MARK: - 5. Motor Completo (Janela Dupla 90–180d + 30d Pace + Desconto de Colinearidade)

    static let trendMinimumDays = 14

    /// Idade biológica há 5, 4, … 1 mês, só com o que existia até aquele dia. Meses sem histórico suficiente ficam de fora.
    static func trend(
        history: [DailyBaselineSample],
        current: BiologicalAgeResult,
        lastDay: Date,
        localProfile: BiologyLocalProfile,
        phenoAgeInput: PhenoAgeLabInput? = nil,
        calendar: Calendar = .current
    ) -> [BiologyTrendPoint] {
        let today = calendar.startOfDay(for: lastDay)
        let past = (1...5).reversed().compactMap { months -> BiologyTrendPoint? in
            let cutoff = calendar.addingDays(-30 * months, to: today)
            let known = history.filter { $0.date <= cutoff }
            guard known.filter(\.hasAnyBiometricData).count >= trendMinimumDays else { return nil }
            let result = compute(
                rawMetrics: nil,
                summary: nil,
                history: known,
                localProfile: localProfile,
                phenoAgeInput: phenoAgeInput,
                calendar: calendar
            )
            return BiologyTrendPoint(monthsAgo: months, biologicalAgeYears: result.biologicalAgeYears)
        }
        return past + [BiologyTrendPoint(monthsAgo: 0, biologicalAgeYears: current.biologicalAgeYears)]
    }

    static func compute(
        rawMetrics: RawDayMetrics?,
        summary: ComputedDaySummary?,
        history: [DailyBaselineSample],
        localProfile: BiologyLocalProfile = .default,
        phenoAgeInput: PhenoAgeLabInput? = nil,
        calendar: Calendar = .current
    ) -> BiologicalAgeResult {
        let resolvedAge = Double(
            localProfile.ageYearsOverride
                ?? rawMetrics?.biometricProfile.ageYears
                ?? Int(defaultFallbackAgeYears)
        )
        let resolvedSex: BiologicalSexOption = localProfile.biologicalSexOverride
            ?? rawMetrics?.biometricProfile.biologicalSex
            ?? .unspecified

        // Combina histórico ordenado + dia atual se ainda não estiver no histórico
        var allSamples = history.sorted { $0.date < $1.date }
        if let raw = rawMetrics {
            let today = DailyBaselineSample.make(from: raw, summary: summary, calendar: calendar)
            if !allSamples.contains(where: { $0.dayKey == today.dayKey }) {
                allSamples.append(today)
            }
        }

        // Dias de calendário até o dia avaliado (não as últimas N entradas, que pulavam semanas sem relógio).
        let lastDay = rawMetrics?.date ?? allSamples.last?.date ?? .distantPast
        func samples(inLast days: Int) -> [DailyBaselineSample] {
            let windowStart = calendar.addingDays(1 - days, to: calendar.startOfDay(for: lastDay))
            return allSamples.filter { $0.date >= windowStart && $0.date <= lastDay }
        }
        let longTermSamples = samples(inLast: longWindowDays)
        let recent30Samples = samples(inLast: recentWindowDays)
        let validHistoryDays = longTermSamples.filter(\.hasAnyBiometricData).count
        let validRecentDays = recent30Samples.filter(\.hasAnyBiometricData).count

        // Avaliar os sinais fisiológicos na janela longa (90–180d) e na janela recente (30d)
        let longEval = evaluateWindow(
            samples: longTermSamples,
            rawMetrics: rawMetrics,
            ageYears: resolvedAge,
            biologicalSex: resolvedSex,
            waistCircumferenceCm: localProfile.waistCircumferenceCm ?? rawMetrics?.waistCircumferenceCm
        )
        let recentEval = evaluateWindow(
            samples: recent30Samples,
            rawMetrics: rawMetrics,
            ageYears: resolvedAge,
            biologicalSex: resolvedSex,
            waistCircumferenceCm: localProfile.waistCircumferenceCm ?? rawMetrics?.waistCircumferenceCm
        )

        var drivers = longEval.drivers
        var combinedDelta = longEval.totalDeltaYears

        // Camada opcional: Calibração Clínica Levine PhenoAge (2018)
        let phenoEval: PhenoAgeEvaluation? = phenoAgeInput.map {
            evaluateLevinePhenoAge(input: $0, chronologicalAgeYears: resolvedAge)
        }
        if let pheno = phenoEval,
           pheno.isEligibleByAge,
           !pheno.isAcuteInflammationWarning,
           let phenoDelta = pheno.deltaYears,
           let phenoAge = pheno.phenoAgeYears {
            // Mescla transparente: 55% biomarcadores clínicos PhenoAge + 45% estilo de vida/wearable
            let blended = 0.55 * phenoDelta + 0.45 * combinedDelta
            let clinicalAdjustment = blended - combinedDelta
            combinedDelta = blended
            drivers.append(
                BiologicalAgeDriver(
                    id: "phenoage_clinical",
                    category: .phenoAge,
                    title: "Calibração Clínica (PhenoAge)",
                    symbolName: "cross.vial.fill",
                    impactYears: clinicalAdjustment,
                    rawImpactYears: phenoDelta,
                    isInCardiorespiratoryCluster: false,
                    observedAverageText: String(format: "PhenoAge %.1f anos", locale: DecimalFormat.locale, phenoAge),
                    targetText: String(format: "Idade atual %.1f anos", locale: DecimalFormat.locale, resolvedAge),
                    explanation: String(
                        format: "Seus 9 marcadores laboratoriais indicam PhenoAge de %.1f anos (Δ %+.1f anos), calibrando a estimativa comportamental.",
                        locale: DecimalFormat.locale,
                        phenoAge,
                        phenoDelta
                    )
                )
            )
        }

        // Teto realista absoluto de ±10 anos
        let clampedDelta = clamp(combinedDelta, min: -maxAbsDeltaYears, max: maxAbsDeltaYears)
        let bioAge = resolvedAge + clampedDelta

        // Ritmo de Envelhecimento (Pace of Aging): janela recente 30d vs. longo prazo e meta saudável
        let paceRaw: Double
        if validHistoryDays >= 14, validRecentDays >= minRecentDaysForPace {
            let drift = recentEval.totalDeltaYears - longEval.totalDeltaYears
            // Base ancorada no estado recente: hábitos excelentes sustentam ritmo ~0.75x–0.90x;
            // piora recente acelera acima de 1.0x.
            paceRaw = 1.0 + (recentEval.totalDeltaYears * 0.055) + (drift * 0.22)
        } else {
            paceRaw = 1.0 + (clampedDelta * 0.045)
        }
        let pace = clamp((paceRaw * 10.0).rounded() / 10.0, min: minPaceOfAging, max: maxPaceOfAging)
        let paceLabel: String
        if pace <= 0.85 {
            paceLabel = "Desacelerado"
        } else if pace <= 1.05 {
            paceLabel = "Equilibrado"
        } else if pace <= 1.2 {
            paceLabel = "Levemente acelerado"
        } else {
            paceLabel = "Acelerado"
        }

        // Incerteza dinâmica: mais estreita com histórico amplo (>= 60d), sinais completos e PhenoAge
        let historyCoverage = clamp(Double(validHistoryDays) / 90.0, min: 0.0, max: 1.0)
        let signalCoverage = clamp(Double(longEval.activeSignalsCount) / 7.0, min: 0.0, max: 1.0)
        let phenoBonus = (phenoEval?.isEligibleByAge == true && phenoEval?.isAcuteInflammationWarning == false) ? 0.35 : 0.0
        let rawUncertainty = 2.9 - (historyCoverage * 0.9) - (signalCoverage * 0.75) - phenoBonus
        let uncertainty = (clamp(rawUncertainty, min: 0.8, max: 3.2) * 10.0).rounded() / 10.0

        // Copy editorial orientada a hábitos (sem linguagem diagnóstica)
        let (headline, narrative): (String, String) = {
            if clampedDelta <= -1.5 {
                return (
                    "Construa sobre seus Hábitos Saudáveis",
                    "Seus marcadores de condicionamento, sono e recuperação estão consistentes com uma idade biológica mais jovem que sua idade atual. Manter a constância no sono e no movimento preserva essa vantagem."
                )
            } else if clampedDelta < 0.4 {
                return (
                    "Base Sólida para Evoluir",
                    "Seus indicadores diários estão bem alinhados com sua idade cronológica. Pequenos ganhos em regularidade do sono, minutos semanais de exercício e força tendem a reduzir seu ritmo de envelhecimento."
                )
            } else {
                return (
                    "Oportunidade Clara de Ajuste nos Hábitos",
                    "Alguns fatores de rotina — como duração do sono, volume aeróbio ou FC de repouso — estão puxando sua estimativa para cima. Focar nos fatores em destaque ajuda a reverter essa tendência gradualmente."
                )
            }
        }()

        let overviewCards = buildOverviewCards(
            eval: longEval,
            phenoEval: phenoEval,
            resolvedAge: resolvedAge
        )

        return BiologicalAgeResult(
            chronologicalAgeYears: resolvedAge,
            biologicalAgeYears: bioAge,
            deltaYears: clampedDelta,
            uncertaintyYears: uncertainty,
            paceOfAging: pace,
            paceLabel: paceLabel,
            estimatedMaxHeartRateBpm: BiometricProfile.tanakaMaxHeartRate(ageYears: Int(resolvedAge)),
            fitnessAge: longEval.fitnessAge,
            cardiorespiratoryDiscountFactor: longEval.cardiorespiratoryDiscountFactor,
            evaluatedHistoryDays: validHistoryDays,
            activeSignalsCount: longEval.activeSignalsCount,
            totalPossibleSignalsCount: 8,
            drivers: drivers,
            overviewCards: overviewCards,
            phenoAgeCalibration: phenoEval,
            headline: headline,
            narrative: narrative,
            wellnessDisclaimer: wellnessDisclaimer,
            ageIsAssumed: localProfile.ageYearsOverride == nil && rawMetrics?.biometricProfile.ageYears == nil
        )
    }

    // MARK: - Window Evaluator (Gompertz Drivers + Cardiorespiratory Collinearity Discount)

    private struct WindowEvaluation {
        let drivers: [BiologicalAgeDriver]
        let totalDeltaYears: Double
        let cardiorespiratoryDiscountFactor: Double
        let activeSignalsCount: Int
        let fitnessAge: NTNUFitnessAgeResult
        let avgSleepMinutes: Double?
        let avgSleepScore: Double?
        let avgWeeklyExerciseMinutes: Double?
        let avgSteps: Double?
        let avgWeeklyStrengthMinutes: Double?
        let avgHRVMs: Double?
        let hrvLabel: String
        let avgRHR: Double?
        let avgLeanMassKg: Double?
    }

    private struct RawDriverSpec {
        let id: String
        let category: BiologicalAgeDriverCategory
        let title: String
        let symbolName: String
        let rawDeltaYears: Double
        let isCardiorespiratoryCluster: Bool
        let observedAverageText: String
        let targetText: String
        let explanation: String
    }

    private static func evaluateWindow(
        samples: [DailyBaselineSample],
        rawMetrics: RawDayMetrics?,
        ageYears: Double,
        biologicalSex: BiologicalSexOption,
        waistCircumferenceCm: Double?
    ) -> WindowEvaluation {
        var specs: [RawDriverSpec] = []

        // 1. Qualidade & Duração do Sono (meta saudável: 7–9h e Sleep Score >= 78)
        let sleepMinsValues = samples.map(\.totalSleepMinutes).filter { $0 > 0 }.map(Double.init)
        let avgSleepMins = mean(sleepMinsValues)
        // Nota de sono real só quando cobre a janela; senão é estimada pelas horas, igual em todos os pontos.
        // Nunca usa a nota de uma noite (a de hoje) no lugar da média de 6 meses.
        let sleepNights = samples.filter { $0.totalSleepMinutes > 0 }
        let sleepScores = sleepNights.compactMap(\.sleepScore).map(Double.init)
        let avgSleepScore: Double? = coversWindow(sleepScores.count, of: sleepNights.count)
            ? mean(sleepScores)
            : nil
        let goals = targets(forAgeYears: ageYears)
        if let mins = avgSleepMins {
            let hours = mins / 60.0
            let scoreNorm = avgSleepScore ?? clamp((hours / 7.5) * 82.0, min: 45.0, max: 96.0)
            // HR = 1.0 em 7.5h e Sleep Score 80; sono curto (< 7h) ou score baixo eleva HR
            let hrDuration: Double
            if hours < goals.sleepMinHours {
                hrDuration = 1.0 + pow(goals.sleepMinHours - hours, 1.25) * 0.075
            } else if hours <= goals.sleepMaxHours {
                let closeness = 1.0 - abs(hours - goals.sleepIdealHours) / 1.5
                hrDuration = 1.0 - max(0.0, closeness) * 0.045
            } else {
                hrDuration = 1.0 + (hours - goals.sleepMaxHours) * 0.04
            }
            let hrQuality = 1.0 + ((78.0 - scoreNorm) / 100.0) * 0.14
            let combinedHR = clamp(hrDuration * hrQuality, min: 0.90, max: 1.24)
            let rawDelta = gompertzDeltaYears(hazardRatio: combinedHR)
            let durText = DurationFormatter.formatHoursMinutes(totalMinutes: Int(mins.rounded()))
            let scoreSuffix = avgSleepScore.map { " • Nota média \(Int($0.rounded()))%" } ?? ""
            let explanation = rawDelta > 0.04
                ? "Sua média de sono (\(durText)\(scoreSuffix)) está fora da meta de \(goals.sleepRangeText) para a sua idade. Priorizar um horário fixo para deitar ajuda a reduzir esse impacto."
                : "Sua média de sono (\(durText)\(scoreSuffix)) está dentro da faixa saudável de \(goals.sleepRangeText) para a sua idade, favorecendo a recuperação celular e autonômica."
            specs.append(
                RawDriverSpec(
                    id: "driver_sleep",
                    category: .sleep,
                    title: "Pontuação Média de Sono",
                    symbolName: "bed.double.fill",
                    rawDeltaYears: rawDelta,
                    isCardiorespiratoryCluster: false,
                    observedAverageText: durText,
                    targetText: goals.sleepRangeText,
                    explanation: explanation
                )
            )
        }

        // 2. Minutos de Exercício Semanais (meta saudável: >= 150 min/sem ou 70–100m Z1–Z3 + 7–10m Z4–Z5)
        let dailyExerciseValues: [Double] = samples.compactMap { s in
            if let appleEx = s.appleExerciseMinutes, appleEx.isFinite, appleEx > 0 {
                return appleEx
            }
            if s.workoutMinutes > 0 {
                return Double(s.workoutMinutes)
            }
            return s.hasAnyBiometricData ? 0.0 : nil
        }
        let avgWeeklyExercise: Double? = mean(dailyExerciseValues).map { $0 * 7.0 }
        if let weeklyEx = avgWeeklyExercise {
            // Âncora HR = 1.0 em 150 min/sem (WHO / zonas alvo); benefícios crescentes até ~420 min/sem
            let hr: Double
            let anchor = goals.weeklyExerciseAnchorMinutes
            if weeklyEx >= anchor {
                let extra = min(300.0, weeklyEx - anchor)
                hr = 1.0 - (extra / 300.0) * 0.19
            } else {
                let deficit = (anchor - weeklyEx) / anchor
                hr = 1.0 + deficit * 0.20
            }
            let rawDelta = gompertzDeltaYears(hazardRatio: hr)
            let formattedWeekly = DurationFormatter.formatHoursMinutes(totalMinutes: Int(weeklyEx.rounded()))
            let explanation = rawDelta < -0.04
                ? "Média de \(formattedWeekly)/sem de exercício ativo — acima da referência de \(goals.weeklyExerciseText)/sem para a sua idade, protegendo sua capacidade cardiorrespiratória."
                : "Média de \(formattedWeekly)/sem de exercício. Aumentar gradualmente blocos aeróbios Z1–Z3 (70–100 min/sem) e Z4–Z5 (7–10+ min/sem) traz forte benefício."
            specs.append(
                RawDriverSpec(
                    id: "driver_exercise",
                    category: .exercise,
                    title: "Minutos de Exercício",
                    symbolName: "figure.run",
                    rawDeltaYears: rawDelta,
                    isCardiorespiratoryCluster: true,
                    observedAverageText: "\(formattedWeekly)/sem",
                    targetText: "≥ \(goals.weeklyExerciseText)/sem",
                    explanation: explanation
                )
            )
        }

        // 3. Passos Diários (meta baseada em idade: >= 8.000/dia se < 60a; >= 5.600/dia se >= 60a)
        let stepsValues = samples.compactMap(\.steps).filter { $0 > 0 }.map(Double.init)
        let avgSteps = mean(stepsValues)
        let stepsTarget: Double = ageYears >= 60.0 ? 5_600.0 : 8_000.0
        if let steps = avgSteps {
            let ratio = steps / stepsTarget
            let hr: Double
            if ratio >= 1.0 {
                let surplus = min(0.75, ratio - 1.0)
                hr = 1.0 - (surplus / 0.75) * 0.10
            } else {
                let deficit = min(1.0, 1.0 - ratio)
                hr = 1.0 + deficit * 0.16
            }
            let rawDelta = gompertzDeltaYears(hazardRatio: hr)
            let explanation = rawDelta < -0.04
                ? "Média de \(DecimalFormat.string(Int(steps.rounded()))) passos/dia, superando a meta de \(DecimalFormat.string(Int(stepsTarget))) passos para sua faixa etária."
                : "Média de \(DecimalFormat.string(Int(steps.rounded()))) passos/dia (meta ≥ \(DecimalFormat.string(Int(stepsTarget)))). Pequenas caminhadas ao longo do dia reduzem o tempo sedentário."
            specs.append(
                RawDriverSpec(
                    id: "driver_steps",
                    category: .steps,
                    title: "Passos Diários",
                    symbolName: "figure.walk",
                    rawDeltaYears: rawDelta,
                    isCardiorespiratoryCluster: false,
                    observedAverageText: "\(DecimalFormat.string(Int(steps.rounded())))/dia",
                    targetText: "≥ \(DecimalFormat.string(Int(stepsTarget)))/dia",
                    explanation: explanation
                )
            )
        }

        // 4. Treino de Força (meta saudável: >= 40 min/sem — Momma et al. 2022)
        let validDaysForStrength = max(1, samples.filter(\.hasAnyBiometricData).count)
        let totalStrengthMins = samples.compactMap(\.strengthWorkoutMinutes).reduce(0, +)
        let hasWorkoutHistory = samples.contains(where: { $0.workoutCount > 0 || ($0.strengthWorkoutMinutes ?? 0) > 0 })
        let avgWeeklyStrength: Double? = hasWorkoutHistory
            ? (Double(totalStrengthMins) / Double(validDaysForStrength)) * 7.0
            : nil
        if let weeklyStrength = avgWeeklyStrength {
            let hr: Double
            if weeklyStrength >= 40.0 {
                let bonus = min(80.0, weeklyStrength - 40.0)
                hr = 1.0 - (0.04 + (bonus / 80.0) * 0.05)
            } else {
                let deficit = (40.0 - weeklyStrength) / 40.0
                hr = 1.0 + deficit * 0.05
            }
            let rawDelta = gompertzDeltaYears(hazardRatio: hr)
            let formattedStrength = DurationFormatter.formatHoursMinutes(totalMinutes: Int(weeklyStrength.rounded()))
            let explanation = rawDelta < -0.04
                ? "Você realiza em média \(formattedStrength)/sem de força, atingindo a meta de ≥ 0h 40m/sem associada à preservação de massa magra."
                : "Média de \(formattedStrength)/sem em treino de força. Incluir 2 sessões curtas (≥ 0h 40m/sem) protege força muscular e metabolismo."
            specs.append(
                RawDriverSpec(
                    id: "driver_strength",
                    category: .strength,
                    title: "Treino de Força",
                    symbolName: "dumbbell.fill",
                    rawDeltaYears: rawDelta,
                    isCardiorespiratoryCluster: false,
                    observedAverageText: "\(formattedStrength)/sem",
                    targetText: "≥ 0h 40m/sem",
                    explanation: explanation
                )
            )
        }

        // 5. Variabilidade da FC — VFC (RMSSD) ou VFC (SDNN) (sempre explícita!)
        let rmssdVals = samples.compactMap(\.nightLnRMSSD).filter(\.isFinite).map { exp($0) }
        let sdnnVals = samples.compactMap { s -> Double? in
            if let ln = s.nightLnSDNN, ln.isFinite { return exp(ln) }
            return s.hrvSdnAvgMs
        }.filter { $0.isFinite && $0 > 0 }

        // RMSSD só substitui o SDNN quando cobre a janela: poucas noites recentes com RMSSD não trocam a métrica.
        let useRMSSD = !rmssdVals.isEmpty
            && (sdnnVals.isEmpty || (rmssdVals.count >= 4 && coversWindow(rmssdVals.count, of: sdnnVals.count)))
        let hrvLabel = useRMSSD ? "VFC (RMSSD)" : "VFC (SDNN)"
        let avgHRV: Double? = useRMSSD ? mean(rmssdVals) : mean(sdnnVals)
        if let hrvMs = avgHRV {
            let ageInt = Int(ageYears.rounded())
            let refMs = useRMSSD
                ? BaselineEngine.lifelinesRMSSDPriorMs(ageYears: ageInt, biologicalSex: biologicalSex)
                : BaselineEngine.lifelinesSDNNPriorMs(ageYears: ageInt, biologicalSex: biologicalSex)
            let logDiff = log(max(8.0, hrvMs)) - log(max(8.0, refMs))
            // logDiff > 0 (VFC acima da referência etária) reduz HR; < 0 aumenta HR
            let hr = clamp(exp(-logDiff * 0.24), min: 0.84, max: 1.22)
            let rawDelta = gompertzDeltaYears(hazardRatio: hr)
            let explanation = rawDelta < -0.04
                ? "Sua \(hrvLabel) média (\(String(format: "%.1f", locale: DecimalFormat.locale, hrvMs)) ms) está acima da referência etária (\(String(format: "%.0f", refMs)) ms), sinalizando boa resiliência autonômica."
                : "Sua \(hrvLabel) média (\(String(format: "%.1f", locale: DecimalFormat.locale, hrvMs)) ms) está abaixo da referência etária (\(String(format: "%.0f", refMs)) ms). Sono regular e controle de estresse ajudam a elevá-la."
            specs.append(
                RawDriverSpec(
                    id: "driver_hrv",
                    category: .hrv,
                    title: hrvLabel,
                    symbolName: "waveform.path.ecg",
                    rawDeltaYears: rawDelta,
                    isCardiorespiratoryCluster: true,
                    observedAverageText: String(format: "%.1f ms", locale: DecimalFormat.locale, hrvMs),
                    targetText: String(format: "≥ %.0f ms", refMs),
                    explanation: explanation
                )
            )
        }

        // 6. FC de Repouso (meta saudável: < 60 bpm H / < 64 bpm M)
        let rhrVals = samples.compactMap { $0.restingHeartRateBpm ?? $0.nightLowest30mHRBpm }.filter { $0.isFinite && $0 >= 30 }
        let avgRHR = mean(rhrVals) ?? rawMetrics?.restingHeartRateBpm
        let rhrTarget: Double = switch biologicalSex {
        case .male: goals.restingHRTargetMaleBpm
        case .female: goals.restingHRTargetFemaleBpm
        case .unspecified: (goals.restingHRTargetMaleBpm + goals.restingHRTargetFemaleBpm) / 2.0
        }
        if let rhr = avgRHR {
            let diffFromTarget = rhr - rhrTarget // negativo = mais baixa (melhor)
            let hr: Double
            if diffFromTarget <= 0 {
                let improvement = min(15.0, -diffFromTarget)
                hr = 1.0 - (improvement / 15.0) * 0.11
            } else {
                hr = 1.0 + min(0.28, diffFromTarget * 0.011)
            }
            let rawDelta = gompertzDeltaYears(hazardRatio: hr)
            let explanation = rawDelta < -0.04
                ? "FC de repouso média de \(String(format: "%.1f", locale: DecimalFormat.locale, rhr)) bpm, abaixo do alvo de \(Int(rhrTarget)) bpm — refletindo boa eficiência cardiovascular."
                : "FC de repouso média de \(String(format: "%.1f", locale: DecimalFormat.locale, rhr)) bpm (alvo < \(Int(rhrTarget)) bpm). Treino aeróbio leve regular e recuperação adequada tendem a reduzi-la."
            specs.append(
                RawDriverSpec(
                    id: "driver_rhr",
                    category: .restingHR,
                    title: "FC de Repouso",
                    symbolName: "heart.fill",
                    rawDeltaYears: rawDelta,
                    isCardiorespiratoryCluster: true,
                    observedAverageText: String(format: "%.1f bpm", locale: DecimalFormat.locale, rhr),
                    targetText: "< \(Int(rhrTarget)) bpm",
                    explanation: explanation
                )
            )
        }

        // 7. VO2max (HealthKit direto OU fallback NTNU/HUNT)
        // O app grava a leitura MAIS RECENTE de VO2max em cada dia que você abre (e no dia de hoje):
        // a mesma medição repetida não pode pesar 10x mais que as outras. Cada leitura conta uma vez.
        let vo2Vals = distinctReadings(samples.compactMap(\.vo2MaxMlKgMin).filter { $0.isFinite && $0 >= 15.0 })
        let directVO2 = mean(vo2Vals) ?? rawMetrics?.vo2MaxMlKgMin
        // Converte minutos semanais de exercício para escala do índice PA do estudo HUNT (0–45)
        let inferredPAIndex = clamp(((avgWeeklyExercise ?? 120.0) / 150.0) * 15.0, min: 0.0, max: 35.0)
        let fitnessAge = evaluateNTNUFitnessAge(
            ageYears: ageYears,
            biologicalSex: biologicalSex,
            directVO2Max: directVO2,
            waistCircumferenceCm: waistCircumferenceCm,
            restingHeartRateBpm: avgRHR ?? rhrTarget,
            physicalActivityIndex: inferredPAIndex
        )
        let hasFitnessSignal = directVO2 != nil || avgRHR != nil || avgWeeklyExercise != nil
        if hasFitnessSignal {
            let deltaMETs = (fitnessAge.estimatedVO2Peak - fitnessAge.ageNormVO2Peak) / 3.5
            // Cada +1 MET reduz mortalidade por todas as causas em ~12–13% (Kodama 2009 / Mandsager 2018)
            // A referência HUNT é de adultos (20+). Abaixo de 18 o VO2max só pode ajudar, nunca envelhecer.
            let hr = clamp(pow(0.88, deltaMETs), min: 0.72, max: isUnderAdultReferenceAge(ageYears) ? 1.0 : 1.38)
            let rawDelta = gompertzDeltaYears(hazardRatio: hr)
            let sourceTag = fitnessAge.usedDirectVO2Max ? "HealthKit" : "Estimativa NTNU/HUNT"
            let explanation = rawDelta < -0.04
                ? "VO2max de \(String(format: "%.1f", locale: DecimalFormat.locale, fitnessAge.estimatedVO2Peak)) mL/kg/min (\(sourceTag)), acima da referência de \(String(format: "%.1f", locale: DecimalFormat.locale, fitnessAge.ageNormVO2Peak)) para sua idade."
                : "VO2max de \(String(format: "%.1f", locale: DecimalFormat.locale, fitnessAge.estimatedVO2Peak)) mL/kg/min (\(sourceTag), referência \(String(format: "%.1f", locale: DecimalFormat.locale, fitnessAge.ageNormVO2Peak))). Intervalados leves e volume aeróbio elevam esse marcador."
            specs.append(
                RawDriverSpec(
                    id: "driver_vo2max",
                    category: .vo2Max,
                    title: "VO2max (Aptidão Aeróbia)",
                    symbolName: "lungs.fill",
                    rawDeltaYears: rawDelta,
                    isCardiorespiratoryCluster: true,
                    observedAverageText: String(format: "%.1f mL/kg/min", locale: DecimalFormat.locale, fitnessAge.estimatedVO2Peak),
                    targetText: String(format: "≥ %.1f", locale: DecimalFormat.locale, fitnessAge.ageNormVO2Peak),
                    explanation: explanation
                )
            )
        }

        // 8. Massa Magra (opcional, apenas quando presente no HealthKit)
        let leanMassVals = distinctReadings(samples.compactMap(\.leanBodyMassKg).filter { $0.isFinite && $0 >= 25.0 })
        let avgLeanMass = mean(leanMassVals) ?? rawMetrics?.leanBodyMassKg
        if let leanKg = avgLeanMass {
            let refLean: Double = switch biologicalSex {
            case .male: 56.0
            case .female: 42.0
            case .unspecified: 49.0
            }
            let diffRatio = (leanKg - refLean) / refLean
            // Referência de massa magra é de adulto: um adolescente em crescimento não é punido por estar abaixo dela.
            let hr = clamp(1.0 - diffRatio * 0.14, min: 0.94, max: isUnderAdultReferenceAge(ageYears) ? 1.0 : 1.08)
            let rawDelta = gompertzDeltaYears(hazardRatio: hr)
            specs.append(
                RawDriverSpec(
                    id: "driver_lean_mass",
                    category: .leanMass,
                    title: "Massa Magra",
                    symbolName: "figure.strengthtraining.traditional",
                    rawDeltaYears: rawDelta,
                    isCardiorespiratoryCluster: false,
                    observedAverageText: String(format: "%.1f kg", locale: DecimalFormat.locale, leanKg),
                    targetText: "Preservação muscular",
                    explanation: "Massa magra registrada de \(String(format: "%.1f", locale: DecimalFormat.locale, leanKg)) kg. Manter musculação e ingestão proteica adequada preserva a reserva metabólica."
                )
            )
        }

        // Desconto de Colinearidade no Cluster Cardiorrespiratório (VO2max + RHR + VFC + Exercício)
        let cardioCount = specs.filter(\.isCardiorespiratoryCluster).count
        let discountFactor: Double = cardioCount >= 2
            ? (1.0 / (1.0 + 0.18 * Double(cardioCount - 1)))
            : 1.0

        let finalDrivers: [BiologicalAgeDriver] = specs.map { spec in
            let adjusted = spec.isCardiorespiratoryCluster
                ? (spec.rawDeltaYears * discountFactor)
                : spec.rawDeltaYears
            return BiologicalAgeDriver(
                id: spec.id,
                category: spec.category,
                title: spec.title,
                symbolName: spec.symbolName,
                impactYears: adjusted,
                rawImpactYears: spec.rawDeltaYears,
                isInCardiorespiratoryCluster: spec.isCardiorespiratoryCluster,
                observedAverageText: spec.observedAverageText,
                targetText: spec.targetText,
                explanation: spec.explanation
            )
        }

        let totalDelta = finalDrivers.reduce(0.0) { $0 + $1.impactYears }
        return WindowEvaluation(
            drivers: finalDrivers,
            totalDeltaYears: totalDelta,
            cardiorespiratoryDiscountFactor: discountFactor,
            activeSignalsCount: finalDrivers.count,
            fitnessAge: fitnessAge,
            avgSleepMinutes: avgSleepMins,
            avgSleepScore: avgSleepScore,
            avgWeeklyExerciseMinutes: avgWeeklyExercise,
            avgSteps: avgSteps,
            avgWeeklyStrengthMinutes: avgWeeklyStrength,
            avgHRVMs: avgHRV,
            hrvLabel: hrvLabel,
            avgRHR: avgRHR,
            avgLeanMassKg: avgLeanMass
        )
    }

    private static func buildOverviewCards(
        eval: WindowEvaluation,
        phenoEval: PhenoAgeEvaluation?,
        resolvedAge: Double
    ) -> [BiologyOverviewCard] {
        let goals = targets(forAgeYears: resolvedAge)
        var cards: [BiologyOverviewCard] = []

        // 1. Aptidão Cardiorrespiratória (VO2max + Fitness Age)
        let vo2Diff = eval.fitnessAge.estimatedVO2Peak - eval.fitnessAge.ageNormVO2Peak
        let vo2Rating: BiologyMetricRating = vo2Diff >= 2.0 ? .excellent : (vo2Diff >= -1.0 ? .good : (vo2Diff >= -4.0 ? .fair : .attention))
        cards.append(
            BiologyOverviewCard(
                id: "overview_vo2",
                title: "VO2max & Aptidão",
                valueText: String(format: "%.1f", locale: DecimalFormat.locale, eval.fitnessAge.estimatedVO2Peak),
                subtitle: resolvedAge < 18.0
                    // A conta de idade de condicionamento (HUNT) só vale para adultos.
                    ? "Idade de condicionamento só a partir dos 18 anos"
                    : String(format: "Idade de condicionamento: %.1f anos", locale: DecimalFormat.locale, eval.fitnessAge.fitnessAgeYears),
                rating: vo2Rating,
                symbolName: "lungs.fill"
            )
        )

        // 2. Recuperação Autonômica (VFC explícita)
        if let hrv = eval.avgHRVMs {
            let hrvDriver = eval.drivers.first { $0.category == .hrv }
            let rating: BiologyMetricRating = (hrvDriver?.impactYears ?? 0) <= -0.35 ? .excellent : ((hrvDriver?.impactYears ?? 0) <= 0.15 ? .good : .attention)
            cards.append(
                BiologyOverviewCard(
                    id: "overview_hrv",
                    title: eval.hrvLabel,
                    valueText: String(format: "%.1f ms", locale: DecimalFormat.locale, hrv),
                    subtitle: "Média estendida vs. referência etária",
                    rating: rating,
                    symbolName: "waveform.path.ecg"
                )
            )
        }

        // 3. Eficiência Cardíaca (FC de Repouso)
        if let rhr = eval.avgRHR {
            let rhrDriver = eval.drivers.first { $0.category == .restingHR }
            let rating: BiologyMetricRating = (rhrDriver?.impactYears ?? 0) <= -0.25 ? .excellent : ((rhrDriver?.impactYears ?? 0) <= 0.20 ? .good : .attention)
            cards.append(
                BiologyOverviewCard(
                    id: "overview_rhr",
                    title: "FC de Repouso",
                    valueText: String(format: "%.1f bpm", locale: DecimalFormat.locale, rhr),
                    subtitle: "Tendência cardiovascular basal",
                    rating: rating,
                    symbolName: "heart.fill"
                )
            )
        }

        // 4. Consistência do Sono
        if let sleepMins = eval.avgSleepMinutes {
            let dur = DurationFormatter.formatHoursMinutes(totalMinutes: Int(sleepMins.rounded()))
            let idealLow = (goals.sleepMinHours + 0.25) * 60.0
            let idealHigh = goals.sleepMaxHours * 60.0
            let goodLow = (goals.sleepMinHours - 0.33) * 60.0
            let rating: BiologyMetricRating = (sleepMins >= idealLow && sleepMins <= idealHigh) ? .excellent : (sleepMins >= goodLow ? .good : .attention)
            cards.append(
                BiologyOverviewCard(
                    id: "overview_sleep",
                    title: "Sono Médio",
                    valueText: dur,
                    subtitle: eval.avgSleepScore.map { "Nota média do sono: \(Int($0.rounded()))%" }
                        ?? "Meta saudável \(goals.sleepRangeText)",
                    rating: rating,
                    symbolName: "bed.double.fill"
                )
            )
        }

        // 5. Volume de Exercício Semanal
        if let exWeekly = eval.avgWeeklyExerciseMinutes {
            let dur = DurationFormatter.formatHoursMinutes(totalMinutes: Int(exWeekly.rounded()))
            let anchor = goals.weeklyExerciseAnchorMinutes
            let rating: BiologyMetricRating = exWeekly >= anchor * 1.4 ? .excellent : (exWeekly >= anchor ? .good : .attention)
            cards.append(
                BiologyOverviewCard(
                    id: "overview_exercise",
                    title: "Atividade Semanal",
                    valueText: dur,
                    subtitle: "Zonas aeróbias + força",
                    rating: rating,
                    symbolName: "figure.run"
                )
            )
        }

        // 6. Calibração Clínica PhenoAge
        if let pheno = phenoEval, pheno.isEligibleByAge, let phenoAge = pheno.phenoAgeYears {
            let diff = phenoAge - resolvedAge
            let rating: BiologyMetricRating = pheno.isAcuteInflammationWarning ? .attention : (diff <= -2.0 ? .excellent : (diff <= 1.0 ? .good : .attention))
            cards.append(
                BiologyOverviewCard(
                    id: "overview_phenoage",
                    title: "Levine PhenoAge",
                    valueText: String(format: "%.1f anos", locale: DecimalFormat.locale, phenoAge),
                    subtitle: pheno.isAcuteInflammationWarning ? "PCR > 10 mg/L (inflamação aguda)" : "Calibração laboratorial ativa",
                    rating: rating,
                    symbolName: "cross.vial.fill"
                )
            )
        }

        return cards
    }

    /// VO2max e massa magra são comparados com referências de adultos; antes dos 18 elas não valem para punir.
    static func isUnderAdultReferenceAge(_ ageYears: Double) -> Bool { ageYears < 18.0 }

    /// Leituras esparsas (VO2max, massa magra) chegam repetidas em vários dias; mantém cada valor uma vez.
    private static func distinctReadings(_ values: [Double]) -> [Double] {
        var seen = Set<Double>()
        return values.filter { seen.insert(($0 * 100).rounded() / 100).inserted }
    }

    private static func coversWindow(_ count: Int, of total: Int) -> Bool {
        total > 0 && Double(count) >= minSparseSignalCoverage * Double(total)
    }

    private static func mean(_ values: [Double]) -> Double? {
        let valid = values.filter(\.isFinite)
        guard !valid.isEmpty else { return nil }
        return valid.reduce(0.0, +) / Double(valid.count)
    }

    private static func clamp(_ value: Double, min minVal: Double, max maxVal: Double) -> Double {
        guard value.isFinite else { return minVal }
        return Swift.min(maxVal, Swift.max(minVal, value))
    }
}
