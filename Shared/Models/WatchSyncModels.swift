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
    var startMinuteOfDay: Int { index * 30 }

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
        self.init(
            id: try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString,
            title: try c.decodeIfPresent(String.self, forKey: .title) ?? "",
            valueText: try c.decodeIfPresent(String.self, forKey: .valueText) ?? "--",
            isDeviating: try c.decodeIfPresent(Bool.self, forKey: .isDeviating) ?? false,
            hasData: try c.decodeIfPresent(Bool.self, forKey: .hasData) ?? false
        )
    }
}

struct WatchSyncSnapshot: Sendable, Codable, Equatable {
    static let currentSchemaVersion = 1
    /// Orçamento rígido do `updateApplicationContext` (muito abaixo do teto ~65,5 KB do watchOS).
    static let maxPayloadBytes = 32_768
    static let maxStressBlocks = 48
    static let maxBatteryPoints = 48
    static let maxContributors = 3
    static let minBattery = 5
    static let maxBattery = 100
    static let rmssdLabel = "VFC (RMSSD)"
    static let sdnnLabel = "VFC (SDNN)"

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

    // Radar Fisiológico 2×2
    var radarStatusIsElevated: Bool
    var radarConsecutiveNights: Int
    var radarHeadline: String?
    var radarCells: [WatchRadarCell]

    // Stress 24h
    var currentStress: Int?
    var averageStress: Int?
    var highestStress: Int?
    var epocActive: Bool
    var compactStressBlocks: [CompactStressPoint]

    // Check-in do dia (pronto para a Fase B2)
    var selectedTagIDs: [String]
    var hooperCheckIn: HooperCheckIn?
    var journalUpdatedAt: Date?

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
        radarStatusIsElevated: Bool = false,
        radarConsecutiveNights: Int = 0,
        radarHeadline: String? = nil,
        radarCells: [WatchRadarCell] = [],
        currentStress: Int? = nil,
        averageStress: Int? = nil,
        highestStress: Int? = nil,
        epocActive: Bool = false,
        compactStressBlocks: [CompactStressPoint] = [],
        selectedTagIDs: [String] = [],
        hooperCheckIn: HooperCheckIn? = nil,
        journalUpdatedAt: Date? = nil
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
        self.radarStatusIsElevated = radarStatusIsElevated
        self.radarConsecutiveNights = max(0, radarConsecutiveNights)
        self.radarHeadline = radarHeadline
        self.radarCells = Array(radarCells.prefix(4))
        self.currentStress = currentStress.map { min(max($0, 0), 100) }
        self.averageStress = averageStress.map { min(max($0, 0), 100) }
        self.highestStress = highestStress.map { min(max($0, 0), 100) }
        self.epocActive = epocActive
        self.compactStressBlocks = Array(compactStressBlocks.prefix(Self.maxStressBlocks))
        self.selectedTagIDs = selectedTagIDs
        self.hooperCheckIn = (hooperCheckIn?.isEmpty ?? true) ? nil : hooperCheckIn
        self.journalUpdatedAt = journalUpdatedAt
    }

    // MARK: Codable tolerante (decodeIfPresent em todos os campos)

    enum CodingKeys: String, CodingKey {
        case schemaVersion, dayKey, generatedAt, isMock, themeAccentModeRaw, hasBiometricData
        case batteryLevel, batteryCharged, batteryDrained, confidenceBadge, isCalibrating
        case calibrationProgressText, topContributors, compactBatterySeries
        case sleepScore, formattedSleepDuration, hrvLabel, hrvValueMs, hrvStatusLabel
        case restingHRBpm, nocturnalLowestHRBpm, respiratoryRateBrpm, wristTempDeltaCelsius
        case radarStatusIsElevated, radarConsecutiveNights, radarHeadline, radarCells
        case currentStress, averageStress, highestStress, epocActive, compactStressBlocks
        case selectedTagIDs, hooperCheckIn, journalUpdatedAt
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
            radarStatusIsElevated: try c.decodeIfPresent(Bool.self, forKey: .radarStatusIsElevated) ?? false,
            radarConsecutiveNights: try c.decodeIfPresent(Int.self, forKey: .radarConsecutiveNights) ?? 0,
            radarHeadline: try c.decodeIfPresent(String.self, forKey: .radarHeadline),
            radarCells: try c.decodeIfPresent([WatchRadarCell].self, forKey: .radarCells) ?? [],
            currentStress: try c.decodeIfPresent(Int.self, forKey: .currentStress),
            averageStress: try c.decodeIfPresent(Int.self, forKey: .averageStress),
            highestStress: try c.decodeIfPresent(Int.self, forKey: .highestStress),
            epocActive: try c.decodeIfPresent(Bool.self, forKey: .epocActive) ?? false,
            compactStressBlocks: try c.decodeIfPresent([CompactStressPoint].self, forKey: .compactStressBlocks) ?? [],
            selectedTagIDs: try c.decodeIfPresent([String].self, forKey: .selectedTagIDs) ?? [],
            hooperCheckIn: try c.decodeIfPresent(HooperCheckIn.self, forKey: .hooperCheckIn),
            journalUpdatedAt: try c.decodeIfPresent(Date.self, forKey: .journalUpdatedAt)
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

    var fitsPayloadBudget: Bool {
        guard let data = try? encodedJSON() else { return false }
        return data.count < Self.maxPayloadBytes
    }

    // MARK: Convenções de produto

    static func clampBattery(_ value: Int) -> Int {
        min(max(value, minBattery), maxBattery)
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

    private static func rounded(_ value: Double?, places: Int = 1) -> Double? {
        guard let value, value.isFinite else { return nil }
        let factor = pow(10.0, Double(places))
        return (value * factor).rounded() / factor
    }

    /// Atualiza apenas o estado resumido do check-in (Tags + Hooper) sem recalcular métricas.
    func applyingJournal(_ entry: DailyJournalEntry?) -> WatchSyncSnapshot {
        var copy = self
        copy.selectedTagIDs = entry?.selectedTagIDs ?? []
        copy.hooperCheckIn = (entry?.hooperCheckIn?.isEmpty ?? true) ? nil : entry?.hooperCheckIn
        copy.journalUpdatedAt = entry?.updatedAt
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
        generatedAt: Date = Date(),
        calendar: Calendar = .current
    ) -> WatchSyncSnapshot {
        let battery = summary.bodyBattery
        let dayStart = calendar.startOfDay(for: summary.date)
        let raw = rawMetrics.flatMap { DayKey.string(for: $0.date, calendar: calendar) == summary.dayKey ? $0 : nil }
        let night = raw?.nightRecovery

        // VFC: fonte ativa do dia (RMSSD batimento-a-batimento ou SDNN da Apple), nunca misturadas.
        let inferredSource = battery.hrvSourceUsed ?? (night?.nightRMSSDMs != nil ? rmssdLabel : sdnnLabel)
        let hrvLabel = normalizedHRVLabel(inferredSource)
        let hrvValue: Double? = hrvLabel == rmssdLabel
            ? night?.nightRMSSDMs
            : (night?.nightSDNNMedianMs ?? raw?.hrvAverageMs)
        let hrvStatus: String
        if hrvValue == nil {
            hrvStatus = "Sem leitura"
        } else if let z = battery.zHRV, z.isFinite {
            hrvStatus = z >= 0.5 ? "Acima da faixa" : (z <= -0.75 ? "Abaixo da faixa" : "Na faixa")
        } else {
            hrvStatus = "Calibrando"
        }

        let nocturnalHR = night?.nightLowest30mHRBpm ?? raw?.sleepHeartRateAvgBpm
        let respiratory = raw?.respiratoryRateSummary.avg
        let wristDelta: Double? = {
            guard let temp = raw?.wristTemperatureCelsius,
                  let mean = summary.baselines.recoveryBaselines.wristTemperature60Mean else { return nil }
            return temp - mean
        }()

        let radar = summary.physiologicalRadar
        var markers = Set(radar.todayDeviatingMarkers)
        if case .elevatedLoad(let statusMarkers, _) = radar.status {
            markers.formUnion(statusMarkers)
        }
        let radarCells = makeRadarCells(
            hrvLabel: hrvLabel,
            hrvValueMs: hrvValue,
            nocturnalHRBpm: nocturnalHR,
            respiratoryRate: respiratory,
            wristTempDelta: wristDelta,
            deviatingMarkers: markers
        )

        let stress = summary.stress
        let latestStressBlock = stress.fiveMinuteBlocks.last { $0.avgHeartRateBpm != nil }
        let epocActive = (latestStressBlock?.epocBufferBpm ?? 0) > 0.5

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
            restingHRBpm: raw?.restingHeartRateBpm,
            nocturnalLowestHRBpm: nocturnalHR,
            respiratoryRateBrpm: respiratory,
            wristTempDeltaCelsius: wristDelta,
            radarStatusIsElevated: radar.status.isElevated,
            radarConsecutiveNights: radar.consecutiveElevatedNights,
            radarHeadline: radar.headline,
            radarCells: radarCells,
            currentStress: stress.current,
            averageStress: stress.average,
            highestStress: stress.highest,
            epocActive: epocActive,
            compactStressBlocks: compactStressBlocks(from: stress.blocks, dayStart: dayStart),
            selectedTagIDs: journalEntry?.selectedTagIDs ?? [],
            hooperCheckIn: journalEntry?.hooperCheckIn,
            journalUpdatedAt: journalEntry?.updatedAt
        )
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
                valueText: respiratoryRate.map { String(format: "%.1f rpm", $0) } ?? "--",
                isDeviating: deviatingMarkers.contains("Frequência Respiratória"),
                hasData: respiratoryRate != nil
            ),
            WatchRadarCell(
                id: WatchRadarCell.wristTemperatureID,
                title: "Temp. Pulso",
                valueText: wristTempDelta.map { String(format: "%+.1f °C", $0) } ?? "--",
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
    var dayKey: String
    var selectedTagIDs: [String]
    var hooperCheckIn: HooperCheckIn?
    /// Instante da ação no relógio (regra de conflito: aplica só se `>= updatedAt` do iPhone).
    var clientTimestamp: Date

    init(dayKey: String, selectedTagIDs: [String], hooperCheckIn: HooperCheckIn?, clientTimestamp: Date) {
        self.schemaVersion = Self.currentSchemaVersion
        self.dayKey = dayKey
        var seen = Set<String>()
        self.selectedTagIDs = selectedTagIDs.filter { seen.insert($0).inserted }
        self.hooperCheckIn = (hooperCheckIn?.isEmpty ?? true) ? nil : hooperCheckIn
        self.clientTimestamp = clientTimestamp
    }

    enum CodingKeys: String, CodingKey { case schemaVersion, dayKey, selectedTagIDs, hooperCheckIn, clientTimestamp }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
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
    static func mockSample(for date: Date, edgeState: WatchMockEdgeState, calendar: Calendar = .current) -> WatchSyncSnapshot? {
        var sample = mockSample(for: date, calendar: calendar)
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
            journalUpdatedAt: generatedAt
        )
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
