import SwiftUI

// MARK: - Tokens do tema ativo usados pelas 5 páginas

extension WatchVisualTheme {
    /// Micro-rótulo do tema exibido ao lado da hora (vazio nos temas base: OLED limpo).
    var shortName: String {
        switch self {
        case .classic: return ""
        case .eightBit: return "8-Bit"
        case .pitWall: return "F1"
        case .solarpunk: return "Bio-Lab"
        case .artDeco: return "Déco"
        case .californiaSurf: return "Surf"
        }
    }

    var primaryText: Color {
        switch self {
        case .artDeco: return WatchTheme.artDecoIvory
        case .solarpunk: return WatchTheme.solarpunkCream
        case .californiaSurf: return WatchTheme.californiaSurfCream
        case .classic, .eightBit, .pitWall: return WatchTheme.textPrimary
        }
    }

    var effortColor: Color {
        switch self {
        case .classic: return Color(hex: WatchTheme.Hex.stressMedium)
        case .eightBit: return Color(hex: WatchTheme.Hex.eightBitCoralAlert)
        case .pitWall: return WatchTheme.pitWallRed
        case .solarpunk: return WatchTheme.solarpunkTerracotta
        case .artDeco: return WatchTheme.artDecoCrimson
        case .californiaSurf: return WatchTheme.californiaSurfOrange
        }
    }

    var sleepColor: Color {
        switch self {
        case .classic: return WatchTheme.sleep
        case .eightBit: return Color(hex: WatchTheme.Hex.eightBitCyanSleep)
        case .pitWall: return WatchTheme.pitWallCyan
        case .solarpunk: return WatchTheme.solarpunkDew
        case .artDeco: return WatchTheme.artDecoGoldHighlight
        case .californiaSurf: return WatchTheme.californiaSurfTurquoise
        }
    }

    /// Cor do marcador brilhante das mini-barras e da ponta da sparkline.
    var markerColor: Color {
        switch self {
        case .classic: return WatchTheme.textPrimary
        case .eightBit: return Color(hex: WatchTheme.Hex.eightBitGoldXP)
        case .pitWall: return WatchTheme.pitWallCyan
        case .solarpunk: return WatchTheme.solarpunkDew
        case .artDeco: return WatchTheme.artDecoGoldHighlight
        case .californiaSurf: return WatchTheme.californiaSurfMustard
        }
    }

    /// Par semântico dos botões da Página 5 (Atualizar · Check-in) em cada tema.
    var refreshButtonColor: Color {
        switch self {
        case .classic: return WatchTheme.sleep
        case .eightBit: return Color(hex: WatchTheme.Hex.eightBitGreenHP)
        case .pitWall: return WatchTheme.pitWallCyan
        case .solarpunk: return WatchTheme.solarpunkChlorophyll
        case .artDeco: return WatchTheme.artDecoGoldHighlight
        case .californiaSurf: return WatchTheme.californiaSurfTurquoise
        }
    }

    var checkInButtonColor: Color {
        switch self {
        case .classic: return WatchTheme.checkIn
        case .eightBit: return Color(hex: WatchTheme.Hex.eightBitGoldXP)
        case .pitWall: return WatchTheme.pitWallRed
        case .solarpunk: return WatchTheme.solarpunkBrass
        case .artDeco: return WatchTheme.artDecoEmerald
        case .californiaSurf: return WatchTheme.californiaSurfOrange
        }
    }

    var inRangeColor: Color { WatchTheme.batteryColor(for: 100, visualTheme: self) }
    var warningColor: Color { WatchTheme.batteryColor(for: 50, visualTheme: self) }
    var lowColor: Color { WatchTheme.batteryColor(for: 10, visualTheme: self) }

    func numberFont(_ size: CGFloat) -> Font {
        switch self {
        case .eightBit: return WatchTheme.pixelNumberFont(size: size * 0.74, relativeTo: .title3)
        case .pitWall: return WatchTheme.pitWallMonoFont(size: size * 0.92, weight: .bold)
        case .artDeco: return .system(size: size, weight: .semibold, design: .serif)
        case .classic, .solarpunk, .californiaSurf: return .system(size: size, weight: .bold, design: .rounded)
        }
    }

    func labelFont(_ size: CGFloat) -> Font {
        switch self {
        case .pitWall: return WatchTheme.pitWallMonoFont(size: size * 0.95, weight: .semibold)
        case .artDeco: return .system(size: size, weight: .medium, design: .serif)
        case .classic, .eightBit, .solarpunk, .californiaSurf: return .system(size: size, weight: .medium, design: .rounded)
        }
    }

    /// Telemetria do F1 em caixa alta; demais temas mantêm o texto natural.
    func label(_ text: String) -> String {
        self == .pitWall ? text.uppercased() : text
    }
}

extension StressMoodLevel {
    /// Rótulo curto de zona no pulso (mesmos cortes 25/50/75 do iPhone).
    var watchLabel: String {
        switch self {
        case .great: return "Baixo"
        case .normal: return "Normal"
        case .payAttention: return "Atenção"
        case .overload: return "Alto"
        }
    }
}

// MARK: - Página 1 — Hero de Energia (Esforço · Bateria · Sono)

struct WatchEnergyHeroPage: View {
    @Environment(\.watchVisualTheme) private var theme
    let snapshot: WatchSyncSnapshot

    var body: some View {
        let s = snapshot
        let hasSleep = s.sleepScore != nil || (s.formattedSleepDuration != "0h 00m" && !s.formattedSleepDuration.isEmpty)

        VStack(spacing: 8) {
            NavigationLink(value: WatchDestination.batteryDetail) {
                // 100pt: o estado ("Recarregar") desceu para baixo da abertura da ferradura.
                WatchBatteryHeroGauge(snapshot: s, diameter: 100, lineWidth: 11, heroNumberSize: 38)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("watch.hero.battery")

            HStack(spacing: 6) {
                WatchMetricPill(
                    key: .effort,
                    title: "Esforço",
                    value: s.dailyStrainPercent.map { "\($0)%" } ?? "--",
                    progress: Double(s.dailyStrainPercent ?? 0) / 100.0,
                    tint: theme.effortColor
                )
                .accessibilityIdentifier("watch.pill.effort")

                NavigationLink(value: WatchDestination.metricHistory(WatchMetricHistory.sleepID)) {
                    WatchMetricPill(
                        key: .sleep,
                        title: "Sono",
                        value: hasSleep ? s.formattedSleepDuration : "--",
                        progress: Double(s.sleepScore ?? 0) / 100.0,
                        tint: theme.sleepColor
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch.pill.sleep")
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 10)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("watch.page.hero")
    }
}

/// Pílula compacta: mini-anel temático com ícone + valor + rótulo.
struct WatchMetricPill: View {
    @Environment(\.watchVisualTheme) private var theme
    let key: BiomarkerKey
    let title: String
    let value: String
    let progress: Double
    let tint: Color

    var body: some View {
        HStack(spacing: 5) {
            ZStack {
                WatchMiniRing(progress: progress, tint: tint, thickness: 2.4)
                WatchBiomarkerIcon(key: key, size: 11, tint: tint)
            }
            .frame(width: 22, height: 22)

            VStack(alignment: .leading, spacing: 0) {
                Text(value)
                    .font(theme.numberFont(13))
                    .monospacedDigit()
                    .foregroundStyle(theme.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Text(theme.label(title))
                    .font(theme.labelFont(9.5))
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .watchGlassCard(tint: tint, cornerRadius: 13)
        .accessibilityElement(children: .combine)
    }
}

/// Mini-anel no estilo do tema (blocos HP, tacômetro, ramos, sunburst ou anel limpo).
struct WatchMiniRing: View {
    @Environment(\.watchVisualTheme) private var theme
    let progress: Double
    let tint: Color
    var thickness: CGFloat = 3

    var body: some View {
        let clamped = min(max(progress, 0), 1)
        switch theme {
        case .eightBit:
            WatchPixelHPRingView(progress: clamped, activeColor: tint, thickness: thickness + 0.6, segmentCount: 10)
        case .pitWall:
            WatchPitWallMiniTachRingView(progress: clamped, activeColor: tint, thickness: thickness)
        case .solarpunk:
            WatchSolarpunkMiniRingView(progress: clamped, activeColor: tint, thickness: thickness)
        case .artDeco:
            WatchArtDecoMiniRingView(progress: clamped, activeColor: tint, thickness: thickness)
        case .classic, .californiaSurf:
            ZStack {
                Circle().stroke(WatchTheme.trackFill, lineWidth: thickness)
                Circle()
                    .trim(from: 0, to: max(0.02, clamped))
                    .stroke(tint, style: StrokeStyle(lineWidth: thickness, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .padding(thickness / 2)
        }
    }
}

// MARK: - Página 2 — Palco do Mascote de Stress

struct WatchStressStagePage: View {
    @Environment(\.watchVisualTheme) private var theme
    let snapshot: WatchSyncSnapshot

    /// Leitura atual (nil sem dado ou em `-watchMockEmptyStress`) e zona do mascote/cenário.
    static func reading(_ s: WatchSyncSnapshot) -> Int? {
        WatchLaunchOptions.mockEmptyStress ? nil : s.currentStress
    }

    static func zone(_ s: WatchSyncSnapshot) -> StressZone {
        StressAnalyticsEngine.moodLevel(for: reading(s)) ?? .normal
    }

    var body: some View {
        let s = snapshot
        let current = Self.reading(s)
        let empty = current == nil
        let zone = Self.zone(s)
        let tint = WatchTheme.stressColor(for: current)
        let resolver = WatchThemeAssetResolver(visualTheme: theme)

        VStack(spacing: 5) {
            NavigationLink(value: WatchDestination.stressDetail) {
                VStack(spacing: 1) {
                    WatchThemedSprite(name: resolver.stressCharacterAsset(for: zone), pixel: resolver.usesPixelInterpolation)
                        .frame(width: 74, height: 74)
                        .background {
                            // Sombra de contato + aura na cor da zona destacam o mascote do cenário
                            // (ficam no background: nunca sombra no container).
                            ZStack {
                                Circle()
                                    .fill(RadialGradient(
                                        colors: [.black.opacity(0.5), .black.opacity(0.18), .clear],
                                        center: .center,
                                        startRadius: 8,
                                        endRadius: 54
                                    ))
                                    .frame(width: 108, height: 108)
                                Circle()
                                    .fill(RadialGradient(
                                        colors: [tint.opacity(0.42), tint.opacity(0.12), .clear],
                                        center: .center,
                                        startRadius: 2,
                                        endRadius: 50
                                    ))
                                    .frame(width: 104, height: 104)
                                Ellipse()
                                    .fill(Color.black.opacity(0.55))
                                    .frame(width: 58, height: 9)
                                    .blur(radius: 3)
                                    .offset(y: 35)
                            }
                        }
                        .accessibilityHidden(true)

                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(current.map(String.init) ?? "--")
                            .font(theme.numberFont(30))
                            .monospacedDigit()
                            .foregroundStyle(theme.primaryText)
                            .lineLimit(1)
                        Text(empty ? "Sem dado" : zone.watchLabel)
                            .font(theme.labelFont(14).weight(.semibold))
                            .foregroundStyle(tint)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Stress \(current.map(String.init) ?? "sem leitura"), \(empty ? "" : zone.watchLabel)")
            .accessibilityIdentifier("watch.stress.stage")

            HStack(spacing: 6) {
                microPill("Méd", empty ? nil : s.averageStress)
                microPill("Pico", empty ? nil : s.highestStress)
            }

            WatchStressZoneBar(value: current)
                .frame(height: 10)
                .padding(.horizontal, 14)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 4)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("watch.page.stress")
    }

    private func microPill(_ label: String, _ value: Int?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(theme.label(label))
                .font(theme.labelFont(10))
                .foregroundStyle(WatchTheme.textSecondary)
                .lineLimit(1)
            Text(value.map(String.init) ?? "--")
                .font(theme.numberFont(13))
                .monospacedDigit()
                .foregroundStyle(theme.primaryText)
                .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .watchGlassCard(cornerRadius: 9)
        .accessibilityElement(children: .combine)
    }
}

/// Cenário temático da zona atrás do mascote (Página 2), em `.containerBackground`: blur 1.1 (preserva onda,
/// garagem, estufa e terraço), fusão vertical na cor base do tema (sem linha de corte) e vinheta atrás da hora/título.
struct WatchStressSceneBackdrop: View {
    @Environment(\.watchVisualTheme) private var theme
    let zone: StressZone

    var body: some View {
        let resolver = WatchThemeAssetResolver(visualTheme: theme)
        if let name = resolver.stressBackgroundAsset(for: zone) {
            GeometryReader { geo in
                Image(name)
                    .resizable()
                    .interpolation(resolver.usesPixelInterpolation ? .none : .high)
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height * 0.64)
                    .blur(radius: 1.1, opaque: true)
                    .clipped()
                    .overlay {
                        // Vinheta escura no topo (hora + "Stress") e leve véu geral para o mascote saltar.
                        LinearGradient(
                            stops: [
                                // Faixa do título ("Stress" em cinza secundário) fica em ~25–35% da altura: precisa de véu forte.
                                .init(color: .black.opacity(0.82), location: 0),
                                .init(color: .black.opacity(0.66), location: 0.32),
                                .init(color: .black.opacity(0.30), location: 0.46),
                                .init(color: .black.opacity(0.18), location: 0.62),
                                .init(color: .black.opacity(0.18), location: 1)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                    .mask {
                        // Dissolve na cor base logo abaixo do personagem (região do "84 Alto", pílulas e barra).
                        LinearGradient(
                            stops: [
                                .init(color: .black, location: 0),
                                .init(color: .black, location: 0.56),
                                .init(color: .black.opacity(0.45), location: 0.78),
                                .init(color: .clear, location: 1)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// Barra fina de zona autonômica (4 zonas 0–25–50–75–100) com marcador no valor atual.
struct WatchStressZoneBar: View {
    @Environment(\.watchVisualTheme) private var theme
    let value: Int?

    var body: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            let trackH: CGFloat = 4
            let y = (size.height - trackH) / 2
            let gap: CGFloat = 2
            let segW = (size.width - gap * 3) / 4
            for (idx, band) in WatchTheme.StressBand.allCases.enumerated() {
                let rect = CGRect(x: CGFloat(idx) * (segW + gap), y: y, width: segW, height: trackH)
                let path = theme == .eightBit || theme == .pitWall
                    ? Path(rect)
                    : Path(roundedRect: rect, cornerRadius: trackH / 2)
                context.fill(path, with: .color(band.color.opacity(0.78)))
            }
            guard let value else { return }
            let x = size.width * CGFloat(min(max(value, 0), 100)) / 100
            WatchMarker.draw(context, at: CGPoint(x: x, y: size.height / 2), theme: theme, color: theme.markerColor, glow: WatchTheme.stressColor(for: value), size: 8)
        }
    }
}

// MARK: - Páginas 3 e 4 — Monitor de Saúde (cards individuais com mini-barras de faixa)

/// Linha do Monitor de Saúde: valor de hoje + posição na faixa pessoal (zona ideal no centro).
struct WatchVitalRow: Identifiable, Equatable {
    let key: BiomarkerKey
    let title: String
    let value: String
    let unit: String?
    let historyID: String?
    /// 0...1 na mini-barra (zona ideal ocupa 0.3...0.7); `nil` sem leitura.
    let position: Double?
    let inRange: Bool?

    var id: String { key.rawValue }

    static let zoneStart = PersonalRangeBar.zone.lowerBound
    static let zoneEnd = PersonalRangeBar.zone.upperBound

    static func placement(value: Double?, low: Double, high: Double) -> (position: Double?, inRange: Bool?) {
        guard let value, let position = PersonalRangeBar.position(of: value, low: low, high: high) else {
            return (nil, nil)
        }
        return (position, value >= low && value <= high)
    }

    /// 3 biomarcadores por página do Monitor de Saúde (0 = Saúde 1/2, 1 = Saúde 2/2).
    static func rows(for s: WatchSyncSnapshot, page: Int) -> [WatchVitalRow] {
        Array(rows(for: s).dropFirst(page * 3).prefix(3))
    }

    static func normalCount(in rows: [WatchVitalRow]) -> Int {
        rows.filter { $0.inRange == true }.count
    }

    static func rows(for s: WatchSyncSnapshot) -> [WatchVitalRow] {
        func make(
            _ key: BiomarkerKey, _ title: String, historyID: String?,
            value: Double?, display: String?, unit: String?, fallback: ClosedRange<Double>
        ) -> WatchVitalRow {
            let history = historyID.flatMap { s.history(for: $0) }
            // Hoje = último ponto da série (mesma unidade da faixa pessoal); senão, o valor do snapshot.
            let today = history?.recentPoints.last.flatMap { $0 } ?? value
            let low = history?.baselineMin ?? fallback.lowerBound
            let high = history?.baselineMax ?? fallback.upperBound
            let place = placement(value: today, low: low, high: high)
            let hasValue = display != nil
            return WatchVitalRow(
                key: key, title: title,
                value: display ?? "--", unit: hasValue ? unit : nil,
                historyID: historyID,
                position: hasValue ? place.position : nil,
                inRange: hasValue ? place.inRange : nil
            )
        }

        // Mesma FC do card "FC Repouso" do iPhone (repouso da Apple; sem ela, FC média no sono).
        let hr = s.restingHRBpm ?? s.nocturnalLowestHRBpm
        let tempDisplay: String? = s.wristTempCelsius.map { DecimalFormat.string($0, digits: 1) }
            ?? s.wristTempDeltaCelsius.map { DecimalFormat.signed($0, digits: 1) }
        let hasSleep = s.sleepScore != nil || (s.formattedSleepDuration != "0h 00m" && !s.formattedSleepDuration.isEmpty)

        return [
            make(.respiration, "Respiração", historyID: WatchMetricHistory.respiratoryRateID,
                 value: s.respiratoryRateBrpm, display: s.respiratoryRateBrpm.map { DecimalFormat.string($0, digits: 1) },
                 unit: "rpm", fallback: 12...20),
            make(.nocturnalHR, "FC Repouso", historyID: WatchMetricHistory.restingHRID,
                 value: hr, display: hr.map { DecimalFormat.string($0, digits: 1) }, unit: "bpm", fallback: 40...60),
            make(.hrv, s.hrvLabel, historyID: WatchMetricHistory.hrvID,
                 value: s.hrvValueMs, display: s.hrvValueMs.map { DecimalFormat.string($0, digits: 1) }, unit: "ms", fallback: 30...80),
            make(.wristTemp, "Temp. Pulso", historyID: WatchMetricHistory.wristTempID,
                 value: s.wristTempCelsius ?? s.wristTempDeltaCelsius, display: tempDisplay, unit: "°C",
                 fallback: s.wristTempCelsius != nil ? 35.5...36.5 : -0.5...0.5),
            make(.sleep, "Sono", historyID: WatchMetricHistory.sleepID,
                 value: nil, display: hasSleep ? s.formattedSleepDuration : nil, unit: nil, fallback: 7...9),
            make(.spo2, "SpO2", historyID: nil,
                 value: s.oxygenSaturationPercent, display: s.oxygenSaturationPercent.map { String(format: "%.0f%%", $0) },
                 unit: nil, fallback: 95...100)
        ]
    }
}

/// Monitor de Saúde em 2 páginas (`Saúde 1/2`, `Saúde 2/2`): 3 cards independentes por página,
/// sem ScrollView (a Digital Crown só troca de página) e sem a faixa retrô (fica no card `Bateria 24h`).
struct WatchVitalsPage: View {
    @Environment(\.watchVisualTheme) private var theme
    let snapshot: WatchSyncSnapshot
    /// 0 = Respiração · FC Repouso · VFC; 1 = Temp. Pulso · Sono · SpO2.
    let part: Int

    var body: some View {
        VStack(spacing: 6) {
            ForEach(WatchVitalRow.rows(for: snapshot, page: part)) { row in
                cardLink(row)
            }
        }
        // Trailing maior: ~6.5pt livres até os pontinhos da paginação vertical (x≈179pt no 42mm).
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .padding(.top, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .accessibilityIdentifier("watch.page.vitals\(part + 1)")
    }

    @ViewBuilder
    private func cardLink(_ row: WatchVitalRow) -> some View {
        if let historyID = row.historyID {
            NavigationLink(value: WatchDestination.metricHistory(historyID)) {
                card(row)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("watch.vitals.\(row.id)")
        } else {
            card(row)
                .accessibilityIdentifier("watch.vitals.\(row.id)")
        }
    }

    private func card(_ row: WatchVitalRow) -> some View {
        HStack(spacing: 6) {
            WatchBiomarkerIcon(key: row.key, size: 19, tint: iconTint(row.key))

            VStack(alignment: .leading, spacing: 0) {
                Text(theme.label(row.title))
                    .font(theme.labelFont(10.5))
                    .foregroundStyle(WatchTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(row.value)
                        .font(theme.numberFont(16))
                        .monospacedDigit()
                        .foregroundStyle(theme.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if let unit = row.unit {
                        Text(unit)
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(WatchTheme.textSecondary)
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
            }
            .layoutPriority(1)

            Spacer(minLength: 4)

            WatchRangeMiniBar(position: row.position, inRange: row.inRange)
                .frame(width: 46, height: 12)
        }
        .padding(.horizontal, 8)
        .frame(height: 47)
        .watchGlassCard(cornerRadius: 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(row.inRange == nil ? "Sem leitura" : (row.inRange == true ? "Na faixa" : "Fora da faixa"))
    }

    private func iconTint(_ key: BiomarkerKey) -> Color {
        switch key {
        case .respiration: return WatchTheme.workout
        case .nocturnalHR: return WatchTheme.heart
        case .hrv: return WatchTheme.hrv
        case .wristTemp: return WatchTheme.drain
        case .sleep: return WatchTheme.sleep
        case .spo2: return Color(hex: WatchTheme.Hex.spo2)
        case .battery: return WatchTheme.charge
        case .effort: return Color(hex: WatchTheme.Hex.stressMedium)
        }
    }
}

/// Mini-barra de faixa pessoal: extremidades de desvio, zona ideal no centro e marcador brilhante no valor.
struct WatchRangeMiniBar: View {
    @Environment(\.watchVisualTheme) private var theme
    let position: Double?
    let inRange: Bool?

    var body: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            let trackH: CGFloat = 4
            let y = (size.height - trackH) / 2
            let zoneX0 = size.width * WatchVitalRow.zoneStart
            let zoneX1 = size.width * WatchVitalRow.zoneEnd
            let edge = theme.warningColor.opacity(0.42)
            let zone = theme.inRangeColor.opacity(0.88)

            if theme == .eightBit {
                // Blocos HP: 9 blocos retos, os do centro acesos.
                let count = 9
                let gap: CGFloat = 1.2
                let w = (size.width - gap * CGFloat(count - 1)) / CGFloat(count)
                for idx in 0..<count {
                    let x = CGFloat(idx) * (w + gap)
                    let mid = x + w / 2
                    let rect = CGRect(x: x, y: y - 0.5, width: w, height: trackH + 1)
                    context.fill(Path(rect), with: .color(mid >= zoneX0 && mid <= zoneX1 ? zone : edge))
                }
            } else {
                let square = theme == .pitWall
                func bar(_ rect: CGRect) -> Path {
                    square ? Path(rect) : Path(roundedRect: rect, cornerRadius: trackH / 2)
                }
                context.fill(bar(CGRect(x: 0, y: y, width: size.width, height: trackH)), with: .color(edge))
                context.fill(bar(CGRect(x: zoneX0, y: y, width: zoneX1 - zoneX0, height: trackH)), with: .color(zone))
                if theme == .pitWall {
                    for x in [zoneX0, zoneX1] {
                        var tick = Path()
                        tick.move(to: CGPoint(x: x, y: y - 2))
                        tick.addLine(to: CGPoint(x: x, y: y + trackH + 2))
                        context.stroke(tick, with: .color(WatchTheme.pitWallCyan.opacity(0.7)), lineWidth: 0.8)
                    }
                }
                if theme == .artDeco {
                    context.stroke(bar(CGRect(x: 0, y: y, width: size.width, height: trackH)), with: .color(WatchTheme.artDecoGold.opacity(0.55)), lineWidth: 0.6)
                }
            }

            guard let position else { return }
            let glow = inRange == false ? theme.lowColor : theme.inRangeColor
            WatchMarker.draw(
                context,
                at: CGPoint(x: size.width * position, y: size.height / 2),
                theme: theme,
                color: inRange == false ? theme.warningColor : theme.markerColor,
                glow: glow,
                size: 7
            )
        }
        .accessibilityHidden(true)
    }
}

/// Marcador brilhante no estilo de cada tema (bloco, cursor, menisco, losango, sol ou ponto).
enum WatchMarker {
    static func draw(_ context: GraphicsContext, at p: CGPoint, theme: WatchVisualTheme, color: Color, glow: Color, size: CGFloat) {
        let r = size / 2
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: 2.4))
            layer.fill(Path(ellipseIn: CGRect(x: p.x - r - 1.5, y: p.y - r - 1.5, width: size + 3, height: size + 3)), with: .color(glow.opacity(0.85)))
        }
        switch theme {
        case .eightBit:
            let rect = CGRect(x: p.x - r, y: p.y - r, width: size, height: size)
            context.fill(Path(rect), with: .color(color))
            context.stroke(Path(rect), with: .color(WatchTheme.eightBitOutline), lineWidth: 1)
        case .pitWall:
            var cursor = Path()
            cursor.addRect(CGRect(x: p.x - 0.9, y: p.y - r - 1, width: 1.8, height: size + 2))
            context.fill(cursor, with: .color(color))
        case .artDeco:
            var diamond = Path()
            diamond.move(to: CGPoint(x: p.x, y: p.y - r - 0.8))
            diamond.addLine(to: CGPoint(x: p.x + r, y: p.y))
            diamond.addLine(to: CGPoint(x: p.x, y: p.y + r + 0.8))
            diamond.addLine(to: CGPoint(x: p.x - r, y: p.y))
            diamond.closeSubpath()
            context.fill(diamond, with: .color(color))
            context.stroke(diamond, with: .color(WatchTheme.artDecoBackground), lineWidth: 0.7)
        case .californiaSurf:
            for idx in 0..<8 {
                let a = Double(idx) / 8.0 * 2.0 * .pi
                var ray = Path()
                ray.move(to: CGPoint(x: p.x + cos(a) * r * 1.05, y: p.y + sin(a) * r * 1.05))
                ray.addLine(to: CGPoint(x: p.x + cos(a) * r * 1.5, y: p.y + sin(a) * r * 1.5))
                context.stroke(ray, with: .color(color), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
            }
            let disc = Path(ellipseIn: CGRect(x: p.x - r * 0.8, y: p.y - r * 0.8, width: r * 1.6, height: r * 1.6))
            context.fill(disc, with: .color(color))
        case .solarpunk:
            // Menisco: gota de orvalho com reflexo creme.
            let drop = Path(ellipseIn: CGRect(x: p.x - r * 0.75, y: p.y - r * 1.05, width: r * 1.5, height: r * 2.1))
            context.fill(drop, with: .color(color))
            context.fill(Path(ellipseIn: CGRect(x: p.x - r * 0.35, y: p.y - r * 0.7, width: r * 0.5, height: r * 0.6)), with: .color(WatchTheme.solarpunkCream.opacity(0.85)))
        case .classic:
            let dot = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: size, height: size))
            context.fill(dot, with: .color(color))
            context.stroke(dot, with: .color(glow), lineWidth: 1.2)
        }
    }
}

// MARK: - Página 5 — Tendência 24h & Ações Rápidas

struct WatchTrendActionsPage: View {
    @EnvironmentObject private var sync: WatchSyncManager
    @Environment(\.watchVisualTheme) private var theme
    let snapshot: WatchSyncSnapshot

    var body: some View {
        let s = snapshot
        let lineColor = s.hasBiometricData ? WatchTheme.batteryColor(for: s.batteryLevel, visualTheme: theme) : WatchTheme.textSecondary

        VStack(spacing: 6) {
            NavigationLink(value: WatchDestination.batteryDetail) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 4) {
                        Text(theme.label("Bateria 24h"))
                            .font(theme.labelFont(10.5))
                            .foregroundStyle(WatchTheme.textSecondary)
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        WatchOfflineMicroBadge()
                        Image(systemName: s.isCalibrating ? "hourglass" : "checkmark.seal.fill")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(WatchTheme.textSecondary)
                        Text(s.hasBiometricData ? "\(s.batteryLevel)" : "--")
                            .font(theme.numberFont(14))
                            .monospacedDigit()
                            .foregroundStyle(theme.primaryText)
                    }
                    WatchBatterySparkline(points: s.compactBatterySeries, tint: lineColor)
                        .frame(height: 43)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .watchGlassCard(cornerRadius: 14, retroStripe: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Bateria Corporal nas últimas 24 horas, confiança \(confidenceText(s))")
            .accessibilityIdentifier("watch.trend.sparkline")

            HStack(spacing: 6) {
                chip(symbol: "arrow.up.right", text: "+\(s.batteryCharged)", tint: theme.inRangeColor)
                chip(symbol: "arrow.down.right", text: "-\(s.batteryDrained)", tint: theme.lowColor)
            }

            HStack(spacing: 6) {
                Button {
                    sync.requestSyncFromPhone()
                } label: {
                    actionLabel(
                        symbol: "arrow.clockwise",
                        text: refreshText,
                        tint: theme.refreshButtonColor,
                        busy: sync.syncState == .syncing
                    )
                }
                .buttonStyle(.plain)
                .disabled(sync.syncState == .syncing)
                .accessibilityLabel("Atualizar dados do iPhone")
                .accessibilityIdentifier("watch.button.refresh")

                NavigationLink(value: WatchDestination.quickCheckIn) {
                    actionLabel(symbol: "list.clipboard", text: "Check-in", tint: theme.checkInButtonColor, busy: false)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch.button.checkin")
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .padding(.top, 6)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("watch.page.trend")
    }

    private var refreshText: String {
        switch sync.syncState {
        case .syncing: return "Sincron."
        case .success: return "Pronto"
        default: return "Atualizar"
        }
    }

    private func confidenceText(_ s: WatchSyncSnapshot) -> String {
        // Rótulo de acessibilidade do selo: só o essencial ("Alta", "3/7d").
        var short = (s.isCalibrating ? s.calibrationProgressText : nil) ?? s.confidenceBadge
        for prefix in ["Confiança ", "Calibrando ", "Provisório "] {
            short = short.replacingOccurrences(of: prefix, with: "")
        }
        return short.isEmpty ? "--" : short
    }

    private func chip(symbol: String, text: String, tint: Color) -> some View {
        HStack(spacing: 2) {
            Image(systemName: symbol)
                .font(.system(size: 8.5, weight: .bold))
            Text(text)
                .font(theme.numberFont(11.5))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .frame(maxWidth: .infinity)
        .watchGlassCard(tint: tint, cornerRadius: 9)
        .accessibilityElement(children: .combine)
    }

    private func actionLabel(symbol: String, text: String, tint: Color, busy: Bool) -> some View {
        HStack(spacing: 4) {
            if busy {
                ProgressView()
                    .scaleEffect(0.6)
                    .frame(width: 14, height: 14)
            } else {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .semibold))
            }
            Text(theme.label(text))
                .font(theme.labelFont(12.5).weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(theme.primaryText)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, minHeight: 40)
        .watchGlassCard(tint: tint, cornerRadius: 20, isSelected: true)
        .contentShape(Rectangle())
    }
}

/// Sparkline da Bateria Corporal (48 blocos de 30 min) no traço do tema:
/// degrau (8-Bit), segmentos técnicos com grade (F1) ou curva suave (demais).
struct WatchBatterySparkline: View {
    @Environment(\.watchVisualTheme) private var theme
    let points: [CompactBatteryPoint]
    let tint: Color

    var body: some View {
        VStack(spacing: 1) {
            Canvas(rendersAsynchronously: false) { context, size in
                let sorted = points.sorted { $0.index < $1.index }
                guard sorted.count > 1 else { return }
                let pad: CGFloat = 4
                let maxIndex = CGFloat(max(WatchSyncSnapshot.maxBatteryPoints - 1, sorted[sorted.count - 1].index))
                let pts: [CGPoint] = sorted.map { p in
                    CGPoint(
                        x: pad + (size.width - pad * 2) * CGFloat(p.index) / maxIndex,
                        y: pad + (size.height - pad * 2) * (1 - CGFloat(min(max(p.level, 0), 100)) / 100)
                    )
                }

                for level in [0.25, 0.5, 0.75] {
                    var grid = Path()
                    let y = pad + (size.height - pad * 2) * CGFloat(level)
                    grid.move(to: CGPoint(x: pad, y: y))
                    grid.addLine(to: CGPoint(x: size.width - pad, y: y))
                    let dash: [CGFloat] = theme == .pitWall ? [2, 2] : []
                    context.stroke(grid, with: .color(gridColor), style: StrokeStyle(lineWidth: 0.5, dash: dash))
                }

                var line = Path()
                line.move(to: pts[0])
                for idx in 1..<pts.count {
                    let a = pts[idx - 1]
                    let b = pts[idx]
                    switch theme {
                    case .eightBit:
                        line.addLine(to: CGPoint(x: b.x, y: a.y))
                        line.addLine(to: b)
                    case .pitWall:
                        line.addLine(to: b)
                    case .classic, .solarpunk, .artDeco, .californiaSurf:
                        let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
                        line.addQuadCurve(to: mid, control: a)
                        if idx == pts.count - 1 { line.addQuadCurve(to: b, control: mid) }
                    }
                }

                var area = line
                area.addLine(to: CGPoint(x: pts[pts.count - 1].x, y: size.height))
                area.addLine(to: CGPoint(x: pts[0].x, y: size.height))
                area.closeSubpath()
                context.fill(
                    area,
                    with: .linearGradient(
                        Gradient(colors: [tint.opacity(0.34), tint.opacity(0.0)]),
                        startPoint: CGPoint(x: 0, y: 0),
                        endPoint: CGPoint(x: 0, y: size.height)
                    )
                )
                let eightBit = theme == .eightBit
                context.stroke(
                    line,
                    with: .color(tint),
                    style: StrokeStyle(
                        lineWidth: eightBit ? 2.4 : 1.8,
                        lineCap: eightBit ? .square : .round,
                        lineJoin: eightBit ? .miter : .round
                    )
                )
                WatchMarker.draw(context, at: pts[pts.count - 1], theme: theme, color: theme.markerColor, glow: tint, size: 7)
            }

            HStack {
                Text("00h")
                Spacer()
                Text("12h")
                Spacer()
                Text("24h")
            }
            .font(.system(size: 8, weight: .medium, design: theme == .pitWall ? .monospaced : .rounded))
            .foregroundStyle(WatchTheme.textTertiary)
            .padding(.horizontal, 2)
        }
        .accessibilityHidden(true)
    }

    private var gridColor: Color {
        switch theme {
        case .pitWall: return WatchTheme.pitWallCyan.opacity(0.22)
        case .artDeco: return WatchTheme.artDecoGold.opacity(0.22)
        case .eightBit: return WatchTheme.eightBitBorder.opacity(0.7)
        case .solarpunk: return WatchTheme.solarpunkBrass.opacity(0.20)
        case .californiaSurf: return WatchTheme.californiaSurfOrange.opacity(0.20)
        case .classic: return WatchTheme.hairline
        }
    }
}
