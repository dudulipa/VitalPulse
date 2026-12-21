import Foundation

// MARK: - Fase B1: contrato de sincronização iPhone → Apple Watch
//
// Camada pura (APENAS Foundation). O iPhone (motores v3 + Apple Saúde) é a fonte
// autoritativa: o Watch só exibe o `WatchSyncSnapshot` recebido via WatchConnectivity.
// Payload completo sempre < 32 KB (teto do watchOS ~65,5 KB).
// Linguagem de bem-estar: nada aqui é diagnóstico médico e nada é gravado no HealthKit.

/// Bloco agregado de 30 min do Stress 24h (índice 0...47 a partir da meia-noite local).
struct CompactStressPoint: Sendable, Codable, Equatable, Identifiable {
    let index: Int
    /// Stress médio do bloco (0–100); `nil` = sem dados.
    let value: Int?
    /// Bloco com treino / EPOC (exibido em cor própria no gráfico).
    let isWorkout: Bool

    var id: Int { index }

    init(index: Int, value: Int?, isWorkout: Bool) {
        self.index = min(max(index, 0), WatchSyncSnapshot.maxStressBlocks - 1)
        self.value = value.map { min(max($0, 0), 100) }
        self.isWorkout = isWorkout
    }

    enum CodingKeys: String, CodingKey { case index, value, isWorkout }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            index: try c.decodeIfPresent(Int.self, forKey: .index) ?? 0,
            value: try c.decodeIfPresent(Int.self, forKey: .value),
            isWorkout: try c.decodeIfPresent(Bool.self, forKey: .isWorkout) ?? false
        )
    }
}

/// Ponto agregado de 30 min da Bateria Corporal (nível 5–100 no fim do bloco).
struct CompactBatteryPoint: Sendable, Codable, Equatable, Identifiable {
    let index: Int
    let level: Int

    var id: Int { index }

    init(index: Int, level: Int) {
        self.index = min(max(index, 0), WatchSyncSnapshot.maxBatteryPoints - 1)
        self.level = WatchSyncSnapshot.clampBattery(level)
    }

    enum CodingKeys: String, CodingKey { case index, level }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            index: try c.decodeIfPresent(Int.self, forKey: .index) ?? 0,
            level: try c.decodeIfPresent(Int.self, forKey: .level) ?? WatchSyncSnapshot.minBattery
        )
    }
}

/// Célula do Radar Fisiológico 2×2 (VFC, FC Noturna, Respiração, Temp. Pulso).
struct WatchRadarCell: Sendable, Codable, Equatable, Identifiable {
    static let hrvID = "hrv"
    static let nocturnalHRID = "nocturnalHR"
    static let respiratoryID = "respiratory"
    static let wristTemperatureID = "wristTemperature"

    let id: String
    let title: String
    let valueText: String
    /// Marcador fora da faixa pessoal hoje (desvio desfavorável).
    let isDeviating: Bool
    let hasData: Bool

    var statusText: String {
        guard hasData else { return "Sem leitura" }
        return isDeviating ? "Fora da faixa" : "Na faixa"
    }

    init(id: String, title: String, valueText: String, isDeviating: Bool, hasData: Bool) {
        self.id = id
        self.title = title
        self.valueText = valueText
        self.isDeviating = hasData && isDeviating
        self.hasData = hasData
    }

    enum CodingKeys: String, CodingKey { case id, title, valueText, isDeviating, hasData }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        self.init(
            id: try c.decodeIfPresent(String.self, forKey: .id) ?? title,
            title: title,
            valueText: try c.decodeIfPresent(String.self, forKey: .valueText) ?? "--",
            isDeviating: try c.decodeIfPresent(Bool.self, forKey: .isDeviating) ?? false,
            hasData: try c.decodeIfPresent(Bool.self, forKey: .hasData) ?? false
        )
    }
}

/// Tendência compacta de uma métrica em uma janela temporal (3d, 7d, 14d, 30d, 60d).
struct WatchMetricTrendDelta: Sendable, Codable, Equatable, Identifiable {
    static let directionUp = "up"
    static let directionFlat = "flat"
    static let directionDown = "down"

    let windowLabel: String
    let deltaText: String
    /// `"up"` / `"flat"` / `"down"`.
    let directionRaw: String
    /// `true` = favorável, `false` = desfavorável, `nil` = neutro/estável.
    let isPositive: Bool?

    var id: String { windowLabel }

    init(
        windowLabel: String,
        deltaText: String,
        directionRaw: String,
        isPositive: Bool? = nil
    ) {
        self.windowLabel = windowLabel
        self.deltaText = deltaText
        let normalized = directionRaw.lowercased()
        if normalized == Self.directionUp || normalized == Self.directionDown {
            self.directionRaw = normalized
        } else {
            self.directionRaw = Self.directionFlat
        }
        self.isPositive = isPositive
    }

    enum CodingKeys: String, CodingKey { case windowLabel, deltaText, directionRaw, isPositive }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            windowLabel: try c.decodeIfPresent(String.self, forKey: .windowLabel) ?? "",
            deltaText: try c.decodeIfPresent(String.self, forKey: .deltaText) ?? "--",
            directionRaw: try c.decodeIfPresent(String.self, forKey: .directionRaw) ?? Self.directionFlat,
            isPositive: try c.decodeIfPresent(Bool.self, forKey: .isPositive)
        )
    }
}

/// Resumo histórico compacto (14 dias + faixa pessoal + até 5 tendências) para drill-down no Watch.
struct WatchMetricHistory: Sendable, Codable, Equatable, Identifiable {
    static let sleepID = "sleep"
    static let hrvID = "hrv"
    static let restingHRID = "restingHR"
    static let respiratoryRateID = "respiratoryRate"
    static let wristTempID = "wristTemp"
    static let batteryID = "battery"
    static let stressID = "stress"

    static let toneOptimal = "optimal"
    static let toneNormal = "normal"
    static let toneWarning = "warning"
    static let toneNeutral = "neutral"

    static let maxRecentPoints = 14
    static let maxTrends = 5

    let metricID: String
    let title: String
    let unit: String
    let currentDisplayValue: String
    let statusText: String
    /// `"optimal"` / `"normal"` / `"warning"` / `"neutral"`.
    let statusToneRaw: String
    /// Últimos 14 dias cronológicos (mais antigo → hoje).
    let recentPoints: [Double?]
    let baselineMin: Double?
    let baselineMax: Double?
    let rangeDisplayText: String?
    /// Até 5 janelas: 3 dias, 7 dias, 14 dias, 30 dias, 60 dias.
    let trends: [WatchMetricTrendDelta]

    var id: String { metricID }

    init(
        metricID: String,
        title: String,
        unit: String,
        currentDisplayValue: String,
        statusText: String,
        statusToneRaw: String,
        recentPoints: [Double?],
        baselineMin: Double? = nil,
        baselineMax: Double? = nil,
        rangeDisplayText: String? = nil,
        trends: [WatchMetricTrendDelta] = []
    ) {
        self.metricID = metricID
        self.title = title
        self.unit = unit
        self.currentDisplayValue = currentDisplayValue
        self.statusText = statusText
        let tone = statusToneRaw.lowercased()
        switch tone {
        case Self.toneOptimal, Self.toneNormal, Self.toneWarning, Self.toneNeutral:
            self.statusToneRaw = tone
        default:
            self.statusToneRaw = Self.toneNeutral
        }
        let places = (metricID == Self.sleepID || metricID == Self.wristTempID) ? 2 : 1
        self.recentPoints = Array(recentPoints.suffix(Self.maxRecentPoints)).map { Self.roundOptional($0, places: places) }
        self.baselineMin = Self.roundOptional(baselineMin, places: places)
        self.baselineMax = Self.roundOptional(baselineMax, places: places)
        self.rangeDisplayText = rangeDisplayText
        self.trends = Array(trends.prefix(Self.maxTrends))
    }

    enum CodingKeys: String, CodingKey {
        case metricID, title, unit, currentDisplayValue, statusText, statusToneRaw
        case recentPoints, baselineMin, baselineMax, rangeDisplayText, trends
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            metricID: try c.decodeIfPresent(String.self, forKey: .metricID) ?? "",
            title: try c.decodeIfPresent(String.self, forKey: .title) ?? "",
            unit: try c.decodeIfPresent(String.self, forKey: .unit) ?? "",
            currentDisplayValue: try c.decodeIfPresent(String.self, forKey: .currentDisplayValue) ?? "--",
            statusText: try c.decodeIfPresent(String.self, forKey: .statusText) ?? "Sem leitura",
            statusToneRaw: try c.decodeIfPresent(String.self, forKey: .statusToneRaw) ?? Self.toneNeutral,
            recentPoints: try c.decodeIfPresent([Double?].self, forKey: .recentPoints) ?? [],
            baselineMin: try c.decodeIfPresent(Double.self, forKey: .baselineMin),
            baselineMax: try c.decodeIfPresent(Double.self, forKey: .baselineMax),
            rangeDisplayText: try c.decodeIfPresent(String.self, forKey: .rangeDisplayText),
            trends: try c.decodeIfPresent([WatchMetricTrendDelta].self, forKey: .trends) ?? []
        )
    }

    private static func roundOptional(_ value: Double?, places: Int) -> Double? {
        guard let value, value.isFinite else { return nil }
        let factor = pow(10.0, Double(places))
        return (value * factor).rounded() / factor
    }
}

/// Visual do relógio conforme o tema do iPhone. Claro, Escuro e Mega Escuro são o mesmo OLED (`classic`).
enum WatchVisualTheme: String, CaseIterable, Sendable {
    case classic
    case eightBit
    case pitWall
    case solarpunk
    case artDeco
    case californiaSurf

    init(themeAccentModeRaw: String?) {
        switch themeAccentModeRaw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "eightbit", "8-bit", "8bit":
            self = .eightBit
        case "pitwall", "pit_wall", "pit-wall", "pitwallf1", "f1":
            self = .pitWall
        case "solarpunk", "solar_punk", "solar-punk", "terrario", "biolab", "bio-lab":
            self = .solarpunk
        case "artdeco", "art_deco", "art-deco", "art deco", "art déco", "artdeco1920", "deco", "1920":
            self = .artDeco
        case "californiasurf", "california_surf", "california-surf", "california surf", "surf":
            self = .californiaSurf
        default:
            self = .classic
        }
    }
}

struct WatchSyncSnapshot: Sendable, Codable, Equatable {
    static let currentSchemaVersion = 1
    /// Orçamento rígido do `updateApplicationContext` (muito abaixo do teto ~65,5 KB do watchOS).
    static let maxPayloadBytes = 32_768
    static let maxStressBlocks = 48
    static let maxBatteryPoints = 48
    static let maxContributors = 3
    static let maxTagIDs = 32
    static let maxTagIDLength = 64
    static let minBattery = 5
    static let maxBattery = 100
    static let rmssdLabel = "VFC (RMSSD)"
    static let sdnnLabel = "VFC (SDNN)"

    /// Ordem monotônica (dia, geração): um snapshot de ontem, ou mais antigo do mesmo dia, nunca substitui
    /// o atual. Atualizações de tema/diário mantêm o `generatedAt` (empate) e passam.
    func isOlder(than other: WatchSyncSnapshot) -> Bool {
        dayKey < other.dayKey || (dayKey == other.dayKey && generatedAt < other.generatedAt)
    }

    var schemaVersion: Int = WatchSyncSnapshot.currentSchemaVersion

    // Metadados
    var dayKey: String
    var generatedAt: Date
    var isMock: Bool
    var themeAccentModeRaw: String?
    /// `false` quando o iPhone não encontrou dados biométricos do dia (UI mostra "--").
    var hasBiometricData: Bool

    // Bateria Corporal v3
    var batteryLevel: Int
    var batteryCharged: Int
    var batteryDrained: Int
    var confidenceBadge: String
    /// Motivo real da confiança (ex.: "Cobertura de FC parcial hoje (5 de 9 h)"); opcional e retrocompatível.
    var confidenceReason: String?
    var isCalibrating: Bool
    var calibrationProgressText: String?
    var topContributors: [BatteryContributor]
    var compactBatterySeries: [CompactBatteryPoint]

    // Vitals & VFC
    var sleepScore: Int?
    var formattedSleepDuration: String
    var hrvLabel: String
    var hrvValueMs: Double?
    var hrvStatusLabel: String
    var restingHRBpm: Double?
    var nocturnalLowestHRBpm: Double?
    var respiratoryRateBrpm: Double?
    var wristTempDeltaCelsius: Double?
    /// Temperatura absoluta do pulso em °C quando disponível (opcional, retrocompatível).
    var wristTempCelsius: Double?

    // Radar Fisiológico 2×2
    var radarStatusIsElevated: Bool
    var radarConsecutiveNights: Int
    var radarHeadline: String?
    var radarCells: [WatchRadarCell]

    // Stress 24h
    var currentStress: Int?
    /// Início do bloco de 30 min da leitura atual (opcional, retrocompatível).
    var currentStressTime: Date?
    var averageStress: Int?
    var highestStress: Int?
    var epocActive: Bool
    var compactStressBlocks: [CompactStressPoint]

    // Check-in do dia (pronto para a Fase B2)
    var selectedTagIDs: [String]
    var hooperCheckIn: HooperCheckIn?
    var journalUpdatedAt: Date?

    // UI v2 — resumos históricos compactos (14 dias + tendências) para drill-down no Watch
    var metricHistories: [WatchMetricHistory]?

    // UI v3 (4 páginas) — Esforço do dia (0–100) e SpO2 (%) do Monitor de Saúde
    var dailyStrainPercent: Int?
    var oxygenSaturationPercent: Double?

    init(
        dayKey: String,
        generatedAt: Date,
        isMock: Bool,
        themeAccentModeRaw: String? = nil,
        hasBiometricData: Bool = true,
        batteryLevel: Int,
        batteryCharged: Int,
        batteryDrained: Int,
        confidenceBadge: String,
        confidenceReason: String? = nil,
        isCalibrating: Bool,
        calibrationProgressText: String? = nil,
        topContributors: [BatteryContributor] = [],
        compactBatterySeries: [CompactBatteryPoint] = [],
        sleepScore: Int? = nil,
        formattedSleepDuration: String = DurationFormatter.formatHoursMinutes(totalMinutes: 0),
        hrvLabel: String = WatchSyncSnapshot.sdnnLabel,
        hrvValueMs: Double? = nil,
        hrvStatusLabel: String = "Sem leitura",
        restingHRBpm: Double? = nil,
        nocturnalLowestHRBpm: Double? = nil,
        respiratoryRateBrpm: Double? = nil,
        wristTempDeltaCelsius: Double? = nil,
        wristTempCelsius: Double? = nil,
        radarStatusIsElevated: Bool = false,
        radarConsecutiveNights: Int = 0,
        radarHeadline: String? = nil,
        radarCells: [WatchRadarCell] = [],
        currentStress: Int? = nil,
        currentStressTime: Date? = nil,
        averageStress: Int? = nil,
        highestStress: Int? = nil,
        epocActive: Bool = false,
        compactStressBlocks: [CompactStressPoint] = [],
        selectedTagIDs: [String] = [],
        hooperCheckIn: HooperCheckIn? = nil,
        journalUpdatedAt: Date? = nil,
        metricHistories: [WatchMetricHistory]? = nil,
        dailyStrainPercent: Int? = nil,
        oxygenSaturationPercent: Double? = nil
    ) {
        self.schemaVersion = Self.currentSchemaVersion
        self.dayKey = dayKey
        self.generatedAt = generatedAt
        self.isMock = isMock
        self.themeAccentModeRaw = themeAccentModeRaw
        self.hasBiometricData = hasBiometricData
        self.batteryLevel = Self.clampBattery(batteryLevel)
        self.batteryCharged = max(0, batteryCharged)
        self.batteryDrained = max(0, batteryDrained)
        self.confidenceBadge = confidenceBadge
        self.confidenceReason = confidenceReason
        self.isCalibrating = isCalibrating
        self.calibrationProgressText = calibrationProgressText
        self.topContributors = Array(topContributors.prefix(Self.maxContributors))
        self.compactBatterySeries = Array(compactBatterySeries.prefix(Self.maxBatteryPoints))
        self.sleepScore = sleepScore.map { min(max($0, 0), 100) }
        self.formattedSleepDuration = formattedSleepDuration
        self.hrvLabel = Self.normalizedHRVLabel(hrvLabel)
        self.hrvValueMs = Self.rounded(hrvValueMs)
        self.hrvStatusLabel = hrvStatusLabel
        self.restingHRBpm = Self.rounded(restingHRBpm)
        self.nocturnalLowestHRBpm = Self.rounded(nocturnalLowestHRBpm)
        self.respiratoryRateBrpm = Self.rounded(respiratoryRateBrpm)
        self.wristTempDeltaCelsius = Self.rounded(wristTempDeltaCelsius, places: 2)
        self.wristTempCelsius = Self.rounded(wristTempCelsius, places: 1)
        self.radarStatusIsElevated = radarStatusIsElevated
        self.radarConsecutiveNights = max(0, radarConsecutiveNights)
        self.radarHeadline = radarHeadline
        self.radarCells = Array(radarCells.prefix(4))
        self.currentStress = currentStress.map { min(max($0, 0), 100) }
        self.currentStressTime = currentStress == nil ? nil : currentStressTime
        self.averageStress = averageStress.map { min(max($0, 0), 100) }
        self.highestStress = highestStress.map { min(max($0, 0), 100) }
        self.epocActive = epocActive
        self.compactStressBlocks = Array(compactStressBlocks.prefix(Self.maxStressBlocks))
        self.selectedTagIDs = Self.limitedTagIDs(selectedTagIDs)
        self.hooperCheckIn = (hooperCheckIn?.isEmpty ?? true) ? nil : hooperCheckIn
        self.journalUpdatedAt = journalUpdatedAt
        self.metricHistories = metricHistories.map { Array($0.prefix(7)) }
        self.dailyStrainPercent = dailyStrainPercent.map { min(max($0, 0), 100) }
        self.oxygenSaturationPercent = Self.rounded(oxygenSaturationPercent)
    }

    // MARK: Codable tolerante (decodeIfPresent em todos os campos)

    enum CodingKeys: String, CodingKey {
        case schemaVersion, dayKey, generatedAt, isMock, themeAccentModeRaw, hasBiometricData
        case batteryLevel, batteryCharged, batteryDrained, confidenceBadge, confidenceReason, isCalibrating
        case calibrationProgressText, topContributors, compactBatterySeries
        case sleepScore, formattedSleepDuration, hrvLabel, hrvValueMs, hrvStatusLabel
        case restingHRBpm, nocturnalLowestHRBpm, respiratoryRateBrpm, wristTempDeltaCelsius, wristTempCelsius
        case radarStatusIsElevated, radarConsecutiveNights, radarHeadline, radarCells
        case currentStress, currentStressTime, averageStress, highestStress, epocActive, compactStressBlocks
        case selectedTagIDs, hooperCheckIn, journalUpdatedAt
        case metricHistories
        case dailyStrainPercent, oxygenSaturationPercent
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            dayKey: try c.decodeIfPresent(String.self, forKey: .dayKey) ?? "",
            generatedAt: try c.decodeIfPresent(Date.self, forKey: .generatedAt) ?? .distantPast,
            isMock: try c.decodeIfPresent(Bool.self, forKey: .isMock) ?? false,
            themeAccentModeRaw: try c.decodeIfPresent(String.self, forKey: .themeAccentModeRaw),
            hasBiometricData: try c.decodeIfPresent(Bool.self, forKey: .hasBiometricData) ?? true,
            batteryLevel: try c.decodeIfPresent(Int.self, forKey: .batteryLevel) ?? Self.minBattery,
            batteryCharged: try c.decodeIfPresent(Int.self, forKey: .batteryCharged) ?? 0,
            batteryDrained: try c.decodeIfPresent(Int.self, forKey: .batteryDrained) ?? 0,
            confidenceBadge: try c.decodeIfPresent(String.self, forKey: .confidenceBadge) ?? "",
            confidenceReason: try c.decodeIfPresent(String.self, forKey: .confidenceReason),
            isCalibrating: try c.decodeIfPresent(Bool.self, forKey: .isCalibrating) ?? false,
            calibrationProgressText: try c.decodeIfPresent(String.self, forKey: .calibrationProgressText),
            topContributors: try c.decodeIfPresent([BatteryContributor].self, forKey: .topContributors) ?? [],
            compactBatterySeries: try c.decodeIfPresent([CompactBatteryPoint].self, forKey: .compactBatterySeries) ?? [],
            sleepScore: try c.decodeIfPresent(Int.self, forKey: .sleepScore),
            formattedSleepDuration: try c.decodeIfPresent(String.self, forKey: .formattedSleepDuration)
                ?? DurationFormatter.formatHoursMinutes(totalMinutes: 0),
            hrvLabel: try c.decodeIfPresent(String.self, forKey: .hrvLabel) ?? Self.sdnnLabel,
            hrvValueMs: try c.decodeIfPresent(Double.self, forKey: .hrvValueMs),
            hrvStatusLabel: try c.decodeIfPresent(String.self, forKey: .hrvStatusLabel) ?? "Sem leitura",
            restingHRBpm: try c.decodeIfPresent(Double.self, forKey: .restingHRBpm),
            nocturnalLowestHRBpm: try c.decodeIfPresent(Double.self, forKey: .nocturnalLowestHRBpm),
            respiratoryRateBrpm: try c.decodeIfPresent(Double.self, forKey: .respiratoryRateBrpm),
            wristTempDeltaCelsius: try c.decodeIfPresent(Double.self, forKey: .wristTempDeltaCelsius),
            wristTempCelsius: try c.decodeIfPresent(Double.self, forKey: .wristTempCelsius),
            radarStatusIsElevated: try c.decodeIfPresent(Bool.self, forKey: .radarStatusIsElevated) ?? false,
            radarConsecutiveNights: try c.decodeIfPresent(Int.self, forKey: .radarConsecutiveNights) ?? 0,
            radarHeadline: try c.decodeIfPresent(String.self, forKey: .radarHeadline),
            radarCells: try c.decodeIfPresent([WatchRadarCell].self, forKey: .radarCells) ?? [],
            currentStress: try c.decodeIfPresent(Int.self, forKey: .currentStress),
            currentStressTime: try c.decodeIfPresent(Date.self, forKey: .currentStressTime),
            averageStress: try c.decodeIfPresent(Int.self, forKey: .averageStress),
            highestStress: try c.decodeIfPresent(Int.self, forKey: .highestStress),
            epocActive: try c.decodeIfPresent(Bool.self, forKey: .epocActive) ?? false,
            compactStressBlocks: try c.decodeIfPresent([CompactStressPoint].self, forKey: .compactStressBlocks) ?? [],
            selectedTagIDs: try c.decodeIfPresent([String].self, forKey: .selectedTagIDs) ?? [],
            hooperCheckIn: try c.decodeIfPresent(HooperCheckIn.self, forKey: .hooperCheckIn),
            journalUpdatedAt: try c.decodeIfPresent(Date.self, forKey: .journalUpdatedAt),
            metricHistories: try c.decodeIfPresent([WatchMetricHistory].self, forKey: .metricHistories),
            dailyStrainPercent: try c.decodeIfPresent(Int.self, forKey: .dailyStrainPercent),
            oxygenSaturationPercent: try c.decodeIfPresent(Double.self, forKey: .oxygenSaturationPercent)
        )
        // Preserva a versão recebida (permite ao Watch detectar payloads mais novos).
        self.schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? Self.currentSchemaVersion
    }

    // MARK: JSON

    static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .secondsSince1970
        return encoder
    }

    static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }

    func encodedJSON() throws -> Data {
        try Self.makeEncoder().encode(self)
    }

    static func decode(from data: Data) throws -> WatchSyncSnapshot {
        try makeDecoder().decode(WatchSyncSnapshot.self, from: data)
    }

    // MARK: Convenções de produto

    static func clampBattery(_ value: Int) -> Int {
        min(max(value, minBattery), maxBattery)
    }

    /// As tags são o único campo que pode vir de fora (backup importado): sem limite, estourariam os 32 KB.
    static func limitedTagIDs(_ ids: [String]) -> [String] {
        var seen = Set<String>()
        return Array(ids.filter { $0.count <= maxTagIDLength && seen.insert($0).inserted }.prefix(maxTagIDs))
    }

    /// Rótulo estrito de VFC: sempre `"VFC (RMSSD)"` ou `"VFC (SDNN)"`.
    static func normalizedHRVLabel(_ source: String?) -> String {
        guard let source, source.uppercased().contains("RMSSD") else { return sdnnLabel }
        return rmssdLabel
    }

    /// Duração estrita `"Xh YYm"` (ex.: `7h 15m`, `0h 45m`).
    static func formatDuration(minutes: Int) -> String {
        DurationFormatter.formatHoursMinutes(totalMinutes: minutes)
    }

    var isRMSSD: Bool { hrvLabel == Self.rmssdLabel }

    var stressRangeIsEmpty: Bool { compactStressBlocks.allSatisfy { $0.value == nil } }

    func history(for metricID: String) -> WatchMetricHistory? {
        metricHistories?.first { $0.metricID == metricID }
    }

    private static func rounded(_ value: Double?, places: Int = 1) -> Double? {
        guard let value, value.isFinite else { return nil }
        let factor = pow(10.0, Double(places))
        return (value * factor).rounded() / factor
    }

    var visualTheme: WatchVisualTheme { WatchVisualTheme(themeAccentModeRaw: themeAccentModeRaw) }

    /// Atualiza apenas o estado resumido do check-in (Tags + Hooper) sem recalcular métricas.
    func applyingJournal(_ entry: DailyJournalEntry?) -> WatchSyncSnapshot {
        var copy = self
        copy.selectedTagIDs = Self.limitedTagIDs(entry?.selectedTagIDs ?? [])
        copy.hooperCheckIn = (entry?.hooperCheckIn?.isEmpty ?? true) ? nil : entry?.hooperCheckIn
        copy.journalUpdatedAt = entry?.updatedAt
        return copy
    }

    /// Atualiza apenas o tema sincronizado (`themeAccentModeRaw`) sem recalcular métricas.
    func applyingTheme(_ themeAccentModeRaw: String?) -> WatchSyncSnapshot {
        var copy = self
        copy.themeAccentModeRaw = themeAccentModeRaw
        return copy
    }
}

// MARK: - Construção a partir dos motores v3 (executada no iPhone)

extension WatchSyncSnapshot {
    static func make(
        summary: ComputedDaySummary,
        rawMetrics: RawDayMetrics?,
        journalEntry: DailyJournalEntry?,
        hasBiometricData: Bool,
        themeAccentModeRaw: String?,
        historySamples: [DailyBaselineSample] = [],
        generatedAt: Date = Date(),
        calendar: Calendar = .current
    ) -> WatchSyncSnapshot {
        let battery = summary.bodyBattery
        let dayStart = calendar.startOfDay(for: summary.date)
        let raw = rawMetrics.flatMap { DayKey.string(for: $0.date, calendar: calendar) == summary.dayKey ? $0 : nil }
        let night = raw?.nightRecovery

        // Radar: VFC noturna da fonte usada pela Bateria (RMSSD batimento-a-batimento ou SDNN), nunca misturadas.
        let nightHRVLabel = normalizedHRVLabel(battery.hrvSourceUsed ?? (night?.nightRMSSDMs != nil ? rmssdLabel : sdnnLabel))
        let nightHRVValue: Double? = nightHRVLabel == rmssdLabel
            ? night?.nightRMSSDMs
            : (night?.nightSDNNMedianMs ?? raw?.hrvAverageMs)

        // Monitor de Saúde: MESMA função do iPhone (valor, faixa e rótulo da mesma métrica) → paridade X/6.
        let monitorHRV = BaselineEngine.monitorHRV(rawMetrics: raw, baselines: summary.baselines)
        let hrvLabel = normalizedHRVLabel(monitorHRV.label)
        let hrvValue = monitorHRV.baseline.todayValue
        let hrvStatus: String
        switch monitorHRV.baseline.status {
        case .insufficientData: hrvStatus = "Sem leitura"
        case .low: hrvStatus = "Abaixo da faixa"
        case .high: hrvStatus = "Acima da faixa"
        case .normal, .optimal:
            hrvStatus = (monitorHRV.baseline.usedPopulationFallback && summary.baselines.calibrationStatus.isCalibrating)
                ? "Calibrando" : "Na faixa"
        }

        let nocturnalHR = night?.nightLowest30mHRBpm ?? raw?.sleepHeartRateAvgBpm
        // FC do Monitor = mesma do iPhone (FC de repouso da Apple; sem ela, FC média no sono).
        let monitorRestingHR = raw?.restingHeartRateBpm ?? raw?.sleepHeartRateAvgBpm
        let respiratory = raw?.respiratoryRateSummary.avg
        let wristTempAbs = raw?.wristTemperatureCelsius
        let wristDelta: Double? = {
            guard let temp = wristTempAbs,
                  let mean = summary.baselines.recoveryBaselines.wristTemperature60Mean else { return nil }
            return temp - mean
        }()

        let radar = summary.physiologicalRadar
        var markers = Set(radar.todayDeviatingMarkers)
        if case .elevatedLoad(let statusMarkers, _) = radar.status {
            markers.formUnion(statusMarkers)
        }
        let radarCells = makeRadarCells(
            hrvLabel: nightHRVLabel,
            hrvValueMs: nightHRVValue,
            nocturnalHRBpm: nocturnalHR,
            respiratoryRate: respiratory,
            wristTempDelta: wristDelta,
            deviatingMarkers: markers
        )

        let stress = summary.stress
        let latestStressBlock = stress.fiveMinuteBlocks.last { $0.avgHeartRateBpm != nil }
        let epocActive = (latestStressBlock?.epocBufferBpm ?? 0) > 0.5

        let histories = buildMetricHistories(
            summary: summary,
            raw: raw,
            hrvLabel: hrvLabel,
            hrvValue: hrvValue,
            hrvStatus: hrvStatus,
            restingHR: monitorRestingHR,
            respiratory: respiratory,
            wristTempAbs: wristTempAbs,
            wristDelta: wristDelta,
            hasBiometricData: hasBiometricData,
            historySamples: historySamples,
            dayStart: dayStart,
            calendar: calendar
        )

        return WatchSyncSnapshot(
            dayKey: summary.dayKey,
            generatedAt: generatedAt,
            isMock: summary.isMock,
            themeAccentModeRaw: themeAccentModeRaw,
            hasBiometricData: hasBiometricData,
            batteryLevel: battery.left,
            batteryCharged: battery.charged,
            batteryDrained: battery.drained,
            confidenceBadge: battery.confidenceLevel.badgeText,
            confidenceReason: battery.confidenceReason,
            isCalibrating: battery.isCalibrating,
            calibrationProgressText: battery.isCalibrating
                ? "Calibrando \(battery.calibrationValidNights)/\(battery.calibrationTargetNights)d"
                : nil,
            topContributors: Array(battery.topContributors.prefix(maxContributors)),
            compactBatterySeries: compactBatterySeries(from: battery.timeline, dayStart: dayStart),
            sleepScore: summary.sleepScore.score,
            formattedSleepDuration: formatDuration(minutes: summary.sleepScore.totalAsleepMinutes),
            hrvLabel: hrvLabel,
            hrvValueMs: hrvValue,
            hrvStatusLabel: hrvStatus,
            restingHRBpm: monitorRestingHR,
            nocturnalLowestHRBpm: nocturnalHR,
            respiratoryRateBrpm: respiratory,
            wristTempDeltaCelsius: wristDelta,
            wristTempCelsius: wristTempAbs,
            radarStatusIsElevated: radar.status.isElevated,
            radarConsecutiveNights: radar.consecutiveElevatedNights,
            radarHeadline: radar.headline,
            radarCells: radarCells,
            currentStress: stress.current,
            currentStressTime: stress.blocks.last(where: { $0.value != nil })?.startDate,
            averageStress: stress.average,
            highestStress: stress.highest,
            epocActive: epocActive,
            compactStressBlocks: compactStressBlocks(from: stress.blocks, dayStart: dayStart),
            selectedTagIDs: journalEntry?.selectedTagIDs ?? [],
            hooperCheckIn: journalEntry?.hooperCheckIn,
            journalUpdatedAt: journalEntry?.updatedAt,
            metricHistories: histories,
            dailyStrainPercent: hasBiometricData ? summary.dailyStrainPercent : nil,
            oxygenSaturationPercent: raw?.oxygenSaturationPercent
        )
    }

    // MARK: - Construção dos históricos compactos (UI v2 — 14d + 5 tendências)

    static func buildMetricHistories(
        summary: ComputedDaySummary,
        raw: RawDayMetrics?,
        hrvLabel: String,
        hrvValue: Double?,
        hrvStatus: String,
        restingHR: Double?,
        respiratory: Double?,
        wristTempAbs: Double?,
        wristDelta: Double?,
        hasBiometricData: Bool,
        historySamples: [DailyBaselineSample],
        dayStart: Date,
        calendar: Calendar
    ) -> [WatchMetricHistory] {
        let pastByKey: [String: DailyBaselineSample] = Dictionary(
            historySamples.map { ($0.dayKey, $0) },
            uniquingKeysWith: { _, latest in latest }
        )

        // 60 dias anteriores ao dia atual + hoje (índice 0 = -60d ... último = hoje).
        let past60Keys: [String] = stride(from: 60, through: 1, by: -1).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: dayStart) else { return nil }
            return DayKey.string(for: date, calendar: calendar)
        }
        let recent13Keys = Array(past60Keys.suffix(WatchMetricHistory.maxRecentPoints - 1))

        let baselines = summary.baselines
        let rec = baselines.recoveryBaselines
        let isRMSSD = hrvLabel == rmssdLabel

        // 1. Sono (em horas no gráfico, texto "Xh YYm")
        let todaySleepHours: Double? = summary.sleepScore.totalAsleepMinutes > 0
            ? Double(summary.sleepScore.totalAsleepMinutes) / 60.0
            : nil
        let sleepRecent = recent13Keys.map { key -> Double? in
            guard let mins = pastByKey[key]?.totalSleepMinutes, mins > 0 else { return nil }
            return Double(mins) / 60.0
        } + [todaySleepHours]
        let sleepPast60 = past60Keys.map { key -> Double? in
            guard let mins = pastByKey[key]?.totalSleepMinutes, mins > 0 else { return nil }
            return Double(mins) / 60.0
        }
        let sleepMinH = baselines.sleepMinutes.lowerBound.map { $0 / 60.0 }
            ?? rec.sleepDuration60Mean.flatMap { mean in rec.sleepDuration60StdDev.map { max(3.5, (mean - $0) / 60.0) } }
        let sleepMaxH = baselines.sleepMinutes.upperBound.map { $0 / 60.0 }
            ?? rec.sleepDuration60Mean.flatMap { mean in rec.sleepDuration60StdDev.map { min(11.0, (mean + $0) / 60.0) } }
        let sleepRangeText: String? = {
            guard let lo = sleepMinH, let hi = sleepMaxH else { return nil }
            let loMin = Int((lo * 60.0).rounded())
            let hiMin = Int((hi * 60.0).rounded())
            return "\(formatDuration(minutes: loMin))–\(formatDuration(minutes: hiMin))"
        }()
        let (sleepStatusText, sleepTone) = statusDisplay(
            value: todaySleepHours,
            lower: sleepMinH,
            upper: sleepMaxH,
            higherIsBetter: true,
            fallbackStatus: baselines.sleepMinutes.status
        )
        let sleepHistory = WatchMetricHistory(
            metricID: WatchMetricHistory.sleepID,
            title: "Sono",
            unit: "h",
            currentDisplayValue: todaySleepHours != nil
                ? formatDuration(minutes: summary.sleepScore.totalAsleepMinutes)
                : "--",
            statusText: sleepStatusText,
            statusToneRaw: sleepTone,
            recentPoints: sleepRecent,
            baselineMin: sleepMinH,
            baselineMax: sleepMaxH,
            rangeDisplayText: sleepRangeText,
            trends: computeTrends(
                todayValue: todaySleepHours,
                past60Values: sleepPast60,
                flatThreshold: 0.08,
                higherIsBetter: true,
                formatDelta: Self.formatSleepDelta
            )
        )

        // 2. VFC (explicitamente RMSSD ou SDNN; mesma métrica e faixa do card do iPhone)
        let hrvBand = BaselineEngine.monitorHRV(rawMetrics: raw, baselines: baselines).baseline
        let hrvExtractor: (DailyBaselineSample) -> Double? = { sample in
            if isRMSSD {
                return sample.nightLnRMSSD.map { exp($0) }
            }
            return sample.hrvSdnAvgMs
        }
        let hrvRecent = recent13Keys.map { pastByKey[$0].flatMap(hrvExtractor) } + [hrvValue]
        let hrvPast60 = past60Keys.map { pastByKey[$0].flatMap(hrvExtractor) }
        // Faixa = mesma do iPhone (o SWC ±0,5σ é limiar de mudança, não faixa normal: marcava ~60% dos dias).
        let hrvMin = hrvBand.lowerBound
        let hrvMax = hrvBand.upperBound
        let hrvRangeText = rangeText(min: hrvMin, max: hrvMax, digits: 0, unit: " ms")
        let hrvTone: String = {
            guard hrvValue != nil else { return WatchMetricHistory.toneNeutral }
            let low = hrvStatus.lowercased()
            if low.contains("acima") { return WatchMetricHistory.toneOptimal }
            if low.contains("abaixo") || low.contains("fora") { return WatchMetricHistory.toneWarning }
            if low.contains("calibr") { return WatchMetricHistory.toneNeutral }
            return WatchMetricHistory.toneNormal
        }()
        let hrvHistory = WatchMetricHistory(
            metricID: WatchMetricHistory.hrvID,
            title: hrvLabel,
            unit: "ms",
            currentDisplayValue: hrvValue.map { "\(DecimalFormat.string($0, digits: 1)) ms" } ?? "--",
            statusText: hrvStatus,
            statusToneRaw: hrvTone,
            recentPoints: hrvRecent,
            baselineMin: hrvMin,
            baselineMax: hrvMax,
            rangeDisplayText: hrvRangeText,
            trends: computeTrends(
                todayValue: hrvValue,
                past60Values: hrvPast60,
                flatThreshold: 1.5,
                higherIsBetter: true,
                formatDelta: { String(format: "%+.0f ms", $0) }
            )
        )

        // 3. FC Repouso (mesma métrica e faixa do card "FC Repouso" do iPhone)
        let hrExtractor: (DailyBaselineSample) -> Double? = {
            $0.restingHeartRateBpm ?? $0.sleepHeartRateAvgBpm
        }
        let hrRecent = recent13Keys.map { pastByKey[$0].flatMap(hrExtractor) } + [restingHR]
        let hrPast60 = past60Keys.map { pastByKey[$0].flatMap(hrExtractor) }
        let hrBaseline = raw?.restingHeartRateBpm != nil ? baselines.restingHeartRateBpm : baselines.sleepHeartRateBpm
        let hrMin = hrBaseline.lowerBound
        let hrMax = hrBaseline.upperBound
        let (hrStatus, hrTone) = statusDisplay(
            value: restingHR,
            lower: hrMin,
            upper: hrMax,
            higherIsBetter: false,
            fallbackStatus: hrBaseline.status
        )
        let hrHistory = WatchMetricHistory(
            metricID: WatchMetricHistory.restingHRID,
            title: "FC Repouso",
            unit: "bpm",
            currentDisplayValue: restingHR.map { "\(DecimalFormat.string($0, digits: 1)) bpm" } ?? "--",
            statusText: hrStatus,
            statusToneRaw: hrTone,
            recentPoints: hrRecent,
            baselineMin: hrMin,
            baselineMax: hrMax,
            rangeDisplayText: rangeText(min: hrMin, max: hrMax, digits: 0, unit: " bpm"),
            trends: computeTrends(
                todayValue: restingHR,
                past60Values: hrPast60,
                flatThreshold: 0.8,
                higherIsBetter: false,
                formatDelta: { "\(DecimalFormat.signed($0, digits: 1)) bpm" }
            )
        )

        // 4. Frequência Respiratória
        let respRecent = recent13Keys.map { pastByKey[$0]?.respiratoryRateAvg } + [respiratory]
        let respPast60 = past60Keys.map { pastByKey[$0]?.respiratoryRateAvg }
        let respMin = baselines.respiratoryRate.lowerBound
        let respMax = baselines.respiratoryRate.upperBound
        let (respStatus, respTone) = statusDisplay(
            value: respiratory,
            lower: respMin,
            upper: respMax,
            higherIsBetter: nil,
            fallbackStatus: baselines.respiratoryRate.status
        )
        let respHistory = WatchMetricHistory(
            metricID: WatchMetricHistory.respiratoryRateID,
            title: "Resp.",
            unit: "rpm",
            currentDisplayValue: respiratory.map { "\(DecimalFormat.string($0, digits: 1)) rpm" } ?? "--",
            statusText: respStatus,
            statusToneRaw: respTone,
            recentPoints: respRecent,
            baselineMin: respMin,
            baselineMax: respMax,
            rangeDisplayText: rangeText(min: respMin, max: respMax, digits: 1, unit: ""),
            trends: computeTrends(
                todayValue: respiratory,
                past60Values: respPast60,
                flatThreshold: 0.15,
                higherIsBetter: nil,
                formatDelta: { "\(DecimalFormat.signed($0, digits: 1)) rpm" }
            )
        )

        // 5. Temperatura do Pulso
        let tempRecent = recent13Keys.map { pastByKey[$0]?.wristTemperatureCelsius } + [wristTempAbs]
        let tempPast60 = past60Keys.map { pastByKey[$0]?.wristTemperatureCelsius }
        let tempMin = baselines.wristTemperatureCelsius.lowerBound
        let tempMax = baselines.wristTemperatureCelsius.upperBound
        let tempDisplay: String = {
            if let absTemp = wristTempAbs { return "\(DecimalFormat.string(absTemp, digits: 1)) °C" }
            if let delta = wristDelta { return "\(DecimalFormat.signed(delta, digits: 1)) °C" }
            return "--"
        }()
        let (tempStatus, tempTone) = statusDisplay(
            value: wristTempAbs,
            lower: tempMin,
            upper: tempMax,
            higherIsBetter: nil,
            fallbackStatus: baselines.wristTemperatureCelsius.status
        )
        let tempHistory = WatchMetricHistory(
            metricID: WatchMetricHistory.wristTempID,
            title: "Temp.",
            unit: "°C",
            currentDisplayValue: tempDisplay,
            statusText: tempStatus,
            statusToneRaw: tempTone,
            recentPoints: tempRecent,
            baselineMin: tempMin,
            baselineMax: tempMax,
            rangeDisplayText: rangeText(min: tempMin, max: tempMax, digits: 1, unit: ""),
            trends: computeTrends(
                todayValue: wristTempAbs,
                past60Values: tempPast60,
                flatThreshold: 0.08,
                higherIsBetter: nil,
                formatDelta: { "\(DecimalFormat.signed($0, digits: 1))°C" }
            )
        )

        // 6. Bateria Corporal
        let todayBattery: Double? = hasBiometricData ? Double(summary.bodyBattery.left) : nil
        let batteryRecent = recent13Keys.map { key -> Double? in
            guard let level = pastByKey[key]?.bodyBatteryLeft ?? pastByKey[key]?.batteryEndOfDay else { return nil }
            return Double(level)
        } + [todayBattery]
        let batteryPast60 = past60Keys.map { key -> Double? in
            guard let level = pastByKey[key]?.bodyBatteryLeft ?? pastByKey[key]?.batteryEndOfDay else { return nil }
            return Double(level)
        }
        let batteryBand = BatteryLevelBand(level: summary.bodyBattery.left)
        let batteryTone: String = {
            guard hasBiometricData else { return WatchMetricHistory.toneNeutral }
            switch batteryBand {
            case .high: return WatchMetricHistory.toneOptimal
            case .medium: return WatchMetricHistory.toneNormal
            case .low: return WatchMetricHistory.toneWarning
            }
        }()
        let batteryStatus = hasBiometricData ? batteryBand.label : "Sem leitura"
        let batteryHistory = WatchMetricHistory(
            metricID: WatchMetricHistory.batteryID,
            title: "Bateria",
            unit: "pts",
            currentDisplayValue: hasBiometricData ? "\(summary.bodyBattery.left)" : "--",
            statusText: batteryStatus,
            statusToneRaw: batteryTone,
            recentPoints: batteryRecent,
            baselineMin: 50,
            baselineMax: 85,
            rangeDisplayText: "50–85",
            trends: computeTrends(
                todayValue: todayBattery,
                past60Values: batteryPast60,
                flatThreshold: 2.0,
                higherIsBetter: true,
                formatDelta: { String(format: "%+.0f pts", $0) }
            )
        )

        // 7. Stress (resumo histórico)
        let todayStress: Double? = summary.stress.average.map(Double.init) ?? summary.stress.current.map(Double.init)
        let stressRecent = recent13Keys.map { pastByKey[$0]?.stressAverage } + [todayStress]
        let stressPast60 = past60Keys.map { pastByKey[$0]?.stressAverage }
        let stressTone: String = {
            guard let val = summary.stress.current ?? summary.stress.average else { return WatchMetricHistory.toneNeutral }
            if val <= 25 { return WatchMetricHistory.toneOptimal }
            if val <= 50 { return WatchMetricHistory.toneNormal }
            return WatchMetricHistory.toneWarning
        }()
        let stressStatus: String = {
            guard let val = summary.stress.current ?? summary.stress.average else { return "Sem leitura" }
            switch val {
            case ..<26: return "Baixo"
            case 26..<51: return "Normal"
            case 51..<76: return "Atenção"
            default: return "Alto"
            }
        }()
        let stressHistory = WatchMetricHistory(
            metricID: WatchMetricHistory.stressID,
            title: "Stress",
            unit: "pts",
            currentDisplayValue: (summary.stress.current ?? summary.stress.average).map(String.init) ?? "--",
            statusText: stressStatus,
            statusToneRaw: stressTone,
            recentPoints: stressRecent,
            baselineMin: 10,
            baselineMax: 45,
            rangeDisplayText: "10–45",
            trends: computeTrends(
                todayValue: todayStress,
                past60Values: stressPast60,
                flatThreshold: 2.0,
                higherIsBetter: false,
                formatDelta: { String(format: "%+.0f pts", $0) }
            )
        )

        return [sleepHistory, hrvHistory, hrHistory, respHistory, tempHistory, batteryHistory, stressHistory]
    }

    private static func computeTrends(
        todayValue: Double?,
        past60Values: [Double?],
        flatThreshold: Double,
        higherIsBetter: Bool?,
        formatDelta: (Double) -> String
    ) -> [WatchMetricTrendDelta] {
        let windows: [(days: Int, label: String)] = [
            (3, "3 dias"),
            (7, "7 dias"),
            (14, "14 dias"),
            (30, "30 dias"),
            (60, "60 dias")
        ]
        return windows.map { window in
            let slice = past60Values.suffix(window.days).compactMap { $0 }.filter(\.isFinite)
            guard let today = todayValue, today.isFinite, !slice.isEmpty else {
                return WatchMetricTrendDelta(
                    windowLabel: window.label,
                    deltaText: "--",
                    directionRaw: WatchMetricTrendDelta.directionFlat,
                    isPositive: nil
                )
            }
            let mean = slice.reduce(0.0, +) / Double(slice.count)
            let delta = today - mean
            if abs(delta) < flatThreshold {
                return WatchMetricTrendDelta(
                    windowLabel: window.label,
                    deltaText: formatDelta(0),
                    directionRaw: WatchMetricTrendDelta.directionFlat,
                    isPositive: nil
                )
            }
            let isUp = delta > 0
            let direction = isUp ? WatchMetricTrendDelta.directionUp : WatchMetricTrendDelta.directionDown
            let positive: Bool? = higherIsBetter.map { $0 ? isUp : !isUp }
            return WatchMetricTrendDelta(
                windowLabel: window.label,
                deltaText: formatDelta(delta),
                directionRaw: direction,
                isPositive: positive
            )
        }
    }

    private static func formatSleepDelta(_ deltaHours: Double) -> String {
        let totalMinutes = Int((deltaHours * 60.0).rounded())
        if totalMinutes == 0 { return "0m" }
        let sign = totalMinutes > 0 ? "+" : "-"
        let absMins = abs(totalMinutes)
        if absMins < 60 {
            return "\(sign)\(absMins)m"
        }
        return "\(sign)\(formatDuration(minutes: absMins))"
    }

    private static func rangeText(min lo: Double?, max hi: Double?, digits: Int, unit: String) -> String? {
        guard let lo, let hi, lo.isFinite, hi.isFinite else { return nil }
        return "\(DecimalFormat.string(lo, digits: digits))–\(DecimalFormat.string(hi, digits: digits))\(unit)"
    }

    private static func statusDisplay(
        value: Double?,
        lower: Double?,
        upper: Double?,
        higherIsBetter: Bool?,
        fallbackStatus: MetricStatus
    ) -> (text: String, tone: String) {
        guard let value, value.isFinite else {
            return ("Sem leitura", WatchMetricHistory.toneNeutral)
        }
        if let lo = lower, let hi = upper, lo.isFinite, hi.isFinite {
            if value > hi {
                if higherIsBetter == true {
                    return ("Acima do normal", WatchMetricHistory.toneOptimal)
                }
                return ("Acima do normal", WatchMetricHistory.toneWarning)
            }
            if value < lo {
                if higherIsBetter == false {
                    return ("Abaixo da faixa", WatchMetricHistory.toneOptimal)
                }
                return ("Atenção", WatchMetricHistory.toneWarning)
            }
            return ("Na faixa", WatchMetricHistory.toneNormal)
        }
        switch fallbackStatus {
        case .optimal: return ("Ótimo", WatchMetricHistory.toneOptimal)
        case .normal: return ("Na faixa", WatchMetricHistory.toneNormal)
        case .low, .high: return ("Atenção", WatchMetricHistory.toneWarning)
        case .insufficientData: return ("Calibrando", WatchMetricHistory.toneNeutral)
        }
    }

    static func makeRadarCells(
        hrvLabel: String,
        hrvValueMs: Double?,
        nocturnalHRBpm: Double?,
        respiratoryRate: Double?,
        wristTempDelta: Double?,
        deviatingMarkers: Set<String>
    ) -> [WatchRadarCell] {
        let label = normalizedHRVLabel(hrvLabel)
        return [
            WatchRadarCell(
                id: WatchRadarCell.hrvID,
                title: label,
                valueText: hrvValueMs.map { String(format: "%.0f ms", $0) } ?? "--",
                isDeviating: deviatingMarkers.contains(rmssdLabel) || deviatingMarkers.contains(sdnnLabel),
                hasData: hrvValueMs != nil
            ),
            WatchRadarCell(
                id: WatchRadarCell.nocturnalHRID,
                title: "FC Noturna",
                valueText: nocturnalHRBpm.map { String(format: "%.0f bpm", $0) } ?? "--",
                isDeviating: deviatingMarkers.contains("FCR noturna"),
                hasData: nocturnalHRBpm != nil
            ),
            WatchRadarCell(
                id: WatchRadarCell.respiratoryID,
                title: "Respiração",
                valueText: respiratoryRate.map { "\(DecimalFormat.string($0, digits: 1)) rpm" } ?? "--",
                isDeviating: deviatingMarkers.contains("Frequência Respiratória"),
                hasData: respiratoryRate != nil
            ),
            WatchRadarCell(
                id: WatchRadarCell.wristTemperatureID,
                title: "Temp. Pulso",
                valueText: wristTempDelta.map { "\(DecimalFormat.signed($0, digits: 1)) °C" } ?? "--",
                isDeviating: deviatingMarkers.contains("Temperatura do Pulso"),
                hasData: wristTempDelta != nil
            )
        ]
    }

    /// Agrega os blocos de stress em no máximo 48 blocos de 30 min (média dos valores medidos).
    static func compactStressBlocks(from blocks: [StressBlock], dayStart: Date) -> [CompactStressPoint] {
        var buckets: [Int: (sum: Int, count: Int, workout: Bool)] = [:]
        for block in blocks {
            let index = Int(floor(block.startDate.timeIntervalSince(dayStart) / 1800.0))
            guard (0..<maxStressBlocks).contains(index) else { continue }
            var entry = buckets[index] ?? (0, 0, false)
            if let value = block.value {
                entry.sum += value
                entry.count += 1
            }
            if block.state == .workout { entry.workout = true }
            buckets[index] = entry
        }
        return buckets.keys.sorted().map { index in
            let entry = buckets[index] ?? (0, 0, false)
            let value: Int? = entry.count > 0
                ? Int((Double(entry.sum) / Double(entry.count)).rounded())
                : nil
            return CompactStressPoint(index: index, value: value, isWorkout: entry.workout)
        }
    }

    /// Reduz a timeline (5 min) da Bateria Corporal a no máximo 48 pontos de 30 min (último nível do bloco).
    static func compactBatterySeries(from timeline: [BatteryPoint], dayStart: Date) -> [CompactBatteryPoint] {
        var lastByBucket: [Int: (timestamp: Date, level: Int)] = [:]
        for point in timeline {
            let index = Int(floor(point.timestamp.timeIntervalSince(dayStart) / 1800.0))
            guard (0..<maxBatteryPoints).contains(index) else { continue }
            if let existing = lastByBucket[index], existing.timestamp > point.timestamp { continue }
            lastByBucket[index] = (point.timestamp, point.level)
        }
        return lastByBucket.keys.sorted().compactMap { index in
            lastByBucket[index].map { CompactBatteryPoint(index: index, level: $0.level) }
        }
    }
}

// MARK: - Fase B2: check-in rápido Watch → iPhone

/// Check-in feito no pulso (Tags + Índice de Hooper 1–7) enviado ao `JournalStore` do iPhone.
/// Só carrega os campos editáveis no relógio: `note` e sensações matinal/noturna nunca viajam.
struct WatchCheckInPayload: Sendable, Codable, Equatable {
    static let currentSchemaVersion = 1

    var schemaVersion: Int = WatchCheckInPayload.currentSchemaVersion
    /// O mesmo check-in reenviado mantém o id: o relógio não o põe na fila duas vezes e o iPhone reconhece a repetição.
    var id: UUID
    var dayKey: String
    var selectedTagIDs: [String]
    var hooperCheckIn: HooperCheckIn?
    /// Instante da ação no relógio (regra de conflito: aplica só se `>= updatedAt` do iPhone).
    var clientTimestamp: Date

    init(id: UUID = UUID(), dayKey: String, selectedTagIDs: [String], hooperCheckIn: HooperCheckIn?, clientTimestamp: Date) {
        self.schemaVersion = Self.currentSchemaVersion
        self.id = id
        self.dayKey = dayKey
        self.selectedTagIDs = WatchSyncSnapshot.limitedTagIDs(selectedTagIDs)
        self.hooperCheckIn = (hooperCheckIn?.isEmpty ?? true) ? nil : hooperCheckIn
        // O JSON guarda segundos desde 1970 e arredonda o último bit da data. Já arredondada aqui, a data que volta
        // no snapshot do iPhone é igual à do relógio, e a comparação que confirma a entrega não falha por um triz.
        self.clientTimestamp = Date(timeIntervalSince1970: clientTimestamp.timeIntervalSince1970)
    }

    enum CodingKeys: String, CodingKey { case schemaVersion, id, dayKey, selectedTagIDs, hooperCheckIn, clientTimestamp }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(),
            dayKey: try c.decodeIfPresent(String.self, forKey: .dayKey) ?? "",
            selectedTagIDs: try c.decodeIfPresent([String].self, forKey: .selectedTagIDs) ?? [],
            hooperCheckIn: try c.decodeIfPresent(HooperCheckIn.self, forKey: .hooperCheckIn),
            clientTimestamp: try c.decodeIfPresent(Date.self, forKey: .clientTimestamp) ?? .distantPast
        )
        self.schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? Self.currentSchemaVersion
    }

    var isValid: Bool { !dayKey.isEmpty && clientTimestamp > .distantPast }

    func encodedJSON() throws -> Data {
        try WatchSyncSnapshot.makeEncoder().encode(self)
    }

    static func decode(from data: Data) throws -> WatchCheckInPayload {
        try WatchSyncSnapshot.makeDecoder().decode(WatchCheckInPayload.self, from: data)
    }
}

extension WatchSyncSnapshot {
    /// Atualização otimista no relógio: aplica o check-in local sem esperar o iPhone.
    func applyingCheckIn(_ payload: WatchCheckInPayload) -> WatchSyncSnapshot {
        guard payload.dayKey == dayKey else { return self }
        var copy = self
        copy.selectedTagIDs = payload.selectedTagIDs
        copy.hooperCheckIn = payload.hooperCheckIn
        copy.journalUpdatedAt = payload.clientTimestamp
        return copy
    }
}

// MARK: - Estados de borda determinísticos (`-watchMockEdgeState`)

enum WatchMockEdgeState: String, CaseIterable, Sendable {
    /// Mock padrão (conectado, sem borda).
    case standard
    /// Arranque Bayesiano: `Calibrando 4/14d` com Bateria Corporal provisória visível.
    case calibrating
    /// iPhone fora de alcance: cards visíveis com o cache de 18 min atrás.
    case disconnected
    /// Primeiro uso: nenhum snapshot recebido ainda.
    case waiting

    static func parse(from arguments: [String]) -> WatchMockEdgeState {
        guard let flagIndex = arguments.firstIndex(of: "-watchMockEdgeState") else { return .standard }
        let valueIndex = arguments.index(after: flagIndex)
        guard valueIndex < arguments.endIndex else { return .standard }
        return WatchMockEdgeState(rawValue: arguments[valueIndex].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) ?? .standard
    }

    /// Minutos desde a última sincronização simulada.
    var mockMinutesSinceSync: Int { self == .disconnected ? 18 : 2 }
}

// MARK: - Dados determinísticos para `-useMockData` (screenshots do CI, zero dados reais)

extension WatchSyncSnapshot {
    /// Variante de borda do mock (`nil` em `.waiting`: nenhum snapshot ainda).
    static func mockSample(
        for date: Date,
        edgeState: WatchMockEdgeState,
        themeAccentModeRaw: String? = nil,
        calendar: Calendar = .current
    ) -> WatchSyncSnapshot? {
        var sample = mockSample(for: date, calendar: calendar)
        if let themeAccentModeRaw {
            sample.themeAccentModeRaw = themeAccentModeRaw
        }
        switch edgeState {
        case .standard, .disconnected:
            return sample
        case .waiting:
            return nil
        case .calibrating:
            sample.isCalibrating = true
            sample.calibrationProgressText = "Calibrando 4/14d"
            sample.confidenceBadge = SignalConfidenceLevel.low.badgeText
            sample.batteryLevel = 64
            sample.hrvStatusLabel = "Calibrando"
            sample.topContributors = Array(sample.topContributors.prefix(2))
            return sample
        }
    }

    static func mockSample(for date: Date, calendar: Calendar = .current) -> WatchSyncSnapshot {
        let dayStart = calendar.startOfDay(for: date)
        let generatedAt = calendar.date(bySettingHour: 9, minute: 41, second: 0, of: dayStart)
            ?? dayStart.addingTimeInterval(9 * 3600 + 41 * 60)

        let contributors = [
            BatteryContributor(id: "sleep", label: "Sono restaurador", symbolName: "moon.zzz.fill", pointsDelta: 38, detailText: "7h 32m"),
            BatteryContributor(id: "hrv", label: "VFC acima da média", symbolName: "waveform.path.ecg", pointsDelta: 12, detailText: rmssdLabel),
            BatteryContributor(id: "stress", label: "Estresse acumulado", symbolName: "bolt.heart.fill", pointsDelta: -9, detailText: "1h 10m")
        ]

        // Curva diária determinística: recarga noturna, queda ao longo do dia, treino às 07h.
        let battery: [CompactBatteryPoint] = (0..<maxBatteryPoints).map { index in
            let level: Int
            switch index {
            case 0..<14: level = 34 + index * 3            // 00:00–07:00 sono: 34 → 73
            case 14..<16: level = 76 - (index - 13) * 5    // 07:00–08:00 treino
            default: level = 72 - (index - 16)             // dreno lento ao longo do dia
            }
            return CompactBatteryPoint(index: index, level: level)
        }

        let stress: [CompactStressPoint] = (0..<maxStressBlocks).map { index in
            let isWorkout = index == 14 || index == 15
            let value: Int
            switch index {
            case 0..<13: value = 8 + (index % 3) * 3                     // sono
            case 13: value = 22
            case 14, 15: value = 0                                       // treino (sem stress psicológico)
            default: value = 20 + Int((sin(Double(index) * 0.55) + 1.0) * 22.0)
            }
            return CompactStressPoint(index: index, value: isWorkout ? nil : value, isWorkout: isWorkout)
        }

        let markers: Set<String> = ["Temperatura do Pulso"]
        let cells = makeRadarCells(
            hrvLabel: rmssdLabel,
            hrvValueMs: 52.4,
            nocturnalHRBpm: 49,
            respiratoryRate: 14.2,
            wristTempDelta: 0.4,
            deviatingMarkers: markers
        )

        let histories = mockMetricHistories()

        return WatchSyncSnapshot(
            dayKey: DayKey.string(for: dayStart, calendar: calendar),
            generatedAt: generatedAt,
            isMock: true,
            themeAccentModeRaw: "megaDark",
            hasBiometricData: true,
            batteryLevel: 72,
            batteryCharged: 58,
            batteryDrained: 41,
            confidenceBadge: SignalConfidenceLevel.high.badgeText,
            isCalibrating: false,
            calibrationProgressText: nil,
            topContributors: contributors,
            compactBatterySeries: battery,
            sleepScore: 84,
            formattedSleepDuration: formatDuration(minutes: 452),
            hrvLabel: rmssdLabel,
            hrvValueMs: 52.4,
            hrvStatusLabel: "Na faixa",
            restingHRBpm: 54,
            nocturnalLowestHRBpm: 49,
            respiratoryRateBrpm: 14.2,
            wristTempDeltaCelsius: 0.4,
            wristTempCelsius: 36.1,
            radarStatusIsElevated: false,
            radarConsecutiveNights: 0,
            radarHeadline: nil,
            radarCells: cells,
            currentStress: 24,
            averageStress: 31,
            highestStress: 68,
            epocActive: false,
            compactStressBlocks: stress,
            selectedTagIDs: ["hydration_ok", "stretching_mobility"],
            hooperCheckIn: HooperCheckIn(fatigue: 3, stress: 2, soreness: 3, sleepQuality: 2),
            journalUpdatedAt: generatedAt,
            metricHistories: histories,
            dailyStrainPercent: 46,
            oxygenSaturationPercent: 97
        )
    }

    static func mockMetricHistories() -> [WatchMetricHistory] {
        [
            WatchMetricHistory(
                metricID: WatchMetricHistory.sleepID,
                title: "Sono",
                unit: "h",
                currentDisplayValue: formatDuration(minutes: 452),
                statusText: "Na faixa",
                statusToneRaw: WatchMetricHistory.toneNormal,
                recentPoints: [6.8, 7.1, 7.4, 6.5, 7.2, 7.8, 7.0, 6.9, 7.5, 7.1, 6.7, 7.3, 7.2, 7.53],
                baselineMin: 6.67,
                baselineMax: 7.83,
                rangeDisplayText: "6h 40m–7h 50m",
                trends: [
                    WatchMetricTrendDelta(windowLabel: "3 dias", deltaText: "+23m", directionRaw: "up", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "7 dias", deltaText: "+18m", directionRaw: "up", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "14 dias", deltaText: "+14m", directionRaw: "up", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "30 dias", deltaText: "+9m", directionRaw: "up", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "60 dias", deltaText: "-4m", directionRaw: "flat", isPositive: nil)
                ]
            ),
            WatchMetricHistory(
                metricID: WatchMetricHistory.hrvID,
                title: rmssdLabel,
                unit: "ms",
                currentDisplayValue: "52,4 ms",
                statusText: "Na faixa",
                statusToneRaw: WatchMetricHistory.toneNormal,
                recentPoints: [46.2, 49.0, 51.5, 44.8, 48.3, 54.0, 50.2, 47.6, 53.1, 51.0, 49.5, 50.8, 51.4, 52.4],
                baselineMin: 45.0,
                baselineMax: 56.0,
                rangeDisplayText: "45–56 ms",
                trends: [
                    WatchMetricTrendDelta(windowLabel: "3 dias", deltaText: "+2 ms", directionRaw: "up", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "7 dias", deltaText: "+3 ms", directionRaw: "up", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "14 dias", deltaText: "+2 ms", directionRaw: "up", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "30 dias", deltaText: "+1 ms", directionRaw: "flat", isPositive: nil),
                    WatchMetricTrendDelta(windowLabel: "60 dias", deltaText: "+4 ms", directionRaw: "up", isPositive: true)
                ]
            ),
            WatchMetricHistory(
                metricID: WatchMetricHistory.restingHRID,
                title: "FC Repouso",
                unit: "bpm",
                currentDisplayValue: "54,0 bpm",
                statusText: "Na faixa",
                statusToneRaw: WatchMetricHistory.toneNormal,
                recentPoints: [57, 56, 55, 58, 56, 54, 55, 56, 54, 55, 56, 55, 54.5, 54.0],
                baselineMin: 52.0,
                baselineMax: 58.0,
                rangeDisplayText: "52–58 bpm",
                trends: [
                    WatchMetricTrendDelta(windowLabel: "3 dias", deltaText: "-1,2 bpm", directionRaw: "down", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "7 dias", deltaText: "-1,0 bpm", directionRaw: "down", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "14 dias", deltaText: "-1,5 bpm", directionRaw: "down", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "30 dias", deltaText: "-0,8 bpm", directionRaw: "down", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "60 dias", deltaText: "0,0 bpm", directionRaw: "flat", isPositive: nil)
                ]
            ),
            WatchMetricHistory(
                metricID: WatchMetricHistory.respiratoryRateID,
                title: "Resp.",
                unit: "rpm",
                currentDisplayValue: "14,2 rpm",
                statusText: "Na faixa",
                statusToneRaw: WatchMetricHistory.toneNormal,
                recentPoints: [14.1, 14.3, 14.0, 14.5, 14.2, 13.9, 14.1, 14.4, 14.2, 14.0, 14.3, 14.1, 14.2, 14.2],
                baselineMin: 13.8,
                baselineMax: 14.6,
                rangeDisplayText: "13,8–14,6",
                trends: [
                    WatchMetricTrendDelta(windowLabel: "3 dias", deltaText: "0,0 rpm", directionRaw: "flat", isPositive: nil),
                    WatchMetricTrendDelta(windowLabel: "7 dias", deltaText: "-0,1 rpm", directionRaw: "flat", isPositive: nil),
                    WatchMetricTrendDelta(windowLabel: "14 dias", deltaText: "+0,1 rpm", directionRaw: "flat", isPositive: nil),
                    WatchMetricTrendDelta(windowLabel: "30 dias", deltaText: "-0,2 rpm", directionRaw: "down", isPositive: nil),
                    WatchMetricTrendDelta(windowLabel: "60 dias", deltaText: "0,0 rpm", directionRaw: "flat", isPositive: nil)
                ]
            ),
            WatchMetricHistory(
                metricID: WatchMetricHistory.wristTempID,
                title: "Temp.",
                unit: "°C",
                currentDisplayValue: "36,1 °C",
                statusText: "Acima do normal",
                statusToneRaw: WatchMetricHistory.toneWarning,
                recentPoints: [35.7, 35.8, 35.7, 35.9, 35.8, 35.7, 35.8, 35.8, 35.7, 35.9, 35.8, 35.9, 36.0, 36.1],
                baselineMin: 35.6,
                baselineMax: 36.0,
                rangeDisplayText: "35,6–36,0",
                trends: [
                    WatchMetricTrendDelta(windowLabel: "3 dias", deltaText: "+0,2°C", directionRaw: "up", isPositive: false),
                    WatchMetricTrendDelta(windowLabel: "7 dias", deltaText: "+0,3°C", directionRaw: "up", isPositive: false),
                    WatchMetricTrendDelta(windowLabel: "14 dias", deltaText: "+0,3°C", directionRaw: "up", isPositive: false),
                    WatchMetricTrendDelta(windowLabel: "30 dias", deltaText: "+0,2°C", directionRaw: "up", isPositive: false),
                    WatchMetricTrendDelta(windowLabel: "60 dias", deltaText: "+0,4°C", directionRaw: "up", isPositive: false)
                ]
            ),
            WatchMetricHistory(
                metricID: WatchMetricHistory.batteryID,
                title: "Bateria",
                unit: "pts",
                currentDisplayValue: "72",
                statusText: "Pronto",
                statusToneRaw: WatchMetricHistory.toneOptimal,
                recentPoints: [64, 68, 74, 58, 62, 76, 70, 66, 78, 72, 65, 69, 71, 72],
                baselineMin: 50,
                baselineMax: 85,
                rangeDisplayText: "50–85",
                trends: [
                    WatchMetricTrendDelta(windowLabel: "3 dias", deltaText: "+3 pts", directionRaw: "up", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "7 dias", deltaText: "+2 pts", directionRaw: "up", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "14 dias", deltaText: "+4 pts", directionRaw: "up", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "30 dias", deltaText: "+5 pts", directionRaw: "up", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "60 dias", deltaText: "+1 pts", directionRaw: "flat", isPositive: nil)
                ]
            ),
            WatchMetricHistory(
                metricID: WatchMetricHistory.stressID,
                title: "Stress",
                unit: "pts",
                currentDisplayValue: "24",
                statusText: "Baixo",
                statusToneRaw: WatchMetricHistory.toneOptimal,
                recentPoints: [34, 31, 28, 42, 37, 26, 30, 35, 29, 32, 38, 33, 29, 31],
                baselineMin: 10,
                baselineMax: 45,
                rangeDisplayText: "10–45",
                trends: [
                    WatchMetricTrendDelta(windowLabel: "3 dias", deltaText: "-2 pts", directionRaw: "down", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "7 dias", deltaText: "-3 pts", directionRaw: "down", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "14 dias", deltaText: "-1 pts", directionRaw: "flat", isPositive: nil),
                    WatchMetricTrendDelta(windowLabel: "30 dias", deltaText: "-4 pts", directionRaw: "down", isPositive: true),
                    WatchMetricTrendDelta(windowLabel: "60 dias", deltaText: "-2 pts", directionRaw: "down", isPositive: true)
                ]
            )
        ]
    }
}

// MARK: - Chaves de transporte WatchConnectivity (dicionários plist-compatíveis)

enum WatchSyncTransport {
    static let snapshotKey = "snapshot"
    static let schemaVersionKey = "schemaVersion"
    static let actionKey = "action"
    static let statusKey = "status"
    static let requestRefreshAction = "requestRefresh"
    static let statusOK = "ok"
    static let statusNoSnapshot = "noSnapshot"
    static let statusUnknownAction = "unknownAction"

    static var refreshRequestMessage: [String: Any] {
        [actionKey: requestRefreshAction]
    }

    /// Dicionário do `updateApplicationContext` / `replyHandler` com o snapshot em JSON (`Data`).
    static func payload(snapshotData: Data?) -> [String: Any] {
        guard let snapshotData else {
            return [statusKey: statusNoSnapshot, schemaVersionKey: WatchSyncSnapshot.currentSchemaVersion]
        }
        return [
            statusKey: statusOK,
            schemaVersionKey: WatchSyncSnapshot.currentSchemaVersion,
            snapshotKey: snapshotData
        ]
    }

    static func snapshot(from payload: [String: Any]) -> WatchSyncSnapshot? {
        guard let data = payload[snapshotKey] as? Data else { return nil }
        return try? WatchSyncSnapshot.decode(from: data)
    }

    // MARK: Fase B2 — check-in Watch → iPhone (sendMessage / transferUserInfo)

    static let checkInAction = "checkIn"
    static let checkInKey = "checkIn"
    static let statusApplied = "applied"
    static let statusIgnoredOlder = "ignoredOlder"
    static let statusInvalid = "invalid"
    /// O diário do iPhone não abre agora: o Watch mantém o check-in na fila.
    static let statusUnavailable = "journalUnavailable"

    /// Dicionário plist-compatível (mesmo formato em `sendMessage` e `transferUserInfo`).
    static func checkInMessage(_ payload: WatchCheckInPayload) -> [String: Any]? {
        guard let data = try? payload.encodedJSON() else { return nil }
        return [
            actionKey: checkInAction,
            schemaVersionKey: WatchCheckInPayload.currentSchemaVersion,
            checkInKey: data
        ]
    }

    static func checkIn(from message: [String: Any]) -> WatchCheckInPayload? {
        guard (message[actionKey] as? String) == checkInAction,
              let data = message[checkInKey] as? Data,
              let payload = try? WatchCheckInPayload.decode(from: data),
              payload.isValid else { return nil }
        return payload
    }
}

// MARK: - Texto do banner de sincronização no pulso

enum WatchSyncStatusFormatter {
    static func bannerText(lastSyncedAt: Date?, now: Date) -> String {
        guard let lastSyncedAt else { return "Aguardando iPhone" }
        let minutes = max(0, Int(now.timeIntervalSince(lastSyncedAt) / 60.0))
        if minutes < 1 { return "Atualizado agora" }
        if minutes < 60 { return "Atualizado há \(minutes)m" }
        return "Atualizado há \(DurationFormatter.formatHoursMinutes(totalMinutes: minutes))"
    }
}
